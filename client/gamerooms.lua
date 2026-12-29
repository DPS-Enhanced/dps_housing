-- The game's own closed rooms (shared/gamerooms.lua): switching one on, finding a spot to stand in it,
-- and putting a car down in it or back on the street.

local on   -- the room this player is in: { room, id, asked = map files switched on for it, away = put away for it }

---A line in the game log and the server log.
local function note(text)
    if GetResourceState('dps_core') == 'started' then exports.dps_core:Log(text, 'warn') else print('[dps_housing] ' .. text) end
end

---The room as the game knows it, or 0 when it is not there, and its { model, map file }.
local function find(room)
    for _, m in ipairs(room.maps) do
        local id = GetInteriorAtCoordsWithType(room.at.x, room.at.y, room.at.z, m[1])
        if id ~= 0 then return id, m end
    end
    return 0
end

---Puts the walls, floors and furniture of client/roomparts.lua in the room, and takes the rest out.
local function dress(room, id, map)
    local parts = DpsRoomParts[room.maps[1][2]] or DpsRoomParts[map[1]]
    if not parts then return end
    for name in parts.off:gmatch('%S+') do
        if IsInteriorEntitySetActive(id, name) then DeactivateInteriorEntitySet(id, name) end
    end
    local missing = {}
    for name in parts.on:gmatch('%S+') do
        ActivateInteriorEntitySet(id, name)
        if not IsInteriorEntitySetActive(id, name) then missing[#missing + 1] = name end
    end
    for name, colour in pairs(parts.tint or {}) do SetInteriorEntitySetColor(id, name, colour) end
    if #missing > 0 then note(('game room %s: parts that did not go on: %s'):format(room.label, table.concat(missing, ', '))) end
end

---True when a room's map file is on but the room is not where the game puts it: one of our maps changed it.
function DpsRoomChanged(room)
    if not room.maps or find(room) ~= 0 then return false end
    for _, m in ipairs(room.maps) do
        if IsIplActive(m[2]) then return true end
    end
    return false
end

---The game's number for the room that is on, or 0.
function DpsRoomId() return on and on.id or 0 end

---The room that is on, or nil.
function DpsRoomNow() return on and on.room or nil end

---Puts the map files back as they were. Call it once the player is out of the room.
function DpsRoomLeave()
    if not on then return end
    if on.id ~= 0 then
        -- a car parked here stays where it is when the floor under it goes
        for _, veh in ipairs(#on.asked > 0 and GetGamePool('CVehicle') or {}) do
            if GetInteriorFromEntity(veh) == on.id and NetworkHasControlOfEntity(veh) then FreezeEntityPosition(veh, true) end
        end
        UnpinInterior(on.id)
    end
    for _, ipl in ipairs(on.asked) do RemoveIpl(ipl) end
    for _, ipl in ipairs(on.away) do RequestIpl(ipl) end
    on = nil
end

---Switches a room on for this player and waits for it. Only this player's game changes.
function DpsRoomLoad(room)
    if not room.maps then return DpsRoomLeave() end
    if on and on.room == room then return end
    DpsRoomLeave()
    on = { room = room, id = 0, asked = {}, away = {} }
    for _, ipl in ipairs(room.off or {}) do
        if IsIplActive(ipl) then
            RemoveIpl(ipl)
            on.away[#on.away + 1] = ipl
        end
    end
    local active = false
    for _, m in ipairs(room.maps) do active = active or IsIplActive(m[2]) end
    if not active then
        RequestIpl(room.maps[1][2])
        on.asked[1] = room.maps[1][2]
    end
    local map
    local giveUp = GetGameTimer() + 5000
    repeat
        on.id, map = find(room)
        if on.id == 0 then Wait(50) end
    until on.id ~= 0 or GetGameTimer() > giveUp
    if on.id == 0 then
        print(('[dps_housing] game room %s is not there (map file %s, on before: %s)'):format(room.label, room.maps[1][2], active))
        return false
    end
    PinInteriorInMemory(on.id)
    giveUp = GetGameTimer() + 5000
    while not IsInteriorReady(on.id) and GetGameTimer() < giveUp do Wait(50) end
    dress(room, on.id, map)
    RefreshInterior(on.id)
    Wait(100)
    giveUp = GetGameTimer() + 5000
    while not IsInteriorReady(on.id) and GetGameTimer() < giveUp do Wait(50) end
end

---Waits until everything round a spot in the room that is on is loaded and sharp. Behind a dark screen only.
---@return boolean loaded
function DpsRoomSettle(x, y, z)
    if not on or on.id == 0 then return true end
    local room, id = on.room, on.id
    local started = GetGameTimer()
    NewLoadSceneStartSphere(x, y, z, 60.0, 0)
    local loaded
    repeat
        Wait(50)
        loaded = IsInteriorReady(id) and IsNewLoadSceneLoaded()
    until loaded or GetGameTimer() - started > 8000
    NewLoadSceneStop()
    if not loaded then note(('game room %s: not fully loaded after 8 seconds'):format(room.label)) end
    return loaded and true or false
end

---The key of the part of an interior a spot is in, worked out from the boxes of its parts; or nil.
function DpsRoomKeyAt(id, x, y, z)
    local count = GetInteriorRoomCount(id)
    if count == 2 then return joaat(GetInteriorRoomName(id, 1)) end   -- part 0 is the outside
    local px, py, pz = GetInteriorPosition(id)
    if type(px) == 'vector3' then px, py, pz = px.x, px.y, px.z end
    local qx, qy, qz, qw = GetInteriorRotation(id)
    local dx, dy, dz = x - px, y - py, z - pz
    -- map files store some rotations the other way round, so both ways are tried
    for _, way in ipairs({ -1.0, 1.0 }) do
        local ax, ay, az = qx * way, qy * way, qz * way
        local tx, ty, tz = 2.0 * (ay * dz - az * dy), 2.0 * (az * dx - ax * dz), 2.0 * (ax * dy - ay * dx)
        local lx, ly, lz = dx + qw * tx + ay * tz - az * ty, dy + qw * ty + az * tx - ax * tz, dz + qw * tz + ax * ty - ay * tx
        local key, size
        for r = 1, count - 1 do
            local x1, y1, z1, x2, y2, z2 = GetInteriorRoomExtents(id, r)
            if lx >= x1 and lx <= x2 and ly >= y1 and ly <= y2 and lz >= z1 - 0.2 and lz <= z2 then
                local s = (x2 - x1) * (y2 - y1) * (z2 - z1)
                if not size or s < size then key, size = joaat(GetInteriorRoomName(id, r)), s end
            end
        end
        if key then return key end
    end
    -- some rooms have their boxes in the wrong place: then the part the nearest measured floor belongs to
    local part, near
    for _, f in ipairs(on and DpsRoomFloors[on.room.label] or {}) do
        local up = z - on.room.at.z - f[3]
        local d = #(vector2(x - on.room.at.x, y - on.room.at.y) - vector2(f[1] + 0.0, f[2] + 0.0))
        if f[5] and up > -0.5 and up < 8.0 and (not near or d < near) then part, near = f[5], d end
    end
    return part and joaat(GetInteriorRoomName(id, part)) or nil
end

---Tells the game which room the player is in when it has not noticed: nothing of the room is drawn until it knows.
function DpsRoomNotice(id, x, y, z)
    local ped, giveUp = cache.ped, GetGameTimer() + 1000
    while GetInteriorFromEntity(ped) ~= id and GetGameTimer() < giveUp do Wait(50) end
    if GetInteriorFromEntity(ped) == id then return end
    local key = DpsRoomKeyAt(id, x, y, z)
    if key then ForceRoomForEntity(ped, id, key) end
    Wait(100)
    note(('game room %s: the game did not notice the player, told it: %s, now in %s'):format(on and on.room.label or '?', key ~= nil, GetInteriorFromEntity(ped)))
end

-- someone sits down at the wheel of a car that was parked in here
lib.onCache('seat', function(seat)
    if seat ~= -1 or not on then return end
    local veh = GetVehiclePedIsIn(cache.ped, false)
    if veh ~= 0 and IsEntityPositionFrozen(veh) then FreezeEntityPosition(veh, false) end
end)

local function clear(ax, ay, az, bx, by, bz)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(ax, ay, az, bx, by, bz, 1 | 16, cache.ped, 4)
    local _, hit = GetShapeTestResult(ray)
    return hit ~= 1 and hit ~= true
end

---Room for a person on this floor: nothing over it, and nothing within an arm's length.
local function free(x, y, floor)
    if not clear(x, y, floor + 0.3, x, y, floor + 1.9) then return false end
    for _, z in ipairs({ floor + 0.5, floor + 1.3 }) do
        if not clear(x - 0.5, y, z, x + 0.5, y, z) or not clear(x, y - 0.5, z, x, y + 0.5, z) then return false end
    end
    return true
end

---The first measured spot (shared/roomfloors.lua) that has its floor under it now, and where to face; or nil.
local function measured(room, id)
    for _, s in ipairs(DpsRoomFloors[room.label] or {}) do
        local x, y, z = room.at.x + s[1], room.at.y + s[2], room.at.z + s[3]
        SetEntityCoordsNoOffset(cache.ped, x, y, z + 1.0, false, false, true)
        local giveUp = GetGameTimer() + 5000
        repeat
            RequestCollisionAtCoord(x, y, z)
            Wait(50)
            local found, floor = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
            if found and math.abs(floor - z) < 0.4 and GetInteriorAtCoords(x, y, z + 1.0) == id then return vector3(x, y, floor), s[4] + 0.0 end
        until GetGameTimer() > giveUp
    end
end

---A free spot on the floor of a room that is on, and where to face; or nil. Moves the player there to look, held still.
---Behind a dark screen only.
function DpsRoomSpot(room)
    local ped, id = cache.ped, on and on.id or 0
    if id == 0 then return nil end
    FreezeEntityPosition(ped, true)
    local spot, h = measured(room, id)
    if spot then return spot, h end
    local spots = #room.spots > 0 and room.spots or { { 0.0, 0.0, 0.0, 12.0, 4.0 } }
    for _, s in ipairs(spots) do
        local cx, cy, cz = room.at.x + s[1], room.at.y + s[2], room.at.z + s[3]
        SetEntityCoordsNoOffset(ped, cx, cy, cz + 1.5, false, false, true)
        local giveUp = GetGameTimer() + 4000
        repeat
            RequestCollisionAtCoord(cx, cy, cz)
            Wait(50)
        until (IsInteriorReady(id) and HasCollisionLoadedAroundEntity(ped)) or GetGameTimer() > giveUp
        Wait(200)
        for r = 0.0, math.max(0.0, math.min(s[4] - 0.6, 15.0)), 1.5 do
            for turn = 0, r == 0.0 and 0 or 330, 30 do
                local x, y = cx + math.cos(math.rad(turn)) * r, cy + math.sin(math.rad(turn)) * r
                for _, up in ipairs({ 1.2, 3.0, math.min(s[5] - 0.3, 9.0) }) do
                    local found, floor = GetGroundZFor_3dCoord(x, y, cz + up, false)
                    if found and floor > cz - 1.5 and GetInteriorAtCoords(x, y, floor + 1.0) == id and free(x, y, floor) then
                        return vector3(x, y, floor)
                    end
                end
            end
            Wait(0)
        end
    end
    print(('[dps_housing] game room %s: no free floor found (interior %s)'):format(room.label, id))
    return nil
end

---Puts a car down, with everybody in it. car: { net, driver }. The driver's game moves it, the others wait for it. Behind a dark screen only.
---@return boolean? false when there is no floor in the room: the car is held still, bring it back out
function DpsParkAt(car, x, y, z, h)
    local giveUp = GetGameTimer() + 8000
    local veh = NetworkDoesNetworkIdExist(car.net) and NetToVeh(car.net) or 0
    if veh == 0 or GetVehiclePedIsIn(cache.ped, false) ~= veh then return DpsStandAt(x, y, z, h) end
    if not car.driver then
        repeat
            RequestCollisionAtCoord(x, y, z)
            Wait(50)
        until #(GetEntityCoords(cache.ped) - vector3(x, y, z)) < 8.0 or GetGameTimer() > giveUp
        DpsRoomSettle(x, y, z)
        return
    end
    FreezeEntityPosition(veh, true)
    SetPedCoordsKeepVehicle(cache.ped, x, y, z)
    SetEntityHeading(veh, h)
    SetGameplayCamRelativeHeading(0.0)
    local room = GetInteriorAtCoords(x, y, z)
    local found, floor
    repeat
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
        if room == 0 or IsInteriorReady(room) then
            found, floor = GetGroundZFor_3dCoord(x, y, z + 0.8, false)
            found = found and math.abs(z - floor) < 2.5
        end
    until found or GetGameTimer() > giveUp
    if not found then print(('[dps_housing] no floor for the car at %.2f, %.2f, %.2f (interior %s)'):format(x, y, z, room)) end
    if not found and room ~= 0 then return false end
    SetEntityCoords(veh, x, y, found and floor or z - 1.0, false, false, false, false)
    SetEntityHeading(veh, h)
    SetVehicleOnGroundProperly(veh)
    DpsRoomSettle(x, y, z)
    Wait(100)
    FreezeEntityPosition(veh, false)
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then DpsRoomLeave() end
end)
