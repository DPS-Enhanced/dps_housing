-- lua5.4 tests/garages.lua   (from the resource folder)
vec3 = function(x, y, z) return { x = x, y = y, z = z } end
dofile('shared/garage_park.lua')
dofile('shared/garage_insides.lua')
local n, bad = 0, 0
local function ok(what, yes) n = n + 1 if not yes then bad = bad + 1 print('FAIL ' .. what) end end
local small, hall = GarageInsides.k4_garage3_shell, GarageInsides.k4_garage6_shell

for model, inside in pairs(GarageInsides) do
    ok(model .. ' stands in the garage park', DpsGarage.at(model) ~= nil)
    local s = DpsGarage.spots(inside)
    for i = 1, #s do for j = i + 1, #s do
        local dx, dy = math.abs(s[i].x - s[j].x), math.abs(s[i].y - s[j].y)
        local along = math.abs(math.sin(math.rad(s[i].h))) > 0.5          -- the car points along x
        local side, nose = along and dy or dx, along and dx or dy
        ok(('%s spots %d and %d do not touch'):format(model, i, j), side >= 3.2 or nose >= 6.5)
    end end
end
ok('the small garage has 2 spots', DpsGarage.left(small, {}) == 2)
ok('the hall has 10 spots', DpsGarage.left(hall, {}) == 10)

-- fill the small one
local cars = {}
for i = 1, 2 do
    local slot = DpsGarage.free(small, cars, 1)
    ok('car ' .. i .. ' gets spot ' .. i, slot == i)
    cars[#cars + 1] = { plate = 'C' .. i, slot = slot, size = 1 }
end
ok('full is full', DpsGarage.free(small, cars, 1) == nil and DpsGarage.left(small, cars) == 0)
ok('a truck does not fit next to a car', DpsGarage.free(small, { cars[1] }, 2) == nil)
ok('a truck fits in an empty one', DpsGarage.free(small, {}, 2) == 1)
ok('after a truck it is full', DpsGarage.free(small, { { slot = 1, size = 2 } }, 1) == nil)
ok('a truck never goes over the end of a row', DpsGarage.free(hall, { { slot = 1, size = 2 }, { slot = 3, size = 2 } }, 2) == 6)

-- sizes
ok('a car takes one', DpsGarage.size(small, 4.7, 2.1, 1.4) == 1)
ok('a long truck takes two', DpsGarage.size(small, 6.4, 2.4, 2.1) == 2)
ok('too tall stays outside', DpsGarage.size(small, 5.0, 2.2, 3.4) == nil)
ok('too long stays outside', DpsGarage.size(small, 12.0, 2.5, 2.5) == nil)

-- settle: nothing lost, nothing twice, whatever the table says
math.randomseed(458)
for round = 1, 3000 do
    local inside = round % 2 == 0 and small or hall
    local saved, known = {}, {}
    for i = 1, math.random(0, 14) do
        local p = 'P' .. i
        saved[#saved + 1] = p
        if math.random() < 0.7 then known[p] = { slot = math.random(-1, 12), size = math.random(1, 2) } end
    end
    known.GONE = { slot = 1, size = 1 }
    local list, over = DpsGarage.settle(inside, saved, known)
    local seen, spots, good = {}, {}, #list + #over == #saved
    for _, c in ipairs(list) do
        if seen[c.plate] then good = false end
        seen[c.plate] = true
        for i = c.slot, c.slot + c.size - 1 do if spots[i] then good = false end spots[i] = true end
        if not DpsGarage.place(inside, c.slot, c.size) then good = false end
    end
    for _, p in ipairs(over) do if seen[p] then good = false end seen[p] = true end
    if seen.GONE then good = false end
    ok('settle round ' .. round, good)
    if not good then break end
end
print(bad == 0 and ('ALL PASS %d'):format(n) or ('%d of %d failed'):format(bad, n))
os.exit(bad == 0 and 0 or 1)
