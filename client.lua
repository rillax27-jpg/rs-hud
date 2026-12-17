local QBCore = exports['qb-core']:GetCoreObject({ 'Functions' })
local SETTINGS_KEY = 'hud_settings'

local PlayerData = QBCore.Functions.GetPlayerData() or {}
local settings = {}
local nuiReady = false
local seatbelt, cruise = false, false

local saved = GetResourceKvpString(SETTINGS_KEY)
if saved then settings = json.decode(saved) or {} end

local function setting(key)
    if settings[key] == nil then return Config.Defaults[key] end
    return settings[key]
end

local function percent(value)
    if not value or value ~= value then return 0 end -- value ~= value: NaN
    return math.floor(math.max(0, math.min(100, value)) + 0.5)
end

-- ===== NUI updates: only send what changed =====
local cache = {}

local function push(section, data)
    local old = cache[section] or {}
    local changed, dirty = {}, false
    for k, v in pairs(data) do
        if old[k] ~= v then
            changed[k] = v
            dirty = true
        end
    end
    cache[section] = data
    if dirty then
        SendNUIMessage({ action = 'set', section = section, data = changed })
    end
end

-- ===== Player data =====
-- Newer qb-core: sends only the key that changed ('money', 'metadata', 'job'...) or 'all'
RegisterNetEvent('QBCore:Client:OnPlayerUpdated', function(key, val)
    if key == 'all' then
        PlayerData = val or {}
    elseif key then
        PlayerData[key] = val
    end
end)

-- Older qb-core: sends the whole table
RegisterNetEvent('QBCore:Player:SetPlayerData', function(data)
    PlayerData = data or {}
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData() or {}
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
end)

RegisterNetEvent('hud:client:UpdateNeeds', function(hunger, thirst)
    if not PlayerData.metadata then return end
    PlayerData.metadata.hunger = hunger
    PlayerData.metadata.thirst = thirst
end)

RegisterNetEvent('hud:client:UpdateStress', function(stress)
    if PlayerData.metadata then PlayerData.metadata.stress = stress end
end)

-- +$500 / -$500 next to the balance
RegisterNetEvent('hud:client:OnMoneyChange', function(moneyType, amount, isMinus)
    if not nuiReady or (moneyType ~= 'cash' and moneyType ~= 'bank') then return end
    SendNUIMessage({ action = 'money', type = moneyType, amount = amount, minus = isMinus == true })
end)

-- Safety net: resync every 5 seconds in case an event was missed
CreateThread(function()
    while true do
        Wait(5000)
        if LocalPlayer.state.isLoggedIn then
            local fresh = QBCore.Functions.GetPlayerData()
            if fresh and fresh.money then PlayerData = fresh end
        end
    end
end)

-- ===== Vehicle =====
AddEventHandler('seatbelt:client:ToggleSeatbelt', function(state)
    if state == nil then state = not seatbelt end
    seatbelt = state == true
end)

AddEventHandler('seatbelt:client:ToggleCruise', function(state)
    if state == nil then state = not cruise end
    cruise = state == true
end)

local fuel, fuelVehicle, fuelTime = 0, 0, 0

local function readFuel(vehicle)
    for _, name in ipairs(Config.FuelResources) do
        if GetResourceState(name) == 'started' then
            local ok, value = pcall(function() return exports[name]:GetFuel(vehicle) end)
            if ok and type(value) == 'number' then return value end
        end
    end
    return GetVehicleFuelLevel(vehicle)
end

local function getFuel(vehicle)
    local now = GetGameTimer()
    if vehicle ~= fuelVehicle or now - fuelTime > 2000 then
        fuelVehicle, fuelTime = vehicle, now
        fuel = percent(readFuel(vehicle))
    end
    return fuel
end

local function isOn(v) return v == true or v == 1 end

local function updateCar(ped, vehicle)
    local speed = GetEntitySpeed(vehicle)
    local _, lights, highbeams = GetVehicleLightsState(vehicle)
    local class = GetVehicleClass(vehicle)
    local gear = GetVehicleCurrentGear(vehicle)
    local aircraft = class == 15 or class == 16

    push('car', {
        speed = math.floor(speed * (setting('unit') == 'mph' and 2.236936 or 3.6) + 0.5),
        rpm = GetIsVehicleEngineRunning(vehicle) and percent(GetVehicleCurrentRpm(vehicle) * 100) or 0,
        gear = speed < 0.5 and 'N' or (gear == 0 and 'R' or tostring(gear)),
        fuel = getFuel(vehicle),
        engine = percent(GetVehicleEngineHealth(vehicle) / 10),
        lights = isOn(lights) or isOn(highbeams),
        locked = GetVehicleDoorLockStatus(vehicle) == 2,
        seatbelt = seatbelt,
        cruise = cruise,
        hasBelt = not aircraft and class ~= 8 and class ~= 14,
        altitude = aircraft and math.floor(GetEntityCoords(ped).z + 0.5) or false
    })
end

-- ===== Stats =====
local function updateStats(ped)
    local player = PlayerId()
    local meta = PlayerData.metadata or {}
    local range = GetEntityMaxHealth(ped) - 100
    local inWater = IsEntityInWater(ped)
    local proximity = LocalPlayer.state.proximity
    local dead = IsEntityDead(ped) or meta.isdead or meta.inlaststand

    push('stats', {
        voice = percent((type(proximity) == 'table' and proximity.index or 2) / 3 * 100),
        talking = isOn(NetworkIsPlayerTalking(player)),
        health = dead and 0 or percent((GetEntityHealth(ped) - 100) / (range > 0 and range or 100) * 100),
        armor = percent(GetPedArmour(ped)),
        hunger = percent(meta.hunger or 100),
        thirst = percent(meta.thirst or 100),
        stress = percent(meta.stress or 0),
        stamina = inWater and 100 or percent(100 - GetPlayerSprintStaminaRemaining(player)),
        oxygen = inWater and percent(GetPlayerUnderwaterTimeRemaining(player) * 10) or 100
    })
end

-- ===== Weapon =====
local UNARMED = joaat('WEAPON_UNARMED') & 0xFFFFFFFF
local weaponLabels = nil

-- Names come from qb-core/shared/weapons.lua
local function weaponLabel(hash)
    if not weaponLabels then
        weaponLabels = {}
        local ok, list = pcall(function() return exports['qb-core']:GetShared('Weapons') end)
        if not ok or type(list) ~= 'table' then
            local core = exports['qb-core']:GetCoreObject()
            list = core.Shared and core.Shared.Weapons or {}
        end
        for key, weapon in pairs(list) do
            if type(key) == 'number' then weaponLabels[key & 0xFFFFFFFF] = weapon.label end
        end
    end
    return weaponLabels[hash] or 'Weapon'
end

local function updateWeapon(ped)
    local weapon = GetSelectedPedWeapon(ped)
    local hash = weapon & 0xFFFFFFFF
    if hash == UNARMED or hash == 0 or IsEntityDead(ped) then
        push('weapon', { name = false, clip = false, reserve = false, max = false })
        return false
    end

    local max = GetMaxAmmoInClip(ped, weapon, true)
    local gun = max > 0 and isOn(IsPedArmed(ped, 4)) -- 4 = firearms only
    local _, clip = GetAmmoInClip(ped, weapon)
    clip = clip or 0
    push('weapon', {
        name = weaponLabel(hash),
        clip = gun and clip or false,
        reserve = gun and math.max(0, GetAmmoInPedWeapon(ped, weapon) - clip) or false,
        max = gun and max or false
    })
    return true
end

-- ===== Info =====
local directions = { 'N', 'NW', 'W', 'SW', 'S', 'SE', 'E', 'NE' }

local function updateInfo(ped)
    local money = PlayerData.money or {}
    local job = PlayerData.job or {}
    local grade = job.grade and job.grade.name
    local coords = GetEntityCoords(ped)
    local street = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local zone = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))

    push('info', {
        id = GetPlayerServerId(PlayerId()),
        players = GlobalState.hudPlayers or 0,
        maxPlayers = GlobalState.hudMaxPlayers or 0,
        server = GlobalState.hudServerName or '',
        time = ('%02d:%02d'):format(GetClockHours(), GetClockMinutes()),
        job = job.label or '',
        grade = (grade and grade ~= 'No Grades') and grade or '',
        cash = money.cash or 0,
        bank = money.bank or 0,
        street = GetStreetNameFromHashKey(street),
        zone = zone ~= 'NULL' and zone or '',
        direction = directions[math.floor((GetEntityHeading(ped) + 22.5) / 45) % 8 + 1]
    })
end

-- ===== Minimap =====
-- The game's own minimap, lifted so the status icons fit underneath it.
local MINIMAP = {
    minimap = { -0.0045, 0.002, 0.150, 0.188888 },
    minimap_mask = { 0.020, 0.032, 0.111, 0.159 },
    minimap_blur = { -0.03, 0.022, 0.266, 0.237 }
}
local mapLeft, mapBottom = 0, 0

local function placeMap(dx, dy)
    for name, p in pairs(MINIMAP) do
        SetMinimapComponentPosition(name, 'L', 'B', p[1] + dx, p[2] - dy, p[3], p[4])
    end
    SetBigmapActive(true, false) -- toggling the big map makes the game apply the new position
    Wait(50)
    SetBigmapActive(false, false)
end

-- Where the minimap sits on screen, in vh, so the UI can line up with it.
local function measureMap()
    local ratio = GetAspectRatio(false)
    local safe = math.abs(GetSafeZoneSize() - 1.0) * 0.5
    local wide = math.min(ratio, 16 / 9)
    mapLeft = math.floor(((ratio - wide) / 2 + (safe + Config.Minimap.x) * wide) * 1000 + 0.5) / 10
    mapBottom = math.floor((safe + Config.Minimap.y) * 1000 + 0.5) / 10
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for name, p in pairs(MINIMAP) do
        SetMinimapComponentPosition(name, 'L', 'B', p[1], p[2], p[3], p[4])
    end
    DisplayRadar(true)
end)

local radarVisible = false

-- Hides the default health and armour bars under the minimap.
CreateThread(function()
    local scaleform = RequestScaleformMovie('minimap')
    while not HasScaleformMovieLoaded(scaleform) do Wait(50) end
    while true do
        if radarVisible then
            BeginScaleformMovieMethod(scaleform, 'SETUP_HEALTH_ARMOUR')
            ScaleformMovieMethodAddParamInt(3)
            EndScaleformMovieMethod()
            Wait(0)
        else
            Wait(250)
        end
    end
end)

-- ===== Loop =====
CreateThread(function()
    local nextInfo = 0
    local mapPlaced = false

    while true do
        local wait = 500

        if nuiReady then
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            local inCar = vehicle ~= 0 and GetVehicleClass(vehicle) ~= 13
            local visible = LocalPlayer.state.isLoggedIn == true
                and PlayerData.money ~= nil
                and not IsPauseMenuActive()
                and not IsScreenFadedOut()
            local cinematic = setting('cinematic')
            local map = visible and not cinematic and (inCar or setting('mapOnFoot'))

            radarVisible = map
            DisplayRadar(map)

            -- Only once the player is in the world and the map is on screen. Earlier than that (server
            -- restart, loading screen) the game misses the second call and the map stays big.
            if LocalPlayer.state.isLoggedIn ~= true then
                mapPlaced = false
            elseif map and not mapPlaced then
                mapPlaced = true
                placeMap(Config.Minimap.x, Config.Minimap.y)
            end

            if visible then
                local now = GetGameTimer()
                updateStats(ped)
                local armed = updateWeapon(ped)
                if inCar then updateCar(ped, vehicle) end
                if now >= nextInfo then
                    nextInfo = now + 500
                    measureMap()
                    if map then SetBigmapActive(false, false) end -- never leave it big
                    updateInfo(ped)
                end
                if inCar or armed then
                    wait = setting('performance') and 200 or 80
                else
                    wait = setting('performance') and 600 or 250
                end
            end
            if not inCar then seatbelt, cruise = false, false end

            push('main', { visible = visible, inCar = inCar, map = map, mapLeft = mapLeft, mapBottom = mapBottom })
        end

        Wait(wait)
    end
end)

-- ===== Stress =====
if Config.Stress.enabled then
    local function active()
        return LocalPlayer.state.isLoggedIn and GetResourceState('qb-hud') ~= 'started'
    end

    CreateThread(function() -- Speeding
        while true do
            Wait(10000)
            local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
            if vehicle ~= 0 and active() and GetVehicleClass(vehicle) <= 12 then
                local limit = seatbelt and Config.Stress.speedBuckled or Config.Stress.speedUnbuckled
                if GetEntitySpeed(vehicle) * 3.6 >= limit then
                    TriggerServerEvent('hud:server:GainStress', math.random(1, 3))
                end
            end
        end
    end)

    CreateThread(function() -- Shooting
        while true do
            local ped = PlayerPedId()
            if IsPedArmed(ped, 4) then
                if IsPedShooting(ped) and active() and math.random() < Config.Stress.shootChance then
                    TriggerServerEvent('hud:server:GainStress', math.random(1, 3))
                end
                Wait(0)
            else
                Wait(1000)
            end
        end
    end)

    CreateThread(function() -- Blurred vision
        while true do
            local stress = PlayerData.metadata and PlayerData.metadata.stress or 0
            if stress >= Config.Stress.blurFrom and active() then
                TriggerScreenblurFadeIn(1000.0)
                Wait(1500)
                TriggerScreenblurFadeOut(1000.0)
                Wait(stress >= 80 and 20000 or 45000)
            else
                Wait(5000)
            end
        end
    end)
end

-- ===== Settings =====
local locale = {}
for key, value in pairs(Locales.en) do locale[key] = value end
for key, value in pairs(Locales[Config.Locale] or {}) do locale[key] = value end

local function openSettings()
    if not nuiReady or not LocalPlayer.state.isLoggedIn or IsPauseMenuActive() then return end
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'openSettings' })
end

for _, command in ipairs(Config.Commands) do
    RegisterCommand(command, openSettings, false)
    TriggerEvent('chat:addSuggestion', '/' .. command, locale.keybind)
end

RegisterKeyMapping(Config.Commands[1], locale.keybind, 'keyboard', Config.Key)

RegisterNUICallback('ready', function(_, cb)
    cb({ defaults = Config.Defaults, saved = settings, locale = locale, version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) })
    cache = {}
    nuiReady = true
end)

-- Saved on the player's own PC
RegisterNUICallback('save', function(data, cb)
    settings = data
    SetResourceKvp(SETTINGS_KEY, json.encode(data))
    cb('ok')
end)

RegisterNUICallback('close', function(_, cb)
    SetNuiFocus(false, false)
    cb('ok')
end)
