-- DPS: rent.
--
-- A home listed for rent (or for sale and rent) that the bank holds can be rented at its front
-- door, alone or through a real estate agent on duty. The tenant pays the first rent there.
--
-- While a home is rented the tenant is its owner in the property data, so doors, keys, furniture,
-- the garage and the phone's Homes app all work with no second set of rules. What makes it a
-- tenancy is its row in dps_housing_rent. Nothing else may treat a rented home as owned outright:
-- ask DpsRentBusy(id) first.
--
-- The rent clock counts minutes the tenant is in the city. Every Config.Rent.period minutes:
--   1. Rent still owed from before is a missed rent. The tenant gets a notice. After
--      Config.Rent.notices notices, the next missed rent evicts them.
--   2. The next rent is added to what is owed, and taken from the bank if the tenant pays
--      automatically.
-- An evicted tenant's furniture and stash are kept for Config.Rent.holdDays days. Paying what is
-- owed in that time moves them back in. After it the home is emptied and listed again.
--
-- Rent on a home the bank holds is paid into the city's account, through dps_core.

local R = DpsRealtor
local CFG = Config.Rent
local Rent = {}   -- property id (string) -> { tenant, rent, minutes, owed, missed, auto, held_at, agency }

local function db(sql, args) return MySQL.query.await(sql, args) end

local function save(id)
    local t = Rent[id]
    if not t then return db('DELETE FROM dps_housing_rent WHERE property_id = ?', { tonumber(id) }) end
    db([[INSERT INTO dps_housing_rent (property_id, tenant, rent, minutes, owed, missed, auto, held_at, agency, landlord, seen_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE tenant = VALUES(tenant), rent = VALUES(rent), minutes = VALUES(minutes),
        owed = VALUES(owed), missed = VALUES(missed), auto = VALUES(auto), held_at = VALUES(held_at), agency = VALUES(agency),
        landlord = VALUES(landlord), seen_at = VALUES(seen_at)]],
        { tonumber(id), t.tenant, t.rent, t.minutes, t.owed, t.missed, t.auto and 1 or 0, t.held_at, t.agency, t.landlord, t.seen })
end

local function tell(src, kind, text)
    if src then TriggerClientEvent('ox_lib:notify', src, { title = 'Rent', type = kind, description = text, duration = 10000 }) end
end

local function cash(n) return ('$%s'):format(lib.math.groupdigits(math.floor(n))) end

---Can this home be rented right now?
local function forRent(id)
    local d = R.deals[id]
    local property = PropertiesTable[id]
    return d ~= nil and (d.deal == 'rent' or d.deal == 'both') and (d.rent or 0) > 0
        and property ~= nil and Rent[id] == nil
        -- the bank's home, or an owner's own home that they put up for rent
        and (property.propertyData.owner == nil or (d.lessor ~= nil and property.propertyData.owner == d.lessor))
end

---Tells every game which homes can be rented, for the option at the door.
local function publish()
    local open = {}
    for id in pairs(R.deals) do
        if forRent(id) then open[id] = true end
    end
    GlobalState.dpsForRent = open
    -- a home that left the market loses its sale signs
    if DpsSignsSweep then DpsSignsSweep() end
end

---The doors of a building home, with nobody living in it: the agency's agents can open them
---again, to show it.
local function doorsVacant(property, agency)
    local pd = property.propertyData
    if pd.shell ~= 'mlo' or DoorResource ~= 'ox' then return end
    for i = 1, (type(pd.door_data) == 'table' and pd.door_data.count or 0) do
        local door = exports.ox_doorlock:getDoorFromName(('ps_mloproperty%s_%s'):format(property.property_id, i))
        if door then
            exports.ox_doorlock:editDoor(door.id, { characters = {} })
            if agency then exports.ox_doorlock:editDoor(door.id, { groups = { [agency] = 0 } }) end
        end
    end
end

---Gives the home to a tenant or back to its owner, or takes it back (cid = nil). from: who held it
---before, so a building's doors stop opening for them.
local function setHolder(id, cid, onSale, from)
    local property = PropertiesTable[id]
    if not property then return end
    local pd = property.propertyData
    pd.owner = cid
    pd.for_sale = onSale == true
    MySQL.update.await('UPDATE properties SET owner_citizenid = ?, for_sale = ? WHERE property_id = ?',
        { cid, onSale and 1 or 0, tonumber(id) })
    DpsGarageClear(id, cid)
    if cid then
        R.buildingSold(property, cid, from)
    else
        property:UpdateHas_access({})
        doorsVacant(property, R.deals[id] and R.deals[id].agency)
    end
    TriggerClientEvent('ps-housing:client:updateProperty', -1, 'UpdateOwner', id, cid)
    TriggerClientEvent('ps-housing:client:updateProperty', -1, 'UpdateForSale', id, onSale and 1 or 0)
end

---Empties a home: its furniture and every stash in it.
local function clearOut(id)
    local property = PropertiesTable[id]
    if not property then return end
    local raw = MySQL.scalar.await('SELECT furnitures FROM properties WHERE property_id = ?', { tonumber(id) })
    local furniture = raw and json.decode(raw) or {}
    if GetResourceState('ox_inventory') == 'started' then
        local stash = ('property_%s'):format(id)
        pcall(function() exports.ox_inventory:ClearInventory(stash) end)
        for _, piece in ipairs(furniture) do
            if piece.type == 'storage' then
                pcall(function() exports.ox_inventory:ClearInventory(stash .. piece.id) end)
            end
        end
    end
    property:UpdateFurnitures({})
end

---Pays the city for a home the bank holds.
local function toCity(amount, street, cid)
    -- dps_core takes at most 10,000,000 in one payment
    while amount >= 1 do
        local part = math.min(amount, 10000000)
        amount = amount - part
        local ok, paid = pcall(function()
            return exports.dps_core:AccountAdd('city', part, ('Rent: %s'):format(street), cid)
        end)
        if not (ok and paid) then
            print(('[dps_housing] rent of %s for %s did not reach the city account'):format(cash(part), street))
        end
    end
end

---Pays out a rent. The bank's home: to the city. An owner's home: to the owner, less the agency's
---share for managing it. The owner is paid in the city or away.
local function payOut(t, amount, street, cid)
    if amount < 1 then return end
    if not t.landlord then return toCity(amount, street, cid) end
    local share = math.max(0, math.min(1, tonumber(CFG.agencyShare) or 0))
    local agencyPart = t.agency and math.floor(amount * share) or 0
    if agencyPart > 0 then
        local ok, paid = pcall(function()
            return exports.dps_core:AccountAdd(t.agency, agencyPart, ('Rent managed: %s'):format(street), cid)
        end)
        if not (ok and paid) then agencyPart = 0 end
    end
    local ok, paid = pcall(function()
        return exports.qbx_core:AddMoney(t.landlord, 'bank', amount - agencyPart, ('Rent from %s'):format(street))
    end)
    if not (ok and paid) then
        print(('[dps_housing] rent of %s for %s did not reach its owner %s'):format(cash(amount - agencyPart), street, t.landlord))
    end
end

---Is the home on sale as well as for rent? Then it goes back on sale when the tenant leaves.
local function alsoOnSale(id)
    return R.deals[id] ~= nil and R.deals[id].deal == 'both'
end

---Ends a tenancy for good: the home is emptied and listed again.
local function finish(id, why, src)
    local t = Rent[id]
    if not t then return end
    Rent[id] = nil
    -- the tenancy row goes first: a stop between the two writes must not leave a home that is both
    -- back with its owner and still let
    save(id)
    if t.landlord then
        -- An owner's home goes back to its owner as it stands. What the tenant left is the owner's.
        local property = PropertiesTable[id]
        if property then property:UpdateHas_access({}) end
        setHolder(id, t.landlord, alsoOnSale(id), t.tenant)
    else
        clearOut(id)
        setHolder(id, nil, alsoOnSale(id))
    end
    publish()
    Framework.ox.SendLog(('property %s tenancy ended: %s, tenant %s'):format(id, why, t.tenant),
        'house.rent.ended', src, { property_id = id, tenant = t.tenant, why = why, owed = t.owed })
end

---Takes what is owed from the tenant's bank. Returns paid.
local function collect(id, player)
    local t = Rent[id]
    if not t or t.owed < 1 then return true end
    local property = PropertiesTable[id]
    local street = property and property.propertyData.street or ('home ' .. id)
    local amount = t.owed
    if (player.PlayerData.money.bank or 0) < amount then return false end
    if not player.Functions.RemoveMoney('bank', amount, ('Rent %s'):format(street)) then return false end
    -- cleared now, before anything below waits: a second press finds nothing owed
    t.owed = t.owed - amount
    t.missed = 0
    payOut(t, amount, street, t.tenant)
    Framework.ox.SendLog(('property %s rent paid: %s by %s'):format(id, cash(amount), t.tenant),
        'house.rent.paid', player.PlayerData.source, { property_id = id, amount = amount, tenant = t.tenant })
    if Rent[id] == t then save(id) end
    return true, amount
end

---The tenant is put out. Their things stay in the home for the hold time.
local function evict(id, src)
    local t = Rent[id]
    if not t then return end
    t.held_at = os.time()
    setHolder(id, nil, false)
    save(id)
    publish()
    tell(src, 'error', ('You are evicted. Pay %s within %d days on /realestate to move back in. After that the home is emptied.')
        :format(cash(t.owed), CFG.holdDays))
    Framework.ox.SendLog(('property %s tenant %s evicted, owes %s'):format(id, t.tenant, cash(t.owed)),
        'house.rent.evicted', src, { property_id = id, tenant = t.tenant, owed = t.owed })
end

---One rent period has passed for this tenancy.
local function roll(id, player)
    local t = Rent[id]
    local src = player.PlayerData.source
    t.minutes = 0
    if t.owed > 0 then
        if t.missed >= CFG.notices then return evict(id, src) end
        t.missed += 1
        tell(src, 'error', ('Notice %d of %d: you owe %s rent. Pay on /realestate.'):format(t.missed, CFG.notices, cash(t.owed)))
    end
    t.owed += t.rent
    local due = t.owed
    if t.auto and collect(id, player) then
        tell(src, 'success', ('Rent paid from your bank: %s'):format(cash(due)))
    elseif t.auto then
        tell(src, 'error', ('Your bank could not cover the rent. You owe %s.'):format(cash(t.owed)))
    else
        tell(src, 'inform', ('Rent is due: %s. Pay on /realestate.'):format(cash(t.owed)))
    end
    if Rent[id] == t then save(id) end
end

---The lease, as a paper in the tenant's Files app on the phone. The text is locked, the tenant
---cannot delete it, and they sign it with their own phone signature. No phone, no paper.
local function lease(id, pd, tenantSrc, agent, rent, landlord)
    local owner = landlord and (QBCore.Functions.GetPlayerByCitizenId(landlord) or QBCore.Functions.GetOfflinePlayerByCitizenId(landlord))
    local ci = owner and owner.PlayerData.charinfo
    local landlordName = landlord and (ci and ('%s %s'):format(ci.firstname, ci.lastname) or 'The owner') or 'City of Los Santos'
    local hours = math.floor(CFG.period / 60)
    local number = ('LS-%s-%s'):format(os.date('%y%m%d'), id)
    local job = agent and agent.PlayerData.job
    local agentLine = agent and ('%s, %s'):format(GetCharName(agent.PlayerData.source) or 'An agent',
        job and job.label or 'Real Estate') or 'None. Signed at the door.'
    R.paper(tenantSrc, ('Lease %s'):format(number), {
        'RESIDENTIAL LEASE AGREEMENT',
        ('Lease No. %s'):format(number),
        ('Issued %s'):format(os.date('%d %B %Y')),
        '________________________',
        '',
        'THE PARTIES',
        ('Landlord: %s'):format(landlordName),
        ('Tenant: %s'):format(GetCharName(tenantSrc) or 'The tenant'),
        ('Agent: %s'):format(agentLine),
        '',
        'THE PREMISES',
        ('Address: %s'):format(pd.street),
        '',
        'ARTICLE 1. RENT',
        ('1.1 The rent is %s for each %d hours the Tenant is in the city.'):format(cash(rent), hours),
        '1.2 The first rent was paid on signing.',
        '1.3 Rent is taken from the Tenant\'s bank account when it falls due. The Tenant may choose to pay by hand.',
        '',
        'ARTICLE 2. MISSED RENT',
        '2.1 Rent still unpaid when the next rent falls due is a missed rent. The Tenant is given a notice.',
        ('2.2 After %d notices, the next missed rent ends this lease by eviction.'):format(CFG.notices),
        '',
        'ARTICLE 3. EVICTION',
        ('3.1 The Tenant\'s belongings are kept in the premises for %d days after eviction.'):format(CFG.holdDays),
        '3.2 Payment in full within that time restores this lease.',
        landlord and '3.3 After that time the premises return to the Landlord, with anything left in them.'
            or '3.3 After that time the premises are cleared and let again.',
        '',
        'ARTICLE 4. USE OF THE PREMISES',
        '4.1 The Tenant has the full use of the premises, its doors, storage and garage, and may give keys to others.',
        '4.2 The premises are not sold while this lease stands.',
        '',
        'ARTICLE 5. ENDING THE LEASE',
        '5.1 The Tenant may end this lease at any time once no rent is owed.',
        landlord and '5.2 Anything the Tenant leaves in the premises when the lease ends passes to the Landlord.'
            or '5.2 The premises are cleared when the lease ends.',
        '',
        'Issued under the authority of the City of Los Santos. This is an official record. Keep it.',
    }, true)
end

---Starts a tenancy. agentSrc only when an agent brokers it. Returns ok, message, the agent's part.
local function start(id, tenantSrc, agentSrc)
    id = tostring(id)
    if not forRent(id) then return false, 'not for rent' end
    local property = PropertiesTable[id]
    local pd = property.propertyData
    local rent = R.deals[id].rent

    local tenant = QBCore.Functions.GetPlayer(tenantSrc)
    if not tenant then return false, 'no tenant' end
    local cid = tenant.PlayerData.citizenid
    if not R.nearDoor(tenantSrc, pd, 6.0) then return false, 'the tenant must be at the front door' end
    for _, other in pairs(Rent) do
        if other.tenant == cid and other.owed > 0 then return false, 'rent is owed on another home' end
    end

    -- an owner's own home: the owner is the landlord and is paid the rent
    local landlord = pd.owner
    if landlord == cid then return false, 'this is your own home' end

    local agent = agentSrc and QBCore.Functions.GetPlayer(agentSrc)
    if agentSrc and not agent then return false, 'no agent' end
    if (tenant.PlayerData.money.bank or 0) < rent then return false, 'not enough money in the bank' end
    if not tenant.Functions.RemoveMoney('bank', rent, ('First rent %s'):format(pd.street)) then return false, 'payment failed' end

    -- The home is taken now, before anything below waits. A second renter or a buyer arriving in
    -- the same moment finds it gone, and nobody pays for a home they do not get.
    Rent[id] = { tenant = cid, rent = rent, minutes = 0, owed = 0, missed = 0, auto = true, held_at = nil,
        agency = R.deals[id].agency, landlord = landlord, seen = os.time() }
    local t = Rent[id]
    pd.owner = cid

    local agentPart, agencyPart = 0, 0
    if agent then
        local cut = math.floor(rent * math.max(0, math.min(1, tonumber(CFG.agentCut) or 0)))
        if cut > 0 then agentPart, agencyPart = R.payCut(agent, cut, pd.street) end
    end
    -- with an agent's cut taken, the rest of the first rent is the landlord's in full
    if landlord and agent then
        local ok, paid = pcall(function()
            return exports.qbx_core:AddMoney(landlord, 'bank', rent - agentPart - agencyPart, ('Rent from %s'):format(pd.street))
        end)
        if not (ok and paid) then
            print(('[dps_housing] first rent of %s for %s did not reach its owner %s'):format(cash(rent - agentPart - agencyPart), pd.street, landlord))
        end
    else
        payOut(t, rent - agentPart - agencyPart, pd.street, cid)
    end

    -- the keys the owner gave out do not open a let home
    if landlord then property:UpdateHas_access({}) end
    -- the tenancy row goes first, so the owner is never lost between the two writes
    save(id)
    setHolder(id, cid, false, landlord)
    publish()
    lease(id, pd, tenantSrc, agent, rent, landlord)
    if agent and DpsAgentRecord then DpsAgentRecord(agent, 'lease', id, pd.street, rent, agentPart, agencyPart) end

    Framework.ox.SendLog(('property %s rented by %s at %s%s'):format(id, cid, cash(rent),
        agent and (', agent %s'):format(agent.PlayerData.citizenid) or ', no agent'),
        'house.rented', tenantSrc, { property_id = id, rent = rent, tenant = cid,
            agent = agent and agent.PlayerData.citizenid, agent_part = agentPart, agency_part = agencyPart })
    return true, rent, agentPart
end

-- ---------------------------------------------------------------------------------------------
-- What the rest of the resource asks
-- ---------------------------------------------------------------------------------------------

---A home with a tenancy, living or held, is not free to sell or change hands.
function DpsRentBusy(id) return Rent[tostring(id)] ~= nil end

function DpsForRent(id) return forRent(tostring(id)) end

---Is this citizen the tenant of the home, living in it or put out and still in the hold time?
function DpsRentMine(id, cid)
    local t = Rent[tostring(id)]
    return t ~= nil and t.tenant == cid
end

---The owner of a home that is let to a tenant, nil for every other home.
function DpsLandlordOf(id)
    local t = Rent[tostring(id)]
    return t and t.landlord or nil
end

---Is this citizen the owner of a home that is let to a tenant?
function DpsRentLandlord(id, cid)
    local t = Rent[tostring(id)]
    return t ~= nil and t.landlord ~= nil and t.landlord == cid
end

---A property was made, sold, changed or deleted.
function DpsRentChanged(id, gone)
    id = id and tostring(id)
    if gone and id and Rent[id] then
        Rent[id] = nil
        save(id)
    end
    publish()
end

---What the real estate screen shows about rent for one home. Money and notices only for the
---tenant, staff and agents.
function DpsRentRow(id, me)
    id = tostring(id)
    local t = Rent[id]
    local out = { forRent = forRent(id), rented = t ~= nil and not t.held_at, held = t ~= nil and t.held_at ~= nil }
    if t and t.landlord then
        out.byOwner = true
        out.landlord = t.landlord == me.cid
    end
    if t and t.landlord and (t.landlord == me.cid or me.staff) then
        -- whole days since the tenant was last in the city, and how many let the owner end it
        out.away = math.floor((os.time() - (t.seen or os.time())) / 86400)
        out.absentDays = CFG.absentDays
        out.canEnd = t.held_at == nil and out.away >= CFG.absentDays
    end
    if t and (t.tenant == me.cid or t.landlord == me.cid or me.grade >= 0) then
        out.tenant = t.tenant == me.cid
        out.owed = t.owed
        out.auto = t.auto
        out.missed = t.missed
        out.notices = CFG.notices
        out.dueIn = math.max(0, CFG.period - t.minutes)
        out.holdDays = t.held_at and math.max(0, CFG.holdDays - math.floor((os.time() - t.held_at) / 86400)) or nil
    end
    return out
end

---The tenant's own buttons on the screen: pay, pay automatically or by hand, move out.
---Returns ok, message.
function DpsRentAct(src, id, what, value)
    id = tostring(id)
    local t = Rent[id]
    local player = QBCore.Functions.GetPlayer(src)

    -- An owner ends the tenancy of a tenant who has not been in the city for a long time. Without
    -- this the rent clock, which runs only while the tenant is here, would never free the home.
    if what == 'rentend' then
        if not t or not player or not t.landlord then return false, 'you may not do that' end
        local _, agency = CanMakeProperty(src)
        if t.landlord ~= player.PlayerData.citizenid and agency ~= 'staff' then return false, 'this is not your home' end
        if t.held_at then return false, 'the tenant is evicted: the home comes back when the hold time ends' end
        if os.time() - (t.seen or os.time()) < CFG.absentDays * 86400 then
            return false, ('the tenant must be away for %d days'):format(CFG.absentDays)
        end
        local property = PropertiesTable[id]
        if property and next(property.playersInside) then return false, 'someone is inside' end
        finish(id, 'ended by the owner, tenant away', src)
        tell(src, 'success', 'The tenancy is ended. The home is yours again.')
        return true
    end

    if not t or not player or t.tenant ~= player.PlayerData.citizenid then return false, 'you do not rent this home' end

    if what == 'rentpay' then
        if t.owed < 1 then return false, 'nothing is owed' end
        if not collect(id, player) then return false, 'not enough money in the bank' end
        if Rent[id] ~= t then return false, 'this tenancy has ended' end
        if t.held_at then
            t.held_at = nil
            t.minutes = 0
            setHolder(id, t.tenant, false)
            save(id)
            publish()
            tell(src, 'success', 'Paid. The home is yours again.')
        else
            tell(src, 'success', 'Rent paid.')
        end
        return true
    end

    if t.held_at then return false, 'pay what is owed first' end

    if what == 'rentauto' then
        t.auto = value == true
        save(id)
        return true
    elseif what == 'rentleave' then
        if t.owed > 0 then return false, 'pay what is owed first' end
        local property = PropertiesTable[id]
        if property and next(property.playersInside) then return false, 'someone is inside' end
        finish(id, 'moved out', src)
        tell(src, 'success', 'You moved out.')
        return true
    end
    return false, 'you may not do that'
end

-- ---------------------------------------------------------------------------------------------
-- At the door
-- ---------------------------------------------------------------------------------------------

---What a player at the door is told before renting.
lib.callback.register('dps_housing:rentInfo', function(_, id)
    id = tostring(id)
    local property = PropertiesTable[id]
    if not property or not forRent(id) then return nil end
    local pd = property.propertyData
    local shell = Config.Shells[pd.shell]
    return {
        street = pd.street,
        description = pd.description,
        type = shell and shell.type,
        shell = DpsShellFacts(pd.shell),
        rent = R.deals[id].rent,
        hours = math.floor(CFG.period / 60),
        notices = CFG.notices,
    }
end)

---Renting alone at the door.
lib.callback.register('dps_housing:rent', function(src, id)
    local ok, res = start(id, src)
    return ok, res
end)

---An agent brokers the lease: the tenant is asked, then pays the first rent.
lib.callback.register('dps_housing:brokerLease', function(src, id, tenantSrc)
    if not CanMakeProperty(src) then return false, 'real estate on duty only' end
    id = tostring(id)
    tenantSrc = tonumber(tenantSrc)
    if not tenantSrc or tenantSrc == src or not GetPlayerName(tenantSrc) then return false, 'no tenant' end
    local property = PropertiesTable[id]
    if not property or not forRent(id) then return false, 'not for rent' end
    local pd = property.propertyData
    if not R.nearDoor(src, pd, 6.0) then return false, 'stand at the front door' end

    local answer = lib.callback.await('dps_housing:leaseAsk', tenantSrc, {
        street = pd.street,
        rent = R.deals[id].rent,
        hours = math.floor(CFG.period / 60),
        agent = GetCharName(src) or 'An agent',
    })
    if answer ~= 'confirm' then return false, 'the tenant said no' end
    -- the question can sit open for minutes: the agent must still be on duty and at the door
    if not CanMakeProperty(src) then return false, 'real estate on duty only' end
    if not R.nearDoor(src, pd, 6.0) then return false, 'stand at the front door' end
    local ok, res, mine = start(id, tenantSrc, src)
    tell(tenantSrc, ok and 'success' or 'error', ok and ('You rent %s'):format(pd.street) or res)
    return ok, ok and mine or res
end)

-- ---------------------------------------------------------------------------------------------
-- The table and the clock
-- ---------------------------------------------------------------------------------------------

CreateThread(function()
    db([[CREATE TABLE IF NOT EXISTS dps_housing_rent (
        property_id INT NOT NULL,
        tenant VARCHAR(50) NOT NULL,
        rent INT NOT NULL DEFAULT 0,
        minutes INT NOT NULL DEFAULT 0,
        owed INT NOT NULL DEFAULT 0,
        missed TINYINT NOT NULL DEFAULT 0,
        auto TINYINT NOT NULL DEFAULT 1,
        held_at INT DEFAULT NULL,
        agency VARCHAR(50) DEFAULT NULL,
        started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (property_id))]])
    db('ALTER TABLE dps_housing_rent ADD COLUMN IF NOT EXISTS landlord VARCHAR(50) DEFAULT NULL')
    db('ALTER TABLE dps_housing_rent ADD COLUMN IF NOT EXISTS seen_at INT DEFAULT NULL')
    for _, row in ipairs(db('SELECT * FROM dps_housing_rent') or {}) do
        Rent[tostring(row.property_id)] = {
            tenant = row.tenant, rent = row.rent, minutes = row.minutes, owed = row.owed, missed = row.missed,
            auto = row.auto == 1 or row.auto == true, held_at = row.held_at, agency = row.agency,
            landlord = row.landlord, seen = row.seen_at or os.time(),
        }
    end

    -- the properties and their deals are loaded by other threads at start
    local waited = 0
    while not next(PropertiesTable) and waited < 120 do
        Wait(1000)
        waited = waited + 1
    end
    Wait(5000)
    publish()

    local tick = 0
    while true do
        Wait(60000)
        tick += 1
        local now = os.time()
        if tick == 1 then publish() end
        -- A list of the ids first: tenancies start and end while a step below waits. Each step is
        -- guarded, so one fault does not stop the clock for every other tenant.
        local ids = {}
        for id in pairs(Rent) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do
            local t = Rent[id]
            local ok, err = pcall(function()
                if not t then return end
                if t.held_at then
                    if now - t.held_at > CFG.holdDays * 86400 then finish(id, 'hold time over') end
                    return
                end
                local player = QBCore.Functions.GetPlayerByCitizenId(t.tenant)
                if not player then return end
                t.minutes += 1
                t.seen = now
                if t.minutes >= CFG.period then
                    roll(id, player)
                elseif tick % 5 == 0 then
                    MySQL.update('UPDATE dps_housing_rent SET minutes = ?, seen_at = ? WHERE property_id = ?', { t.minutes, t.seen, tonumber(id) })
                end
            end)
            if not ok then print(('[dps_housing] rent clock, home %s: %s'):format(id, err)) end
        end
    end
end)
