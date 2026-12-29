-- Rooms on the map (shared/interiors.lua): the way in, and marking where people come in.

local ANCHOR <const> = `prop_golf_ball`

---A hidden thing at the fixed spot of a room. The home measures its door and furniture from it, as it does from a shell.
function DpsInteriorAnchor(at)
    lib.requestModel(ANCHOR)
    local entity = CreateObjectNoOffset(ANCHOR, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(ANCHOR)
    FreezeEntityPosition(entity, true)
    SetEntityCollision(entity, false, false)
    SetEntityVisible(entity, false, false)
    SetEntityRotation(entity, 0.0, 0.0, 0.0, 2, true)
    return entity
end

---Puts the player on a floor in the world. They are held still until the room and its floor are there. Call it behind a dark screen.
---In a game room nobody is let go without a floor: they go to a measured spot, and when that is not there
---either they stay held still. street: this spot is out on the street, not in the room.
---@return boolean? false when there is no floor: take them back out
function DpsStandAt(x, y, z, h, street)
    local ped = cache.ped
    FreezeEntityPosition(ped, true)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, true)
    SetEntityHeading(ped, h)
    SetGameplayCamRelativeHeading(0.0)
    local room = GetInteriorAtCoords(x, y, z)
    if room ~= 0 then PinInteriorInMemory(room) end
    local giveUp = GetGameTimer() + 6000
    local found, floor
    repeat
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
        if room == 0 or IsInteriorReady(room) then
            found, floor = GetGroundZFor_3dCoord(x, y, z + 0.8, false)
            found = found and math.abs(z - floor) < 2.0
        end
    until found or GetGameTimer() > giveUp
    if found then
        SetEntityCoordsNoOffset(ped, x, y, floor + 1.0, false, false, true)
    else
        print(('[dps_housing] no floor found at %.2f, %.2f, %.2f (interior %s)'):format(x, y, z, room))
        local on = not street and DpsRoomNow() or nil
        if on then
            local spot, face = DpsRoomSpot(on)
            if room ~= 0 and room ~= DpsRoomId() then UnpinInterior(room) end
            if not spot then return false end
            x, y, z = spot.x, spot.y, spot.z + 1.0
            SetEntityCoordsNoOffset(ped, x, y, z, false, false, true)
            SetEntityHeading(ped, face or h)
        end
    end
    if not street then DpsRoomSettle(x, y, z) end
    if not street and DpsRoomId() ~= 0 then DpsRoomNotice(DpsRoomId(), x, y, z) end
    if room ~= 0 and room ~= DpsRoomId() then UnpinInterior(room) end
    FreezeEntityPosition(ped, false)
end

---The rooms an agent can pick from.
RegisterNUICallback('housingInteriors', function(_, cb)
    local list = lib.callback.await('dps_housing:interiors', false)
    local ok, plain = pcall(function() return exports.dps_studio:PlaceWords() end)   -- plain words, when Studio is there
    if not ok or type(plain) ~= 'table' then plain = {} end
    for _, r in ipairs(list or {}) do
        r.changed = DpsRoomChanged(Config.Shells[r.label].interior)
        local w = plain[DpsRoomPicture(r.label)]
        if w then r.about, r.words, r.group = w.about, ('%s %s'):format(w.name, w.words or ''), w.group end
    end
    cb(list or false)
end)
