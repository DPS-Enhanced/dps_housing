-- Inside a home's garage (shared/garage_insides.lua, server/garage.lua). The shell stands in the garage park
-- and is drawn there by client/garage_park.lua. The saved cars are shown on their spots: they are only
-- pictures of cars, each player's game draws its own, from one list the server sends to everybody inside.

local E <const> = 38
local REACH <const> = 1.3
local visit          -- { id, model, inside, at, cars = { [plate] = { veh, slot, size, ... } }, over, house }
local busy = false   -- a move is going on: no second one

local function note(text)
    print('[dps_housing] ' .. text)
    if GetResourceState('dps_core') == 'started' then pcall(function() exports.dps_core:Log(text, 'info') end) end
end

local function say(kind, text) lib.notify({ type = kind, description = text }) end

local function dark(on)
    if on then
        DoScreenFadeOut(250)
        while not IsScreenFadedOut() do Wait(0) end
    else
        DoScreenFadeIn(250)
    end
end

local function floorAt(x, y, z)
    local found, floor = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    return found and math.abs(floor - z) < 1.5 and floor or nil
end

local function spotOf(v, slot, size)
    local p = DpsGarage.place(v.inside, slot, size)
    if not p then return nil end
    p.x, p.y, p.sx, p.sy, p.z = v.at.x + p.x, v.at.y + p.y, v.at.x + p.sx, v.at.y + p.sy, v.at.z + v.inside.z
    return p
end

local function dropCar(c)
    if c.veh and DoesEntityExist(c.veh) then
        SetEntityAsMissionEntity(c.veh, true, true)
        DeleteVehicle(c.veh)
    end
    c.veh = nil
end

---Puts one saved car on its spot: unseen until its wheels are on the floor.
local function showCar(v, c)
    local p = spotOf(v, c.slot, c.size)
    local model = c.model and joaat(c.model) or c.hash
    if not p or not model or not IsModelInCdimage(model) then return note(('garage: %s has no model here (%s)'):format(c.plate, tostring(c.model))) end
    if not pcall(lib.requestModel, model, 15000) then return note(('garage: the model of %s did not load'):format(c.plate)) end
    if visit ~= v or v.cars[c.plate] ~= c then return SetModelAsNoLongerNeeded(model) end
    local low = GetModelDimensions(model)
    local floor = floorAt(p.x, p.y, p.z) or p.z
    local veh = CreateVehicle(model, p.x, p.y, floor - low.z, p.h, false, false)
    SetModelAsNoLongerNeeded(model)
    c.veh = veh
    SetEntityAlpha(veh, 0, false)
    SetEntityCoordsNoOffset(veh, p.x, p.y, floor - low.z, false, false, false)
    SetEntityHeading(veh, p.h)
    local props = type(c.props) == 'string' and json.decode(c.props) or c.props
    if type(props) == 'table' then
        props.plate = nil
        pcall(lib.setVehicleProperties, veh, props)
    end
    SetVehicleNumberPlateText(veh, c.shown)
    SetVehicleOnGroundProperly(veh)
    SetVehicleEngineOn(veh, false, true, true)
    SetVehicleDoorsLocked(veh, 2)
    SetVehicleUndriveable(veh, true)
    SetEntityInvincible(veh, true)
    FreezeEntityPosition(veh, true)
    ResetEntityAlpha(veh)
end

---Brings what is on show in line with the server's list. Cars that did not change are not touched.
local function showAll(v, list)
    local now = {}
    for _, c in ipairs(list.cars) do now[c.plate] = c end
    for plate, c in pairs(v.cars) do
        local n = now[plate]
        if not n or n.slot ~= c.slot or n.size ~= c.size then
            dropCar(c)
            v.cars[plate] = nil
        end
    end
    v.over = list.over
    for _, c in ipairs(list.cars) do
        if visit ~= v then return end
        if not v.cars[c.plate] then
            v.cars[c.plate] = c
            showCar(v, c)
        end
    end
end

---How far the walls are from each spot, once for each garage: to check the spots against the real room.
local measured = {}
local function measure(v)
    if measured[v.model] then return end
    measured[v.model] = true
    for i = 1, #DpsGarage.spots(v.inside) do
        local p = spotOf(v, i, 1)
        local z, far = p.z + 0.5, {}
        for n, turn in ipairs({ 0, 90, 180, 270 }) do
            local a = math.rad(p.h + turn)
            local dx, dy = -math.sin(a), math.cos(a)
            local _, hit, at = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(p.x, p.y, z, p.x + dx * 20.0, p.y + dy * 20.0, z, 1 | 16, cache.ped, 7))
            far[n] = (hit == 1 or hit == true) and ('%.1f'):format(#(at - vector3(p.x, p.y, z)) * 3.281) or 'open'
        end
        local floor = floorAt(p.x, p.y, p.z)
        print(('[dps_housing] %s spot %d, feet to the wall: front %s, left %s, back %s, right %s, floor %s'):format(v.model, i, far[1], far[2], far[3], far[4],
            floor and ('%.2f'):format(floor - v.at.z) or 'NONE'))
    end
end

---The visit is over: the cars go, the server knows. The player is moved by who calls this.
local function finish(v)
    if visit ~= v then return end
    visit = nil
    lib.hideTextUI()
    for _, c in pairs(v.cars) do dropCar(c) end
    TriggerServerEvent('dps_housing:garage:leave', v.id)
end

local function toStreet(v)
    local g = v.property.propertyData.garage_data
    DpsStandAt(g.x, g.y, g.z, g.h, true)
end

local function goOut(v)
    busy = true
    dark(true)
    finish(v)
    toStreet(v)
    dark(false)
    busy = false
end

local function goHouse(v)
    busy = true
    dark(true)
    finish(v)
    local door = v.property:GetDoorCoords()
    SetEntityCoordsNoOffset(cache.ped, door.x, door.y, door.z, false, false, true)
    -- the garage shell goes first: it gives the weather back, and the house takes it away again
    local till = GetGameTimer() + 2000
    while DpsParkDrawn(v.park) and GetGameTimer() < till do Wait(50) end
    TriggerServerEvent('ps-housing:server:enterProperty', v.id)
    busy = false
    -- the house lights the screen again; when it does not open, do it here
    SetTimeout(9000, function() if IsScreenFadedOut() and not v.property.inProperty then DoScreenFadeIn(250) end end)
end

local function driveOut(v, plate)
    if busy then return end
    busy = true
    local ok, why = lib.callback.await('dps_housing:garage:out', false, v.id, plate)
    if not ok then
        busy = false
        return say('error', why or 'The car stays inside.')
    end
    dark(true)
    finish(v)
    toStreet(v)
    local car = lib.callback.await('dps_housing:garage:bring', false)
    if car then
        local till = GetGameTimer() + 5000
        while not NetworkDoesNetworkIdExist(car.net) and GetGameTimer() < till do Wait(50) end
        local veh = NetworkDoesNetworkIdExist(car.net) and NetToVeh(car.net) or 0
        while veh ~= 0 and not NetworkHasControlOfEntity(veh) and GetGameTimer() < till do
            NetworkRequestControlOfEntity(veh)
            Wait(50)
        end
        if veh ~= 0 then
            if GetResourceState('jg-mechanic') == 'started' then pcall(function() exports['jg-mechanic']:setVehicleProperties(veh, car.props) end) end
            if GetVehiclePedIsIn(cache.ped, false) ~= veh then SetPedIntoVehicle(cache.ped, veh, -1) end
            if car.engine then SetVehicleEngineHealth(veh, car.engine + 0.0) end
            if car.body then SetVehicleBodyHealth(veh, car.body + 0.0) end
            if car.fuel then pcall(function() exports.dps_core:SetFuel(veh, car.fuel + 0.0) end) end
            SetVehicleOnGroundProperly(veh)
            SetVehicleEngineOn(veh, true, true, false)
        end
    else
        say('error', 'The car did not come out. It is still in the garage.')
    end
    dark(false)
    busy = false
end

---The car the player stands at: their own first, then the one they look at.
local function carHere(v, at)
    local look = GetEntityForwardVector(cache.ped)
    local best, score
    for _, c in pairs(v.cars) do
        if c.mine and c.veh and DoesEntityExist(c.veh) then
            local low, high = GetModelDimensions(GetEntityModel(c.veh))
            local o = GetOffsetFromEntityGivenWorldCoords(c.veh, at.x, at.y, at.z)
            if o.x > low.x - REACH and o.x < high.x + REACH and o.y > low.y - REACH and o.y < high.y + REACH then
                local to = GetEntityCoords(c.veh) - at
                local far = #to
                local s = far - 2.0 * ((look.x * to.x + look.y * to.y) / math.max(far, 0.1))
                if not score or s < score then best, score = c, s end
            end
        end
    end
    return best
end

local function doorMenu(v)
    local options = {}
    if v.house then options[1] = { title = 'Go into the house', icon = 'house', onSelect = function() goHouse(v) end } end
    options[#options + 1] = { title = 'Go out', description = 'To the street', icon = 'right-from-bracket', onSelect = function() goOut(v) end }
    for _, c in ipairs(v.over or {}) do
        options[#options + 1] = { title = ('Drive out %s'):format(c.plate), description = 'Saved here, but there is no spot for it', icon = 'car',
            onSelect = function() driveOut(v, c.plate) end }
    end
    lib.registerContext({ id = 'dps_housing_garage', title = 'Garage', options = options })
    lib.showContext('dps_housing_garage')
end

local function walkRound(v)
    CreateThread(function()
        local d = v.inside.door
        local door = vector3(v.at.x + d.x, v.at.y + d.y, v.at.z + v.inside.z + 1.0)
        local shown
        while visit == v do
            Wait(0)
            local at = GetEntityCoords(cache.ped)
            -- taken away by something else (the hospital, staff): the visit is over, they stay where they are
            if #(at - v.at) > 90.0 and not busy then return finish(v) end
            local atDoor = #(at - door) < 1.3
            local car = not atDoor and carHere(v, at) or nil
            local text = not busy and (atDoor and (v.house and '[E] Go out, or into the house' or '[E] Go out') or car and ('[E] Drive out  %s'):format(car.shown)) or nil
            if text ~= shown then
                shown = text
                if text then lib.showTextUI(text) else lib.hideTextUI() end
            end
            if text and IsControlJustReleased(0, E) then
                if atDoor then doorMenu(v) else CreateThread(function() driveOut(v, car.plate) end) end
            end
        end
    end)
end

---Goes into the garage of a home. plate: the car that was just parked, to stand next to it.
---The screen may already be dark. Returns false when it did not work: the player is on the street then.
local function goIn(property, plate)
    dark(true)
    local id = tostring(property.property_id)
    local r, why = lib.callback.await('dps_housing:garage:enter', false, id)
    if not r then
        dark(false)
        say('error', why or 'The garage does not open.')
        return false
    end
    local inside = GarageInsides[r.model]
    local at, park = DpsGarage.at(r.model)
    local v = { id = id, property = property, model = r.model, inside = inside, park = park, at = vector3(at.x, at.y, at.z), cars = {}, over = {}, house = r.house }
    visit = v
    local d = inside.door
    local x, y, h = v.at.x + d.x, v.at.y + d.y, d.h
    for _, c in ipairs(r.list.cars) do
        local p = c.plate == plate and spotOf(v, c.slot, c.size)
        if p then x, y, h = p.sx, p.sy, GetHeadingFromVector_2d(p.x - p.sx, p.y - p.sy) end
    end
    local z = v.at.z + inside.z
    FreezeEntityPosition(cache.ped, true)
    SetEntityCoordsNoOffset(cache.ped, x, y, z + 1.0, false, false, true)
    local till = GetGameTimer() + 10000
    repeat
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
    until (DpsParkDrawn(park) and floorAt(x, y, z)) or GetGameTimer() > till
    if not (DpsParkDrawn(park) and floorAt(x, y, z)) then
        note(('garage of property %s: %s did not load, back to the street'):format(id, r.model))
        finish(v)
        toStreet(v)
        FreezeEntityPosition(cache.ped, false)
        dark(false)
        say('error', 'The garage did not load, so you are back outside. It is in the log.')
        return false
    end
    DpsStandAt(x, y, z + 1.0, h)
    measure(v)
    -- the cars first, but nobody waits in the dark for a slow one
    local shown
    CreateThread(function() showAll(v, r.list) shown = true end)
    till = GetGameTimer() + 6000
    while not shown and GetGameTimer() < till do Wait(50) end
    dark(false)
    walkRound(v)
    return true
end

---The car the player sits in goes in: a spot is kept, JG saves it, then the player stands next to it.
local function parkIn(property)
    local veh = cache.vehicle
    if not veh or cache.seat ~= -1 then return end
    local id, inside = tostring(property.property_id), GarageInsides[property.propertyData.garage_data.inside]
    local kind = GetVehicleClass(veh)
    if kind == 14 or kind == 15 or kind == 16 or kind == 21 then return say('error', 'Only cars and motorcycles go in.') end
    local low, high = GetModelDimensions(GetEntityModel(veh))
    local size, why = DpsGarage.size(inside, high.y - low.y, high.x - low.x, high.z - low.z)
    if not size then return say('error', why) end
    local plate, no = lib.callback.await('dps_housing:garage:ask', false, id, VehToNet(veh), size)
    if not plate then return say('error', no or 'The car stays outside.') end
    TriggerEvent('jg-advancedgarages:client:store-vehicle', ('House %s'):format(id), 'car')
    if not lib.callback.await('dps_housing:garage:parked', false, id, plate) then
        return say('error', 'The car was not saved, so it stays outside.')
    end
    goIn(property, plate)
end

RegisterNetEvent('dps_housing:garage:cars', function(id, list)
    local v = visit
    if v and v.id == tostring(id) then showAll(v, list) end
end)

---The garage door on the street, for a garage with an inside.
function DpsGarageDoor(property)
    local g = property.propertyData.garage_data
    local shown, left, asked
    return lib.zones.box({
        coords = vec3(g.x, g.y, g.z), size = vector3((g.length or 3.0) + 5.0, (g.width or 5.0) + 5.0, 3.5), rotation = g.h, debug = Config.DebugMode,
        onEnter = function()
            left = nil
            if not property:MayEnter() then return end
            asked = true
            CreateThread(function() left = lib.callback.await('dps_housing:garage:left', false, property.property_id) end)
        end,
        inside = function()
            local driving = cache.vehicle and cache.seat == -1
            local want
            if busy or visit or property.inProperty or not property:MayEnter() then want = nil
            elseif not cache.vehicle then want = '[E] Walk into the garage'
            elseif driving and property.owner then
                want = left == 0 and 'The garage is full' or left and ('[E] Park inside  %d free'):format(left) or '[E] Park inside'
            end
            if want ~= shown then
                shown = want
                if want then lib.showTextUI(want) else lib.hideTextUI() end
            end
            if want and IsControlJustReleased(0, E) then
                CreateThread(function()
                    busy = true
                    if driving then parkIn(property) else goIn(property) end
                    busy = false
                    if asked then left = lib.callback.await('dps_housing:garage:left', false, property.property_id) end
                end)
            end
        end,
        onExit = function()
            if shown then lib.hideTextUI() end
            shown = nil
        end,
    })
end

---From the house into its garage.
function DpsGarageFromHouse(property)
    if busy or not property.inProperty then return end
    busy = true
    property:LeaveShell(nil, nil, true)
    goIn(property)
    busy = false
end

function DpsGarageHasInside(property)
    local g = property.propertyData.garage_data
    return type(g) == 'table' and g.x ~= nil and g.inside ~= nil and GarageInsides[g.inside] ~= nil
end

---The garages that can be chosen, for the real estate screen.
RegisterNUICallback('housingInsides', function(_, cb)
    local list = {}
    for model, inside in pairs(GarageInsides) do
        local ad = ShellAds[model] or {}
        list[#list + 1] = { model = model, title = ad.t or model, sqft = ad.s, spots = #DpsGarage.spots(inside), about = ad.d }
    end
    table.sort(list, function(a, b) return a.spots == b.spots and a.title < b.title or a.spots < b.spots end)
    cb(list)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not visit then return end
    local v = visit
    visit = nil
    for _, c in pairs(v.cars) do dropCar(c) end
    local g = v.property.propertyData.garage_data
    SetEntityCoordsNoOffset(cache.ped, g.x, g.y, g.z, false, false, true)
    FreezeEntityPosition(cache.ped, false)
end)
