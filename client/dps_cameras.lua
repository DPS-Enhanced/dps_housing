-- Door cameras: the Home Cameras phone app and the feed itself.

local APP_ID = 'dps_homecams'
local RES = GetCurrentResourceName()

local function register()
    if GetResourceState('sd-phone') ~= 'started' then return end
    -- sd-phone answers a refusal with false and a reason; it does not throw.
    local ok, added, why = pcall(function()
        return exports['sd-phone']:addCustomApp({
            identifier = APP_ID,
            name = 'Home Cameras',
            description = 'See who is at your door',
            developer = 'DPS Housing',
            defaultApp = true,
            size = 90,
            ui = RES .. '/html/cameras/index.html',
            icon = ('https://cfx-nui-%s/html/cameras/icon.svg'):format(RES),
        })
    end)
    if not ok then print(('[dps_housing] Home Cameras app not added to the phone: %s'):format(added))
    elseif added == false then print(('[dps_housing] sd-phone refused the Home Cameras app: %s'):format(why)) end
end

AddEventHandler('sd-phone:ready', register)
CreateThread(function()
    Wait(1000)
    register()
end)

local feed

local function stop()
    if not feed then return end
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(feed.cam, false)
    ClearFocus()
    ClearTimecycleModifier()
    FreezeEntityPosition(cache.ped, false)
    lib.hideTextUI()
    feed = nil
    TriggerServerEvent('dps_housing:cameras:stop')
    print('[dps_housing] door camera closed')
end

local function watch(id)
    if feed then return end
    local c = lib.callback.await('dps_housing:cameras:watch', false, id)
    if not c then
        lib.notify({ description = 'That camera is not answering.', type = 'error' })
        return
    end

    if GetResourceState('sd-phone') == 'started' then pcall(function() exports['sd-phone']:close() end) end

    print(('[dps_housing] door camera of property %s opened'):format(tostring(id)))
    local yaw, pitch = c.h + 180.0, -15.0
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', c.x, c.y, c.z + 2.3, pitch, 0.0, yaw, 70.0, false, 2)
    SetFocusPosAndVel(c.x, c.y, c.z, 0.0, 0.0, 0.0)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)
    SetTimecycleModifier('scanline_cam_cheap')
    SetTimecycleModifierStrength(1.0)
    FreezeEntityPosition(cache.ped, true)
    lib.showTextUI(('%s  |  Mouse: look  |  [Backspace] Close'):format(c.street))

    feed = { cam = cam }
    CreateThread(function()
        while feed do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            yaw = yaw - GetDisabledControlNormal(0, 1) * 4.0
            pitch = math.max(-60.0, math.min(20.0, pitch - GetDisabledControlNormal(0, 2) * 4.0))
            SetCamRot(cam, pitch, 0.0, yaw, 2)
            if IsDisabledControlJustReleased(0, 177) then stop() end
            Wait(0)
        end
    end)
end

---Watch a home's door camera: used by the phone app and by My places on the housing screen.
DpsWatchCamera = watch

RegisterNUICallback('camList', function(_, cb)
    cb(lib.callback.await('dps_housing:cameras:list', false) or {})
end)

RegisterNUICallback('camWatch', function(data, cb)
    cb(true)
    local id = data and data.id
    if id then CreateThread(function() watch(id) end) end
end)

AddEventHandler('onResourceStop', function(res)
    if res == RES then stop() end
end)
