Framework = {}

PoliceJobs = {}

-- Convert config table to usable keys
for i = 1, #Config.PoliceJobNames do
    PoliceJobs[Config.PoliceJobNames[i]] = true
end

if IsDuplicityVersion() then
    Framework.ox = {}
    Framework.qb = {}

    function Framework.ox.Notify(src, message, type)
        type = type == "inform" and "info" or type
        TriggerClientEvent("ox_lib:notify", src, {title="Property", description=message, type=type})
    end

    function Framework.qb.Notify(src, message, type)
        type = type == "info" and "primary" or type
        TriggerClientEvent('QBCore:Notify', src, message, type)
    end

    function Framework.ox.RegisterInventory(stash, label, stashConfig)
        exports.ox_inventory:RegisterStash(stash, label, stashConfig.slots, stashConfig.maxweight, nil)
    end

    function Framework.qb.RegisterInventory(stash, label, stashConfig)
        -- Used for ox_inventory compat
    end

    function Framework.qb.SendLog(message)
        if Config.EnableLogs then
            TriggerEvent('qb-log:server:CreateLog', 'pshousing', 'Housing System', 'blue', message)
        end
    end
    
    -- DPS: every housing action goes to the console (setr dps:log 1) and the shared DPS log
    ---Writes to the DPS record (dps_core, searched with /dpslogs).
    ---@param message string
    ---@param event? string e.g. 'house.bought' (default 'housing')
    ---@param src? number the player it is about
    ---@param data? table extra facts
    function Framework.ox.SendLog(message, event, src, data)
        if not Config.EnableLogs then return end
        if GetResourceState('dps_core') == 'started' then
            exports.dps_core:Record(event or 'housing', src, message, data)
        elseif GetConvarInt('dps:log', 0) == 1 then
            print(('[dps_housing] %s'):format(message))
        end
    end

    return
end

local function hasApartment(apts)
    for propertyId, _  in pairs(apts) do
        local property = PropertiesTable[propertyId]
        if property.owner then
            return true
        end
    end

    return false
end

Framework.qb = {
    Notify = function(message, type)
        type = type == "info" and "primary" or type
        TriggerEvent('QBCore:Notify', message, type)
    end,

    AddEntrance = function(coords, size, heading, propertyId, enter, raid, showcase, showData, targetName)
        local property_id = propertyId
        exports["qb-target"]:AddBoxZone(
            targetName,
            vector3(coords.x, coords.y, coords.z),
            size.x,
            size.y,
            {
                name = targetName,
                heading = heading,
                debugPoly = Config.DebugMode,
                minZ = coords.z - 1.5,
                maxZ = coords.z + 2.0,
            },
            {
                options = {
                    {
                        label = "Enter Property",
                        icon = "fas fa-door-open",
                        action = enter,
                        canInteract = function()
                            local property = Property.Get(property_id)
                            return property.has_access or property.owner
                        end,
                    },
                    {
                        label = "Showcase Property",
                        icon = "fas fa-eye",
                        action = showcase,
                        canInteract = function()
                            -- DPS: an agent is any job of type 'realestate', on duty. The same rule as
                            -- CanMakeProperty on the server.
                            local job = PlayerData.job
                            return job and job.type == 'realestate' and job.onduty
                        end,
                    },
                    {
                        label = "Property Info",
                        icon = "fas fa-circle-info",
                        action = showData,
                        canInteract = function()
                            -- DPS: an agent is any job of type 'realestate', on duty. The same rule as
                            -- CanMakeProperty on the server.
                            local job = PlayerData.job
                            return job and job.type == 'realestate' and job.onduty
                        end,
                    },
                    {
                        label = "Ring Doorbell",
                        icon = "fas fa-bell",
                        action = enter,
                        canInteract = function()
                            local property = Property.Get(property_id)
                            return not property.has_access and not property.owner
                        end,
                    },
                    {
                        label = "Raid Property",
                        icon = "fas fa-building-shield",
                        action = raid,
                        canInteract = function()
                            local job = PlayerData.job
                            local jobName = job.name
                            local gradeAllowed = tonumber(job.grade.level) >= Config.MinGradeToRaid
                            local onDuty = job.onduty

                            return PoliceJobs[jobName] and gradeAllowed and onDuty
                        end,
                    },
                },
            }
        )

        return targetName
    end,

    AddApartmentEntrance = function(coords, size, heading, apartment, enter, seeAll, seeAllToRaid, targetName)
        exports['qb-target']:AddBoxZone(targetName, vector3(coords.x, coords.y, coords.z), size.x, size.y, {
            name = targetName,
            heading = heading,
            debugPoly = Config.DebugMode,
            minZ = coords.z - 1.0,
            maxZ = coords.z + 2.0,
        }, {
            options = {
                {
                    label = "Enter Apartment",
                    action = enter,
                    icon = "fas fa-door-open",
                    canInteract = function()
                        local apartments = ApartmentsTable[apartment].apartments
                        return hasApartment(apartments)
                    end,
                },
                {
                    label = "See all apartments",
                    icon = "fas fa-circle-info",
                    action = seeAll,
                },
                {
                    label = "Raid Apartment",
                    action = seeAllToRaid,
                    icon = "fas fa-building-shield",
                    canInteract = function()
                        local job = PlayerData.job
                        local jobName = job.name
                        local gradeAllowed = tonumber(job.grade.level) >= Config.MinGradeToRaid
                        local onDuty = job.onduty

                        return PoliceJobs[jobName] and gradeAllowed and onDuty
                    end,
                },
            }
        })
    end,

    AddDoorZoneInside = function(coords, size, heading, leave, checkDoor)
        exports["qb-target"]:AddBoxZone(
            "shellExit",
            vector3(coords.x, coords.y, coords.z),
            size.x,
            size.y,
            {
                name = "shellExit",
                heading = heading,
                debugPoly = Config.DebugMode,
                minZ = coords.z - 2.0,
                maxZ = coords.z + 1.0,
            },
            {
                options = {
                    {
                        label = "Leave Property",
                        action = leave,
                        icon = "fas fa-right-from-bracket",
                    },
                    {
                        label = "Check Door",
                        action = checkDoor,
                        icon = "fas fa-bell",
                    },
                },
            }
        )

        return "shellExit"
    end,

    AddDoorZoneInsideTempShell = function(coords, size, heading, leave)
        exports["qb-target"]:AddBoxZone(
            "shellExit",
            vector3(coords.x, coords.y, coords.z),
            size.x,
            size.y,
            {
                name = "shellExit",
                heading = heading,
                debugPoly = Config.DebugMode,
                minZ = coords.z - 2.0,
                maxZ = coords.z + 1.0,
            },
            {
                options = {
                    {
                        label = "Leave",
                        action = leave,
                        icon = "fas fa-right-from-bracket",
                    },
                },
            }
        )

        return "shellExit"
    end,

    RemoveTargetZone = function(targetName)
        exports["qb-target"]:RemoveZone(targetName)
    end,

    AddRadialOption = function(id, label, icon, _, event, options)
        exports['qb-radialmenu']:AddOption({
            id = id,
            title = label,
            icon = icon,
            type = 'client',
            event = event,
            shouldClose = true,
            options = options
        }, id)
    end,

    RemoveRadialOption = function(id)
        exports['qb-radialmenu']:RemoveOption(id)
    end,

    AddTargetEntity = function (entity, label, icon, action)
        exports["qb-target"]:AddTargetEntity(entity, {
            options = {
                {
                    label = label,
                    icon = icon,
                    action = action,
                },
            },
        })
    end,

    RemoveTargetEntity = function (entity)
        exports["qb-target"]:RemoveTargetEntity(entity)
    end,
    inventoryHasItems = function(name)
        return lib.callback.await('ps-housing:cb:inventoryHasItems', 10, name)
    end,
    OpenInventory = function (stash, stashConfig, propertyId)
        if lib.checkDependency('qb-inventory', '2.0.0') then
            TriggerServerEvent('ps-housing:server:openQBInv', {
                stashId = stash,
                stashData = stashConfig,
                propertyId = propertyId
            })
        else
            TriggerServerEvent("inventory:server:OpenInventory", "stash", stash, stashConfig)
            TriggerEvent("inventory:client:SetCurrentStash", stash)
        end
    end,
}

Framework.ox = {
    Notify = function(message, type)
        type = type == "inform" and "info" or type
        
        lib.notify({
            title = 'Property',
            description = message,
            type = type
        })
    end,

    AddEntrance = function (coords, size, heading, propertyId, enter, raid, showcase, showData, _)
        local property_id = propertyId
        -- the game log names each door option as it is picked, so a fault names the step
        local function said(label, fn)
            return function(...)
                print(('[dps_housing] door of property %s: %s'):format(tostring(property_id), label))
                return fn(...)
            end
        end

        local handler = exports.ox_target:addBoxZone({
            coords = vector3(coords.x, coords.y, coords.z),
            size = vector3(size.y, size.x, size.z),
            rotation = heading,
            debug = Config.DebugMode,
            options = {
                {
                    label = "Enter Property",
                    icon = "fas fa-door-open",
                    onSelect = said("Enter Property", enter),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        return property.has_access or property.owner
                    end,
                },
                {
                    label = "Buy Property",
                    icon = "fas fa-house-circle-check",
                    onSelect = said("Buy Property", function() DpsBuyProperty(property_id) end),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        local forSale = property.propertyData.for_sale
                        return (forSale == true or forSale == 1) and not property.owner
                    end,
                },
                {
                    label = "Broker Sale",
                    icon = "fas fa-handshake",
                    onSelect = said("Broker Sale", function() DpsBrokerSale(property_id) end),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        local forSale = property.propertyData.for_sale
                        local job = PlayerData.job
                        return (forSale == true or forSale == 1) and job and job.type == 'realestate' and job.onduty
                    end,
                },
                {
                    label = "Rent Property",
                    icon = "fas fa-key",
                    onSelect = said("Rent Property", function() DpsRentProperty(property_id) end),
                    canInteract = function()
                        local open = GlobalState.dpsForRent
                        return open ~= nil and open[tostring(property_id)] == true
                    end,
                },
                {
                    label = "Broker Lease",
                    icon = "fas fa-file-signature",
                    onSelect = said("Broker Lease", function() DpsBrokerLease(property_id) end),
                    canInteract = function()
                        local open = GlobalState.dpsForRent
                        local job = PlayerData.job
                        return open ~= nil and open[tostring(property_id)] == true and job and job.type == 'realestate' and job.onduty
                    end,
                },
                {
                    label = "List for Owner",
                    icon = "fas fa-sign-hanging",
                    onSelect = said("List for Owner", function() DpsListForOwner(property_id) end),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        local job = PlayerData.job
                        return property.propertyData.owner ~= nil and not property.owner
                            and job and job.type == 'realestate' and job.onduty
                    end,
                },
                {
                    label = "Showcase Property",
                    icon = "fas fa-eye",
                    onSelect = said("Showcase Property", showcase),
                    canInteract = function()
                        -- local property = Property.Get(property_id)
                        -- if property.propertyData.owner ~= nil then return false end -- if its owned, it cannot be showcased
                        
                        local job = PlayerData.job
                        return job and job.type == 'realestate' and job.onduty
                    end,
                },
                {
                    label = "Property Info",
                    icon = "fas fa-circle-info",
                    onSelect = said("Property Info", showData),
                    canInteract = function()
                        local job = PlayerData.job
                        return job and job.type == 'realestate' and job.onduty
                    end,
                },
                {
                    label = "View Property",
                    icon = "fas fa-eye",
                    onSelect = said("View Property", enter),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        local forSale = property.propertyData.for_sale
                        return (forSale == true or forSale == 1) and not property.propertyData.owner
                    end,
                },
                {
                    label = "Fit Door Camera",
                    icon = "fas fa-video",
                    onSelect = said("Fit Door Camera", function() TriggerServerEvent('dps_housing:cameras:fit', property_id) end),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        return property.owner == true and exports.ox_inventory:Search('count', Config.DoorCameraItem) > 0
                    end,
                },
                {
                    label = "Slip In",
                    icon = "fas fa-person-walking-arrow-right",
                    onSelect = said("Slip In", function() TriggerServerEvent('dps_housing:server:slipIn', property_id) end),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        if property.has_access or property.owner then return false end
                        return GlobalState[('dps_housing:doorOpen:%s'):format(tostring(property_id))] == true
                    end,
                },
                {
                    label = "Ring Doorbell",
                    icon = "fas fa-bell",
                    onSelect = said("Ring Doorbell", enter),
                    canInteract = function()
                        local property = Property.Get(property_id)
                        local forSale = property.propertyData.for_sale
                        if (forSale == true or forSale == 1) and not property.propertyData.owner then return false end
                        return not property.has_access and not property.owner
                    end,
                },
                {
                    label = "Raid Property",
                    icon = "fas fa-building-shield",
                    onSelect = said("Raid Property", raid),
                    canInteract = function()
                        local job = PlayerData.job
                        local jobName = job.name
                        local gradeAllowed = tonumber(job.grade.level) >= Config.MinGradeToRaid
                        local onDuty = job.onduty

                        return PoliceJobs[jobName] and onDuty and gradeAllowed
                    end,
                },
            },
        })

        return handler
    end,

    AddApartmentEntrance = function (coords, size, heading, apartment, enter, seeAll, seeAllToRaid, _)        
        local handler = exports.ox_target:addBoxZone({
            coords = vector3(coords.x, coords.y, coords.z),
            size = vector3(size.y, size.x, size.z),
            rotation = heading,
            debug = Config.DebugMode,
            options = {
                {
                    label = "Enter Apartment",
                    onSelect = enter,
                    icon = "fas fa-door-open",
                    canInteract = function()
                        local apartments = ApartmentsTable[apartment].apartments
                        return hasApartment(apartments)
                    end,
                },
                {
                    label = "See all apartments",
                    onSelect = seeAll,
                    icon = "fas fa-circle-info",
                },
                {
                    label = "Raid Apartment",
                    onSelect = seeAllToRaid,
                    icon = "fas fa-building-shield",
                    canInteract = function()
                        local job = PlayerData.job
                        local jobName = job.name
                        local gradeAllowed = tonumber(job.grade.level) >= Config.MinGradeToRaid
                        local onDuty = job.onduty

                        return PoliceJobs[jobName] and onDuty and gradeAllowed
                    end,
                },
            },
        })

        return handler
    end,

    AddDoorZoneInside = function (coords, size, heading, leave, checkDoor)
        local handler = exports.ox_target:addBoxZone({
            coords = vector3(coords.x, coords.y, coords.z), --z = 3.0
            size = vector3(size.y, size.x, size.z),
            rotation = heading,
            debug = Config.DebugMode,
            options = {
                {
                    name = "leave",
                    label = "Leave Property",
                    onSelect = leave,
                    icon = "fas fa-right-from-bracket",
                },
                {
                    name = "doorbell",
                    label = "Check Door",
                    onSelect = checkDoor,
                    icon = "fas fa-bell",
                },
            },
        })

        return handler
    end,

    AddDoorZoneInsideTempShell = function (coords, size, heading, leave)
        local handler = exports.ox_target:addBoxZone({
            coords = vector3(coords.x, coords.y, coords.z), --z = 3.0
            size = vector3(size.y, size.x, size.z),
            rotation = heading,
            debug = Config.DebugMode,
            options = {
                {
                    name = "leave",
                    label = "Leave",
                    onSelect = leave,
                    icon = "fas fa-right-from-bracket",
                },
            },
        })
        print("made")
        return handler
    end,

    RemoveTargetZone = function (handler)
        exports.ox_target:removeZone(handler)
    end,

    AddRadialOption = function(id, label, icon, fn)
        lib.addRadialItem({
            id = id,
            icon = icon,
            label = label,
            onSelect = fn,
        })
    end,

    RemoveRadialOption = function(id)
        lib.removeRadialItem(id)
    end,

    AddTargetEntity = function (entity, label, icon, action)
        exports.ox_target:addLocalEntity(entity, {
            {
                name = label,
                label = label,
                icon = icon,
                onSelect = action,
            },
        })
    end,
    inventoryHasItems = function(name)
        return lib.callback.await('ps-housing:cb:inventoryHasItems', 10, name, true)
    end,
    RemoveTargetEntity = function (entity)
        exports.ox_target:removeLocalEntity(entity)
    end,

    OpenInventory = function (stash, stashConfig)
        exports.ox_inventory:openInventory('stash', stash)
    end,
}
