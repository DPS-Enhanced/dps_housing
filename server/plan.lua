-- What was built inside each home (shared/plan.lua says what a plan is). It is kept apart from the
-- furniture, so an eviction empties the home and leaves the walls standing. A plan belongs to the
-- shell it was drawn in: in another shell it is not shown.
-- Staff, and real estate agents on duty, may draw, and only from inside the home.

local Plans = {}     -- property id (string) -> { model, plan }
local Drawing = {}   -- property id (string) -> the player drawing in it
local ready = false

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_plans (
        property_id INT NOT NULL,
        model VARCHAR(64) NOT NULL,
        plan LONGTEXT NOT NULL,
        made_by VARCHAR(50) DEFAULT NULL,
        made_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (property_id))]])
    MySQL.query.await('DELETE b FROM dps_housing_plans b LEFT JOIN properties p ON p.property_id = b.property_id WHERE p.property_id IS NULL')
    local n = 0
    for _, r in ipairs(MySQL.query.await('SELECT property_id, model, plan FROM dps_housing_plans') or {}) do
        local plan = json.decode(r.plan)
        plan.set, plan.ceilings = plan.set or DpsPlan.SET, plan.ceilings or {}
        plan.names = plan.names or {}
        Plans[tostring(r.property_id)] = { model = r.model, plan = plan }
        n = n + 1
    end
    ready = true
    print(('[dps_housing] %d built homes loaded'):format(n))
end)

---The home, its shell's model and its grid for each set of pieces. Nil when it is not in a box shell that has been measured.
local function boxOf(id)
    local property = PropertiesTable[id]
    local shell = property and Config.Shells[property.propertyData.shell]
    local model = shell and shell.model
    if not DpsPlan.isBox(model) then return nil end
    local d = DpsShellDims(model)
    if not d then return nil end
    return property, model, DpsPlan.sizes(d.w, d.d, d.h)
end

local function planOf(id, model)
    local p = Plans[id]
    return p and p.model == model and p.plan or nil
end

---May this player draw in this home now? They have to stand in it.
local function mayDraw(src, property)
    return CanMakeProperty(src) and property.playersInside[tostring(src)] == true
end

---May this player change the looks of this home now? The one who bought it may, from inside. A tenant may not.
local function mayDesign(src, id, property)
    return property.propertyData.owner == GetCitizenid(src) and property.playersInside[tostring(src)] == true and not DpsRentBusy(id)
end

lib.callback.register('dps_housing:plan', function(src, id)
    while not ready do Wait(50) end
    id = tostring(id)
    local property, model, size = boxOf(id)
    -- somebody who comes back to the server inside their own home is not marked as inside
    if not property or not (property.playersInside[tostring(src)] or property:CheckForAccess(GetCitizenid(src))) then return nil end
    local plan, may = planOf(id, model), mayDraw(src, property) == true
    return { plan = plan, size = size, may = may, design = plan ~= nil and (may or mayDesign(src, id, property)) }
end)

---looks: they only want to change looks, which the owner may do too.
lib.callback.register('dps_housing:planStart', function(src, id, looks)
    id = tostring(id)
    local property, model = boxOf(id)
    if not property then return false, 'This home is not in a box shell.' end
    local all, plan = mayDraw(src, property), planOf(id, model)
    if not all and not (looks and mayDesign(src, id, property)) then
        return false, looks and 'Only the owner, staff and real estate agents can redecorate.' or 'Only staff and real estate agents can build.'
    end
    if looks and not plan then return false, 'Nothing is built in this home yet.' end
    local other = Drawing[id]
    if other and other ~= src and GetPlayerName(other) then return false, 'Somebody is already building here.' end
    Drawing[id] = src
    return { plan = plan, only = not all }
end)

local function done(src, id)
    if Drawing[id] == src then Drawing[id] = nil end
end

RegisterNetEvent('dps_housing:planEnd', function(id) done(source, tostring(id)) end)
AddEventHandler('playerDropped', function()
    for id, src in pairs(Drawing) do
        if src == source then Drawing[id] = nil end
    end
end)

lib.callback.register('dps_housing:planSave', function(src, id, raw)
    id = tostring(id)
    local property, model, size = boxOf(id)
    if not property then return false, 'this home is not in a box shell' end
    local all = mayDraw(src, property)
    if not all and not mayDesign(src, id, property) then return false, 'only the owner, staff and real estate agents can change this home, from inside' end
    if Drawing[id] ~= src then return false, 'open it again first' end
    local plan, why = DpsPlan.read(raw, size)
    if not plan then return false, why end
    if not all then
        local was = planOf(id, model)
        if not was or not DpsPlan.sameHouse(was, plan) then return false, 'an owner can change looks, not walls' end
        plan.names = was.names
    end

    local player = QBCore.Functions.GetPlayer(src)
    local cid = player and player.PlayerData.citizenid
    local count = DpsPlan.count(plan)
    if count == 0 then
        MySQL.query.await('DELETE FROM dps_housing_plans WHERE property_id = ?', { tonumber(id) })
        Plans[id] = nil
    else
        MySQL.query.await([[INSERT INTO dps_housing_plans (property_id, model, plan, made_by) VALUES (?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE model = VALUES(model), plan = VALUES(plan), made_by = VALUES(made_by)]],
            { tonumber(id), model, json.encode(plan), cid })
        Plans[id] = { model = model, plan = plan }
    end
    for inside in pairs(property.playersInside) do
        TriggerClientEvent('dps_housing:planChanged', tonumber(inside), id, plan)
    end
    print(('[dps_housing] property %s: %d walls, %d floors, %d ceilings and %d stairs saved by %s'):format(id, #plan.walls, #plan.floors, #plan.ceilings, #plan.stairs, tostring(cid)))
    return true
end)

---A home is gone, and what was built in it.
function DpsPlanGone(id)
    id = tostring(id)
    Plans[id], Drawing[id] = nil, nil
    MySQL.update('DELETE FROM dps_housing_plans WHERE property_id = ?', { tonumber(id) })
end
