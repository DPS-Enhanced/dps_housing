-- The inside of a home's garage: which garage shells can be one, where a person comes in, and the spots a
-- car really fits on. The shells stand in the garage park (shared/garage_park.lua). Every home has its own
-- copy of the world, so two homes can use the same shell and never meet.
-- All spots are from the middle of the shell. `z` is the height of its floor.
--   door   where people come in and go out: x, y and the way they face
--   rows   cars next to each other. A long car takes two spots that are side by side in one row
--          each spot: x, y, h of the car, then sx, sy where its driver stands after parking
--   long   the longest car that goes in, tall the tallest, in metres

GarageInsides = {
    k4_garage2_shell = {
        z = -1.66, door = { x = -3.36, y = 0.0, h = 271.95 }, long = 7.0, tall = 2.6,
        rows = { { { -0.2, 1.85, 90.0, -0.2, 0.0 }, { -0.2, -1.85, 90.0, -0.2, 0.0 } } },
    },
    k4_garage3_shell = {
        z = -1.66, door = { x = -3.45, y = 0.0, h = 271.95 }, long = 7.0, tall = 2.6,
        rows = { { { 0.4, 1.85, 90.0, 0.4, 0.0 }, { 0.4, -1.85, 90.0, 0.4, 0.0 } } },
    },
    k4_garage6_shell = {
        z = -1.75, door = { x = 13.13, y = 1.62, h = 91.55 }, long = 8.5, tall = 3.0,
        rows = {
            { { -9.2, 4.9, 180.0, -9.2, 1.4 }, { -5.8, 4.9, 180.0, -5.8, 1.4 }, { -2.4, 4.9, 180.0, -2.4, 1.4 },
              { 1.0, 4.9, 180.0, 1.0, 1.4 }, { 4.4, 4.9, 180.0, 4.4, 1.4 } },
            { { -9.2, -5.1, 0.0, -9.2, -1.4 }, { -5.8, -5.1, 0.0, -5.8, -1.4 }, { -2.4, -5.1, 0.0, -2.4, -1.4 },
              { 1.0, -5.1, 0.0, 1.0, -1.4 }, { 4.4, -5.1, 0.0, 4.4, -1.4 } },
        },
    },
}

DpsGarage = { LONG = 5.9, WIDE = 3.0 }   -- a car longer than LONG takes two spots, one wider than WIDE stays out

---Every spot of a garage in order, each with the row it is in.
function DpsGarage.spots(inside)
    local list = {}
    for r, row in ipairs(inside.rows) do
        for _, s in ipairs(row) do list[#list + 1] = { x = s[1], y = s[2], h = s[3], sx = s[4], sy = s[5], row = r } end
    end
    return list
end

---How many spots a car takes: 1 or 2. Or nil and why it stays outside.
function DpsGarage.size(inside, long, wide, tall)
    if long > inside.long then return nil, 'It is too long for this garage.' end
    if tall > inside.tall then return nil, 'It is too tall for this garage.' end
    if wide > DpsGarage.WIDE then return nil, 'It is too wide for this garage.' end
    return long > DpsGarage.LONG and 2 or 1
end

---The first spot free for a car of this size, or nil when it does not fit. cars: { { slot, size }, ... }
function DpsGarage.free(inside, cars, size)
    local spots, taken = DpsGarage.spots(inside), {}
    for _, c in ipairs(cars) do
        for i = c.slot, c.slot + c.size - 1 do taken[i] = true end
    end
    for i, s in ipairs(spots) do
        if not taken[i] then
            if size == 1 then return i end
            local two = spots[i + 1]
            if two and two.row == s.row and not taken[i + 1] then return i end
        end
    end
end

---How many spots are free.
function DpsGarage.left(inside, cars)
    local n = #DpsGarage.spots(inside)
    for _, c in ipairs(cars) do n = n - c.size end
    return math.max(0, n)
end

---Where a car stands, from the middle of the shell. A two-spot car stands across both.
function DpsGarage.place(inside, slot, size)
    local spots = DpsGarage.spots(inside)
    local a = spots[slot]
    local b = size == 2 and spots[slot + 1] or a
    if not a or not b then return nil end
    return { x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, h = a.h, sx = (a.sx + b.sx) / 2, sy = (a.sy + b.sy) / 2 }
end

---Gives every car that is saved in this garage a spot. saved: plates in order. known: plate -> { slot, size }.
---A car whose spot is gone, or shared, gets a new one. What does not fit is in `over`: it is still saved, only not on show.
---@return table cars, table over
function DpsGarage.settle(inside, saved, known)
    local cars, over, wait = {}, {}, {}
    local count = #DpsGarage.spots(inside)
    local function clash(k)
        if k.slot < 1 or k.slot + k.size - 1 > count then return true end
        for _, c in ipairs(cars) do
            if k.slot <= c.slot + c.size - 1 and c.slot <= k.slot + k.size - 1 then return true end
        end
        return false
    end
    for _, plate in ipairs(saved) do
        local k = known[plate]
        if k and not clash(k) then cars[#cars + 1] = { plate = plate, slot = k.slot, size = k.size }
        else wait[#wait + 1] = { plate = plate, size = k and k.size or 1 } end
    end
    for _, w in ipairs(wait) do
        local slot = DpsGarage.free(inside, cars, w.size)
        if slot then cars[#cars + 1] = { plate = w.plate, slot = slot, size = w.size } else over[#over + 1] = w.plate end
    end
    return cars, over
end

---The middle of the shell in the world: its spot in the garage park.
function DpsGarage.at(model)
    for i, spot in ipairs(GaragePark) do
        if spot.model == model then return spot.coords, i end
    end
end
