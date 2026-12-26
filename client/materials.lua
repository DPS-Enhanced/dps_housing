-- Puts a material on the building pieces of dps_housing_props.
--
-- There are 60 walls and 60 floors made to be dressed. Each number has its own blank picture,
-- shared by every shape of that number: wall 7, half wall 7 and doorway 7 always match. So a
-- number is a slot: give slot 7 a material and every piece with that number wears it. The game
-- does this for one player's screen only, so each player's game sets the slots for itself.

-- The 10 ft walls (kq_shellbuilder_props, set 'kq' in shared/plan.lua) work the same way.

-- for each set: where the blank pictures are, and what the picture of a slot is called
local BLANK <const> = {
    qs = { dict = 'qs_hsc_customs', wall = 'walls_%02d', floor = 'floors_%02d', bumps = '_n' },
    kq = { dict = 'kq_shellbuilder_custom', wall = 'kq_sb_wall_tx_%d', floor = 'kq_sb_tile_%d', face = '_d', bumps = '_n' },
}
local KQ <const> = { wall = 'wall_xcustom', doorway = 'doorway_xcustom', wallhole = 'wall_window_xcustom', halfwall = 'halfwall_xcustom',
    quarterwall = 'quartwall_xcustom', arch = 'arch_xcustom', floor = 'tile_xcustom' }
local LOOKS = 'qs_mlo_textures'    -- where the materials are
local SLOTS = 60

local worn = { qs = { wall = {}, floor = {} }, kq = { wall = {}, floor = {} } } -- slot -> material id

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

---Loads the materials and the blank pictures of a set. Call it before dressing slots of that set.
---@param set 'qs'|'kq'
---@return boolean
function DpsMaterialsReady(set)
    for _, name in ipairs({ BLANK[set].dict, LOOKS }) do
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
---@param set 'qs'|'kq'
function DpsDressSlot(kind, slot, id, set)
    local on, b = worn[set][kind], BLANK[set]
    if not on or slot < 1 or slot > SLOTS or on[slot] == id then return end
    local blank = b[kind]:format(slot)
    local face, bumps = blank .. (b.face or ''), blank .. b.bumps
    if on[slot] then
        RemoveReplaceTexture(b.dict, face)
        RemoveReplaceTexture(b.dict, bumps)
    end
    local m = id and DpsMaterialById[id]
    on[slot] = m and id or nil
    if not m then return end
    AddReplaceTexture(b.dict, face, LOOKS, 'qs_' .. id)
    if not m.flat then AddReplaceTexture(b.dict, bumps, LOOKS, 'qs_' .. id .. '_n') end
end

---The model for a slot: qs_hsc_custom_wall_07, qs_hsc_custom_doorway_07 and so on.
---Stairs come in three kinds with their own look: qs_hsc_stairs_01 to 03. Only 01 has handrails.
---The 10 ft walls have one staircase that is exactly one floor high, number 6.
---@param shape 'wall'|'halfwall'|'quarterwall'|'wallhole'|'doorway'|'floor'|'stairs'
function DpsPieceModel(shape, slot, set)
    if set == 'kq' then return shape == 'stairs' and 'kq_sb_stairs_6' or ('kq_sb_%s_%d'):format(KQ[shape], slot) end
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
        DpsDressSlot(s.kind, s.slot, nil, 'qs')
    end
    lib.hideTextUI()
end
DpsMaterialsClear = clearStreet

local loading = false

local function buildStreet()
    if loading then return end
    loading = true
    if not HasStreamedTextureDictLoaded(LOOKS) then
        lib.notify({ title = 'Materials', description = 'Getting the materials. The first time takes a moment.', type = 'inform' })
    end
    local ready = DpsMaterialsReady('qs')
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
            local model = joaat(DpsPieceModel(g.on, slot, 'qs'))
            if pcall(lib.requestModel, model, 10000) then
                if street ~= pieces then return SetModelAsNoLongerNeeded(model) end
                local x, y = spot((left and -1 or 1) * (g.on == 'wall' and 4.0 or WIDE / 2), ahead)
                local z = foot + (g.on == 'wall' and WALL_FOOT or 0.1)
                local entity = CreateObjectNoOffset(model, x, y, z, false, false, false)
                SetModelAsNoLongerNeeded(model)
                SetEntityHeading(entity, g.on == 'wall' and heading + (left and -90.0 or 90.0) or heading)
                FreezeEntityPosition(entity, true)
                DpsDressSlot(g.on, slot, m[1], 'qs')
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

RegisterCommand('materials', function()
    if street then return clearStreet() end
    -- A build uses the same slots, so only one stands at a time.
    if DpsBuildUp() then return lib.notify({ title = 'Materials', description = 'Leave this home first.', type = 'error' }) end
    -- The same question /garagepark asks: is this staff?
    if not lib.callback.await('dps_housing:garagePark', false) then
        return lib.notify({ title = 'Materials', description = 'Staff only.', type = 'error' })
    end
    buildStreet()
end, false)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then clearStreet() end
end)
