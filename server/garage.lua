-- The inside of a home's garage (shared/garage_insides.lua). JG Advanced Garages saves the cars: a car is in
-- this home's garage when player_vehicles says garage_id = 'House <id>' and in_garage = 1. Here is who
-- stands inside, which spot each car has, and the two moves: a car that goes in and a car that comes out.
-- The server decides both. A car comes out only when its row goes from in to out in one step, so one car
-- can never come out twice. If anything fails, the car is where it was.

local NEAR <const> = 15.0
local PUBLIC <const> = 'Legion Square'     -- where cars go when a home is not their owner's any more

local people = {}    -- property id -> { [player] = true }
local held = {}      -- property id -> { [plate] = { slot, size, veh, text, src, till } }: a spot kept while a car is being saved
local coming = {}    -- player -> { id, plate, till }: a car on its way out

MySQL.ready(function()
    MySQL.query([[CREATE TABLE IF NOT EXISTS dps_housing_garage_cars (
        plate VARCHAR(15) NOT NULL PRIMARY KEY, property_id INT NOT NULL, slot TINYINT UNSIGNED NOT NULL,
        size TINYINT UNSIGNED NOT NULL DEFAULT 1, KEY property_id (property_id))]])
end)

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
local function name(id) return ('House %s'):format(id) end

---The garage of a home when it has an inside: the inside, its model, and the spot on the street.
local function garageOf(id)
    local property = Property.Get(id)
    local g = property and property.propertyData.garage_data
    local inside = type(g) == 'table' and g.x and g.inside and GarageInsides[g.inside]
    if inside then return property, inside, g end
end

local function log(src, id, text)
    text = ('garage of property %s: %s'):format(id, text)
    print('[dps_housing] ' .. text)
    if GetResourceState('dps_core') == 'started' then
        pcall(function() exports.dps_core:Record('housing.garage', src, text) end)
    end
end

---The cars saved in a home's garage, each with its spot. Spots of cars that are gone are dropped, a car
---without one gets one. over: cars with no spot left, still saved.
local function carsOf(id, inside)
    local rows = MySQL.query.await([[SELECT plate, fakeplate, vehicle, hash, mods, citizenid, fuel, engine, body
        FROM player_vehicles WHERE garage_id = ? AND in_garage = 1 AND COALESCE(impound, 0) = 0 ORDER BY plate]], { name(id) }) or {}
    local known, saved, row = {}, {}, {}
    for _, r in ipairs(MySQL.query.await('SELECT plate, slot, size FROM dps_housing_garage_cars WHERE property_id = ?', { tonumber(id) }) or {}) do
        known[r.plate] = { slot = r.slot, size = r.size }
    end
    for _, r in ipairs(rows) do
        saved[#saved + 1] = r.plate
        row[r.plate] = r
    end
    local cars, over = DpsGarage.settle(inside, saved, known)
    for _, c in ipairs(cars) do
        local k = known[c.plate]
        if not k or k.slot ~= c.slot or k.size ~= c.size then
            MySQL.update('REPLACE INTO dps_housing_garage_cars (plate, property_id, slot, size) VALUES (?, ?, ?, ?)', { c.plate, tonumber(id), c.slot, c.size })
        end
    end
    for plate in pairs(known) do
        if not row[plate] then MySQL.update('DELETE FROM dps_housing_garage_cars WHERE plate = ? AND property_id = ?', { plate, tonumber(id) }) end
    end
    return cars, over, row
end

---The spots in use: the saved cars and the ones being saved now.
local function used(id, cars)
    local list, now = { table.unpack(cars) }, GetGameTimer()
    for plate, h in pairs(held[id] or {}) do
        local there = false
        for _, c in ipairs(cars) do there = there or c.plate == plate end
        if h.till < now then held[id][plate] = nil
        elseif not there then list[#list + 1] = h end
    end
    return list
end

---What a player inside is sent. Everybody gets the same cars on the same spots, `mine` is their own.
local function listFor(src, cars, over, row)
    local cid = GetCitizenid(src)
    local out = { cars = {}, over = {} }
    for _, c in ipairs(cars) do
        local r = row[c.plate]
        out.cars[#out.cars + 1] = { plate = c.plate, slot = c.slot, size = c.size, model = r.vehicle, hash = tonumber(r.hash),
            props = r.mods, shown = trim(r.fakeplate) ~= '' and r.fakeplate or r.plate, mine = r.citizenid == cid }
    end
    for _, plate in ipairs(over) do
        if row[plate].citizenid == cid then out.over[#out.over + 1] = { plate = plate, model = row[plate].vehicle } end
    end
    return out
end

local function tell(id)
    local _, inside = garageOf(id)
    if not inside or not next(people[id] or {}) then return end
    local cars, over, row = carsOf(id, inside)
    for p in pairs(people[id]) do TriggerClientEvent('dps_housing:garage:cars', p, id, listFor(p, cars, over, row)) end
end

local function out(src)
    for _, list in pairs(people) do list[src] = nil end
end

local function near(src, x, y, z, far)
    return #(GetEntityCoords(GetPlayerPed(src)) - vector3(x, y, z)) <= far
end

---How many spots are free, for the words at the garage door.
lib.callback.register('dps_housing:garage:left', function(_, id)
    id = tostring(id)
    local _, inside = garageOf(id)
    if not inside then return nil end
    return DpsGarage.left(inside, used(id, (carsOf(id, inside))))
end)

---May this car go in? Keeps a spot for it while JG saves it. Returns the plate it is saved under, or false and why not.
lib.callback.register('dps_housing:garage:ask', function(src, id, net, size)
    id = tostring(id)
    local property, inside, g = garageOf(id)
    if not inside or type(net) ~= 'number' or (size ~= 1 and size ~= 2) then return false, 'This garage has no inside.' end
    local cid = GetCitizenid(src)
    if property.propertyData.owner ~= cid then return false, 'Only the owner parks here.' end
    local veh = NetworkGetEntityFromNetworkId(net)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) or not near(src, g.x, g.y, g.z, NEAR) then
        return false, 'Sit at the wheel, at the garage door.'
    end
    local plate = trim(GetVehicleNumberPlateText(veh))
    local r = MySQL.single.await('SELECT plate, citizenid, job_vehicle, gang_vehicle FROM player_vehicles WHERE plate = ? OR fakeplate = ? LIMIT 1', { plate, plate })
    if not r or r.citizenid ~= cid then return false, 'This is not your car.' end
    if tonumber(r.job_vehicle) == 1 or r.job_vehicle == true or tonumber(r.gang_vehicle) == 1 or r.gang_vehicle == true then
        return false, 'A work car goes back to its own garage.'
    end
    local cars = carsOf(id, inside)
    -- nothing waits between here and keeping the spot, so two cars never get the same one
    local list = used(id, cars)
    local slot = DpsGarage.free(inside, list, size)
    if not slot then
        local left = DpsGarage.left(inside, list)
        return false, left > 0 and size == 2 and 'This one needs two spots next to each other. The car stays outside.' or 'The garage is full. The car stays outside.'
    end
    held[id] = held[id] or {}
    held[id][r.plate] = { plate = r.plate, slot = slot, size = size, veh = veh, text = plate, src = src, till = GetGameTimer() + 25000 }
    return r.plate
end)

---Waits until JG has saved the car and it is off the street. Then its spot is written down.
lib.callback.register('dps_housing:garage:parked', function(src, id, plate)
    id = tostring(id)
    local h = held[id] and held[id][plate]
    if not h or h.src ~= src then return false end
    local till, saved = GetGameTimer() + 12000, false
    repeat
        Wait(300)
        saved = MySQL.scalar.await('SELECT 1 FROM player_vehicles WHERE plate = ? AND garage_id = ? AND in_garage = 1', { plate, name(id) }) ~= nil
    until saved or GetGameTimer() > till
    if not saved then
        held[id][plate] = nil
        log(src, id, ('%s was not saved by the garage script, it stays outside'):format(plate))
        return false
    end
    MySQL.update.await('REPLACE INTO dps_housing_garage_cars (plate, property_id, slot, size) VALUES (?, ?, ?, ?)', { plate, tonumber(id), h.slot, h.size })
    held[id][plate] = nil
    -- the car on the street has to be gone before anybody sees it inside
    till = GetGameTimer() + 5000
    local function there() return DoesEntityExist(h.veh) and trim(GetVehicleNumberPlateText(h.veh)) == h.text end
    while there() and GetGameTimer() < till do Wait(100) end
    if there() then
        DeleteEntity(h.veh)
        log(src, id, ('%s was saved but still on the street: taken off the street'):format(plate))
    end
    log(src, id, ('%s parked on spot %d%s'):format(plate, h.slot, h.size == 2 and ' and the next' or ''))
    tell(id)
    return true
end)

---A person goes in, from the street or from the house. Returns the inside and its cars, or false and why not.
lib.callback.register('dps_housing:garage:enter', function(src, id)
    id = tostring(id)
    local property, inside, g = garageOf(id)
    if not inside then return false, 'This garage has no inside.' end
    local pd = property.propertyData
    local viewing = not pd.owner and (pd.for_sale == true or pd.for_sale == 1)
    local access = property:CheckForAccess(GetCitizenid(src))
    if not access and not viewing then return false, 'You have no key to this garage.' end
    local door = pd.door_data
    if not near(src, g.x, g.y, g.z, NEAR) and not (door and door.x and near(src, door.x, door.y, door.z, NEAR)) then return false, 'Stand at the garage door.' end
    local cars, over, row = carsOf(id, inside)
    out(src)
    people[id] = people[id] or {}
    people[id][src] = true
    -- somebody who leaves the game in here wakes up in the house
    local Player = QBCore.Functions.GetPlayer(src)
    if access and Player then
        local meta = Player.PlayerData.metadata['inside']
        meta.property_id = property.property_id
        Player.Functions.SetMetaData('inside', meta)
    end
    QBCore.Functions.SetPlayerBucket(src, tonumber(id))
    return { model = g.inside, list = listFor(src, cars, over, row), house = access and pd.shell ~= 'mlo' }
end)

RegisterNetEvent('dps_housing:garage:leave', function(id)
    local src = source
    id = tostring(id)
    if not people[id] or not people[id][src] then return end
    people[id][src] = nil
    local Player = QBCore.Functions.GetPlayer(src)
    local meta = Player and Player.PlayerData.metadata['inside']
    if meta and tostring(meta.property_id) == id then
        meta.property_id = nil
        Player.Functions.SetMetaData('inside', meta)
    end
    QBCore.Functions.SetPlayerBucket(src, 0)
end)

local function inTheWay(g)
    local at = vector3(g.x, g.y, g.z)
    for _, veh in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(veh) == 0 and #(GetEntityCoords(veh) - at) < 3.5 then return true end
    end
    return false
end

---Asked inside, at the car: may it come out? Nothing changes yet.
lib.callback.register('dps_housing:garage:out', function(src, id, plate)
    id = tostring(id)
    local _, inside, g = garageOf(id)
    if not inside or not (people[id] and people[id][src]) then return false, 'You are not in this garage.' end
    if coming[src] and coming[src].till > GetGameTimer() then return false, 'One car at a time.' end
    local r = MySQL.single.await('SELECT citizenid FROM player_vehicles WHERE plate = ? AND garage_id = ? AND in_garage = 1 AND COALESCE(impound, 0) = 0', { plate, name(id) })
    if not r then return false, 'That car is not here any more.' end
    if r.citizenid ~= GetCitizenid(src) then return false, 'This is not your car.' end
    if inTheWay(g) then return false, 'Something is in the way outside.' end
    coming[src] = { id = id, plate = plate, till = GetGameTimer() + 20000 }
    return true
end)

---The player stands on the street now. The car comes out: its row first, in one step, then the car itself.
lib.callback.register('dps_housing:garage:bring', function(src)
    local c = coming[src]
    coming[src] = nil
    if not c or c.till < GetGameTimer() then return false end
    local _, inside, g = garageOf(c.id)
    if not inside or not near(src, g.x, g.y, g.z, NEAR) then return false end
    local cid = GetCitizenid(src)
    local r = MySQL.single.await('SELECT * FROM player_vehicles WHERE plate = ? AND citizenid = ?', { c.plate, cid })
    if not r then return false end
    local changed = MySQL.update.await('UPDATE player_vehicles SET in_garage = 0 WHERE plate = ? AND citizenid = ? AND garage_id = ? AND in_garage = 1',
        { c.plate, cid, name(c.id) })
    if changed ~= 1 then return false end
    local props = type(r.mods) == 'string' and json.decode(r.mods) or {}
    props.plate = trim(r.fakeplate) ~= '' and r.fakeplate or r.plate
    local ok, net, veh = pcall(qbx.spawnVehicle, { model = r.vehicle or tonumber(r.hash), spawnSource = vec4(g.x, g.y, g.z, g.h),
        warp = GetPlayerPed(src), props = props, bucket = 0 })
    if not ok or not veh or not DoesEntityExist(veh) then
        MySQL.update.await('UPDATE player_vehicles SET in_garage = 1 WHERE plate = ? AND citizenid = ? AND garage_id = ? AND in_garage = 0', { c.plate, cid, name(c.id) })
        log(src, c.id, ('%s could not come out, it is still in the garage (%s)'):format(c.plate, tostring(net)))
        return false
    end
    MySQL.update('DELETE FROM dps_housing_garage_cars WHERE plate = ?', { c.plate })
    pcall(function() exports.qbx_vehiclekeys:GiveKeys(src, veh, true) end)
    log(src, c.id, ('%s driven out'):format(c.plate))
    tell(c.id)
    return { net = net, props = props, fuel = tonumber(r.fuel), engine = tonumber(r.engine), body = tonumber(r.body) }
end)

---How many cars are saved in a home's garage, and whether somebody stands in it.
function DpsGarageBusy(id)
    id = tostring(id)
    local n = MySQL.scalar.await('SELECT COUNT(*) FROM player_vehicles WHERE garage_id = ? AND in_garage = 1', { name(id) })
    return tonumber(n) or 0, next(people[id] or {}) ~= nil
end

---The home changes hands or is gone: cars that are not the new holder's go to the public garage. No car is lost.
function DpsGarageClear(id, keep)
    id = tostring(id)
    local n = MySQL.update.await('UPDATE player_vehicles SET garage_id = ? WHERE garage_id = ? AND citizenid <> ?', { PUBLIC, name(id), keep or '' })
    if (n or 0) > 0 then log(nil, id, ('%d car(s) sent to %s'):format(n, PUBLIC)) end
    tell(id)
end

AddEventHandler('playerDropped', function()
    out(source)
    coming[source] = nil
end)
