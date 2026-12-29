-- For the place booth in dps_studio: what to photograph, and a room of the game switched on while it does.

exports('PhotoList', function() return lib.callback.await('dps_housing:photoList', false) end)

---Switches a room on for this player. False when the game does not have it.
exports('RoomOn', function(label)
    local s = Config.Shells[label]
    if not s or not s.interior then return false end
    return DpsRoomLoad(s.interior) ~= false
end)

exports('RoomId', function() return DpsRoomId() end)

---The measured floor spots of the rooms on the map within 200 m of a spot: a list of { x, y, z = the floor, h, away = how far
---that room's own middle is from the spot }.
exports('RoomFloors', function(x, y, z)
    local out, from = {}, vector3(x, y, z)
    for label, floors in pairs(DpsRoomFloors) do
        local s = Config.Shells[label]
        local at = s and s.interior and s.interior.at
        local away = at and #(vector3(at.x, at.y, at.z) - from) or 200.0
        if away < 200.0 then
            for _, f in ipairs(floors) do
                out[#out + 1] = { x = at.x + f[1], y = at.y + f[2], z = at.z + f[3], h = f[4] + 0.0, away = away }
            end
        end
    end
    return out
end)

---The key of the part of an interior a spot is in, or nil.
exports('RoomKeyAt', function(id, x, y, z) return DpsRoomKeyAt(id, x, y, z) end)

exports('RoomOff', function() DpsRoomLeave() end)

---Waits until the room round this spot is loaded and sharp. False when it did not get there.
exports('RoomSettle', function(x, y, z) return DpsRoomSettle(x, y, z) end)
