-- A plan: the walls, floors and stairs somebody drew inside an empty box shell. It is drawn on a grid
-- of squares, one building piece wide, so everything meets. The sums are here for both sides: the
-- client draws with them, and the server checks every plan with them before it is saved.
--
--   set    = the building pieces it is made of, one of DpsPlan.SETS. A plan never mixes them: they
--            have different sizes. A plan without one is from before there were two, and is 'qs'
--   walls  = { { l, a, c, r, s, m }, ... }  floor, way (0 across, 1 along), column, row, shape, material
--            across: under square c, on line r (0 is the bottom edge). along: beside square r, on line c
--            m is the look of both sides. b, if there is one, is the look of the high side: the side of
--            the higher row or column. t is the style of a window or a doorway, from 2 up (DpsPlan.STYLES)
--            A doorway of the 10 ft walls can have e = true, a frame, and d, a door (DpsPlan.DOORS)
--   floors = { { l, c, r, m }, ... }
--   ceilings = the same, over the square. Their material can also be a finished ceiling (DpsCeilings)
--   stairs = { { l, c, r, d }, ... }        the square you step in from, and the way up:
--            0 to a lower row, 1 to a higher column, 2 to a higher row, 3 to a lower column
--   names  = { { l, c, r, w, h, n }, ... }  what a room is called on the plan, over so many squares.
--            Only for reading the plan: nothing is put up for it

DpsPlan = {
    -- cell: a piece, side to side. level: one floor up, a wall and the floor piece on top of it
    SETS = {
        qs = { name = '12 ft walls', cell = 2.085, level = 3.66 },
        -- spare: room between the outside walls and the shell. A window has its view that far behind it
        kq = { name = '10 ft walls', cell = 2.0, level = 3.05, spare = 0.9 },
    },
    SET = 'qs',
    MOST = 600,         -- pieces in one home. 377 props and 114 pieces cost 11 of 163 fps on the test PC
    LOOKS = 60,         -- different materials at once, for walls and for floors
    WALL = 'plaster_white',
    FLOOR = 'wood_oak',
    CEILING = 'plaster_white',
    -- the empty shells to try things in: how big, and the most floors with their full height
    SIZES = {
        { id = 'small', name = 'Small', floors = 1 },
        { id = 'medium', name = 'Medium', floors = 2 },
        { id = 'large', name = 'Large', floors = 3 },
        { id = 'extra_large', name = 'Extra large', floors = 3 },
    },
    -- the styles of an opening, for each set. The number of the style is what a plan keeps
    STYLES = {
        qs = {},
        kq = { wallhole = { '1', '2', '3', '4', '5', '6' }, doorway = { 'Square', 'Arch' } },
    },
    -- doors that swing, for a square doorway of the 10 ft walls. All are 1.3 by 2.3 m, and come with the game
    DOORS = {
        { id = 'white', name = 'White', color = '#d9d5cb', model = 'v_ilev_fh_door02' },
        { id = 'white_glass', name = 'White, glass', color = '#cfd6d6', model = 'v_ilev_fh_door4' },
        { id = 'dark', name = 'Dark wood', color = '#4a3021', model = 'v_ilev_mm_door' },
        { id = 'dark_window', name = 'Dark, window', color = '#5a3b28', model = 'v_ilev_ph_gendoor' },
        { id = 'light_window', name = 'Light, frosted', color = '#b08a5b', model = 'v_ilev_gc_door02' },
        { id = 'inset', name = 'Wood, inset', color = '#7d5a3c', model = 'v_ilev_housedoor1' },
        { id = 'black', name = 'Black', color = '#22242a', model = 'v_ilev_dev_door' },
        { id = 'modern', name = 'Modern wood', color = '#7b4630', model = 'apa_p_mp_door_apart_door' },
        { id = 'modern_black', name = 'Modern black', color = '#2b2826', model = 'apa_p_mp_door_apart_door_black' },
        { id = 'front', name = 'Front door', color = '#6f6a5e', model = 'v_ilev_fa_frontdoor' },
    },
    NAMES = 60,         -- names of rooms in one home
    -- shells that are plain boxes: the name of the model starts with one of these
    BOXES = { 'k4_box_' },
}

-- for a design, which belongs to no shell yet
DpsPlan.ANY = {}
local DOOR = {}   -- door id -> model
for _, d in ipairs(DpsPlan.DOORS) do DOOR[d.id] = d.model end
for id in pairs(DpsPlan.SETS) do DpsPlan.ANY[id] = { cols = 40, rows = 40, levels = 4 } end

local WALL_FOOT = 1.111      -- qs: a wall's middle is this far above its foot
local FLOOR_TOP = 0.03       -- qs: a floor piece stands this far out of the shell's own floor
local STAIR_FOOT = 1.02      -- qs: a staircase's middle is this far above its foot
local STAIR_BACK = 2.204     -- qs: and this far from the edge of its top step
local KQ_FOOT = 0.02         -- kq: every piece stands this far over the shell's own floor
local KQ_BACK = 0.9625       -- kq: a wall is this far from the middle of its piece, on the side away from the room
local QS_CEILING = 3.56      -- qs: a ceiling hangs this far over the floor. It is a floor piece upside down
local KQ_CEILING = 2.99      -- kq: the same
local KQ_READY = -0.03       -- kq: a finished ceiling has its height in the model, and hangs this much lower
local ROOF = 0.25            -- a ceiling stays this far under the top of the shell, in a shell with one low floor
local HEADROOM = 3.0         -- what a top floor needs under the shell's roof
local SECOND = 0.005         -- the wall with the look of the other side stands this far in front of the first. A frame has to stay in front of it
local SHAPES = { wall = true, doorway = true, wallhole = true, halfwall = true, quarterwall = true }
local WAY = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

function DpsPlan.isBox(model)
    for _, start in ipairs(DpsPlan.BOXES) do
        if type(model) == 'string' and model:sub(1, #start) == start then return true end
    end
    return false
end

---How many squares and floors fit in a shell of this size, in metres, for each set.
---@return table<string, { cols: integer, rows: integer, levels: integer }>
function DpsPlan.sizes(w, d, h)
    local out = {}
    for id, set in pairs(DpsPlan.SETS) do
        out[id] = {
            cols = math.max(1, math.floor((w - (set.spare or 0.0)) / set.cell)),
            rows = math.max(1, math.floor((d - (set.spare or 0.0)) / set.cell)),
            levels = math.max(1, math.floor((h - 0.3 - HEADROOM) / set.level) + 1),
        }
    end
    return out
end

local function whole(v, low, high)
    return type(v) == 'number' and v == math.floor(v) and v >= low and v <= high and math.floor(v) or nil
end

local function material(id)
    return type(id) == 'string' and DpsMaterialById[id] and id or nil
end

---Reads a plan somebody sent. Everything in it is checked and copied.
---@return table? plan, string? why
function DpsPlan.read(raw, sizes)
    if type(raw) ~= 'table' or type(raw.walls) ~= 'table' or type(raw.floors) ~= 'table' or type(raw.stairs) ~= 'table' then
        return nil, 'that is not a plan'
    end
    -- a plan from before there were ceilings has none
    local ceilings = raw.ceilings == nil and {} or raw.ceilings
    local names = raw.names == nil and {} or raw.names
    if type(ceilings) ~= 'table' or type(names) ~= 'table' or #names > DpsPlan.NAMES then return nil, 'that is not a plan' end
    if #raw.walls + #raw.floors + #raw.stairs + #ceilings > DpsPlan.MOST then return nil, ('a home can have %d pieces'):format(DpsPlan.MOST) end

    local set = raw.set == nil and DpsPlan.SET or raw.set
    local size = type(set) == 'string' and sizes[set]
    if not size then return nil, 'that set of pieces is not here' end

    local plan, used, holes = { set = set, walls = {}, floors = {}, stairs = {}, ceilings = {}, names = {} }, {}, {}
    local function once(key)
        if used[key] then return false end
        used[key] = true
        return true
    end

    for _, p in ipairs(raw.stairs) do
        if type(p) ~= 'table' then return nil, 'a staircase is wrong' end
        local l, c, r, d = whole(p.l, 1, size.levels - 1), whole(p.c, 1, size.cols), whole(p.r, 1, size.rows), whole(p.d, 0, 3)
        if not (l and c and r and d) then return nil, 'a staircase is outside the home' end
        local w = WAY[d]
        -- the square after the top step has to be there too
        if not whole(c + w[1] * 2, 1, size.cols) or not whole(r + w[2] * 2, 1, size.rows) then return nil, 'the stairs have nowhere to arrive' end
        for i = 0, 1 do
            local at = ('%d:%d:%d'):format(l, c + w[1] * i, r + w[2] * i)
            if not once('s' .. at) then return nil, 'two staircases are in one place' end
            holes[('%d:%d:%d'):format(l + 1, c + w[1] * i, r + w[2] * i)] = true
        end
        plan.stairs[#plan.stairs + 1] = { l = l, c = c, r = r, d = d }
    end
    for _, p in ipairs(raw.floors) do
        if type(p) ~= 'table' then return nil, 'a floor is wrong' end
        local l, c, r, m = whole(p.l, 1, size.levels), whole(p.c, 1, size.cols), whole(p.r, 1, size.rows), material(p.m)
        if not (l and c and r and m) then return nil, 'a floor is outside the home' end
        local at = ('%d:%d:%d'):format(l, c, r)
        if holes[at] then return nil, 'a floor is over the stairs' end
        if not once('f' .. at) then return nil, 'two floors are in one place' end
        plan.floors[#plan.floors + 1] = { l = l, c = c, r = r, m = m }
    end
    for _, p in ipairs(ceilings) do
        if type(p) ~= 'table' then return nil, 'a ceiling is wrong' end
        local l, c, r = whole(p.l, 1, size.levels), whole(p.c, 1, size.cols), whole(p.r, 1, size.rows)
        local m = material(p.m) or set == 'kq' and type(p.m) == 'string' and DpsCeilingModel[p.m] and p.m or nil
        if not (l and c and r and m) then return nil, 'a ceiling is outside the home' end
        local at = ('%d:%d:%d'):format(l, c, r)
        if used['s' .. at] then return nil, 'a ceiling is over the stairs' end
        if not once('c' .. at) then return nil, 'two ceilings are in one place' end
        plan.ceilings[#plan.ceilings + 1] = { l = l, c = c, r = r, m = m }
    end
    for _, p in ipairs(raw.walls) do
        if type(p) ~= 'table' then return nil, 'a wall is wrong' end
        local a = whole(p.a, 0, 1)
        local l = whole(p.l, 1, size.levels)
        local c = a and whole(p.c, a == 0 and 1 or 0, size.cols)
        local r = a and whole(p.r, a == 0 and 0 or 1, size.rows)
        local m = material(p.m)
        if not (l and c and r and m and SHAPES[p.s]) then return nil, 'a wall is outside the home' end
        if not once(('w%d:%d:%d:%d'):format(l, a, c, r)) then return nil, 'two walls are in one place' end
        local b = material(p.b)
        if p.b ~= nil and not b then return nil, 'a wall has a look that is not here' end
        local styles = DpsPlan.STYLES[set][p.s]
        local t = styles and whole(p.t, 2, #styles) or nil   -- the first style is not written down
        local way = set == 'kq' and p.s == 'doorway'
        plan.walls[#plan.walls + 1] = { l = l, a = a, c = c, r = r, s = p.s, m = m, b = b ~= m and b or nil, t = t,
            e = way and p.e == true or nil, d = way and t == nil and type(p.d) == 'string' and DOOR[p.d] and p.d or nil }
    end
    if DpsPlan.count(plan) > DpsPlan.MOST then return nil, ('a home can have %d pieces'):format(DpsPlan.MOST) end

    for _, p in ipairs(names) do
        if type(p) ~= 'table' then return nil, 'the name of a room is wrong' end
        local l, c, r = whole(p.l, 1, size.levels), whole(p.c, 1, size.cols), whole(p.r, 1, size.rows)
        local w = c and whole(p.w, 1, size.cols - c + 1)
        local h = r and whole(p.h, 1, size.rows - r + 1)
        if not (l and w and h) or type(p.n) ~= 'string' or #p.n > 20 or not p.n:match('^[%w%- ]+$') then return nil, 'the name of a room is wrong' end
        plan.names[#plan.names + 1] = { l = l, c = c, r = r, w = w, h = h, n = p.n }
    end

    -- floors and ceilings are the same pieces, so they share their looks
    for name, kinds in pairs({ walls = { plan.walls }, ['floors and ceilings'] = { plan.floors, plan.ceilings } }) do
        local n, seen = 0, {}
        for _, pieces in ipairs(kinds) do
            for _, p in ipairs(pieces) do
                if not seen[p.m] and DpsMaterialById[p.m] then seen[p.m] = true; n = n + 1 end
                if p.b and not seen[p.b] then seen[p.b] = true; n = n + 1 end
            end
        end
        if n > DpsPlan.LOOKS then return nil, ('a home can have %d different %s'):format(DpsPlan.LOOKS, name) end
    end
    return plan
end

---How many pieces a plan has. A wall with another look on its other side is two, and a door and the
---frame round a doorway count as well.
function DpsPlan.count(plan)
    local n = #plan.walls + #plan.floors + #plan.stairs + #plan.ceilings
    for _, p in ipairs(plan.walls) do n = n + (p.b and 1 or 0) + (p.d and 1 or 0) + (p.e and 1 or 0) end
    return n
end

---Is this the same house, with only other looks? Walls, openings, floors and stairs have to stand where
---they stood. Looks, styles and ceilings may differ.
function DpsPlan.sameHouse(a, b)
    if a.set ~= b.set or #a.walls ~= #b.walls or #a.floors ~= #b.floors or #a.stairs ~= #b.stairs then return false end
    local there = {}
    for _, p in ipairs(a.walls) do there[('w%d:%d:%d:%d:%s'):format(p.l, p.a, p.c, p.r, p.s)] = true end
    for _, p in ipairs(a.floors) do there[('f%d:%d:%d'):format(p.l, p.c, p.r)] = true end
    for _, p in ipairs(a.stairs) do there[('s%d:%d:%d:%d'):format(p.l, p.c, p.r, p.d)] = true end
    for _, p in ipairs(b.walls) do if not there[('w%d:%d:%d:%d:%s'):format(p.l, p.a, p.c, p.r, p.s)] then return false end end
    for _, p in ipairs(b.floors) do if not there[('f%d:%d:%d'):format(p.l, p.c, p.r)] then return false end end
    for _, p in ipairs(b.stairs) do if not there[('s%d:%d:%d:%d'):format(p.l, p.c, p.r, p.d)] then return false end end
    return true
end

---The smallest shell a plan fits in, in squares of its own set.
---@return { set: string, cols: integer, rows: integer, levels: integer }
function DpsPlan.needs(plan)
    local n = { set = plan.set, cols = 1, rows = 1, levels = 1 }
    local function reach(c, r, l)
        n.cols, n.rows, n.levels = math.max(n.cols, c), math.max(n.rows, r), math.max(n.levels, l)
    end
    for _, p in ipairs(plan.walls) do reach(p.c, p.r, p.l) end
    for _, p in ipairs(plan.floors) do reach(p.c, p.r, p.l) end
    for _, p in ipairs(plan.ceilings) do reach(p.c, p.r, p.l) end
    for _, p in ipairs(plan.stairs) do
        reach(p.c, p.r, p.l + 1)
        reach(p.c + WAY[p.d][1] * 2, p.r + WAY[p.d][2] * 2, p.l + 1)
    end
    return n
end

---The kq pieces. A wall stands on one side of its piece and the piece is in the room, so every wall
---has to know which side the room is: the side with a floor. With a floor on both sides, or on none,
---it is the side nearest the middle.
---A window is two pieces: the wall with the hole, and the frame. The frame has a view behind it, and
---with a floor on both sides it is one that can be looked through ('open').
local function kqPieces(plan, size)
    local out, floor = {}, {}
    local CELL, LEVEL = DpsPlan.SETS.kq.cell, DpsPlan.SETS.kq.level
    local left, front = -size.cols * CELL / 2, -size.rows * CELL / 2
    local function foot(l) return (l - 1) * LEVEL + KQ_FOOT end
    for _, p in ipairs(plan.floors) do
        floor[('%d:%d:%d'):format(p.l, p.c, p.r)] = true
        out[#out + 1] = { key = ('f%d:%d:%d'):format(p.l, p.c, p.r), l = p.l, kind = 'floor', shape = 'floor', m = p.m,
            x = left + (p.c - 0.5) * CELL, y = front + (p.r - 0.5) * CELL, z = foot(p.l), h = 0.0 }
    end
    for _, p in ipairs(plan.stairs) do
        out[#out + 1] = { key = ('s%d:%d:%d:%d'):format(p.l, p.c, p.r, p.d), l = p.l, kind = 'stairs', shape = 'stairs',
            x = left + (p.c - 0.5) * CELL, y = front + (p.r - 0.5) * CELL, z = foot(p.l), h = (p.d * 90.0 + 180.0) % 360.0 }
    end
    for _, p in ipairs(plan.walls) do
        local across = p.a == 0
        local low = floor[('%d:%d:%d'):format(p.l, p.c, p.r)] == true
        local high = floor[('%d:%d:%d'):format(p.l, across and p.c or p.c + 1, across and p.r + 1 or p.r)] == true
        local line = left + p.c * CELL
        if across then line = front + p.r * CELL end
        local side = low and -1 or 1
        if low == high then side = line > 0 and -1 or 1 end
        local x = across and left + (p.c - 0.5) * CELL or line + side * KQ_BACK
        local y = across and line + side * KQ_BACK or front + (p.r - 0.5) * CELL
        local h = across and (side == 1 and 90.0 or 270.0) or (side == 1 and 0.0 or 180.0)
        local key = ('%d:%d:%d:%d'):format(p.l, p.a, p.c, p.r)
        local shape = p.s == 'doorway' and p.t == 2 and 'arch' or p.s
        out[#out + 1] = { key = 'w' .. key, l = p.l, kind = 'wall', shape = shape, m = p.m, x = x, y = y, z = foot(p.l), h = h }
        if p.b then
            -- the look of the high side: a second wall, turned to that side and a little in front of the first
            local far = line + KQ_BACK + SECOND
            out[#out + 1] = { key = 'b' .. key, l = p.l, kind = 'wall', shape = shape, m = p.b,
                x = across and x or far, y = across and far or y, z = foot(p.l), h = across and 90.0 or 0.0 }
        end
        if p.e then
            out[#out + 1] = { key = 'e' .. key, l = p.l, kind = 'frame', shape = 'frame', model = shape == 'arch' and 'kq_sb_archframe_1' or 'kq_sb_doorframe_1',
                x = x, y = y, z = foot(p.l), h = h }
        end
        if p.d then
            -- this is the middle of the opening, at its foot. The game measures the door and hangs it there
            out[#out + 1] = { key = 'd' .. key, l = p.l, kind = 'door', shape = 'door', model = DOOR[p.d],
                x = across and x or line, y = across and line or y, z = foot(p.l), h = across and 0.0 or 90.0 }
        end
        if p.s == 'wallhole' then
            out[#out + 1] = { key = 'g' .. key, l = p.l, kind = 'window', shape = 'window', style = p.t or 1, open = low and high, x = x, y = y, z = foot(p.l), h = h }
        end
    end
    return out
end

---The ceilings, the same way for both sets: a floor piece upside down, or a finished ceiling.
---A ceiling belongs half a floor up, so the view from above can take it away with the floor over it.
local function hang(out, plan, size, roof)
    local set, kq = DpsPlan.SETS[plan.set], plan.set == 'kq'
    local left, front = -size.cols * set.cell / 2, -size.rows * set.cell / 2
    for _, p in ipairs(plan.ceilings) do
        local ready, foot = DpsCeilingModel[p.m], (p.l - 1) * set.level
        local up = foot + (kq and KQ_FOOT + KQ_CEILING or QS_CEILING)
        local low = roof and math.min(0.0, roof - ROOF - up) or 0.0
        out[#out + 1] = { key = ('c%d:%d:%d'):format(p.l, p.c, p.r), l = p.l + 0.5, kind = 'floor', shape = 'floor', model = ready,
            m = not ready and p.m or nil, flip = not ready, x = left + (p.c - 0.5) * set.cell, y = front + (p.r - 0.5) * set.cell,
            z = (ready and foot + KQ_FOOT + KQ_READY or up) + low, h = 0.0 }
    end
    return out
end

---The pieces of a plan, each with its place measured from the middle of the shell's floor.
---model: a piece that has only one look. flip: it hangs upside down.
---@param roof? number how high the top of the shell is over its floor
---@return { key: string, l: number, kind: 'wall'|'floor'|'stairs'|'window'|'frame'|'door', style: integer?, shape: string, model: string?, m: string?, flip: boolean?, open: boolean?, x: number, y: number, z: number, h: number }[]
function DpsPlan.pieces(plan, sizes, roof)
    local size = sizes[plan.set]
    if plan.set == 'kq' then return hang(kqPieces(plan, size), plan, size, roof) end
    local out = {}
    local CELL, LEVEL = DpsPlan.SETS.qs.cell, DpsPlan.SETS.qs.level
    local left, front = -size.cols * CELL / 2, -size.rows * CELL / 2
    for _, p in ipairs(plan.floors) do
        out[#out + 1] = { key = ('f%d:%d:%d'):format(p.l, p.c, p.r), l = p.l, kind = 'floor', shape = 'floor', m = p.m,
            x = left + (p.c - 0.5) * CELL, y = front + (p.r - 0.5) * CELL, z = (p.l - 1) * LEVEL + FLOOR_TOP, h = 0.0 }
    end
    for _, p in ipairs(plan.stairs) do
        local w = WAY[p.d]
        local far = 1.5 * CELL - STAIR_BACK
        out[#out + 1] = { key = ('s%d:%d:%d:%d'):format(p.l, p.c, p.r, p.d), l = p.l, kind = 'stairs', shape = 'stairs',
            x = left + (p.c - 0.5) * CELL + w[1] * far, y = front + (p.r - 0.5) * CELL + w[2] * far,
            z = (p.l - 1) * LEVEL + FLOOR_TOP + STAIR_FOOT, h = p.d * 90.0 }
    end
    for _, p in ipairs(plan.walls) do
        out[#out + 1] = { key = ('w%d:%d:%d:%d'):format(p.l, p.a, p.c, p.r), l = p.l, kind = 'wall', shape = p.s, m = p.m,
            x = left + (p.a == 0 and p.c - 0.5 or p.c) * CELL, y = front + (p.a == 0 and p.r or p.r - 0.5) * CELL,
            z = (p.l - 1) * LEVEL + WALL_FOOT, h = p.a * 90.0 }
        if p.b then
            local first = out[#out]
            out[#out + 1] = { key = 'b' .. first.key:sub(2), l = p.l, kind = 'wall', shape = p.s, m = p.b,
                x = first.x + (p.a == 0 and 0.0 or SECOND), y = first.y + (p.a == 0 and SECOND or 0.0), z = first.z, h = first.h }
        end
    end
    return hang(out, plan, size, roof)
end
