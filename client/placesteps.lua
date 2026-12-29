-- The steps of a place being made, in order, and what is known of it so far. Backspace in one step
-- goes to the step before it, and before the first one to the details on the screen. What was set
-- stays set until it is set again. Used by client/realtor.lua, tested by tests/placesteps.lua.

DpsPlace = {}

local STEPS = {
    shell = { 'door', 'garage', 'inside' },
    interior = { 'door', 'inside' },
    building = { 'doors', 'outline', 'garage' },
}
-- the steps before these are on the screen: the lines or the interior, the shell, the details
local ON_SCREEN = { shell = 3, interior = 2, building = 2 }

---The steps in the world this place needs.
function DpsPlace.steps(place)
    local out = {}
    for _, key in ipairs(STEPS[place.kind] or {}) do
        if key ~= 'garage' or place.wantsGarage then out[#out + 1] = key end
    end
    return out
end

---The steps still to do.
function DpsPlace.missing(place)
    local out = {}
    for _, key in ipairs(DpsPlace.steps(place)) do
        if not place[key] then out[#out + 1] = key end
    end
    return out
end

---The details as they were sent from the screen. Another inside needs its entrance set again.
function DpsPlace.details(place, data)
    if place.kind ~= data.kind or place.model ~= data.model then place.inside, place.label = nil, nil end
    place.kind, place.model, place.what = data.kind, data.model, data.what
    place.values = data.values
    place.wantsGarage = data.kind ~= 'interior' and data.garage == true
    DpsPlace.fitLines(place)
end

---The lines changed: what now stands outside them is set again. has(points, x, y): in the first piece.
function DpsPlace.fitLines(place)
    if place.kind == 'interior' or not place.lot then return end
    local parts = place.lot.parts
    local function on(p) return DpsLot.has(parts[1], p.x, p.y, 0.5) end
    if place.door and not (on(place.door) and on(place.door.box)) then place.door = nil end
    if place.garage and not DpsLot.hasAny(parts, place.garage.x, place.garage.y, 0.5) then place.garage = nil end
    for _, key in ipairs({ 'doors', 'outline' }) do
        for _, p in ipairs(place[key] or {}) do
            if not on(p) or (p.other and not on(p.other)) then place[key] = nil break end
        end
    end
end

---Goes through the steps that are still to do. run[key](place) does one and returns what was set, or
---nil for one step back. say(n, total, key) tells the player where they are.
---only: do just this step again, keep what it was when they go back.
---Returns 'check' when all is set, or 'form' when they went back past the first one.
function DpsPlace.walk(place, run, say, only)
    local list = DpsPlace.steps(place)
    local before = ON_SCREEN[place.kind]
    local total = before + #list + 1
    local at, again = 1, nil
    if only then
        for i, key in ipairs(list) do
            if key == only then
                say(before + i, total, key)
                local set = run[key](place)
                if set then place[key] = set end
            end
        end
        if #DpsPlace.missing(place) == 0 then return 'check' end
    end
    while at <= #list do
        local key = list[at]
        if place[key] and again ~= at then
            at = at + 1
        else
            again = nil
            say(before + at, total, key)
            local set = run[key](place)
            if set then
                place[key] = set
                at = at + 1
            else
                at = at - 1
                if at < 1 then return 'form' end
                again = at
            end
        end
    end
    return 'check'
end
