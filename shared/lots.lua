-- Property lines: the sums. A lot is a list of parts. The first part is the property itself, a
-- second one is a small piece of land away from it, for a garage. A part is a list of corners
-- { x, y, z }. Lines are flat, like a map: only x and y count here.
-- The client uses this while a lot is drawn, the server to check it.

DpsLot = {}

DpsLot.MAX_CORNERS = 40
DpsLot.MAX_PARTS = 2
local TOUCH = 0.25      -- two lots may share a line: this much overlap, in metres, is still touching

local function toLine(px, py, a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    local len = dx * dx + dy * dy
    local t = len > 0 and math.max(0.0, math.min(1.0, ((px - a.x) * dx + (py - a.y) * dy) / len)) or 0.0
    local x, y = a.x + dx * t, a.y + dy * t
    return math.sqrt((px - x) ^ 2 + (py - y) ^ 2), x, y
end

---How far a spot is from the nearest line of a part, and the spot on that line.
function DpsLot.toEdge(points, x, y)
    local best, bx, by = math.huge, x, y
    for i, a in ipairs(points) do
        local d, ex, ey = toLine(x, y, a, points[i % #points + 1])
        if d < best then best, bx, by = d, ex, ey end
    end
    return best, bx, by
end

local function within(points, x, y)
    local inside = false
    local j = #points
    for i = 1, #points do
        local a, b = points[i], points[j]
        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then inside = not inside end
        j = i
    end
    return inside
end

---Is a spot in a part? slack: how many metres outside its lines still counts.
function DpsLot.has(points, x, y, slack)
    return within(points, x, y) or (slack ~= nil and DpsLot.toEdge(points, x, y) <= slack)
end

---Is a spot in any part of a lot?
function DpsLot.hasAny(parts, x, y, slack)
    for _, points in ipairs(parts) do
        if DpsLot.has(points, x, y, slack) then return true end
    end
    return false
end

---Land in square metres.
function DpsLot.area(points)
    local sum = 0.0
    for i, a in ipairs(points) do
        local b = points[i % #points + 1]
        sum = sum + a.x * b.y - b.x * a.y
    end
    return math.abs(sum) / 2
end

---The longest distance between two corners of a lot, all its parts together.
function DpsLot.across(parts)
    local all, most = {}, 0.0
    for _, points in ipairs(parts) do
        for _, p in ipairs(points) do all[#all + 1] = p end
    end
    for i = 1, #all do
        for j = i + 1, #all do
            most = math.max(most, math.sqrt((all[i].x - all[j].x) ^ 2 + (all[i].y - all[j].y) ^ 2))
        end
    end
    return most
end

---Where the line a-b meets the line c-d, as a share of a-b. Nil when they do not meet.
local function meet(a, b, c, d)
    local rx, ry, sx, sy = b.x - a.x, b.y - a.y, d.x - c.x, d.y - c.y
    local cross = rx * sy - ry * sx
    if math.abs(cross) < 1e-9 then return nil end
    local t = ((c.x - a.x) * sy - (c.y - a.y) * sx) / cross
    local u = ((c.x - a.x) * ry - (c.y - a.y) * rx) / cross
    if t < 0 or t > 1 or u < 0 or u > 1 then return nil end
    return t
end

---Do the lines of one part cross or touch each other?
function DpsLot.twisted(points)
    local n = #points
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        for j = i + 1, n do
            local c, d = points[j], points[j % n + 1]
            if j == i + 1 or (i == 1 and j == n) then
                -- neighbours share a corner: they may not fold back over each other
                local shared = j == i + 1 and b or a
                local p, q = j == i + 1 and a or b, j == i + 1 and d or c
                local ux, uy, vx, vy = p.x - shared.x, p.y - shared.y, q.x - shared.x, q.y - shared.y
                if math.abs(ux * vy - uy * vx) < 1e-6 and ux * vx + uy * vy > 0 then return true end
            elseif meet(a, b, c, d) then
                return true
            end
        end
    end
    return false
end

---A spot well inside a part: the middle of its widest slice.
local function middle(points)
    local ys = {}
    for i, p in ipairs(points) do ys[i] = p.y end
    table.sort(ys)
    local best, bx, by = 0.0, nil, nil
    for i = 1, #ys - 1 do
        if ys[i + 1] - ys[i] > 1e-6 then
            local y, xs = (ys[i] + ys[i + 1]) / 2, {}
            for k, a in ipairs(points) do
                local b = points[k % #points + 1]
                if (a.y > y) ~= (b.y > y) then xs[#xs + 1] = (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x end
            end
            table.sort(xs)
            for k = 1, #xs - 1, 2 do
                local wide = math.min(xs[k + 1] - xs[k], ys[i + 1] - ys[i])
                if wide > best then best, bx, by = wide, (xs[k] + xs[k + 1]) / 2, y end
            end
        end
    end
    return bx, by
end

local function deep(points, x, y)
    return within(points, x, y) and DpsLot.toEdge(points, x, y) > TOUCH
end

---Does any of a's outline, or its middle, lie inside b?
local function reaches(a, b)
    for i, p in ipairs(a) do
        local q = a[i % #a + 1]
        if deep(b, p.x, p.y) then return true end
        local cuts = { 0.0, 1.0 }
        for k, c in ipairs(b) do
            local t = meet(p, q, c, b[k % #b + 1])
            if t then cuts[#cuts + 1] = t end
        end
        table.sort(cuts)
        for k = 1, #cuts - 1 do
            local t = (cuts[k] + cuts[k + 1]) / 2
            if deep(b, p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t) then return true end
        end
    end
    local x, y = middle(a)
    return x ~= nil and deep(b, x, y)
end

---Do two parts lie over each other? Sharing a line is allowed.
function DpsLot.overlap(a, b)
    return reaches(a, b) or reaches(b, a)
end

---The lines on their own, without the neighbours. Returns nil when they are good, or what is wrong.
function DpsLot.wrong(parts)
    for i, points in ipairs(parts) do
        if #points < 3 then return 'mark at least three corners' end
        if DpsLot.twisted(points) then return 'the lines cross themselves' end
        if DpsLot.area(points) < 10.0 then return 'that piece of land is too small' end
        for j = 1, i - 1 do
            if DpsLot.overlap(points, parts[j]) then return 'the two pieces of land cross' end
        end
    end
    if DpsLot.across(parts) > Config.LotMax then return ('the property is over %d feet across'):format(math.floor(Config.LotMax * 3.281 + 0.5)) end
    return nil
end
