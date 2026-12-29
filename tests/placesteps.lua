-- lua5.4 tests/placesteps.lua    The steps of a place being made, with Backspace at every point.
dofile('client/placesteps.lua')
DpsLot = { has = function(p, x) return x >= p.a and x <= p.b end,
    hasAny = function(parts, x) for _, p in ipairs(parts) do if x >= p.a and x <= p.b then return true end end return false end }
local bad = 0
local function check(name, ok) if not ok then bad = bad + 1 end print((ok and 'PASS ' or 'FAIL ') .. name) end

---keys: what the player does in each step that comes up: true sets it, false is Backspace.
local function play(place, keys, only)
    local seen, n, says = {}, 0, {}
    local run = setmetatable({}, { __index = function(_, key) return function()
        n = n + 1
        seen[n] = key
        assert(keys[n] ~= nil, 'more steps than expected: ' .. table.concat(seen, ' '))
        return keys[n] and { x = 5, y = 0, box = { x = 5, y = 0 }, turn = n } or nil
    end end })
    local to = DpsPlace.walk(place, run, function(a, b) says[#says + 1] = a .. '/' .. b end, only)
    assert(n == #keys, 'fewer steps than expected: ' .. table.concat(seen, ' '))
    return to, table.concat(seen, ' '), table.concat(says, ' ')
end
local function shell(garage) local p = {} DpsPlace.details(p, { kind = 'shell', model = 'a', garage = garage, values = {} }) return p end

local p = shell(true)
local to, seen, says = play(p, { true, true, true })
check('all steps forward', to == 'check' and seen == 'door garage inside' and says == '4/7 5/7 6/7')
to, seen = play(shell(false), { true, true })
check('no garage, no garage step', to == 'check' and seen == 'door inside')
to, seen = play(shell(true), { true, true, false, false, false })
check('Backspace three times goes back to the details', to == 'form' and seen == 'door garage inside garage door')
p = shell(true)
to, seen = play(p, { true, false, true, true, true })
check('one back, then forward again', to == 'check' and seen == 'door garage door garage inside' and p.door.turn == 3)
p = shell(true)
play(p, { true, true, false, false, false })
to, seen = play(p, { true })
check('back at the details nothing is lost: only the entrance is left', to == 'check' and seen == 'inside' and p.door.turn == 1)
to, seen = play(p, { false }, 'door')
check('change one, then Backspace: it stays as it was', to == 'check' and seen == 'door' and p.door.turn == 1)
to = play(p, { true }, 'garage')
check('change one', to == 'check' and p.garage.turn == 1)
DpsPlace.details(p, { kind = 'shell', model = 'b', garage = true, values = {} })
to, seen = play(p, { true })
check('another shell: only its entrance again', to == 'check' and seen == 'inside')
DpsPlace.details(p, { kind = 'shell', model = 'b', garage = false, values = { price = '5' } })
check('another price: nothing to do again', #DpsPlace.missing(p) == 0)
p.lot = { parts = { { a = 0, b = 3 }, { a = 4, b = 9 } } }
DpsPlace.fitLines(p)
check('new lines: the door outside them again, the garage on the second piece stays', p.door == nil and p.garage ~= nil and p.inside ~= nil)
p = {} DpsPlace.details(p, { kind = 'interior', model = 'r', garage = true, values = {} })
to, seen, says = play(p, { true, true })
check('game interior: two steps, never a garage', to == 'check' and seen == 'door inside' and says == '3/5 4/5')
p = {} DpsPlace.details(p, { kind = 'building', garage = true, values = {} })
to, seen = play(p, { true, false, true, true, true })
check('building: doors, outline, garage, back once', to == 'check' and seen == 'doors outline doors outline garage')
print(bad == 0 and 'ALL PASS' or bad .. ' FAILED')
os.exit(bad == 0 and 0 or 1)
