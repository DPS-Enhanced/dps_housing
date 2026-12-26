-- Draws a build: the walls and floors put up inside an empty shell.
--
-- A build is a plain table, so it can be saved and used again:
--   looks  = { wall = { [slot] = material id }, floor = { [slot] = material id } }
--   pieces = { { shape, slot, x, y, z, heading }, ... }
-- Places are measured from the middle of the shell's floor. The pieces are only on the screen of
-- the player who is there, and are taken away when they leave.

DpsBuild = {}

---Every step is written to F8, so a fault can be found from the log.
local function log(text, ...)
    print('[dps_housing] build: ' .. text:format(...))
end

local CELL <const> = 2.085      -- one piece, side to side
local WALL_FOOT <const> = 1.111  -- a wall's middle is this far above its foot

---@param build table
---@param origin vector3 the middle of the shell's floor
---@param heading number the way the shell faces
---@param stop? fun(): boolean true when the player has left and drawing should end
---@return integer[] entities
function DpsBuild.draw(build, origin, heading, stop)
    local made = {}
    log('drawing %s pieces', #build.pieces)
    if not DpsMaterialsReady() then
        log('stopped, the materials did not load')
        return made
    end
    for _, kind in ipairs({ 'wall', 'floor' }) do
        for slot, id in pairs(build.looks[kind] or {}) do DpsDressSlot(kind, slot, id) end
    end

    local a = math.rad(heading)
    local c, s = math.cos(a), math.sin(a)
    for i, p in ipairs(build.pieces) do
        if stop and stop() then break end
        local model = joaat(DpsPieceModel(p[1], p[2]))
        if pcall(lib.requestModel, model, 10000) then
            local entity = CreateObjectNoOffset(model, origin.x + p[3] * c - p[4] * s, origin.y + p[3] * s + p[4] * c, origin.z + p[5], false, false, false)
            SetModelAsNoLongerNeeded(model)
            SetEntityHeading(entity, heading + p[6])
            FreezeEntityPosition(entity, true)
            made[#made + 1] = entity
        else
            log('%s %s did not load', p[1], p[2])
        end
        if i % 20 == 0 then Wait(0) end
    end
    log('%s of %s pieces up', #made, #build.pieces)
    return made
end

---Takes a build away again.
function DpsBuild.clear(build, entities)
    for _, e in ipairs(entities) do
        if DoesEntityExist(e) then DeleteEntity(e) end
    end
    for _, kind in ipairs({ 'wall', 'floor' }) do
        for slot in pairs(build.looks[kind] or {}) do DpsDressSlot(kind, slot, nil) end
    end
end

-- ---------- The sample home ----------
-- /materials house (staff) puts a five room home up in an empty box shell, high over the sea,
-- takes you in, and measures how the game runs: empty, with the walls and floors, and with more
-- and more on top. The numbers go to F8. Again brings you back.
-- /materials house 2 is the same home with a second floor and stairs.

local SHELLS <const> = { 'k4_box_extra_large_1x', 'k4_box_extra_large_2x' }
local LEVEL <const> = 3.66       -- one floor up: a wall (3.6) and the floor piece on top of it
local STAIR_FOOT <const> = 1.02  -- a staircase's middle is this far above its foot
local STAIR_BACK <const> = 2.204 -- and this far from its top step's edge
local SPOT <const> = vec3(-3800.0, 1200.0, 900.0)
local COLS <const>, ROWS <const> = 9, 7
local MOST_OBJECTS <const> = 1600   -- never add load above this many objects in the game

local sample

---The sample home: living room, kitchen, bedroom, bathroom and hall. With two floors, the stairs go
---up along the kitchen wall to a landing with two bedrooms and a bathroom.
local function sampleBuild(floors)
    local pieces = {}
    local left, front = -COLS * CELL / 2, -ROWS * CELL / 2
    local base = 0.0
    -- a wall along the x side of a cell line, or along the y side
    local function across(shape, slot, col, line) pieces[#pieces + 1] = { shape, slot, left + (col - 0.5) * CELL, front + line * CELL, base + WALL_FOOT, 0.0 } end
    local function along(shape, slot, line, row) pieces[#pieces + 1] = { shape, slot, left + line * CELL, front + (row - 0.5) * CELL, base + WALL_FOOT, 90.0 } end

    -- 1 living room, 2 kitchen, 3 bedroom, 4 hall, 5 bathroom
    local function room(col, row)
        if row <= 4 then return col <= 5 and 1 or 2 end
        return col <= 5 and 3 or col <= 7 and 4 or 5
    end

    for col = 1, COLS do
        for row = 1, ROWS do
            pieces[#pieces + 1] = { 'floor', room(col, row), left + (col - 0.5) * CELL, front + (row - 0.5) * CELL, 0.03, 0.0 }
        end
        across('wall', room(col, 1), col, 0)
        across('wall', room(col, ROWS), col, ROWS)
        across((col == 3 or col == 6) and 'doorway' or 'wall', 6, col, 4)
    end
    for row = 1, ROWS do
        along('wall', room(1, row), 0, row)
        along('wall', room(COLS, row), COLS, row)
        along(row == 2 and 'doorway' or 'wall', 6, 5, row)
        if row > 4 then along(row == 6 and 'doorway' or 'wall', 6, 7, row) end
    end

    if floors == 2 then
        -- In from row 4, up over rows 3 and 2, off onto row 1.
        pieces[#pieces + 1] = { 'stairs', 1, left + 8.5 * CELL - 0.06, front + CELL + STAIR_BACK, 0.03 + STAIR_FOOT, 0.0 }

        base = LEVEL
        local function upstairs(col, row)
            if row <= 4 then return col <= 5 and 3 or 4 end
            return col <= 5 and 1 or 5
        end
        for col = 1, COLS do
            for row = 1, ROWS do
                local stairwell = col == COLS and (row == 2 or row == 3)
                if not stairwell then
                    pieces[#pieces + 1] = { 'floor', upstairs(col, row), left + (col - 0.5) * CELL, front + (row - 0.5) * CELL, base + 0.03, 0.0 }
                end
            end
            across('wall', upstairs(col, 1), col, 0)
            across('wall', upstairs(col, ROWS), col, ROWS)
            across((col == 3 or col == 6) and 'doorway' or 'wall', 6, col, 4)
        end
        for row = 1, ROWS do
            along('wall', upstairs(1, row), 0, row)
            along('wall', upstairs(COLS, row), COLS, row)
            along(row == 2 and 'doorway' or 'wall', 6, 5, row)
        end
        -- Low walls round the stairwell, open where the stairs arrive.
        along('halfwall', 6, COLS - 1, 2)
        along('halfwall', 6, COLS - 1, 3)
        across('halfwall', 6, COLS, 3)
    end

    return {
        looks = {
            wall = { 'plaster_sage', 'plaster_white', 'plaster_blue', 'panel_wainscot', 'tile_subway_white', 'plaster_cream' },
            floor = { 'wood_oak', 'tile_checker', 'fabric_carpet_grey', 'wood_walnut', 'tile_hex_white' },
        },
        pieces = pieces,
    }
end

local function indoors(on)
    TriggerEvent(on and 'qb-weathersync:client:DisableSync' or 'qb-weathersync:client:EnableSync')
end

---The average time one picture takes over 4 seconds, in ms.
local function measure(name)
    Wait(1500)
    local sum, frames, worst, ends = 0.0, 0, 0.0, GetGameTimer() + 4000
    while GetGameTimer() < ends do
        local ms = GetFrameTime() * 1000
        sum, frames, worst = sum + ms, frames + 1, math.max(worst, ms)
        Wait(0)
    end
    local ms = sum / math.max(1, frames)
    print(('[dps_housing] speed: %-24s %5.2f ms, %3.0f fps, slowest %5.1f ms, objects in the game %s')
        :format(name, ms, 1000 / ms, worst, #GetGamePool('CObject')))
end

local function leaveSample()
    local s = sample
    if not s then return end
    sample = nil
    log('sample home closed, going back')
    DpsBuild.clear(s.build, s.entities)
    for _, e in ipairs(s.load) do if DoesEntityExist(e) then DeleteEntity(e) end end
    if s.shell and DoesEntityExist(s.shell) then DeleteEntity(s.shell) end
    indoors(false)
    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, s.from.x, s.from.y, s.from.z, false, false, false)
    FreezeEntityPosition(ped, false)
end

---Looks straight down from a point for something solid.
---@return number? z, string found what the game answered, for the log
local function solidUnder(from, kinds)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, from.x, from.y, from.z - 3.0, kinds, PlayerPedId(), 7)
    local state, hit, at, _, entity = GetShapeTestResult(ray)
    local z = (hit == 1 or hit == true) and at.z or nil
    return z, ('state %s, hit %s, z %s, entity %s'):format(state, hit, z and ('%.2f'):format(z) or '-', entity)
end

local function enterSample(floors)
    local SHELL <const> = SHELLS[floors]
    local model = joaat(SHELL)
    log('sample home: %s floors, loading %s, known to the game: %s', floors, SHELL, IsModelInCdimage(model))
    if not IsModelInCdimage(model) or not pcall(lib.requestModel, model, 20000) then
        log('stopped, the shell did not load')
        return lib.notify({ title = 'Sample home', description = 'The empty shell did not load.', type = 'error' })
    end

    local ped = PlayerPedId()
    local me = { build = sampleBuild(floors), entities = {}, load = {}, from = GetEntityCoords(ped) }
    sample = me
    FreezeEntityPosition(ped, true)
    indoors(true)

    -- The player goes there first. A shell made far from the player cannot be touched.
    local low, high = GetModelDimensions(model)
    local mid = vec3(SPOT.x + (low.x + high.x) / 2, SPOT.y + (low.y + high.y) / 2, SPOT.z + low.z + 1.5)
    SetEntityCoordsNoOffset(ped, mid.x, mid.y, mid.z, false, false, false)
    Wait(500)
    if sample ~= me then return end
    me.shell = CreateObjectNoOffset(model, SPOT.x, SPOT.y, SPOT.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    FreezeEntityPosition(me.shell, true)

    -- The floor is found by looking down for it, once the shell can be touched.
    local floor, found
    local giveUp = GetGameTimer() + 4000
    while not floor and GetGameTimer() < giveUp do
        RequestCollisionAtCoord(mid.x, mid.y, mid.z)
        Wait(100)
        floor, found = solidUnder(mid, 1 | 16)
    end
    if sample ~= me then return end
    if not floor then
        log('no floor, looking for objects: %s', found)
        log('no floor, looking for anything: %s', select(2, solidUnder(mid, -1)))
        log('the shell is at %.2f, its bottom %.2f and top %.2f from there, looked down from %.2f, solid set: %s',
            GetEntityCoords(me.shell).z, low.z, high.z, mid.z, HasCollisionLoadedAroundEntity(me.shell))
    end
    log('shell there: %s, size %.1f x %.1f x %.1f, floor %s', DoesEntityExist(me.shell),
        high.x - low.x, high.y - low.y, high.z - low.z, floor and ('%.2f above the bottom'):format(floor - SPOT.z - low.z) or 'not found, so the bottom of the shell is used')
    floor = floor or SPOT.z + low.z + 0.1

    -- In the living room, looking across the home.
    local origin = vec3(mid.x, mid.y, floor)
    SetEntityCoordsNoOffset(ped, origin.x - 7.5, origin.y - 5.0, floor + 1.05, false, false, false)
    SetEntityHeading(ped, 300.0)
    SetGameplayCamRelativeHeading(0.0)
    SetGameplayCamRelativePitch(0.0, 1.0)
    lib.notify({ title = 'Sample home', description = ('Measuring. Stand still for about %s seconds.'):format(floors == 2 and 15 or 40), type = 'inform', duration = 8000 })

    local gone = function() return sample ~= me end
    measure('empty shell')
    if gone() then return end

    local began = GetGameTimer()
    local made = DpsBuild.draw(me.build, origin, 0.0, gone)
    if gone() then return DpsBuild.clear(me.build, made) end
    me.entities = made
    print(('[dps_housing] speed: %s pieces put up in %.1f s'):format(#made, (GetGameTimer() - began) / 1000))
    SetEntityCoordsNoOffset(ped, origin.x - 7.5, origin.y - 5.0, floor + 1.08, false, false, false)
    measure('walls and floors')
    if gone() then return end
    log('with the pieces up, looking for objects: %s', select(2, solidUnder(mid, 1 | 16)))

    -- More and more on top, in steps of 100, as furniture would add. Measured on the one floor home.
    local extra = {}
    for _, group in ipairs(Config.Furnitures) do
        if group.category == 'Chairs' or group.category == 'Tables' or group.category == 'Storage' then
            for _, item in ipairs(group.items) do extra[#extra + 1] = item.object end
        end
    end
    for step = 1, floors == 1 and 4 or 0 do
        for i = 1, 100 do
            if gone() then return end
            if #GetGamePool('CObject') >= MOST_OBJECTS then break end
            local n = (step - 1) * 100 + i
            local prop = joaat(extra[(n - 1) % #extra + 1])
            if IsModelInCdimage(prop) and pcall(lib.requestModel, prop, 3000) and not gone() then
                local e = CreateObjectNoOffset(prop, origin.x - 6.0 + (n * 1.7) % 14.0, origin.y - 3.0 + (n * 0.9) % 9.0, floor + 0.1 + (n % 3) * 0.8, false, false, false)
                SetModelAsNoLongerNeeded(prop)
                SetEntityCollision(e, false, false)
                FreezeEntityPosition(e, true)
                me.load[#me.load + 1] = e
            end
        end
        if gone() then return end
        measure(('and %s more props'):format(#me.load))
        if gone() then return end
    end

    for _, e in ipairs(me.load) do if DoesEntityExist(e) then DeleteEntity(e) end end
    me.load = {}
    FreezeEntityPosition(ped, false)
    print('[dps_housing] speed: done')
    lib.notify({ title = 'Sample home', description = 'Done. Walk around. /materials house brings you back.', type = 'success', duration = 8000 })

    -- Is the floor solid? If the player drops, bring them back rather than let them fall into the sea.
    Wait(2000)
    if gone() then return end
    local drop = floor + 1.0 - GetEntityCoords(ped).z
    log('standing %.2f m from where the floor should hold you', drop)
    if drop > 2.0 then
        leaveSample()
        lib.notify({ title = 'Sample home', description = 'The floor did not hold you. It is in the log.', type = 'error' })
    end
end

function DpsInSampleHome() return sample ~= nil end

---@param floors 1|2
function DpsSampleHome(floors)
    if sample then return leaveSample() end
    local ok, err = pcall(enterSample, floors)
    if not ok then
        log('fault: %s', err)
        leaveSample()
        lib.notify({ title = 'Sample home', description = 'Something went wrong. It is in the log.', type = 'error' })
    end
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then leaveSample() end
end)
