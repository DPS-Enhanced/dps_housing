-- Door cameras. An owner fits a camera item at the front door. The owner and key holders watch
-- the feed from the Home Cameras app on the phone.

local fitted = {}     -- [property id as text] = true
local watching = {}   -- [player] = the routing bucket to put them back in

local function notify(src, text, kind)
    Framework[Config.Notify].Notify(src, text, kind or 'info')
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_cameras (
        property_id VARCHAR(32) NOT NULL PRIMARY KEY,
        fitted_by VARCHAR(64) NOT NULL,
        fitted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    )]])
    local rows = MySQL.query.await('SELECT property_id FROM dps_housing_cameras') or {}
    for i = 1, #rows do fitted[tostring(rows[i].property_id)] = true end
    print(('[dps_housing] door cameras: %d fitted'):format(#rows))
end)

function DpsHasCamera(id)
    return fitted[tostring(id)] == true
end

---A home was deleted: its camera goes with it.
function DpsCameraRemoved(id)
    id = tostring(id)
    if not fitted[id] then return end
    fitted[id] = nil
    MySQL.query('DELETE FROM dps_housing_cameras WHERE property_id = ?', { id })
end

local function doorOf(property)
    local door = property.propertyData.door_data
    if type(door) ~= 'table' or not door.x then return nil end
    return door
end

RegisterNetEvent('dps_housing:cameras:fit', function(property_id)
    local src = source
    local id = tostring(property_id)
    local property = Property.Get(id)
    if not property then return end

    local citizenid = GetCitizenid(src)
    if property.propertyData.owner ~= citizenid then
        return notify(src, 'Only the owner can fit a camera here.', 'error')
    end
    if fitted[id] then return notify(src, 'This door already has a camera.', 'error') end

    local door = doorOf(property)
    if not door then return notify(src, 'This home has no door to fit a camera on.', 'error') end
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(door.x, door.y, door.z)) > 5.0 then return end

    local item = Config.DoorCameraItem
    if (exports.ox_inventory:Search(src, 'count', item) or 0) < 1 then
        return notify(src, 'You need a home camera to fit.', 'error')
    end
    if not exports.ox_inventory:RemoveItem(src, item, 1) then return end

    MySQL.insert.await('INSERT INTO dps_housing_cameras (property_id, fitted_by) VALUES (?, ?)', { id, citizenid })
    fitted[id] = true
    print(('[dps_housing] property %s: door camera fitted by %s'):format(id, tostring(citizenid)))
    notify(src, 'Camera fitted. Watch it from Home Cameras on your phone.', 'success')
end)

lib.callback.register('dps_housing:cameras:list', function(src)
    local citizenid = GetCitizenid(src)
    local out = {}
    for id, property in pairs(PropertiesTable) do
        if fitted[tostring(id)] and property:CheckForAccess(citizenid) then
            local data = property.propertyData
            out[#out + 1] = {
                id = tostring(id),
                street = data.street or data.apartment or ('Home ' .. tostring(id)),
                region = data.region or '',
                atDoor = next(property.playersDoorbell or {}) ~= nil,
            }
        end
    end
    table.sort(out, function(a, b) return a.street < b.street end)
    return out
end)

lib.callback.register('dps_housing:cameras:watch', function(src, property_id)
    local id = tostring(property_id)
    local property = Property.Get(id)
    if not property or not fitted[id] then return nil end
    if not property:CheckForAccess(GetCitizenid(src)) then return nil end

    local door = doorOf(property)
    if not door then return nil end

    -- The door is in the open world. Someone inside a shell is in the home's own bucket, so they
    -- are moved to the open world for the length of the look and put back after.
    if watching[src] == nil then watching[src] = GetPlayerRoutingBucket(src) end
    SetPlayerRoutingBucket(src, 0)

    print(('[dps_housing] property %s: %s watches the door camera'):format(id, tostring(GetCitizenid(src))))
    return {
        x = door.x, y = door.y, z = door.z, h = door.h or 0.0,
        street = property.propertyData.street or property.propertyData.apartment or ('Home ' .. id),
    }
end)

local function done(src)
    local bucket = watching[src]
    if bucket == nil then return end
    watching[src] = nil
    if GetPlayerPed(src) ~= 0 then SetPlayerRoutingBucket(src, bucket) end
end

RegisterNetEvent('dps_housing:cameras:stop', function() done(source) end)
AddEventHandler('playerDropped', function() watching[source] = nil end)
