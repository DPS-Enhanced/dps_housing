-- The other doors of a place in a game interior: a back door, or a garage that is driven into. They are in
-- door_data.doors, each { id, kind = 'door' or 'garage', x, y, z, h, box, inside, room }. `room` is the game
-- interior it leads to when that is not the place's own one. The front door is not in the list.

local E <const> = 38

function Property:DoorOf(id)
    local d = self.propertyData.door_data
    for _, door in ipairs(type(d) == 'table' and d.doors or {}) do
        if door.id == id then return door end
    end
end

---The room a door leads to, and where that is.
function Property:RoomBehind(door)
    local room = DpsInteriorOf(door and door.room or self.propertyData.shell)
    if not room or not door then return room end
    return room, room.at + vector3(door.inside.x, door.inside.y, door.inside.z)
end

function Property:MayEnter()
    local pd = self.propertyData
    return self.owner or self.has_access or (not pd.owner and (pd.for_sale == true or pd.for_sale == 1))
end

---A spot where E goes through a garage door, on foot or at the wheel.
local function garageZone(at, h, says, may, go)
    local shown
    return lib.zones.box({
        coords = at, size = vector3(5.0, 6.0, 4.0), rotation = h, debug = Config.DebugMode,
        inside = function()
            local want = may() and (not cache.vehicle and says.walk or cache.seat == -1 and says.drive) or nil
            if want ~= shown then
                shown = want
                if want then lib.showTextUI(want) else lib.hideTextUI() end
            end
            if want and IsControlJustReleased(0, E) then go(cache.vehicle ~= nil and cache.vehicle ~= false) end
        end,
        onExit = function()
            if shown then lib.hideTextUI() end
            shown = nil
        end,
    })
end

local function removeAll(list)
    for _, t in ipairs(list or {}) do
        if t.zone then
            t.zone:onExit()
            t.zone:remove()
        else exports.ox_target:removeZone(t.target)
        end
    end
end

---The street side of the other doors.
function Property:RegisterOtherDoors()
    self:UnregisterOtherDoors()
    local d = self.propertyData.door_data
    self.otherDoors = {}
    for _, door in ipairs(type(d) == 'table' and d.doors or {}) do
        local t = {}
        local function enter() TriggerServerEvent('ps-housing:server:enterProperty', self.property_id, nil, nil, door.id) end
        local function may() return not self.inProperty and self:MayEnter() end
        if door.kind == 'garage' then
            t.zone = garageZone(vector3(door.x, door.y, door.z), door.h, { walk = '[E] Go in', drive = '[E] Drive in' }, may, function(driving)
                if driving then TriggerServerEvent('dps_housing:drive', self.property_id, door.id, true) else enter() end
            end)
        else
            local b = door.box
            t.target = exports.ox_target:addBoxZone({
                coords = vector3(b.x, b.y, b.z), size = vector3(b.w, b.d, b.t), rotation = b.h, debug = Config.DebugMode,
                options = { { label = 'Enter Property', icon = 'fas fa-door-open', onSelect = enter, canInteract = may } },
            })
        end
        self.otherDoors[#self.otherDoors + 1] = t
    end
end

function Property:UnregisterOtherDoors()
    removeAll(self.otherDoors)
    self.otherDoors = nil
end

---From one room of the place to another, without going outside. door: nil for the main room.
function Property:GoToRoom(door)
    DoScreenFadeOut(250)
    Wait(250)
    FreezeEntityPosition(cache.ped, true)
    local room, at = self:RoomBehind(door)
    local inside = door and door.inside or self:EntranceInside()
    at = at or room.at + vector3(inside.x, inside.y, inside.z)
    if DpsRoomLoad(room) == false or DpsStandAt(at.x, at.y, at.z, inside.h) == false then
        self:LeaveShell()
        FreezeEntityPosition(cache.ped, false)
        return lib.notify({ type = 'error', description = 'That room did not load, so you are back outside. It is in the log.' })
    end
    DoScreenFadeIn(250)
end

---The inside of the other doors, while the player is in the place.
function Property:RegisterWaysOut()
    self:UnregisterWaysOut()
    self.waysOut = {}
    local rooms = {}
    for _, door in ipairs(self.propertyData.door_data.doors or {}) do
        local _, at = self:RoomBehind(door)
        if at then
            local t = {}
            local function leave() CreateThread(function() self:LeaveShell(door.id) end) end
            local function up() CreateThread(function() self:GoToRoom() end) end
            if door.room then
                rooms[#rooms + 1] = { label = ('Go to: %s'):format(door.room), icon = 'fas fa-stairs', onSelect = function() self:GoToRoom(door) end }
            end
            if door.kind == 'garage' then
                t.zone = garageZone(at, door.inside.h, { walk = door.room and '[E] Go out, or in' or '[E] Go out', drive = '[E] Drive out' }, function() return self.inProperty end, function(driving)
                    if driving then TriggerServerEvent('dps_housing:drive', self.property_id, door.id, false)
                    elseif door.room then
                        lib.registerContext({ id = 'dps_housing_ways', title = 'Garage', options = {
                            { title = 'Go inside', description = self.propertyData.shell, icon = 'stairs', onSelect = up },
                            { title = 'Go out', description = 'To the street', icon = 'right-from-bracket', onSelect = leave },
                        } })
                        lib.showContext('dps_housing_ways')
                    else leave() end
                end)
            else
                t.target = exports.ox_target:addBoxZone({
                    coords = at, size = vector3(1.5, 1.0, 3.0), rotation = door.inside.h, debug = Config.DebugMode,
                    options = { { label = 'Leave Property', icon = 'fas fa-right-from-bracket', onSelect = leave } },
                })
            end
            self.waysOut[#self.waysOut + 1] = t
        end
    end
    if #rooms > 0 then
        local inside = self:EntranceInside()
        self.waysOut[#self.waysOut + 1] = { target = exports.ox_target:addBoxZone({
            coords = DpsInteriorOf(self.propertyData.shell).at + vector3(inside.x, inside.y, inside.z),
            size = vector3(1.5, 1.0, 3.0), rotation = inside.h or 0.0, debug = Config.DebugMode, options = rooms,
        }) }
    end
end

function Property:UnregisterWaysOut()
    removeAll(self.waysOut)
    self.waysOut = nil
end

---A door was added or taken away.
function Property:UpdateOtherDoors(doors)
    self.propertyData.door_data.doors = doors
    self:RegisterOtherDoors()
    if self.inProperty and self.waysOut then self:RegisterWaysOut() end
end

---The server let the car out: everybody in it leaves with it.
RegisterNetEvent('dps_housing:driveOut', function(id, doorId, car)
    local property = Property.Get(id)
    local door = property and property:DoorOf(doorId)
    if not door then return end
    if property.inProperty then return property:LeaveShell(doorId, car) end
    DoScreenFadeOut(250)
    Wait(250)
    DpsParkAt(car, door.x, door.y, door.z, door.h)
    DoScreenFadeIn(250)
end)
