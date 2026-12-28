-- DPS: shells set up in game. Loads the ones in the database into Config.Shells, and
-- Shell doors on the housing screen lets staff set a shell up: you stand inside, walk to the front door, face into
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

local function hudAway(on)
    if GetResourceState('dps_hud') == 'started' then exports.dps_hud:Away('look inside', on) end
end

---Takes the player into a shell to mark its front door, then back to where they stood.
---start: where to stand first, from the shell's centre (the door it has), or nil for the middle.
---ask: run while still inside once the door is marked; its answer comes back second.
---Returns the door, from the shell's centre, or nil if cancelled.
local function markInside(s, start, hint, ask)
    if busy then return end
    local model, room = s.model, s.interior
    if not room and not IsModelInCdimage(joaat(model)) then
        lib.notify({ type = 'error', description = ('%s is not streamed'):format(model) })
        return
    end
    busy = true
    hudAway(true)
    local ped = cache.ped
    local back = GetEntityCoords(ped)
    local backH = GetEntityHeading(ped)
    local origin = vector3(back.x, back.y, back.z - 120.0)

    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(0) end
    local shell
    if room then
        shell = DpsInteriorAnchor(room.at)
    else
        lib.requestModel(joaat(model))
        print(('[dps_housing] building shell %s (set-up)'):format(model))
        shell = CreateObjectNoOffset(joaat(model), origin.x, origin.y, origin.z, false, false, false)
        FreezeEntityPosition(shell, true)
        SetEntityRotation(shell, 0.0, 0.0, 0.0, 2, true)
        SetModelAsNoLongerNeeded(joaat(model))
    end
    local lost
    if room then lost = DpsRoomLoad(room) == false end
    if lost then
        -- the game does not have the room: back out below
    elseif room and not start then
        -- a game room: the first free bit of floor
        local at, face = DpsRoomSpot(room)
        lost = not at or DpsStandAt(at.x, at.y, at.z + 1.0, face or 0.0) == false
    elseif room then
        lost = DpsStandAt(room.at.x + start.x, room.at.y + start.y, room.at.z + start.z, start.h or 0.0) == false
    elseif start then
        local at = GetOffsetFromEntityInWorldCoords(shell, start.x, start.y, start.z)
        SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, true)
        SetEntityHeading(ped, start.h or 0.0)
    else
        SetEntityCoordsNoOffset(ped, origin.x, origin.y, origin.z + 1.0, false, false, true)
    end
    -- a shell is a prop: no rain inside (dps_core). A room on the map keeps the rain out itself
    if not room then TriggerEvent('qb-weathersync:client:DisableSync') end
    Wait(500)
    if not lost then DoScreenFadeIn(250) end

    if not lost then lib.showTextUI(('%s  |  %s'):format(s.label, hint)) end
    local saved
    while not lost do
        Wait(0)
        if IsControlJustReleased(0, 38) then saved = true break end
        if IsControlJustReleased(0, 177) then saved = false break end
    end
    lib.hideTextUI()

    local pos = GetEntityCoords(ped)
    local off = GetOffsetFromEntityGivenWorldCoords(shell, pos.x, pos.y, pos.z)
    local door = { x = off.x, y = off.y, z = off.z, h = GetEntityHeading(ped) }

    local answer = saved and ask and ask(s) or nil

    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(0) end
    DeleteEntity(shell)
    if not room then TriggerEvent('qb-weathersync:client:EnableSync') end
    SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, true)
    SetEntityHeading(ped, backH)
    FreezeEntityPosition(ped, false)
    if room then DpsRoomLeave() end
    Wait(250)
    DoScreenFadeIn(250)
    busy = false
    hudAway(false)
    if lost then lib.notify({ type = 'error', description = ('%s did not load. It is in the game log'):format(s.label) }) end
    return saved and door or nil, answer
end

---Sets a shell up: used by Prepare a shell on the housing screen, and by New home when the chosen
---shell has no front door yet. Returns the shell's name and its front door once saved.
function DpsShellSetUp(s)
    -- the name and description are asked while still inside, so they can say what is really there
    local door, info = markInside(s, nil, 'walk to the front door, face into the room  |  [E] save  [Backspace] cancel', askInfo)
    if not door or not info then return end
    local ok, res = lib.callback.await('dps_housing:saveShellDoor', false, s.model, door, info)
    lib.notify({ type = ok and 'success' or 'error', description = ok and ('Saved: %s is ready to sell'):format(res) or ('Not saved: %s'):format(res) })
    if ok then return res, door end
end

---New home in a shell that has its front door: the player starts at that door and may walk to
---another spot. E sets the entrance of this one home. Returns it, or nil if cancelled.
function DpsShellEntrance(s)
    local known = Config.Shells[s.label]
    return (markInside(s, known and known.doorOffset, 'stand where people come in, face into the room  |  [E] set the entrance  [Backspace] cancel'))
end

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

-- The look inside: while the shell list is open, the shell in focus is built far below the player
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

---The screen is about to show the shell list: the look inside gets its place, far below the
---player, and shells with no size yet are measured.
function DpsViewStart(list)
    pickerList = list
    local c = GetEntityCoords(cache.ped)
    view.origin = vector3(c.x, c.y, c.z - 120.0)
    CreateThread(function() measure(list) end)
end

---The screen left the shell list.
DpsViewClear = viewClear

---The shell the screen named, from the list it was given.
function DpsShellOf(model)
    for _, s in ipairs(pickerList or {}) do
        if s.model == model then return s end
    end
end

---A walk round a game interior before it is used. True when E was pressed: use this one.
function DpsRoomLook(label)
    return markInside({ label = label, interior = Config.Shells[label].interior }, Config.Shells[label].doorOffset, 'look round  |  [E] use this one  [Backspace] back') ~= nil
end

---The inside of another door. start: where the place's front door is inside, or nil in another room.
function DpsDoorInside(label, start, garage)
    return (markInside({ label = label, interior = Config.Shells[label].interior }, start, garage
        and 'stand where the car stops, face the way it drives in  |  [E] set it  [Backspace] cancel'
        or 'stand where people come in, face into the room  |  [E] set it  [Backspace] cancel'))
end
