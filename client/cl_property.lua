Property = {
    property_id = nil,
    propertyData = nil,

    mloData = nil,

    shell = nil,
    shellData = nil,
    inProperty = false,
    shellObj = nil,

    has_access = false,
    owner = false,

    clothingTarget = nil,
    storageTarget = {},
    furnitureObjs = {},

    garageZone = nil,
    doorbellPool = {},

    entranceTarget = nil, -- needed for ox target
    exitTarget = nil,     -- needed for ox target

    blip = nil,
}
Property.__index = Property


function Property:new(propertyData)
    local self = setmetatable({}, Property)
    self.property_id = tostring(propertyData.property_id)

    -- Remove furnitures from property data for memory purposes
    propertyData.furnitures = {}
    self.propertyData = propertyData
    local citizenid = PlayerData.citizenid

    self.owner = propertyData.owner == citizenid
    self.has_access = lib.table.contains(self.propertyData.has_access, citizenid)

    if propertyData.apartment then
        local aptName = propertyData.apartment
        local apartment = ApartmentsTable[aptName]

        if not apartment and Config.Apartments[aptName] then
            ApartmentsTable[aptName] = Apartment:new(Config.Apartments[aptName])
            apartment = ApartmentsTable[aptName]
        elseif not apartment then
            Debug(aptName .. " not found in Config")
            return
        end

        apartment:AddProperty(self.property_id)
    else
        self:RegisterPropertyEntrance()
        self:RegisterGarageZone()
    end

    return self
end

function Property:GetDoorCoords()
    local coords = nil

    local dataApartment = self.propertyData.apartment
    if dataApartment then
        local apartment = dataApartment
        coords = Config.Apartments[apartment].door
    else
        coords = self.propertyData.door_data
    end

    return coords
end

---DPS: where you stand when you walk in, from the shell's centre. The spot set for this home when
---it was made, or the shell's own front door.
function Property:EntranceInside()
    local door = self.propertyData.door_data
    return type(door) == 'table' and door.inside or self.shellData.doorOffset
end

---arrive: the door they came through when it is not the front door, { door, car }.
---@return boolean? false when the room or its floor is not there: take them back out
function Property:CreateShell(arrive)
    local room = self.shellData.interior
    if room then
        self.shell = setmetatable({ entity = DpsInteriorAnchor(room.at) }, Shell)
        self.shellObj = self.shell.entity
        local inside = self:EntranceInside()
        local at = room.at + vector3(inside.x, inside.y, inside.z)
        self:RegisterDoorZone(at)
        self:RegisterWaysOut()
        local door = arrive and self:DoorOf(arrive.door)
        if door then
            room, at = self:RoomBehind(door)
            inside = door.inside
        end
        if DpsRoomLoad(room) == false then return false end
        if door and arrive.car then return DpsParkAt(arrive.car, at.x, at.y, at.z, inside.h) end
        return DpsStandAt(at.x, at.y, at.z, inside.h)
    end

    local coords = self:GetDoorCoords()

    -- 25 metres under the front door, or lower when the garden goes down a hill: the inside must
    -- never be in the garden's zone. The game reads a zone as half as tall as its number.
    local z = coords.z - 25.0
    local garden = self.propertyData.zone_data
    if type(garden) == 'string' then garden = json.decode(garden) end
    if garden and garden.points and garden.points[1] and garden.thickness then
        z = math.min(z, garden.points[1].z - garden.thickness / 4 - 20.0)
    end
    coords = vec3(coords.x, coords.y, z)
    print(('[dps_housing] entering property %s: building shell "%s"'):format(tostring(self.property_id), tostring(self.propertyData.shell)))
    self.shell = Shell:CreatePropertyShell(self.propertyData.shell, coords)

    self.shellObj = self.shell.entity

    local doorOffset = self:EntranceInside()
    local offset = GetOffsetFromEntityInWorldCoords(self.shellObj, doorOffset.x, doorOffset.y, doorOffset.z)
    self:RegisterDoorZone(offset)
    if DpsGarageHasInside(self) then
        self.garageWay = exports.ox_target:addBoxZone({
            coords = vec3(offset.x, offset.y, offset.z), size = vec3(1.5, 1.0, 3.0), rotation = doorOffset.h or 0.0, debug = Config.DebugMode,
            options = { { label = 'Go to the garage', icon = 'fas fa-warehouse', onSelect = function() CreateThread(function() DpsGarageFromHouse(self) end) end } },
        })
    end
    SetEntityCoordsNoOffset(cache.ped, offset.x, offset.y, offset.z, false, false, true)
    SetEntityHeading(cache.ped, doorOffset.h)
end

function Property:RegisterDoorZone(offset)
    local function leave()
        self:LeaveShell()
    end

    local function checkDoor()
        self:OpenDoorbellMenu()
    end

    local doorOffset = self:EntranceInside()
    local size = vector3(1.0, doorOffset.width or 1.5, 3.0)
    local heading = doorOffset.h

    self.exitTarget = Framework[Config.Target].AddDoorZoneInside(offset, size, heading, leave, checkDoor)
end

local function convertToVector(zone, garden)
    if not zone or not zone[1] then return end
    local z = garden and zone[1].z - 0.2 or zone[1].z - 1
    local points = {}
    for k,v in ipairs(zone) do
        points[k] = vec3(v.x, v.y, z)
    end
    return points
end

---How far the furthest corner is from a spot, seen from above. Furniture loads that far out, plus a
---margin, so it is there over the whole plot however big it is.
local function furthest(points, from)
    local most = 0.0
    for i = 1, #points do
        most = math.max(most, #(vec2(points[i].x, points[i].y) - vec2(from.x, from.y)))
    end
    return most
end

function Property:RegisterMlo()
    local data = lib.callback.await("ps-housing:cb:getMainMloDoor", false, self.property_id, 1)
    if not data then return end
    
    local coords = data.objCoords or data.coords or data.doors[1] and data.doors[1].coords or data.doors[1].objCoords
    local zoneData = type(self.propertyData.zone_data) == 'string' and json.decode(self.propertyData.zone_data) or self.propertyData.zone_data
    if not zoneData then return end

    -- we creating point only if mlo is owned by someone
    if self.propertyData.owner then
        self.mloData = {}
        self.mloData.point = lib.points.new({
            coords = vec3(coords.x, coords.y, coords.z),
            distance = furthest(zoneData.points or {}, coords) + 40.0,
            onEnter = function()
                self:LoadFurnitures()
            end,
            onExit = function()
                self:UnloadFurnitures()
                self.propertyData.furnitures = {}
            end
        })
    end

    if self.owner or self.has_access then
    -- this only for who have access or owning the house
        self.mloData = self.mloData or {}
        self.mloData.poly = lib.zones.poly({
            points = convertToVector(zoneData.points),
            thickness = zoneData.thickness + 3,
            debug = Config.DebugMode,
            onEnter = function()
                TriggerServerEvent("ps-housing:server:enterProperty", self.property_id,nil,true)
            end,
            onExit = function()
                self:LeaveShell()
            end
        })
    end

    return {
        x = coords.x,
        y = coords.y,
        z = coords.z,
        length = 2.0,
        h = 100.0,
        width = 2.0,
    }
end


function Property:RegisterPropertyEntrance()
    local function enter()
        TriggerServerEvent("ps-housing:server:enterProperty", self.property_id)
    end

    local function raid()
        TriggerServerEvent("ps-housing:server:raidProperty", self.property_id)
    end

    local function showcase()
        TriggerServerEvent("ps-housing:server:showcaseProperty", self.property_id)
    end

    local function showData()
        local data = lib.callback.await("ps-housing:cb:getPropertyInfo", false, self.property_id)
        if not data then return end

        local content = "**Owner:** " .. data.owner .. "  \n" .. "**Description:** " .. data.description .. "  \n" .. "**Street:** " .. data.street .. "  \n" .. "**Region:** " .. data.region .. "  \n" .. "**Shell:** " .. data.shell .. "  \n" .. "**For Sale:** " .. (data.for_sale and "Yes" or "No")

        if data.for_sale then
            content = content .. "  \n" .. "**Price:** " .. data.price
        end

        lib.alertDialog({
            header = data.street .. " " .. data.property_id,
            content = content,
            centered = true,
        })
    end

    local targetName = string.format("%s_%s", self.propertyData.street, self.property_id)
    local isMlo = self.propertyData.shell == 'mlo'

    if not isMlo then
        local zoneData = type(self.propertyData.zone_data) == 'string' and json.decode(self.propertyData.zone_data) or self.propertyData.zone_data
        if not zoneData then return end

        local coords = convertToVector(zoneData.points, true)
        if not coords then
            goto skip
        end
        
        local poly = lib.zones.poly({
            points = coords,
            thickness = zoneData.thickness,
            debug = Config.DebugMode,
            onEnter = function()
                self:GiveMenus(true)
                self.inGarden = true
                TriggerServerEvent("ps-housing:server:enterGarden", self.property_id)
            end,
            onExit = function()
                self:RemoveMenus(true)
                self.inGarden = false
            end
        })
        local middle = vec3(0.0, 0.0, 0.0)
        for i = 1, #coords do middle = middle + coords[i] / #coords end
        self.propertyData.garden_data = {
            poly = poly,
            point = lib.points.new({
                coords = middle,
                distance = furthest(coords, middle) + 40.0,
                onEnter = function()
                    self:LoadFurnitures(poly)
                end,
                onExit = function()
                    self:UnloadFurnitures(true)
                    self.propertyData.furnitures = {}
                end
            })
        }
    end

    ::skip::
    self:RegisterOtherDoors()
    local door = isMlo and self:RegisterMlo() or self.propertyData.door_data
    if not door or not door.length then return end

    local at, size = door, vector3(door.length, door.width, 2.5)
    local turned = door.h
    local box = not isMlo and door.box
    if box then
        -- the box the agent set on the door
        at, size, turned = vector3(box.x, box.y, box.z), vector3(box.d, box.w, box.t), box.h
    elseif not isMlo then
        -- the door was marked from where someone stood, facing it: the spot reaches 2.5 metres in
        -- front of them, 1 metre behind and 1 metre to each side
        local h = math.rad(door.h)
        at = vector3(door.x - math.sin(h) * 0.75, door.y + math.cos(h) * 0.75, door.z)
        size = vector3(3.5, 2.0, 2.5)
    end
    self.entranceTarget = Framework[Config.Target].AddEntrance(at, size, turned,self.property_id, enter, raid, showcase, showData, targetName)
    if self.owner or self.has_access then
        self:CreateBlip()
    end
end

function Property:UnregisterPropertyEntrance()
    self:UnregisterOtherDoors()
    if not self.entranceTarget then return end

    Framework[Config.Target].RemoveTargetZone(self.entranceTarget)
    self.entranceTarget = nil
end

function Property:RegisterGarageZone()
    if not next(self.propertyData.garage_data) then return end
    -- a garage with an inside: client/garage.lua. The door asks who may go in at the moment itself
    if DpsGarageHasInside(self) then
        self.garageZone = DpsGarageDoor(self)
        return
    end

    if not (self.has_access or self.owner) or not self.owner then
        return
    end

    local garageData = self.propertyData.garage_data
    local label = self.propertyData.street .. self.property_id .. " Garage"

    local isQbx = GetResourceState('qbx_garages') == 'started'
    local coords = vec4(garageData.x, garageData.y, garageData.z, garageData.h)

    -- DPS: JG Advanced Garages keeps the cars. The home's garage is a garage of its own there,
    -- named after the property. On foot E opens it, in a car E parks the car.
    if GetResourceState('jg-advancedgarages') == 'started' then
        local garageId = ('House %s'):format(self.property_id)
        local shown
        self.garageZone = lib.zones.box({
            coords = coords.xyz,
            size = vector3(garageData.length + 5.0, garageData.width + 5.0, 3.5),
            rotation = coords.w,
            debug = Config.DebugMode,
            inside = function()
                local driving = cache.vehicle and cache.seat == -1
                local want = driving and 'park' or (not cache.vehicle and 'open' or nil)
                if want ~= shown then
                    shown = want
                    if want then
                        lib.showTextUI(want == 'park' and '[E] Park in the garage' or '[E] Open the garage')
                    else
                        lib.hideTextUI()
                    end
                end
                if want and IsControlJustReleased(0, 38) then
                    print(('[dps_housing] garage of property %s: %s'):format(tostring(self.property_id), want))
                    if want == 'park' then
                        TriggerEvent('jg-advancedgarages:client:store-vehicle', garageId, 'car')
                    else
                        TriggerEvent('jg-advancedgarages:client:open-garage', garageId, 'car', coords)
                    end
                end
            end,
            onExit = function()
                shown = nil
                lib.hideTextUI()
            end,
        })
        return
    end

    if isQbx then
        TriggerServerEvent('ps-housing:server:qbxRegisterHouse', self.property_id)
    else
        TriggerEvent("qb-garages:client:addHouseGarage", self.property_id, {
            takeVehicle = {
                x = garageData.x,
                y = garageData.y,
                z = garageData.z,
                w = garageData.h
            },
            type = "house",
            label = label,
        })
    end
    if not isQbx then
        self.garageZone = lib.zones.box({
            coords = coords.xyz,
            size = vector3(garageData.length + 5.0, garageData.width + 5.0, 3.5),
            rotation = coords.w,
            debug = Config.DebugMode,
            onEnter = function()
                TriggerEvent('qb-garages:client:setHouseGarage', self.property_id, true)
            end,
        })
    end
end

function Property:UnregisterGarageZone()
    if not self.garageZone then return end

    TriggerEvent("qb-garages:client:removeHouseGarage", self.property_id)

    if self.garageZone.onExit then self.garageZone:onExit() end
    self.garageZone:remove()
    self.garageZone = nil
end


function Property:EnterShell(arrive)
    self = self
    local isMlo = self.propertyData.shell == 'mlo'
    local isIpl = self.propertyData.apartment and Config.Apartments[self.propertyData.apartment]
    self.shellData = Config.Shells[self.propertyData.shell]
    local lost

    if not isMlo or isIpl then
        DoScreenFadeOut(250)
        TriggerServerEvent("InteractSound_SV:PlayOnSource", "houses_door_open", 0.25)
        Wait(250)
        
        if isIpl and isIpl.zone then
            self.mloData = {}
            self.mloData.poly = lib.zones.poly({
                points = isIpl.zone,
                thickness = isIpl.thickness,
                debug = Config.DebugMode,
            })
            local coords = isIpl.interior
            self:RegisterDoorZone(coords)
            SetEntityCoordsNoOffset(cache.ped, coords.x, coords.y, coords.z, false, false, true)
        else
            lost = self:CreateShell(arrive) == false
            DpsBuildEnter(self)
        end
        self:LoadFurnitures()
    end

    self.inProperty = true
    self:GiveMenus()

    -- no floor, no way in: back to the door they came from, the screen still black
    if lost then
        self:LeaveShell(arrive and arrive.door, arrive and arrive.car)
        FreezeEntityPosition(cache.ped, false)
        return lib.notify({ type = 'error', description = 'The inside did not load, so you are back outside. It is in the log.' })
    end

    if not isMlo or isIpl then
        DoScreenFadeIn(250)
    end
end


---doorId: the door they leave by when it is not the front door. car: the car they leave in.
---dark: the screen stays dark, they go on to the garage.
function Property:LeaveShell(doorId, car, dark)
    if not self.inProperty then return end

    local isMlo = self.propertyData.shell == 'mlo'
    local isIpl = self.propertyData.apartment and Config.Apartments[self.propertyData.apartment].interior

    if not isMlo or isIpl then
        DoScreenFadeOut(250)
        TriggerServerEvent("InteractSound_SV:PlayOnSource", "houses_door_open", 0.25)
        Wait(250)

        local other = doorId and self:DoorOf(doorId)
        local coords = other or self:GetDoorCoords()
        if other and car then
            DpsParkAt(car, coords.x, coords.y, coords.z, coords.h)
        elseif other then
            DpsStandAt(coords.x, coords.y, coords.z, coords.h, true)
        else
            SetEntityCoordsNoOffset(cache.ped, coords.x, coords.y, coords.z, false, false, true)
        end
        -- with an entrance box they come out with their back to the door
        if coords.box then
            SetEntityHeading(cache.ped, (coords.box.h + 180.0) % 360.0)
            SetGameplayCamRelativeHeading(0.0)
        end

        self:UnloadFurnitures()
        self.propertyData.furnitures = {}
        if not isIpl then
            DpsBuildLeave()
            self.shell:DespawnShell()
            self.shell = nil
            self:UnregisterWaysOut()
            DpsRoomLeave()
        else
            local mloData = self.mloData
            if mloData and mloData.poly then
                mloData.poly:remove()
                self.mloData = nil
            end
        end
    end

    TriggerServerEvent("ps-housing:server:leaveProperty", self.property_id)

    if self.exitTarget then
        Framework[Config.Target].RemoveTargetZone(self.exitTarget)
        self.exitTarget = nil
    end
    if self.garageWay then
        exports.ox_target:removeZone(self.garageWay)
        self.garageWay = nil
    end

    self:RemoveMenus()
    self.doorbellPool = {}
    self.inProperty = false

    if (not isMlo or isIpl) and not dark then
        Wait(250)
        DoScreenFadeIn(250)
    end
end

function Property:GiveMenus(garden)
    if not garden and not self.inProperty then return end

    local accessAndConfig = self.has_access and Config.AccessCanEditFurniture

    if self.owner or accessAndConfig then
        Framework[Config.Radial].AddRadialOption(
            "furniture_menu",
            "Furniture Menu",
            "house",
            function()
                Modeler:OpenMenu(self.property_id)
            end,
            "ps-housing:client:openFurnitureMenu",
            { propertyId = self.property_id }
        )
    end

    if self.owner and not garden then
        Framework[Config.Radial].AddRadialOption(
            "access_menu",
            "Manage Property",
            "key",
            function()
                self:ManageAccessMenu()
            end,
            "ps-housing:client:openManagePropertyAccessMenu",
            { propertyId = self.property_id }
        )
    end

    if self.mayBuild and not garden then
        Framework[Config.Radial].AddRadialOption("build_menu", "Build", "ruler-combined", function() DpsBuildOpen(1) end,
            "dps_housing:build", {})
    end

    if self.mayDesign and not garden then
        Framework[Config.Radial].AddRadialOption("design_menu", "Design", "paint-roller", function() DpsBuildOpen(1, true) end,
            "dps_housing:design", {})
    end
end

function Property:RemoveMenus(force)
    if not force and not self.inProperty then return end

    Framework[Config.Radial].RemoveRadialOption("furniture_menu")

    if self.owner then
        Framework[Config.Radial].RemoveRadialOption("access_menu")
    end

    if self.mayBuild then
        self.mayBuild = nil
        Framework[Config.Radial].RemoveRadialOption("build_menu")
    end

    if self.mayDesign then
        self.mayDesign = nil
        Framework[Config.Radial].RemoveRadialOption("design_menu")
    end
end

function Property:ManageAccessMenu()
    if not self.inProperty then return end

    if not self.owner then
        Framework[Config.Notify].Notify("Only the owner can do this.", "error")
        return
    end

    --Fuck qb-menu
    local id = "property-" .. self.property_id .. "-access"
    local menu = {
        id = id,
        title = "Manage Access",
        options = {},
    }

    menu.options[#menu.options + 1] = {
        title = "Give Access",
        onSelect = function()
            self:GiveAccessMenu()
        end,
    }

    menu.options[#menu.options + 1] = {
        title = "Revoke Access",
        onSelect = function()
            self:RevokeAccessMenu()
        end,
    }

    lib.registerContext(menu)
    lib.showContext(id)
end

function Property:GiveAccessMenu()
    if not self.inProperty then return end

    if not self.owner then
        return
    end

    local id = "property-" .. self.property_id .. "-access-give"
    local menu = {
        id = id,
        title = "Give Access",
        options = {},
    }

    local players = lib.callback.await("ps-housing:cb:getPlayersInProperty", false, self.property_id) or {}

    if #players > 0 then
        for i = 1, #players do
            local v = players[i]
            menu.options[#menu.options + 1] = {
                title = v.name,
                description = "Give Access",
                onSelect = function()
                    TriggerServerEvent("ps-housing:server:addAccess", self.property_id, v.src)
                end,
            }
        end

        lib.registerContext(menu)
        lib.showContext(id)
    else
        Framework[Config.Notify].Notify("No one is in the property", "error")
    end
end

function Property:RevokeAccessMenu()
    if not self.owner then
        return
    end

    local id = "property-" .. self.property_id .. "-access-already"
    local alreadyAccessMenu = {
        id = id,
        title = "Revoke Access",
        options = {},
    }

    local playersWithAccess = lib.callback.await("ps-housing:cb:getPlayersWithAccess", false, self.property_id) or {}

    -- only stores names and citizenids in a table so if their offline you can still remove them
    if #playersWithAccess > 0 then
        for i = 1, #playersWithAccess do
            local v = playersWithAccess[i]
            alreadyAccessMenu.options[#alreadyAccessMenu.options + 1] = {
                title = v.name,
                description = "Remove Access",
                onSelect = function()
                    TriggerServerEvent("ps-housing:server:removeAccess", self.property_id, v.citizenid)
                end,
            }
        end

        lib.registerContext(alreadyAccessMenu)
        lib.showContext(id)
    else
        Framework[Config.Notify].Notify("No one has access to this property", "error")
    end
end

function Property:OpenDoorbellMenu()
    if not self.inProperty then return end

    if not next(self.doorbellPool) then
        Framework[Config.Notify].Notify("No one is at the door", "error")
        return
    end

    local id = string.format("property-%s-doorbell", self.property_id)
    local menu = {
        id = id,
        title = "People at the door",
        options = {},
    }

    for k, v in pairs(self.doorbellPool) do
        menu.options[#menu.options + 1] = {
            title = v.name,
            onSelect = function()
                TriggerServerEvent(
                    "ps-housing:server:doorbellAnswer",
                    { targetSrc = v.src, property_id = self.property_id }
                )
            end,
        }
    end

    lib.registerContext(menu)
    lib.showContext(id)
end

function Property:LoadFurniture(furniture)
    local coords = self.shellObj and GetOffsetFromEntityInWorldCoords(self.shellObj, furniture.position.x, furniture.position.y, furniture.position.z) or vec3(furniture.position.x, furniture.position.y, furniture.position.z)
    local hash = furniture.object

    lib.requestModel(hash)
    local entity = CreateObjectNoOffset(hash, coords.x, coords.y, coords.z, false, true, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityRotation(entity, furniture.rotation.x, furniture.rotation.y, furniture.rotation.z, 2, true)

    if furniture.type == 'door' and Config.DynamicDoors then
        Debug("Object: "..furniture.label.." wont be frozen")
    else
        FreezeEntityPosition(entity, true)
    end

    if furniture.type and Config.FurnitureTypes[furniture.type] then
        Config.FurnitureTypes[furniture.type](entity, self.property_id, self.propertyData.shell, #self.furnitureObjs == 1 or furniture.id)
    end


    self.furnitureObjs[#self.furnitureObjs + 1] = {
        entity = entity,
        id = furniture.id,
        propertyId = self.property_id,
        label = furniture.label,
        object = furniture.object,
        position = {
            x = coords.x,
            y = coords.y,
            z = coords.z,
        },
        rotation = furniture.rotation,
        type = furniture.type,
    }
end

function Property:LoadFurnitures(isGarden)
    self.propertyData.furnitures = lib.callback.await('ps-housing:cb:getFurnitures', false, self.property_id) or {}

    local garden = self.propertyData.garden_data and self.propertyData.garden_data.poly
    
    for i = 1, #self.propertyData.furnitures do
        local furniture = self.propertyData.furnitures[i]
        local isInGarden = garden and garden:contains(vec3(furniture.position.x, furniture.position.y, furniture.position.z))

        if (isGarden and isInGarden) or (not isGarden and not isInGarden) then
            self:LoadFurniture(furniture)
        end
    end
    return self.propertyData.furnitures
end

function Property:UnloadFurniture(furniture, index)
    local entity = furniture?.entity
    if not entity then 
        for i = 1, #self.furnitureObjs do
            if self.furnitureObjs[i]?.id and furniture?.id and self.furnitureObjs[i].id == furniture.id then
                entity = self.furnitureObjs[i]?.entity
                break
            end
        end
    end

    if self.clothingTarget == entity or self.storageTarget[entity] then
        Framework[Config.Target].RemoveTargetEntity(entity)

        if self.clothingTarget == entity then
            self.clothingTarget = nil
        elseif self.storageTarget[entity] then
            self.storageTarget[entity] = nil
        end
    end

    SetEntityAsMissionEntity(entity, true, true)
    DeleteEntity(entity)

    if not index then
        for i = 1, #self.furnitureObjs do
            if self.furnitureObjs[i]?.id and furniture?.id and self.furnitureObjs[i].id == furniture.id then
                table.remove(self.furnitureObjs, i)
                break
            end
        end
    end
end

---Takes away the furniture inside, or the garden's when isGarden is given. The list is shared by
---every home, so it is closed up in place and keeps the rest.
function Property:UnloadFurnitures(isGarden)
    local garden = self.propertyData.garden_data and self.propertyData.garden_data.poly
    local objs = self.furnitureObjs
    local n, kept = #objs, {}
    for i = 1, n do
        local furniture = objs[i]
        local isInGarden = garden and garden:contains(vec3(furniture.position.x, furniture.position.y, furniture.position.z)) or false
        if furniture.propertyId == self.property_id and isInGarden == (isGarden == true) then
            self:UnloadFurniture(furniture, i)
        else
            kept[#kept + 1] = furniture
        end
    end
    for i = 1, n do objs[i] = kept[i] end
end

function getCenter(zone)
    local sumX, sumY, sumZ, count = 0, 0, 0, 0
    for i = 1, #zone do
        count = count + 1
        sumX = sumX + zone[i].x
        sumY = sumY + zone[i].y
        sumZ = sumZ + zone[i].z
    end

    local centerX = sumX / count
    local centerY = sumY / count
    local centerZ = sumY / count

    return {x = centerX, y = centerY, z = centerZ}
end

function Property:CreateBlip()
    local door_data = self.propertyData.door_data
    if door_data.x == nil then
        local zone_data = self.propertyData.zone_data
        if type(zone_data) == "string" then
            zone_data = json.decode(zone_data)
        end
        door_data = getCenter(zone_data.points)
    end
    local blip = AddBlipForCoord(door_data.x, door_data.y, door_data.z)
    if self.propertyData.garage_data.x ~= nil then
        SetBlipSprite(blip, 492)
    else
        SetBlipSprite(blip, 40)
    end
    SetBlipScale(blip, 0.8)
    SetBlipColour(blip, 2)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(self.propertyData.street .. " " .. self.property_id)
    EndTextCommandSetBlipName(blip)
    self.blip = blip
end

function Property:RemoveBlip()
    if not self.blip then return end
    RemoveBlip(self.blip)
    self.blip = nil
end

function Property:RemoveProperty(doors)
    self:UnregisterOtherDoors()
    if Config.Target == "ox" then
        Framework[Config.Target].RemoveTargetZone(self.entranceTarget)
    else
        local targetName = string.format("%s_%s", self.propertyData.street, self.property_id)
        Framework[Config.Target].RemoveTargetZone(targetName)
    end

    local mloData = self.mloData
    if mloData then
        if mloData.point then
            mloData.point:remove()
        end
        if mloData.poly then
            mloData.poly:remove()
        end
    end

    local gardenData = self.propertyData.garden_data
    if gardenData then
        if gardenData.point then
            gardenData.point:remove()
        end
        if gardenData.poly then
            gardenData.poly:remove()
        end
    end

    self:RemoveBlip()
    self:LeaveShell()
    self:UnregisterGarageZone()
    if doors then TriggerEvent('ps-housing:client:DeleteOxDoors', self.property_id) end
    --@@ comeback to this
    -- Think it works now
    if self.propertyData.apartment then
        ApartmentsTable[self.propertyData.apartment]:RemoveProperty()
    end

    self = nil
end

local function findFurnitureDifference(new, old)
    local added = {}
    local removed = {}
    local edited = {}

    for i = 1, #new do
        local found = false
        for j = 1, #old do
            if new[i].id == old[j].id then
                found = true
                break
            end
        end
        if not found then
            added[#added + 1] = new[i]
        end
    end

    for i = 1, #old do
        local found = false
        for j = 1, #new do
            if old[i].id == new[j].id then
                found = true
                break
            end
        end
        if not found then
            removed[#removed + 1] = old[i]
        end
    end

    for i = 1, #new do
        if new[i].movedObject then
            edited[#edited + 1] = new[i]
        end
    end

    return added, removed, edited
end

local function prepareFornitures(newFurnitures)
    local furnitures = {}
    for i = 1, #newFurnitures do
        local newFurniture = newFurnitures[i]
        furnitures[i] = {
            id = newFurniture.id,
            label = newFurniture.label,
            object = newFurniture.object,
            position = newFurniture.position,
            rotation = newFurniture.rotation,
            type = newFurniture.type
        }
    end
    return furnitures
end

-- I think this whole furniture sync is a bit shit, but I cbf thinking 
function Property:UpdateFurnitures(newFurnitures, isGarden)
    if not isGarden and not self.inProperty then return end

    local added, removed, edited = findFurnitureDifference(newFurnitures, self.propertyData.furnitures)
    local poly = self.propertyData.garden_data and self.propertyData.garden_data.poly

    for i = 1, #added do
        local furniture = added[i]
        if not isGarden or poly:contains(vec3(furniture.position.x, furniture.position.y, furniture.position.z)) then
            self:LoadFurniture(furniture)
        end
    end

    for i = 1, #removed do
        local furniture = removed[i]
        self:UnloadFurniture(furniture)
    end
    
    for i = 1, #edited do
        local furniture = edited[i]
        self:UnloadFurniture(furniture)
        if not isGarden or poly:contains(vec3(furniture.position.x, furniture.position.y, furniture.position.z)) then
            self:LoadFurniture(furniture)
        end
    end

    self.propertyData.furnitures = prepareFornitures(newFurnitures)

    Modeler:UpdateFurnitures()
end

---DPS: the street and number, which is the name of the place.
function Property:UpdateStreet(newStreet)
    self.propertyData.street = newStreet
    if self.blip then
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(newStreet .. ' ' .. self.property_id)
        EndTextCommandSetBlipName(self.blip)
    end
end

function Property:UpdateDescription(newDescription)
    self.propertyData.description = newDescription
end

function Property:UpdatePrice(newPrice)
    self.propertyData.price = newPrice
end

function Property:UpdateForSale(forSale)
    self.propertyData.for_sale = forSale
end

function Property:UpdateShell(newShell)
    self:LeaveShell()
    self.propertyData.shell = newShell
    -- DPS: the entrance set for this home belongs to the old shell
    if type(self.propertyData.door_data) == 'table' then self.propertyData.door_data.inside = nil end

    if self.inProperty then
        self:EnterShell()
    end
end

function Property:UpdateOwner(newOwner)
    self.propertyData.owner = newOwner

    local citizenid = PlayerData.citizenid

    self.owner = newOwner == citizenid

    -- The old owner's map blip and building zones go first. Before, every change of owner left
    -- them behind and gave every player a new blip.
    self:RemoveBlip()
    if self.mloData then
        if self.mloData.point then self.mloData.point:remove() end
        if self.mloData.poly then self.mloData.poly:remove() end
        self.mloData = nil
    end

    if self.propertyData.shell == 'mlo' then
        self:RegisterMlo()
    end
    self:UnregisterGarageZone()
    self:RegisterGarageZone()

    if self.owner or self.has_access then
        self:CreateBlip()
    end

    if not self.inProperty then return end

    self:RemoveMenus()
    self:GiveMenus()
end

function Property:UpdateImgs(newImgs)
    self.propertyData.imgs = newImgs
end

function Property:UpdateDoor(newDoor, newStreet, newRegion)
    self.propertyData.door_data = newDoor
    self.propertyData.street = newStreet
    self.propertyData.region = newRegion

    self:UnregisterPropertyEntrance()
    self:RegisterPropertyEntrance()
end

function Property:UpdateHas_access(newHas_access)
    local citizenid = PlayerData.citizenid
    self.propertyData.has_access = newHas_access
    self.has_access = lib.table.contains(newHas_access, citizenid)

    if not self.inProperty then return end

    self:RemoveMenus()
    self:GiveMenus()
end

function Property:UpdateGarage(newGarage)
    self.propertyData.garage_data = newGarage

    self:UnregisterGarageZone()
    self:RegisterGarageZone()
end

---The garden was drawn, moved or taken away. The entrance is made again, with the garden it now has.
function Property:UpdateZone(newZone)
    local garden = self.propertyData.garden_data
    if garden then
        if garden.point then garden.point:remove() end
        if garden.poly then garden.poly:remove() end
        self.propertyData.garden_data = nil
    end
    if self.inGarden then
        self:RemoveMenus(true)
        self.inGarden = false
    end
    self.propertyData.zone_data = newZone

    self:RemoveBlip()
    self:UnregisterPropertyEntrance()
    self:RegisterPropertyEntrance()
end

function Property:UpdateApartment(newApartment)
    self:LeaveShell()

    local oldAptName = self.propertyData.apartment
    local oldApt = ApartmentsTable[oldAptName]
    if oldApt then
        oldApt:RemoveProperty(self.property_id)
    end

    self.propertyData.apartment = newApartment

    local newApt = ApartmentsTable[newApartment]

    if newApt then
        newApt:AddProperty(self.property_id)
    end

    TriggerEvent("ps-housing:client:updateApartment", oldAptName, newApartment)
end

function Property.Get(property_id)
    return PropertiesTable[tostring(property_id)]
end

RegisterNetEvent("ps-housing:client:enterProperty", function(property_id, spawn, _, arrive)
    local property = Property.Get(property_id)
    if spawn == 'spawn' then
        local data = lib.callback.await("ps-housing:cb:getMainMloDoor", false, property_id, 1)
        if not data then property:EnterShell() return end
        SetEntityCoords(PlayerPedId(), data.objCoords.x, data.objCoords.y, data.objCoords.z)
        return
    else
        property:EnterShell(arrive)
    end
end)

RegisterNetEvent("ps-housing:client:updateDoorbellPool", function(property_id, data)
    local property = Property.Get(property_id)
    property.doorbellPool = data
end)

RegisterNetEvent("ps-housing:client:updateFurniture", function(property_id, furnitures, isGarden)
    local property = Property.Get(property_id)
    if not property then return end

    property:UpdateFurnitures(furnitures, isGarden)
end)

RegisterNetEvent("ps-housing:client:updateProperty", function(type, property_id, data)
    local property = Property.Get(property_id)

    if not property then return end

    property[type](property, data)

    TriggerEvent("ps-housing:client:updatedProperty", property_id)
end)

RegisterNetEvent("ps-housing:client:openFurnitureMenu", function(data)
    Modeler:OpenMenu(data.options.propertyId)
end)

-- DPS: a building's doors are made on the server (RegisterProperty), so no client sends doors.

-- DPS: door removal moved to the server (Property:DeleteProperty), so no client can delete doors.
RegisterNetEvent("ps-housing:client:DeleteOxDoors", function() end)

AddEventHandler("ps-housing:client:openManagePropertyAccessMenu", function(data)
    local property = Property.Get(data.options.propertyId)
    if not property then return end

    property:ManageAccessMenu()
end)
