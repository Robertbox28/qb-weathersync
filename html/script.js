const weatherIcons = {
    BLIZZARD:   '❄️',
    CLEAR:      '☀️',
    CLEARING:   '🌦️',
    CLOUDS:     '⛅',
    EXTRASUNNY: '☀️',
    FOGGY:      '🌫️',
    HALLOWEEN:  '🎃',
    NEUTRAL:    '🌧️',
    OVERCAST:   '☁️',
    RAIN:       '🌧️',
    SMOG:       '🌫️',
    SNOW:       '🌨️',
    SNOWLIGHT:  '🌨️',
    THUNDER:    '⛈️',
    XMAS:       '🌨️'
};

const resource = (typeof GetParentResourceName === 'function') ? GetParentResourceName() : 'qb-weathersync';

function post(name, data) {
    return fetch(`https://${resource}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data || {})
    }).then(r => r.json()).catch(() => null);
}

function $(id) { return document.getElementById(id); }

function setForecastVisible(show) {
    const display = show ? 'block' : 'none';
    $('forecast-box').style.display = display;
    $('wind').style.display = display;
    $('sync').style.display = display;
    $('altimeter').style.display = display;
}

function updateForecast(data) {
    const f = $('forecast');
    f.innerHTML = '';

    if (data.labels) {
        $('forecast-title').textContent = data.labels.title;
        $('sync-label').textContent = data.labels.sync;
    }

    data.forecast.forEach((entry, i) => {
        const row = document.createElement('div');
        row.className = 'forecast-hour' + (i === 0 ? ' now' : '');

        const time = document.createElement('div');
        time.className = 'forecast-time';
        time.textContent = entry.time;

        const weather = document.createElement('div');
        weather.className = 'forecast-weather';
        weather.textContent = weatherIcons[entry.weather] || entry.weather;
        weather.title = entry.weather;

        const wind = document.createElement('div');
        wind.className = 'forecast-wind';
        wind.textContent = entry.wind;

        row.appendChild(time);
        row.appendChild(weather);
        row.appendChild(wind);
        f.appendChild(row);
    });

    $('wind').textContent = '🌬️ ' + data.wind;
    $('altitude-sea').textContent = data.altitudeSea;
    $('altitude-terrain').textContent = data.altitudeTerrain;
    $('sync-status').textContent = data.syncEnabled ? '✔️' : '🚫';
}

function pad(n) { return String(n).padStart(2, '0'); }

function updateAdminUi(s) {
    $('cur-time').value = `${pad(s.hour)}:${pad(s.minute)}`;
    $('time-freeze').checked = !!s.freezeTime;
    if (document.activeElement !== $('new-timescale')) $('new-timescale').value = s.timeScale;
    $('new-timescale').disabled = !!s.realTimeSync;
    $('apply-timescale-btn').disabled = !!s.realTimeSync;
    $('realtime-row').style.display = s.realTimeSync ? 'table-row' : 'none';

    const zoneSelect = $('new-zone');
    if (s.zones && zoneSelect.options.length === 1) {
        s.zones.forEach(z => {
            const option = document.createElement('option');
            option.value = z.name;
            option.textContent = z.label;
            zoneSelect.appendChild(option);
        });
    }
    let shownWeather = s.weather;
    if (s.zones) {
        const selected = s.zones.find(z => z.name === zoneSelect.value);
        if (selected) shownWeather = selected.weather;
        else shownWeather = s.zones.map(z => (weatherIcons[z.weather] || z.weather)).join(' ');
    }
    $('cur-weather').value = zoneSelect.value === 'all' && s.zones
        ? shownWeather
        : (weatherIcons[shownWeather] || '') + ' ' + shownWeather;
    $('next-change').value = s.dynamicWeather ? s.nextChangeIn : '—';
    $('weather-dynamic').checked = !!s.dynamicWeather;
    $('weather-snow').checked = !!s.permanentSnow;
    $('weather-blackout').checked = !!s.blackout;

    $('cur-wind-direction').value = Math.floor(s.windDirection) + '°';
    $('cur-wind-speed').value = s.windSpeed;
    $('wind-freeze').checked = !!s.windFrozen;

    const select = $('new-weather');
    if (!select.querySelector('option')) {
        s.weatherTypes.forEach(type => {
            const option = document.createElement('option');
            option.value = type;
            option.textContent = (weatherIcons[type] || '') + ' ' + type;
            select.appendChild(option);
        });
    }
}

function closeAdminUi() {
    $('admin-ui').style.display = 'none';
    post('closeAdminUi');
}

window.addEventListener('message', function (event) {
    const data = event.data;
    switch (data.action) {
        case 'toggleForecast':
            setForecastVisible(data.show);
            break;
        case 'updateForecast':
            updateForecast(data);
            break;
        case 'openAdminUi':
            $('admin-ui').style.display = 'block';
            break;
        case 'updateAdminUi':
            updateAdminUi(data.state);
            break;
    }
});

window.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && $('admin-ui').style.display === 'block') closeAdminUi();
});

window.addEventListener('load', function () {
    post('getLabels').then(labels => {
        if (!labels) return;
        document.querySelectorAll('[data-label]').forEach(el => {
            const text = labels[el.dataset.label];
            if (!text) return;
            el.textContent = el.classList.contains('label') ? text + ':' : text;
        });
    });

    $('apply-time-btn').addEventListener('click', () => post('setTime', {
        hour: parseInt($('new-hour').value),
        minute: parseInt($('new-min').value)
    }));

    $('time-freeze').addEventListener('change', e => post('setFreezeTime', { freeze: e.target.checked }));

    $('apply-timescale-btn').addEventListener('click', () => post('setTimescale', {
        timescale: parseFloat($('new-timescale').value)
    }));

    $('apply-weather-btn').addEventListener('click', () => post('setWeather', {
        weather: $('new-weather').value,
        transition: parseFloat($('weather-transition').value),
        zone: $('new-zone').value
    }));

    $('weather-dynamic').addEventListener('change', e => post('setDynamicWeather', { dynamic: e.target.checked }));
    $('weather-snow').addEventListener('change', e => post('setPermanentSnow', { snow: e.target.checked }));
    $('weather-blackout').addEventListener('change', e => post('setBlackout', { blackout: e.target.checked }));

    $('apply-wind-btn').addEventListener('click', () => post('setWind', {
        direction: parseFloat($('new-wind-direction').value),
        speed: parseFloat($('new-wind-speed').value),
        freeze: $('wind-freeze').checked
    }));

    $('admin-ui-close-btn').addEventListener('click', closeAdminUi);
});
