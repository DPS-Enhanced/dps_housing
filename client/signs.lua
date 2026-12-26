-- DPS: sale signs. The server keeps the list (GlobalState.dpsSigns). Each game stands the props
-- near the player and takes them away again. Looking at a sign reads the listing.

local CFG = Config.SaleSigns
local points = {}   -- sign id -> { point, entity }

local function money(n)
    return ('$%s'):format(tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end

local function onDutyAgent()
    local job = PlayerData and PlayerData.job
    return job ~= nil and job.type == 'realestate' and job.onduty == true
end

---Reads the listing a sign stands for.
local function read(signId)
    local info = lib.callback.await('dps_housing:signInfo', false, signId)
    if not info then return lib.notify({ type = 'error', description = 'This home is off the market' }) end
    local lines = {}
    if info.price then
        lines[#lines + 1] = ('For sale: %s through an agent, plus the agent\'s fee.'):format(money(info.price))
        lines[#lines + 1] = ('Bought alone at the door: %s.'):format(money(info.alone))
    end
    if info.rent then
        lines[#lines + 1] = ('For rent: %s every %d hours you are in the city.'):format(money(info.rent), info.hours)
    end
    if info.description and info.description ~= '' then lines[#lines + 1] = info.description end
    local answer = lib.alertDialog({
        header = info.street,
        content = table.concat(lines, '  \n'),
        centered = true,
        cancel = true,
        labels = { confirm = 'Mark it on my map', cancel = 'Close' },
    })
    if answer == 'confirm' and info.door then
        SetNewWaypoint(info.door.x, info.door.y)
        lib.notify({ type = 'success', description = 'The front door is marked on your map' })
    end
end

local function takeDown(signId)
    local ok, msg = lib.callback.await('dps_housing:signRemove', false, signId)
    lib.notify({ type = ok and 'success' or 'error', description = ok and 'Sign taken down' or msg })
end

local function stand(s)
    local style = CFG.models[s.style] or CFG.models[1]
    local model = joaat(style.model)
    if not IsModelInCdimage(model) then return nil end
    lib.requestModel(model, 5000)
    local entity = CreateObject(model, s.x, s.y, s.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if entity == 0 then return nil end
    SetEntityHeading(entity, s.h)
    PlaceObjectOnGroundProperly(entity)
    FreezeEntityPosition(entity, true)
    exports.ox_target:addLocalEntity(entity, {
        {
            label = 'Read the Sign',
            icon = 'fas fa-sign-hanging',
            distance = 3.0,
            onSelect = function() read(s.id) end,
        },
        {
            label = 'Take the Sign Down',
            icon = 'fas fa-trash',
            distance = 3.0,
            canInteract = onDutyAgent,
            onSelect = function() takeDown(s.id) end,
        },
    })
    return entity
end

local function drop(id)
    local p = points[id]
    if not p then return end
    if p.entity and DoesEntityExist(p.entity) then
        exports.ox_target:removeLocalEntity(p.entity)
        DeleteEntity(p.entity)
    end
    p.point:remove()
    points[id] = nil
end

---Matches the props to the server's list.
local function refresh(list)
    local seen = {}
    for _, s in ipairs(list or {}) do
        seen[s.id] = true
        if not points[s.id] then
            local p = { }
            p.point = lib.points.new({
                coords = vec3(s.x, s.y, s.z),
                distance = 80.0,
                onEnter = function()
                    if p.entity then return end
                    -- guarded: a model that will not load must not stop every other point
                    local ok, entity = pcall(stand, s)
                    if not ok or not entity then return end
                    -- the sign was taken down while its model loaded
                    if points[s.id] ~= p then
                        exports.ox_target:removeLocalEntity(entity)
                        DeleteEntity(entity)
                        return
                    end
                    p.entity = entity
                end,
                onExit = function()
                    if p.entity and DoesEntityExist(p.entity) then
                        exports.ox_target:removeLocalEntity(p.entity)
                        DeleteEntity(p.entity)
                    end
                    p.entity = nil
                end,
            })
            points[s.id] = p
        end
    end
    for id in pairs(points) do
        if not seen[id] then drop(id) end
    end
end

-- The map's own for-sale signs. The server says which ones to hide, by their number in
-- shared/map_signs.lua. Signs an agent stands are not touched by this.
local hidden = {}

local function hideMapSigns(list)
    local want = {}
    for _, i in ipairs(list or {}) do want[i] = true end
    for i, s in ipairs(DpsMapSignSpots) do
        if want[i] and not hidden[i] then
            CreateModelHideExcludingScriptObjects(s.x, s.y, s.z, 1.0, joaat(s.model), true)
            hidden[i] = true
        elseif hidden[i] and not want[i] then
            RemoveModelHide(s.x, s.y, s.z, 1.0, joaat(s.model), false)
            hidden[i] = nil
        end
    end
end

AddStateBagChangeHandler('dpsSigns', 'global', function(_, _, value) refresh(value) end)
AddStateBagChangeHandler('dpsMapSigns', 'global', function(_, _, value) hideMapSigns(value) end)
CreateThread(function()
    Wait(2000)
    refresh(GlobalState.dpsSigns)
    hideMapSigns(GlobalState.dpsMapSigns)
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    hideMapSigns({})
    for id in pairs(points) do drop(id) end
end)

---An agent stands a sign for a home: picks the kind, walks to the spot, presses E.
function DpsPlaceSign(propertyId)
    local options = {}
    for i, m in ipairs(CFG.models) do options[i] = { value = i, label = m.label } end
    local r = lib.inputDialog('Sale sign', {
        { type = 'select', label = 'Kind of sign', options = options, default = 1, required = true },
    })
    if not r then return end
    lib.showTextUI('Sign: stand where it goes, face the way it should face  |  [E] put it here  [Backspace] leave it')
    local spot
    while true do
        Wait(0)
        if IsControlJustReleased(0, 38) then
            local c = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.0, 0.0)
            spot = { x = c.x, y = c.y, z = c.z, h = (GetEntityHeading(cache.ped) + 180.0) % 360.0 }
            break
        end
        if IsControlJustReleased(0, 177) then break end
    end
    lib.hideTextUI()
    if not spot then return end
    local ok, msg = lib.callback.await('dps_housing:signPlace', false, propertyId, spot, r[1])
    lib.notify({ type = ok and 'success' or 'error', description = ok and 'Sign placed' or msg })
end
