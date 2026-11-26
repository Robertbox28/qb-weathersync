fx_version 'cerulean'
game 'gta5'
lua54 'yes'
author 'Kakarot (weathersync features by kibukj)'
description 'Syncs the time & weather for all players on the server and allows editing by command. Includes forecast, weather patterns, wind, snow, timescale and admin UI from weathersync.'
version '2.2.0'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js',
    'html/CHINESER.TTF',
}

shared_scripts {
    'config.lua',
    'shared/zones.lua',
    '@qb-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua'
}

server_script 'server/server.lua'
client_script 'client/client.lua'
