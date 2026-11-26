Config                  = {}
Config.DynamicWeather   = true -- Set this to false if you don't want the weather to change automatically.

-- On server start
Config.StartWeather     = 'EXTRASUNNY' -- Default weather                       default: 'EXTRASUNNY'
Config.BaseTime         = 8 -- Start hour (only used when RealTimeSync = false) default: 8
Config.TimeOffset       = 0 -- Time offset in in-game minutes                   default: 0
Config.FreezeTime       = false -- freeze time                                  default: false
Config.Blackout         = false -- Set blackout                                 default: false
Config.BlackoutVehicle  = false -- Set blackout affects vehicles                default: false
Config.NewWeatherTimer  = 7  -- Time (in real minutes) between each weather change   default: 10
Config.Disabled         = false -- Set weather disabled                         default: false

-- ============================================================
--  Echtzeit-Synchronisation
-- ============================================================
Config.RealTimeSync     = true  -- In-game time = real time                    default: false
-- Optional: api.timezonedb.com key + zone. Without a key the server's own OS time is used.
Config.RealTimeApiKey   = 'REPLACE_ME_TO_YOUR_API'
Config.RealTimeZone     = 'Europe/Zurich'

-- ============================================================
--  Zeitskala (from weathersync)
--  In-game seconds per real second. 30 = GTA standard (1 in-game minute = 2 real seconds).
--  Only used when RealTimeSync = false.
-- ============================================================
Config.TimeScale        = 30

-- ============================================================
--  Wettervorhersage (from weathersync)
-- ============================================================
Config.MaxForecast      = 12    -- Number of upcoming weather changes that are queued (= shown in /forecast)

-- Use the weather pattern below (true) or the old hardcoded qb logic (false)
Config.UseWeatherPattern = true

-- For every weather type: which weather may follow and how likely (in %). Each block must add up to 100.
Config.WeatherPattern = {
    ['CLEAR'] = {
        ['CLEAR']      = 50,
        ['CLOUDS']     = 30,
        ['EXTRASUNNY'] = 20,
    },
    ['CLOUDS'] = {
        ['CLOUDS']   = 30,
        ['CLEAR']    = 40,
        ['FOGGY']    = 10,
        ['OVERCAST'] = 20,
    },
    ['FOGGY'] = {
        ['FOGGY']    = 10,
        ['CLOUDS']   = 50,
        ['OVERCAST'] = 40,
    },
    ['OVERCAST'] = {
        ['OVERCAST'] = 5,
        ['CLEARING'] = 70,
        ['RAIN']     = 25,
    },
    ['CLEARING'] = {
        ['CLEARING'] = 10,
        ['OVERCAST'] = 10,
        ['RAIN']     = 20,
        ['CLOUDS']   = 60,
    },
    ['RAIN'] = {
        ['RAIN']     = 10,
        ['OVERCAST'] = 20,
        ['CLEARING'] = 55,
        ['THUNDER']  = 15,
    },
    ['THUNDER'] = {
        ['THUNDER']  = 30,
        ['RAIN']     = 40,
        ['CLEARING'] = 30,
    },
    ['EXTRASUNNY'] = {
        ['EXTRASUNNY'] = 25,
        ['CLEAR']      = 75,
    },
    ['SMOG'] = {
        ['SMOG']  = 20,
        ['CLEAR'] = 80,
    },
}

-- ============================================================
--  Wetterzonen
--  Each zone has its own weather + forecast. Players see the weather of the zone they are in.
--  Order matters: the first matching zone wins. The zone without area is the fallback.
--  Area types:
--    { type = 'gamezone', names = {'ROXWOOD'} }        -> GTA zone name (see /weatherzone)
--    { type = 'box', minX =, maxX =, minY =, maxY = }  -> rectangle
--    { type = 'circle', x =, y =, radius = }           -> circle
--  A zone can have several areas (areas = { ... }).
-- ============================================================
Config.UseWeatherZones = true
Config.MainZone        = 'city'  -- used by getWeatherState() and other resources
Config.ZoneTransition  = 20.0    -- seconds of weather transition when crossing a zone border

Config.WeatherZones = {
    {
        name = 'cayo', label = 'Cayo Perico', pattern = 'tropical', startWeather = 'EXTRASUNNY',
        areas = { { type = 'box', minX = 2000.0, maxX = 6500.0, minY = -7000.0, maxY = -3500.0 } },
    },
    {
        name = 'roxwood', label = 'Roxwood', pattern = 'north', startWeather = 'CLOUDS',
        areas = { { type = 'gamezone', names = { 'ROXWOOD' } } },
    },
    {
        name = 'chiliad', label = 'Mount Chiliad', pattern = 'mountain', startWeather = 'CLEAR',
        areas = { { type = 'circle', x = 500.0, y = 5550.0, radius = 800.0 } },
    },
    {
        name = 'city', label = 'Los Santos', pattern = 'default', startWeather = 'EXTRASUNNY',
        areas = { { type = 'box', minX = -4500.0, maxX = 4500.0, minY = -4500.0, maxY = 1600.0 } },
    },
    {
        name = 'desert', label = 'Sandy Shores / Wüste', pattern = 'desert', startWeather = 'EXTRASUNNY',
        areas = { { type = 'box', minX = -500.0, maxX = 4500.0, minY = 1600.0, maxY = 4300.0 } },
    },
    {
        name = 'north', label = 'Paleto / Norden', pattern = 'north', startWeather = 'CLOUDS',
        -- no area = everything else (fallback)
    },
}

-- Weather patterns per zone. 'default' = Config.WeatherPattern above.
Config.WeatherPatterns = {
    default = Config.WeatherPattern,

    desert = {
        ['EXTRASUNNY'] = { ['EXTRASUNNY'] = 50, ['CLEAR'] = 35, ['SMOG'] = 15 },
        ['CLEAR']      = { ['CLEAR'] = 40, ['EXTRASUNNY'] = 40, ['CLOUDS'] = 15, ['SMOG'] = 5 },
        ['SMOG']       = { ['SMOG'] = 30, ['CLEAR'] = 50, ['EXTRASUNNY'] = 20 },
        ['CLOUDS']     = { ['CLOUDS'] = 30, ['CLEAR'] = 55, ['OVERCAST'] = 10, ['THUNDER'] = 5 },
        ['OVERCAST']   = { ['OVERCAST'] = 20, ['CLOUDS'] = 50, ['THUNDER'] = 30 },
        ['THUNDER']    = { ['THUNDER'] = 20, ['CLEARING'] = 80 },
        ['CLEARING']   = { ['CLEAR'] = 70, ['CLOUDS'] = 30 },
    },

    north = {
        ['EXTRASUNNY'] = { ['EXTRASUNNY'] = 20, ['CLEAR'] = 80 },
        ['CLEAR']      = { ['CLEAR'] = 35, ['CLOUDS'] = 45, ['EXTRASUNNY'] = 10, ['FOGGY'] = 10 },
        ['CLOUDS']     = { ['CLOUDS'] = 30, ['CLEAR'] = 25, ['OVERCAST'] = 30, ['FOGGY'] = 15 },
        ['FOGGY']      = { ['FOGGY'] = 30, ['CLOUDS'] = 40, ['OVERCAST'] = 30 },
        ['OVERCAST']   = { ['OVERCAST'] = 20, ['RAIN'] = 40, ['CLEARING'] = 30, ['FOGGY'] = 10 },
        ['RAIN']       = { ['RAIN'] = 35, ['THUNDER'] = 15, ['CLEARING'] = 35, ['OVERCAST'] = 15 },
        ['THUNDER']    = { ['THUNDER'] = 25, ['RAIN'] = 50, ['CLEARING'] = 25 },
        ['CLEARING']   = { ['CLEARING'] = 15, ['CLOUDS'] = 50, ['RAIN'] = 20, ['FOGGY'] = 15 },
    },

    mountain = { -- with snow
        ['EXTRASUNNY'] = { ['EXTRASUNNY'] = 20, ['CLEAR'] = 80 },
        ['CLEAR']      = { ['CLEAR'] = 35, ['CLOUDS'] = 40, ['SNOWLIGHT'] = 15, ['EXTRASUNNY'] = 10 },
        ['CLOUDS']     = { ['CLOUDS'] = 25, ['CLEAR'] = 25, ['OVERCAST'] = 25, ['SNOWLIGHT'] = 25 },
        ['OVERCAST']   = { ['OVERCAST'] = 20, ['SNOW'] = 40, ['SNOWLIGHT'] = 25, ['CLOUDS'] = 15 },
        ['SNOWLIGHT']  = { ['SNOWLIGHT'] = 30, ['SNOW'] = 25, ['CLOUDS'] = 30, ['CLEAR'] = 15 },
        ['SNOW']       = { ['SNOW'] = 30, ['BLIZZARD'] = 15, ['SNOWLIGHT'] = 40, ['OVERCAST'] = 15 },
        ['BLIZZARD']   = { ['BLIZZARD'] = 20, ['SNOW'] = 80 },
    },

    tropical = {
        ['EXTRASUNNY'] = { ['EXTRASUNNY'] = 45, ['CLEAR'] = 45, ['CLOUDS'] = 10 },
        ['CLEAR']      = { ['CLEAR'] = 40, ['EXTRASUNNY'] = 35, ['CLOUDS'] = 25 },
        ['CLOUDS']     = { ['CLOUDS'] = 25, ['CLEAR'] = 40, ['OVERCAST'] = 20, ['RAIN'] = 15 },
        ['OVERCAST']   = { ['OVERCAST'] = 15, ['RAIN'] = 45, ['CLEARING'] = 40 },
        ['RAIN']       = { ['RAIN'] = 25, ['THUNDER'] = 20, ['CLEARING'] = 55 },
        ['THUNDER']    = { ['THUNDER'] = 20, ['RAIN'] = 30, ['CLEARING'] = 50 },
        ['CLEARING']   = { ['CLEAR'] = 60, ['CLOUDS'] = 40 },
    },
}

-- ============================================================
--  Wind (from weathersync)
-- ============================================================
Config.WindDirection      = 0.0   -- Start wind direction in degrees (0 = North)
Config.WindSpeed          = 0.0   -- Base wind speed (0 = let the game decide, max 12.0)
Config.WindIsFrozen       = false -- false = wind direction changes with every weather change
Config.WindShearDirection = 45    -- Degrees by which wind direction changes at higher altitudes
Config.WindShearSpeed     = 2.0   -- Amount by which wind speed increases at higher altitudes
Config.WindShearInterval  = 50.0  -- Interval in metres where wind direction/speed changes

-- ============================================================
--  Schnee (from weathersync)
-- ============================================================
Config.PermanentSnow           = false -- Snow on the ground permanently (e.g. winter event)
Config.DynamicSnow             = true  -- Snow on the ground during snowy weather (SNOW, BLIZZARD, SNOWLIGHT, XMAS)
Config.DisableSnowOnCayoPerico = true  -- No snow / snowy weather while on Cayo Perico

-- Glatte Strassen bei Schnee (wie bei XMAS)
Config.SlipperySnow         = true  -- Vehicles lose grip while snow is on the ground
Config.SlipperySnowGrip     = 0.6   -- Grip multiplier (1.0 = normal, 0.5 = very slippery, 0.3 = ice rink)
Config.SlipperySnowLowSpeed = 1.5   -- Multiplier for wheelspin when starting off (1.0 = normal)
Config.SlipperySnowOnXmas   = false -- XMAS is already slippery by itself; true = additionally reduce grip

-- ============================================================
--  Persönliche Zeit/Wetter (from weathersync)
--  /weathersync, /mytime, /myweather only change things for the player themselves.
--  QBCore permission: 'user' = everyone, 'admin' = admins only
-- ============================================================
Config.PersonalSyncPermission = 'admin'

Config.AvailableWeatherTypes = { -- DON'T TOUCH EXCEPT IF YOU KNOW WHAT YOU ARE DOING
    'EXTRASUNNY',
    'CLEAR',
    'NEUTRAL',
    'SMOG',
    'FOGGY',
    'OVERCAST',
    'CLOUDS',
    'CLEARING',
    'RAIN',
    'THUNDER',
    'SNOW',
    'BLIZZARD',
    'SNOWLIGHT',
    'XMAS',
    'HALLOWEEN',
}
