-- lua5.4 tests/sold.lua   from the resource folder
-- selling a home while its owner is away: the money, the furniture, the storage, and who may open it
local H, X, E, HOOK, sent, told, threads, db, sold = {}, {}, {}, {}, {}, {}, {}, {}, {}
local nextId, txOk, payFails, updates = 0, true, false, {}
local V = {} V.__sub = function(a, b) return setmetatable({ x = a.x - b.x }, V) end V.__len = function(a) return math.abs(a.x) end
function vector3(x) return setmetatable({ x = x }, V) end vec3 = vector3
Config = { Notify = 'n', Inventory = 'i', AccessCanEditFurniture = true, Shells = { s = { stash = { slots = 9, maxweight = 9 } } }, RealtorGrades = {}, AgencyShare = 0, Rent = {}, Apartments = {},
    Furnitures = { { items = { { object = 'unit', price = 0, label = 'Storage', type = 'storage', max = 2 } } }, { items = { { object = 'sofa', price = 9, label = 'Sofa' } } } } }
Framework = { n = { Notify = function() end }, i = { RegisterInventory = function() end }, ox = { SendLog = function() end } }
CreateThread = function(f) threads[#threads + 1] = f end Wait = function() end SetTimeout = function(_, f) f() end
TriggerClientEvent = function(n, src, d) sent[#sent + 1] = n if d and d.title == 'Your home is sold' then told[#told + 1] = { src = src, text = d.description } end end
TriggerEvent = function() end RegisterNetEvent = function(n, f) H[n] = f end AddEventHandler = function(n, f) E[n] = f end
GetCurrentResourceName = function() return 'dps_housing' end GetResourceState = function(n) return n == 'ox_inventory' and 'started' or 'missing' end
IsPlayerAceAllowed = function() return false end GetPlayerName = function() return 'x' end
local online, bank, states = { [1] = 'BUY', [2] = 'SEL' }, { BUY = 1000000, SEL = 0 }, { {}, {}, {} }
local offline = { SEL = true, BUY = true, FRI = true }
GetPlayers = function() local o = {} for i in pairs(online) do o[#o + 1] = tostring(i) end return o end
GetPlayerPed = function(i) return i end GetEntityCoords = function() return vector3(0) end
Player = function(i) return { state = { set = function(_, k, v) states[i][k] = v end } } end
local function P(cid, src) return { PlayerData = { citizenid = cid, source = src, charinfo = { firstname = cid, lastname = 'X' }, money = { bank = bank[cid] or 0 }, job = {} },
    Functions = { RemoveMoney = function(_, n) if bank[cid] < n then return false end bank[cid] = bank[cid] - n return true end } } end
QBCore = { Functions = { GetPlayer = function(s) return online[s] and P(online[s], s) end,
    GetPlayerByCitizenId = function(c) for s, x in pairs(online) do if x == c then return P(c, s) end end end,
    GetOfflinePlayerByCitizenId = function(c) return offline[c] and P(c) end } }
GetCitizenid = function(s) return online[s] end GetCharName = function(s) return online[s] end CanMakeProperty = function() return false end
DpsGarageClear = function() end DpsLandlordOf = function() end DpsShellFacts = function() end DpsInteriorOf = function() end
json = { encode = function(t) return t end, decode = function(t) return t end }
local function run(q, p)
    if q:find('INSERT INTO dps_housing_boxes') then nextId = nextId + 1 db[#db + 1] = { id = nextId, citizenid = p[1], property_id = p[2], object = p[3], label = p[4] }
    elseif q:find('INSERT INTO dps_housing_sold') then nextId = nextId + 1 sold[#sold + 1] = { id = nextId, citizenid = p[1], note = p[2] }
    elseif q:find('DELETE FROM dps_housing_sold') then for i, r in ipairs(sold) do if r.id == p[1] then table.remove(sold, i) return 1 end end return 0
    elseif q:find('SELECT id, note') then local o = {} for _, r in ipairs(sold) do if r.citizenid == p[1] then o[#o + 1] = r end end return o
    elseif q:find('FROM dps_housing_boxes WHERE property_id') then local o = {} for _, r in ipairs(db) do if r.property_id == p[1] or r.citizenid == p[2] then o[#o + 1] = r end end return o end
    updates[#updates + 1] = q return {}
end
local function call() return setmetatable({ await = run }, { __call = function(_, q, p) return run(q, p) end }) end
MySQL = { query = call(), update = call(), insert = call(), scalar = call(),
    transaction = { await = function(qs) if not txOk then return false end for _, q in ipairs(qs) do run(q.query, q.values) end return true end } }
lib = { callback = { register = function(n, f) H[n] = f end, await = function() end }, math = { groupdigits = tostring },
    table = { contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end } }
-- the inventory
local inv, full = {}, false
local function key(i) return type(i) == 'table' and i.id .. ':' .. i.owner or i end
local opened
exports = setmetatable({ qbx_core = { AddMoney = function(_, cid, _, n) if payFails == cid or not offline[cid] then return false end bank[cid] = bank[cid] + n return true end },
    ox_inventory = { RegisterStash = function() end, registerHook = function(_, n, f) HOOK[n] = f end,
        GetInventoryItems = function(_, i) local o = {} for s, v in pairs(inv[key(i)] or {}) do o[s] = v end return o end,
        AddItem = function(_, i, name, n, meta) if full then return false end local k = key(i) inv[k] = inv[k] or {} table.insert(inv[k], { name = name, count = n, metadata = meta, slot = #inv[k] + 1 }) return true end,
        RemoveItem = function(_, i, _, _, _, slot) inv[key(i)][slot] = nil return true end,
        forceOpenInventory = function(_, src, _, i) opened = HOOK.openInventory({ source = src, inventoryId = key(i) }) ~= false and key(i) or nil end } },
    { __call = function(_, n, f) X[n] = f end })
PropertiesTable = {}
Property = { Get = function(id) return PropertiesTable[tostring(id)] end }
local function home(id, owner, sale, keys) local p = { property_id = id, playersInside = {}, playersInGarden = {}, propertyData = { property_id = id, owner = owner, for_sale = sale, price = 1000, has_access = keys or {}, furnitures = {}, shell = 's', street = 'Elm ' .. id, door_data = { x = 0 } } }
    function p:CheckForAccess(c) return self.propertyData.owner == c or lib.table.contains(self.propertyData.has_access, c) end
    function p:UpdateFurnitures(l) self.propertyData.furnitures = l end function p:UpdateHas_access(l) self.propertyData.has_access = l end
    PropertiesTable[id] = p return p end
local realprint = print
dofile('server/realtor.lua') dofile('server/boxes.lua') dofile('server/sold.lua')
for _, f in ipairs(threads) do f() end
local bad = 0 local function ck(n, ok) if not ok then bad = bad + 1 end realprint((ok and 'ok   ' or 'FAIL ') .. n) end
print = function() end
local function furnish(p) p.propertyData.furnitures = { { id = 'a', object = 'unit', label = 'Storage', type = 'storage' }, { id = 'b', object = 'sofa', label = 'Sofa' }, { id = 'c', object = 'lamp', label = 'Lamp', by = 'FRI' }, { id = 'd', object = 'tv', label = 'TV', by = 'GONE' } }
    inv['property_' .. p.property_id] = { { name = 'gun', count = 1, metadata = { serial = 7 }, slot = 1 }, { name = 'water', count = 5, slot = 2 } } inv['property_' .. p.property_id .. 'a'] = { { name = 'cash', count = 9, slot = 1 } } end
local function moved(c) local n = 0 for _ in pairs(inv['dps_moved:' .. c] or {}) do n = n + 1 end return n end
local function boxes(c) local n = 0 for _, r in ipairs(db) do if r.citizenid == c then n = n + 1 end end return n end
local buy = H['dps_housing:buy']

local h = home('1', 'SEL', true, { 'FRI' }) furnish(h) online[2] = nil
local ok, paid = buy(1, '1')
ck('sells with the owner away', ok and h.propertyData.owner == 'BUY' and h.propertyData.for_sale == false)
ck('the owner is paid the price, the buyer pays once', bank.SEL == 1000 and bank.BUY == 1000000 - paid)
ck('the home is empty', #h.propertyData.furnitures == 0 and next(inv.property_1) == nil and next(inv.property_1a) == nil)
ck("the owner's furniture is in their boxes, not the free unit", boxes('SEL') == 2 and boxes('BUY') == 0)
ck('a friend with a key gets back what they bought', boxes('FRI') == 1)
ck('everything in the storage is kept, serial and all', moved('SEL') == 3 and inv['dps_moved:SEL'][1].metadata.serial == 7 or inv['dps_moved:SEL'][2].metadata and moved('SEL') == 3)
ck('nobody told yet, it waits', #told == 0 and #sold == 1)
ck('it can not be bought twice', buy(1, '1') == false and bank.SEL == 1000)
ck('the buyer sees none of the boxes', #H['dps_housing:boxes'](1, '1') == 0)

online[2] = 'SEL' E['QBCore:Server:PlayerLoaded']({ PlayerData = { source = 2, citizenid = 'SEL' } })
ck('told once when back', #told == 1 and told[1].src == 2 and told[1].text:find('Elm 1') and #sold == 0 and states[2].dpsMoved == true)
E['QBCore:Server:PlayerLoaded']({ PlayerData = { source = 2, citizenid = 'SEL' } }) ck('not told again', #told == 1)

local new = home('2', nil, false)
H['dps_housing:openMoved'] = H['dps_housing:openMoved'] source = 2 H['dps_housing:openMoved']('2') ck('not in a home that is not theirs', opened == nil)
new.propertyData.owner = 'SEL' ck('furniture is there in the next home', #H['dps_housing:boxes'](2, '2') == 2)
H['dps_housing:openMoved']('2') ck('not from outside', opened == nil)
new.playersInside['2'] = true H['dps_housing:openMoved']('2') ck('opens inside the next home', opened == 'dps_moved:SEL')
ck("a changed game can not open it, nor anybody else's", HOOK.openInventory({ source = 1, inventoryId = 'dps_moved:SEL' }) == false and HOOK.openInventory({ source = 2, inventoryId = 'dps_moved:SEL' }) == false)
ck('things come out', HOOK.swapItems({ fromInventory = 'dps_moved:SEL', toInventory = 2, action = 'move' }) ~= false)
ck('nothing goes in', HOOK.swapItems({ fromInventory = 2, toInventory = 'dps_moved:SEL', action = 'move' }) == false and HOOK.swapItems({ fromInventory = 'dps_moved:SEL', toInventory = 2, action = 'swap' }) == false)
inv['dps_moved:SEL'] = {} E['ox_inventory:closedInventory'](2, 'dps_moved:SEL') ck('empty: the option goes', states[2].dpsMoved == false)

local h3 = home('3', 'SEL', true) furnish(h3) local b, s, n = bank.BUY, bank.SEL, #db payFails = 'SEL'
ok = buy(1, '3') ck('owner can not be paid: all as it was', ok == false and bank.BUY == b and bank.SEL == s and h3.propertyData.owner == 'SEL' and h3.propertyData.for_sale == true and #h3.propertyData.furnitures == 4 and #db == n) payFails = false
full = true ok = buy(1, '3') ck('no room to keep it: it stays, never lost', ok and inv.property_3[1] and inv.property_3[2] and moved('SEL') == 0) full = false
ck('an owner in the city is told at once', #told == 2)
local h4 = home('4', 'SEL', true) furnish(h4) txOk = false n = #db ok = buy(1, '4') ck('packing fails: sold, furniture still there', ok and #h4.propertyData.furnitures == 4 and #db == n) txOk = true
local h5 = home('5', nil, true) furnish(h5) s = #told ok = buy(1, '5') ck("the bank's home keeps its furniture", ok and #h5.propertyData.furnitures == 4 and #told == s)
bank.BUY = 10 home('6', 'SEL', true) ck('too poor: nothing happens', buy(1, '6') == false and PropertiesTable['6'].propertyData.owner == 'SEL')

-- sold with the furniture
bank.BUY, bank.SEL, inv, db = 1000000, 0, {}, {}
CanMakeProperty = function(i) return i == 3 end online[3] = 'AGT' offline.AGT = true Config.Rent.period = 600 local asked
lib.callback.await = function(n, _, o) asked = o return 'confirm' end
local h7 = home('7', 'SEL', false, { 'FRI' }) function h7:UpdatePrice(d) self.propertyData.price = d.price end function h7:UpdateForSale(d) self.propertyData.for_sale = d.forsale end
local list = H['dps_housing:listForOwner']
ck('no furniture, nothing to sell along', list(3, '7', { deal = 'sale', price = 5000, furnished = true }) == false)
furnish(h7) ck('listed with it, the owner is asked about 3 pieces', list(3, '7', { deal = 'sale', price = 5000, furnished = true }) == true and asked.pieces == 3)
ck('the buyer sees it at the door', H['dps_housing:dealInfo'](1, '7').pieces == 3)
source = 2 H['ps-housing:server:removeFurniture']('7', 'b') ck('nobody strips it while it is for sale', #h7.propertyData.furnitures == 4 and #db == 0)
ok = buy(1, '7') local left = h7.propertyData.furnitures
ck('the buyer gets all of it where it stands', ok and #left == 4 and left[3].by == nil and left[4].by == nil and #db == 0 and bank.SEL == 5000)
ck('what was in the storage is still the seller\'s', moved('SEL') == 3 and next(inv.property_7) == nil)
ck('the seller is told so', told[#told].text:find('with its furniture'))
source = 1 H['ps-housing:server:removeFurniture']('7', 'c') ck('and it is the buyer\'s to pack', #h7.propertyData.furnitures == 3 and boxes('BUY') == 1 and boxes('FRI') == 0)
h7.propertyData.owner = 'SEL' list(3, '7', { deal = 'sale', price = 5000 }) ck('listed again without: not included', H['dps_housing:dealInfo'](1, '7').pieces == nil)
source = 2 H['ps-housing:server:removeFurniture']('7', 'b') ck('then it can be packed', #h7.propertyData.furnitures == 2)
list(3, '7', { deal = 'rent', rent = 50, furnished = true }) ck('for rent only: nothing is sold', H['dps_housing:dealInfo'](1, '7').pieces == nil)
realprint(bad == 0 and 'ALL PASS' or bad .. ' FAILED')
os.exit(bad == 0 and 0 or 1)
