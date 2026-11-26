-- Weather zones (shared by server and client)

WeatherZones = {}

if Config.UseWeatherZones and Config.WeatherZones and #Config.WeatherZones > 0 then
    for _, zone in ipairs(Config.WeatherZones) do
        WeatherZones[#WeatherZones + 1] = zone
    end
else
    WeatherZones[1] = {name = 'all', label = 'San Andreas', pattern = 'default', startWeather = Config.StartWeather}
end

WeatherZoneByName = {}
for _, zone in ipairs(WeatherZones) do
    WeatherZoneByName[zone.name] = zone
end

MainWeatherZone = (WeatherZoneByName[Config.MainZone] and Config.MainZone) or WeatherZones[1].name

FallbackWeatherZone = MainWeatherZone
for _, zone in ipairs(WeatherZones) do
    if not zone.areas or #zone.areas == 0 then
        FallbackWeatherZone = zone.name
        break
    end
end

--- Returns the weather zone at a position (client side, 'gamezone' areas use GetNameOfZone)
function GetWeatherZoneAt(x, y, z)
    local gameZone = nil
    for _, zone in ipairs(WeatherZones) do
        if zone.areas then
            for _, area in ipairs(zone.areas) do
                if area.type == 'box' then
                    if x >= area.minX and x <= area.maxX and y >= area.minY and y <= area.maxY then
                        return zone.name
                    end
                elseif area.type == 'circle' then
                    local dx, dy = x - area.x, y - area.y
                    if dx * dx + dy * dy <= area.radius * area.radius then
                        return zone.name
                    end
                elseif area.type == 'gamezone' and GetNameOfZone then
                    gameZone = gameZone or GetNameOfZone(x, y, z or 0.0)
                    for _, name in ipairs(area.names) do
                        if name == gameZone then
                            return zone.name
                        end
                    end
                end
            end
        end
    end
    return FallbackWeatherZone
end
