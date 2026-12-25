-- The real estate screen (/realestate) and buying a home at its door. See server/realtor.lua.
-- Everyone sees homes for sale and their own. Staff and real estate agents on duty also list
-- new homes (standing at the front door), change them, and give shells their front door.

local open = false

local function money(n)
    return ('$%s'):format(tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end

---The front door of a home that is already listed. A building's is its first door.
local function frontDoor(id)
    local property = PropertiesTable[id] or PropertiesTable[tostring(id)]
    if not property then return end
    local c
    if property.propertyData.shell == 'mlo' then
        local door = lib.callback.await('ps-housing:cb:getMainMloDoor', false, property.property_id, 1)
        c = door and door.coords
    else
        c = property:GetDoorCoords()
    end
    return c and c.x and vec3(c.x, c.y, c.z)
end

---Where cars come out: the player (or their car) stands there facing the road and presses E.
---door: the front door. The distance to it is shown, and a spot too far away cannot be marked.
local function markGarage(door)
    local spot, shown
    while true do
        Wait(0)
        local far = door and #(GetEntityCoords(cache.vehicle or cache.ped) - door) or 0.0
        local tooFar = far > Config.GarageReach
        local text = tooFar
            and ('Garage: too far, %d m from the door, %d at most  |  [Backspace] leave it'):format(math.ceil(far), Config.GarageReach)
            or ('Garage: stand where cars come out, face the road%s  |  [E] mark  [Backspace] leave it'):format(
                door and ('  |  %d m from the door, %d at most'):format(math.ceil(far), Config.GarageReach) or '')
        if text ~= shown then
            shown = text
            lib.showTextUI(text)
        end
        if not tooFar and IsControlJustReleased(0, 38) then
            local ent = cache.vehicle or cache.ped
            local c = GetEntityCoords(ent)
            spot = { x = c.x, y = c.y, z = c.z, h = GetEntityHeading(ent) }
            break
        end
        if IsControlJustReleased(0, 177) then break end
    end
    lib.hideTextUI()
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
    DpsViewClear()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'dpsHousingClose' })
end

RegisterCommand('realestate', function()
    if open then return end
    local data = lib.callback.await('dps_housing:screen:homes', false)
    if not data then return end
    open = true
    SetNuiFocus(true, true)
    local at = here()
    for id, property in pairs(PropertiesTable) do
        if property.inProperty then at.inside = tostring(id) break end
    end
    local buildings = {}
    for label in pairs(Config.Apartments) do buildings[#buildings + 1] = label end
    table.sort(buildings)
    SendNUIMessage({ action = 'dpsHousing', me = data.me, homes = data.homes, here = at, types = ShellTypes,
        marked = marked, apartments = buildings, park = DpsGaragePark() })
    markHomes(data.homes)
end, false)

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

---The garden is walked in the world, so the screen closes first.
RegisterNUICallback('housingGarden', function(data, cb)
    cb('ok')
    close()
    CreateThread(function()
        local corners = DpsMarkOutline('garden', frontDoor(data.id))
        if not corners then return end
        local ok, msg = lib.callback.await('dps_housing:screen:act', false, data.id, 'garden', corners)
        lib.notify({ type = ok and 'success' or 'error', description = ok and 'Garden set' or msg })
    end)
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
    CreateThread(function() DpsWatchCamera(data.id) end)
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
    local value = data.value
    if data.what == 'door' then value = here() end
    local ok, msg, home = lib.callback.await('dps_housing:screen:act', false, data.id, data.what, value)
    if not ok then lib.notify({ type = 'error', description = msg or 'Not changed' }) end
    cb({ ok = ok == true, home = home or false })
end)

---The garage spot is marked in the world, so the screen closes first.
RegisterNUICallback('housingGarage', function(data, cb)
    cb('ok')
    close()
    CreateThread(function()
        local spot = markGarage(frontDoor(data.id))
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
    CreateThread(function() DpsPlaceSign(data.id) end)
end)

RegisterNUICallback('housingSetup', function(data, cb)
    cb('ok')
    local s = DpsShellOf(data.model)
    close()
    if s then CreateThread(function() DpsShellSetUp(s) end) end
end)

---A new home: the front door is where the player stands now. They are taken inside to set the
---entrance (a shell with no front door is set up there), then mark the garage and the garden.
RegisterNUICallback('housingMake', function(data, cb)
    cb('ok')
    local s = DpsShellOf(data.model)
    local door = here()
    close()
    if not s then return end
    CreateThread(function()
        -- the shell and the details are steps 1 and 2, on the screen. The rest is done in the world.
        local todo = { 'set the entrance inside' }
        if data.garage then todo[#todo + 1] = 'mark the garage' end
        if data.garden then todo[#todo + 1] = 'walk the garden' end
        local at = 2
        local function step()
            at = at + 1
            lib.notify({ type = 'info', description = ('Step %d of %d: %s'):format(at, 2 + #todo, todo[at - 2]) })
        end
        local label, inside = s.label, nil
        step()
        if s.ready then inside = DpsShellEntrance(s) else label, inside = DpsShellSetUp(s) end
        if not label or not inside then
            return lib.notify({ type = 'error', description = 'Not listed: no entrance set' })
        end
        local garage, garden
        if data.garage then step() garage = markGarage(vec3(door.x, door.y, door.z)) end
        if data.garden then step() garden = DpsMarkOutline('garden', vec3(door.x, door.y, door.z)) end
        local ok, res = lib.callback.await('dps_housing:makeProperty', false, {
            shell = label,
            door = { x = door.x, y = door.y, z = door.z, h = door.h },
            inside = inside,
            garage = garage,
            garden = garden,
            street = data.street,
            region = door.region,
            deal = data.deal,
            price = data.price,
            rent = data.rent,
            description = data.description,
        })
        lib.notify({ type = ok and 'success' or 'error', description = ok and ('Listed: %s'):format(data.street) or ('Not listed: %s'):format(res) })
    end)
end)

---A new home in a real building. The screen closes, then the agent marks the doors, walks the
---outline and, if the home has one, marks the garage spot.
RegisterNUICallback('housingMakeBuilding', function(data, cb)
    cb('ok')
    local at = here()
    close()
    CreateThread(function()
        -- the details are step 1, on the screen. The rest is done in the world.
        local total = data.garage and 4 or 3
        local function step(n, what)
            lib.notify({ type = 'info', description = ('Step %d of %d: %s'):format(n, total, what) })
        end
        step(2, 'mark the doors')
        local doors = DpsMarkDoors()
        if not doors then return lib.notify({ type = 'error', description = 'Not listed: no doors marked' }) end
        step(3, 'walk the outline')
        local outline = DpsMarkOutline('building', vec3(doors[1].x, doors[1].y, doors[1].z))
        if not outline then return lib.notify({ type = 'error', description = 'Not listed: no outline marked' }) end
        if data.garage then step(4, 'mark the garage') end
        local garage = data.garage and markGarage(vec3(doors[1].x, doors[1].y, doors[1].z)) or nil
        local ok, res = lib.callback.await('dps_housing:makeBuilding', false, {
            doors = doors,
            outline = outline,
            floors = data.floors,
            garage = garage,
            street = data.street,
            region = at.region,
            deal = data.deal,
            price = data.price,
            rent = data.rent,
            description = data.description,
        })
        lib.notify({ type = ok and 'success' or 'error', description = ok and ('Listed: %s'):format(data.street) or ('Not listed: %s'):format(res) })
    end)
end)

---The Buy option at the door.
function DpsBuyProperty(id)
    local info = lib.callback.await('dps_housing:dealInfo', false, id)
    if not info or not info.forSale then
        return lib.notify({ type = 'error', description = 'Not for sale' })
    end
    local lines = { ('%s, from your bank.'):format(money(info.price)),
        ('Through a real estate agent: %s.'):format(money(info.agentPrice)) }
    if info.type then lines[#lines + 1] = info.type end
    if info.description and info.description ~= '' then lines[#lines + 1] = info.description end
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
    if info.type then lines[#lines + 1] = info.type end
    if info.description and info.description ~= '' then lines[#lines + 1] = info.description end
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
    })
    if not r then return end
    lib.notify({ type = 'info', description = 'Waiting for the owner' })
    local ok, res = lib.callback.await('dps_housing:listForOwner', false, id, { deal = r[1], price = r[2], rent = r[3] })
    lib.notify({ type = ok and 'success' or 'error', description = ok and 'Listed' or res })
end

lib.callback.register('dps_housing:ownerAsk', function(offer)
    local lines = {}
    if offer.deal ~= 'rent' then
        lines[#lines + 1] = ('For sale at %s. You are paid the price when it sells.'):format(money(offer.price))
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
        content = ('%s offers it for %s, from your bank.  \nAlone it costs %s.'):format(offer.agent, money(offer.price), money(offer.alone)),
        centered = true,
        cancel = true,
        labels = { confirm = 'Buy', cancel = 'Not now' },
    })
end)
