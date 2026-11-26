# qb-weathersync (Culture City Edition)

Synchronisiertes Wetter und Uhrzeit für QBCore, erweitert um die Funktionen von **weathersync** und um **Wetterzonen**.

- 🌦️ Wettervorhersage (`/forecast`) mit Wetter-Mustern pro Zone
- 🗺️ 6 Wetterzonen: Los Santos, Sandy Shores/Wüste, Paleto/Norden, Mount Chiliad (Schnee), Cayo Perico, Roxwood
- 💨 Wind mit Höhenabhängigkeit
- ❄️ Schnee am Boden mit Reifenspuren, Fussabdrücken und rutschigen Fahrzeugen
- ⏱️ Echtzeit oder einstellbare Zeitskala
- 🛠️ Admin-Menü (`/weatherui`)

📖 **Vollständige Anleitung:** [`anleitung.html`](anleitung.html) (im Browser öffnen)

## Vorschau

| Admin-Menü (`/weatherui`) | Vorhersage (`/forecast`) |
|---|---|
| <img src="docs/vorschau/admin-menue.jpg" width="360" alt="Admin-Menü mit Zeit, Wetter pro Zone und Wind"> | <img src="docs/vorschau/vorhersage.jpg" width="200" alt="Wettervorhersage für die nächsten Stunden in Los Santos"> |
| Zeit, Wetter pro Zone und Wind einstellen | Die nächsten Stunden für die aktuelle Zone |

Admin-Menü und Vorhersage sind mit Beispieldaten dargestellt.

### Wetterzonen

![Die 6 Wetterzonen mit ihren Wetter-Mustern](docs/vorschau/wetterzonen.jpg)

## Installation

1. Alten Ordner `qb-weathersync` in `resources/[qb]` sichern und ersetzen.
2. In der `server.cfg`:
   ```cfg
   ensure qb-core
   ensure qb-weathersync
   setr qb_locale "de"
   ```
3. `config.lua` anpassen, Server neu starten.

## Wichtigste Befehle

| Befehl | Recht | Beschreibung |
|---|---|---|
| `/weather [typ] (zone\|all) (sek)` | Admin | Wetter setzen, optional nur in einer Zone |
| `/nextweather (zone)` | Admin | Nächstes Wetter der Vorhersage |
| `/time [h] (m)` | Admin | Uhrzeit setzen |
| `/wind (grad) (stärke) (0/1)` | Admin | Wind setzen |
| `/snow` | Admin | Dauerhafter Schnee ein/aus |
| `/weatherzone` | Admin | Position, GTA-Gebiet und Wetterzone anzeigen |
| `/weatherui` | Admin | Admin-Menü |
| `/forecast` | Alle | Vorhersage ein-/ausblenden |

Zonen: `city`, `desert`, `north`, `chiliad`, `cayo`, `roxwood`

## Credits

Autor: Robertbox28 · [robertbox28.ch](https://robertbox28.ch) · Für Culture City

Basiert auf [qb-weathersync](https://github.com/qbcore-framework/qb-weathersync) (QBCore Framework, GPL-3.0) und [weathersync](https://github.com/kibook/weathersync) (kibukj).

---

## Original README (English)

Synced weather and time for QB-Core Framework :sunrise:

# License

    QBCore Framework
    Copyright (C) 2021 Joshua Eger

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>


## Dependencies
- [qb-core](https://github.com/qbcore-framework/qb-core)

## Features
- Syncs the weather for all players
- **Weather forecast** (`/forecast`) with queued upcoming weather (from weathersync)
- **Configurable weather pattern** with probabilities (`Config.WeatherPattern`)
- **Wind** direction/strength incl. altitude shear
- **Snow on ground** (permanent or dynamic), no snow on Cayo Perico
- **Adjustable timescale** (`/timescale`)
- **Personal time/weather** (`/weathersync`, `/mytime`, `/myweather`)
- **Admin UI** (`/weatherui`)
- **Weather zones**: Los Santos, Sandy Shores/desert, Paleto/north, Mount Chiliad (snow), Cayo Perico, Roxwood – each with its own weather & forecast (`Config.WeatherZones`)

## Installation
### Manual
- Download the script and put it in the `[qb]` directory.
- Add the following code to your server.cfg/resouces.cfg
```
ensure qb-core
ensure qb-weathersync
```

## Configuration
You can adjust available weather and defaults in `config.lua`.
Weather patterns are configured in `Config.WeatherPattern` (set `Config.UseWeatherPattern = false` for the old hardcoded logic).
For real time sync with a time zone, set `Config.RealTimeApiKey` (api.timezonedb.com) and `Config.RealTimeZone`; without a key the server OS time is used.



## Commands

`/freezetime` - Toggle time progression

`/freezeweather` - Toggle dynamic weather

`/weather [type]` - Set weather

`/blackout` - Toggle blackout

`/morning` - Set time to 9am

`/noon` - Set time to 12pm

`/evening` - Set time to 6pm

`/night` - Set time to 11pm

`/time [hour] (minute)` - Set time to whatever you want

`/weather [type] (zone|all) (transition)` - Set weather (all zones or one zone), optional transition in seconds

`/weatherzone` - Show position, GTA zone name and weather zone (to adjust zone borders)

`/timescale (scale)` - Show/set timescale (only without RealTimeSync)

`/wind (direction) (strength) (freeze 0/1)` - Show/set wind

`/snow` - Toggle permanent snow

`/nextweather (zone)` - Skip to next forecast stage

`/weatherui` - Open admin UI

`/forecast` - Toggle forecast HUD (everyone)

`/weathersync`, `/mytime [h] (m)`, `/myweather [type] (snow 0/1)` - Personal time/weather (permission: `Config.PersonalSyncPermission`)

## Exports

### nextWeatherStage
Triggers event to switch weather to next stage
```lua
-- LUA EXAMPLE
local success = exports["qb-weathersync"]:nextWeatherStage();
```
```js
// JAVASCRIPT EXAMPLE
const success = global.exports["qb-weathersync"].nextWeatherStage();
```


### setWeather [type]
Switch to a specified weather type from Config.AvailableWeatherTypes
```lua
-- LUA EXAMPLE
local success = exports["qb-weathersync"]:setWeather("snow");
```
```js
// JAVASCRIPT EXAMPLE
const success = global.exports["qb-weathersync"].setWeather("snow");
```


### setTime [hour] (minute)
Sets sun position based on time to specified
```lua
-- LUA EXAMPLE
local success = exports["qb-weathersync"]:setTime(8, 10); -- 8:10 AM
```
```js
// JAVASCRIPT EXAMPLE
const success = global.exports["qb-weathersync"].setTime(15, 30); // 3:30PM
```


### setBlackout (true|false)
Sets or toggles blackout state and returns the state
```lua
-- LUA EXAMPLE
local newStatus = exports["qb-weathersync"]:setBlackout(); -- Toggle
```
```js
// JAVASCRIPT EXAMPLE
const newStatus = global.exports["qb-weathersync"].setBlackout(true); // Enable
```


### setTimeFreeze (true|false)
Sets or toggles time freeze state and returns the state
```lua
-- LUA EXAMPLE
local newStatus = exports["qb-weathersync"]:setTimeFreeze(); -- Toggle
```
```js
// JAVASCRIPT EXAMPLE
const newStatus = global.exports["qb-weathersync"].setTimeFreeze(true); // Enable
```


### setDynamicWeather (true|false)
Sets or toggles dynamic weather state and returns the state
```lua
-- LUA EXAMPLE
local newStatus = exports["qb-weathersync"]:setDynamicWeather(); -- Toggle
```
```js
// JAVASCRIPT EXAMPLE
const newStatus = global.exports["qb-weathersync"].setDynamicWeather(true); // Enable
```


### getBlackoutState
Returns if blackout is enabled or disabled
```lua
-- LUA EXAMPLE
local state = exports["qb-weathersync"]:getBlackoutState();
```
```js
// JAVASCRIPT EXAMPLE
const state = global.exports["qb-weathersync"].getBlackoutState();
```


### getTimeFreezeState
Returns if time progression is enabled or disabled
```lua
-- LUA EXAMPLE
local state = exports["qb-weathersync"]:getTimeFreezeState();
```
```js
// JAVASCRIPT EXAMPLE
const state = global.exports["qb-weathersync"].getTimeFreezeState();
```


### getWeatherState
Returns the current weather type
```lua
-- LUA EXAMPLE
local currentWeather = exports["qb-weathersync"]:getWeatherState();
```
```js
// JAVASCRIPT EXAMPLE
const currentWeather = global.exports["qb-weathersync"].getWeatherState();
```


### getDynamicWeather
Returns if time progression is enabled or disabled
```lua
-- LUA EXAMPLE
local state = exports["qb-weathersync"]:getDynamicWeather();
```
```js
// JAVASCRIPT EXAMPLE
const state = global.exports["qb-weathersync"].getDynamicWeather();
```


### New exports (from weathersync)
Server: `getForecast()`, `getWind()`, `setWind(direction, speed, frozen)`, `resetWind()`, `setTimescale(scale)`, `resetTimescale()`, `getTimescale()`, `setWeatherPattern(pattern)`, `resetWeatherPattern()`, `setPermanentSnow(state)`, `getPermanentSnow()`, `resetWeather(zone)`, `setWeather(type, transition, zone)`, `getWeatherState(zone)`, `getZoneWeathers()`, `getForecast(zone)`, `nextWeatherStage(zone)`, `setWeatherPattern(pattern, name)`

Client: `getCurrentZone()`

Client: `isSnowOnGround()`, `setSyncEnabled(toggle)`, `toggleSync()`, `setMyWeather(type, transition, snow)`, `setMyTime(hour, minute)`

## Events


`qb-weathersync:server:RequestStateSync` - Sync time and weather for everyone

`qb-weathersync:server:setWeather` [type] - Set Weather type (List in Config)

`qb-weathersync:server:setTime` [hour] (minute) - Set simulated time

`qb-weathersync:server:toggleBlackout` (true|false) - Enable, disable or toggle blackout

`qb-weathersync:server:toggleFreezeTime` (true|false) (minute) - Enable, disable or toggle time progression

`qb-weathersync:server:toggleDynamicWeather` (true|false) - Enable, disable or toggle dynamic weather

`qb-weathersync:server:setWind` [direction] (speed) (frozen) - Set wind

`qb-weathersync:server:setTimescale` [scale] - Set timescale

`qb-weathersync:server:togglePermanentSnow` (true|false) - Toggle permanent snow
