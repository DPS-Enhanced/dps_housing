Property = {
    property_id = nil,
    propertyData = nil,
    playersInside = nil,   -- src
    playersInGarden = nil,   -- src
    playersDoorbell = nil, -- src

    raiding = false,
}
Property.__index = Property

function Property:new(propertyData)
    local self = setmetatable({}, Property)

    self.property_id = tostring(propertyData.property_id)
    self.propertyData = propertyData

    self.playersInside = {}
    self.playersInGarden = {}
    self.playersDoorbell = {}

    local stashName = ("property_%s"):format(propertyData.property_id)
    local stashConfig = Config.Shells[propertyData.shell].stash

    for k, v in ipairs(propertyData.furnitures) do
        if v.type == 'storage' then
            Framework[Config.Inventory].RegisterInventory(k == 1 and stashName or stashName..v.id, 'Property: ' ..  (propertyData.street or propertyData.apartment or 'Unknown') .. ' #'.. propertyData.property_id or propertyData.apartment or stashName, stashConfig)
        end
    end

    return self
end

---arrive: the door they came through when it is not the front door, { door, car }.
function Property:PlayerEnter(src, arrive)
    local _src = tostring(src)
    local isMlo = self.propertyData.shell == 'mlo'
    local isIpl = self.propertyData.apartment and Config.Apartments[self.propertyData.apartment].interior

    self.playersInside[_src] = true

    -- a room on the map is part of the street: its own weather, and the same people outside its windows
    local room = DpsInteriorOf(self.propertyData.shell)
    if not isMlo and not room then
        TriggerClientEvent('qb-weathersync:client:DisableSync', src)
    end
    print(src, self.property_id)
    TriggerClientEvent('ps-housing:client:enterProperty', src, self.property_id, isMlo, self.propertyData, arrive)

    if next(self.playersDoorbell) then
        TriggerClientEvent("ps-housing:client:updateDoorbellPool", src, self.property_id, self.playersDoorbell)
        if self.playersDoorbell[_src] then
            self.playersDoorbell[_src] = nil
        end
    end

    local citizenid = GetCitizenid(src)

    if self:CheckForAccess(citizenid) then
        local Player = QBCore.Functions.GetPlayer(src)
        local insideMeta = Player.PlayerData.metadata["inside"]

        insideMeta.property_id = self.property_id
        Player.Functions.SetMetaData("inside", insideMeta)
    end

    if (not isMlo or isIpl) and not room then
        local bucket = tonumber(self.property_id) -- because the property_id is a string
        QBCore.Functions.SetPlayerBucket(src, bucket)
    end
end

function Property:PlayerLeave(src)
    local _src = tostring(src)
    self.playersInside[_src] = nil

    if not DpsInteriorOf(self.propertyData.shell) then TriggerClientEvent('qb-weathersync:client:EnableSync', src) end

    local citizenid = GetCitizenid(src)

    -- Anyone marked as inside this home is cleared, access or not. An evicted tenant walking out
    -- has no access any more and was left marked as inside.
    local Player = QBCore.Functions.GetPlayer(src)
    local insideMeta = Player and Player.PlayerData.metadata["inside"]
    if insideMeta and (self:CheckForAccess(citizenid) or tostring(insideMeta.property_id) == tostring(self.property_id)) then
        insideMeta.property_id = nil
        Player.Functions.SetMetaData("inside", insideMeta)
    end

    QBCore.Functions.SetPlayerBucket(src, 0)
end

function Property:CheckForAccess(citizenid)
    if self.propertyData.owner == citizenid then return true end
    return lib.table.contains(self.propertyData.has_access, citizenid)
end

function Property:AddToDoorbellPoolTemp(src)
    local _src = tostring(src)

    local name = GetCharName(src)

    self.playersDoorbell[_src] = {
        src = src,
        name = name
    }

    for src, _ in pairs(self.playersInside) do
        local targetSrc = tonumber(src)

        Framework[Config.Notify].Notify(targetSrc, "Someone is at the door.", "info")
        TriggerClientEvent("ps-housing:client:updateDoorbellPool", targetSrc, self.property_id, self.playersDoorbell)
    end

    Framework[Config.Notify].Notify(src, "You rang the doorbell. Just wait...", "info")

    SetTimeout(10000, function()
        if self.playersDoorbell[_src] then
            self.playersDoorbell[_src] = nil
            Framework[Config.Notify].Notify(src, "No one answered the door.", "error")
        end

        for src, _ in pairs(self.playersInside) do
            local targetSrc = tonumber(src)

            TriggerClientEvent("ps-housing:client:updateDoorbellPool", targetSrc, self.property_id, self.playersDoorbell)
        end
    end)
end

function Property:RemoveFromDoorbellPool(src)
    local _src = tostring(src)

    if self.playersDoorbell[_src] then
        self.playersDoorbell[_src] = nil
    end

    for src, _ in pairs(self.playersInside) do
        local targetSrc = tonumber(src)

        TriggerClientEvent("ps-housing:client:updateDoorbellPool", targetSrc, self.property_id, self.playersDoorbell)
    end
end

function Property:StartRaid()
    self.raiding = true

    for src, _ in pairs(self.playersInside) do
        local targetSrc = tonumber(src)
        Framework[Config.Notify].Notify(targetSrc, "This Property is being Raided.", "error")
    end

    SetTimeout(Config.RaidTimer * 60000, function()
        self.raiding = false
    end)
end

function Property:UpdateFurnitures(furnitures, isGarden)
    local newfurnitures = {}

    for i = 1, #furnitures do
        newfurnitures[i] = {
            id = furnitures[i].id,
            label = furnitures[i].label,
            object = furnitures[i].object,
            position = furnitures[i].position,
            rotation = furnitures[i].rotation,
            type = furnitures[i].type
        }
    end

    self.propertyData.furnitures = newfurnitures

    MySQL.update("UPDATE properties SET furnitures = @furnitures WHERE property_id = @property_id", {
        ["@furnitures"] = json.encode(newfurnitures),
        ["@property_id"] = self.property_id
    })

    if isGarden then
        for src, _ in pairs(self.playersInGarden) do
            TriggerClientEvent("ps-housing:client:updateFurniture", tonumber(src), self.property_id, furnitures, true)
        end
        return
    end

    for src, _ in pairs(self.playersInside) do
        TriggerClientEvent("ps-housing:client:updateFurniture", tonumber(src), self.property_id, furnitures)
    end
end

function Property:UpdateDescription(data)
    local description = data.description
    local realtorSrc = data.realtorSrc

    if self.propertyData.description == description then return end

    self.propertyData.description = description

    MySQL.update("UPDATE properties SET description = @description WHERE property_id = @property_id", {
        ["@description"] = description,
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateDescription", self.property_id, description)

    Framework[Config.Logs].SendLog("**Changed Description** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Description of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:UpdatePrice(data)
    local price = data.price
    local realtorSrc = data.realtorSrc

    if self.propertyData.price == price then return end

    self.propertyData.price = price

    MySQL.update("UPDATE properties SET price = @price WHERE property_id = @property_id", {
        ["@price"] = price,
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdatePrice", self.property_id, price)

    Framework[Config.Logs].SendLog("**Changed Price** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Price of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:UpdateForSale(data)
    local forsale = data.forsale
    local realtorSrc = data.realtorSrc

    self.propertyData.for_sale = forsale

    MySQL.update("UPDATE properties SET for_sale = @for_sale WHERE property_id = @property_id", {
        ["@for_sale"] = forsale and 1 or 0,
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateForSale", self.property_id, forsale)

    Framework[Config.Logs].SendLog("**Changed For Sale** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed For Sale of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:UpdateShell(data)
    local shell = data.shell
    local realtorSrc = data.realtorSrc

    if self.propertyData.shell == shell then return end

    self.propertyData.shell = shell
    -- DPS: the entrance set for this home belongs to the old shell. The new one uses its own front door.
    local door = self.propertyData.door_data
    if type(door) == 'table' then door.inside = nil end

    MySQL.update("UPDATE properties SET shell = @shell, door_data = @door WHERE property_id = @property_id", {
        ["@shell"] = shell,
        ["@door"] = json.encode(door or {}),
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateShell", self.property_id, shell)

    Framework[Config.Logs].SendLog("**Changed Shell** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Shell of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:addMloDoorsAccess(citizenid)
    if self.propertyData.shell ~= 'mlo' then return end

    if DoorResource == 'ox' then
        local ox_doorlock = exports.ox_doorlock
        for i=1 , self.propertyData.door_data.count do
            local door = ox_doorlock:getDoorFromName(('ps_mloproperty%s_%s'):format(self.property_id, i))
            local data = door.characters or {}
            table.insert(data, citizenid)
            ox_doorlock:editDoor(door.id, {characters = data})
        end
    else
        local qb_doorlock = exports['qb-doorlock']
        for i=1 , self.propertyData.door_data.count do
            local id = ('ps_mloproperty%s_%s'):format(self.property_id, i)
            local door = qb_doorlock:getDoor(id)
            local data = door.authorizedCitizenIDs or {}
            data[citizenid] = true
            qb_doorlock:updateDoor(id, {authorizedCitizenIDs = data})
        end
    end
end

function Property:removeMloDoorsAccess(citizenid)
    if self.propertyData.shell ~= 'mlo' then return end

    if DoorResource == 'ox' then
        local ox_doorlock = exports.ox_doorlock
        for i = 1, self.propertyData.door_data.count do
            local door = ox_doorlock:getDoorFromName(('ps_mloproperty%s_%s'):format(self.property_id, i))
            local data = door.characters or {}
            for index, id in ipairs(data) do
                if id == citizenid then
                    table.remove(data, index)
                    break
                end
            end
            ox_doorlock:editDoor(door.id, {characters = data})
        end
    else
        local qb_doorlock = exports['qb-doorlock']
        for i = 1, self.propertyData.door_data.count do
            local id = ('ps_mloproperty%s_%s'):format(self.property_id, i)
            local door = qb_doorlock:getDoor(id)
            local data = door.authorizedCitizenIDs or {}
            data[citizenid] = nil
            qb_doorlock:updateDoor(id, {authorizedCitizenIDs = data})
        end
    end
end

function Property:UpdateOwner(data)
    local targetSrc = data.targetSrc
    local realtorSrc = data.realtorSrc

    if not realtorSrc then Debug("No Realtor Src found") return end
    if not targetSrc then Debug("No Target Src found") return end

    local previousOwner = self.propertyData.owner

    local targetPlayer  = QBCore.Functions.GetPlayer(tonumber(targetSrc))
    if not targetPlayer then return end

    local PlayerData = targetPlayer.PlayerData
    local bank = PlayerData.money.bank
    local citizenid = PlayerData.citizenid

    self:addMloDoorsAccess(citizenid)
    if self.propertyData.shell == 'mlo' and DoorResource == 'qb' then
        Framework[Config.Notify].Notify(targetSrc, "Go far away and come back for the door to update and open/close.", "error")
    end

    if self.propertyData.owner == citizenid then
        Framework[Config.Notify].Notify(targetSrc, "You already own this property", "error")
        Framework[Config.Notify].Notify(realtorSrc, "Client already owns this property", "error")
        return
    end

    --add callback 
    local targetAllow = lib.callback.await("ps-housing:cb:confirmPurchase", targetSrc, self.propertyData.price, self.propertyData.street, self.propertyData.property_id)

    if targetAllow ~= "confirm" then
        Framework[Config.Notify].Notify(targetSrc, "You did not confirm the purchase", "info")
        Framework[Config.Notify].Notify(realtorSrc, "Client did not confirm the purchase", "error")
        return
    end

    if bank < self.propertyData.price then
                Framework[Config.Notify].Notify(targetSrc, "You do not have enough money in your bank account", "error")
            Framework[Config.Notify].Notify(realtorSrc, "Client does not have enough money in their bank account", "error")
        return
    end

    targetPlayer.Functions.RemoveMoney('bank', self.propertyData.price, "Bought Property: " .. self.propertyData.street .. " " .. self.property_id)

    local prevPlayer = QBCore.Functions.GetPlayerByCitizenId(previousOwner)
    local realtor = QBCore.Functions.GetPlayer(tonumber(realtorSrc))
    local realtorGradeLevel = realtor.PlayerData.job.grade.level

    local commission = math.floor(self.propertyData.price * Config.Commissions[realtorGradeLevel])

    local totalAfterCommission = self.propertyData.price - commission

    if Config.QBManagement then
        exports['qb-banking']:AddMoney(realtor.PlayerData.job.name, totalAfterCommission)
    else
        if prevPlayer ~= nil then
            Framework[Config.Notify].Notify(prevPlayer.PlayerData.source, "Sold Property: " .. self.propertyData.street .. " " .. self.property_id, "success")
            prevPlayer.Functions.AddMoney('bank', totalAfterCommission, "Sold Property: " .. self.propertyData.street .. " " .. self.property_id)
        elseif previousOwner then
            MySQL.Async.execute('UPDATE `players` SET `bank` = `bank` + @price WHERE `citizenid` = @citizenid', {
                ['@citizenid'] = previousOwner,
                ['@price'] = totalAfterCommission
            })
        end
    end
    
    realtor.Functions.AddMoney('bank', commission, "Commission from Property: " .. self.propertyData.street .. " " .. self.property_id)

    self.propertyData.owner = citizenid

    MySQL.update("UPDATE properties SET owner_citizenid = @owner_citizenid, for_sale = @for_sale WHERE property_id = @property_id", {
        ["@owner_citizenid"] = citizenid,
        ["@for_sale"] = 0,
        ["@property_id"] = self.property_id
    })

    self.propertyData.furnitures = {} -- to be fetched on enter

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateOwner", self.property_id, citizenid)
    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateForSale", self.property_id, 0)
    
    Framework[Config.Logs].SendLog("**House Bought** by: **"..PlayerData.charinfo.firstname.." "..PlayerData.charinfo.lastname.."** for $"..self.propertyData.price.." from **"..realtor.PlayerData.charinfo.firstname.." "..realtor.PlayerData.charinfo.lastname.."** !")

    Framework[Config.Notify].Notify(targetSrc, "You have bought the property for $"..self.propertyData.price, "success")
    Framework[Config.Notify].Notify(realtorSrc, "Client has bought the property for $"..self.propertyData.price, "success")
end

function Property:UpdateImgs(data)
    local imgs = data.imgs
    local realtorSrc = data.realtorSrc

    self.propertyData.imgs = imgs

    MySQL.update("UPDATE properties SET extra_imgs = @extra_imgs WHERE property_id = @property_id", {
        ["@extra_imgs"] = json.encode(imgs),
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateImgs", self.property_id, imgs)

    Framework[Config.Logs].SendLog("**Changed Images** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Imgs of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end


function Property:UpdateDoor(data)
    local door = data.door

    if not door then return end
    local realtorSrc = data.realtorSrc

    local newDoor = {
        x = math.floor(door.x * 10000) / 10000,
        y = math.floor(door.y * 10000) / 10000,
        z = math.floor(door.z * 10000) / 10000,
        h = math.floor(door.h * 10000) / 10000,
        length = door.length or 1.5,
        width = door.width or 2.2,
        locked = door.locked or false,
        box = door.box,   -- DPS: where people point to use the door
        -- DPS: the entrance inside stays where it was set when the door outside moves
        inside = type(self.propertyData.door_data) == 'table' and self.propertyData.door_data.inside or nil,
        doors = type(self.propertyData.door_data) == 'table' and self.propertyData.door_data.doors or nil,
    }

    self.propertyData.door_data = newDoor

    self.propertyData.street = data.street
    self.propertyData.region = data.region


    MySQL.update("UPDATE properties SET door_data = @door, street = @street, region = @region WHERE property_id = @property_id", {
        ["@door"] = json.encode(newDoor),
        ["@property_id"] = self.property_id,
        ["@street"] = data.street,
        ["@region"] = data.region
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateDoor", self.property_id, newDoor, data.street, data.region)

    Framework[Config.Logs].SendLog("**Changed Door** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Door of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:UpdateHas_access(data)
    local has_access = data or {}

    self.propertyData.has_access = has_access

    MySQL.update("UPDATE properties SET has_access = @has_access WHERE property_id = @property_id", {
        ["@has_access"] = json.encode(has_access), --Array of cids
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateHas_access", self.property_id, has_access)

    Debug("Changed Has Access of property with id: " .. self.property_id)
end

function Property:UpdateGarage(data)
    local garage = data.garage
    local realtorSrc = data.realtorSrc

    local newData = {}

    if garage then
        newData = {
            x = math.floor(garage.x * 10000) / 10000,
            y = math.floor(garage.y * 10000) / 10000,
            z = math.floor(garage.z * 10000) / 10000,
            h = math.floor(garage.h * 10000) / 10000,
            length = garage.length or 3.0,
            width = garage.width or 5.0,
        }
    end

    self.propertyData.garage_data = newData

    MySQL.update("UPDATE properties SET garage_data = @garageCoords WHERE property_id = @property_id", {
        ["@garageCoords"] = json.encode(newData),
        ["@property_id"] = self.property_id
    })
    
    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateGarage", self.property_id, newData)

    Framework[Config.Logs].SendLog("**Changed Garage** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Garage of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

---The garden of a shell home: the yard inside its property lines. No zone takes the garden away.
function Property:UpdateZone(data)
    local zone = data.zone or {}
    local realtorSrc = data.realtorSrc

    self.propertyData.zone_data = zone

    MySQL.update("UPDATE properties SET zone_data = @zone WHERE property_id = @property_id", {
        ["@zone"] = json.encode(zone),
        ["@property_id"] = self.property_id
    })

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateZone", self.property_id, zone)

    Framework[Config.Logs].SendLog("**Changed Garden** of property with id: " .. self.property_id .. " by: " .. GetPlayerName(realtorSrc))

    Debug("Changed Garden of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:UpdateApartment(data)
    local apartment = data.apartment
    local realtorSrc = data.realtorSrc
    local targetSrc = data.targetSrc

    self.propertyData.apartment = apartment

    MySQL.update("UPDATE properties SET apartment = @apartment WHERE property_id = @property_id", {
        ["@apartment"] = apartment,
        ["@property_id"] = self.property_id
    })

    Framework[Config.Notify].Notify(realtorSrc, "Changed Apartment of property with id: " .. self.property_id .." to ".. apartment, "success")

    Framework[Config.Notify].Notify(targetSrc, "Changed Apartment to " .. apartment, "success")

    Framework[Config.Logs].SendLog("**Changed Apartment** with id: " .. self.property_id .. " by: **" .. GetPlayerName(realtorSrc) .. "** for **" .. GetPlayerName(targetSrc) .."**")

    TriggerClientEvent("ps-housing:client:updateProperty", -1, "UpdateApartment", self.property_id, apartment)

    Debug("Changed Apartment of property with id: " .. self.property_id, "by: " .. GetPlayerName(realtorSrc))
end

function Property:DeleteProperty(data)
    local realtorSrc = data.realtorSrc
    local propertyid = self.property_id
    local realtorName = GetPlayerName(realtorSrc)

    MySQL.Async.execute("DELETE FROM properties WHERE property_id = @property_id", {
        ["@property_id"] = propertyid
    }, function (rowsChanged)
        if rowsChanged > 0 then
            Debug("Deleted property with id: " .. propertyid, "by: " .. realtorName)
        end
    end)

    TriggerClientEvent("ps-housing:client:removeProperty", -1, propertyid)
    -- DPS: the property's doors are removed here, once, on the server (server-only event in ox_doorlock)
    if GetResourceState('ox_doorlock') == 'started' then
        TriggerEvent('ox_doorlock:removeByPrefix', ('ps_mloproperty%s_'):format(propertyid))
    end

    Framework[Config.Notify].Notify(realtorSrc, "Property with id: " .. propertyid .." has been removed.", "info")

    Framework[Config.Logs].SendLog("**Property Deleted** with id: " .. propertyid .. " by: " .. realtorName)

    PropertiesTable[propertyid] = nil
    DpsLots.leave(propertyid, realtorSrc)
    DpsPlanGone(propertyid)
    self = nil

    Debug("Deleted property with id: " .. propertyid, "by: " .. realtorName)
end

function Property.Get(property_id)
    return PropertiesTable[tostring(property_id)]
end

RegisterNetEvent('ps-housing:server:enterGarden', function (property_id)
    local src = source
    local property = Property.Get(property_id)

    if not property then
        Debug("Properties returned", json.encode(PropertiesTable, {indent = true}))
        return
    end

    property.playersInGarden[tostring(src)] = true
end)

RegisterNetEvent('ps-housing:server:enterProperty', function (property_id, spawn, isanmlo, doorId)
    local src = source
    Debug("Player is trying to enter property", property_id)

    local property = Property.Get(property_id)
    if not property then
        Debug("Properties returned", json.encode(PropertiesTable, {indent = true}))
        return
    end

    local citizenid = GetCitizenid(src)
    local arrive = doorId and property:DoorOf(doorId) and { door = doorId } or nil

    if property:CheckForAccess(citizenid) and not isanmlo then
        Debug("Player has access to property")
        if spawn == 'spawn' then
            TriggerClientEvent("ps-housing:client:enterProperty", src, property_id, spawn)
        else
            property:PlayerEnter(src, arrive)
        end
        Debug("Player entered property")
        return
    end

    if isanmlo then
        property:PlayerEnter(src)
        return
    end

    -- A home that is for sale and has no owner is open to view.
    local forSale = property.propertyData.for_sale
    if not property.propertyData.owner and (forSale == true or forSale == 1) then
        print(('[dps_housing] property %s: %s walks in to view it (for sale)'):format(tostring(property_id), tostring(citizenid)))
        property:PlayerEnter(src, arrive)
        return
    end

    -- Anyone else rings, and comes in only when someone inside lets them in.
    if not next(property.playersInside) then
        Framework[Config.Notify].Notify(src, "No one answers.", "error")
        return
    end

    local ringDoorbellConfirmation = lib.callback.await('ps-housing:cb:ringDoorbell', src)
    if ringDoorbellConfirmation == "confirm" then
        print(('[dps_housing] property %s: %s rings the doorbell'):format(tostring(property_id), tostring(citizenid)))
        property:AddToDoorbellPoolTemp(src)
    end
end)

RegisterNetEvent("ps-housing:server:showcaseProperty", function(property_id)
    local src = source

    local property = Property.Get(property_id)

    if not property then 
        Debug("Properties returned", json.encode(PropertiesTable, {indent = true}))
        return 
    end


    local PlayerData = GetPlayerData(src)
    local job = PlayerData.job

    if job and job.type == 'realestate' and job.onduty then
        local showcase = lib.callback.await('ps-housing:cb:showcase', src)
        if showcase == "confirm" then
            property:PlayerEnter(src)
            return
        end
    end
end)

RegisterNetEvent('ps-housing:server:raidProperty', function(property_id)
    local src = source
    Debug("Player is trying to raid property", property_id)

    local property = Property.Get(property_id)

    if not property then 
        Debug("Properties returned", json.encode(PropertiesTable, {indent = true}))
        return 
    end

    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end
    local PlayerData = Player.PlayerData
    local job = PlayerData.job
    local jobName = job.name
    local gradeAllowed = tonumber(job.grade.level) >= Config.MinGradeToRaid
    local onDuty = job.onduty
    local raidItem = Config.RaidItem

    -- Check if the police officer has the "stormram" item
    local hasStormRam = (Config.Inventory == "ox" and exports.ox_inventory:Search(src, "count", raidItem) > 0) or Player.Functions.GetItemByName(raidItem)

    local isAllowedToRaid = PoliceJobs[jobName] and onDuty and gradeAllowed

    -- A raid needs an active MDT warrant on the owner or a key holder of the home.
    local warrantRef
    if isAllowedToRaid and Config.RaidNeedsWarrant and GetResourceState('sd-phone') == 'started' then
        local who = {}
        if property.propertyData.owner then who[#who + 1] = property.propertyData.owner end
        for _, cid in ipairs(property.propertyData.has_access or {}) do who[#who + 1] = cid end

        if #who > 0 then
            local marks = ('?,'):rep(#who):sub(1, -2)
            who[#who + 1] = os.time()
            warrantRef = MySQL.scalar.await(
                ('SELECT ref FROM phone_mdt_warrants WHERE citizenid IN (%s) AND expiry > ? ORDER BY issued_at DESC LIMIT 1'):format(marks),
                who)
        end

        if not warrantRef then
            print(('[dps_housing] property %s: raid refused, no active warrant (officer %s)'):format(tostring(property_id), tostring(PlayerData.citizenid)))
            Framework[Config.Notify].Notify(src, "No active warrant on this home's owner or key holders.", "error")
            return
        end
    end

    if isAllowedToRaid then
        if hasStormRam then
            if not property.raiding then
                local confirmRaid = lib.callback.await('ps-housing:cb:confirmRaid', src, (property.propertyData.street or property.propertyData.apartment) .. " " .. property.property_id, property_id)
                if confirmRaid == "confirm" then
                    property:StartRaid(src)
                    property:PlayerEnter(src)
                    Framework.ox.SendLog(('raided property %s (%s)'):format(property_id, property.propertyData.street or property.propertyData.apartment or '?'),
                        'house.raid', src, { property_id = property_id, job = jobName, warrant = warrantRef })
                    print(('[dps_housing] property %s: raided by %s on warrant %s'):format(tostring(property_id), tostring(PlayerData.citizenid), tostring(warrantRef)))
                    Framework[Config.Notify].Notify(src, "Raid started", "success")

                    if Config.ConsumeRaidItem then
                        -- Remove the "stormram" item from the officer's inventory
                        if Config.Inventory == 'ox' then
                            exports.ox_inventory:RemoveItem(src, raidItem, 1)
                        else
                            if lib.checkDependency('qb-inventory', '2.0.0') then
                                TriggerClientEvent("qb-inventory:client:ItemBox", src, QBCore.Shared.Items[raidItem], "remove")
                                exports['qb-inventory']:RemoveItem(source, raidItem, 1)
                            else
                                TriggerClientEvent("inventory:client:ItemBox", src, QBCore.Shared.Items[raidItem], "remove")
                                TriggerEvent("inventory:server:RemoveItem", src, raidItem, 1)
                            end
                        end
                    end

                    if property.propertyData.shell == 'mlo' then
                        if DoorResource == 'ox' then
                            local ox_doorlock = exports.ox_doorlock
                            for i=1 , property.propertyData.door_data.count do
                                local door = ox_doorlock:getDoorFromName(('ps_mloproperty%s_%s'):format(property.property_id, i))
                                ox_doorlock:setDoorState(door.id, 0)
                            end
                        else
                            for i=1 , property.propertyData.door_data.count do
                                local id = ('ps_mloproperty%s_%s'):format(property.property_id, i)
                                TriggerEvent('qb-doorlock:server:updateState', id, false, false, false, false, true, true, src)
                            end
                        end
                    end
                end
            else
                Framework[Config.Notify].Notify(src, "Raid in progress", "success")
                property:PlayerEnter(src)
            end
        else
            Framework[Config.Notify].Notify(src, "You need a stormram to perform a raid", "error")
        end
    else
        if not PoliceJobs[jobName] then
            Framework[Config.Notify].Notify(src, "Only police officers are permitted to perform raids", "error")
        elseif not onDuty then
            Framework[Config.Notify].Notify(src, "You must be onduty before performing a raid", "error")
        elseif not gradeAllowed then
            Framework[Config.Notify].Notify(src, "You must be a higher rank before performing a raid", "error")
        end
    end
end)



lib.callback.register('ps-housing:cb:getFurnitures', function(_, property_id)
    local property = Property.Get(property_id)
    if not property then return end
    return property.propertyData.furnitures or {}
end)


lib.callback.register('ps-housing:cb:getPlayersInProperty', function(source, property_id)

    local property = Property.Get(property_id)
    if not property then return end

    local players = {}

    for src, _ in pairs(property.playersInside) do
        local targetSrc = tonumber(src)
        if targetSrc ~= source then
            local name = GetCharName(targetSrc)

            players[#players + 1] = {
                src = targetSrc,
                name = name
            }
        end
    end

    return players or {}
end)

RegisterNetEvent('ps-housing:server:leaveProperty', function (property_id)
    local src = source
    local property = Property.Get(property_id)

    if not property then return end

    property:PlayerLeave(src)
end)

-- When player presses doorbell, owner can let them in and this is what is triggered
RegisterNetEvent("ps-housing:server:doorbellAnswer", function (data) 
    local src = source
    local targetSrc = data.targetSrc

    local property = Property.Get(data.property_id)
    if not property then return end
    
    if not property.playersInside[tostring(src)] then return end
    if not property.playersDoorbell[tostring(targetSrc)] then return end
    print(('[dps_housing] property %s: %s lets in %s'):format(tostring(data.property_id), tostring(src), tostring(targetSrc)))
    property:RemoveFromDoorbellPool(targetSrc)

    property:PlayerEnter(targetSrc)

    -- The door stays open for a moment: anyone standing at it can slip in behind the guest.
    local key = ('dps_housing:doorOpen:%s'):format(tostring(data.property_id))
    property.doorOpenTurn = (property.doorOpenTurn or 0) + 1
    local turn = property.doorOpenTurn
    GlobalState[key] = true
    SetTimeout((Config.DoorHeldOpen or 6) * 1000, function()
        if property.doorOpenTurn == turn then GlobalState[key] = false end
    end)
end)

RegisterNetEvent('dps_housing:server:slipIn', function(property_id)
    local src = source
    local property = Property.Get(property_id)
    if not property then return end
    if not GlobalState[('dps_housing:doorOpen:%s'):format(tostring(property_id))] then return end

    local door = property.propertyData.door_data
    if not door or not door.x then return end
    local at = GetEntityCoords(GetPlayerPed(src))
    if #(at - vector3(door.x, door.y, door.z)) > 5.0 then return end

    print(('[dps_housing] property %s: %s slips in behind a guest'):format(tostring(property_id), tostring(GetCitizenid(src))))
    property:PlayerEnter(src)
end)

--@@ NEED TO REDO THIS DOG SHIT
-- I think its not bad anymore but if u got a better idea lmk
RegisterNetEvent("ps-housing:server:buyFurniture", function(property_id, items, price, isGarden)
    local src = source

    local citizenid = GetCitizenid(src)
    local PlayerData = GetPlayerData(src)
    local Player = GetPlayer(src)

    local property = Property.Get(property_id)
    if not property then return end

    if not property:CheckForAccess(citizenid) then return end

    price = tonumber(price)

    if price > PlayerData.money.bank and price > PlayerData.money.cash then
        Framework[Config.Notify].Notify(src, "You do not have enough money!", "error")
        return
    end

    if price <= PlayerData.money.cash then
        Player.Functions.RemoveMoney('cash', price, "Bought furniture")
    else
        Player.Functions.RemoveMoney('bank', price, "Bought furniture")
    end

    local propertyData = property.propertyData
    local numFurnitures = #propertyData.furnitures
    local firstStorage = true

    for _,v in ipairs(propertyData.furnitures) do
        if v.type == 'storage' then
            firstStorage = false
            break
        end
    end

    for i = 1, #items do
        local item = items[i]
        if item.type == 'storage' then
            local stashName = ("property_%s"):format(propertyData.property_id)
            local stashConfig = Config.Shells[propertyData.shell].stash
            if not propertyData.apartment then
                Framework[Config.Inventory].RegisterInventory(firstStorage and stashName or stashName .. item.id, 'Property: ' .. propertyData.street .. '#' .. propertyData.property_id, stashConfig)
            else 
               Framework[Config.Inventory].RegisterInventory(firstStorage and stashName or stashName .. item.id, 'Property: ' .. propertyData.apartment .. '#' .. propertyData.property_id, stashConfig)
            end
        end
        numFurnitures = numFurnitures + 1
        propertyData.furnitures[numFurnitures] = item
    end

    property:UpdateFurnitures(propertyData.furnitures, isGarden)

    Framework[Config.Notify].Notify(src, "You bought furniture for $" .. price, "success")

    local bought = {}
    for i = 1, #items do bought[i] = items[i].object end
    Framework.ox.SendLog(('bought %d furniture for $%s in property %s'):format(#items, price, property_id),
        'house.furniture.bought', src, { property_id = property_id, price = price, objects = bought })

    Debug("Player bought furniture for $" .. price, "by: " .. GetPlayerName(src))
end)

RegisterNetEvent("ps-housing:server:openQBInv", function(data)
    local src = source
    local stashId, stashData, propertyId in data

    local property = Property.Get(propertyId)
    if not property then return end

    local citizenid = GetCitizenid(src)
    if not property:CheckForAccess(citizenid) then return end

    exports['qb-inventory']:OpenInventory(src, stashId, stashData)
end)

RegisterNetEvent("ps-housing:server:removeFurniture", function(property_id, itemid)
    local src = source
    
    local property = Property.Get(property_id)
    if not property then return end
    
    local citizenid = GetCitizenid(src)
    if not property:CheckForAccess(citizenid) then return end

    local currentFurnitures = property.propertyData.furnitures

    for k, v in ipairs(currentFurnitures) do
        if v.id == itemid then
            table.remove(currentFurnitures, k)
            Framework.ox.SendLog(('removed furniture %s (%s) from property %s'):format(v.label or '?', v.object or '?', property_id),
                'house.furniture.removed', src, { property_id = property_id, object = v.object })
            break
        end
    end

    property:UpdateFurnitures(currentFurnitures)
end)

-- @@ VERY BAD 
-- I think its not bad anymore but if u got a better idea lmk
RegisterNetEvent("ps-housing:server:updateFurniture", function(property_id, item)
    local src = source

    local property = Property.Get(property_id)
    if not property then return end

    local citizenid = GetCitizenid(src)
    if not property:CheckForAccess(citizenid) then return end

    local currentFurnitures = property.propertyData.furnitures

    for k, v in ipairs(currentFurnitures) do
        if v.id == item.id then
            currentFurnitures[k] = item
            Debug("Updated furniture", json.encode(item))
            break
        end
    end

    property:UpdateFurnitures(currentFurnitures)
end)

RegisterNetEvent("ps-housing:server:addAccess", function(property_id, srcToAdd)
    local src = source

    local citizenid = GetCitizenid(src)
    local property = Property.Get(property_id)
    if not property then return end

    if property.propertyData.owner ~= citizenid then
        Framework[Config.Notify].Notify(src, "You are not the owner of this property!", "error")
        return
    end

    -- a key is handed over in person: the other player is inside the home, or stands by the owner
    srcToAdd = tonumber(srcToAdd)
    local targetPed = srcToAdd and srcToAdd ~= src and GetPlayerPed(srcToAdd)
    if not targetPed or targetPed == 0 then return end
    if not property.playersInside[tostring(srcToAdd)] and #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(targetPed)) > 5.0 then
        Framework[Config.Notify].Notify(src, "They are not near you", "error")
        return
    end

    local has_access = property.propertyData.has_access

    local targetCitizenid = GetCitizenid(srcToAdd)
    local targetPlayer = GetPlayerData(srcToAdd)

    if not property:CheckForAccess(targetCitizenid) then
        has_access[#has_access+1] = targetCitizenid
        property:addMloDoorsAccess(targetCitizenid)
        property:UpdateHas_access(has_access)

        Framework.ox.SendLog(('gave keys of property %s to %s %s (%s)'):format(property_id, targetPlayer.charinfo.firstname, targetPlayer.charinfo.lastname, targetCitizenid),
            'house.keys.given', src, { property_id = property_id, to = targetCitizenid })
        Framework[Config.Notify].Notify(src, "You added access to " .. targetPlayer.charinfo.firstname .. " " .. targetPlayer.charinfo.lastname, "success")
        Framework[Config.Notify].Notify(srcToAdd, "You got access to this property!", "success")
    else
        Framework[Config.Notify].Notify(src, "This person already has access to this property!", "error")
    end
end)


RegisterNetEvent("ps-housing:server:qbxRegisterHouse", function(property_id)
    local property = Property.Get(property_id)
    if not property then return end

    local propertyData = property.propertyData
    local label = propertyData.street .. property.property_id .. " Garage"
    local garageData = propertyData.garage_data
    local coords = vec4(garageData.x, garageData.y, garageData.z, garageData.h)

    exports.qbx_garages:RegisterGarage('housegarage-'..property_id, {
        label = label,
        vehicleType = 'car',
        groups = propertyData.owner,
        accessPoints = {
            {
                coords = coords,
                spawn = coords,
            }
        },
    })
end)

RegisterNetEvent("ps-housing:server:removeAccess", function(property_id, citizenidToRemove)
    local src = source

    local citizenid = GetCitizenid(src)
    local property = Property.Get(property_id)
    if not property then return end

    if property.propertyData.owner ~= citizenid then
        Framework[Config.Notify].Notify(src, "You are not the owner of this property!", "error")
        return
    end

    local has_access = property.propertyData.has_access

    if lib.table.contains(has_access, citizenidToRemove) then
        for i = 1, #has_access do
            if has_access[i] == citizenidToRemove then
                table.remove(has_access, i)
                break
            end
        end 

        property:removeMloDoorsAccess(citizenidToRemove)
        property:UpdateHas_access(has_access)

        local playerToAdd = QBCore.Functions.GetPlayerByCitizenId(citizenidToRemove) or QBCore.Functions.GetOfflinePlayerByCitizenId(citizenidToRemove)
        local removePlayerData = playerToAdd.PlayerData
        local srcToRemove = removePlayerData.source

        Framework.ox.SendLog(('took keys of property %s from %s %s (%s)'):format(property_id, removePlayerData.charinfo.firstname, removePlayerData.charinfo.lastname, citizenidToRemove),
            'house.keys.taken', src, { property_id = property_id, from = citizenidToRemove })
        Framework[Config.Notify].Notify(src, "You removed access from " .. removePlayerData.charinfo.firstname .. " " .. removePlayerData.charinfo.lastname, "success")

        if srcToRemove then
            Framework[Config.Notify].Notify(srcToRemove, "You lost access to " .. (property.propertyData.street or property.propertyData.apartment) .. " " .. property.property_id, "error")
        end
    else
        Framework[Config.Notify].Notify(src, "This person does not have access to this property!", "error")
    end
end)

lib.callback.register("ps-housing:cb:getPlayersWithAccess", function (source, property_id)
    local src = source
    local citizenidSrc = GetCitizenid(src)
    local property = Property.Get(property_id)
    
    if not property then return end
    if property.propertyData.owner ~= citizenidSrc then return end

    local withAccess = {}
    local has_access = property.propertyData.has_access

    for i = 1, #has_access do
        local citizenid = has_access[i]
        local Player = QBCore.Functions.GetPlayerByCitizenId(citizenid) or QBCore.Functions.GetOfflinePlayerByCitizenId(citizenid)
        if Player then
            withAccess[#withAccess + 1] = {
                citizenid = citizenid,
                name = Player.PlayerData.charinfo.firstname .. " " .. Player.PlayerData.charinfo.lastname
            }
        end
    end

    return withAccess
end)

lib.callback.register('ps-housing:cb:getPropertyInfo', function (source, property_id)
    local src = source
    local property = Property.Get(property_id)

    if not property then return end

    
    -- DPS: only an agent on duty is told who owns a home. This used to turn away an agent off
    -- duty and answer everyone else.
    local PlayerData = GetPlayerData(src)
    local job = PlayerData.job

    if not (job and job.type == 'realestate' and job.onduty) then return end

    local data = {}

    local ownerPlayer, ownerName

    local ownerCid = property.propertyData.owner
    if ownerCid then
        ownerPlayer = QBCore.Functions.GetPlayerByCitizenId(ownerCid) or QBCore.Functions.GetOfflinePlayerByCitizenId(ownerCid)
        ownerName = ownerPlayer.PlayerData.charinfo.firstname .. " " .. ownerPlayer.PlayerData.charinfo.lastname
    else
        ownerName = "No Owner"
    end

    data.owner = ownerName
    data.street = property.propertyData.street
    data.region = property.propertyData.region
    data.description = property.propertyData.description
    data.for_sale = property.propertyData.for_sale
    data.price = property.propertyData.price
    data.shell = property.propertyData.shell
    data.property_id = property.property_id

    return data
end)

RegisterNetEvent('ps-housing:server:resetMetaData', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    local insideMeta = Player.PlayerData.metadata["inside"]

    insideMeta.property_id = nil
    Player.Functions.SetMetaData("inside", insideMeta)
end)
