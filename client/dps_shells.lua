-- DPS: shells set up in game. Loads the ones in the database into Config.Shells, and
-- /shelldoor lets staff set a shell up: you stand inside, walk to the front door, face into
-- the room and press E, then check its name, type and description.

CreateThread(function()
    local shells = lib.callback.await('dps_housing:shells', false) or {}
    for lbl, shell in pairs(shells) do
        shell.hash = joaat(shell.model)
        Config.Shells[lbl] = shell
    end
end)

RegisterNetEvent('dps_housing:shellAdded', function(shell, oldLabel)
    if oldLabel and oldLabel ~= shell.label then Config.Shells[oldLabel] = nil end
    shell.hash = joaat(shell.model)
    Config.Shells[shell.label] = shell
end)

local busy = false

---Name, type and description, filled in with what we have; nil if cancelled.
local function askInfo(s)
    local types = {}
    for _, t in ipairs(ShellTypes) do types[#types + 1] = { value = t, label = t } end
    local r = lib.inputDialog(s.model, {
        { type = 'input', label = 'Name realtors see', default = s.label, required = true, max = 64 },
        { type = 'select', label = 'Type', options = types, default = s.type, required = true },
        { type = 'textarea', label = 'Description', default = s.description, required = true, max = 300, autosize = true },
        { type = 'checkbox', label = 'Furnished', checked = s.furnished == true },
        { type = 'number', label = 'Bedrooms', default = s.bedrooms, min = 0, max = 50 },
        { type = 'number', label = 'Bathrooms', default = s.bathrooms, min = 0, max = 50 },
        { type = 'number', label = 'Rooms in all', default = s.rooms, min = 0, max = 50 },
    })
    if not r then return nil end
    return { label = r[1], type = r[2], description = r[3], furnished = r[4] == true,
        bedrooms = r[5], bathrooms = r[6], rooms = r[7] }
end

local function setUp(s)
    if busy then return end
    local model = s.model
    if not IsModelInCdimage(joaat(model)) then
        return lib.notify({ type = 'error', description = ('%s is not streamed'):format(model) })
    end
    busy = true
    local ped = cache.ped
    local back = GetEntityCoords(ped)
    local backH = GetEntityHeading(ped)
    local origin = vector3(back.x, back.y, back.z - 120.0)

    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(0) end
    lib.requestModel(joaat(model))
    print(('[dps_housing] building shell %s (set-up)'):format(model))
    local shell = CreateObjectNoOffset(joaat(model), origin.x, origin.y, origin.z, false, false, false)
    FreezeEntityPosition(shell, true)
    SetEntityRotation(shell, 0.0, 0.0, 0.0, 2, true)
    SetModelAsNoLongerNeeded(joaat(model))
    SetEntityCoordsNoOffset(ped, origin.x, origin.y, origin.z + 1.0, false, false, true)
    TriggerEvent('qb-weathersync:client:DisableSync')   -- a shell is a prop: no rain inside (dps_core)
    Wait(500)
    DoScreenFadeIn(250)

    lib.showTextUI(('%s  |  walk to the front door, face into the room  |  [E] save  [Backspace] cancel'):format(s.label))
    local saved
    while true do
        Wait(0)
        if IsControlJustReleased(0, 38) then saved = true break end
        if IsControlJustReleased(0, 177) then saved = false break end
    end
    lib.hideTextUI()

    local pos = GetEntityCoords(ped)
    local off = GetOffsetFromEntityGivenWorldCoords(shell, pos.x, pos.y, pos.z)
    local door = { x = off.x, y = off.y, z = off.z, h = GetEntityHeading(ped) }

    -- asked while still inside, so the description can say what is really there
    local info = saved and askInfo(s)

    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(0) end
    DeleteEntity(shell)
    TriggerEvent('qb-weathersync:client:EnableSync')
    SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, true)
    SetEntityHeading(ped, backH)
    Wait(250)
    DoScreenFadeIn(250)

    local label
    if info then
        local ok, res = lib.callback.await('dps_housing:saveShellDoor', false, model, door, info)
        lib.notify({ type = ok and 'success' or 'error', description = ok and ('Saved: %s is ready to sell'):format(res) or ('Not saved: %s'):format(res) })
        label = ok and res or nil
    end
    busy = false
    return label
end

---Used by /newproperty when the chosen shell has no front door yet. Returns the shell's name once saved.
DpsShellSetUp = setUp

local pickerList

local function round1(v) return math.floor(v * 10 + 0.5) / 10 end

---Measures shells with no size yet (model bounds), shows each in the picker, saves them all.
local function measure(list)
    local out = {}
    for _, s in ipairs(list) do
        if not s.dims then
            local hash = joaat(s.model)
            if IsModelInCdimage(hash) then
                local mn, mx = GetModelDimensions(hash)
                if mx.x - mn.x < 0.5 then
                    RequestModel(hash)
                    local giveUp = GetGameTimer() + 5000
                    while not HasModelLoaded(hash) and GetGameTimer() < giveUp do Wait(0) end
                    mn, mx = GetModelDimensions(hash)
                    SetModelAsNoLongerNeeded(hash)
                end
                if mx.x - mn.x >= 0.5 then
                    s.dims = { w = round1(mx.x - mn.x), d = round1(mx.y - mn.y), h = round1(mx.z - mn.z) }
                    out[#out + 1] = { model = s.model, w = s.dims.w, d = s.dims.d, h = s.dims.h }
                    SendNUIMessage({ action = 'dpsShellDims', model = s.model, dims = s.dims })
                end
            end
        end
    end
    if #out > 0 then lib.callback.await('dps_housing:saveDims', false, out) end
end

local pickerDone     -- what happens with the chosen shell: set it up, or make a property with it
local pickerClosed   -- what happens if the picker is closed with nothing chosen

-- The look inside: while the picker is open, the shell in focus is built far below the player
-- and a camera stands in it. At the front door if the shell has one, facing into the room; if
-- not, a third of the way along the room, facing down its length. Dragging the mouse looks around.
local view = { turn = 0 }   -- origin, shell, cam, yaw, pitch, turn (counts up, so a slow load that was overtaken gives way)

local function viewClear()
    view.turn = view.turn + 1
    if view.cam then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(view.cam, false)
        view.cam = nil
        TriggerEvent('qb-weathersync:client:EnableSync')
    end
    if view.shell then
        DeleteEntity(view.shell)
        view.shell = nil
    end
    ClearFocus()
end

local function viewShow(s)
    view.turn = view.turn + 1
    local turn = view.turn
    local hash = joaat(s.model)
    if not view.origin or not IsModelInCdimage(hash) then return end

    print(('[dps_housing] loading shell %s (look inside)'):format(s.model))
    RequestModel(hash)
    local giveUp = GetGameTimer() + 8000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > giveUp or turn ~= view.turn then
            SetModelAsNoLongerNeeded(hash)
            return
        end
        Wait(0)
    end
    if turn ~= view.turn then return SetModelAsNoLongerNeeded(hash) end

    if view.shell then DeleteEntity(view.shell) end
    local o = view.origin
    print(('[dps_housing] building shell %s (look inside)'):format(s.model))
    local shell = CreateObjectNoOffset(hash, o.x, o.y, o.z, false, false, false)
    FreezeEntityPosition(shell, true)
    SetEntityRotation(shell, 0.0, 0.0, 0.0, 2, true)
    SetModelAsNoLongerNeeded(hash)
    view.shell = shell

    local at, yaw
    local known = s.ready and Config.Shells[s.label]
    local door = known and known.doorOffset
    if door then
        at = GetOffsetFromEntityInWorldCoords(shell, door.x, door.y, door.z + 0.6)
        yaw = door.h or 0.0
    else
        local mn, mx = GetModelDimensions(hash)
        local cx, cy = (mn.x + mx.x) / 2, (mn.y + mx.y) / 2
        if mx.x - mn.x > mx.y - mn.y then
            at = GetOffsetFromEntityInWorldCoords(shell, mn.x + (mx.x - mn.x) / 3, cy, mn.z + 1.7)
            yaw = 270.0
        else
            at = GetOffsetFromEntityInWorldCoords(shell, cx, mn.y + (mx.y - mn.y) / 3, mn.z + 1.7)
            yaw = 0.0
        end
    end
    view.yaw, view.pitch = yaw, -5.0

    if not view.cam then
        view.cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        TriggerEvent('qb-weathersync:client:DisableSync')
        SetCamFov(view.cam, 75.0)
    end
    SetCamCoord(view.cam, at.x, at.y, at.z)
    SetCamRot(view.cam, view.pitch, 0.0, view.yaw, 2)
    SetFocusPosAndVel(at.x, at.y, at.z, 0.0, 0.0, 0.0)
    RenderScriptCams(true, false, 0, true, false)
end

RegisterNUICallback('dpsPickerFocus', function(data, cb)
    cb('ok')
    for _, s in ipairs(pickerList or {}) do
        if s.model == data.model then
            CreateThread(function() viewShow(s) end)
            return
        end
    end
end)

RegisterNUICallback('dpsPickerLook', function(data, cb)
    cb('ok')
    if not view.cam then return end
    view.yaw = (view.yaw - (tonumber(data.dx) or 0) * 0.25) % 360.0
    view.pitch = math.max(-70.0, math.min(70.0, view.pitch - (tonumber(data.dy) or 0) * 0.25))
    SetCamRot(view.cam, view.pitch, 0.0, view.yaw, 2)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then viewClear() end
end)

RegisterNUICallback('dpsPickerClose', function(_, cb)
    SetNuiFocus(false, false)
    cb('ok')
    viewClear()
    if pickerClosed then pickerClosed() end
end)

RegisterNUICallback('dpsPickerPick', function(data, cb)
    SetNuiFocus(false, false)
    cb('ok')
    viewClear()
    for _, s in ipairs(pickerList or {}) do
        if s.model == data.model then return pickerDone(s) end
    end
end)

---Gets the shell list (nil and a message if this player may not use it).
function DpsShellList()
    local list = lib.callback.await('dps_housing:shellList', false)
    if not list then
        lib.notify({ type = 'error', description = 'Real estate on duty, or staff, only' })
        return nil
    end
    if #list == 0 then
        lib.notify({ type = 'error', description = 'No shells listed (is dps_studio running?)' })
        return nil
    end
    return list
end

---Opens the shell picker. mode 'setup' or 'make'; onPick gets the chosen shell; onClose if closed.
function DpsOpenPicker(list, mode, onPick, onClose)
    pickerList = list
    pickerDone = onPick
    pickerClosed = onClose
    local c = GetEntityCoords(cache.ped)
    view.origin = vector3(c.x, c.y, c.z - 120.0)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'dpsShellPicker', shells = list, types = ShellTypes, mode = mode })
    CreateThread(function() measure(list) end)
end

RegisterCommand('shelldoor', function(_, args)
    local list = DpsShellList()
    if not list then return end
    if args[1] then
        for _, s in ipairs(list) do if s.model == args[1] then return setUp(s) end end
        return lib.notify({ type = 'error', description = ('%s is not in the shell list'):format(args[1]) })
    end
    DpsOpenPicker(list, 'setup', setUp)
end, false)
