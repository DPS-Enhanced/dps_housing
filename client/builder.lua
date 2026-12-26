-- The house builder. Walls, floors and stairs drawn on a grid inside an empty box shell.
--
-- A plan (shared/plan.lua) is saved on the server for a home. When somebody walks in, their own game
-- puts the pieces up, and takes them away when they leave. Nothing here is a map file.
-- /build opens the drawing screen (html/plan.js): in a home in a box shell it changes that home, and
-- anywhere else it opens an empty practice box for staff, where nothing is saved.
-- Every step is written to F8, so a fault can be found from the log.

local function log(text, ...)
    print('[dps_housing] build: ' .. text:format(...))
end

local function tell(kind, text)
    lib.notify({ title = 'House builder', description = text, type = kind })
end

local SPOT <const> = vec3(-3800.0, 1200.0, 900.0)   -- the practice box, high over the sea
local FOV <const> = 65.0
local EYE <const> = 1.65

-- ---------- The pieces on the screen ----------

local live   -- { sizes, set, origin, home, objs = key -> { entity, name, at }, slots = kind -> material -> number, want }

---The sizes of the set of pieces that is up now.
local function level(L) return DpsPlan.SETS[L.set].level end
local function cell(L) return DpsPlan.SETS[L.set].cell end

---Takes everything down.
local function clear(L)
    for _, o in pairs(L.objs) do
        if DoesEntityExist(o.entity) then DeleteEntity(o.entity) end
    end
    for kind, slots in pairs(L.slots) do
        for _, slot in pairs(slots) do DpsDressSlot(kind, slot, nil, L.set) end
    end
    L.objs, L.slots = {}, { wall = {}, floor = {} }
    DpsWindows({})
end

---Gives every material in the plan a number from 1 to 60, and frees the numbers no longer used.
local function dress(L, pieces)
    local need = { wall = {}, floor = {} }
    for _, p in ipairs(pieces) do
        if p.m then need[p.kind][p.m] = true end
    end
    for kind, slots in pairs(L.slots) do
        local taken = {}
        for m, slot in pairs(slots) do
            if need[kind][m] then taken[slot] = true else slots[m] = nil; DpsDressSlot(kind, slot, nil, L.set) end
        end
        local slot = 1
        for m in pairs(need[kind]) do
            if not slots[m] then
                while taken[slot] do slot = slot + 1 end
                taken[slot], slots[m] = true, slot
                DpsDressSlot(kind, slot, m, L.set)
            end
        end
    end
end

local function put(L, plan)
    local pieces, keep, made, gone, failed = DpsPlan.pieces(plan, L.sizes), {}, 0, 0, 0
    dress(L, pieces)
    for _, p in ipairs(pieces) do
        if p.kind == 'window' then
            p.name = p.open and 'kq_sb_window_1b' or 'kq_sb_window_1'
        else
            p.name = DpsPieceModel(p.shape, p.m and L.slots[p.kind][p.m] or 1, L.set)
        end
        -- a wall turns round when the floor beside it changes
        p.at = ('%.3f %.3f %.0f'):format(p.x, p.y, p.h)
        keep[p.key] = p.name
    end
    for key, o in pairs(L.objs) do
        if not keep[key] then
            if DoesEntityExist(o.entity) then DeleteEntity(o.entity) end
            L.objs[key] = nil
            gone = gone + 1
        end
    end
    for _, p in ipairs(pieces) do
        -- a piece that only changes its look stays up until the new one stands
        local old = L.objs[p.key]
        if not old or old.name ~= p.name or old.at ~= p.at then
            local model = joaat(p.name)
            local ok = pcall(lib.requestModel, model, 10000)
            if live ~= L then return end
            if ok then
                local entity = CreateObjectNoOffset(model, L.origin.x + p.x, L.origin.y + p.y, L.origin.z + p.z, false, false, false)
                SetModelAsNoLongerNeeded(model)
                SetEntityHeading(entity, p.h)
                FreezeEntityPosition(entity, true)
                if L.over and p.l > L.over then SetEntityVisible(entity, false, false) end
                if old and DoesEntityExist(old.entity) then DeleteEntity(old.entity) end
                L.objs[p.key] = { entity = entity, name = p.name, at = p.at, l = p.l, window = p.kind == 'window', open = p.open }
                made = made + 1
            else
                failed = failed + 1
                log('%s did not load', p.name)
            end
            if made % 20 == 0 then
                Wait(0)
                if live ~= L or L.want then return end
            end
        end
    end
    local windows = {}
    for _, o in pairs(L.objs) do
        if o.window then windows[#windows + 1] = { entity = o.entity, open = o.open } end
    end
    DpsWindows(windows)
    log('%s pieces, %s put up, %s taken away, %s failed', #pieces, made, gone, failed)
end

---Shows a plan. Called again while it is still working, it goes on with the newest one.
local function show(plan)
    local L = live
    if not L then return end
    L.want = plan
    if L.working then return end
    L.working = true
    CreateThread(function()
        while live == L and L.want do
            local next_ = L.want
            L.want = nil
            if next_.set ~= L.set then clear(L); L.set = next_.set end
            if not DpsMaterialsReady(L.set) then
                log('stopped, the materials did not load')
                break
            end
            if live ~= L then break end
            local ok, err = pcall(put, L, next_)
            if not ok then log('fault while drawing: %s', err) end
        end
        L.working = false
    end)
end

---Looking down from above: the shell itself and every floor over this one are out of sight. nil brings all back.
local function lookDown(l)
    local L = live
    if not L or L.over == l then return end
    L.over = l
    if DoesEntityExist(L.shell) then SetEntityVisible(L.shell, l == nil, false) end
    for _, o in pairs(L.objs) do
        if DoesEntityExist(o.entity) then SetEntityVisible(o.entity, l == nil or o.l <= l, false) end
    end
end

local function close()
    local L = live
    if not L then return end
    lookDown(nil)
    live = nil
    clear(L)
    DpsWindowsTime(nil)
end

---Makes ready to draw inside a shell that stands in the world.
local function open(shell, sizes, home)
    close()
    DpsMaterialsClear()
    local at, low, high = GetEntityCoords(shell), GetModelDimensions(GetEntityModel(shell))
    -- A box shell's own floor is thick, and its top is level with the middle of the model. Ours goes on it.
    local foot = math.max(low.z + 0.1, 0.0)
    live = {
        sizes = sizes, set = DpsPlan.SET, home = home, shell = shell, objs = {}, slots = { wall = {}, floor = {} },
        origin = vec3(at.x + (low.x + high.x) / 2, at.y + (low.y + high.y) / 2, at.z + foot),
        top = at.z + high.z,
    }
    local size = sizes[DpsPlan.SET]
    log('ready in %s: %s by %s squares, %s floors, shell from %.2f to %.2f, floor at %.2f', home and ('property %s'):format(home) or 'the practice box',
        size.cols, size.rows, size.levels, low.z, high.z, foot)
end

function DpsBuildUp() return live ~= nil end

-- ---------- The drawing screen ----------

local draw   -- { plan, before, home, cam, x, y, z, turn, tilt, go, paused }

local function empty() return { set = DpsPlan.SET, walls = {}, floors = {}, stairs = {} } end

local function screen(on)
    local d, ped = draw, PlayerPedId()
    -- the DPS HUD goes away while the plan is open, and comes back for a walk
    if GetResourceState('dps_hud') == 'started' then exports.dps_hud:Away('house builder', on) end
    if on then
        FreezeEntityPosition(ped, true)
        d.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', d.x, d.y, d.z, d.tilt, 0.0, d.turn, FOV, false, 2)
        SetCamActive(d.cam, true)
        RenderScriptCams(true, false, 0, true, true)
        SetNuiFocus(true, true)
        return
    end
    lookDown(nil)
    d.above = nil
    SendNUIMessage({ action = 'dpsPlanClose' })
    SetNuiFocus(false, false)
    RenderScriptCams(false, false, 0, true, true)
    if d.cam then DestroyCam(d.cam, false) end
    d.cam = nil
    FreezeEntityPosition(ped, false)
end

local SEES <const> = 2 * math.tan(math.rad(FOV / 2))   -- how much of the ground is seen from 1 m up, top to bottom
local FREE <const>, ASIDE <const> = 0.6, 0.18          -- the part of the screen beside the plan, and how far its middle is to the right
local HIGHEST <const> = 22.0                           -- over the floor. A home's shell is 25 m under the street, and its camera must stay under it too

---How high the camera has to be to see the whole floor beside the plan.
local function wholeFloor(L)
    local wide, deep = L.sizes[L.set].cols * cell(L) * 1.1, L.sizes[L.set].rows * cell(L) * 1.1
    return math.max(deep / SEES, wide / (SEES * GetAspectRatio(false) * FREE)) + 3.6
end

local function run(d)
    local L, sent = live, 0
    local halfX, halfY
    local function within(x, y)
        return math.max(L.origin.x - halfX, math.min(L.origin.x + halfX, x)), math.max(L.origin.y - halfY, math.min(L.origin.y + halfY, y))
    end
    while draw == d and not d.paused do
        local above, CELL, LEVEL = d.above, cell(L), level(L)
        halfX, halfY = L.sizes[L.set].cols * CELL / 2, L.sizes[L.set].rows * CELL / 2
        if above then
            local step = GetFrameTime() * above.high * 0.6
            above.x, above.y = within(above.x + d.go.x * step, above.y + d.go.y * step)
            local foot = L.origin.z + (L.over - 1) * LEVEL
            local high = math.min(above.high, L.origin.z + HIGHEST - foot)
            SetCamCoord(d.cam, above.x - ASIDE * SEES * GetAspectRatio(false) * high, above.y, foot + high)
            SetCamRot(d.cam, -90.0, 0.0, 0.0, 2)
        else
            local step, a = GetFrameTime() * 4.0, math.rad(d.turn)
            d.x, d.y = within(d.x + (d.go.x * math.cos(a) - d.go.y * math.sin(a)) * step, d.y + (d.go.x * math.sin(a) + d.go.y * math.cos(a)) * step)
            d.z = math.max(L.origin.z + 0.4, math.min(L.top - 0.3, d.z))
            SetCamCoord(d.cam, d.x, d.y, d.z)
            SetCamRot(d.cam, d.tilt, 0.0, d.turn, 2)
        end
        HideHudAndRadarThisFrame()
        if GetGameTimer() > sent then
            sent = GetGameTimer() + 60
            SendNUIMessage({ action = 'dpsPlanCam', c = (d.x - L.origin.x + halfX) / CELL, r = (d.y - L.origin.y + halfY) / CELL,
                l = above and 0 or math.max(1, math.floor((d.z - L.origin.z) / LEVEL) + 1), h = d.turn })
        end
        Wait(0)
    end
end

local function start(d)
    draw = d
    d.paused = false
    d.go = { x = 0, y = 0 }
    screen(true)
    local sets = {}
    for id, s in pairs(DpsPlan.SETS) do
        local size = live.sizes[id]
        sets[id] = { name = s.name, cell = s.cell, cols = size.cols, rows = size.rows, levels = size.levels, view = id == 'kq' }
    end
    SendNUIMessage({ action = 'dpsPlan', plan = d.plan, sets = sets, first = DpsPlan.SET, most = DpsPlan.MOST, changed = d.changed == true,
        wall = DpsPlan.WALL, floor = DpsPlan.FLOOR, looks = DpsMaterialList(), saves = d.home ~= nil, eyebrow = d.home and 'This home' or 'Practice box' })
    CreateThread(function() run(d) end)
    -- got here already, so the first wall does not have to wait for them
    CreateThread(function()
        local from = GetGameTimer()
        local ok = DpsMaterialsReady(d.plan.set)
        log('materials %s after %.1f s', ok and 'ready' or 'did not load', (GetGameTimer() - from) / 1000)
        if ok and draw == d then SendNUIMessage({ action = 'dpsPlanReady' }) end
    end)
end

---Ends the drawing. In a home, what was not saved goes. In the practice box the player goes back.
local function finish(keep)
    local d = draw
    if not d then return end
    if not d.paused then screen(false) end
    draw = nil
    if d.home then
        TriggerServerEvent('dps_housing:planEnd', d.home)
        if not keep then show(d.before) end
        return
    end
    close()
    if d.shell and DoesEntityExist(d.shell) then DeleteEntity(d.shell) end
    TriggerEvent('qb-weathersync:client:EnableSync')
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)
    SetEntityCoordsNoOffset(ped, d.from.x, d.from.y, d.from.z, false, false, false)
    log('practice box closed')
end

local function on(name, fn)
    RegisterNUICallback(name, function(data, cb)
        if not draw or draw.paused then return cb({}) end
        cb(fn(data, draw) or {})
    end)
end

on('planGo', function(data, d)
    d.go = { x = math.max(-1, math.min(1, tonumber(data.x) or 0)), y = math.max(-1, math.min(1, tonumber(data.y) or 0)) }
end)

on('planTurn', function(data, d)
    if d.above then return end
    d.turn = (d.turn - (tonumber(data.x) or 0) * 0.15) % 360.0
    d.tilt = math.max(-85.0, math.min(60.0, d.tilt - (tonumber(data.y) or 0) * 0.15))
end)

on('planRise', function(data, d)
    local down = (tonumber(data.by) or 0) > 0
    if d.above then
        d.above.high = math.max(6.0, math.min(HIGHEST, d.above.high * (down and 1.1 or 0.9)))
        return
    end
    d.z = d.z + (down and -0.25 or 0.25)
end)

local function floorOf(data) return math.max(1, math.min(live.sizes[live.set].levels, math.floor(tonumber(data.level) or 1))) end

on('planLevel', function(data, d)
    local l = floorOf(data)
    d.z = live.origin.z + (l - 1) * level(live) + EYE
    if d.above then lookDown(l) end
end)

---What time it is in the windows, to see a room by day and by night. Nobody else's clock changes.
local PICKS <const> = { dawn = true, day = true, sunset = true, night = true }
on('planTime', function(data)
    DpsWindowsTime(PICKS[data.time] and data.time or nil)
end)

---The view from above, straight down with the same side up as the plan. The player stands in it, for scale.
on('planAbove', function(data, d)
    if data.on == true then
        d.above = { x = live.origin.x, y = live.origin.y, high = wholeFloor(live) }
        lookDown(floorOf(data))
        log('looking down on floor %s from %.1f m', live.over, d.above.high)
    else
        d.above = nil
        lookDown(nil)
    end
end)

---The whole plan comes back after every change. It is checked here the way the server will check it.
on('planChange', function(data, d)
    local plan, why = DpsPlan.read(data.plan, live.sizes)
    if not plan then
        log('change refused: %s', why)
        return { why = why }
    end
    d.plan, d.changed = plan, true
    show(plan)
end)

on('planSave', function(_, d)
    if not d.home then return { why = 'nothing is saved in the practice box' } end
    local ok, why = lib.callback.await('dps_housing:planSave', false, d.home, d.plan)
    log('save of property %s: %s', d.home, ok and 'done' or why)
    if not ok then return { why = why or 'the server did not answer' } end
    if draw ~= d then return end
    finish(true)
    tell('success', 'Saved.')
end)

-- Designs (server/designs.lua). One that is used comes back to the screen, which sends it on as a change.
on('planDesigns', function()
    return { designs = lib.callback.await('dps_housing:designs', false) or {} }
end)

on('planDesignGet', function(data)
    local plan, why = lib.callback.await('dps_housing:designGet', false, data.id)
    log('design %s: %s', data.id, plan and 'used' or why)
    return plan and { plan = plan } or { why = why or 'the server did not answer' }
end)

on('planDesignSave', function(data, d)
    local ok, why = lib.callback.await('dps_housing:designSave', false, data.name, d.plan)
    log('save of a design: %s', ok and 'done' or why)
    return ok and { ok = true } or { why = why or 'the server did not answer' }
end)

on('planDesignDelete', function(data)
    local ok, why = lib.callback.await('dps_housing:designDelete', false, data.id)
    return ok and { ok = true } or { why = why or 'the server did not answer' }
end)

on('planLeave', function() finish(false) end)

---Puts the screen away so the player can walk round what they drew. /build brings it back.
on('planWalk', function(_, d)
    local L = live
    local floor = L.origin.z + math.max(0, math.floor((d.z - L.origin.z) / level(L))) * level(L)
    SetEntityCoordsNoOffset(PlayerPedId(), d.x, d.y, floor + 1.08, false, false, false)
    SetEntityHeading(PlayerPedId(), d.turn)
    screen(false)
    d.paused = true
    tell('inform', '/build brings the plan back. Nothing is saved yet.')
    -- In the practice box there is only sea below.
    if d.home then return end
    CreateThread(function()
        while draw == d and d.paused do
            if GetEntityCoords(PlayerPedId()).z < L.origin.z - 6.0 then
                log('fell out of the practice box')
                return finish(false)
            end
            Wait(500)
        end
    end)
end)

-- ---------- A home ----------

---Called when the player has just been put in a shell. Puts up what was built there.
function DpsBuildEnter(property)
    local model = property.shellData and property.shellData.model
    if not DpsPlan.isBox(model) or not property.shellObj then return end
    local got = lib.callback.await('dps_housing:plan', false, property.property_id)
    if not got then return log('property %s: the server has no size for %s', property.property_id, model) end
    open(property.shellObj, got.size, property.property_id)
    if got.plan then
        show(got.plan)
        -- up to 4 seconds behind the dark screen. The rest can come while they stand there
        local giveUp = GetGameTimer() + 4000
        while live and live.working and GetGameTimer() < giveUp do Wait(50) end
    end
    property.mayBuild = got.may
end

function DpsBuildLeave()
    if draw then finish(true) end
    close()
end

RegisterNetEvent('dps_housing:planChanged', function(id, plan)
    if live and live.home and tostring(live.home) == tostring(id) and not draw then show(plan) end
end)

-- ---------- The practice box ----------

local entering = false

local function practice(floors)
    if not lib.callback.await('dps_housing:garagePark', false) then return tell('error', 'Go into a home in a box shell first.') end
    local name = 'k4_box_extra_large_' .. ({ '1x', '2x', '4x' })[floors]
    local model = joaat(name)
    if not IsModelInCdimage(model) or not pcall(lib.requestModel, model, 20000) then
        log('stopped, %s did not load', name)
        return tell('error', 'The empty shell did not load.')
    end
    local ped = PlayerPedId()
    local from, low, high = GetEntityCoords(ped), GetModelDimensions(model)
    FreezeEntityPosition(ped, true)
    TriggerEvent('qb-weathersync:client:DisableSync')
    SetEntityCoordsNoOffset(ped, SPOT.x + (low.x + high.x) / 2, SPOT.y + (low.y + high.y) / 2, SPOT.z + low.z + 1.3, false, false, false)
    Wait(300)
    local shell = CreateObjectNoOffset(model, SPOT.x, SPOT.y, SPOT.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    FreezeEntityPosition(shell, true)
    open(shell, DpsPlan.sizes(high.x - low.x, high.y - low.y, high.z - low.z))
    local o = live.origin
    start({ plan = empty(), before = empty(), shell = shell, from = from, x = o.x, y = o.y - 4.0, z = o.z + EYE, turn = 0.0, tilt = -8.0 })
end

function DpsBuildOpen(floors)
    if entering then return end
    if draw then
        if draw.paused then start(draw) end
        return
    end
    entering = true
    local ok, err = pcall(function()
        if not live then return practice(floors) end
        local got, why = lib.callback.await('dps_housing:planStart', false, live.home)
        if not got then return tell('error', why or 'The server did not answer.') end
        local at, plan = GetEntityCoords(PlayerPedId()), got.plan or empty()
        start({ plan = plan, before = plan, home = live.home, x = at.x, y = at.y, z = at.z + 0.65, turn = GetEntityHeading(PlayerPedId()), tilt = -8.0 })
    end)
    entering = false
    if not ok then
        log('fault: %s', err)
        if draw then finish(false) end
        tell('error', 'Something went wrong. It is in the log.')
    end
end

RegisterCommand('build', function(_, args)
    DpsBuildOpen(math.max(1, math.min(3, math.floor(tonumber(args[1]) or 1))))
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if draw then finish(true) end
    close()
end)
