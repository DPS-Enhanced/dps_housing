-- The pictures dps_studio took: shells and rooms from inside, homes from the street. Read again each
-- time a list opens, so a new picture shows at once.

local have, base = {}, ''

function DpsPicturesRead()
    base = GetConvar('dps:photo_base', ''):gsub('/+$', '')
    local ok, rows = pcall(function()
        return MySQL.query.await("SELECT model, version, inside, above FROM dps_studio_shellphotos WHERE state = 'ok'")
    end)
    if not ok then return end   -- no dps_studio on this server: no pictures
    have = {}
    for _, r in ipairs(rows or {}) do
        have[r.model] = { v = r.version, n = tonumber(r.inside) or 0, top = r.above == true or tonumber(r.above) == 1 }
    end
end

---What the screen needs to show one set of pictures, or nil.
function DpsPicture(name)
    local h = name and base ~= '' and have[name]
    return h and { at = ('%s/shells/%s_'):format(base, name), v = h.v, n = h.n, top = h.top } or nil
end

local models = {}   -- hash -> model, for the shells that ship set up and only know their hash

---The inside of a home, by the name of its shell or room.
function DpsInsidePicture(label)
    if DpsInteriorOf(label) then return DpsPicture(DpsRoomPicture(label)) end
    local s = label and Config.Shells[label]
    if not s then return nil end
    if not s.model and not next(models) and GetResourceState('dps_studio') == 'started' then
        for _, m in ipairs(exports.dps_studio:ShellList()) do models[joaat(m)] = m end
    end
    return DpsPicture(s.model or models[s.hash])
end

---What there is to photograph, for the place booth in dps_studio.
lib.callback.register('dps_housing:photoList', function(src)
    if not IsPlayerAceAllowed(src, 'dps.entityselector') then return nil end
    local out = { rooms = {}, fronts = {}, homes = {} }
    for label, s in pairs(Config.Shells) do
        local r = s.interior
        if r and DpsRoomOffered(label) and (r.pack == nil or GetResourceState(r.pack) == 'started') then
            out.rooms[#out.rooms + 1] = { name = DpsRoomPicture(label), label = label, x = r.at.x, y = r.at.y, z = r.at.z, spots = r.spots or {},
                floors = DpsRoomFloors[label] or {} }
        end
    end
    for id, property in pairs(PropertiesTable) do
        local pd = property.propertyData
        local d = DpsRealtor.doorOf(pd)
        if d then
            out.fronts[#out.fronts + 1] = { id = tostring(id), name = DpsFrontPicture(id, d), label = pd.street or pd.apartment or '', x = d.x, y = d.y, z = d.z,
                h = type(pd.door_data) == 'table' and tonumber(pd.door_data.h) or 0.0 }
        end
        local zone = d and pd.shell == 'mlo' and pd.zone_data
        if type(zone) == 'string' then zone = json.decode(zone) end
        if type(zone) == 'table' and type(zone.points) == 'table' and #zone.points >= 3 then
            -- MakeBuilding (server/realtor.lua) made the zone from the walked corners: here is their height again
            local tall = ((tonumber(zone.thickness) or 15.0) + 3.0) / 2
            local walked = zone.points[1].z + 2.0 - tall / 2
            out.homes[#out.homes + 1] = { id = tostring(id), name = DpsHomePicture(id, d), label = pd.street or 'Home ' .. id, x = d.x, y = d.y, z = d.z,
                points = zone.points, low = walked - 2.5, high = walked - 1.0 + tall }
        end
    end
    local function byName(a, b) return a.name < b.name end
    table.sort(out.rooms, byName)
    table.sort(out.fronts, byName)
    table.sort(out.homes, byName)
    return out
end)
