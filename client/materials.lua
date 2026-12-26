-- Puts a material on the building pieces of dps_housing_props.
--
-- There are 60 walls and 60 floors made to be dressed. Each number has its own blank picture,
-- shared by every shape of that number: wall 7, half wall 7 and doorway 7 always match. So a
-- number is a slot: give slot 7 a material and every piece with that number wears it. The game
-- does this for one player's screen only, so each player's game sets the slots for itself.

local BLANK = 'qs_hsc_customs'     -- where the blank pictures are
local LOOKS = 'qs_mlo_textures'    -- where the materials are
local SLOTS = 60

local worn = { wall = {}, floor = {} } -- slot -> material id

-- The first time, the materials (14 MB) have to be downloaded, which can take well over 10 seconds.
-- After that the player's game has them saved.
local LONGEST <const> = 120000

local function dictReady(name)
    if HasStreamedTextureDictLoaded(name) then return true end
    RequestStreamedTextureDict(name, false)
    local giveUp = GetGameTimer() + LONGEST
    while not HasStreamedTextureDictLoaded(name) and GetGameTimer() < giveUp do Wait(0) end
    return HasStreamedTextureDictLoaded(name)
end

---Loads both sets of pictures. Call it once before dressing slots.
---@return boolean
function DpsMaterialsReady()
    for _, name in ipairs({ BLANK, LOOKS }) do
        if not dictReady(name) then
            print(('[dps_housing] materials: %s did not load'):format(name))
            return false
        end
    end
    return true
end

---@param kind 'wall'|'floor'
---@param slot integer 1 to 60
---@param id? string a material from shared/materials.lua, or nil for the blank piece
function DpsDressSlot(kind, slot, id)
    if not worn[kind] or slot < 1 or slot > SLOTS or worn[kind][slot] == id then return end
    local blank = ('%ss_%02d'):format(kind, slot)
    if worn[kind][slot] then
        RemoveReplaceTexture(BLANK, blank)
        RemoveReplaceTexture(BLANK, blank .. '_n')
    end
    local m = id and DpsMaterialById[id]
    worn[kind][slot] = m and id or nil
    if not m then return end
    AddReplaceTexture(BLANK, blank, LOOKS, 'qs_' .. id)
    if not m.flat then AddReplaceTexture(BLANK, blank .. '_n', LOOKS, 'qs_' .. id .. '_n') end
end

---The model for a slot: qs_hsc_custom_wall_07, qs_hsc_custom_doorway_07 and so on.
---Stairs come in three kinds with their own look: qs_hsc_stairs_01 to 03. Only 01 has handrails.
---@param shape 'wall'|'halfwall'|'quarterwall'|'wallhole'|'doorway'|'floor'|'stairs'
function DpsPieceModel(shape, slot)
    return (shape == 'stairs' and 'qs_hsc_stairs_%02d' or 'qs_hsc_custom_' .. shape .. '_%02d'):format(slot)
end

-- ---------- The sample street ----------
-- /materials (staff) stands every material up on real pieces: two rows of walls with floors
-- between them, ahead of where you stand. Needs flat, open ground. Again takes it away.

local WIDE <const> = 2.085       -- a piece, side to side
local WALL_FOOT <const> = 1.111  -- a wall's middle is this far above its foot
local street

local function clearStreet()
    if not street then return end
    local old = street
    street = nil
    for _, s in ipairs(old) do
        if DoesEntityExist(s.entity) then DeleteEntity(s.entity) end
        DpsDressSlot(s.kind, s.slot, nil)
    end
    lib.hideTextUI()
end

local loading = false

local function buildStreet()
    if loading then return end
    loading = true
    if not HasStreamedTextureDictLoaded(LOOKS) then
        lib.notify({ title = 'Materials', description = 'Getting the materials. The first time takes a moment.', type = 'inform' })
    end
    local ready = DpsMaterialsReady()
    loading = false
    if not ready then
        return lib.notify({ title = 'Materials', description = 'The materials did not load.', type = 'error' })
    end

    local ped = PlayerPedId()
    local foot = GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.0, -0.98).z
    local heading = GetEntityHeading(ped)
    local ox, oy = GetEntityCoords(ped).x, GetEntityCoords(ped).y
    local a = math.rad(heading)
    local function spot(side, ahead)
        return ox + side * math.cos(a) - ahead * math.sin(a), oy + side * math.sin(a) + ahead * math.cos(a)
    end

    local pieces, n = {}, { wall = 0, floor = 0 }
    street = pieces
    for _, g in ipairs(DpsMaterials) do
        for _, m in ipairs(g.items) do
            if street ~= pieces then return end
            n[g.on] = n[g.on] + 1
            local slot = n[g.on]
            local left, row = slot % 2 == 1, (slot - 1) // 2
            local ahead = 4.0 + row * WIDE
            local model = joaat(DpsPieceModel(g.on, slot))
            if pcall(lib.requestModel, model, 10000) then
                if street ~= pieces then return SetModelAsNoLongerNeeded(model) end
                local x, y = spot((left and -1 or 1) * (g.on == 'wall' and 4.0 or WIDE / 2), ahead)
                local z = foot + (g.on == 'wall' and WALL_FOOT or 0.1)
                local entity = CreateObjectNoOffset(model, x, y, z, false, false, false)
                SetModelAsNoLongerNeeded(model)
                SetEntityHeading(entity, g.on == 'wall' and heading + (left and -90.0 or 90.0) or heading)
                FreezeEntityPosition(entity, true)
                DpsDressSlot(g.on, slot, m[1])
                pieces[#pieces + 1] = { entity = entity, kind = g.on, slot = slot, at = vec3(x, y, z), name = m[2], group = g.group }
            else
                print(('[dps_housing] materials: no piece for %s %s'):format(g.on, slot))
            end
        end
    end
    print(('[dps_housing] materials: %s pieces up'):format(#pieces))

    -- The name of the nearest one, while the street stands.
    CreateThread(function()
        local shown
        while street == pieces do
            local me, near, best = GetEntityCoords(PlayerPedId()), nil, 3.2
            for _, s in ipairs(pieces) do
                local d = #(me.xy - s.at.xy)
                if d < best then near, best = s, d end
            end
            if near ~= shown then
                shown = near
                if near then lib.showTextUI(('%s: %s'):format(near.group, near.name)) else lib.hideTextUI() end
            end
            Wait(200)
        end
    end)
end

RegisterCommand('materials', function(_, args)
    -- The street and the sample home use the same slots, so only one stands at a time.
    local up = street
    clearStreet()
    if args[1] ~= 'house' and up then return end
    -- The same question /garagepark asks: is this staff?
    if not lib.callback.await('dps_housing:garagePark', false) then
        return lib.notify({ title = 'Materials', description = 'Staff only.', type = 'error' })
    end
    if args[1] == 'house' or DpsInSampleHome() then return DpsSampleHome(args[2] == '2' and 2 or 1) end
    buildStreet()
end, false)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then clearStreet() end
end)
