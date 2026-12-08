-- DPS: /newproperty, made at the front door by staff or a real estate agent on duty, and
-- buying a property at its door. See server/dps_make.lua.

local making = false

local function money(n)
    return ('$%s'):format(tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end

---Where cars come out: the player (or their car) stands there facing the road and presses E.
local function markGarage()
    lib.showTextUI('Garage: stand where cars come out, face the road  |  [E] mark  [Backspace] no garage')
    local spot
    while true do
        Wait(0)
        if IsControlJustReleased(0, 38) then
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

local function make(door, s)
    local label = s.ready and s.label or DpsShellSetUp(s)
    if not label then making = false return end

    local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(door.x, door.y, door.z)))
    local region = GetLabelText(GetNameOfZone(door.x, door.y, door.z))
    local r = lib.inputDialog('New property', {
        { type = 'input', label = 'Street and number', default = street, required = true, max = 100 },
        { type = 'select', label = 'Deal', required = true, default = 'sale', options = {
            { value = 'sale', label = 'For sale' },
            { value = 'rent', label = 'For rent' },
            { value = 'both', label = 'For sale or rent' },
        } },
        { type = 'number', label = 'Sale price', min = 0, max = 100000000 },
        { type = 'number', label = 'Rent each month (10 hours online)', min = 0, max = 100000000 },
        { type = 'textarea', label = 'Description', default = s.description, max = 300, autosize = true },
        { type = 'checkbox', label = 'Has a garage' },
    })
    if not r then making = false return end

    local garage = r[6] and markGarage() or nil
    local ok, res = lib.callback.await('dps_housing:makeProperty', false, {
        shell = label,
        door = door,
        garage = garage,
        street = r[1],
        region = region ~= 'NULL' and region or nil,
        deal = r[2],
        price = r[3],
        rent = r[4],
        description = r[5],
    })
    lib.notify({ type = ok and 'success' or 'error', description = ok and ('Listed: %s'):format(r[1]) or ('Not listed: %s'):format(res) })
    making = false
end

RegisterCommand('newproperty', function()
    if making then return end
    local list = DpsShellList()
    if not list then return end
    making = true
    -- the front door is where you stand now, facing the door
    local c = GetEntityCoords(cache.ped)
    local door = { x = c.x, y = c.y, z = c.z, h = GetEntityHeading(cache.ped) }
    DpsOpenPicker(list, 'make', function(s) make(door, s) end, function() making = false end)
end, false)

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
