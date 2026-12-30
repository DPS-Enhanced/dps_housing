-- DPS: properties made at their front door, and bought at the door.
-- Staff, or a real estate agent on duty (any job of type 'realestate'), stands at the front
-- door and opens /realestate, New home: picks a shell, then the street, the deal (sale, rent, or both),
-- the prices, a description and an optional garage spot. New home in a building does the same for a
-- house on the map: the agent marks its doors and its outline (dps_housing:makeBuilding).
-- A new property has no owner: the bank holds it until someone buys or rents it.
-- Rent is in server/rent.lua.

local DEALS = { sale = true, rent = true, both = true }
local MAX_PRICE = 100000000
local Deals = {}   -- property id (string) -> { deal, rent, agency, lessor }
local MakeBuilding -- the second half of a listing in a building, further down
-- lessor: the owner who put their own home up for rent. Nil on a home the bank lets.

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_deals (
        property_id INT NOT NULL,
        deal VARCHAR(4) NOT NULL DEFAULT 'sale',
        rent INT NOT NULL DEFAULT 0,
        agency VARCHAR(50) DEFAULT NULL,
        made_by VARCHAR(50) DEFAULT NULL,
        made_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (property_id))]])
    MySQL.query.await('ALTER TABLE dps_housing_deals ADD COLUMN IF NOT EXISTS lessor VARCHAR(50) DEFAULT NULL')
    -- an owner sells the furniture along with the home
    MySQL.query.await('ALTER TABLE dps_housing_deals ADD COLUMN IF NOT EXISTS furnished TINYINT NOT NULL DEFAULT 0')
    for _, row in ipairs(MySQL.query.await('SELECT property_id, deal, rent, agency, lessor, furnished FROM dps_housing_deals') or {}) do
        Deals[tostring(row.property_id)] = { deal = row.deal, rent = row.rent, agency = row.agency, lessor = row.lessor,
            furnished = row.furnished == 1 or row.furnished == true }
    end
end)

local function clean(s, max)
    if type(s) ~= 'string' then return nil end
    s = s:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #s == 0 or #s > max then return nil end
    return s
end

local function spot(t)
    if type(t) ~= 'table' then return nil end
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do
        if type(t[k]) ~= 'number' or t[k] ~= t[k] or math.abs(t[k]) > 10000 then return nil end
    end
    return vector3(t.x, t.y, t.z)
end

local function money(v)
    v = math.floor(tonumber(v) or 0)
    return (v >= 1 and v <= MAX_PRICE) and v or nil
end

local function forSale(pd)
    return pd.for_sale == true or pd.for_sale == 1
end

---How many pieces of furniture come with a home that is for sale, nil when it is sold without.
---A home of the bank is sold as it stands, an owner's only when they said so.
local function piecesWith(id, property)
    local pd = property.propertyData
    if not forSale(pd) or (pd.owner and not (Deals[tostring(id)] or {}).furnished) then return nil end
    local n = DpsPieces(property)
    return n > 0 and n or nil
end

---Is this home on the market with its furniture? Then nobody takes a piece out.
function DpsSoldFurnished(id)
    local property = Property.Get(id)
    return property ~= nil and property.propertyData.owner ~= nil and forSale(property.propertyData)
        and (Deals[tostring(id)] or {}).furnished == true
end

---The words and prices of a new listing, checked. Returns the listing, or nil and why not.
local function listing(data, fallback)
    local deal = DEALS[data.deal] and data.deal
    if not deal then return nil, 'choose sale, rent, or both' end
    local price = deal ~= 'rent' and money(data.price)
    local rent = deal ~= 'sale' and money(data.rent)
    if deal ~= 'rent' and (tonumber(data.price) or 0) > MAX_PRICE then return nil, 'the sale price is $100,000,000 at most' end
    if deal ~= 'sale' and (tonumber(data.rent) or 0) > 10000000 then return nil, 'the rent is $10,000,000 at most' end
    if deal ~= 'rent' and not price then return nil, 'set a sale price' end
    if deal ~= 'sale' and not rent then return nil, 'set the rent' end
    local street = clean(data.street, 100)
    if not street then return nil, 'set the street' end
    return {
        deal = deal, price = price, rent = rent, street = street,
        region = clean(data.region, 100) or 'Los Santos',
        description = clean(data.description, 300) or fallback or '',
    }
end

---Saves the deal of a new property and writes the log line.
local function listed(src, id, l, agency)
    local player = QBCore.Functions.GetPlayer(src)
    agency = agency ~= 'staff' and agency or nil
    MySQL.insert.await('INSERT INTO dps_housing_deals (property_id, deal, rent, agency, made_by) VALUES (?, ?, ?, ?, ?)',
        { tonumber(id), l.deal, l.rent or 0, agency, player and player.PlayerData.citizenid })
    Deals[tostring(id)] = { deal = l.deal, rent = l.rent or 0, agency = agency }
    if DpsRentChanged then DpsRentChanged() end
    if DpsAgentRecord then DpsAgentRecord(player, 'listing', id, l.street, l.price or l.rent or 0, 0, 0) end
    Framework.ox.SendLog(('property %s listed: %s, %s, sale $%s, rent $%s'):format(id, l.street, l.deal, l.price or 0, l.rent or 0),
        'house.listed', src, { property_id = id, deal = l.deal, price = l.price, rent = l.rent, agency = agency or 'staff' })
end

---The entrance inside a shell, from the shell's centre, as the agent set it. Nil if it is not one.
local function insideSpot(t)
    if type(t) ~= 'table' then return nil end
    local out = {}
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do
        if type(t[k]) ~= 'number' or t[k] ~= t[k] or math.abs(t[k]) > 400 then return nil end
        out[k] = math.floor(t[k] * 100 + 0.5) / 100
    end
    return out
end

---The front door as the agent set it: where people come out, and the box they point at. land: the
---first piece of the property, or nil for a home with no lines. Returns it, or nil and what is wrong.
local function entranceOf(t, land)
    local at = spot(t)
    local b = at and type(t.box) == 'table' and t.box
    local c = b and spot(b)
    if not c then return nil, 'set the entrance box' end
    for k, range in pairs({ w = { 0.8, 6.0 }, t = { 1.5, 5.0 } }) do
        if type(b[k]) ~= 'number' or not (b[k] >= range[1] - 0.01 and b[k] <= range[2] + 0.01) then return nil, 'that box is not a good size' end
    end
    if #(vector2(at.x, at.y) - vector2(c.x, c.y)) > 4.5 or math.abs(at.z - c.z) > 4.5 then return nil, 'stand closer to the box' end
    if land and not (DpsLot.has(land, at.x, at.y, 0.6) and DpsLot.has(land, c.x, c.y, 0.6)) then
        return nil, 'the front door is outside the lines'
    end
    local function round(n) return math.floor(n * 1000 + 0.5) / 1000 end
    return { x = t.x, y = t.y, z = t.z, h = t.h,
        box = { x = round(b.x), y = round(b.y), z = round(b.z), h = round(b.h % 360), w = round(b.w), d = 1.5, t = round(b.t) } }
end

---The lot of a listing with its front door and garage on it, checked, and the land held for it.
---The agent must stand on the property. Returns the lot, or nil and what is wrong.
local function landFor(src, data, door, garage, agency)
    local staff = agency == 'staff'
    local lot, why = DpsLots.check(data.lot, 1, staff)
    if not lot then return nil, why end
    if not DpsLots.near(src, lot.parts, 30.0) then return nil, 'stand on the property' end
    -- it waited: the land may have been taken meanwhile
    lot, why = DpsLots.check(data.lot, 1, staff)
    if not lot then return nil, why end
    if not DpsLot.has(lot.parts[1], door.x, door.y, 0.5) then return nil, 'the front door is outside the lines' end
    if garage and not DpsLot.hasAny(lot.parts, garage.x, garage.y, 0.5) then return nil, 'the garage is outside the lines' end
    DpsLots.hold(lot)
    return lot
end

---Makes a listing. One that is refused goes in the server log with its reason.
local function registerListing(name, make)
    lib.callback.register(name, function(src, data)
        local ok, res = make(src, data)
        if not ok then
            local d = type(data) == 'table' and data or {}
            print(('[dps_housing] listing refused for %s: %s (street %s, shell %s, deal %s, price %s, rent %s, garage %s)'):format(
                tostring(GetPlayerName(src)), tostring(res), tostring(clean(d.street, 100)), tostring(clean(d.shell, 64)), tostring(clean(d.deal, 10)),
                tostring(tonumber(d.price)), tostring(tonumber(d.rent)), d.garage and 'yes' or 'no'))
        end
        return ok, res
    end)
end

registerListing('dps_housing:makeProperty', function(src, data)
    local ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty, or staff, only' end
    if type(data) ~= 'table' then return false, 'bad data' end

    local shell = type(data.shell) == 'string' and Config.Shells[data.shell]
    if not shell or shell.interior then return false, 'that shell has no front door yet' end

    local l, why = listing(data, shell.description)
    if not l then return false, why end

    local door = spot(data.door)
    if not door then return false, 'bad door spot' end
    local inside = insideSpot(data.inside)
    if not inside then return false, 'set the entrance inside' end
    local garage = data.garage and spot(data.garage)
    if data.garage and not garage then return false, 'bad garage spot' end
    local entrance, bad = entranceOf(data.door)
    if not entrance then return false, bad end
    local lot
    lot, bad = landFor(src, data, door, garage, agency)
    if not lot then return false, bad end
    if not DpsLot.has(lot.parts[1], entrance.box.x, entrance.box.y, 0.6) then
        DpsLots.drop(lot)
        return false, 'the entrance box is outside the lines'
    end

    local id = RegisterProperty({
        street = l.street,
        region = l.region,
        description = l.description,
        for_sale = l.deal ~= 'rent' and 1 or 0,
        price = l.price or 0,
        shell = data.shell,
        zone_data = #lot.homes == 0 and DpsLots.yard(lot.parts) or nil,
        door_data = { x = data.door.x, y = data.door.y, z = data.door.z, h = data.door.h, length = 2.0, width = 1.0, box = entrance.box, inside = inside },
        garage_data = garage and { x = data.garage.x, y = data.garage.y, z = data.garage.z, h = data.garage.h, length = 3.0, width = 5.0 } or {},
    }, true, src)
    if not id then
        DpsLots.drop(lot)
        return false, 'not saved'
    end
    DpsLots.save(lot, src, id)

    listed(src, id, l, agency)
    return true, id
end)

---A room that can be used: the game has it, or the map it is in is started.
local function roomThere(room)
    return room ~= nil and (room.pack == nil or GetResourceState(room.pack) == 'started')
end

---The rooms on the map that are on the server, and whether each has a home in it.
lib.callback.register('dps_housing:interiors', function(src)
    if not CanMakeProperty(src) then return nil end
    local out = {}
    DpsPicturesRead()
    for label, s in pairs(Config.Shells) do
        if roomThere(s.interior) and DpsRoomOffered(label) then
            local home, r = DpsRoomUser(label), s.interior
            out[#out + 1] = { label = label, type = s.type, description = s.description, furnished = s.furnished, home = home and home.propertyData.street or nil,
                group = r.group or 'Homes', area = r.area, rooms = r.rooms, drive = r.drive, inside = DpsPicture(DpsRoomPicture(label)) }
        end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end)

local makingRoom = {}   -- a room whose home is being saved now

-- A home in a room on the map: a front door on the street, and the way in to the room. It has no
-- lines, no yard and no garage.
registerListing('dps_housing:makeInterior', function(src, data)
    local ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty, or staff, only' end
    if type(data) ~= 'table' then return false, 'bad data' end
    local label = type(data.shell) == 'string' and data.shell
    local room = label and DpsInteriorOf(label)
    if not roomThere(room) then return false, 'that room is not on the map' end
    if not DpsRoomOffered(label) then return false, 'that room is not offered as a place' end

    local l, why = listing(data, Config.Shells[label].description)
    if not l then return false, why end
    local door = spot(data.door)
    if not door then return false, 'bad door spot' end
    if #(GetEntityCoords(GetPlayerPed(src)) - door) > 30.0 then return false, 'stand at the front door' end
    local entrance, bad = entranceOf(data.door)
    if not entrance then return false, bad end
    local b = entrance.box
    if DpsLots.at(door.x, door.y) or DpsLots.at(b.x, b.y) then return false, 'that is on another property' end
    local inside = insideSpot(data.inside)
    if not inside or #vector3(inside.x, inside.y, inside.z) > (room.reach or 40.0) then return false, 'set the entrance inside' end
    if DpsRoomUser(label) or makingRoom[label] then return false, 'there is a home in that room already' end

    makingRoom[label] = true
    local saved, id = pcall(RegisterProperty, {
        street = l.street,
        region = l.region,
        description = l.description,
        for_sale = l.deal ~= 'rent' and 1 or 0,
        price = l.price or 0,
        shell = label,
        door_data = { x = door.x, y = door.y, z = door.z, h = data.door.h, length = 2.0, width = 1.0, box = b, inside = inside },
    }, true, src)
    makingRoom[label] = nil
    if not saved then print(('[dps_housing] home in %s not saved: %s'):format(label, id)) end
    if not saved or not id then return false, 'not saved' end
    listed(src, id, l, agency)
    return true, id
end)

-- A home in a real building (an MLO): the house on the map is the home, with no shell. The agent
-- marks its doors and walks its outline. The doors are made in ox_doorlock, here on the server,
-- locked. Until the home is sold the agency's agents can open them, to show it.
local MAX_DOORS = 12
local FLOOR = 4.0           -- metres for each floor

---One door leaf as the agent marked it. Returns it in ox_doorlock's form, or nil.
local function leaf(t, land)
    if type(t) ~= 'table' or type(t.model) ~= 'number' or type(t.heading) ~= 'number' then return nil end
    local c = spot({ x = t.x, y = t.y, z = t.z, h = t.heading })
    if not c or not DpsLot.has(land, c.x, c.y, 0.5) then return nil end
    return { model = math.floor(t.model), coords = c, heading = math.floor(t.heading + 0.5) }
end

registerListing('dps_housing:makeBuilding', function(src, data)
    local ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty, or staff, only' end
    if type(data) ~= 'table' then return false, 'bad data' end
    if DoorResource ~= 'ox' then return false, 'homes in buildings need ox_doorlock' end

    local l, why = listing(data)
    if not l then return false, why end

    -- the doors: one leaf, or two for a double door. The first one is the front door.
    if type(data.doors) ~= 'table' or #data.doors < 1 or #data.doors > MAX_DOORS then return false, 'mark at least one door' end
    local first = data.doors[1]
    local at = type(first) == 'table' and spot({ x = first.x, y = first.y, z = first.z, h = 0.0 })
    if not at then return false, 'mark at least one door' end
    local garage = data.garage and spot(data.garage)
    if data.garage and not garage then return false, 'bad garage spot' end
    local lot, bad = landFor(src, data, at, garage, agency)
    if not lot then return false, bad end
    local made, why2, id = MakeBuilding(src, data, l, agency, garage, lot)
    if not made then
        DpsLots.drop(lot)
        return false, why2
    end
    return true, id
end)

---The doors and the outline of a building on its lot, checked, then the home itself.
function MakeBuilding(src, data, l, agency, garage, lot)
    local land = lot.parts[1]
    local taken = {}
    for _, d in ipairs(exports.ox_doorlock:getAllDoors() or {}) do
        if d.coords then taken[#taken + 1] = vector3(d.coords.x, d.coords.y, d.coords.z) end
    end
    local doors, leaves = {}, {}
    for i, d in ipairs(data.doors) do
        local a = leaf(d, land)
        local b = type(d) == 'table' and d.other and leaf(d.other, land)
        if not a or (d.other and not b) then return false, 'a door is outside the lines, or not a door' end
        if b and #(a.coords - b.coords) > 4.0 then return false, 'the two halves of a double door are too far apart' end
        local centre = b and (a.coords - ((a.coords - b.coords) / 2)) or a.coords
        for _, c in ipairs(taken) do
            if #(c - centre) < 0.3 then return false, 'one of those doors already has a lock' end
        end
        for _, c in ipairs(leaves) do
            if #(c - a.coords) < 0.1 or (b and #(c - b.coords) < 0.1) then return false, 'the same door is marked twice' end
        end
        leaves[#leaves + 1] = a.coords
        if b then leaves[#leaves + 1] = b.coords end
        local door = b and { doors = { a, b }, coords = centre } or a
        door.maxDistance = 2.5
        door.state = 1
        if agency ~= 'staff' then door.groups = { [agency] = 0 } end
        doors[i] = door
    end

    -- the outline: the corners the agent walked. Height comes from the number of floors.
    if type(data.outline) ~= 'table' or #data.outline < 3 or #data.outline > DpsLot.MAX_CORNERS then return false, 'mark at least three corners' end
    local low, high, corners = math.huge, -math.huge, {}
    for i, p in ipairs(data.outline) do
        local c = type(p) == 'table' and spot({ x = p.x, y = p.y, z = p.z, h = 0.0 })
        if not c or not DpsLot.has(land, c.x, c.y, 0.5) then return false, 'the building is outside the lines' end
        low, high = math.min(low, c.z), math.max(high, c.z)
        corners[i] = c
    end
    local floors = math.max(1, math.min(6, math.floor(tonumber(data.floors) or 1)))
    -- from under the lowest floor to over the highest. The game reads a zone as half as tall as
    -- its number, and the client adds 3 to the number and lowers the corners by 1.
    local height = math.max(floors * FLOOR, (high - low) + FLOOR) + 3.0
    local z = (low - 3.0) + height / 2 + 1.0
    local points = {}
    for i, c in ipairs(corners) do points[i] = { x = c.x, y = c.y, z = z } end

    local id = RegisterProperty({
        street = l.street,
        region = l.region,
        description = l.description,
        for_sale = l.deal ~= 'rent' and 1 or 0,
        price = l.price or 0,
        shell = 'mlo',
        door_data = doors,
        zone_data = { points = points, thickness = height * 2 - 3.0 },
        garage_data = garage and { x = data.garage.x, y = data.garage.y, z = data.garage.z, h = data.garage.h, length = 3.0, width = 5.0 } or {},
    }, true, src)
    if not id then return false, 'not saved' end
    DpsLots.save(lot, src, id)

    listed(src, id, l, agency)
    return true, nil, id
end

-- Prices (Damon): the seller, bank or player, always gets the price. Bought alone, online or at
-- the door, the buyer pays the price + 40%; the 40% goes to the bank. Bought through an agent,
-- the buyer pays the price + the agent's cut: 20% of the price, at most $50,000.
-- The cut is shared: Config.AgencyShare of it goes to the agency's account, the rest to the agent.
local MARKUP = 0.40
local CUT = 0.20
local CUT_MAX = 50000

local function alonePrice(price) return price + math.floor(price * MARKUP) end
local function agentCut(price) return math.min(math.floor(price * CUT), CUT_MAX) end

---Pays the cut on a sale: the agency's part to its account, the rest to the agent.
---The agency is the agent's own real estate job. Staff who are not agents keep the whole cut.
---If the agency's account cannot be paid, the agent gets all of it, so no money is lost.
---@return integer agentPart, integer agencyPart, string? agency
local function payCut(agent, cut, street)
    local job = agent.PlayerData.job
    local agency = job and job.type == 'realestate' and job.name or nil
    local share = math.max(0, math.min(1, tonumber(Config.AgencyShare) or 0))
    local agencyPart = agency and math.floor(cut * share) or 0

    if agencyPart > 0 then
        local ok, paid = pcall(function()
            return exports.dps_core:AccountAdd(agency, agencyPart, ('Sale of %s'):format(street), agent.PlayerData.citizenid)
        end)
        if not (ok and paid) then agencyPart = 0 end
    end

    local agentPart = cut - agencyPart
    if agentPart > 0 then agent.Functions.AddMoney('bank', agentPart, ('Commission %s'):format(street)) end
    return agentPart, agencyPart, agencyPart > 0 and agency or nil
end

---The front door. A building's is its first door in ox_doorlock.
local function doorOf(pd)
    local d = pd.door_data
    if pd.shell == 'mlo' then
        local door = DoorResource == 'ox' and pd.property_id
            and exports.ox_doorlock:getDoorFromName(('ps_mloproperty%s_1'):format(pd.property_id))
        local c = door and door.coords
        return c and vector3(c.x, c.y, c.z)
    end
    return d and d.x and vector3(d.x, d.y, d.z)
end

---A building changes hands: the buyer opens its doors, the seller and the agency no longer do.
local function buildingSold(property, buyerCid, sellerCid)
    local pd = property.propertyData
    if pd.shell ~= 'mlo' or DoorResource ~= 'ox' then return end
    for i = 1, (type(pd.door_data) == 'table' and pd.door_data.count or 0) do
        local door = exports.ox_doorlock:getDoorFromName(('ps_mloproperty%s_%s'):format(property.property_id, i))
        if door then
            -- only the new holder: the keys the last one gave out open nothing
            exports.ox_doorlock:editDoor(door.id, { characters = { buyerCid } })
            if door.groups then exports.ox_doorlock:editDoor(door.id, { groups = '' }) end
        end
    end
end

local function nearDoor(src, pd, dist)
    local door = doorOf(pd)
    return door and #(GetEntityCoords(GetPlayerPed(src)) - door) <= dist
end

---What a player at the door is told before buying.
lib.callback.register('dps_housing:dealInfo', function(_, id)
    local property = Property.Get(id)
    if not property then return nil end
    local pd = property.propertyData
    local d = Deals[tostring(id)] or {}
    local shell = Config.Shells[pd.shell]
    local price = pd.price or 0
    return {
        street = pd.street,
        region = pd.region,
        description = pd.description,
        type = shell and shell.type,
        shell = DpsShellFacts(pd.shell),
        forSale = forSale(pd),
        price = alonePrice(price),
        agentPrice = price + agentCut(price),
        deal = d.deal,
        rent = d.rent,
        pieces = piecesWith(id, property),
    }
end)

---Hands the property to the buyer. total = what the buyer pays; agent and cut only when brokered.
---Returns ok, message.
---Puts an official city paper in a player's Files app on the phone, in the Housing folder, under
---the city letterhead and over the city seal. The text is locked. No phone, no paper.
---The Files app shows a line that is only a web address as a picture. The two pictures are files
---of this script, so they are served from this server and nothing loads from outside.
local function paper(src, name, lines, keep)
    if not src or GetResourceState('sd-phone') ~= 'started' then return end
    local art = ('https://cfx-nui-%s/html/lease/'):format(GetCurrentResourceName())
    local text = art .. 'letterhead.svg\n' .. table.concat(lines, '\n') .. '\n' .. art .. 'seal.svg\nSigned below.'
    local ok, docId, err = pcall(function()
        return exports['sd-phone']:createDocument(src, {
            name = name, kind = 'text', content = text, folder = 'Housing',
            locked = true, signable = true, deletable = not keep,
        })
    end)
    if not ok or not docId then
        print(('[dps_housing] no paper "%s": %s'):format(name, tostring(ok and err or docId)))
    end
end

---The papers of a sale: the buyer gets the deed and the contract. Returns the contract, for a selling owner.
local function salePapers(id, pd, buyerSrc, sellerCi, agent, price, cut, total, pieces)
    local stamp = ('%s-%s'):format(os.date('%y%m%d'), id)
    local today = os.date('%d %B %Y')
    local function dollars(n) return ('$%s'):format(lib.math.groupdigits(math.floor(n))) end
    local buyerName = GetCharName(buyerSrc) or 'The buyer'
    local sellerName = sellerCi and ('%s %s'):format(sellerCi.firstname, sellerCi.lastname) or 'City of Los Santos'
    local job = agent and agent.PlayerData.job
    local agentLine = agent and ('%s, %s'):format(GetCharName(agent.PlayerData.source) or 'An agent',
        job and job.label or 'Real Estate') or 'None. Bought at the door.'

    local contract = {
        'CONTRACT OF SALE',
        ('Contract No. LS-C-%s'):format(stamp),
        ('Issued %s'):format(today),
        '________________________',
        '',
        'THE PARTIES',
        ('Seller: %s'):format(sellerName),
        ('Buyer: %s'):format(buyerName),
        ('Agent: %s'):format(agentLine),
        '',
        'THE PROPERTY',
        ('Address: %s'):format(pd.street),
        pieces and ('Sold with its furniture: %d pieces.'):format(pieces) or 'Sold without furniture.',
        '',
        'ARTICLE 1. THE PRICE',
        ('1.1 The price of the property is %s.'):format(dollars(price)),
        agent and ('1.2 The Agent\'s fee is %s, paid by the Buyer.'):format(dollars(cut))
            or ('1.2 The fee for a sale without an agent is %s, paid by the Buyer.'):format(dollars(total - price)),
        ('1.3 The Buyer paid %s in full from the bank on the day of issue.'):format(dollars(total)),
        '',
        'ARTICLE 2. TITLE',
        '2.1 Title to the property passed to the Buyer on payment.',
        '2.2 The Seller keeps no key, claim or right of entry.',
        '',
        'ARTICLE 3. CONDITION',
        seller and '3.1 The property is sold as seen, with the furniture and anything left in its storage.'
            or '3.1 The property is sold as seen and unfurnished.',
        '3.2 No warranty is given or implied.',
        '',
        'Issued under the authority of the City of Los Santos. This is an official record.',
    }
    local deed = {
        'DEED OF TITLE',
        ('Deed No. LS-D-%s'):format(stamp),
        ('Issued %s'):format(today),
        '________________________',
        '',
        'THE PROPERTY',
        ('Address: %s'):format(pd.street),
        '',
        'THE OWNER',
        ('Name: %s'):format(buyerName),
        '',
        ('Conveyed by %s for %s under Contract No. LS-C-%s.'):format(sellerName, dollars(price), stamp),
        '',
        'ARTICLE 1. TITLE',
        '1.1 The Owner holds the property outright, free of rent.',
        '1.2 The Owner has the full use of the property, its doors, storage and garage, and may give keys to others.',
        '',
        'ARTICLE 2. TRANSFER',
        '2.1 The Owner may sell the property. A sale is recorded by the City and a new deed is issued to the buyer.',
        '2.2 On a sale this deed has no further effect.',
        '',
        'Issued under the authority of the City of Los Santos. This is an official record. Keep it.',
    }
    paper(buyerSrc, ('Contract LS-C-%s'):format(stamp), contract)
    paper(buyerSrc, ('Deed LS-D-%s'):format(stamp), deed)
    return { name = ('Contract LS-C-%s'):format(stamp), lines = contract }
end

local function sell(id, buyerSrc, agentSrc)
    local property = Property.Get(id)
    if not property then return false, 'no such property' end
    local pd = property.propertyData
    if not forSale(pd) then return false, 'not for sale' end
    if DpsRentBusy and DpsRentBusy(id) then return false, 'this home has a tenant' end
    local price = pd.price or 0
    if price < 1 then return false, 'no price set' end

    local buyer = QBCore.Functions.GetPlayer(buyerSrc)
    if not buyer then return false, 'no buyer' end
    local cid = buyer.PlayerData.citizenid
    if pd.owner == cid then return false, 'the buyer already owns it' end
    if not nearDoor(buyerSrc, pd, 6.0) then return false, 'the buyer must be at the front door' end

    local agent = agentSrc and QBCore.Functions.GetPlayer(agentSrc)
    if agentSrc and not agent then return false, 'no agent' end
    local cut = agent and agentCut(price) or 0
    local total = agent and (price + cut) or alonePrice(price)

    local sellerCid = pd.owner
    local with = piecesWith(id, property)
    if (buyer.PlayerData.money.bank or 0) < total then return false, 'not enough money in the bank' end
    if not buyer.Functions.RemoveMoney('bank', total, ('Bought %s'):format(pd.street)) then return false, 'payment failed' end
    -- The home changes hands now, before anything below waits. A second buyer or a renter arriving
    -- in the same moment finds it gone.
    pd.owner = cid
    pd.for_sale = false
    if sellerCid then
        -- in the city or away: qbx_core adds it to a character who is away and saves it
        local ok, paid = pcall(function() return exports.qbx_core:AddMoney(sellerCid, 'bank', price, ('Sold %s'):format(pd.street)) end)
        if not (ok and paid) then
            pd.owner, pd.for_sale = sellerCid, true
            local back, refunded = pcall(function() return exports.qbx_core:AddMoney(cid, 'bank', total, ('Refund %s'):format(pd.street)) end)
            print(('[dps_housing] property %s: owner %s could not be paid, sale stopped, buyer %s %s $%s'):format(tostring(id), sellerCid, cid,
                back and refunded and 'got back' or 'DID NOT GET BACK', total))
            return false, 'the owner could not be paid, you have your money back'
        end
    end
    local agentPart, agencyPart, agency = 0, 0, nil
    if agent then agentPart, agencyPart, agency = payCut(agent, cut, pd.street) end

    local key = tostring(id)
    pd.owner = cid
    pd.for_sale = false
    -- the keys the seller gave out do not open the buyer's home
    local pieces, boxed, things = nil, 0, 0
    if sellerCid then
        -- Their furniture waits for their next home, unless it is sold along. What is in the storage
        -- always does (server/sold.lua).
        pieces, boxed = DpsPackHome(property, sellerCid, cid, with ~= nil)
        things = DpsKeepStorage(property, sellerCid, pieces or pd.furnitures)
        if not pieces then print(('[dps_housing] property %s: the furniture of %s could not be packed and is still there'):format(key, sellerCid)) end
        property:UpdateHas_access({})
    end
    MySQL.update.await('UPDATE properties SET owner_citizenid = ?, for_sale = 0 WHERE property_id = ?', { cid, tonumber(id) })
    DpsGarageClear(id, cid)
    if Deals[key] then
        Deals[key].deal = 'none'
        Deals[key].lessor = nil
        Deals[key].furnished = false
        MySQL.update.await('UPDATE dps_housing_deals SET deal = "none", furnished = 0, lessor = NULL WHERE property_id = ?', { tonumber(id) })
    end
    buildingSold(property, cid, sellerCid)
    if DpsRentChanged then DpsRentChanged() end
    TriggerClientEvent('ps-housing:client:updateProperty', -1, 'UpdateOwner', key, cid)
    TriggerClientEvent('ps-housing:client:updateProperty', -1, 'UpdateForSale', key, 0)
    local seller = sellerCid and (QBCore.Functions.GetPlayerByCitizenId(sellerCid) or QBCore.Functions.GetOfflinePlayerByCitizenId(sellerCid))
    local contract = salePapers(id, pd, buyerSrc, sellerCid and (seller and seller.PlayerData.charinfo or { firstname = 'The', lastname = 'owner' }), agent, price, cut, total, with)
    if sellerCid then
        DpsTellSeller(sellerCid, { street = pd.street or ('Home ' .. key), price = price, pieces = boxed, things = things, with = with, paper = contract })
    end
    if agent and DpsAgentRecord then DpsAgentRecord(agent, 'sale', id, pd.street, price, agentPart, agencyPart) end

    Framework.ox.SendLog(('property %s bought for $%s from %s%s'):format(id, total, sellerCid or 'the bank',
        agent and (', agent %s cut $%s (agent $%s, agency $%s)'):format(agent.PlayerData.citizenid, cut, agentPart, agencyPart)
            or ', no agent'),
        'house.bought', buyerSrc, { property_id = id, price = price, paid = total, seller = sellerCid or 'bank',
            agent = agent and agent.PlayerData.citizenid, cut = cut,
            agent_part = agentPart, agency_part = agencyPart, agency = agency, boxed = boxed, things = things, furniture_sold = with })
    return true, total, agentPart
end

---Buying alone at the door: the price + 40%.
lib.callback.register('dps_housing:buy', function(src, id)
    return sell(id, src)
end)

---An agent at the door: who could buy (players by the door, not the agent).
lib.callback.register('dps_housing:nearBuyers', function(src, id)
    if not CanMakeProperty(src) then return nil end
    local property = Property.Get(id)
    if not property or not nearDoor(src, property.propertyData, 6.0) then return nil end
    local list = {}
    for _, p in ipairs(GetPlayers()) do
        local s = tonumber(p)
        if s ~= src and nearDoor(s, property.propertyData, 6.0) then
            local pl = QBCore.Functions.GetPlayer(s)
            local ci = pl and pl.PlayerData.charinfo
            if ci then list[#list + 1] = { src = s, name = ('%s %s'):format(ci.firstname, ci.lastname) } end
        end
    end
    return list
end)

---An agent brokers the sale: the buyer is asked, then pays the price + the agent's cut.
lib.callback.register('dps_housing:brokerSale', function(src, id, buyerSrc)
    if not CanMakeProperty(src) then return false, 'real estate on duty only' end
    buyerSrc = tonumber(buyerSrc)
    if not buyerSrc or buyerSrc == src or not GetPlayerName(buyerSrc) then return false, 'no buyer' end
    local property = Property.Get(id)
    if not property then return false, 'no such property' end
    local pd = property.propertyData
    if not forSale(pd) then return false, 'not for sale' end
    if not nearDoor(src, pd, 6.0) then return false, 'stand at the front door' end

    local agent = QBCore.Functions.GetPlayer(src)
    local ci = agent and agent.PlayerData.charinfo
    local price = pd.price or 0
    local answer = lib.callback.await('dps_housing:brokerAsk', buyerSrc, {
        street = pd.street,
        price = price + agentCut(price),
        alone = alonePrice(price),
        agent = ci and ('%s %s'):format(ci.firstname, ci.lastname) or 'An agent',
        pieces = piecesWith(id, property),
    })
    if answer ~= 'confirm' then return false, 'the buyer said no' end
    local ok, res, mine = sell(id, buyerSrc, src)
    TriggerClientEvent('ox_lib:notify', buyerSrc, { type = ok and 'success' or 'error',
        description = ok and ('You bought %s'):format(pd.street) or res })
    return ok, ok and mine or res
end)

-- An owner's own home goes on the market through an agent. The agent stands at the front door
-- with the owner and sets the deal. The owner is asked, and nothing is listed without their yes.
-- A sale pays the owner the price. Rent is paid to the owner: see server/rent.lua.
lib.callback.register('dps_housing:listForOwner', function(src, id, data)
    local ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty only' end
    if type(data) ~= 'table' then return false, 'bad data' end
    id = tostring(id)
    local property = Property.Get(id)
    if not property then return false, 'no such property' end
    local pd = property.propertyData
    local ownerCid = pd.owner
    if not ownerCid then return false, 'the bank holds this home' end
    if DpsRentBusy and DpsRentBusy(id) then return false, 'this home has a tenant' end
    if not nearDoor(src, pd, 6.0) then return false, 'stand at the front door' end

    local deal = DEALS[data.deal] and data.deal
    if not deal then return false, 'choose sale, rent, or both' end
    local price = deal ~= 'rent' and money(data.price)
    local rent = deal ~= 'sale' and money(data.rent)
    if deal ~= 'rent' and not price then return false, 'set a sale price' end
    if deal ~= 'sale' and not rent then return false, 'set the rent' end
    if rent and rent > 10000000 then return false, 'the rent is $10,000,000 at most' end
    local furnished = deal ~= 'rent' and data.furnished == true
    if furnished and DpsPieces(property) == 0 then return false, 'there is no furniture in it to sell' end

    local owner = QBCore.Functions.GetPlayerByCitizenId(ownerCid)
    local ownerSrc = owner and owner.PlayerData.source
    if not ownerSrc or ownerSrc == src then return false, 'the owner must be at the front door with you' end
    if not nearDoor(ownerSrc, pd, 8.0) then return false, 'the owner must be at the front door with you' end

    local answer = lib.callback.await('dps_housing:ownerAsk', ownerSrc, {
        street = pd.street, deal = deal, price = price or 0, rent = rent or 0,
        agent = GetCharName(src) or 'An agent',
        share = math.floor((tonumber(Config.Rent.agencyShare) or 0) * 100),
        hours = math.floor(Config.Rent.period / 60),
        pieces = furnished and DpsPieces(property) or nil,
    })
    if answer ~= 'confirm' then return false, 'the owner said no' end
    -- the question can sit open for minutes: check it all again
    ok, agency = CanMakeProperty(src)
    if not ok then return false, 'real estate on duty only' end
    if Property.Get(id) ~= property or pd.owner ~= ownerCid then return false, 'the home changed hands' end
    if DpsRentBusy and DpsRentBusy(id) then return false, 'this home has a tenant' end

    if price then property:UpdatePrice({ price = price, realtorSrc = src }) end
    property:UpdateForSale({ forsale = deal ~= 'rent', realtorSrc = src })
    agency = agency ~= 'staff' and agency or nil
    local lessor = deal ~= 'sale' and ownerCid or nil
    local me = QBCore.Functions.GetPlayer(src)
    Deals[id] = { deal = deal, rent = rent or 0, agency = agency, lessor = lessor, furnished = furnished }
    MySQL.query.await([[INSERT INTO dps_housing_deals (property_id, deal, rent, agency, made_by, lessor, furnished) VALUES (?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE deal = VALUES(deal), rent = VALUES(rent), agency = VALUES(agency),
        made_by = VALUES(made_by), lessor = VALUES(lessor), furnished = VALUES(furnished)]],
        { tonumber(id), deal, rent or 0, agency, me and me.PlayerData.citizenid, lessor, furnished and 1 or 0 })
    if DpsRentChanged then DpsRentChanged() end
    TriggerClientEvent('ox_lib:notify', ownerSrc, { type = 'success', description = ('%s is on the market'):format(pd.street) })
    if DpsAgentRecord then DpsAgentRecord(me, 'listing', id, pd.street, price or rent or 0, 0, 0) end
    Framework.ox.SendLog(('property %s listed for its owner %s: %s, sale $%s, rent $%s'):format(id, ownerCid, deal, price or 0, rent or 0),
        'house.listed.owner', src, { property_id = id, owner = ownerCid, deal = deal, price = price, rent = rent, agency = agency or 'staff' })
    return true
end)

-- The real estate screen (/realestate). Everyone sees homes for sale and their own. Staff and real
-- estate agents on duty see every home and change them, by grade (Config.RealtorGrades).

local function who(src)
    local ok, agency = CanMakeProperty(src)
    local player = QBCore.Functions.GetPlayer(src)
    if not player then return nil end
    local staff = ok and agency == 'staff'
    local grade = -1
    if staff then grade = 99
    elseif ok then grade = tonumber(player.PlayerData.job.grade.level) or 0 end
    local function may(what) return grade >= (Config.RealtorGrades[what] or 99) end
    return {
        cid = player.PlayerData.citizenid,
        staff = staff,
        agent = ok and not staff,
        grade = grade,
        can = { list = may('list'), sale = may('sale'), manage = may('manage'), delete = may('delete'),
            photos = IsPlayerAceAllowed(src, 'dps.entityselector') and GetResourceState('dps_studio') == 'started' },
    }
end

---A shell home with a garden drawn. A building's zone is its outline, not a garden.
local function hasGarden(pd)
    if pd.shell == 'mlo' then return false end
    local zone = pd.zone_data
    if type(zone) == 'string' then zone = json.decode(zone) end
    return type(zone) == 'table' and type(zone.points) == 'table' and #zone.points >= 3
end

---The other doors of a place, as the screen shows them.
local function otherDoors(pd)
    local out = {}
    for _, d in ipairs(type(pd.door_data) == 'table' and pd.door_data.doors or {}) do
        out[#out + 1] = { id = d.id, kind = d.kind, room = d.room }
    end
    return out
end

---Players standing within 5 metres of this one.
local function standingNear(src)
    local near = {}
    local at = GetEntityCoords(GetPlayerPed(src))
    for _, other in ipairs(GetPlayers()) do
        other = tonumber(other)
        if other ~= src and QBCore.Functions.GetPlayer(other) and #(GetEntityCoords(GetPlayerPed(other)) - at) <= 5.0 then
            near[#near + 1] = { src = other, name = GetCharName(other) }
        end
    end
    return near
end

local function row(id, property, me)
    local pd = property.propertyData
    local d = Deals[tostring(id)] or {}
    local price = tonumber(pd.price) or 0
    local door = doorOf(pd)
    local r = DpsRentRow and DpsRentRow(id, me) or {}
    local parts, together = DpsLots.of(id)
    return {
        land = parts and math.floor(DpsLot.area(parts[1]) + 0.5) or nil,
        together = together,
        away = r.away, absentDays = r.absentDays, canEnd = r.canEnd,
        landlord = r.landlord, byOwner = r.byOwner or (d.lessor ~= nil and pd.owner == d.lessor) or nil,
        forRent = r.forRent, rented = r.rented, held = r.held, tenant = r.tenant, owed = r.owed, auto = r.auto,
        missed = r.missed, notices = r.notices, dueIn = r.dueIn, holdDays = r.holdDays,
        id = tostring(id),
        street = pd.street or pd.apartment or ('Home ' .. tostring(id)),
        region = pd.region or '',
        description = pd.description or '',
        shell = pd.shell,
        inner = DpsShellFacts(pd.shell),
        building = pd.shell == 'mlo',
        interior = DpsInteriorOf(pd.shell) ~= nil,
        doors = otherDoors(pd),
        price = price,
        alone = alonePrice(price),
        forSale = forSale(pd),
        pieces = piecesWith(id, property),
        owned = pd.owner ~= nil,
        mine = property:CheckForAccess(me.cid),
        owner = pd.owner ~= nil and pd.owner == me.cid,
        keys = #(pd.has_access or {}),
        deal = d.deal,
        rent = d.rent,
        garage = type(pd.garage_data) == 'table' and pd.garage_data.x ~= nil,
        garageIn = type(pd.garage_data) == 'table' and pd.garage_data.inside or nil,
        garden = hasGarden(pd),
        apartment = pd.apartment ~= nil,
        camera = DpsHasCamera(id),
        door = door and { x = door.x, y = door.y } or nil,
        outside = door and DpsPicture(DpsFrontPicture(id, door)) or nil,
        inside = pd.shell == 'mlo' and door and DpsPicture(DpsHomePicture(id, door)) or DpsInsidePicture(pd.shell),
    }
end

lib.callback.register('dps_housing:screen:homes', function(src)
    local me = who(src)
    if not me then return nil end
    local homes = {}
    DpsPicturesRead()
    for id, property in pairs(PropertiesTable) do
        local pd = property.propertyData
        if me.grade >= 0 or property:CheckForAccess(me.cid) or forSale(pd)
            or (DpsForRent and DpsForRent(id)) or (DpsRentMine and DpsRentMine(id, me.cid))
            or (DpsRentLandlord and DpsRentLandlord(id, me.cid)) then
            homes[#homes + 1] = row(id, property, me)
        end
    end
    table.sort(homes, function(a, b) return a.street < b.street end)
    return { me = { staff = me.staff, agent = me.agent, can = me.can }, homes = homes }
end)

---Keys of a home, for its owner: who holds one, and who stands near enough to be given one.
lib.callback.register('dps_housing:screen:keys', function(src, id)
    local me = who(src)
    local property = me and Property.Get(tostring(id))
    if not property or property.propertyData.owner ~= me.cid then return nil end
    local holders, near = {}, {}
    for _, cid in ipairs(property.propertyData.has_access or {}) do
        local p = QBCore.Functions.GetPlayerByCitizenId(cid) or QBCore.Functions.GetOfflinePlayerByCitizenId(cid)
        local ci = p and p.PlayerData.charinfo
        holders[#holders + 1] = { cid = cid, name = ci and ('%s %s'):format(ci.firstname, ci.lastname) or cid }
    end
    local at = GetEntityCoords(GetPlayerPed(src))
    for _, other in ipairs(GetPlayers()) do
        other = tonumber(other)
        local p = other ~= src and QBCore.Functions.GetPlayer(other)
        if p and not property:CheckForAccess(p.PlayerData.citizenid)
            and (property.playersInside[tostring(other)] or #(GetEntityCoords(GetPlayerPed(other)) - at) <= 5.0) then
            near[#near + 1] = { src = other, name = GetCharName(other) }
        end
    end
    return { holders = holders, near = near }
end)

---Another door of a place in a game interior, as the agent set it: the spot on the street, the spot
---inside, and for a garage the interior it leads to when that is another one. Returns true, or false and why not.
local function addDoor(src, property, v)
    local own = DpsInteriorOf(property.propertyData.shell)
    if not own then return false, 'only a place in a game interior has more doors' end
    if type(v) ~= 'table' or (v.kind ~= 'door' and v.kind ~= 'garage') then return false, 'bad door' end
    local at, inside = spot(v.at), insideSpot(v.inside)
    if not at or not inside then return false, 'bad door spot' end
    if #(GetEntityCoords(GetPlayerPed(src)) - at) > 30.0 then return false, 'stand at the door' end
    if DpsLots.at(at.x, at.y) then return false, 'that is on another property' end
    local room, label = own, nil
    if v.room ~= nil and v.room ~= property.propertyData.shell then
        label = type(v.room) == 'string' and v.room or nil
        room = label and DpsInteriorOf(label)
        if not roomThere(room) then return false, 'that room is not on the map' end
        if not DpsRoomOffered(label) then return false, 'that room is not offered as a place' end
        local user = DpsRoomUser(label)
        if (user and user ~= property) or makingRoom[label] then return false, 'that room is taken' end
    end
    if v.kind == 'garage' and not room.drive then return false, 'no car fits in that room' end
    if #vector3(inside.x, inside.y, inside.z) > (room.reach or 40.0) then return false, 'set the spot inside' end
    local door = { kind = v.kind, x = v.at.x, y = v.at.y, z = v.at.z, h = v.at.h, inside = inside, room = label }
    if v.kind == 'door' then
        local entrance, bad = entranceOf(v.at)
        if not entrance then return false, bad end
        door.box = entrance.box
    end
    return property:AddOtherDoor(door)
end

local NEEDS = { forsale = 'sale', street = 'manage', price = 'manage', description = 'manage', shell = 'manage',
    door = 'manage', adddoor = 'manage', dropdoor = 'manage', garage = 'manage', garageinside = 'manage', lines = 'manage', delete = 'delete' }

local RENT_ACTS = { rentpay = true, rentauto = true, rentleave = true, rentend = true }

lib.callback.register('dps_housing:screen:act', function(src, id, what, value)
    local me = who(src)
    -- the tenant's own buttons: pay, pay automatically or by hand, move out
    if me and RENT_ACTS[what] and DpsRentAct then
        local ok, msg = DpsRentAct(src, id, what, value)
        local property = Property.Get(tostring(id))
        return ok, msg, property and row(id, property, who(src)) or nil
    end
    -- an owner takes their own home off the market
    if me and what == 'unlist' then
        id = tostring(id)
        local property = Property.Get(id)
        if not property or property.propertyData.owner ~= me.cid then return false, 'this is not your home' end
        if DpsRentBusy and DpsRentBusy(id) then return false, 'this home has a tenant' end
        property:UpdateForSale({ forsale = false, realtorSrc = src })
        if Deals[id] then
            Deals[id].deal = 'none'
            Deals[id].lessor = nil
            Deals[id].furnished = false
            MySQL.update.await('UPDATE dps_housing_deals SET deal = "none", furnished = 0, lessor = NULL WHERE property_id = ?', { tonumber(id) })
        end
        if DpsRentChanged then DpsRentChanged() end
        return true, nil, row(id, property, me)
    end
    local need = NEEDS[what]
    if not me or not need or not me.can[need] then return false, 'you may not do that' end
    local property = Property.Get(tostring(id))
    if not property then return false, 'that home is gone' end
    local pd = property.propertyData
    -- a home someone owns is theirs: an agent changes only homes the bank holds
    local rented = DpsRentBusy ~= nil and DpsRentBusy(id)
    if (pd.owner or rented) and not me.staff then return false, 'someone owns this home: staff only' end
    -- a tenant's things are inside, also while an evicted tenant's things are kept
    if rented and (what == 'forsale' or what == 'shell') then return false, 'this home has a tenant' end
    local data = { realtorSrc = src }

    if what == 'forsale' then
        data.forsale = value == true
        property:UpdateForSale(data)
        if DpsSignsSweep then DpsSignsSweep() end
    elseif what == 'price' then
        data.price = money(value)
        if not data.price then return false, 'set a price' end
        property:UpdatePrice(data)
    elseif what == 'street' then
        if pd.apartment then return false, 'an apartment is named by its building' end
        data.street = clean(value, 100)
        if not data.street then return false, 'write a name, 100 letters at most' end
        property:UpdateStreet(data)
    elseif what == 'description' then
        data.description = clean(value, 300)
        if not data.description then return false, 'write a description, 300 letters at most' end
        property:UpdateDescription(data)
    elseif what == 'shell' then
        if type(value) ~= 'string' or not Config.Shells[value] or DpsInteriorOf(value) then return false, 'that shell has no front door yet' end
        if DpsInteriorOf(pd.shell) then return false, 'this home is a room on the map, not a shell' end
        if pd.shell == 'mlo' then return false, 'this home is a building, not a shell' end
        if next(property.playersInside) then return false, 'someone is inside' end
        data.shell = value
        property:UpdateShell(data)
    elseif what == 'door' then
        if pd.shell == 'mlo' then return false, 'a building keeps its own doors' end
        local door = spot(value)
        if not door then return false, 'bad door spot' end
        if #(GetEntityCoords(GetPlayerPed(src)) - door) > 15.0 then return false, 'stand at the front door' end
        local parts = DpsLots.of(id)
        local entrance, bad = entranceOf(value, parts and parts[1])
        if not entrance then return false, bad end
        local b = entrance.box
        if not parts and (DpsLots.at(door.x, door.y) or DpsLots.at(b.x, b.y)) then return false, 'that is on another property' end
        data.door = entrance
        data.street, data.region = pd.street, pd.region
        property:UpdateDoor(data)
    elseif what == 'adddoor' then
        local ok, why = addDoor(src, property, value)
        if not ok then return false, why end
    elseif what == 'dropdoor' then
        local ok, why = property:DropOtherDoor(value)
        if not ok then return false, why end
    elseif what == 'garage' then
        local cars, people = DpsGarageBusy(id)
        if people then return false, 'someone is in the garage' end
        if value == false then
            if cars > 0 then return false, 'cars are parked in it, take them out first' end
            property:UpdateGarage(data)
        else
            local garage = spot(value)
            local parts = DpsLots.of(id)
            if not garage then return false, 'bad garage spot' end
            if not parts then return false, 'draw the property lines first' end
            if not DpsLot.hasAny(parts, garage.x, garage.y, 0.5) then return false, 'the garage is outside the lines' end
            data.garage = { x = value.x, y = value.y, z = value.z, h = value.h, inside = pd.garage_data.inside }
            property:UpdateGarage(data)
        end
    elseif what == 'garageinside' then
        local g = pd.garage_data
        if type(g) ~= 'table' or not g.x then return false, 'mark the garage on the street first' end
        if pd.apartment then return false, 'an apartment has no garage of its own' end
        if value ~= false and (type(value) ~= 'string' or not GarageInsides[value]) then return false, 'that is not a garage' end
        local cars, people = DpsGarageBusy(id)
        if people then return false, 'someone is in the garage' end
        if cars > 0 then return false, 'cars are parked in it, take them out first' end
        data.garage = { x = g.x, y = g.y, z = g.z, h = g.h, length = g.length, width = g.width, inside = value or nil }
        property:UpdateGarage(data)
    elseif what == 'lines' then
        if pd.apartment then return false, 'an apartment has no lines' end
        if DpsInteriorOf(pd.shell) then return false, 'a room on the map has no lines' end
        local _, _, lotId = DpsLots.of(id)
        local lot, bad = DpsLots.check({ id = lotId, parts = value }, 0, me.staff)
        if not lot then return false, bad end
        if not lib.table.contains(lot.homes, tostring(id)) then return false, 'the front door is outside the lines' end
        DpsLots.hold(lot)
        if not DpsLots.save(lot, src) then return false, 'not saved' end
    elseif what == 'delete' then
        if next(property.playersInside) then return false, 'someone is inside' end
        if select(2, DpsGarageBusy(id)) then return false, 'someone is in the garage' end
        if DpsRentBusy and DpsRentBusy(id) and not me.staff then return false, 'this home has a tenant: staff only' end
        property:DeleteProperty(data)
        Deals[tostring(id)] = nil
        MySQL.query('DELETE FROM dps_housing_deals WHERE property_id = ?', { tonumber(id) })
        if DpsRentChanged then DpsRentChanged(id, true) end
        DpsCameraRemoved(id)
        print(('[dps_housing] property %s deleted by %s'):format(tostring(id), me.cid))
        return true, nil, nil
    end

    print(('[dps_housing] property %s: %s changed by %s'):format(tostring(id), what, me.cid))
    return true, nil, row(id, property, me)
end)

-- Apartments. An agent who may change homes gives a resident standing near them an apartment in
-- one of the apartment buildings (Config.Apartments). A resident who has one elsewhere moves.
lib.callback.register('dps_housing:screen:near', function(src)
    local me = who(src)
    if not me or not me.can.manage then return nil end
    return standingNear(src)
end)

lib.callback.register('dps_housing:screen:apartment', function(src, label, target)
    local me = who(src)
    if not me or not me.can.manage then return false, 'you may not do that' end
    if type(label) ~= 'string' or not Config.Apartments[label] then return false, 'that apartment building is gone' end
    target = tonumber(target)
    local near = false
    for _, p in ipairs(standingNear(src)) do
        if p.src == target then near = true break end
    end
    if not near then return false, 'the resident must stand near you' end
    TriggerEvent('ps-housing:server:addTenantToApartment', { apartment = label, targetSrc = target, realtorSrc = src })
    print(('[dps_housing] apartment at %s given to player %s by %s'):format(label, target, me.cid))
    return true
end)

---The garage park is for staff: /garagepark takes them into a garage shell to set it up.
lib.callback.register('dps_housing:garagePark', function(src)
    local ok, agency = CanMakeProperty(src)
    return ok and agency == 'staff'
end)

-- What server/rent.lua shares with this file.
DpsRealtor = { deals = Deals, doorOf = doorOf, nearDoor = nearDoor, payCut = payCut, buildingSold = buildingSold,
    paper = paper, alonePrice = alonePrice }
