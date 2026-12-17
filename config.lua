Config = {}
Locales = {}

-- Language of the settings menu: 'en', 'fr', 'ma' (see the locales folder)
Config.Locale = 'en'

-- Chat commands and key that open the settings menu
Config.Commands = { 'hud', 'hudsettings' }
Config.Key = 'I'

-- Name shown at the top right. Leave it empty to use sv_projectName from server.cfg
Config.ServerName = 'RELLAX'

-- Fuel scripts, first one running is used. With none of them, the game's own fuel level is shown
Config.FuelResources = { 'qb-fuel', 'LegacyFuel', 'ps-fuel', 'cdn-fuel', 'lj-fuel' }

-- How far the minimap is moved (share of the screen). y lifts it to leave room for the status icons
Config.Minimap = { x = 0.0, y = 0.06 }

-- Stress. Skipped while qb-hud is running, so it never counts twice
Config.Stress = {
    enabled = true,
    shootChance = 0.1,       -- 10% per shot
    speedBuckled = 160,      -- KM/H with a seatbelt
    speedUnbuckled = 80,     -- KM/H without a seatbelt
    blurFrom = 50,           -- vision starts to blur at this level
    ignoreJobs = { leo = true, ambulance = true } -- job names or job types
}

-- Settings for new players. Each player can change them in the menu
Config.Defaults = {
    color = '#ff5a5f',
    mapOnFoot = false,
    cinematic = false,
    logo = true,             -- server logo at the top left: put your image in html/logo.png
    logoSize = 100,          -- 70 to 150
    logoPulse = true,        -- the logo grows and shrinks slowly
    performance = false,

    shape = 'circle',        -- circle, square, diamond, fill, bar
    autoHide = true,         -- hide armor at 0, stress at 0, full stamina...
    statSize = 100,          -- 70 to 150
    stats = {
        voice   = { on = true, color = '#ffffff' },
        health  = { on = true, color = '#ff5a5f' },
        armor   = { on = true, color = '#4da3ff' },
        hunger  = { on = true, color = '#ff9f43' },
        thirst  = { on = true, color = '#38c6f4' },
        stress  = { on = true, color = '#a67cff' },
        stamina = { on = true, color = '#ffd93d' },
        oxygen  = { on = true, color = '#5ce1e6' }
    },

    car = 'ring',            -- ring, ticks, digital
    carColor = '#4fe3a1',
    carSize = 100,           -- 70 to 150
    unit = 'kmh',            -- kmh, mph

    infoStyle = 'modern',    -- modern, simple
    infoBackground = false,  -- simple style only
    infoSize = 100,          -- 70 to 150
    info = {
        players = true, id = true, server = true, time = true,
        job = true, cash = true, bank = true, weapon = true, street = true
    }
}
