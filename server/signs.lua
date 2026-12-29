-- DPS: sale signs. A real estate agent on duty stands a sign anywhere near a home that is on the
-- market: on the lawn, at the kerb, on the corner. Anyone can look at a sign to read the listing
-- and mark the home on their map. A sign comes down by itself when the home is sold, rented or
-- taken off the market.
--
-- The signs are rows in dps_housing_signs. Every game is told about them through
-- GlobalState.dpsSigns and stands the props itself: see client/signs.lua.

local R = DpsRealtor
local CFG = Config.SaleSigns
local Signs = {}   -- sign id (number) -> { id, property, x, y, z, h, style }

local function publish()
    local list = {}
    for _, s in pairs(Signs) do list[#list + 1] = s end
    GlobalState.dpsSigns = list
end

---Is the home on the market, for sale or for rent?
local function onMarket(id)
    local property = PropertiesTable[id]
    if not property then return false end
    local fs = property.propertyData.for_sale
    return fs == true or fs == 1 or (DpsForRent ~= nil and DpsForRent(id))
end

-- The map has for-sale signs of its own, at houses the game never sells (shared/map_signs.lua). One
-- that stands by a home of ours is hidden while that home is off the market, and is back when the
-- home is for sale or rent again.
local BY_LINE = 3.0     -- metres outside a property's lines a sign may stand: they are put at the kerb
local BY_DOOR = 15.0    -- metres from the front door, for a home that has no lines yet

---The homes a map sign belongs to: all on the property it stands on, or the one with no lines closest to it.
local function homesBy(sign)
    local homes = DpsLots.homesAt(sign.x, sign.y, BY_LINE)
    if homes then return homes end
    homes = {}
    local best = BY_DOOR
    for id, property in pairs(PropertiesTable) do
        local pd = property.propertyData
        local door = not pd.apartment and not DpsLots.has(id) and R.doorOf(pd)
        local d = door and #(door - vector3(sign.x, sign.y, sign.z))
        if d and d < best then homes, best = { id }, d end
    end
    return homes
end

---Tells every game which of the map's own signs to hide.
function DpsMapSigns()
    local hide = {}
    for i, sign in ipairs(DpsMapSignSpots) do
        local homes = homesBy(sign)
        local up = #homes == 0
        for _, id in ipairs(homes) do up = up or onMarket(id) end
        if not up then hide[#hide + 1] = i end
    end
    GlobalState.dpsMapSigns = hide
end

---Takes down every sign whose home is gone or off the market. Called on every change to a home.
function DpsSignsSweep()
    -- with no homes loaded yet there is nothing to judge by
    if not next(PropertiesTable) then return end
    DpsMapSigns()
    local gone = {}
    for id, s in pairs(Signs) do
        if not onMarket(s.property) then gone[#gone + 1] = id end
    end
    if #gone == 0 then return end
    for _, id in ipairs(gone) do
        Signs[id] = nil
        MySQL.query('DELETE FROM dps_housing_signs WHERE id = ?', { id })
    end
    publish()
end

---An agent stands a sign where they are.
lib.callback.register('dps_housing:signPlace', function(src, propertyId, spot, style)
    local ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty only' end
    local id = tostring(propertyId)
    local property = PropertiesTable[id]
    if not property then return false, 'that home is gone' end
    if not onMarket(id) then return false, 'that home is not on the market' end
    style = math.floor(tonumber(style) or 1)
    if not CFG.models[style] then return false, 'no such sign' end

    if type(spot) ~= 'table' then return false, 'bad spot' end
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do
        if type(spot[k]) ~= 'number' or spot[k] ~= spot[k] or math.abs(spot[k]) > 10000 then return false, 'bad spot' end
    end
    local at = vector3(spot.x, spot.y, spot.z)
    if #(GetEntityCoords(GetPlayerPed(src)) - at) > 6.0 then return false, 'stand where the sign goes' end
    local door = R.doorOf(property.propertyData)
    if not door or #(door - at) > CFG.reach then
        return false, ('a sign stands within %d feet of the home'):format(math.floor(CFG.reach * 3.281))
    end

    local count = 0
    for _, s in pairs(Signs) do
        if s.property == id then count = count + 1 end
    end
    if count >= CFG.limit then return false, ('a home has %d signs at most'):format(CFG.limit) end

    local player = QBCore.Functions.GetPlayer(src)
    local signId = MySQL.insert.await(
        'INSERT INTO dps_housing_signs (property_id, x, y, z, h, style, agency, placed_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { tonumber(id), spot.x, spot.y, spot.z, spot.h, style, agency ~= 'staff' and agency or nil,
            player and player.PlayerData.citizenid })
    if not signId then return false, 'not saved' end
    Signs[signId] = { id = signId, property = id, x = spot.x, y = spot.y, z = spot.z, h = spot.h, style = style }
    publish()
    Framework.ox.SendLog(('sale sign %s stood for property %s'):format(signId, id), 'house.sign.placed', src,
        { sign = signId, property_id = id })
    return true
end)

---An agent takes a sign down.
lib.callback.register('dps_housing:signRemove', function(src, signId)
    if not CanMakeProperty(src) then return false, 'real estate on duty only' end
    signId = tonumber(signId)
    local s = signId and Signs[signId]
    if not s then return false, 'that sign is gone' end
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(s.x, s.y, s.z)) > 10.0 then return false, 'stand at the sign' end
    Signs[signId] = nil
    MySQL.query('DELETE FROM dps_housing_signs WHERE id = ?', { signId })
    publish()
    Framework.ox.SendLog(('sale sign %s taken down'):format(signId), 'house.sign.removed', src,
        { sign = signId, property_id = s.property })
    return true
end)

---What a sign says to someone who looks at it.
lib.callback.register('dps_housing:signInfo', function(_, signId)
    local s = Signs[tonumber(signId) or 0]
    local property = s and PropertiesTable[s.property]
    if not property or not onMarket(s.property) then return nil end
    local pd = property.propertyData
    local d = R.deals[s.property] or {}
    local fs = pd.for_sale == true or pd.for_sale == 1
    local door = R.doorOf(pd)
    local price = tonumber(pd.price) or 0
    return {
        street = pd.street,
        description = pd.description,
        shell = DpsShellFacts(pd.shell),
        price = fs and price or nil,
        alone = fs and R.alonePrice(price) or nil,
        rent = DpsForRent(s.property) and d.rent or nil,
        hours = math.floor(Config.Rent.period / 60),
        door = door and { x = door.x, y = door.y } or nil,
    }
end)

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_signs (
        id INT NOT NULL AUTO_INCREMENT,
        property_id INT NOT NULL,
        x FLOAT NOT NULL, y FLOAT NOT NULL, z FLOAT NOT NULL, h FLOAT NOT NULL,
        style TINYINT NOT NULL DEFAULT 1,
        agency VARCHAR(50) DEFAULT NULL,
        placed_by VARCHAR(50) DEFAULT NULL,
        placed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (id))]])
    for _, row in ipairs(MySQL.query.await('SELECT id, property_id, x, y, z, h, style FROM dps_housing_signs') or {}) do
        Signs[row.id] = { id = row.id, property = tostring(row.property_id), x = row.x, y = row.y, z = row.z, h = row.h, style = row.style }
    end
    publish()
end)
