-- For the place booth in dps_studio: what to photograph, and a room of the game switched on while it does.

exports('PhotoList', function() return lib.callback.await('dps_housing:photoList', false) end)

---Switches a room on for this player. False when the game does not have it.
exports('RoomOn', function(label)
    local s = Config.Shells[label]
    if not s or not s.interior then return false end
    return DpsRoomLoad(s.interior) ~= false
end)

exports('RoomId', function() return DpsRoomId() end)

---The key of the part of an interior a spot is in, or nil.
exports('RoomKeyAt', function(id, x, y, z) return DpsRoomKeyAt(id, x, y, z) end)

exports('RoomOff', function() DpsRoomLeave() end)

---Waits until the room round this spot is loaded and sharp. False when it did not get there.
exports('RoomSettle', function(x, y, z) return DpsRoomSettle(x, y, z) end)
