-- DPS: shells set up in game (Shell doors on the housing screen), kept in the database and added to Config.Shells.
-- A shell needs its front door spot (doorOffset, from the shell's centre), a name, a type and a
-- description. Staff set them once per shell, standing inside; they are live at once.
-- The label is the key properties store and never changes. The title is the name people read.

local ACE = 'dps.entityselector'

---Who may set up shells and make properties: staff (the ACE), or anyone in a job of type
---'realestate' who is on duty. Every real estate business is its own job of that type.
function CanMakeProperty(src)
    if IsPlayerAceAllowed(src, ACE) then return true, 'staff' end
    local player = QBCore.Functions.GetPlayer(src)
    local job = player and player.PlayerData.job
    if job and job.type == 'realestate' and job.onduty then return true, job.name end
    return false
end
local STASH = { slots = 25, maxweight = 200000 }   -- same as ps-housing's own apartments

local function pretty(model)
    return (model:gsub('_', ' '):gsub('(%a)([%w]*)', function(a, b) return a:upper() .. b end))
end

local function packOf(model)
    return GetResourceState('dps_studio') == 'started' and exports.dps_studio:ShellPack(model) or nil
end

---The first name, type and description for a shell nobody has set up yet.
local function defaults(model)
    local kind, text, furnished = ShellInfo(model, packOf(model))
    local label = ('%s: %s'):format(kind, pretty(model))
    local ad = ShellAds[model]
    return { label = label, title = ad and ad.t or label, type = kind, description = text, furnished = furnished }
end

local dims = {}   -- model -> { w, d, h } in metres, measured from the model in game
function DpsShellDims(model) return dims[model] end
local facts = {}  -- model -> { rooms, bedrooms, bathrooms }: counted by a person or taken from the maker's guide

-- label is the key properties store. title is the name people read. A title or a description somebody
-- wrote comes first, then the ad (shared/shell_ads.lua).
local function toShell(row)
    local door = json.decode(row.door)
    local ad = ShellAds[row.model] or {}
    local furnished = ad.f
    if row.furnished ~= nil then furnished = row.furnished == 1 or row.furnished == true end
    return {
        label = row.label,
        title = (row.title or '') ~= '' and row.title or ad.t or row.label,
        hash = joaat(row.model),
        model = row.model,
        type = row.type,
        description = row.description ~= '' and row.description or ad.d or '',
        furnished = furnished,
        doorOffset = { x = door.x, y = door.y, z = door.z, h = door.h, width = 1.5 },
        stash = { slots = row.stash_slots, maxweight = row.stash_weight },
        imgs = {},
    }
end

local dpsShells = {}   -- label -> shell, only the ones from the database

local function byModel(model)
    for l, s in pairs(dpsShells) do if s.model == model then return l, s end end
end

---A shell that ships set up in shared/config.lua (the K4MB1 starter shells), found by its model.
local function builtIn(model)
    local hash = joaat(model)
    for l, s in pairs(Config.Shells) do
        if s.hash == hash and not dpsShells[l] then return l, s end
    end
end

local function load()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_shells (
        model VARCHAR(64) NOT NULL,
        label VARCHAR(64) NOT NULL,
        door VARCHAR(200) NOT NULL,
        stash_slots INT NOT NULL DEFAULT 25,
        stash_weight INT NOT NULL DEFAULT 200000,
        updated_by VARCHAR(64) DEFAULT NULL,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (model))]])
    MySQL.query.await('ALTER TABLE dps_housing_shells ADD COLUMN IF NOT EXISTS type VARCHAR(20) NOT NULL DEFAULT "House"')
    MySQL.query.await('ALTER TABLE dps_housing_shells ADD COLUMN IF NOT EXISTS description VARCHAR(300) NOT NULL DEFAULT ""')
    MySQL.query.await('ALTER TABLE dps_housing_shells ADD COLUMN IF NOT EXISTS furnished TINYINT(1) DEFAULT NULL')
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_shell_dims (
        model VARCHAR(64) NOT NULL, w FLOAT NOT NULL, d FLOAT NOT NULL, h FLOAT NOT NULL, PRIMARY KEY (model))]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM dps_housing_shell_dims') or {}) do
        dims[row.model] = { w = row.w, d = row.d, h = row.h }
    end
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_shell_facts (
        model VARCHAR(64) NOT NULL, rooms INT DEFAULT NULL, bedrooms INT DEFAULT NULL, bathrooms INT DEFAULT NULL,
        source VARCHAR(64) DEFAULT NULL, PRIMARY KEY (model))]])
    for _, row in ipairs(MySQL.query.await('SELECT * FROM dps_housing_shell_facts') or {}) do
        facts[row.model] = { rooms = row.rooms, bedrooms = row.bedrooms, bathrooms = row.bathrooms }
    end
    MySQL.query.await('ALTER TABLE dps_housing_shells ADD COLUMN IF NOT EXISTS title VARCHAR(64) DEFAULT NULL')
    local byHash = {}
    for model, ad in pairs(ShellAds) do byHash[joaat(model)] = { model = model, ad = ad } end
    for _, s in pairs(Config.Shells) do
        local known = not s.interior and byHash[s.hash]
        if known then s.model, s.title, s.description = known.model, known.ad.t, known.ad.d end
        if known and s.furnished == nil then s.furnished = known.ad.f end
    end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM dps_housing_shells') or {}) do
        local shell = toShell(row)
        dpsShells[shell.label] = shell
        Config.Shells[shell.label] = shell
    end
    local n = 0
    for _ in pairs(dpsShells) do n = n + 1 end
    print(('[dps_housing] %d shells set up in game'):format(n))
end

-- The homes wait for this (server/server.lua): a home in a shell set up in game needs that shell first.
DpsShellsReady = false

CreateThread(function()
    local ok, err = pcall(load)
    if not ok then print(('[dps_housing] the shells set up in game did not load: %s'):format(err)) end
    DpsShellsReady = true
end)

---What an ad says about the shell of a place, for the door, the sign and the screen. Nil for a real
---building or a room of the game.
function DpsShellFacts(label)
    local s = Config.Shells[label]
    if not s or s.interior or not s.model then return nil end
    local ad, f = ShellAds[s.model] or {}, facts[s.model] or {}
    return { title = s.title or s.label, type = s.type, sqft = ad.s, floors = ad.fl, furnished = s.furnished,
        bedrooms = f.bedrooms or ad.b, bathrooms = f.bathrooms or ad.ba }
end

lib.callback.register('dps_housing:shells', function()
    while not DpsShellsReady do Wait(50) end
    return dpsShells
end)

---Every shell model the server streams (from dps_studio): set up or not, with its name,
---type and description (saved, or the first guess from its model name and pack).
lib.callback.register('dps_housing:shellList', function(src)
    if not CanMakeProperty(src) then return nil end
    local models = GetResourceState('dps_studio') == 'started' and exports.dps_studio:ShellList() or {}
    local out = {}
    DpsPicturesRead()
    for _, m in ipairs(models) do
        local _, s = byModel(m)
        local first = defaults(m)
        if not s then
            local l, b = builtIn(m)
            if b then s = { label = l, title = first.title, type = first.type, description = first.description } end
        end
        local d = s or first
        local furnished = d.furnished
        if furnished == nil and s then furnished = first.furnished end
        local f, ad = facts[m] or {}, ShellAds[m] or {}
        out[#out + 1] = { model = m, ready = s ~= nil, label = d.label, title = d.title, type = d.type, description = d.description,
            furnished = furnished, pack = packOf(m), dims = dims[m], inside = DpsPicture(m),
            use = ShellUse(d.type), style = ShellStyle(m),
            sqft = ad.s, floors = ad.fl,
            rooms = f.rooms, bedrooms = f.bedrooms or ad.b, bathrooms = f.bathrooms or ad.ba }
    end
    return out
end)

---Sizes measured on a staff member's game, for shells not measured yet. Kept for good.
lib.callback.register('dps_housing:saveDims', function(src, list)
    if not CanMakeProperty(src) or type(list) ~= 'table' then return false end
    local n = 0
    for _, e in ipairs(list) do
        if n >= 200 then break end
        if type(e) == 'table' and type(e.model) == 'string' and e.model:match('^[%w_]+$') and #e.model <= 64 and not dims[e.model] then
            local w, d, h = tonumber(e.w), tonumber(e.d), tonumber(e.h)
            if w and d and h and w > 0.5 and d > 0.5 and h > 0.5 and w < 500 and d < 500 and h < 200 then
                dims[e.model] = { w = w, d = d, h = h }
                MySQL.insert('INSERT IGNORE INTO dps_housing_shell_dims (model, w, d, h) VALUES (?, ?, ?, ?)', { e.model, w, d, h })
                n = n + 1
            end
        end
    end
    return true
end)

local function clean(s, max)
    if type(s) ~= 'string' then return nil end
    s = s:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #s == 0 or #s > max then return nil end
    return s
end

lib.callback.register('dps_housing:saveShellDoor', function(src, model, door, info)
    if not CanMakeProperty(src) then return false, 'no permission' end
    if type(model) ~= 'string' or not model:match('^[%w_]+$') or #model > 64 then return false, 'bad model' end
    if type(door) ~= 'table' or type(info) ~= 'table' then return false, 'bad data' end
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do
        if type(door[k]) ~= 'number' or math.abs(door[k]) > 400 then return false, 'bad door' end
    end
    local kind = clean(info.type, 20)
    local okType = false
    for _, t in ipairs(ShellTypes) do if t == kind then okType = true end end
    if not okType then return false, 'pick a type' end
    local desc = clean(info.description, 300)
    if not desc then return false, 'write a description (up to 300 letters)' end
    local title = clean(info.title, 64)
    if not title then return false, 'write a name (up to 64 letters)' end

    -- the key stays what it was, so the places that use it keep their shell
    local first = defaults(model)
    local oldLabel = byModel(model)
    local lbl = oldLabel or builtIn(model) or first.label:sub(1, 64)
    if title == first.title then title = '' end
    if ShellAds[model] and desc == first.description then desc = '' end

    local d = { x = math.floor(door.x * 100 + 0.5) / 100, y = math.floor(door.y * 100 + 0.5) / 100,
                z = math.floor(door.z * 100 + 0.5) / 100, h = math.floor(door.h * 100 + 0.5) / 100 }
    local furnished = info.furnished == true and 1 or info.furnished == false and 0 or nil
    MySQL.query.await([[INSERT INTO dps_housing_shells (model, label, title, door, type, description, furnished, stash_slots, stash_weight, updated_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE title = VALUES(title), door = VALUES(door),
        type = VALUES(type), description = VALUES(description), furnished = VALUES(furnished), updated_by = VALUES(updated_by)]],
        { model, lbl, title, json.encode(d), kind, desc, furnished, STASH.slots, STASH.maxweight, GetPlayerName(src) })
    local function count(v)
        v = tonumber(v)
        return v and v >= 0 and v <= 50 and math.floor(v) or nil
    end
    local f = { rooms = count(info.rooms), bedrooms = count(info.bedrooms), bathrooms = count(info.bathrooms) }
    if f.rooms or f.bedrooms or f.bathrooms then
        MySQL.query.await([[INSERT INTO dps_housing_shell_facts (model, rooms, bedrooms, bathrooms, source) VALUES (?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE rooms = VALUES(rooms), bedrooms = VALUES(bedrooms), bathrooms = VALUES(bathrooms), source = VALUES(source)]],
            { model, f.rooms, f.bedrooms, f.bathrooms, GetPlayerName(src) })
        facts[model] = f
    end
    local row = MySQL.single.await('SELECT * FROM dps_housing_shells WHERE model = ?', { model })
    local shell = toShell(row)
    dpsShells[shell.label] = shell
    Config.Shells[shell.label] = shell
    TriggerClientEvent('dps_housing:shellAdded', -1, shell)
    Framework.ox.SendLog(('%s set up shell %s (%s, %s): door %.2f %.2f %.2f h %.1f'):format(GetPlayerName(src), shell.label, model, kind, d.x, d.y, d.z, d.h))
    return true, shell.label, shell.title
end)
