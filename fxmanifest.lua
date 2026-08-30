fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'bazq'
description 'In-Game Interior Entity Set Manager and Editor'
version '0.1.1'

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/style.css',
    'web/script.js',
    'web/img/*'
}

shared_scripts {
    'config.lua',
    'locales.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    'server/main.lua'
}

escrow_ignore {
    'config.lua',
    'locales.lua',
    'client/*.lua',
    'server/*.lua',
    'web/index.html',
    'web/style.css',
    'web/script.js',
    'web/img/*',
    'data/*.json'
}

