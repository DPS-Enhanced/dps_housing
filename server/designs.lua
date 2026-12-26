-- Designs: a plan with a name, to use again in any home it fits. A home that used one has its own
-- copy, so changing or deleting a design never changes a home.
-- Staff, and real estate agents on duty, may save and use them. A design is deleted by whoever made
-- it, or by staff.

local Designs = {}   -- id -> { name, plan, needs, by }
local saving = {}    -- names on their way to the database, so two saves at once cannot share one
local ready = false
local MOST <const> = 200

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_designs (
        id INT NOT NULL AUTO_INCREMENT,
        name VARCHAR(64) NOT NULL,
        plan LONGTEXT NOT NULL,
        made_by VARCHAR(50) DEFAULT NULL,
        made_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (id))]])
    local n, bad = 0, 0
    for _, r in ipairs(MySQL.query.await('SELECT id, name, plan, made_by FROM dps_housing_designs') or {}) do
        local plan = DpsPlan.read(json.decode(r.plan), DpsPlan.ANY)
        if plan then
            Designs[r.id] = { name = r.name, plan = plan, needs = DpsPlan.needs(plan), by = r.made_by }
            n = n + 1
        else
            bad = bad + 1
        end
    end
    ready = true
    print(('[dps_housing] %d designs loaded, %d left out'):format(n, bad))
end)

local function cidOf(src)
    local player = QBCore.Functions.GetPlayer(src)
    return player and player.PlayerData.citizenid
end

local function mayDelete(src, design)
    local may, as = CanMakeProperty(src)
    return may and (as == 'staff' or (design.by ~= nil and design.by == cidOf(src)))
end

---Every design, by name. Without the plans: one is fetched when it is used.
lib.callback.register('dps_housing:designs', function(src)
    if not CanMakeProperty(src) then return nil end
    while not ready do Wait(50) end
    local out = {}
    for id, d in pairs(Designs) do
        out[#out + 1] = { id = id, name = d.name, pieces = #d.plan.walls + #d.plan.floors + #d.plan.stairs, needs = d.needs, mine = mayDelete(src, d) == true }
    end
    table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
    return out
end)

lib.callback.register('dps_housing:designGet', function(src, id)
    if not CanMakeProperty(src) then return nil, 'only staff and real estate agents can use designs' end
    local d = Designs[tonumber(id)]
    if not d then return nil, 'that design is gone' end
    return d.plan
end)

lib.callback.register('dps_housing:designSave', function(src, name, raw)
    if not CanMakeProperty(src) then return false, 'only staff and real estate agents can save designs' end
    if not ready then return false, 'try again in a moment' end
    if type(name) ~= 'string' or #name > 120 then return false, 'a name has 2 to 30 letters' end
    name = name:gsub('%c', ''):gsub('^%s+', ''):gsub('%s+$', '')
    local long = utf8.len(name)
    if not long or long < 2 or long > 30 then return false, 'a name has 2 to 30 letters' end
    local plan, why = DpsPlan.read(raw, DpsPlan.ANY)
    if not plan then return false, why end
    if #plan.walls + #plan.floors + #plan.stairs == 0 then return false, 'draw something first' end
    local key, n = name:lower(), 0
    if saving[key] then return false, 'there is a design with this name' end
    for _, d in pairs(Designs) do
        if d.name:lower() == key then return false, 'there is a design with this name' end
        n = n + 1
    end
    for _ in pairs(saving) do n = n + 1 end
    if n >= MOST then return false, ('there are %d designs, delete one first'):format(MOST) end

    local cid = cidOf(src)
    saving[key] = true
    local ok, id = pcall(MySQL.insert.await, 'INSERT INTO dps_housing_designs (name, plan, made_by) VALUES (?, ?, ?)', { name, json.encode(plan), cid })
    saving[key] = nil
    if not ok or not id then
        print(('[dps_housing] design "%s" was not saved: %s'):format(name, tostring(id)))
        return false, 'the database did not save it'
    end
    Designs[id] = { name = name, plan = plan, needs = DpsPlan.needs(plan), by = cid }
    print(('[dps_housing] design %d "%s" saved by %s'):format(id, name, tostring(cid)))
    return true
end)

lib.callback.register('dps_housing:designDelete', function(src, id)
    id = tonumber(id)
    local d = id and Designs[id]
    if not d then return false, 'that design is gone' end
    if not mayDelete(src, d) then return false, 'only staff and whoever made it can delete it' end
    MySQL.query.await('DELETE FROM dps_housing_designs WHERE id = ?', { id })
    Designs[id] = nil
    print(('[dps_housing] design %d "%s" deleted by %s'):format(id, d.name, tostring(cidOf(src))))
    return true
end)
