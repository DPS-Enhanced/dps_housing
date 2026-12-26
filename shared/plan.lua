-- A plan: the walls, floors and stairs somebody drew inside an empty box shell. It is drawn on a grid
-- of squares, one building piece wide, so everything meets. The sums are here for both sides: the
-- client draws with them, and the server checks every plan with them before it is saved.
--
--   set    = the building pieces it is made of, one of DpsPlan.SETS. A plan never mixes them: they
--            have different sizes. A plan without one is from before there were two, and is 'qs'
--   walls  = { { l, a, c, r, s, m }, ... }  floor, way (0 across, 1 along), column, row, shape, material
--            across: under square c, on line r (0 is the bottom edge). along: beside square r, on line c
--   floors = { { l, c, r, m }, ... }
--   stairs = { { l, c, r, d }, ... }        the square you step in from, and the way up:
--            0 to a lower row, 1 to a higher column, 2 to a higher row, 3 to a lower column

DpsPlan = {
    -- cell: a piece, side to side. level: one floor up, a wall and the floor piece on top of it
    SETS = {
        qs = { name = '12 ft walls', cell = 2.085, level = 3.66 },
        kq = { name = '10 ft walls', cell = 2.0, level = 3.05 },
    },
    SET = 'qs',
    MOST = 400,         -- pieces in one home. 377 props and 114 pieces cost 11 of 163 fps on the test PC
    LOOKS = 60,         -- different materials at once, for walls and for floors
    WALL = 'plaster_white',
    FLOOR = 'wood_oak',
    -- shells that are plain boxes: the name of the model starts with one of these
    BOXES = { 'k4_box_' },
}

-- for a design, which belongs to no shell yet
DpsPlan.ANY = {}
for id in pairs(DpsPlan.SETS) do DpsPlan.ANY[id] = { cols = 40, rows = 40, levels = 4 } end

local WALL_FOOT = 1.111      -- qs: a wall's middle is this far above its foot
local FLOOR_TOP = 0.03       -- qs: a floor piece stands this far out of the shell's own floor
local STAIR_FOOT = 1.02      -- qs: a staircase's middle is this far above its foot
local STAIR_BACK = 2.204     -- qs: and this far from the edge of its top step
local KQ_FOOT = 0.02         -- kq: every piece stands this far over the shell's own floor
local KQ_BACK = 0.9625       -- kq: a wall is this far from the middle of its piece, on the side away from the room
local HEADROOM = 2.2         -- the least a top floor needs under the shell's ceiling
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
            cols = math.max(1, math.floor(w / set.cell)),
            rows = math.max(1, math.floor(d / set.cell)),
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
    if #raw.walls + #raw.floors + #raw.stairs > DpsPlan.MOST then return nil, ('a home can have %d pieces'):format(DpsPlan.MOST) end

    local set = raw.set == nil and DpsPlan.SET or raw.set
    local size = type(set) == 'string' and sizes[set]
    if not size then return nil, 'that set of pieces is not here' end

    local plan, used, holes = { set = set, walls = {}, floors = {}, stairs = {} }, {}, {}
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
    for _, p in ipairs(raw.walls) do
        if type(p) ~= 'table' then return nil, 'a wall is wrong' end
        local a = whole(p.a, 0, 1)
        local l = whole(p.l, 1, size.levels)
        local c = a and whole(p.c, a == 0 and 1 or 0, size.cols)
        local r = a and whole(p.r, a == 0 and 0 or 1, size.rows)
        local m = material(p.m)
        if not (l and c and r and m and SHAPES[p.s]) then return nil, 'a wall is outside the home' end
        if not once(('w%d:%d:%d:%d'):format(l, a, c, r)) then return nil, 'two walls are in one place' end
        plan.walls[#plan.walls + 1] = { l = l, a = a, c = c, r = r, s = p.s, m = m }
    end

    for _, kind in ipairs({ 'walls', 'floors' }) do
        local n, seen = 0, {}
        for _, p in ipairs(plan[kind]) do
            if not seen[p.m] then seen[p.m] = true; n = n + 1 end
        end
        if n > DpsPlan.LOOKS then return nil, ('a home can have %d different %s'):format(DpsPlan.LOOKS, kind) end
    end
    return plan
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
        out[#out + 1] = { key = 'w' .. key, l = p.l, kind = 'wall', shape = p.s, m = p.m, x = x, y = y, z = foot(p.l), h = h }
        if p.s == 'wallhole' then
            out[#out + 1] = { key = 'g' .. key, l = p.l, kind = 'window', shape = 'window', open = low and high, x = x, y = y, z = foot(p.l), h = h }
        end
    end
    return out
end

---The pieces of a plan, each with its place measured from the middle of the shell's floor.
---@return { key: string, l: integer, kind: 'wall'|'floor'|'stairs'|'window', shape: string, m: string?, open: boolean?, x: number, y: number, z: number, h: number }[]
function DpsPlan.pieces(plan, sizes)
    local size = sizes[plan.set]
    if plan.set == 'kq' then return kqPieces(plan, size) end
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
    end
    return out
end
