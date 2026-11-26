local QBCore = exports['qb-core']:GetCoreObject()
local CurrentWeather = Config.StartWeather
local baseTime = 0
local timeOffset = Config.TimeOffset
local freezeTime = Config.FreezeTime
local blackout = Config.Blackout

-- weathersync features
local timeScale = Config.TimeScale
local weatherPatterns = {}
local zoneState = {}    -- zone name -> {weather = , forecast = {}}
local windForecast = {}
local nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
local currentWindDirection = Config.WindDirection + 0.0
local currentWindSpeed = Config.WindSpeed + 0.0
local windIsFrozen = Config.WindIsFrozen
local permanentSnow = Config.PermanentSnow

-- real time api
local apiTimestamp = nil
local apiFetchedAt = nil

--- Is the source a client or the server
--- @param src string | number - source to check
--- @return int - source
local function getSource(src)
    return src == '' and 0 or src
end

--- Does source have permissions to run admin commands
--- @param src number - Source to check
--- @return boolean - has permission
local function isAllowedToChange(src)
    return src == 0 or QBCore.Functions.HasPermission(src, "admin") or IsPlayerAceAllowed(src, 'command')
end

local function notify(src, msg, type)
    if src and src > 0 then
        TriggerClientEvent('QBCore:Notify', src, msg, type)
    else
        print(msg)
    end
end

local function isValidWeather(weather)
    if type(weather) ~= 'string' then return false end
    weather = string.upper(weather)
    for _, weatherType in pairs(Config.AvailableWeatherTypes) do
        if weatherType == weather then return true end
    end
    return false
end

-- ============================================================
--  TIME
-- ============================================================

--- Effective scale (in-game seconds per real second)
local function getEffectiveScale()
    return Config.RealTimeSync and 1 or timeScale
end

--- Calculates the base time in in-game minutes
local function computeBaseTime()
    if Config.RealTimeSync then
        local t
        if apiTimestamp then
            t = os.date('!*t', apiTimestamp + (os.time() - apiFetchedAt))
        else
            t = os.date('*t') -- server OS time
        end
        return t.hour * 60 + t.min + t.sec / 60
    end
    return os.time() * timeScale / 60
end

--- Current in-game time in minutes (0 - 1439.99)
local function getGameMinutes()
    return (baseTime + timeOffset) % 1440
end

--- Sets time offset based on minutes provided
--- @param minute number - Minutes to offset by
local function shiftToMinute(minute)
    timeOffset = timeOffset - (((baseTime + timeOffset) % 60) - minute)
end

--- Sets time offset based on hour provided
--- @param hour number - Hour to offset by
local function shiftToHour(hour)
    timeOffset = timeOffset - ((math.floor((baseTime + timeOffset) / 60) % 24) - hour) * 60
end

local function syncTime(target)
    TriggerClientEvent('qb-weathersync:client:SyncTime', target or -1, baseTime, timeOffset, freezeTime, getEffectiveScale())
end

--- Sets sun position based on time to specified
--- @param hour number|string - Hour to set (0-24)
--- @param minute number|string `optional` - Minute to set (0-60)
--- @return boolean - success
local function setTime(hour, minute)
    local argh = tonumber(hour)
    local argm = tonumber(minute) or 0
    if argh == nil or argh < 0 or argh > 24 or argm < 0 then
        print(Lang:t('time.invalid'))
        return false
    end
    shiftToHour((argh < 24) and argh or 0)
    shiftToMinute((argm < 60) and argm or 0)
    print(Lang:t('time.change', {value = argh, value2 = argm}))
    syncTime()
    return true
end

--- Sets the timescale (in-game seconds per real second)
--- @param scale number
--- @return boolean - success
local function setTimescale(scale)
    scale = tonumber(scale)
    if not scale or scale <= 0 then return false end
    local oldBase = baseTime
    timeScale = scale + 0.0
    baseTime = computeBaseTime()
    timeOffset = timeOffset + oldBase - baseTime -- keep the current in-game time
    syncTime()
    return true
end

local function resetTimescale()
    return setTimescale(Config.TimeScale)
end

--- Sets or toggles time freeze state and returns the state
--- @param state boolean `optional` - Enable time freeze?
--- @return boolean - Time freeze state
local function setTimeFreeze(state)
    if state == nil then state = not freezeTime end
    freezeTime = state and true or false
    syncTime()
    return freezeTime
end

--- Retrieves the current time from api.timezonedb.com
local function retrieveTimeFromApi()
    if not Config.RealTimeApiKey or Config.RealTimeApiKey == '' or Config.RealTimeApiKey == 'REPLACE_ME_TO_YOUR_API' then
        return
    end
    local url = "https://api.timezonedb.com/v2.1/get-time-zone?key=" .. Config.RealTimeApiKey .. "&format=json&by=zone&zone=" .. Config.RealTimeZone
    PerformHttpRequest(url, function(statusCode, response)
        if statusCode == 200 and response then
            local data = json.decode(response)
            if data and data.timestamp then
                apiTimestamp = data.timestamp -- local time of the zone as unix timestamp
                apiFetchedAt = os.time()
                return
            end
        end
        -- keep extrapolating from the last successful value, otherwise OS time is used
    end, "GET", nil, nil)
end

-- ============================================================
--  WEATHER
-- ============================================================

--- Old qb-weathersync logic (used when Config.UseWeatherPattern = false)
local function legacyNextWeather(weather)
    if weather == "CLEAR" or weather == "CLOUDS" or weather == "EXTRASUNNY" then
        return (math.random(1, 5) > 2) and "CLEARING" or "OVERCAST" -- 60/40 chance
    elseif weather == "CLEARING" or weather == "OVERCAST" then
        local new = math.random(1, 6)
        if new == 1 then return (weather == "CLEARING") and "FOGGY" or "RAIN"
        elseif new == 2 then return "CLOUDS"
        elseif new == 3 then return "CLEAR"
        elseif new == 4 then return "EXTRASUNNY"
        elseif new == 5 then return "SMOG"
        else return "FOGGY"
        end
    elseif weather == "THUNDER" or weather == "RAIN" then return "CLEARING"
    elseif weather == "SMOG" or weather == "FOGGY" then return "CLEAR"
    end
    return "CLEAR"
end

local function loadWeatherPatterns()
    weatherPatterns = {}
    for name, pattern in pairs(Config.WeatherPatterns or {}) do
        weatherPatterns[name] = pattern
    end
    weatherPatterns.default = weatherPatterns.default or Config.WeatherPattern
end

local function isValidZone(name)
    return type(name) == 'string' and WeatherZoneByName[name] ~= nil
end

local function zoneLabel(name)
    local zone = WeatherZoneByName[name]
    return zone and zone.label or name
end

local function zoneNameList()
    local names = {}
    for _, zone in ipairs(WeatherZones) do names[#names + 1] = zone.name end
    return table.concat(names, ', ')
end

local function updateMainWeather()
    CurrentWeather = zoneState[MainWeatherZone].weather
end

--- Picks the next weather type of a zone (ignores freeze)
local function pickNextWeather(weather, zoneName)
    if not Config.UseWeatherPattern then
        return legacyNextWeather(weather)
    end
    local zone = WeatherZoneByName[zoneName] or {}
    local pattern = weatherPatterns[zone.pattern or 'default'] or weatherPatterns.default
    local choices = pattern[weather]
    if not choices then
        -- XMAS / HALLOWEEN stay until changed by an admin
        if weather == 'XMAS' or weather == 'HALLOWEEN' then return weather end
        -- weather that doesn't exist in this zone's pattern -> back to the zone's start weather
        local start = zone.startWeather or Config.StartWeather
        if pattern[start] then return start end
        return weather
    end
    local c = 0
    local r = math.random(1, 100)
    for weatherType, chance in pairs(choices) do
        c = c + chance
        if r <= c then
            return weatherType
        end
    end
    return weather
end

--- Next weather for the forecast (respects dynamic weather)
local function nextWeather(weather, zoneName)
    if not Config.DynamicWeather then return weather end
    return pickNextWeather(weather, zoneName)
end

local function nextWindDirection(direction)
    if windIsFrozen then return direction end
    return ((direction + math.random(0, 90) - 45) % 360) * 1.0
end

local function generateZoneForecast(zoneName)
    local state = zoneState[zoneName]
    local weather = state.weather
    state.forecast = {}
    for i = 1, Config.MaxForecast do
        weather = nextWeather(weather, zoneName)
        state.forecast[i] = weather
    end
end

local function generateWindForecast()
    local wind = currentWindDirection
    windForecast = {}
    for i = 1, Config.MaxForecast do
        wind = nextWindDirection(wind)
        windForecast[i] = wind
    end
end

--- Regenerates the forecast of all zones + wind
local function generateForecast()
    for _, zone in ipairs(WeatherZones) do
        generateZoneForecast(zone.name)
    end
    generateWindForecast()
end

local function validateWeatherPattern(pattern, name)
    local valid = true
    for weather, choices in pairs(pattern) do
        local sum = 0
        for nextType, chance in pairs(choices) do
            sum = sum + chance
            if not isValidWeather(nextType) then
                print(('^1[qb-weathersync] Pattern %s: unknown weather type %s^0'):format(name or '?', nextType))
                valid = false
            end
        end
        if sum ~= 100 then
            print(('^1[qb-weathersync] Pattern %s, %s: next stages do not add up to 100 (%s)^0'):format(name or '?', weather, sum))
            valid = false
        end
    end
    return valid
end

local function validateAll()
    for name, pattern in pairs(weatherPatterns) do
        validateWeatherPattern(pattern, name)
    end
    for _, zone in ipairs(WeatherZones) do
        if not weatherPatterns[zone.pattern or 'default'] then
            print(('^1[qb-weathersync] Zone %s: pattern "%s" does not exist^0'):format(zone.name, tostring(zone.pattern)))
        end
    end
end

local function getZoneWeathers()
    local weathers = {}
    for name, state in pairs(zoneState) do
        weathers[name] = state.weather
    end
    return weathers
end

local function syncWeather(target, transition)
    TriggerClientEvent('qb-weathersync:client:SyncWeather', target or -1, CurrentWeather, blackout, permanentSnow, transition, getZoneWeathers())
end

local function syncWind(target)
    TriggerClientEvent('qb-weathersync:client:SyncWind', target or -1, currentWindDirection, currentWindSpeed)
end

local function syncAll(target)
    syncWeather(target)
    syncTime(target)
    syncWind(target)
end

local function advanceZone(zoneName)
    local state = zoneState[zoneName]
    if #state.forecast == 0 then generateZoneForecast(zoneName) end
    state.weather = table.remove(state.forecast, 1)
    local last = state.forecast[#state.forecast] or state.weather
    state.forecast[#state.forecast + 1] = nextWeather(last, zoneName)
end

local function advanceWind()
    if #windForecast == 0 then generateWindForecast() end
    currentWindDirection = table.remove(windForecast, 1)
    local last = windForecast[#windForecast] or currentWindDirection
    windForecast[#windForecast + 1] = nextWindDirection(last)
end

--- Moves the forecast of all zones one step ahead
local function advanceForecast()
    for _, zone in ipairs(WeatherZones) do
        advanceZone(zone.name)
    end
    advanceWind()
    updateMainWeather()
    nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
end

--- Triggers event to switch weather to next stage
--- @param zoneName string `optional` - only this zone (nil = all zones)
local function nextWeatherStage(zoneName)
    if zoneName and not isValidZone(zoneName) then return false end
    if Config.DynamicWeather then
        if zoneName then
            advanceZone(zoneName)
            updateMainWeather()
        else
            advanceForecast()
        end
    else
        for _, zone in ipairs(WeatherZones) do
            if not zoneName or zone.name == zoneName then
                zoneState[zone.name].weather = pickNextWeather(zoneState[zone.name].weather, zone.name)
                generateZoneForecast(zone.name)
            end
        end
        updateMainWeather()
        if not zoneName then
            currentWindDirection = nextWindDirection(currentWindDirection)
            generateWindForecast()
            nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
        end
    end
    syncAll(-1)
    return true
end

--- Switch to a specified weather type
--- @param weather string - Weather type from Config.AvailableWeatherTypes
--- @param transition number `optional` - transition time in seconds
--- @param zoneName string `optional` - zone name (nil / 'all' = all zones)
--- @return boolean - success
local function setWeather(weather, transition, zoneName)
    if not isValidWeather(weather) then return false end
    if zoneName == 'all' and not isValidZone('all') then zoneName = nil end
    if zoneName and not isValidZone(zoneName) then return false end
    weather = string.upper(weather)
    for _, zone in ipairs(WeatherZones) do
        if not zoneName or zone.name == zoneName then
            zoneState[zone.name].weather = weather
            generateZoneForecast(zone.name)
        end
    end
    updateMainWeather()
    if not zoneName then
        nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
    end
    syncWeather(-1, tonumber(transition))
    syncWind(-1)
    return true
end

--- Resets one zone (or all zones) to their start weather
local function resetWeather(zoneName)
    if zoneName and not isValidZone(zoneName) then return false end
    for _, zone in ipairs(WeatherZones) do
        if not zoneName or zone.name == zoneName then
            zoneState[zone.name].weather = zone.startWeather or Config.StartWeather
        end
    end
    updateMainWeather()
    generateForecast()
    syncWeather(-1)
    return true
end

local function getWeatherState(zoneName)
    if zoneName and isValidZone(zoneName) then
        return zoneState[zoneName].weather
    end
    return CurrentWeather
end

--- Sets or toggles blackout state and returns the state
--- @param state boolean `optional` - enable blackout?
--- @return boolean - blackout state
local function setBlackout(state)
    if state == nil then state = not blackout end
    blackout = state and true or false
    syncAll(-1)
    return blackout
end

--- Sets or toggles dynamic weather state and returns the state
--- @param state boolean `optional` - Enable dynamic weather?
--- @return boolean - Dynamic Weather state
local function setDynamicWeather(state)
    if state == nil then state = not Config.DynamicWeather end
    Config.DynamicWeather = state and true or false
    nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
    generateForecast()
    syncAll(-1)
    return Config.DynamicWeather
end

--- Replaces a weather pattern
--- @param pattern table
--- @param name string `optional` - pattern name (default: 'default')
local function setWeatherPattern(pattern, name)
    if type(pattern) ~= 'table' then return false end
    name = name or 'default'
    validateWeatherPattern(pattern, name)
    weatherPatterns[name] = pattern
    generateForecast()
    return true
end

local function resetWeatherPattern()
    loadWeatherPatterns()
    generateForecast()
end

--- Sets or toggles permanent snow
local function setPermanentSnow(state)
    if state == nil then state = not permanentSnow end
    permanentSnow = state and true or false
    syncWeather(-1)
    return permanentSnow
end

-- ============================================================
--  WIND
-- ============================================================
local function setWind(direction, speed, frozen)
    direction = tonumber(direction)
    if not direction then return false end
    currentWindDirection = (direction % 360) + 0.0
    if speed ~= nil then
        currentWindSpeed = math.max(0.0, math.min(12.0, (tonumber(speed) or 0.0) + 0.0))
    end
    if frozen ~= nil then windIsFrozen = frozen and true or false end
    generateForecast()
    syncWind(-1)
    return true
end

local function resetWind()
    currentWindDirection = Config.WindDirection + 0.0
    currentWindSpeed = Config.WindSpeed + 0.0
    windIsFrozen = Config.WindIsFrozen
    generateForecast()
    syncWind(-1)
end

local function getWind()
    return {direction = currentWindDirection, speed = currentWindSpeed, frozen = windIsFrozen}
end

-- ============================================================
--  FORECAST
-- ============================================================

local function minutesToHM(minutes)
    minutes = minutes % 1440
    return math.floor(minutes / 60), math.floor(minutes % 60)
end

--- Builds the forecast incl. in-game time of each weather change
--- @param zoneName string `optional` - zone (default: main zone)
local function createForecast(zoneName)
    if not isValidZone(zoneName) then zoneName = MainWeatherZone end
    local state = zoneState[zoneName]
    local forecast = {}
    local now = getGameMinutes()
    local scale = getEffectiveScale()
    local h, m = minutesToHM(now)
    forecast[1] = {hour = h, minute = m, weather = state.weather, wind = currentWindDirection, now = true}

    local secondsUntilNext = math.max(0, nextWeatherChangeAt - os.time())
    for i = 1, #state.forecast do
        local realSeconds = secondsUntilNext + (i - 1) * Config.NewWeatherTimer * 60
        local gameMinutes = freezeTime and now or (now + realSeconds * scale / 60)
        local fh, fm = minutesToHM(gameMinutes)
        forecast[#forecast + 1] = {
            hour = fh,
            minute = fm,
            weather = state.forecast[i],
            wind = windForecast[i] or currentWindDirection,
            inMinutes = math.ceil(realSeconds / 60),
        }
    end
    return forecast
end

local function getAdminState()
    local h, m = minutesToHM(getGameMinutes())
    local zones = {}
    for _, zone in ipairs(WeatherZones) do
        zones[#zones + 1] = {name = zone.name, label = zone.label or zone.name, weather = zoneState[zone.name].weather}
    end
    return {
        weather = CurrentWeather,
        zones = zones,
        weatherTypes = Config.AvailableWeatherTypes,
        hour = h,
        minute = m,
        freezeTime = freezeTime,
        timeScale = timeScale,
        realTimeSync = Config.RealTimeSync,
        dynamicWeather = Config.DynamicWeather,
        blackout = blackout,
        permanentSnow = permanentSnow,
        windDirection = currentWindDirection,
        windSpeed = currentWindSpeed,
        windFrozen = windIsFrozen,
        nextChangeIn = math.max(0, nextWeatherChangeAt - os.time()),
    }
end

-- ============================================================
--  EVENTS
-- ============================================================
RegisterNetEvent('qb-weathersync:server:RequestStateSync', function()
    local target = -1
    -- a client only needs its own state, the server pushes to everyone
    if source and source ~= '' and tonumber(source) and tonumber(source) > 0 then target = source end
    syncAll(target)
end)

RegisterNetEvent('qb-weathersync:server:setWeather', function(weather, transition, zoneName)
    local src = getSource(source)
    if isAllowedToChange(src) then
        if zoneName == '' or zoneName == 'all' then zoneName = nil end
        local success = setWeather(weather, transition, zoneName)
        if src > 0 then
            if (success) then TriggerClientEvent('QBCore:Notify', src, Lang:t('weather.updated'))
            else TriggerClientEvent('QBCore:Notify', src, Lang:t('weather.invalid'))
            end
        end
    end
end)

RegisterNetEvent('qb-weathersync:server:setTime', function(hour, minute)
    local src = getSource(source)
    if isAllowedToChange(src) then
        local success = setTime(hour, minute)
        if src > 0 then
            if (success) then TriggerClientEvent('QBCore:Notify', src, Lang:t('time.change', {value = hour, value2 = minute or "00"}))
            else TriggerClientEvent('QBCore:Notify', src, Lang:t('time.invalid'))
            end
        end
    end
end)

RegisterNetEvent('qb-weathersync:server:toggleBlackout', function(state)
    local src = getSource(source)
    if isAllowedToChange(src) then
        local newstate = setBlackout(state)
        if src > 0 then
            if (newstate) then TriggerClientEvent('QBCore:Notify', src, Lang:t('blackout.enabled'))
            else TriggerClientEvent('QBCore:Notify', src, Lang:t('blackout.disabled'))
            end
        end
    end
end)

RegisterNetEvent('qb-weathersync:server:toggleFreezeTime', function(state)
    local src = getSource(source)
    if isAllowedToChange(src) then
        local newstate = setTimeFreeze(state)
        if src > 0 then
            if (newstate) then TriggerClientEvent('QBCore:Notify', src, Lang:t('time.now_frozen'))
            else TriggerClientEvent('QBCore:Notify', src, Lang:t('time.now_unfrozen'))
            end
        end
    end
end)

RegisterNetEvent('qb-weathersync:server:toggleDynamicWeather', function(state)
    local src = getSource(source)
    if isAllowedToChange(src) then
        local newstate = setDynamicWeather(state)
        if src > 0 then
            if (newstate) then TriggerClientEvent('QBCore:Notify', src, Lang:t('weather.now_unfrozen'))
            else TriggerClientEvent('QBCore:Notify', src, Lang:t('weather.now_frozen'))
            end
        end
    end
end)

-- new (weathersync)
RegisterNetEvent('qb-weathersync:server:setWind', function(direction, speed, frozen)
    local src = getSource(source)
    if not isAllowedToChange(src) then return end
    if setWind(direction, speed, frozen) then
        notify(src, Lang:t('wind.changed', {direction = math.floor(currentWindDirection), speed = currentWindSpeed}))
    else
        notify(src, Lang:t('wind.invalid'), 'error')
    end
end)

RegisterNetEvent('qb-weathersync:server:setTimescale', function(scale)
    local src = getSource(source)
    if not isAllowedToChange(src) then return end
    if setTimescale(scale) then
        notify(src, Lang:t('timescale.changed', {value = timeScale}))
        if Config.RealTimeSync then notify(src, Lang:t('timescale.realtime'), 'error') end
    else
        notify(src, Lang:t('timescale.invalid'), 'error')
    end
end)

RegisterNetEvent('qb-weathersync:server:togglePermanentSnow', function(state)
    local src = getSource(source)
    if not isAllowedToChange(src) then return end
    local newstate = setPermanentSnow(state)
    notify(src, newstate and Lang:t('snow.enabled') or Lang:t('snow.disabled'))
end)

RegisterNetEvent('qb-weathersync:server:requestForecast', function(zoneName)
    local src = source
    if not isValidZone(zoneName) then zoneName = MainWeatherZone end
    TriggerClientEvent('qb-weathersync:client:updateForecast', src, createForecast(zoneName), zoneName)
end)

RegisterNetEvent('qb-weathersync:server:requestAdminUi', function()
    local src = source
    if not isAllowedToChange(src) then return end
    TriggerClientEvent('qb-weathersync:client:updateAdminUi', src, getAdminState())
end)

-- ============================================================
--  COMMANDS
-- ============================================================
QBCore.Commands.Add('freezetime', Lang:t('help.freezecommand'), {}, false, function(source)
    local newstate = setTimeFreeze()
    if source > 0 then
        if (newstate) then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.frozenc')) end
        return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.unfrozenc'))
    end
    if (newstate) then return print(Lang:t('time.now_frozen')) end
    return print(Lang:t('time.now_unfrozen'))
end, 'admin')

QBCore.Commands.Add('freezeweather', Lang:t('help.freezeweathercommand'), {}, false, function(source)
    local newstate = setDynamicWeather()
    if source > 0 then
        if (newstate) then return TriggerClientEvent('QBCore:Notify', source, Lang:t('dynamic_weather.enabled')) end
        return TriggerClientEvent('QBCore:Notify', source, Lang:t('dynamic_weather.disabled'))
    end
    if (newstate) then return print(Lang:t('weather.now_unfrozen')) end
    return print(Lang:t('weather.now_frozen'))
end, 'admin')

QBCore.Commands.Add('weather', Lang:t('help.weathercommand'), {
    {name = Lang:t('help.weathertype'), help = Lang:t('help.availableweather')},
    {name = Lang:t('help.zonename'), help = Lang:t('help.zone', {value = zoneNameList()})},
    {name = Lang:t('help.transitionname'), help = Lang:t('help.transition')},
}, false, function(source, args)
    -- /weather <type> [zone|all] [transition]   or   /weather <type> [transition]
    local zoneName, transition = nil, nil
    if args[2] then
        if tonumber(args[2]) then
            transition = args[2]
        else
            zoneName = string.lower(args[2])
            transition = args[3]
            if zoneName == 'all' and not isValidZone('all') then zoneName = nil end
            if zoneName and not isValidZone(zoneName) then
                return notify(source, Lang:t('zone.invalid', {value = zoneNameList()}), 'error')
            end
        end
    end
    local success = setWeather(args[1], transition, zoneName)
    if success then
        if zoneName then
            return notify(source, Lang:t('weather.willchangeto_zone', {value = string.lower(args[1]), zone = zoneLabel(zoneName)}))
        end
        return notify(source, Lang:t('weather.willchangeto', {value = string.lower(args[1])}))
    end
    return notify(source, Lang:t('weather.invalidc'), 'error')
end, 'admin')

QBCore.Commands.Add('blackout', Lang:t('help.blackoutcommand'), {}, false, function(source)
    local newstate = setBlackout()
    if source > 0 then
        if (newstate) then return TriggerClientEvent('QBCore:Notify', source, Lang:t('blackout.enabledc')) end
        return TriggerClientEvent('QBCore:Notify', source, Lang:t('blackout.disabledc'))
    end
    if (newstate) then return print(Lang:t('blackout.enabled')) end
    return print(Lang:t('blackout.disabled'))
end, 'admin')

QBCore.Commands.Add('morning', Lang:t('help.morningcommand'), {}, false, function(source)
    setTime(9, 0)
    if source > 0 then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.morning')) end
end, 'admin')

QBCore.Commands.Add('noon', Lang:t('help.nooncommand'), {}, false, function(source)
    setTime(12, 0)
    if source > 0 then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.noon')) end
end, 'admin')

QBCore.Commands.Add('evening', Lang:t('help.eveningcommand'), {}, false, function(source)
    setTime(18, 0)
    if source > 0 then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.evening')) end
end, 'admin')

QBCore.Commands.Add('night', Lang:t('help.nightcommand'), {}, false, function(source)
    setTime(23, 0)
    if source > 0 then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.night')) end
end, 'admin')

QBCore.Commands.Add('time', Lang:t('help.timecommand'), {{ name=Lang:t('help.timehname'), help=Lang:t('help.timeh') }, { name=Lang:t('help.timemname'), help=Lang:t('help.timem') }}, true, function(source, args)
    local success = setTime(args[1], args[2])
    if source > 0 then
        if (success) then return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.changec', {value = args[1] .. ':' .. (args[2] or "00")})) end
        return TriggerClientEvent('QBCore:Notify', source, Lang:t('time.invalidc'), 'error')
    end
    if (success) then return print(Lang:t('time.change', {value = args[1], value2 = args[2] or "00"})) end
    return print(Lang:t('time.invalid'))
end, 'admin')

-- new commands (weathersync)
QBCore.Commands.Add('timescale', Lang:t('help.timescalecommand'), {{name = Lang:t('help.timescalename'), help = Lang:t('help.timescale')}}, false, function(source, args)
    if not args[1] then
        return notify(source, Lang:t('timescale.current', {value = timeScale}))
    end
    if setTimescale(args[1]) then
        notify(source, Lang:t('timescale.changed', {value = timeScale}))
        if Config.RealTimeSync then notify(source, Lang:t('timescale.realtime'), 'error') end
    else
        notify(source, Lang:t('timescale.invalid'), 'error')
    end
end, 'admin')

QBCore.Commands.Add('wind', Lang:t('help.windcommand'), {
    {name = Lang:t('help.winddirname'), help = Lang:t('help.winddir')},
    {name = Lang:t('help.windspeedname'), help = Lang:t('help.windspeed')},
    {name = Lang:t('help.windfreezename'), help = Lang:t('help.windfreeze')},
}, false, function(source, args)
    if not args[1] then
        return notify(source, Lang:t('wind.current', {direction = math.floor(currentWindDirection), speed = currentWindSpeed}))
    end
    local frozen = nil
    if args[3] then frozen = args[3] == '1' end
    if setWind(args[1], args[2], frozen) then
        notify(source, Lang:t('wind.changed', {direction = math.floor(currentWindDirection), speed = currentWindSpeed}))
    else
        notify(source, Lang:t('wind.invalid'), 'error')
    end
end, 'admin')

QBCore.Commands.Add('snow', Lang:t('help.snowcommand'), {}, false, function(source)
    local newstate = setPermanentSnow()
    notify(source, newstate and Lang:t('snow.enabled') or Lang:t('snow.disabled'))
end, 'admin')

QBCore.Commands.Add('nextweather', Lang:t('help.nextweathercommand'), {
    {name = Lang:t('help.zonename'), help = Lang:t('help.zone', {value = zoneNameList()})},
}, false, function(source, args)
    local zoneName = args[1] and string.lower(args[1]) or nil
    if zoneName == 'all' and not isValidZone('all') then zoneName = nil end
    if zoneName and not isValidZone(zoneName) then
        return notify(source, Lang:t('zone.invalid', {value = zoneNameList()}), 'error')
    end
    nextWeatherStage(zoneName)
    if zoneName then
        return notify(source, Lang:t('weather.willchangeto_zone', {value = string.lower(zoneState[zoneName].weather), zone = zoneLabel(zoneName)}))
    end
    notify(source, Lang:t('weather.willchangeto', {value = string.lower(CurrentWeather)}))
end, 'admin')

QBCore.Commands.Add('weatherzone', Lang:t('help.weatherzonecommand'), {}, false, function(source)
    if source > 0 then TriggerClientEvent('qb-weathersync:client:showZone', source) end
end, 'admin')

QBCore.Commands.Add('weatherui', Lang:t('help.weatheruicommand'), {}, false, function(source)
    if source > 0 then TriggerClientEvent('qb-weathersync:client:openAdminUi', source) end
end, 'admin')

QBCore.Commands.Add('forecast', Lang:t('help.forecastcommand'), {}, false, function(source)
    if source > 0 then
        return TriggerClientEvent('qb-weathersync:client:toggleForecast', source)
    end
    for _, zone in ipairs(WeatherZones) do
        print(('==== WEATHER FORECAST: %s ===='):format(zone.label or zone.name))
        for _, entry in ipairs(createForecast(zone.name)) do
            print(('%.2d:%.2d  %s'):format(entry.hour, entry.minute, entry.weather))
        end
    end
end, 'user')

QBCore.Commands.Add('weathersync', Lang:t('help.weathersynccommand'), {}, false, function(source)
    if source > 0 then TriggerClientEvent('qb-weathersync:client:togglePersonalSync', source) end
end, Config.PersonalSyncPermission)

QBCore.Commands.Add('mytime', Lang:t('help.mytimecommand'), {{ name=Lang:t('help.timehname'), help=Lang:t('help.timeh') }, { name=Lang:t('help.timemname'), help=Lang:t('help.timem') }}, false, function(source, args)
    local h, m = tonumber(args[1]), tonumber(args[2]) or 0
    if not h or h < 0 or h > 23 or m < 0 or m > 59 then
        return notify(source, Lang:t('time.invalidc'), 'error')
    end
    TriggerClientEvent('qb-weathersync:client:setMyTime', source, h, m)
end, Config.PersonalSyncPermission)

QBCore.Commands.Add('myweather', Lang:t('help.myweathercommand'), {
    {name = Lang:t('help.weathertype'), help = Lang:t('help.availableweather')},
    {name = Lang:t('help.snowname'), help = Lang:t('help.snow')},
}, false, function(source, args)
    if not isValidWeather(args[1]) then
        return notify(source, Lang:t('weather.invalidc'), 'error')
    end
    TriggerClientEvent('qb-weathersync:client:setMyWeather', source, string.upper(args[1]), 5.0, args[2] == '1')
end, Config.PersonalSyncPermission)

-- ============================================================
--  THREAD LOOPS
-- ============================================================

-- init
loadWeatherPatterns()
for _, zone in ipairs(WeatherZones) do
    zoneState[zone.name] = {weather = string.upper(zone.startWeather or Config.StartWeather), forecast = {}}
end
updateMainWeather()
validateAll()
baseTime = computeBaseTime()
if not Config.RealTimeSync then
    -- start at Config.BaseTime:00 (+ Config.TimeOffset)
    timeOffset = Config.TimeOffset - baseTime + Config.BaseTime * 60
end
generateForecast()

-- real time API (every minute)
CreateThread(function()
    if not Config.RealTimeSync then return end
    while true do
        retrieveTimeFromApi()
        Wait(60000)
    end
end)

-- time progression + sync
CreateThread(function()
    while true do
        local newBaseTime = computeBaseTime()
        if freezeTime then
            timeOffset = timeOffset + baseTime - newBaseTime
        end
        baseTime = newBaseTime
        syncTime(-1)
        Wait(2000)
    end
end)

-- weather + wind sync
CreateThread(function()
    while true do
        Wait(60000)
        syncWeather(-1)
        syncWind(-1)
    end
end)

-- weather changes (forecast queue)
CreateThread(function()
    while true do
        Wait(1000)
        if Config.DynamicWeather and os.time() >= nextWeatherChangeAt then
            advanceForecast()
            syncWeather(-1)
            syncWind(-1)
        elseif not Config.DynamicWeather and os.time() >= nextWeatherChangeAt then
            nextWeatherChangeAt = os.time() + Config.NewWeatherTimer * 60
        end
    end
end)

-- ============================================================
--  EXPORTS
-- ============================================================
exports('nextWeatherStage', nextWeatherStage)
exports('setWeather', setWeather)
exports('resetWeather', resetWeather)
exports('setTime', setTime)
exports('setBlackout', setBlackout)
exports('setTimeFreeze', setTimeFreeze)
exports('setDynamicWeather', setDynamicWeather)
exports('getBlackoutState', function() return blackout end)
exports('getTimeFreezeState', function() return freezeTime end)
exports('getWeatherState', getWeatherState)
exports('getZoneWeathers', getZoneWeathers)
exports('getDynamicWeather', function() return Config.DynamicWeather end)

exports('getTime', function()
    local hour, minute = minutesToHM(getGameMinutes())
    return hour, minute
end)

-- weathersync exports
exports('setTimescale', setTimescale)
exports('resetTimescale', resetTimescale)
exports('getTimescale', function() return timeScale end)
exports('setWeatherPattern', setWeatherPattern)
exports('resetWeatherPattern', resetWeatherPattern)
exports('getForecast', createForecast)
exports('setWind', setWind)
exports('resetWind', resetWind)
exports('getWind', getWind)
exports('setPermanentSnow', setPermanentSnow)
exports('getPermanentSnow', function() return permanentSnow end)
