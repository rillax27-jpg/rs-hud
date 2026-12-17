local QBCore = exports['qb-core']:GetCoreObject({ 'Functions' })

-- ===== Player count and server name =====
CreateThread(function()
    if GetResourceState('qb-hud') == 'started' then
        print('^3[' .. GetCurrentResourceName() .. '] qb-hud is running too. Stop it, or players will see two HUDs.^7')
    end

    local name = Config.ServerName
    if name == '' then name = GetConvar('sv_projectName', 'FiveM') end
    GlobalState.hudServerName = name:gsub('%^%d', '') -- strip colour codes such as ^1
    GlobalState.hudMaxPlayers = GetConvarInt('sv_maxclients', 48)

    local last = -1
    while true do
        local count = #GetPlayers()
        if count ~= last then
            last = count
            GlobalState.hudPlayers = count
        end
        Wait(3000)
    end
end)

-- ===== Stress =====
-- Same event names as qb-hud, because other QBCore resources trigger them.
local function changeStress(src, amount, sign)
    if not Config.Stress.enabled or GetResourceState('qb-hud') == 'started' then return end
    if type(amount) ~= 'number' or amount ~= amount or amount <= 0 or amount > 100 then return end

    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local job = Player.PlayerData.job
    if sign > 0 and (Config.Stress.ignoreJobs[job.name] or Config.Stress.ignoreJobs[job.type]) then return end

    local stress = (Player.PlayerData.metadata.stress or 0) + math.floor(amount) * sign
    stress = math.max(0, math.min(100, stress))
    Player.Functions.SetMetaData('stress', stress)
    TriggerClientEvent('hud:client:UpdateStress', src, stress)
end

RegisterNetEvent('hud:server:GainStress', function(amount)
    changeStress(source, amount, 1)
end)

RegisterNetEvent('hud:server:RelieveStress', function(amount)
    changeStress(source, amount, -1)
end)
