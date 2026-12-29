-- The entrance box: where people point to use a front door. The agent looks at the door and a
-- see-through box stands on it, flat against the wall. They hold it there, size and turn it, stand
-- where people should come out, and save. The server checks it (entranceOf in server/realtor.lua).

local HOLD, LEAVE, SAVE, TALLER = 38, 177, 191, 21   -- E, Backspace, Enter, Shift
local LEFT, RIGHT = 44, 26                           -- Q, C
local UP, DOWN = 241, 242                            -- the mouse wheel
local OFF = { 14, 15, 16, 17, 26, 37, 44, 99, 100, 241, 242 }   -- what those keys do in the game
local DEEP = 1.5                                     -- metres the box goes through the wall, half on each side
local REACH = 4.0                                    -- metres from the box a person may come out

local function wrap(h) return h % 360.0 end

---Where the player looks: the spot, and the way the surface there faces.
local function look()
    local from, rot = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local x, z = math.rad(rot.x), math.rad(rot.z)
    local to = from + vec3(-math.sin(z) * math.cos(x), math.cos(z) * math.cos(x), math.sin(x)) * 14.0
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 | 16, cache.ped, 4)
    local _, hit, at, normal = GetShapeTestResult(ray)
    if hit ~= 1 and hit ~= true then return nil end
    return at, normal
end

local function corners(b)
    local h, w, d, t = math.rad(b.h), b.w / 2, b.d / 2, b.t / 2
    local rx, ry, fx, fy = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
    local out = {}
    for i, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
        local x, y = b.x + rx * w * s[1] + fx * d * s[2], b.y + ry * w * s[1] + fy * d * s[2]
        out[i], out[i + 4] = vec3(x, y, b.z - t), vec3(x, y, b.z + t)
    end
    return out
end

local function face(a, b, c, d, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, r, g, bl, al)
    DrawPoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, r, g, bl, al)
    DrawPoly(c.x, c.y, c.z, d.x, d.y, d.z, a.x, a.y, a.z, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, d.x, d.y, d.z, c.x, c.y, c.z, r, g, bl, al)
end

local function drawBox(b, bad)
    local c = corners(b)
    local r, g, bl = 242, 234, 217
    if bad then r, g, bl = 229, 56, 59 end
    face(c[1], c[2], c[3], c[4], r, g, bl, 45)
    face(c[5], c[6], c[7], c[8], r, g, bl, 45)
    for i = 1, 4 do
        local n = i % 4 + 1
        face(c[i], c[n], c[n + 4], c[i + 4], r, g, bl, 45)
        DrawLine(c[i].x, c[i].y, c[i].z, c[n].x, c[n].y, c[n].z, r, g, bl, 230)
        DrawLine(c[i + 4].x, c[i + 4].y, c[i + 4].z, c[n + 4].x, c[n + 4].y, c[n + 4].z, r, g, bl, 230)
        DrawLine(c[i].x, c[i].y, c[i].z, c[i + 4].x, c[i + 4].y, c[i + 4].z, r, g, bl, 230)
    end
end

---Sets the entrance box of a home. Returns where people come out { x, y, z, h, box }, facing the
---door, or nil when it was left.
---parts: the property lines, or nil for a home that has none. was: the box it has now, for its size.
function DpsMarkEntrance(parts, was)
    local wide, tall = was and was.w or 1.6, was and was.t or 2.6
    local box, held, turn, shown, out = nil, false, 0.0, nil, nil
    if parts then DpsLotShow('marking', parts) end
    while true do
        Wait(0)
        for i = 1, #OFF do DisableControlAction(0, OFF[i], true) end
        local me = GetEntityCoords(cache.ped)

        if not held then
            local at, n = look()
            if at then
                -- a wall gives the way the box faces. Looking at the ground keeps the way it had.
                local h = box and box.wall or GetEntityHeading(cache.ped)
                if math.abs(n.z) < 0.7 then h = wrap(math.deg(math.atan(n.x, -n.y))) end
                -- it stands on the ground in front of the wall
                local ok, z = GetGroundZFor_3dCoord(at.x + n.x * 0.4, at.y + n.y * 0.4, at.z + 0.3, false)
                if not ok or math.abs(z - at.z) > 4.0 then z = me.z - 1.0 end
                box = { x = at.x, y = at.y, ground = z, wall = h, d = DEEP }
            else
                box = nil
            end
        end

        local by = (IsDisabledControlJustPressed(0, UP) and 1 or 0) - (IsDisabledControlJustPressed(0, DOWN) and 1 or 0)
        if by ~= 0 then
            if IsControlPressed(0, TALLER) then tall = math.max(1.5, math.min(5.0, tall + by * 0.1))
            else wide = math.max(0.8, math.min(6.0, wide + by * 0.1)) end
        end
        if IsDisabledControlPressed(0, LEFT) then turn = turn + GetFrameTime() * 40.0 end
        if IsDisabledControlPressed(0, RIGHT) then turn = turn - GetFrameTime() * 40.0 end

        local why
        if box then
            box.h, box.w, box.t = wrap(box.wall + turn), wide, tall
            box.z = box.ground + tall / 2
            if parts and not DpsLot.has(parts[1], box.x, box.y, 0.5) then why = 'the box is outside the property lines'
            elseif held and parts and not DpsLot.has(parts[1], me.x, me.y, 0.5) then why = 'you are outside the property lines'
            elseif held and #(vec2(me.x, me.y) - vec2(box.x, box.y)) > REACH then why = 'stand closer to the box'
            elseif held and math.abs(me.z - box.z) > REACH then why = 'stand level with the box' end
            drawBox(box, why ~= nil)
        end

        local text
        if not held then
            text = 'Front door: look at the door  |  [E] hold the box there  [Backspace] back'
            if not box then text = 'Front door: walk up and look at the door  |  [Backspace] back' end
        else
            text = '[Wheel] wider  [Shift + Wheel] taller  [Q] [C] turn  [E] move it  |  Stand where people come out, then [Enter] save  [Backspace] let go'
        end
        if why then text = ('Not here: %s  |  %s'):format(why, held and '[Backspace] let go of the box' or '[Backspace] back') end
        if text ~= shown then
            shown = text
            lib.showTextUI(text)
        end

        if IsControlJustReleased(0, HOLD) and box and (held or not why) then
            held = not held
            if held then turn = 0.0 end
        elseif IsControlJustReleased(0, SAVE) and held and not why then
            -- facing the door the way the box does: they may stand right in the doorway
            out = { x = me.x, y = me.y, z = me.z, h = box.h,
                box = { x = box.x, y = box.y, z = box.z, h = box.h, w = box.w, t = box.t } }
            break
        elseif IsControlJustReleased(0, LEAVE) then
            if not held then break end
            held = false
        end
    end
    lib.hideTextUI()
    DpsLotShow('marking', nil)
    return out
end
