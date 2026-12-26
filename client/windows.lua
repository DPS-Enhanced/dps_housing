-- The view behind the windows of a built home. A shell stands under the street, so there is no real
-- outside: the window frames of the 10 ft set have a picture behind the glass, and this changes that
-- picture with the clock. By day some light falls in through the nearest windows.
-- It is all on this player's screen only.

local HERE <const> = { dict = 'kq_shellbuilder', name = 'kq_window_outside' }   -- the picture behind the glass
local SKY <const> = 'dps_housing_sky'
local NEAR <const>, MOST <const> = 15.0, 4      -- windows that light the room: how close, and how many at once

-- from: the hour it starts, in hours. light: colour and strength of what falls in, none at night
local TIMES <const> = {
    { id = 'night', from = 0.0 },
    { id = 'dawn', from = 5.5, light = { 255, 190, 160, 1.2 } },
    { id = 'day', from = 7.5, light = { 235, 243, 255, 2.5 } },
    { id = 'sunset', from = 18.5, light = { 255, 170, 100, 1.8 } },
    { id = 'dusk', from = 20.0, light = { 120, 130, 190, 0.5 } },
    { id = 'night', from = 21.0 },
}

local frames = {}      -- { entity, open }
local forced           -- a time picked on the drawing screen, or nil for the real clock
local shown            -- the picture that is up now
local running = false
local made             -- nil, true, or false when the pictures could not be made

local function log(text, ...) print('[dps_housing] windows: ' .. text:format(...)) end

local function pictures()
    if made ~= nil then return made end
    local txd = CreateRuntimeTxd(SKY)
    made = txd ~= nil and txd ~= 0
    for _, t in ipairs(TIMES) do
        if made and t.from > 0.0 then
            local picture = CreateRuntimeTextureFromImage(txd, t.id, ('textures/sky_%s.png'):format(t.id))
            if not picture or picture == 0 then made = false end
        end
    end
    log(made and 'the sky pictures are made' or 'the sky pictures could not be made')
    return made
end

local function timeNow()
    local hour, now = GetClockHours() + GetClockMinutes() / 60, TIMES[1]
    for _, t in ipairs(TIMES) do
        if forced and t.id == forced then return t end
        if hour >= t.from then now = t end
    end
    return now
end

local function hang(id)
    if shown == id then return end
    if shown then RemoveReplaceTexture(HERE.dict, HERE.name) end
    shown = id
    if id then
        AddReplaceTexture(HERE.dict, HERE.name, SKY, id)
        log('%s, at %02d:%02d', id, GetClockHours(), GetClockMinutes())
    end
end

---The closest windows with a view, and where their light comes from and goes.
local function closest()
    local me, out = GetFinalRenderedCamCoord(), {}
    for _, f in ipairs(frames) do
        if not f.open and DoesEntityExist(f.entity) and IsEntityVisible(f.entity) then
            local from = GetOffsetFromEntityInWorldCoords(f.entity, -0.8, 0.0, 1.9)
            local far = #(me - from)
            if far < NEAR then out[#out + 1] = { far = far, from = from, to = GetOffsetFromEntityInWorldCoords(f.entity, 1.2, 0.0, 0.4) - from } end
        end
    end
    table.sort(out, function(a, b) return a.far < b.far end)
    for i = #out, MOST + 1, -1 do out[i] = nil end
    return out
end

local function run()
    if running then return end
    running = true
    CreateThread(function()
        local near, look = {}, 0
        while #frames > 0 do
            local now = timeNow()
            if GetGameTimer() > look then
                look = GetGameTimer() + 500
                near = closest()
                if pictures() and HasStreamedTextureDictLoaded(HERE.dict) then hang(now.id) else RequestStreamedTextureDict(HERE.dict, false) end
            end
            local c = now.light
            if c then
                for _, w in ipairs(near) do
                    DrawSpotLight(w.from.x, w.from.y, w.from.z, w.to.x, w.to.y, w.to.z, c[1], c[2], c[3], 7.0, c[4], 0.0, 45.0, 1.0)
                end
            end
            Wait((c and #near > 0) and 0 or 250)
        end
        hang(nil)
        running = false
    end)
end

---The windows that stand now. An empty list puts everything away.
---@param list { entity: integer, open: boolean }[]
function DpsWindows(list)
    frames = list
    if #frames > 0 then run() end
end

---Shows another time of day in the windows, to see how a room looks. nil goes back to the clock.
function DpsWindowsTime(id) forced = id end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then hang(nil) end
end)
