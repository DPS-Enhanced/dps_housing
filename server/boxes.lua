-- Furniture that is bought but not placed yet. It waits in boxes. A box was sent to one home and can be
-- unpacked there by anyone who may furnish it. When its buyer has no key to that home any more, the box
-- goes along to whatever home the buyer has next.

local FREE, TYPE_OF = {}, {}   -- model -> the free piece; model -> what it does (a door)
for _, group in ipairs(Config.Furnitures) do
    for _, piece in ipairs(group.items) do
        if piece.price == 0 and piece.type then FREE[piece.object] = piece
        elseif piece.type then TYPE_OF[piece.object] = piece.type end
    end
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_boxes (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        citizenid VARCHAR(64) NOT NULL,
        property_id INT NOT NULL,
        object VARCHAR(96) NOT NULL,
        label VARCHAR(128) NOT NULL,
        INDEX (citizenid), INDEX (property_id)
    )]])
end)

local function mayFurnish(property, cid)
    if not property or not cid then return false end
    return property.propertyData.owner == cid or (Config.AccessCanEditFurniture and property:CheckForAccess(cid))
end

---The boxes this citizen can unpack in this home.
local function boxesIn(property, cid)
    local rows = MySQL.query.await('SELECT id, citizenid, property_id, object, label FROM dps_housing_boxes WHERE property_id = ? OR citizenid = ? ORDER BY id',
        { tonumber(property.property_id), cid }) or {}
    local out = {}
    for _, row in ipairs(rows) do
        if tostring(row.property_id) == property.property_id then
            if mayFurnish(property, row.citizenid) then out[#out + 1] = row end
        elseif not mayFurnish(PropertiesTable[tostring(row.property_id)], cid) then
            out[#out + 1] = row
        end
    end
    return out
end

---@return boolean, integer
local function addBoxes(property_id, cid, items)
    local queries = {}
    for i, item in ipairs(items) do
        queries[i] = { query = 'INSERT INTO dps_housing_boxes (citizenid, property_id, object, label) VALUES (?, ?, ?, ?)',
            values = { cid, tonumber(property_id), item.object, tostring(item.label or item.object):sub(1, 128) } }
    end
    if #queries == 0 or not MySQL.transaction.await(queries) then return false, 0 end
    return true, #queries
end

---Whose box a piece goes into when it is packed: the one who bought it, as long as they still belong to
---this home. Else the owner of the home, also while a tenant lives there.
local function goesTo(property, piece)
    local landlord = DpsLandlordOf(property.property_id)
    if piece.by and (piece.by == landlord or property:CheckForAccess(piece.by)) then return piece.by end
    return landlord or property.propertyData.owner
end

---How many pieces of furniture a home has, without the free ones.
function DpsPieces(property)
    local n = 0
    for _, piece in ipairs(property.propertyData.furnitures or {}) do
        if not (piece.type and FREE[piece.object]) then n = n + 1 end
    end
    return n
end

---A home is sold: the seller's furniture goes in boxes, which come along to their next home. A piece that
---somebody with a key bought goes in theirs. The free pieces just go. The home changes hands in the same
---write, so furniture is never lost or doubled.
---keep: the furniture is sold along. It stays where it stands and is the buyer's, whoever bought it.
---@return table[]? pieces what stood there. Nil: nothing was written, the furniture is still there.
function DpsPackHome(property, seller, buyer, keep)
    local pd, id = property.propertyData, tonumber(property.property_id)
    local pieces = pd.furnitures or {}
    if keep then
        for _, piece in ipairs(pieces) do piece.by = nil end
        property:UpdateFurnitures(pieces)
        return pieces, 0
    end
    local queries, boxed = { { query = 'UPDATE properties SET furnitures = "[]", has_access = "[]", owner_citizenid = ?, for_sale = 0 WHERE property_id = ?',
        values = { buyer, id } } }, 0
    for _, piece in ipairs(pieces) do
        if not (piece.type and FREE[piece.object]) then
            local to = piece.by and lib.table.contains(pd.has_access or {}, piece.by) and piece.by or seller
            boxed = boxed + 1
            queries[#queries + 1] = { query = 'INSERT INTO dps_housing_boxes (citizenid, property_id, object, label) VALUES (?, ?, ?, ?)',
                values = { to, id, piece.object, tostring(piece.label or piece.object):sub(1, 128) } }
        end
    end
    pd.furnitures = {}   -- first, so nobody packs a piece while this is written
    local ok, done = pcall(MySQL.transaction.await, queries)
    if not (ok and done) then
        for _, piece in ipairs(pd.furnitures) do pieces[#pieces + 1] = piece end
        pd.furnitures = pieces
        return nil, 0
    end
    property:UpdateFurnitures(pd.furnitures)
    if next(property.playersInGarden) then property:UpdateFurnitures(pd.furnitures, true) end
    return pieces, boxed
end

local function number(n, most) return type(n) == 'number' and n == n and math.abs(n) <= most end
local function spot(v, most)
    local kind = type(v)
    if kind ~= 'table' and kind ~= 'vector3' then return nil end
    if not (number(v.x, most) and number(v.y, most) and number(v.z, most)) then return nil end
    return { x = v.x + 0.0, y = v.y + 0.0, z = v.z + 0.0 }
end

local function tell(src, text, kind) Framework[Config.Notify].Notify(src, text, kind) end

lib.callback.register('dps_housing:boxes', function(src, property_id)
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(src)
    if not mayFurnish(property, cid) then return {} end
    local out, at = {}, {}
    for _, row in ipairs(boxesIn(property, cid)) do
        local group = at[row.object]
        if not group then
            group = { object = row.object, label = row.label, count = 0 }
            at[row.object], out[#out + 1] = group, group
        end
        group.count = group.count + 1
    end
    return out
end)

local busy = {}   -- player -> unpacking right now

local function place(src, property, cid, items, isGarden)
    local waiting = {}
    for _, row in ipairs(boxesIn(property, cid)) do
        waiting[row.object] = waiting[row.object] or {}
        table.insert(waiting[row.object], row)
    end

    local have = {}
    for _, v in ipairs(property.propertyData.furnitures) do if v.type then have[v.type] = (have[v.type] or 0) + 1 end end

    local placed = {}
    for i = 1, #items do
        local item = items[i]
        local at, turned = spot(item.position, 20000), spot(item.rotation, 1000)
        local free = item.type and FREE[item.object]
        local piece
        if at and turned and free then
            if (have[free.type] or 0) < free.max then
                have[free.type] = (have[free.type] or 0) + 1
                piece = { object = free.object, label = free.label, type = free.type }
            end
        elseif at and turned and waiting[item.object] then
            local row = table.remove(waiting[item.object])
            -- the row is taken first: a box can never be unpacked twice
            if row and MySQL.update.await('DELETE FROM dps_housing_boxes WHERE id = ?', { row.id }) == 1 then
                piece = { object = row.object, label = row.label, type = TYPE_OF[row.object], by = row.citizenid }
            end
        end
        if piece then
            piece.id = tostring(math.random(100000, 999999) .. property.property_id)
            piece.position, piece.rotation = at, turned
            placed[#placed + 1] = piece
        end
    end
    if #placed == 0 then return tell(src, 'That is not in your boxes any more.', 'error') end

    local pd = property.propertyData
    local first = true
    for _, v in ipairs(pd.furnitures) do if v.type == 'storage' then first = false break end end
    for _, piece in ipairs(placed) do
        if piece.type == 'storage' then
            local stash = ('property_%s'):format(pd.property_id)
            Framework[Config.Inventory].RegisterInventory(first and stash or stash .. piece.id,
                ('Property: %s#%s'):format(pd.apartment or pd.street, pd.property_id), Config.Shells[pd.shell].stash)
        end
        pd.furnitures[#pd.furnitures + 1] = piece
    end
    property:UpdateFurnitures(pd.furnitures, isGarden)

    tell(src, #placed == 1 and ('Placed: %s'):format(placed[1].label) or ('Placed %d pieces'):format(#placed), 'success')
    local objects = {}
    for i, piece in ipairs(placed) do objects[i] = piece.object end
    Framework.ox.SendLog(('placed %d furniture in property %s'):format(#placed, property.property_id),
        'house.furniture.placed', src, { property_id = property.property_id, objects = objects })
end

RegisterNetEvent('dps_housing:placeFurniture', function(property_id, items, isGarden)
    local src = source
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(src)
    if busy[src] or not mayFurnish(property, cid) or type(items) ~= 'table' or #items < 1 or #items > 200 then return end
    for i = 1, #items do
        if type(items[i]) ~= 'table' or type(items[i].object) ~= 'string' then return end
    end
    busy[src] = true
    local ok, err = pcall(place, src, property, cid, items, isGarden == true)
    busy[src] = nil
    if not ok then print(('[dps_housing] unpacking in property %s failed: %s'):format(property.property_id, err)) end
    TriggerClientEvent('dps_housing:boxesChanged', src)
end)

-- Taken out of the room: back into its box. The free pieces just go.
RegisterNetEvent('ps-housing:server:removeFurniture', function(property_id, itemid)
    local src = source
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(src)
    if not mayFurnish(property, cid) then return end
    if DpsSoldFurnished(property_id) then
        TriggerClientEvent('dps_housing:boxesChanged', src)
        return tell(src, 'This home is for sale with its furniture. Take it off the market first.', 'error')
    end

    local list = property.propertyData.furnitures
    for k, v in ipairs(list) do
        if v.id == itemid then
            table.remove(list, k)
            property:UpdateFurnitures(list)
            local free = v.type and FREE[v.object]
            local to = not free and goesTo(property, v)
            if to then
                addBoxes(property.property_id, to, { { object = v.object, label = v.label } })
                tell(src, to == cid and 'Back in your boxes.' or 'Back in the boxes of the one it belongs to.', 'success')
                TriggerClientEvent('dps_housing:boxesChanged', src)
            end
            Framework.ox.SendLog(('packed furniture %s (%s) in property %s'):format(v.label or '?', v.object or '?', property.property_id),
                'house.furniture.removed', src, { property_id = property.property_id, object = v.object, boxed_for = to or nil })
            return
        end
    end
end)

-- Moved: only the spot changes, whatever else the player's game sends.
RegisterNetEvent('ps-housing:server:updateFurniture', function(property_id, item)
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(source)
    if type(item) ~= 'table' or not mayFurnish(property, cid) then return end
    local at, turned = spot(item.position, 20000), spot(item.rotation, 1000)
    if not at or not turned then return end

    local list = property.propertyData.furnitures
    for _, v in ipairs(list) do
        if v.id == item.id then
            v.position, v.rotation, v.movedObject = at, turned, true
            return property:UpdateFurnitures(list)
        end
    end
end)

AddEventHandler('playerDropped', function() busy[source] = nil end)

-- ---------------------------------------------------------------------------------------------
-- For a furniture store. The store takes the money, these say where it can go and put it there.

---The homes a player can send furniture to: their own and rented ones first, then those they have a key to.
---@return { id: string, name: string, address: string }[]
exports('FurnitureHomes', function(src)
    local cid, out = GetCitizenid(src), {}
    for id, property in pairs(PropertiesTable) do
        if mayFurnish(property, cid) then
            local pd = property.propertyData
            local name = pd.apartment or pd.street or 'Home'
            local own = pd.owner == cid
            out[#out + 1] = { id = tostring(id), own = own, address = pd.street or pd.region or name,
                name = own and name or ('%s (you have a key)'):format(name) }
        end
    end
    table.sort(out, function(a, b)
        if a.own ~= b.own then return a.own end
        return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
    end)
    return out
end)

---Puts bought pieces in the boxes of a home: all of them or none.
---@param items { object: string, label: string? }[]
---@return boolean ok, integer count, string? why
exports('AddExternalFurnitures', function(src, property_id, items)
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(src)
    if not mayFurnish(property, cid) then return false, 0, 'You have no key to that home' end
    local ok, count = addBoxes(property_id, cid, items)
    if not ok then return false, 0, 'The delivery failed' end
    local objects = {}
    for i, item in ipairs(items) do objects[i] = item.object end
    Framework.ox.SendLog(('%d furniture delivered to property %s'):format(count, property_id),
        'house.furniture.bought', src, { property_id = tostring(property_id), objects = objects })
    TriggerClientEvent('dps_housing:boxesChanged', src)
    return true, count
end)

---How many pieces of one model a home has, placed or in boxes.
exports('CountFurniture', function(property_id, object)
    local property = PropertiesTable[tostring(property_id)]
    if not property then return 0 end
    local n = MySQL.scalar.await('SELECT COUNT(*) FROM dps_housing_boxes WHERE property_id = ? AND object = ?', { tonumber(property_id), object }) or 0
    for _, v in ipairs(property.propertyData.furnitures) do if v.object == object then n = n + 1 end end
    return n
end)
