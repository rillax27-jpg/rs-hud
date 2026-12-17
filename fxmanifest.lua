fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'Customizable HUD for QBCore'
version '1.0.0.1'

shared_scripts {
    'config.lua',
    'locales/*.lua'
}
client_script 'client.lua'
server_script 'server.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/*.png'
}

dependency 'qb-core'

-- Files the buyer can open and edit. Everything else is protected by Asset Escrow.
escrow_ignore {
    'config.lua',
    'locales/*.lua',
    'html/*.png',
    'README.md'
}
