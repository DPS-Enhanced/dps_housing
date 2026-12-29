-- The names the pictures of a place are filed under in dps_studio. A shell is filed under its model.

---A room on the map, by its name in the list.
function DpsRoomPicture(label)
    return ('room_' .. label:lower():gsub('[^%w]+', '_'):gsub('_+$', '')):sub(1, 64)
end

---The inside of a home in a real building (an MLO). `door` is its front door.
function DpsHomePicture(id, door)
    return ('home_%s_%d_%d'):format(id, math.floor(door.x + 0.5), math.floor(door.y + 0.5))
end

---The street door of a home. The spot is in the name, so a door that moves gets new pictures.
function DpsFrontPicture(id, door)
    return ('front_%s_%d_%d'):format(id, math.floor(door.x + 0.5), math.floor(door.y + 0.5))
end
