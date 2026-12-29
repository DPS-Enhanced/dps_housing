-- The garage park (shared/garage_park.lua). Each garage shell is drawn for a player who comes
-- within reach of its spot and removed when they go. While it is drawn the player is indoors:
-- no sun, no rain. /garagepark takes staff into one, to set it up as a garage inside.

local REACH = 120.0
local drawn = {}    -- index in GaragePark -> the shell object
local inside = 0    -- how many shells are drawn; indoors while above 0
local cameFrom      -- where /garagepark took the player from

local function indoors(on)
    TriggerEvent(on and 'qb-weathersync:client:DisableSync' or 'qb-weathersync:client:EnableSync')
end

local function draw(i, spot)
    if drawn[i] then return end
    local model = joaat(spot.model)
    if not IsModelInCdimage(model) then
        return print(('[dps_housing] garage park: model %s is not streamed'):format(spot.model))
    end
    lib.requestModel(model)
    local shell = CreateObjectNoOffset(model, spot.coords.x, spot.coords.y, spot.coords.z, false, false, false)
    FreezeEntityPosition(shell, true)
    SetModelAsNoLongerNeeded(model)
    drawn[i] = shell
    inside = inside + 1
    if inside == 1 then indoors(true) end
end

local function clear(i)
    local shell = drawn[i]
    if not shell then return end
    if DoesEntityExist(shell) then DeleteEntity(shell) end
    drawn[i] = nil
    inside = inside - 1
    if inside == 0 then indoors(false) end
end

for i, spot in ipairs(GaragePark) do
    lib.points.new({
        coords = spot.coords,
        distance = REACH,
        onEnter = function() draw(i, spot) end,
        onExit = function() clear(i) end,
    })
end

---Whether a shell of the park stands there now.
function DpsParkDrawn(i) return drawn[i] ~= nil and DoesEntityExist(drawn[i]) end

---The shells of the park, for the real estate screen: number and model, and whether it is streamed.
function DpsGaragePark()
    local list = {}
    for i, spot in ipairs(GaragePark) do
        list[i] = { i = i, model = spot.model, there = IsModelInCdimage(joaat(spot.model)) }
    end
    return list
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for i in pairs(drawn) do clear(i) end
end)

---Staff: /garagepark 1 goes into shell 1, /garagepark alone goes back to where you were.
RegisterCommand('garagepark', function(_, args)
    if not lib.callback.await('dps_housing:garagePark', false) then
        return lib.notify({ type = 'error', description = 'Staff only' })
    end
    local i = tonumber(args[1])
    if not i then
        if not cameFrom then
            return lib.notify({ type = 'info', description = ('Garage park: /garagepark 1 to %d'):format(#GaragePark) })
        end
        SetEntityCoordsNoOffset(cache.ped, cameFrom.x, cameFrom.y, cameFrom.z, false, false, false)
        cameFrom = nil
        return
    end
    local spot = GaragePark[i]
    if not spot then return lib.notify({ type = 'error', description = ('No garage shell %d'):format(i) }) end
    cameFrom = cameFrom or GetEntityCoords(cache.ped)
    DoScreenFadeOut(250)
    Wait(250)
    FreezeEntityPosition(cache.ped, true)
    SetEntityCoordsNoOffset(cache.ped, spot.coords.x, spot.coords.y, spot.coords.z, false, false, false)
    local waited = 0
    while not drawn[i] and waited < 5000 do
        Wait(100)
        waited = waited + 100
    end
    -- the middle of the shell, a little above its floor
    local low, high = GetModelDimensions(joaat(spot.model))
    local at = drawn[i] and GetOffsetFromEntityInWorldCoords(drawn[i], (low.x + high.x) / 2, (low.y + high.y) / 2, low.z + 1.5) or spot.coords
    SetEntityCoordsNoOffset(cache.ped, at.x, at.y, at.z, false, false, false)
    Wait(500)
    FreezeEntityPosition(cache.ped, false)
    DoScreenFadeIn(250)
    lib.notify({ type = 'info', description = ('%s. /garagepark takes you back'):format(spot.model) })
end, false)
