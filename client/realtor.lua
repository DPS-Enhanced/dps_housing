-- The real estate screen (/realestate) and buying a home at its door. See server/realtor.lua.
-- Everyone sees homes for sale and their own. Staff and real estate agents on duty also list
-- new homes (standing at the front door), change them, and give shells their front door.

local open = false

local function money(n)
    return ('$%s'):format(tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end

local draft = {}   -- the place being made (client/placesteps.lua). lot: { parts } when its lines were just drawn, { id, parts } for one that is there

---Where cars come out: the player (or their car) stands there, faces the road and presses E. The
---property lines show meanwhile, and a spot outside them cannot be marked. parts: nil when there are no lines.
local function markGarage(parts)
    local spot, shown
    if parts then DpsLotShow('marking', parts) end
    while true do
        Wait(0)
        local ent = cache.vehicle or cache.ped
        local c = GetEntityCoords(ent)
        local inside = not parts or DpsLot.hasAny(parts, c.x, c.y, 0.5)
        local text = inside and 'Garage: stand where cars come out, face the road  |  [E] mark  [Backspace] back'
            or 'You are outside the property lines  |  [Backspace] back'
        if text ~= shown then
            shown = text
            lib.showTextUI(text)
        end
        if inside and IsControlJustReleased(0, 38) then
            spot = { x = c.x, y = c.y, z = c.z, h = GetEntityHeading(ent) }
            break
        end
        if IsControlJustReleased(0, 177) then break end
    end
    lib.hideTextUI()
    DpsLotShow('marking', nil)
    return spot
end

---Where the player stands and faces, with the street and area there.
local function here()
    local c = GetEntityCoords(cache.ped)
    local region = GetLabelText(GetNameOfZone(c.x, c.y, c.z))
    return {
        x = c.x, y = c.y, z = c.z, h = GetEntityHeading(cache.ped),
        street = GetStreetNameFromHashKey((GetStreetNameAtCoord(c.x, c.y, c.z))),
        region = region ~= 'NULL' and region or nil,
    }
end

-- Map markers: homes on the market and, for staff and agents, homes someone owns. Each player
-- turns them on and off on the screen, and the choice is kept between visits. The markers are
-- made from the same list the screen shows, so nobody sees more on the map than on the screen.
local KINDS = {
    sale = { sprite = 375, colour = 2, scale = 0.6 },
    owned = { sprite = 40, colour = 0, scale = 0.5 },
}
local marked = { sale = GetResourceKvpInt('dps_housing:map:sale') == 1, owned = GetResourceKvpInt('dps_housing:map:owned') == 1 }
local markers = {}

local function markHomes(homes)
    for i = 1, #markers do RemoveBlip(markers[i]) end
    markers = {}
    if not homes or not (marked.sale or marked.owned) then return end
    for _, h in ipairs(homes) do
        local kind, name
        if h.forSale or h.forRent then
            kind, name = 'sale', h.forSale and 'Home for sale' or 'Home for rent'
        elseif (h.owned or h.rented) and not h.mine then
            kind, name = 'owned', 'Owned home'
        end
        if kind and marked[kind] and h.door then
            local look = KINDS[kind]
            local blip = AddBlipForCoord(h.door.x, h.door.y, 0.0)
            SetBlipSprite(blip, look.sprite)
            SetBlipColour(blip, look.colour)
            SetBlipScale(blip, look.scale)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(name)
            EndTextCommandSetBlipName(blip)
            markers[#markers + 1] = blip
        end
    end
end

local function remark()
    if not (marked.sale or marked.owned) then return markHomes(nil) end
    local data = lib.callback.await('dps_housing:screen:homes', false)
    markHomes(data and data.homes)
end

AddEventHandler('ps-housing:client:initialisedProperties', function()
    if marked.sale or marked.owned then remark() end
end)

local function close()
    if not open then return end
    open = false
    DpsHud(false)
    DpsViewClear()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'dpsHousingClose' })
end

---Opens the screen. resume: go straight on with the place being made (at: the step), or with a game interior.
local function openScreen(resume)
    if open then return end
    local data = lib.callback.await('dps_housing:screen:homes', false)
    if not data or open then return end
    open = true
    DpsHud(true)
    SetNuiFocus(true, true)
    local at = here()
    -- an agent standing on a property that has lines may put another home on it
    for _, lot in ipairs(data.me.can.list and lib.callback.await('dps_housing:lots', false) or {}) do
        if DpsLot.has(lot.parts[1], at.x, at.y) then
            at.lot = { id = lot.id, name = lot.name, homes = lot.homes }
            break
        end
    end
    for id, property in pairs(PropertiesTable) do
        if property.inProperty then at.inside = tostring(id) break end
    end
    local buildings = {}
    for label in pairs(Config.Apartments) do buildings[#buildings + 1] = label end
    table.sort(buildings)
    SendNUIMessage({ action = 'dpsHousing', me = data.me, homes = data.homes, here = at, types = ShellTypes,
        marked = marked, apartments = buildings, park = DpsGaragePark(), lines = DpsLotShown(), resume = resume })
    markHomes(data.homes)
end

RegisterCommand('realestate', function() openScreen() end, false)

---What is set of the place being made, for the check on the screen.
local function set()
    local lot = draft.kind ~= 'interior' and draft.lot or nil
    return {
        lines = lot and DpsLot.area(lot.parts[1]) or false, shared = lot ~= nil and lot.id ~= nil,
        door = draft.door ~= nil, garage = draft.garage ~= nil, inside = draft.inside ~= nil,
        doors = draft.doors and #draft.doors or 0, outline = draft.outline and #draft.outline or 0,
        done = draft.kind ~= nil and (draft.kind == 'interior' or lot ~= nil) and #DpsPlace.missing(draft) == 0,
    }
end

---The screen again, at a step of the place being made.
local function backAt(at)
    openScreen({ what = draft.what, at = at, set = set() })
end

local STEP_NAMES = { door = 'set the front door', garage = 'mark the garage', inside = 'set the entrance inside',
    doors = 'mark the doors', outline = 'walk the outline of the building' }

-- one step in the world: what was set, or nil for one step back
local RUN = {
    door = function(place)
        local door = DpsMarkEntrance(place.kind ~= 'interior' and place.lot.parts or nil, place.door and place.door.box)
        if door then place.region = here().region end
        return door
    end,
    garage = function(place) return markGarage(place.lot.parts) end,
    inside = function(place)
        if place.kind == 'interior' then
            local shell = Config.Shells[place.model]
            return shell and shell.interior and DpsShellEntrance({ model = place.model, label = place.model, interior = shell.interior }) or nil
        end
        local s = DpsShellOf(place.model)
        if not s then return end
        if s.ready then
            place.label = s.label
            return (DpsShellEntrance(s))
        end
        -- a shell with no front door yet is set up here
        local label, inside = DpsShellSetUp(s)
        place.label = label
        return label and inside or nil
    end,
    doors = function(place)
        DpsLotShow('marking', place.lot.parts)
        local doors = DpsMarkDoors(place.doors)
        DpsLotShow('marking', nil)
        if doors then place.region = here().region end
        return doors
    end,
    outline = function(place)
        DpsLotShow('marking', place.lot.parts)
        local outline = DpsMarkOutline(place.lot.parts, place.outline)
        DpsLotShow('marking', nil)
        return outline
    end,
}

---On with the steps in the world, then the screen: the check, or the details when they went back.
local function carryOn(only)
    backAt(DpsPlace.walk(draft, RUN, function(n, total, key)
        lib.notify({ type = 'info', description = ('Step %d of %d: %s'):format(n, total, STEP_NAMES[key]) })
    end, only))
end

---A new place is started. Lines drawn here before, for a home that was not listed, are still there.
RegisterNUICallback('housingFresh', function(_, cb)
    draft = { lot = draft.lot and not draft.lot.id and draft.lot or nil }
    cb('ok')
end)

RegisterNUICallback('housingSet', function(_, cb) cb(set()) end)

---The lines of a new property. The screen closes, the agent draws from above, and the screen comes
---back at the next step. again: the lines of a place that has its other steps already.
RegisterNUICallback('housingDraw', function(data, cb)
    cb('ok')
    close()
    DpsWork(function()
        local at, lot = GetEntityCoords(cache.ped), draft.lot
        local before = lot and not lot.id and DpsLot.hasAny(lot.parts, at.x, at.y, 50.0) and lot.parts or nil
        local parts = DpsDrawLot({ adding = 1, parts = before })
        draft.what = data.what
        if parts then
            draft.lot = { parts = parts }
            DpsPlace.fitLines(draft)
        end
        if data.again then carryOn() else backAt(parts and 'how' or 'lot') end
    end)
end)

---Another home on a property that is there already. The server says if that can be.
RegisterNUICallback('housingUseLot', function(data, cb)
    for _, lot in ipairs(lib.callback.await('dps_housing:lots', false) or {}) do
        if lot.id == data.id then
            local r = lib.callback.await('dps_housing:lotCheck', false, { id = lot.id }, 1)
            if r and not r.why then
                draft.lot = { id = lot.id, parts = lot.parts }
                DpsPlace.fitLines(draft)
                return cb({ ok = true })
            end
            lib.notify({ type = 'error', description = r and r.why or 'Not changed' })
            break
        end
    end
    cb({ ok = false })
end)

---The lines of a home that is there: drawn for the first time, or changed.
RegisterNUICallback('housingLines', function(data, cb)
    cb('ok')
    close()
    DpsWork(function()
        local lot = lib.callback.await('dps_housing:lotOf', false, data.id)
        local parts = DpsDrawLot({ id = lot and lot.id, home = data.id, parts = lot and lot.parts, eyebrow = data.street })
        if not parts then return end
        local ok, msg = lib.callback.await('dps_housing:screen:act', false, data.id, 'lines', parts)
        lib.notify({ type = ok and 'success' or 'error', description = ok and 'Property lines saved' or msg })
    end)
end)

---An owner sees their own lines in the world, or not.
RegisterNUICallback('housingShowLines', function(data, cb)
    cb({ on = DpsLotToggle(data.id) })
end)

---A map marker kind is turned on or off. The choice is sent back as it now is.
RegisterNUICallback('housingMap', function(data, cb)
    if KINDS[data.kind] then
        marked[data.kind] = not marked[data.kind]
        SetResourceKvpInt('dps_housing:map:' .. data.kind, marked[data.kind] and 1 or 0)
        remark()
    end
    cb(marked)
end)

---Make a place, Garage. A garage is a private garage in JG Advanced Garages: staff make it in
---the garage admin, with one of the garage shells of the garage park as its inside.
RegisterNUICallback('housingGarageAdmin', function(_, cb)
    cb('ok')
    close()
    ExecuteCommand('garageadmin')
end)

RegisterNUICallback('housingPark', function(data, cb)
    cb('ok')
    close()
    ExecuteCommand(('garagepark %d'):format(tonumber(data.i) or 0))
end)

---Apartments: who stands near the agent, then one of them is given an apartment.
RegisterNUICallback('housingNear', function(_, cb)
    cb(lib.callback.await('dps_housing:screen:near', false) or false)
end)

RegisterNUICallback('housingApartment', function(data, cb)
    local ok, msg = lib.callback.await('dps_housing:screen:apartment', false, data.apartment, data.src)
    if not ok then lib.notify({ type = 'error', description = msg or 'Not changed' }) end
    cb({ ok = ok == true })
end)

---My places: the keys of a home, for its owner.
RegisterNUICallback('housingKeys', function(data, cb)
    cb(lib.callback.await('dps_housing:screen:keys', false, data.id) or false)
end)

---Give a key to a player standing near, or take one back. The list is sent back as it now is.
RegisterNUICallback('housingKey', function(data, cb)
    if data.give then
        TriggerServerEvent('ps-housing:server:addAccess', data.id, data.give)
    elseif data.take then
        TriggerServerEvent('ps-housing:server:removeAccess', data.id, data.take)
    end
    cb(lib.callback.await('dps_housing:screen:keys', false, data.id) or false)
end)

---My places: the furniture screen opens for the home the player stands in.
RegisterNUICallback('housingFurniture', function(data, cb)
    cb('ok')
    local property = PropertiesTable[data.id] or PropertiesTable[tonumber(data.id)]
    close()
    if property and property.inProperty then Modeler:OpenMenu(property.property_id) end
end)

RegisterNUICallback('housingWatch', function(data, cb)
    cb('ok')
    close()
    DpsWork(function() DpsWatchCamera(data.id) end)
end)

RegisterNUICallback('housingClose', function(_, cb)
    cb('ok')
    close()
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and open then SetNuiFocus(false, false) end
end)

RegisterNUICallback('housingWaypoint', function(data, cb)
    cb('ok')
    if type(data.x) ~= 'number' or type(data.y) ~= 'number' then return end
    SetNewWaypoint(data.x, data.y)
    lib.notify({ type = 'success', description = 'Front door marked on your map' })
end)

---The shell list, for New home, Shell doors and Change shell. The look inside starts with it.
RegisterNUICallback('housingShells', function(_, cb)
    local list = DpsShellList()
    if list then DpsViewStart(list) end
    cb(list or false)
end)

RegisterNUICallback('housingLeaveShells', function(_, cb)
    cb('ok')
    DpsViewClear()
end)

---One change to one home. The front door moves to where the player stands.
RegisterNUICallback('housingAct', function(data, cb)
    local ok, msg, home = lib.callback.await('dps_housing:screen:act', false, data.id, data.what, data.value)
    if not ok then lib.notify({ type = 'error', description = msg or 'Not changed' }) end
    cb({ ok = ok == true, home = home or false })
end)

---The front door is set in the world, so the screen closes first.
RegisterNUICallback('housingDoor', function(data, cb)
    cb('ok')
    close()
    DpsWork(function()
        local lot = lib.callback.await('dps_housing:lotOf', false, data.id)
        local property = Property.Get(data.id)
        local now = property and property.propertyData.door_data
        local door = DpsMarkEntrance(lot and lot.parts, type(now) == 'table' and now.box or nil)
        if not door then return end
        local ok, msg = lib.callback.await('dps_housing:screen:act', false, data.id, 'door', door)
        lib.notify({ type = ok and 'success' or 'error', description = ok and 'Front door set' or msg })
    end)
end)

---The garage spot is marked in the world, so the screen closes first.
RegisterNUICallback('housingGarage', function(data, cb)
    cb('ok')
    close()
    DpsWork(function()
        local lot = lib.callback.await('dps_housing:lotOf', false, data.id)
        if not lot then return lib.notify({ type = 'error', description = 'Draw the property lines first' }) end
        local spot = markGarage(lot.parts)
        if not spot then return end
        local ok, msg = lib.callback.await('dps_housing:screen:act', false, data.id, 'garage', spot)
        lib.notify({ type = ok and 'success' or 'error', description = ok and 'Garage set' or msg })
    end)
end)

RegisterNUICallback('housingRecord', function(_, cb)
    cb(lib.callback.await('dps_housing:screen:record', false) or false)
end)

RegisterNUICallback('housingSign', function(data, cb)
    cb('ok')
    close()
    DpsWork(function() DpsPlaceSign(data.id) end)
end)

RegisterNUICallback('housingSetup', function(data, cb)
    cb('ok')
    local s = DpsShellOf(data.model)
    close()
    if s then DpsWork(function() DpsShellSetUp(s) end) end
end)

---The details are filled in. What is not set yet is set in the world, then the screen shows the check.
RegisterNUICallback('housingMake', function(data, cb)
    cb('ok')
    DpsPlace.details(draft, data)
    close()
    DpsWork(function()
        if draft.kind ~= 'interior' and not draft.lot then
            lib.notify({ type = 'error', description = 'Draw the property lines first' })
            return backAt('lot')
        end
        carryOn()
    end)
end)

---Details changed at the check, with nothing to do in the world for it.
RegisterNUICallback('housingDetails', function(data, cb)
    DpsPlace.details(draft, data)
    cb(set())
end)

---One step in the world again, from the check.
RegisterNUICallback('housingAgain', function(data, cb)
    cb('ok')
    if not STEP_NAMES[data.step] or not draft.kind then return end
    close()
    DpsWork(function() carryOn(data.step) end)
end)

---The place is made, as the check shows it. One that is refused is still there to change.
RegisterNUICallback('housingCreate', function(_, cb)
    cb('ok')
    close()
    if not draft.kind then return end
    DpsWork(function()
        local place = draft
        if #DpsPlace.missing(place) > 0 then return carryOn() end
        local v, kind = place.values, place.kind
        local door = place.door
        local ok, res = lib.callback.await(kind == 'shell' and 'dps_housing:makeProperty' or kind == 'interior' and 'dps_housing:makeInterior' or 'dps_housing:makeBuilding', false, {
            lot = kind ~= 'interior' and (place.lot.id and { id = place.lot.id } or { parts = place.lot.parts }) or nil,
            shell = kind == 'shell' and place.label or kind == 'interior' and place.model or nil,
            door = door and { x = door.x, y = door.y, z = door.z, h = door.h, box = door.box } or nil,
            inside = place.inside,
            doors = kind == 'building' and place.doors or nil,
            outline = kind == 'building' and place.outline or nil,
            floors = v.floors,
            garage = place.wantsGarage and place.garage or nil,
            street = v.street,
            region = place.region,
            deal = v.deal,
            price = v.price,
            rent = v.rent,
            description = v.description,
        })
        lib.notify({ type = ok and 'success' or 'error', description = ok and ('Listed: %s'):format(v.street) or ('Not listed: %s'):format(res) })
        if not ok then return backAt('check') end
        draft = {}
        SendNUIMessage({ action = 'dpsHousingMade' })
        -- an admin gets the pictures of a building taken right away; for anybody else Studio still asks for them
        if kind == 'building' and res and GetResourceState('dps_studio') == 'started' then
            Wait(1500)
            exports.dps_studio:PlacePhotos({ home = res })
        end
    end)
end)

---A walk round a game interior. The screen comes back at that room, or straight at using it.
RegisterNUICallback('housingLook', function(data, cb)
    cb('ok')
    close()
    local shell = Config.Shells[data.room]
    if not shell or not shell.interior then return end
    DpsWork(function()
        data.use = DpsRoomLook(data.room)
        openScreen(data)
    end)
end)

---The pictures of a home in a building or of a game interior, by the camera of dps_studio or by hand. Admins only.
RegisterNUICallback('housingPhotos', function(data, cb)
    cb('ok')
    close()
    if GetResourceState('dps_studio') ~= 'started' then return end
    exports.dps_studio:PlacePhotos({ home = data.id, room = data.room }, data.own == true)
end)

---Another door of a place in a game interior: first on the street, then inside.
RegisterNUICallback('housingAddDoor', function(data, cb)
    cb('ok')
    close()
    local property = Property.Get(data.id)
    local label = property and (data.room or property.propertyData.shell)
    if not label or not DpsInteriorOf(label) then return end
    DpsWork(function()
        local garage = data.kind == 'garage'
        lib.notify({ type = 'info', description = garage and 'Step 1 of 2: the garage on the street' or 'Step 1 of 2: the door on the street' })
        local at
        if garage then at = markGarage() else at = DpsMarkEntrance() end
        if not at then return lib.notify({ type = 'error', description = 'No door added' }) end
        lib.notify({ type = 'info', description = 'Step 2 of 2: the spot inside' })
        local start = label == property.propertyData.shell and property:EntranceInside() or nil
        local inside = DpsDoorInside(label, start, garage)
        if not inside then return lib.notify({ type = 'error', description = 'No door added' }) end
        local ok, msg = lib.callback.await('dps_housing:screen:act', false, data.id, 'adddoor', { kind = data.kind, at = at, inside = inside, room = data.room })
        lib.notify({ type = ok and 'success' or 'error', description = ok and (garage and 'Garage added' or 'Door added') or msg })
    end)
end)

---What the ad of a place says, for the door and the sign: what it is, its facts, then the words.
function DpsAdLines(info)
    local out, f = {}, info.shell
    if f then
        out[1] = ('**%s**'):format(f.title)
        out[2] = ShellFactsLine(f)
    elseif info.type then
        out[1] = info.type
    end
    if info.description and info.description ~= '' then out[#out + 1] = info.description end
    return out
end

---The Buy option at the door.
function DpsBuyProperty(id)
    local info = lib.callback.await('dps_housing:dealInfo', false, id)
    if not info or not info.forSale then
        return lib.notify({ type = 'error', description = 'Not for sale' })
    end
    local lines = { ('%s, from your bank.'):format(money(info.price)),
        ('Through a real estate agent: %s.'):format(money(info.agentPrice)) }
    if info.pieces then lines[#lines + 1] = ('Furniture included: %d pieces.'):format(info.pieces) end
    for _, line in ipairs(DpsAdLines(info)) do lines[#lines + 1] = line end
    local answer = lib.alertDialog({
        header = ('Buy %s'):format(info.street),
        content = table.concat(lines, '  \n'),
        centered = true,
        cancel = true,
        labels = { confirm = 'Buy', cancel = 'Not now' },
    })
    if answer ~= 'confirm' then return end
    local ok, res = lib.callback.await('dps_housing:buy', false, id)
    lib.notify({ type = ok and 'success' or 'error', description = ok and ('Bought %s for %s'):format(info.street, money(res)) or res })
end

---The Broker Sale option at the door, for an agent: pick the buyer standing by the door.
function DpsBrokerSale(id)
    local buyers = lib.callback.await('dps_housing:nearBuyers', false, id)
    if not buyers then return lib.notify({ type = 'error', description = 'Stand at the front door, on duty' }) end
    if #buyers == 0 then return lib.notify({ type = 'error', description = 'No buyer at the door' }) end
    local options = {}
    for _, b in ipairs(buyers) do options[#options + 1] = { value = b.src, label = b.name } end
    local r = lib.inputDialog('Broker sale', {
        { type = 'select', label = 'Buyer', options = options, default = options[1].value, required = true },
    })
    if not r then return end
    lib.notify({ type = 'info', description = 'Waiting for the buyer' })
    local ok, res = lib.callback.await('dps_housing:brokerSale', false, id, r[1])
    lib.notify({ type = ok and 'success' or 'error', description = ok and ('Sold. Your cut: %s'):format(money(res)) or res })
end

---The Rent option at the door.
function DpsRentProperty(id)
    local info = lib.callback.await('dps_housing:rentInfo', false, id)
    if not info then return lib.notify({ type = 'error', description = 'Not for rent' }) end
    local lines = {
        ('%s now, from your bank. That is the first rent.'):format(money(info.rent)),
        ('Then %s every %d hours you are in the city.'):format(money(info.rent), info.hours),
        ('Miss it and you get a notice. After %d notices you are evicted.'):format(info.notices),
    }
    for _, line in ipairs(DpsAdLines(info)) do lines[#lines + 1] = line end
    local answer = lib.alertDialog({
        header = ('Rent %s'):format(info.street),
        content = table.concat(lines, '  \n'),
        centered = true,
        cancel = true,
        labels = { confirm = 'Rent', cancel = 'Not now' },
    })
    if answer ~= 'confirm' then return end
    local ok, res = lib.callback.await('dps_housing:rent', false, id)
    lib.notify({ type = ok and 'success' or 'error',
        description = ok and ('You rent %s. Pay and manage it on /realestate.'):format(info.street) or res })
end

---The Broker Lease option at the door, for an agent: pick the tenant standing by the door.
function DpsBrokerLease(id)
    local near = lib.callback.await('dps_housing:nearBuyers', false, id)
    if not near then return lib.notify({ type = 'error', description = 'Stand at the front door, on duty' }) end
    if #near == 0 then return lib.notify({ type = 'error', description = 'No tenant at the door' }) end
    local options = {}
    for _, b in ipairs(near) do options[#options + 1] = { value = b.src, label = b.name } end
    local r = lib.inputDialog('Broker lease', {
        { type = 'select', label = 'Tenant', options = options, default = options[1].value, required = true },
    })
    if not r then return end
    lib.notify({ type = 'info', description = 'Waiting for the tenant' })
    local ok, res = lib.callback.await('dps_housing:brokerLease', false, id, r[1])
    lib.notify({ type = ok and 'success' or 'error', description = ok and ('Rented. Your cut: %s'):format(money(res)) or res })
end

---The tenant is asked by the agent's lease.
---An agent lists an owner's own home. The owner stands at the door with them and is asked.
function DpsListForOwner(id)
    local r = lib.inputDialog('List for the owner', {
        { type = 'select', label = 'Deal', required = true, default = 'sale', options = {
            { value = 'sale', label = 'For sale' }, { value = 'rent', label = 'For rent' }, { value = 'both', label = 'For sale or rent' } } },
        { type = 'number', label = 'Sale price', description = 'Leave empty for rent only', min = 1 },
        { type = 'number', label = 'Rent', description = 'Leave empty for sale only', min = 1 },
        { type = 'checkbox', label = 'Sell with the furniture' },
    })
    if not r then return end
    lib.notify({ type = 'info', description = 'Waiting for the owner' })
    local ok, res = lib.callback.await('dps_housing:listForOwner', false, id, { deal = r[1], price = r[2], rent = r[3], furnished = r[4] == true })
    lib.notify({ type = ok and 'success' or 'error', description = ok and 'Listed' or res })
end

lib.callback.register('dps_housing:ownerAsk', function(offer)
    local lines = {}
    if offer.deal ~= 'rent' then
        lines[#lines + 1] = ('For sale at %s. You are paid the price when it sells, also while you are away.'):format(money(offer.price))
        if offer.pieces then
            lines[#lines + 1] = ('**The furniture is sold with it: %d pieces**, also what others put there. Nobody can take a piece out while it is for sale.'):format(offer.pieces)
            lines[#lines + 1] = 'What is in your storage is kept for your next home.'
        else
            lines[#lines + 1] = 'Your furniture and what is in your storage are kept for your next home.'
        end
    end
    if offer.deal ~= 'sale' then
        lines[#lines + 1] = ('For rent at %s every %d hours the tenant is in the city. The agency keeps %d%% for managing it.')
            :format(money(offer.rent), offer.hours, offer.share)
        lines[#lines + 1] = 'While a tenant lives there you cannot go in, and the keys you gave out stop working.'
        lines[#lines + 1] = 'The tenant can use your furniture and storage. Empty your storage first.'
    end
    lines[#lines + 1] = 'You can take it off the market on /realestate.'
    return lib.alertDialog({
        header = ('List %s'):format(offer.street),
        content = ('%s wants to put your home on the market.  \n'):format(offer.agent) .. table.concat(lines, '  \n'),
        centered = true,
        cancel = true,
        labels = { confirm = 'Agree', cancel = 'No' },
    })
end)

lib.callback.register('dps_housing:leaseAsk', function(offer)
    return lib.alertDialog({
        header = ('Rent %s'):format(offer.street),
        content = ('%s offers it for %s now, from your bank.  \nThen %s every %d hours you are in the city.')
            :format(offer.agent, money(offer.rent), money(offer.rent), offer.hours),
        centered = true,
        cancel = true,
        labels = { confirm = 'Rent', cancel = 'Not now' },
    })
end)

---The buyer is asked by the agent's sale.
lib.callback.register('dps_housing:brokerAsk', function(offer)
    return lib.alertDialog({
        header = ('Buy %s'):format(offer.street),
        content = ('%s offers it for %s, from your bank.  \nAlone it costs %s.%s'):format(offer.agent, money(offer.price), money(offer.alone),
            offer.pieces and ('  \nFurniture included: %d pieces.'):format(offer.pieces) or ''),
        centered = true,
        cancel = true,
        labels = { confirm = 'Buy', cancel = 'Not now' },
    })
end)
