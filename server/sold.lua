-- When an owner's home is sold (server/realtor.lua): their furniture goes in boxes, what was in the
-- storage goes in their moving storage, and both wait for the next home they buy or rent. The owner need
-- not be in the city. One who was away is told, and given the contract, when they are back.

local MOVED <const> = 'dps_moved'
local opening = {}   -- player -> the server is opening their moving storage right now

local function ox() return GetResourceState('ox_inventory') == 'started' end

local function whose(cid) return { id = MOVED, owner = cid } end

---The moving storage. Its owner is always given with it, so everybody has their own.
local function ready()
    if not ox() then return false end
    exports.ox_inventory:RegisterStash(MOVED, 'Things from your old home', 500, 100000000, true)
    return true
end

local hooked = false
local function hooks()
    if hooked or not ready() then return end
    hooked = true
    -- Only the server opens it, for its owner, in a home of theirs. A changed game could ask for anybody's.
    exports.ox_inventory:registerHook('openInventory', function(p)
        if not opening[p.source] then return false end
    end, { inventoryFilter = { '^' .. MOVED } })
    -- things come out of it, nothing goes in
    exports.ox_inventory:registerHook('swapItems', function(p)
        local from, to = tostring(p.fromInventory), tostring(p.toInventory)
        if from == to then return end
        if to:find(MOVED, 1, true) == 1 or p.action == 'swap' then return false end
    end, { inventoryFilter = { '^' .. MOVED } })
end
CreateThread(hooks)
AddEventHandler('onResourceStart', function(name)
    if name == 'ox_inventory' then hooked = false hooks() end
end)

---@return table items in the moving storage of this citizen
local function waiting(cid)
    if not ready() then return {} end
    return exports.ox_inventory:GetInventoryItems(whose(cid)) or {}
end

---Tells a player's game whether something waits, for the option on their storage unit.
local function show(src, cid)
    Player(src).state:set('dpsMoved', next(waiting(cid)) ~= nil, true)
end

---Moves everything in one stash to the seller's moving storage.
---@return integer moved, integer left
local function moveStash(stash, cid)
    local moved, left = 0, 0
    -- both are loaded before the first thing moves, so nothing waits half way
    waiting(cid)
    for _, item in pairs(exports.ox_inventory:GetInventoryItems(stash) or {}) do
        if exports.ox_inventory:AddItem(whose(cid), item.name, item.count, item.metadata) then
            if exports.ox_inventory:RemoveItem(stash, item.name, item.count, item.metadata, item.slot) then
                moved = moved + 1
            else   -- never in two places
                exports.ox_inventory:RemoveItem(whose(cid), item.name, item.count, item.metadata)
                left = left + 1
            end
        else
            left = left + 1
        end
    end
    return moved, left
end

---What was in the storage of a sold home.
---@param pieces table[] the furniture that stood there
---@return integer moved
function DpsKeepStorage(property, cid, pieces)
    if not ready() then return 0 end
    local pd = property.propertyData
    local base = ('property_%s'):format(property.property_id)
    local names = { base }
    for _, piece in ipairs(pieces) do
        if piece.type == 'storage' then names[#names + 1] = base .. piece.id end
    end
    local moved, left = 0, 0
    for _, name in ipairs(names) do
        local ok, a, b = pcall(function()
            Framework[Config.Inventory].RegisterInventory(name, ('Property: %s'):format(pd.street or property.property_id), Config.Shells[pd.shell].stash)
            return moveStash(name, cid)
        end)
        if ok then moved, left = moved + a, left + b
        else print(('[dps_housing] storage %s of a sold home was not moved: %s'):format(name, a)) end
    end
    if left > 0 then print(('[dps_housing] property %s: %d things of %s could not be moved and are still there'):format(property.property_id, left, cid)) end
    return moved
end

-- ---------------------------------------------------------------------------------------------
-- Telling the seller
-- ---------------------------------------------------------------------------------------------

local function tell(src, note)
    local kept = {}
    if note.pieces > 0 then kept[#kept + 1] = ('%d pieces of furniture'):format(note.pieces) end
    if note.things > 0 then kept[#kept + 1] = 'what was in your storage' end
    TriggerClientEvent('ox_lib:notify', src, { title = 'Your home is sold', type = 'success', duration = 15000,
        description = ('%s sold%s for $%s, paid to your bank.%s'):format(note.street, note.with and ' with its furniture' or '', lib.math.groupdigits(note.price),
            #kept > 0 and (' Kept for your next home: %s.'):format(table.concat(kept, ' and ')) or '') })
    if note.paper then DpsRealtor.paper(src, note.paper.name, note.paper.lines) end
end

---@param note { street: string, price: integer, pieces: integer, things: integer, with: integer?, paper: { name: string, lines: string[] }? }
function DpsTellSeller(cid, note)
    local player = QBCore.Functions.GetPlayerByCitizenId(cid)
    if player then
        show(player.PlayerData.source, cid)
        return tell(player.PlayerData.source, note)
    end
    MySQL.insert.await('INSERT INTO dps_housing_sold (citizenid, note) VALUES (?, ?)', { cid, json.encode(note) })
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_sold (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        citizenid VARCHAR(64) NOT NULL,
        note TEXT NOT NULL,
        INDEX (citizenid)
    )]])
end)

local function welcome(src)
    local cid = GetCitizenid(src)
    if not cid then return end
    show(src, cid)
    for _, row in ipairs(MySQL.query.await('SELECT id, note FROM dps_housing_sold WHERE citizenid = ? ORDER BY id', { cid }) or {}) do
        -- the row goes first: nobody is told twice
        if MySQL.update.await('DELETE FROM dps_housing_sold WHERE id = ?', { row.id }) == 1 then tell(src, json.decode(row.note)) end
    end
end

AddEventHandler('QBCore:Server:PlayerLoaded', function(player)
    local src, cid = player.PlayerData.source, player.PlayerData.citizenid
    SetTimeout(20000, function()   -- once they are in the world and can read it
        local now = QBCore.Functions.GetPlayer(src)
        if now and now.PlayerData.citizenid == cid then welcome(src) end
    end)
end)

-- the script was restarted with players in the city
CreateThread(function()
    Wait(5000)
    for _, src in ipairs(GetPlayers()) do
        src = tonumber(src)
        if QBCore.Functions.GetPlayer(src) then welcome(src) end
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Taking it out in the next home
-- ---------------------------------------------------------------------------------------------

RegisterNetEvent('dps_housing:openMoved', function(property_id)
    local src = source
    local property, cid = PropertiesTable[tostring(property_id)], GetCitizenid(src)
    -- a tenant is the owner in the property data, so a rented home counts
    if not property or not cid or property.propertyData.owner ~= cid or not property.playersInside[tostring(src)] then return end
    hooks()
    if not next(waiting(cid)) then return show(src, cid) end
    opening[src] = true
    local ok, err = pcall(function() exports.ox_inventory:forceOpenInventory(src, 'stash', whose(cid)) end)
    opening[src] = nil
    if not ok then print(('[dps_housing] moving storage of %s did not open: %s'):format(cid, err)) end
end)

AddEventHandler('ox_inventory:closedInventory', function(src, id)
    if type(id) == 'string' and id:find(MOVED, 1, true) == 1 and tonumber(src) then
        local cid = GetCitizenid(src)
        if cid then show(src, cid) end
    end
end)
