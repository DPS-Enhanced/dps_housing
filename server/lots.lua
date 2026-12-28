-- Property lines. Every new home stands on a lot: its lines are drawn first, and the front door,
-- the garage and the yard are inside them. Two lots never cross. A lot can hold several homes.
-- The yard of a lot with one shell home is that home's garden. A shared yard is nobody's garden.
-- Homes made before the lines have none until staff draw them, and work as they did.
-- The sums are in shared/lots.lua. The client draws (client/lots.lua), and all of it is checked here.

DpsLots = {}

local Lots = {}      -- lot id -> { parts }
local HomeLot = {}   -- property id (string) -> lot id
local SLACK = 0.5    -- a door sits in a wall, and a wall may stand on the line
local loaded = false

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_lots (
        id INT NOT NULL AUTO_INCREMENT,
        parts LONGTEXT NOT NULL,
        made_by VARCHAR(50) DEFAULT NULL,
        made_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (id))]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_lot_homes (
        property_id INT NOT NULL,
        lot_id INT NOT NULL,
        PRIMARY KEY (property_id))]])
    -- a lot with no home left on it would hold its land for nobody
    MySQL.query.await('DELETE h FROM dps_housing_lot_homes h LEFT JOIN properties p ON p.property_id = h.property_id WHERE p.property_id IS NULL')
    MySQL.query.await('DELETE l FROM dps_housing_lots l LEFT JOIN dps_housing_lot_homes h ON h.lot_id = l.id WHERE h.lot_id IS NULL')
    local count = 0
    for _, r in ipairs(MySQL.query.await('SELECT id, parts FROM dps_housing_lots') or {}) do
        Lots[r.id] = { parts = json.decode(r.parts) }
        count = count + 1
    end
    for _, r in ipairs(MySQL.query.await('SELECT property_id, lot_id FROM dps_housing_lot_homes') or {}) do
        HomeLot[tostring(r.property_id)] = r.lot_id
    end
    loaded = true
    DpsMapSigns()
    print(('[dps_housing] %d properties with lines loaded'):format(count))
end)

---The parts a client sent, read into plain numbers. Nil when they are not a lot.
local function read(parts)
    if type(parts) ~= 'table' or #parts < 1 or #parts > DpsLot.MAX_PARTS then return nil end
    local out = {}
    for i, points in ipairs(parts) do
        if type(points) ~= 'table' or #points < 3 or #points > DpsLot.MAX_CORNERS then return nil end
        out[i] = {}
        for k, p in ipairs(points) do
            if type(p) ~= 'table' then return nil end
            local c = {}
            for _, a in ipairs({ 'x', 'y', 'z' }) do
                local v = p[a]
                if type(v) ~= 'number' or v ~= v or math.abs(v) > 10000 then return nil end
                c[a] = math.floor(v * 1000 + 0.5) / 1000
            end
            out[i][k] = c
        end
    end
    return out
end

local function homesOn(lotId)
    local list = {}
    for id, on in pairs(HomeLot) do
        if on == lotId and Property.Get(id) then list[#list + 1] = id end
    end
    table.sort(list, function(a, b) return tonumber(a) < tonumber(b) end)
    return list
end

local function nameOf(lotId)
    local first = homesOn(lotId)[1]
    return first and Property.Get(first).propertyData.street or 'another property'
end

local function zoneOf(pd)
    local zone = pd.zone_data
    if type(zone) == 'string' then zone = json.decode(zone) end
    return type(zone) == 'table' and type(zone.points) == 'table' and #zone.points >= 3 and zone or nil
end

---The yard as a garden zone: one height for every corner, in the middle of the slope. The game
---reads a zone as half as tall as its number: this is the whole slope and 5 metres above and below.
---The client lowers it by 0.2.
function DpsLots.yard(parts)
    local low, high = math.huge, -math.huge
    for _, p in ipairs(parts[1]) do low, high = math.min(low, p.z), math.max(high, p.z) end
    local z, points = (low + high) / 2 + 0.2, {}
    for i, p in ipairs(parts[1]) do points[i] = { x = p.x, y = p.y, z = z } end
    return { points = points, thickness = (high - low) * 2 + 20.0 }
end

---Would a new yard leave furniture on the wrong side? Furniture is sorted into outside and inside
---by where the yard is.
local function outside(zone, p)
    return zone ~= nil and DpsLot.has(zone.points, p.x, p.y)
        and math.abs(p.z - zone.points[1].z) <= (tonumber(zone.thickness) or 40.0) / 4
end

local function strands(pd, zone)
    local old = zoneOf(pd)
    for _, f in ipairs(pd.furnitures or {}) do
        if outside(old, f.position) ~= outside(zone, f.position) then return true end
    end
    return false
end

---Checks a lot against everything around it.
---parts: read already. lotId: the lot being changed or added to, or nil for a new one.
---adding: how many homes are about to be made on it. staff: may change a home someone lives in.
---Returns the homes that will stand on it, or nil and what is wrong.
local function judge(parts, lotId, adding, staff)
    local why = DpsLot.wrong(parts)
    if why then return nil, why end
    for id, lot in pairs(Lots) do
        if id ~= lotId then
            for _, a in ipairs(parts) do
                for _, b in ipairs(lot.parts) do
                    if DpsLot.overlap(a, b) then return nil, ('this crosses %s'):format(nameOf(id)) end
                end
            end
        end
    end

    -- the homes already on it, and homes with no lines yet whose front door is inside
    local homes = {}
    for id, property in pairs(PropertiesTable) do
        local pd = property.propertyData
        local on = HomeLot[tostring(id)]
        if not pd.apartment and (on == nil or on == lotId) then
            local door = DpsRealtor.doorOf(pd)
            local inside = door ~= nil and DpsLot.has(parts[1], door.x, door.y, SLACK)
            if on and door and not inside then return nil, ('the front door of %s is outside the lines'):format(pd.street) end
            if on or inside then homes[#homes + 1] = tostring(id) end
        end
    end

    local alone = #homes + adding == 1
    for _, id in ipairs(homes) do
        local pd = Property.Get(id).propertyData
        if not staff and (pd.owner or (DpsRentBusy and DpsRentBusy(id))) then
            return nil, ('someone lives at %s: staff only'):format(pd.street)
        end
        local g = pd.garage_data
        if type(g) == 'table' and g.x and not DpsLot.hasAny(parts, g.x, g.y, SLACK) then
            return nil, ('the garage of %s is outside the lines'):format(pd.street)
        end
        if pd.shell == 'mlo' then
            local outline = zoneOf(pd)
            for _, p in ipairs(outline and outline.points or {}) do
                if not DpsLot.has(parts[1], p.x, p.y, SLACK) then return nil, ('the building of %s is outside the lines'):format(pd.street) end
            end
        elseif strands(pd, alone and DpsLots.yard(parts) or nil) then
            return nil, ('take the garden furniture of %s inside first'):format(pd.street)
        end
    end
    return homes
end

---The lot of a listing: { id } for one that is there already, or { parts } for a new one.
---Returns { id, parts, homes }, or nil and what is wrong.
function DpsLots.check(data, adding, staff)
    if not loaded or not DpsRealtor then return nil, 'the server is still starting' end
    if type(data) ~= 'table' then return nil, 'draw the property lines first' end
    local parts = data.parts and read(data.parts)
    local id = data.id and tonumber(data.id) or nil
    if data.id and not Lots[id] then return nil, 'that property is gone' end
    if not parts and not id then return nil, 'draw the property lines first' end
    parts = parts or Lots[id].parts
    local homes, why = judge(parts, id, adding, staff)
    if not homes then return nil, why end
    return { id = id, parts = parts, homes = homes, drawn = data.parts ~= nil }
end

local held = 0

---Takes the land at once, before anything waits, so nobody else can draw over it meanwhile.
function DpsLots.hold(lot)
    if lot.id then return end
    held = held + 1
    lot.hold = 'held' .. held
    Lots[lot.hold] = { parts = lot.parts }
end

---Lets the land go again, when the listing was not saved.
function DpsLots.drop(lot)
    if lot.hold then Lots[lot.hold] = nil end
end

---Gives every home on a lot the garden it should have: the yard when it is alone there, or none.
local function settle(lotId, src)
    local homes = homesOn(lotId)
    for _, id in ipairs(homes) do
        local property = Property.Get(id)
        local pd = property.propertyData
        -- a room over the street would be in its own garden
        if pd.shell ~= 'mlo' and not DpsInteriorOf(pd.shell) then
            local want = #homes == 1 and DpsLots.yard(Lots[lotId].parts) or nil
            local has = zoneOf(pd)
            local same = (want == nil) == (has == nil)
            if want and has then
                same = #want.points == #has.points and math.abs(want.thickness - has.thickness) < 0.001
                for i, p in ipairs(want.points) do
                    local q = has.points[i]
                    same = same and math.abs(p.x - q.x) < 0.001 and math.abs(p.y - q.y) < 0.001 and math.abs(p.z - q.z) < 0.001
                end
            end
            if not same then property:UpdateZone({ zone = want, realtorSrc = src }) end
        end
    end
end

---Saves a checked lot, with its homes on it. extra: the home just made on it.
function DpsLots.save(lot, src, extra)
    local player = QBCore.Functions.GetPlayer(src)
    if lot.id then
        -- its last home may have been deleted while this one was being made
        if not Lots[lot.id] then return false end
        if lot.drawn then
            Lots[lot.id].parts = lot.parts
            MySQL.update.await('UPDATE dps_housing_lots SET parts = ? WHERE id = ?', { json.encode(lot.parts), lot.id })
        end
    else
        local id = MySQL.insert.await('INSERT INTO dps_housing_lots (parts, made_by) VALUES (?, ?)',
            { json.encode(lot.parts), player and player.PlayerData.citizenid })
        DpsLots.drop(lot)
        if not id then return false end
        lot.id = id
        Lots[id] = { parts = lot.parts }
    end
    local homes = lib.table.clone(lot.homes)
    if extra then homes[#homes + 1] = tostring(extra) end
    for _, id in ipairs(homes) do
        HomeLot[id] = lot.id
        MySQL.query.await('INSERT INTO dps_housing_lot_homes (property_id, lot_id) VALUES (?, ?) ON DUPLICATE KEY UPDATE lot_id = VALUES(lot_id)',
            { tonumber(id), lot.id })
    end
    settle(lot.id, src)
    DpsMapSigns()
    return true
end

---A home is gone. The last one takes the lot with it. One that is left alone gets the yard.
function DpsLots.leave(id, src)
    id = tostring(id)
    local lotId = HomeLot[id]
    if not lotId then return end
    HomeLot[id] = nil
    MySQL.update('DELETE FROM dps_housing_lot_homes WHERE property_id = ?', { tonumber(id) })
    if #homesOn(lotId) == 0 then
        Lots[lotId] = nil
        MySQL.update('DELETE FROM dps_housing_lots WHERE id = ?', { lotId })
    else
        settle(lotId, src)
    end
end

---The lot of a home: its parts, and how many homes stand on it. Nil when it has no lines.
function DpsLots.of(id)
    local lotId = HomeLot[tostring(id)]
    if not lotId or not Lots[lotId] then return nil end
    return Lots[lotId].parts, #homesOn(lotId), lotId
end

---Does a home have lines?
function DpsLots.has(id) return HomeLot[tostring(id)] ~= nil end

---The homes of the property a spot is on, or the closest one within reach metres. Nil when there is none.
function DpsLots.homesAt(x, y, reach)
    local lotId, best = nil, reach
    for id, lot in pairs(Lots) do
        if type(id) == 'number' then
            local d = DpsLot.has(lot.parts[1], x, y) and 0.0 or DpsLot.toEdge(lot.parts[1], x, y)
            if d < best then lotId, best = id, d end
        end
    end
    return lotId and homesOn(lotId) or nil
end

---The lot a spot is on, or nil.
function DpsLots.at(x, y)
    for id, lot in pairs(Lots) do
        if DpsLot.hasAny(lot.parts, x, y) then return id end
    end
end

---Is the player on a lot, or within reach metres of it? Just after they come out of a shell the
---server may still have them elsewhere, so it waits a little.
function DpsLots.near(src, parts, reach)
    local giveUp = GetGameTimer() + 3000
    repeat
        local ped = GetPlayerPed(src)
        if ped ~= 0 then
            local c = GetEntityCoords(ped)
            if DpsLot.hasAny(parts, c.x, c.y, reach) then return true end
        end
        Wait(100)
    until GetGameTimer() > giveUp
    return false
end

---What an agent sees while drawing: every property with lines near them.
lib.callback.register('dps_housing:lots', function(src)
    if not CanMakeProperty(src) then return nil end
    local c = GetEntityCoords(GetPlayerPed(src))
    local list = {}
    for id, lot in pairs(Lots) do
        if type(id) == 'number' and DpsLot.hasAny(lot.parts, c.x, c.y, 1500.0) then
            list[#list + 1] = { id = id, name = nameOf(id), homes = #homesOn(id), parts = lot.parts }
        end
    end
    return list
end)

---Asked after every corner: is this good, and how many homes would be on it?
---home: the home whose lines are drawn. Its front door has to be inside.
lib.callback.register('dps_housing:lotCheck', function(src, data, adding, home)
    local ok, agency = CanMakeProperty(src)
    if not ok then return { why = 'real estate on duty, or staff, only' } end
    local lot, why = DpsLots.check(data, adding == 1 and 1 or 0, agency == 'staff')
    if lot and home and not lib.table.contains(lot.homes, tostring(home)) then why = 'the front door is outside the lines' end
    return { why = why, homes = lot and #lot.homes or 0 }
end)

---The lines of one home, for its owner and for the people who list homes.
lib.callback.register('dps_housing:lotOf', function(src, id)
    local property = Property.Get(id)
    if not property then return nil end
    local player = QBCore.Functions.GetPlayer(src)
    local mine = player and property.propertyData.owner == player.PlayerData.citizenid
    if not mine and not CanMakeProperty(src) then return nil end
    local parts, homes, lotId = DpsLots.of(id)
    return parts and { id = lotId, parts = parts, homes = homes } or nil
end)
