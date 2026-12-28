-- The other doors of a place in a game interior (client/doors.lua): kept with the front door, and driving a
-- car through a garage door with everybody in it.

local MOST <const> = 6           -- doors besides the front door
local NEAR <const> = 15.0        -- how close the car must be to the door it uses

function Property:DoorOf(id)
    local d = self.propertyData.door_data
    for _, door in ipairs(type(d) == 'table' and d.doors or {}) do
        if door.id == id then return door end
    end
end

---The place that uses a game interior, as its own room or behind one of its doors. Nil when it is free.
function DpsRoomUser(label)
    for _, property in pairs(PropertiesTable) do
        local pd = property.propertyData
        if pd.shell == label then return property end
        for _, door in ipairs(type(pd.door_data) == 'table' and pd.door_data.doors or {}) do
            if door.room == label then return property end
        end
    end
end

local function save(property, doors)
    local pd = property.propertyData
    pd.door_data.doors = doors
    MySQL.update('UPDATE properties SET door_data = ? WHERE property_id = ?', { json.encode(pd.door_data), tonumber(property.property_id) })
    TriggerClientEvent('ps-housing:client:updateProperty', -1, 'UpdateOtherDoors', property.property_id, doors)
end

---Adds a door that has been checked. Returns true, or false and why not.
function Property:AddOtherDoor(door)
    local doors, last = {}, 0
    for _, d in ipairs(self.propertyData.door_data.doors or {}) do
        doors[#doors + 1] = d
        last = math.max(last, d.id)
    end
    if #doors >= MOST then return false, ('%d other doors at most'):format(MOST) end
    door.id = last + 1
    doors[#doors + 1] = door
    save(self, doors)
    return true
end

function Property:DropOtherDoor(id)
    if not self:DoorOf(id) then return false, 'that door is gone' end
    if next(self.playersInside) then return false, 'someone is inside' end
    local doors = {}
    for _, d in ipairs(self.propertyData.door_data.doors) do
        if d.id ~= id then doors[#doors + 1] = d end
    end
    save(self, doors)
    return true
end

local function inTheWay(at, but)
    for _, veh in ipairs(GetAllVehicles()) do
        if veh ~= but and #(GetEntityCoords(veh) - at) < 3.5 then return true end
    end
    return false
end

local last = {}   -- player -> when they last drove through a door

RegisterNetEvent('dps_housing:drive', function(id, doorId, inward)
    local src = source
    local property = Property.Get(id)
    local door = property and property:DoorOf(doorId)
    local room = door and door.kind == 'garage' and DpsInteriorOf(door.room or property.propertyData.shell)
    if not room then return end
    local now = GetGameTimer()
    if last[src] and now - last[src] < 4000 then return end
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return end

    local street = vector3(door.x, door.y, door.z)
    local inside = room.at + vector3(door.inside.x, door.inside.y, door.inside.z)
    if #(GetEntityCoords(veh) - (inward and street or inside)) > NEAR then return end
    local function no(why) Framework[Config.Notify].Notify(src, why, 'error') end
    if inward then
        if not property:CheckForAccess(GetCitizenid(src)) then return no('You have no key to this garage.') end
    elseif not property.playersInside[tostring(src)] then
        return
    end
    if inTheWay(inward and inside or street, veh) then return no('Something is in the way on the other side.') end
    last[src] = now

    local net = NetworkGetNetworkIdFromEntity(veh)
    for _, p in ipairs(GetPlayers()) do
        p = tonumber(p)
        if GetVehiclePedIsIn(GetPlayerPed(p), false) == veh then
            local car = { net = net, driver = p == src }
            if inward then property:PlayerEnter(p, { door = doorId, car = car })
            else TriggerClientEvent('dps_housing:driveOut', p, property.property_id, doorId, car) end
        end
    end
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
