local CurrentWeather = Config.StartWeather
local lastWeather = CurrentWeather
local zoneWeathers = {}
local currentZone = MainWeatherZone
local lastZone = nil
local blackout = Config.Blackout
local blackoutVehicle = Config.BlackoutVehicle
local disable = Config.Disabled

-- time (synced from server)
local syncBase = 0
local syncOffset = Config.TimeOffset
local syncFreeze = Config.FreezeTime
local syncScale = Config.RealTimeSync and 1 or Config.TimeScale
local syncReceivedAt = GetGameTimer()
local timeReceived = false

-- weathersync features
local permanentSnow = Config.PermanentSnow
local snowOnGround = false
local pendingTransition = nil
local windDirection = Config.WindDirection + 0.0
local windSpeed = Config.WindSpeed + 0.0
local currentWindDirection = windDirection

-- personal sync (/weathersync, /mytime, /myweather)
local syncEnabled = true
local myTime = nil
local myWeather = nil
local myPermanentSnow = false

local forecastIsDisplayed = false
local adminUiIsOpen = false

-- ============================================================
--  HELPERS (from weathersync, GTA only)
-- ============================================================
local function isInCayoPerico(x, y)
    return x >= 2000 and y <= -3500 and x <= 6500 and y >= -7000
end

local snowyWeather = {BLIZZARD = true, SNOW = true, SNOWLIGHT = true, XMAS = true}

local function isSnowyWeather(weather)
    return snowyWeather[weather] == true
end

local function translateWeatherForRegion(weather, x, y)
    if Config.DisableSnowOnCayoPerico and isSnowyWeather(weather) and isInCayoPerico(x, y) then
        return 'CLEAR'
    end
    return weather
end

local function translateWindForAltitude(direction, speed)
    local ped = PlayerPedId()
    local altitudeSea = GetEntityCoords(ped).z
    local altitudeTerrain = GetEntityHeightAboveGround(ped)

    local directionMultiplier = math.floor(altitudeSea / Config.WindShearInterval)
    local speedMultiplier = math.floor(altitudeTerrain / Config.WindShearInterval)

    direction = (direction + directionMultiplier * Config.WindShearDirection) % 360
    if speed > 0 then
        speed = speed + speedMultiplier * Config.WindShearSpeed
    end
    return direction, speed
end

local function getCardinalDirection(h)
    local dirs = {'N', 'NO', 'O', 'SO', 'S', 'SW', 'W', 'NW'}
    return dirs[(math.floor(((h % 360) + 22.5) / 45) % 8) + 1]
end

local function notify(msg, type)
    TriggerEvent('QBCore:Notify', msg, type)
end

-- ============================================================
--  PERSONAL SYNC
-- ============================================================
local function setSyncEnabled(toggle)
    toggle = toggle and true or false
    if syncEnabled == toggle then return end
    syncEnabled = toggle
    if syncEnabled then
        myTime = nil
        myWeather = nil
        myPermanentSnow = false
        TriggerServerEvent('qb-weathersync:server:RequestStateSync')
    end
    notify(syncEnabled and Lang:t('sync.on') or Lang:t('sync.off'))
end

local function toggleSync()
    setSyncEnabled(not syncEnabled)
end

local function setMyWeather(weather, transition, snow)
    setSyncEnabled(false)
    myWeather = string.upper(weather)
    myPermanentSnow = snow and true or false
    pendingTransition = math.max(0.1, tonumber(transition) or 5.0)
end

local function setMyTime(h, m)
    setSyncEnabled(false)
    myTime = {hour = tonumber(h) or 0, minute = tonumber(m) or 0}
end

-- ============================================================
--  EVENTS
-- ============================================================
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    disable = false
    TriggerServerEvent('qb-weathersync:server:RequestStateSync')
end)

RegisterNetEvent('qb-weathersync:client:EnableSync', function()
    disable = false
    TriggerServerEvent('qb-weathersync:server:RequestStateSync')
end)

RegisterNetEvent('qb-weathersync:client:DisableSync', function()
    disable = true
    snowOnGround = false
    SetRainLevel(0.0)
    SetWeatherTypePersist('CLEAR')
    SetWeatherTypeNow('CLEAR')
    SetWeatherTypeNowPersist('CLEAR')
    NetworkOverrideClockTime(18, 0, 0)
end)

RegisterNetEvent('qb-weathersync:client:SyncWeather', function(NewWeather, newblackout, newPermanentSnow, transition, newZoneWeathers)
    local oldZoneWeather = zoneWeathers[currentZone] or CurrentWeather
    CurrentWeather = NewWeather
    if type(newZoneWeathers) == 'table' then zoneWeathers = newZoneWeathers end
    local newZoneWeather = zoneWeathers[currentZone] or CurrentWeather
    if newZoneWeather ~= oldZoneWeather and transition then
        pendingTransition = math.max(0.1, tonumber(transition) or 15.0)
    end
    blackout = newblackout
    if newPermanentSnow ~= nil then permanentSnow = newPermanentSnow end
end)

RegisterNetEvent('qb-weathersync:client:SyncTime', function(base, offset, freeze, scale)
    syncFreeze = freeze
    syncOffset = offset
    syncBase = base
    if scale then syncScale = scale end
    syncReceivedAt = GetGameTimer()
    timeReceived = true
end)

RegisterNetEvent('qb-weathersync:client:SyncWind', function(direction, speed)
    windDirection = direction + 0.0
    windSpeed = speed + 0.0
end)

RegisterNetEvent('qb-weathersync:client:togglePersonalSync', toggleSync)
RegisterNetEvent('qb-weathersync:client:setSyncEnabled', setSyncEnabled)
RegisterNetEvent('qb-weathersync:client:setMyWeather', setMyWeather)
RegisterNetEvent('qb-weathersync:client:setMyTime', setMyTime)

-- ============================================================
--  WEATHER LOOP
-- ============================================================
local function getTargetWeather()
    if not syncEnabled and myWeather then
        return myWeather
    end
    local coords = GetEntityCoords(PlayerPedId())
    currentZone = GetWeatherZoneAt(coords.x, coords.y, coords.z)
    local weather = zoneWeathers[currentZone] or CurrentWeather
    return translateWeatherForRegion(weather, coords.x, coords.y)
end

CreateThread(function()
    while true do
        if not disable then
            local target = getTargetWeather()
            local zoneChanged = lastZone ~= nil and lastZone ~= currentZone
            lastZone = currentZone
            if lastWeather ~= target then
                lastWeather = target
                local transition = pendingTransition or (zoneChanged and Config.ZoneTransition) or 15.0
                pendingTransition = nil
                SetWeatherTypeOverTime(target, transition)
                Wait(math.floor(transition * 1000))
            end
            Wait(100) -- Wait 0 seconds to prevent crashing.
            SetArtificialLightsState(blackout)
            SetArtificialLightsStateAffectsVehicles(blackoutVehicle)
            ClearOverrideWeather()
            ClearWeatherTypePersist()
            SetWeatherTypePersist(lastWeather)
            SetWeatherTypeNow(lastWeather)
            SetWeatherTypeNowPersist(lastWeather)

            -- snow on ground (weathersync)
            local coords = GetEntityCoords(PlayerPedId())
            local onCayo = Config.DisableSnowOnCayoPerico and isInCayoPerico(coords.x, coords.y)
            local permSnow = syncEnabled and permanentSnow or (not syncEnabled and myPermanentSnow)
            snowOnGround = (permSnow and not onCayo) or (Config.DynamicSnow and isSnowyWeather(lastWeather)) or false

            if lastWeather == 'RAIN' then
                SetRainLevel(0.3)
            elseif lastWeather == 'THUNDER' then
                SetRainLevel(0.5)
            else
                SetRainLevel(0.0)
            end
        else
            Wait(1000)
        end
    end
end)

-- snow effects (weathersync)
CreateThread(function()
    local snowActive = nil
    while true do
        local active = (not disable) and snowOnGround
        ForceSnowPass(active)
        SetForceVehicleTrails(active)
        SetForcePedFootstepsTracks(active)
        if active ~= snowActive then
            snowActive = active
            if active then
                RequestNamedPtfxAsset('core_snow')
                local timeout = GetGameTimer() + 5000
                while not HasNamedPtfxAssetLoaded('core_snow') and GetGameTimer() < timeout do
                    Wait(0)
                end
                UseParticleFxAssetNextCall('core_snow')
            else
                RemoveNamedPtfxAsset('core_snow')
            end
        end
        Wait(1000)
    end
end)

-- slippery roads on snow (like XMAS)
local modified = nil -- {vehicle, tractionMax, tractionMin, lowSpeed}

local function restoreGrip()
    if modified and DoesEntityExist(modified.vehicle) then
        SetVehicleHandlingFloat(modified.vehicle, 'CHandlingData', 'fTractionCurveMax', modified.tractionMax)
        SetVehicleHandlingFloat(modified.vehicle, 'CHandlingData', 'fTractionCurveMin', modified.tractionMin)
        SetVehicleHandlingFloat(modified.vehicle, 'CHandlingData', 'fLowSpeedTractionLossMult', modified.lowSpeed)
    end
    modified = nil
end

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then restoreGrip() end
end)

CreateThread(function()
    while true do
        local wait = 1000
        if Config.SlipperySnow then
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            local isDriver = vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped
            local active = isDriver and not disable and snowOnGround
                and (Config.SlipperySnowOnXmas or lastWeather ~= 'XMAS')

            if modified and (not active or modified.vehicle ~= vehicle) then
                restoreGrip()
            end

            if active and not modified then
                local tractionMax = GetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fTractionCurveMax')
                local tractionMin = GetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fTractionCurveMin')
                local lowSpeed = GetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fLowSpeedTractionLossMult')
                modified = {vehicle = vehicle, tractionMax = tractionMax, tractionMin = tractionMin, lowSpeed = lowSpeed}
                SetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fTractionCurveMax', tractionMax * Config.SlipperySnowGrip)
                SetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fTractionCurveMin', tractionMin * Config.SlipperySnowGrip)
                SetVehicleHandlingFloat(vehicle, 'CHandlingData', 'fLowSpeedTractionLossMult', lowSpeed * Config.SlipperySnowLowSpeed)
            end
            if vehicle ~= 0 then wait = 500 end
        elseif modified then
            restoreGrip()
        end
        Wait(wait)
    end
end)

-- wind incl. altitude (weathersync)
CreateThread(function()
    while true do
        if not disable then
            local direction, speed = translateWindForAltitude(windDirection, windSpeed)
            SetWindDirection(direction)
            currentWindDirection = direction
            if speed > 0 then
                SetWindSpeed(math.min(12.0, speed))
            end
        end
        Wait(1000)
    end
end)

-- ============================================================
--  TIME LOOP
-- ============================================================
CreateThread(function()
    while true do
        if disable then
            Wait(1000)
        elseif not syncEnabled and myTime then
            NetworkOverrideClockTime(myTime.hour, myTime.minute, 0)
            Wait(0)
        elseif timeReceived then
            local total = syncBase + syncOffset
            if not syncFreeze then
                -- smooth progression between server syncs
                total = total + (GetGameTimer() - syncReceivedAt) / 1000 * syncScale / 60
            end
            total = total % 1440
            local hour = math.floor(total / 60)
            local minute = math.floor(total % 60)
            local second = math.floor((total * 60) % 60)
            NetworkOverrideClockTime(hour, minute, second)
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- ============================================================
--  FORECAST HUD (/forecast)
-- ============================================================
local function useMetric()
    return ShouldUseMetricMeasurements()
end

RegisterNetEvent('qb-weathersync:client:toggleForecast', function()
    forecastIsDisplayed = not forecastIsDisplayed

    if forecastIsDisplayed then
        CreateThread(function()
            while forecastIsDisplayed do
                TriggerServerEvent('qb-weathersync:server:requestForecast', currentZone)
                Wait(1000)
            end
        end)
    end

    SendNUIMessage({action = 'toggleForecast', show = forecastIsDisplayed})
end)

RegisterNetEvent('qb-weathersync:client:updateForecast', function(forecast, zoneName)
    if not forecastIsDisplayed then return end
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)

    for i = 1, #forecast do
        forecast[i].time = string.format('%.2d:%.2d', forecast[i].hour, forecast[i].minute)
        forecast[i].weather = translateWeatherForRegion(forecast[i].weather, pos.x, pos.y)
        forecast[i].wind = getCardinalDirection(forecast[i].wind)
    end

    local speed = GetWindSpeed() * 3.6
    local windStr
    if useMetric() then
        windStr = string.format('%d km/h %s', math.floor(speed), getCardinalDirection(currentWindDirection))
    else
        windStr = string.format('%d mph %s', math.floor(speed * 0.621371), getCardinalDirection(currentWindDirection))
    end

    SendNUIMessage({
        action = 'updateForecast',
        forecast = forecast,
        wind = windStr,
        syncEnabled = syncEnabled,
        altitudeSea = math.floor(pos.z),
        altitudeTerrain = math.floor(GetEntityHeightAboveGround(ped)),
        labels = {
            title = Lang:t('ui.forecast') .. ((#WeatherZones > 1 and WeatherZoneByName[zoneName]) and (' - ' .. (WeatherZoneByName[zoneName].label or zoneName)) or ''),
            sync = Lang:t('ui.sync'),
        },
    })
end)

-- ============================================================
--  ADMIN UI (/weatherui)
-- ============================================================
RegisterNetEvent('qb-weathersync:client:openAdminUi', function()
    if adminUiIsOpen then return end
    adminUiIsOpen = true

    CreateThread(function()
        while adminUiIsOpen do
            TriggerServerEvent('qb-weathersync:server:requestAdminUi')
            Wait(1000)
        end
    end)

    SetNuiFocus(true, true)
    SendNUIMessage({action = 'openAdminUi'})
end)

RegisterNetEvent('qb-weathersync:client:updateAdminUi', function(state)
    state.nextChangeIn = string.format('%d:%.2d', math.floor(state.nextChangeIn / 60), state.nextChangeIn % 60)
    SendNUIMessage({action = 'updateAdminUi', state = state})
end)

RegisterNUICallback('setTime', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:setTime', tonumber(data.hour), tonumber(data.minute))
    cb('ok')
end)

RegisterNUICallback('setFreezeTime', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:toggleFreezeTime', data.freeze == true)
    cb('ok')
end)

RegisterNUICallback('setTimescale', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:setTimescale', tonumber(data.timescale))
    cb('ok')
end)

RegisterNUICallback('setWeather', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:setWeather', data.weather, tonumber(data.transition), data.zone)
    cb('ok')
end)

RegisterNUICallback('setDynamicWeather', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:toggleDynamicWeather', data.dynamic == true)
    cb('ok')
end)

RegisterNUICallback('setPermanentSnow', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:togglePermanentSnow', data.snow == true)
    cb('ok')
end)

RegisterNUICallback('setBlackout', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:toggleBlackout', data.blackout == true)
    cb('ok')
end)

RegisterNUICallback('setWind', function(data, cb)
    TriggerServerEvent('qb-weathersync:server:setWind', tonumber(data.direction), tonumber(data.speed), data.freeze == true)
    cb('ok')
end)

RegisterNUICallback('closeAdminUi', function(_, cb)
    SetNuiFocus(false, false)
    adminUiIsOpen = false
    cb('ok')
end)

RegisterNUICallback('getLabels', function(_, cb)
    cb({
        time = Lang:t('ui.time'), currentTime = Lang:t('ui.current_time'), setTime = Lang:t('ui.set_time'),
        freezeTime = Lang:t('ui.freeze_time'), timescale = Lang:t('ui.timescale'),
        weather = Lang:t('ui.weather'), currentWeather = Lang:t('ui.current_weather'), setWeather = Lang:t('ui.set_weather'),
        transition = Lang:t('ui.transition'), dynamicWeather = Lang:t('ui.dynamic_weather'), nextChange = Lang:t('ui.next_change'),
        permanentSnow = Lang:t('ui.permanent_snow'), blackout = Lang:t('ui.blackout'),
        wind = Lang:t('ui.wind'), direction = Lang:t('ui.direction'), speed = Lang:t('ui.speed'), freezeWind = Lang:t('ui.freeze_wind'),
        apply = Lang:t('ui.apply'), close = Lang:t('ui.close'), realtime = Lang:t('ui.realtime'),
        zone = Lang:t('ui.zone'), allZones = Lang:t('ui.all_zones'),
    })
end)

-- /weatherzone: shows position, GTA zone name and weather zone
RegisterNetEvent('qb-weathersync:client:showZone', function()
    local coords = GetEntityCoords(PlayerPedId())
    local zoneName = GetWeatherZoneAt(coords.x, coords.y, coords.z)
    local zone = WeatherZoneByName[zoneName]
    local msg = Lang:t('zone.info', {
        x = math.floor(coords.x), y = math.floor(coords.y), z = math.floor(coords.z),
        gamezone = GetNameOfZone(coords.x, coords.y, coords.z),
        zone = zone and zone.label or zoneName,
        weather = zoneWeathers[zoneName] or CurrentWeather,
    })
    notify(msg)
    print('[qb-weathersync] ' .. msg)
end)

-- ============================================================
--  CLIENT EXPORTS (weathersync)
-- ============================================================
exports('isSnowOnGround', function() return snowOnGround end)
exports('getCurrentZone', function() return currentZone end)
exports('setSyncEnabled', setSyncEnabled)
exports('toggleSync', toggleSync)
exports('setMyWeather', setMyWeather)
exports('setMyTime', setMyTime)

CreateThread(function()
    SetNuiFocus(false, false)
    TriggerServerEvent('qb-weathersync:server:RequestStateSync')
end)
