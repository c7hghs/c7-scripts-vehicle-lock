--[[
     ██████╗███████╗
    ██╔════╝╚════██║     C7 Scripts
    ██║         ██╔╝     Vehicle Lock                       v1.0.0
    ██║        ██╔╝      Resource file (fxmanifest.lua)
    ╚██████╗   ██║
     ╚═════╝   ╚═╝       Docs      docs.c7scripts.co.uk/free/vehicle-lock
                         Support   discord.gg/P2xavUdWcn
                         Store     store.c7scripts.co.uk

    ────────────────────────────────────────────────────────────────

    You don't need to change anything in this file.
    Your settings are in shared/config.lua.
]]

fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'c7-scripts-vehicle-lock'
author 'C7-Scripts'
description '[STANDALONE] Vehicle Lock by C7-Scripts'
version '1.0.0'
license 'GPL-3.0-only'


-- ════════════════════════════════════════════════════════════════
--  Needs
--  OneSync must be on. C7 Core and ox_target are optional.
-- ════════════════════════════════════════════════════════════════

dependencies {
  '/onesync',
}


-- ════════════════════════════════════════════════════════════════
--  Code
-- ════════════════════════════════════════════════════════════════

shared_scripts {
  'shared/config.lua',
}

client_scripts {
  'client/main.lua',
  'client/target.lua',
  'client/menu.lua',
}

server_scripts {
  'server/*.lua',
}


-- ════════════════════════════════════════════════════════════════
--  Interface
-- ════════════════════════════════════════════════════════════════

ui_page 'html/index.html'

files {
  'html/index.html',
  'html/css/*.css',
  'html/js/*.js',
  'html/fonts/*.css',
  'html/fonts/*.woff2',
  'html/sounds/*.ogg',
}
