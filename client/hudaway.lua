-- The DPS HUD is away while somebody looks for, makes or changes a home: every screen, and every
-- step in the world between two screens. Whoever needs it away holds it, and it returns when the
-- last one lets go. It waits a moment first, so it does not blink between one step and the next.

local holds, away = 0, false

local function set(on)
    if away == on then return end
    away = on
    if GetResourceState('dps_hud') == 'started' then exports.dps_hud:Away('housing', on) end
end

---@param on boolean true to hold the HUD away, false to let go. Every true needs its own false.
function DpsHud(on)
    holds = math.max(0, holds + (on and 1 or -1))
    if on then return set(true) end
    SetTimeout(500, function() if holds == 0 then set(false) end end)
end

---Runs one job in the world (marking a door, a look inside) with the HUD away. However it ends,
---by a cancel or a fault, the HUD comes back.
function DpsWork(job)
    DpsHud(true)
    CreateThread(function()
        local ok, err = xpcall(job, debug.traceback)
        DpsHud(false)
        if not ok then error(err, 0) end
    end)
end
