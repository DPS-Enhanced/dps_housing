-- A plan: the walls, floors and stairs somebody drew inside an empty box shell. It is drawn on a grid
-- of squares, one building piece wide, so everything meets. The sums are here for both sides: the
-- client draws with them, and the server checks every plan with them before it is saved.
--
--   walls  = { { l, a, c, r, s, m }, ... }  floor, way (0 across, 1 along), column, row, shape, material
--            across: under square c, on line r (0 is the bottom edge). along: beside square r, on line c
--   floors = { { l, c, r, m }, ... }
--   stairs = { { l, c, r, d }, ... }        the square you step in from, and the way up:
--            0 to a lower row, 1 to a higher column, 2 to a higher row, 3 to a lower column

DpsPlan = {
    CELL = 2.085,       -- a piece, side to side
    LEVEL = 3.66,       -- one floor up: a wall (3.6) and the floor piece on top of it
    MOST = 400,         -- pieces in one home. 377 props and 114 pieces cost 11 of 163 fps on the test PC
    LOOKS = 60,         -- different materials at once, for walls and for floors
    WALL = 'plaster_white',
    FLOOR = 'wood_oak',
    ANY = { cols = 40, rows = 40, levels = 4 },   -- for a design, which belongs to no shell yet
    -- shells that are plain boxes: the name of the model starts with one of these
    BOXES = { 'k4_box_' },
}

local CELL, LEVEL = DpsPlan.CELL, DpsPlan.LEVEL
local WALL_FOOT = 1.111      -- a wall's middle is this far above its foot
local FLOOR_TOP = 0.03       -- a floor piece stands this far out of the shell's own floor
local STAIR_FOOT = 1.02      -- a staircase's middle is this far above its foot
local STAIR_BACK = 2.204     -- and this far from the edge of its top step
local HEADROOM = 2.2         -- the least a top floor needs under the shell's ceiling
local SHAPES = { wall = true, doorway = true, wallhole = true, halfwall = true, quarterwall = true }
local WAY = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

function DpsPlan.isBox(model)
    for _, start in ipairs(DpsPlan.BOXES) do
        if type(model) == 'string' and model:sub(1, #start) == start then return true end
    end
    return false
end

---How many squares and floors fit in a shell of this size, in metres.
---@return { cols: integer, rows: integer, levels: integer }
function DpsPlan.size(w, d, h)
    return {
        cols = math.max(1, math.floor(w / CELL)),
        rows = math.max(1, math.floor(d / CELL)),
        levels = math.max(1, math.floor((h - 0.3 - HEADROOM) / LEVEL) + 1),
    }
end

local function whole(v, low, high)
    return type(v) == 'number' and v == math.floor(v) and v >= low and v <= high and math.floor(v) or nil
end

local function material(id)
    return type(id) == 'string' and DpsMaterialById[id] and id or nil
end

---Reads a plan somebody sent. Everything in it is checked and copied.
---@return table? plan, string? why
function DpsPlan.read(raw, size)
    if type(raw) ~= 'table' or type(raw.walls) ~= 'table' or type(raw.floors) ~= 'table' or type(raw.stairs) ~= 'table' then
        return nil, 'that is not a plan'
    end
    if #raw.walls + #raw.floors + #raw.stairs > DpsPlan.MOST then return nil, ('a home can have %d pieces'):format(DpsPlan.MOST) end

    local plan, used, holes = { walls = {}, floors = {}, stairs = {} }, {}, {}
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

---The smallest shell a plan fits in.
---@return { cols: integer, rows: integer, levels: integer }
function DpsPlan.needs(plan)
    local n = { cols = 1, rows = 1, levels = 1 }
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

---The pieces of a plan, each with its place measured from the middle of the shell's floor.
---@return { key: string, l: integer, kind: 'wall'|'floor'|'stairs', shape: string, m: string?, x: number, y: number, z: number, h: number }[]
function DpsPlan.pieces(plan, size)
    local out = {}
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
