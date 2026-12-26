-- Property lines, drawn from above. The camera hangs over the place and looks straight down, north
-- up. The screen (html/lots.js) has the mouse and keys: it says where was clicked, and this file
-- finds the ground there, snaps to the neighbours and asks the server if the lines are good.
-- After that the lines can be seen in the world: while a door or garage is marked, and by an owner.

local FOV = 50.0
local TAN = math.tan(math.rad(FOV / 2))
local LOW, HIGH = 25.0, 320.0    -- how close and how far the camera goes, in metres over the ground
local draw                       -- the drawing in hand

---The ground where the pointer is. dx, dy: how far the pointer is from the middle of the screen,
---in metres for each metre the camera is up.
local function groundAt(dx, dy)
    local c = draw.at
    local ray = StartExpensiveSynchronousShapeTestLosProbe(c.x, c.y, c.z, c.x + dx * 1500.0, c.y + dy * 1500.0, c.z - 1500.0, 1, cache.ped, 4)
    local _, hit, at = GetShapeTestResult(ray)
    if hit ~= 1 and hit ~= true then return nil end
    -- the spot may be on a roof: of the floors under it, the ground is the one closest to the last corner
    local best, z = at.z, at.z
    for _ = 1, 6 do
        local ok, under = GetGroundZFor_3dCoord(at.x, at.y, z - 1.0, false)
        if not ok or at.z - under > 25.0 then break end
        if math.abs(under - draw.level) < math.abs(best - draw.level) then best = under end
        z = under
    end
    return { x = at.x, y = at.y, z = best }
end

---A corner close to a line that is already there goes onto it: to its corner first, else to the line.
local function snap(p, part)
    local reach = math.max(1.0, draw.height * 0.02)
    local lines = {}
    for _, lot in ipairs(draw.theirs) do
        for _, points in ipairs(lot.parts) do lines[#lines + 1] = points end
    end
    for i, points in ipairs(draw.parts) do
        if i ~= part and #points > 2 then lines[#lines + 1] = points end
    end
    local best, found = reach, nil
    for _, points in ipairs(lines) do
        for _, q in ipairs(points) do
            local d = math.sqrt((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2)
            if d < best then best, found = d, q end
        end
    end
    if found then return { x = found.x, y = found.y, z = p.z } end
    for _, points in ipairs(lines) do
        local d, x, y = DpsLot.toEdge(points, p.x, p.y)
        if d < best then best, found = d, { x = x, y = y, z = p.z } end
    end
    return found or p
end

---The parts with corners on them. A second piece that was started and left empty does not count.
local function filled()
    local out = {}
    for _, points in ipairs(draw.parts) do
        if #points > 0 then out[#out + 1] = points end
    end
    return out
end

---Shows the lines as they are now, then asks the server about them.
local function changed()
    local d = draw
    d.turn = d.turn + 1
    d.good = false
    local turn, parts = d.turn, filled()
    local last = d.parts[#d.parts]
    local msg = {
        action = 'dpsLotShape', parts = d.parts, corners = #last, pieces = #d.parts,
        land = #parts > 0 and DpsLot.area(parts[1]) or 0, across = DpsLot.across(parts),
    }
    local short = #parts == 0
    for _, points in ipairs(parts) do short = short or #points < 3 end
    msg.short = short
    SendNUIMessage(msg)
    if short then return end
    CreateThread(function()
        local r = lib.callback.await('dps_housing:lotCheck', false, { id = d.id, parts = parts }, d.adding, d.home) or { why = 'the server did not answer' }
        if draw ~= d or d.turn ~= turn then return end
        d.good = r.why == nil
        SendNUIMessage({ action = 'dpsLotSays', why = r.why, homes = (r.homes or 0) + d.adding })
    end)
end

---Puts the DPS HUD away while the lines are drawn, and brings it back. The HUD lets go by itself when this resource stops.
local function hud(away)
    if GetResourceState('dps_hud') == 'started' then exports.dps_hud:Away('property lines', away) end
end

local function finish(parts)
    if not draw then return end
    local d = draw
    draw = nil
    hud(false)
    SendNUIMessage({ action = 'dpsLotClose' })
    SetNuiFocus(false, false)
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(d.cam, false)
    ClearFocus()
    NetworkClearClockTimeOverride()
    ClearWeatherTypePersist()
    TriggerEvent('qb-weathersync:client:EnableSync', 12)
    local back = GetEntityCoords(d.ent)
    RequestCollisionAtCoord(back.x, back.y, back.z)
    local giveUp = GetGameTimer() + 4000
    while not HasCollisionLoadedAroundEntity(d.ent) and GetGameTimer() < giveUp do Wait(0) end
    FreezeEntityPosition(d.ent, false)
    d.done:resolve(parts or false)
end

---Draws the lines of a property. Returns its parts once they are good and saved with Enter, or nil.
---opts.id: the lot being changed. opts.home: the home it is drawn for. opts.parts: its lines now. opts.adding: 1 when a home will be made on it.
function DpsDrawLot(opts)
    if draw then return end
    local lots = lib.callback.await('dps_housing:lots', false)
    if not lots then
        lib.notify({ type = 'error', description = 'Real estate on duty, or staff, only' })
        return
    end
    local theirs = {}
    for _, lot in ipairs(lots) do
        if lot.id ~= opts.id then theirs[#theirs + 1] = lot end
    end
    local ent = cache.vehicle or cache.ped
    local c = GetEntityCoords(ent)
    local start = opts.parts and opts.parts[1][1]
    local parts = {}
    for i, points in ipairs(opts.parts or { {} }) do
        parts[i] = {}
        for k, p in ipairs(points) do parts[i][k] = { x = p.x, y = p.y, z = p.z } end
    end
    draw = {
        id = opts.id, home = opts.home, parts = parts, theirs = theirs, adding = opts.adding or 0, turn = 0, done = promise.new(),
        ent = ent, from = vec2(c.x, c.y), x = c.x, y = c.y, floor = c.z, level = start and start.z or c.z - 1.0,
        height = 70.0, go = { x = 0, y = 0 }, at = vec3(c.x, c.y, c.z + 70.0),
    }
    local d = draw
    FreezeEntityPosition(ent, true)
    -- noon and clear sky for this player only, so the ground can be seen at night
    TriggerEvent('qb-weathersync:client:DisableSync', 12)
    d.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', d.at.x, d.at.y, d.at.z, -90.0, 0.0, 0.0, FOV, false, 2)
    SetCamActive(d.cam, true)
    RenderScriptCams(true, false, 0, true, true)
    hud(true)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'dpsLot', eyebrow = opts.eyebrow or 'Make a place', theirs = theirs, tan = TAN,
        max = Config.LotMax, most = DpsLot.MAX_CORNERS })
    changed()

    CreateThread(function()
        local reach, probe, focus = Config.LotMax + 200.0, 0, vec2(0.0, 0.0)
        while draw == d do
            local step = GetFrameTime() * d.height * 0.9
            d.x = math.max(d.from.x - reach, math.min(d.from.x + reach, d.x + d.go.x * step))
            d.y = math.max(d.from.y - reach, math.min(d.from.y + reach, d.y + d.go.y * step))
            if #(vec2(d.x, d.y) - focus) > 5.0 then
                focus = vec2(d.x, d.y)
                SetFocusPosAndVel(d.x, d.y, d.floor, 0.0, 0.0, 0.0)
                RequestCollisionAtCoord(d.x, d.y, d.floor)
            end
            if GetGameTimer() > probe then
                probe = GetGameTimer() + 200
                local ok, z = GetGroundZFor_3dCoord(d.x, d.y, 1200.0, false)
                if ok then d.under = z end
            end
            if d.under then d.floor = d.floor + (d.under - d.floor) * math.min(1.0, GetFrameTime() * 4.0) end
            d.at = vec3(d.x, d.y, d.floor + d.height)
            SetCamCoord(d.cam, d.at.x, d.at.y, d.at.z)
            SendNUIMessage({ action = 'dpsLotCam', x = d.at.x, y = d.at.y, z = d.at.z })
            -- each frame: set once, the game's own weather comes back
            NetworkOverrideClockTime(12, 0, 0)
            SetWeatherTypeNowPersist('EXTRASUNNY')
            HideHudAndRadarThisFrame()
            Wait(0)
        end
    end)
    return Citizen.Await(d.done) or nil
end

local function on(name, fn)
    RegisterNUICallback(name, function(data, cb)
        cb('ok')
        if draw then fn(data, draw) end
    end)
end

on('lotGo', function(data, d)
    d.go = { x = math.max(-1, math.min(1, tonumber(data.x) or 0)), y = math.max(-1, math.min(1, tonumber(data.y) or 0)) }
end)

on('lotZoom', function(data, d)
    d.height = math.max(LOW, math.min(HIGH, d.height * ((tonumber(data.by) or 0) > 0 and 1.15 or 1 / 1.15)))
end)

---A click adds a corner. With part and i it is a corner that was dragged to a new place.
on('lotCorner', function(data, d)
    local dx, dy = tonumber(data.dx), tonumber(data.dy)
    if not dx or not dy then return end
    local part = tonumber(data.part) or #d.parts
    local points = d.parts[part]
    local i = data.i and tonumber(data.i)
    if not points or (i and not points[i]) or (not i and #points >= DpsLot.MAX_CORNERS) then return end
    local p = groundAt(dx, dy)
    if not p then return SendNUIMessage({ action = 'dpsLotSays', why = 'the ground there is still loading, try again', soft = true }) end
    p = snap(p, part)
    for k, q in ipairs(points) do
        if k ~= i and math.sqrt((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2) < 0.5 then return changed() end
    end
    points[i or #points + 1] = p
    d.level = p.z
    changed()
end)

on('lotUndo', function(_, d)
    local last = d.parts[#d.parts]
    if #last > 0 then
        last[#last] = nil
    elseif #d.parts > 1 then
        d.parts[#d.parts] = nil
    end
    changed()
end)

---The second piece of land, for a garage away from the house. Pressed again on a piece that is
---there already, it does nothing: Backspace takes it away.
on('lotPiece', function(_, d)
    if #d.parts >= DpsLot.MAX_PARTS or #d.parts[1] < 3 then return end
    d.parts[#d.parts + 1] = {}
    changed()
end)

on('lotDone', function(_, d)
    if d.good then finish(filled()) end
end)

---The word about the last click is over: say again how the lines stand.
on('lotAgain', function() changed() end)

on('lotLeave',function() finish(nil) end)

-- The lines in the world: a low see-through wall along them, on the ground.
local TALL, FAR, STEP = 1.0, 90.0, 4.0
local shown = {}      -- key -> list of pieces { a, b }, each end { x, y, z, sure }
local running = false

local function pieces(parts)
    local out = {}
    for _, points in ipairs(parts) do
        for i, a in ipairs(points) do
            local b = points[i % #points + 1]
            local n = math.max(1, math.ceil(math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) / STEP))
            local last = { x = a.x, y = a.y, z = a.z }
            for k = 1, n do
                local t = k / n
                local next = { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
                out[#out + 1] = { last, next }
                last = next
            end
        end
    end
    return out
end

---The ground under one end of a piece, looked up once, when the player is near enough for it to be loaded.
local function settleEnd(p)
    if p.sure then return end
    for _, up in ipairs({ 2.0, 10.0, 40.0, 120.0 }) do
        local ok, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + up, false)
        if ok then p.z = z break end
    end
    p.sure = true
end

local function run()
    if running then return end
    running = true
    CreateThread(function()
        local near, again = {}, 0
        while next(shown) do
            if GetGameTimer() > again then
                again = GetGameTimer() + 400
                near = {}
                local me = GetEntityCoords(cache.ped)
                for _, list in pairs(shown) do
                    for _, s in ipairs(list) do
                        if #(vec2(s[1].x, s[1].y) - vec2(me.x, me.y)) < FAR then
                            settleEnd(s[1])
                            settleEnd(s[2])
                            near[#near + 1] = s
                        end
                    end
                end
            end
            for i = 1, #near do
                local a, b = near[i][1], near[i][2]
                local az, bz = a.z + TALL, b.z + TALL
                DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, b.x, b.y, bz, 242, 234, 217, 60)
                DrawPoly(b.x, b.y, bz, a.x, a.y, az, a.x, a.y, a.z, 242, 234, 217, 60)
                DrawPoly(b.x, b.y, bz, b.x, b.y, b.z, a.x, a.y, a.z, 242, 234, 217, 60)
                DrawPoly(a.x, a.y, a.z, a.x, a.y, az, b.x, b.y, bz, 242, 234, 217, 60)
                DrawLine(a.x, a.y, az, b.x, b.y, bz, 242, 234, 217, 220)
            end
            Wait(0)
        end
        running = false
    end)
end

---Shows lines in the world under a name, or takes them away when parts is nil.
function DpsLotShow(key, parts)
    shown[key] = parts and pieces(parts) or nil
    if parts then run() end
end

---An owner turns the lines of their home on or off. Returns whether they are on.
function DpsLotToggle(id)
    local key = 'home:' .. tostring(id)
    if shown[key] then
        DpsLotShow(key, nil)
        return false
    end
    local lot = lib.callback.await('dps_housing:lotOf', false, id)
    if not lot then return false end
    DpsLotShow(key, lot.parts)
    return true
end

function DpsLotShown()
    local list = {}
    for key in pairs(shown) do
        local id = key:match('^home:(.+)$')
        if id then list[id] = true end
    end
    return list
end

RegisterNetEvent('ps-housing:client:removeProperty', function(id)
    DpsLotShow('home:' .. tostring(id), nil)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not draw then return end
    SetNuiFocus(false, false)
    RenderScriptCams(false, false, 0, true, true)
    ClearFocus()
    NetworkClearClockTimeOverride()
    ClearWeatherTypePersist()
    TriggerEvent('qb-weathersync:client:EnableSync', 12)
    FreezeEntityPosition(draw.ent, false)
end)
