-- The houses people make in the practice box. They save themselves after every change, so whoever made
-- one finds it again the next time. A house belongs to the character who made it, and nobody else sees it.
-- For staff, and real estate agents on duty.

local Houses = {}   -- id -> { owner, number, box, floors, plan, at }
local making = {}   -- characters whose new house is on its way to the database
local ready = false
local MOST <const> = 40   -- for one character

local BOX = {}
for _, s in ipairs(DpsPlan.SIZES) do BOX[s.id] = s end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS dps_housing_houses (
        id INT NOT NULL AUTO_INCREMENT,
        owner VARCHAR(50) NOT NULL,
        number INT NOT NULL,
        box VARCHAR(20) NOT NULL,
        floors INT NOT NULL,
        plan LONGTEXT NOT NULL,
        changed_at BIGINT NOT NULL,
        PRIMARY KEY (id), KEY owner (owner))]])
    local n, bad = 0, 0
    for _, r in ipairs(MySQL.query.await('SELECT id, owner, number, box, floors, plan, changed_at FROM dps_housing_houses') or {}) do
        local plan = BOX[r.box] and DpsPlan.read(json.decode(r.plan), DpsPlan.ANY)
        if plan then
            Houses[r.id] = { owner = r.owner, number = r.number, box = r.box, floors = r.floors, plan = plan, at = r.changed_at }
            n = n + 1
        else
            bad = bad + 1
        end
    end
    ready = true
    print(('[dps_housing] %d practice houses loaded, %d left out'):format(n, bad))
end)

---The character who asks, when they may build.
local function maker(src)
    if not CanMakeProperty(src) then return nil end
    while not ready do Wait(50) end
    local player = QBCore.Functions.GetPlayer(src)
    return player and player.PlayerData.citizenid
end

---One of their own houses.
local function own(cid, id)
    local h = Houses[tonumber(id)]
    return h and h.owner == cid and h or nil
end

---Their houses, the newest first. Without the plans: one is fetched when it is looked at.
lib.callback.register('dps_housing:houses', function(src)
    local cid = maker(src)
    if not cid then return nil end
    local out = {}
    for id, h in pairs(Houses) do
        if h.owner == cid then
            out[#out + 1] = { id = id, number = h.number, box = h.box, floors = h.floors, needs = DpsPlan.needs(h.plan), at = h.at }
        end
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.id > b.id
    end)
    return out
end)

lib.callback.register('dps_housing:houseGet', function(src, id)
    local h = own(maker(src), id)
    if not h then return nil, 'that house is gone' end
    return { plan = h.plan, box = h.box, floors = h.floors }
end)

---Saves a house. id is nil for a new one. Gives back its id.
lib.callback.register('dps_housing:houseSave', function(src, id, box, floors, raw)
    local cid = maker(src)
    if not cid then return nil, 'only staff and real estate agents can save houses' end
    local size = type(box) == 'string' and BOX[box]
    if not size or math.type(floors) ~= 'integer' or floors < 1 or floors > size.floors then return nil, 'that footprint is not here' end
    local plan, why = DpsPlan.read(raw, DpsPlan.ANY)
    if not plan then return nil, why end
    if DpsPlan.count(plan) == 0 then return nil, 'draw something first' end
    local now = os.time()

    if id ~= nil then
        local h = own(cid, id)
        if not h then return nil, 'that house is gone' end
        local ok, err = pcall(MySQL.update.await, 'UPDATE dps_housing_houses SET plan = ?, changed_at = ? WHERE id = ?', { json.encode(plan), now, tonumber(id) })
        if not ok then
            print(('[dps_housing] practice house %s was not saved: %s'):format(id, tostring(err)))
            return nil, 'the database did not save it'
        end
        h.plan, h.at = plan, now
        return tonumber(id)
    end

    -- one new house at a time for a character, so two cannot share a number or pass the limit
    while making[cid] do Wait(20) end
    local n, number = 0, 0
    for _, h in pairs(Houses) do
        if h.owner == cid then n, number = n + 1, math.max(number, h.number) end
    end
    if n >= MOST then return nil, ('you have %d houses, delete one first'):format(MOST) end
    number = number + 1
    local text = json.encode(plan)
    making[cid] = true
    local ok, new = pcall(MySQL.insert.await, 'INSERT INTO dps_housing_houses (owner, number, box, floors, plan, changed_at) VALUES (?, ?, ?, ?, ?, ?)',
        { cid, number, box, floors, text, now })
    if ok and new then Houses[new] = { owner = cid, number = number, box = box, floors = floors, plan = plan, at = now } end
    making[cid] = nil
    if not ok or not new then
        print(('[dps_housing] a new practice house was not saved: %s'):format(tostring(new)))
        return nil, 'the database did not save it'
    end
    print(('[dps_housing] practice house %d made by %s'):format(new, cid))
    return new
end)

lib.callback.register('dps_housing:houseDelete', function(src, id)
    local cid = maker(src)
    if not own(cid, id) then return false, 'that house is gone' end
    id = tonumber(id)
    MySQL.query.await('DELETE FROM dps_housing_houses WHERE id = ?', { id })
    Houses[id] = nil
    print(('[dps_housing] practice house %d deleted by %s'):format(id, cid))
    return true
end)
