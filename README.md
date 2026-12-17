# HUD for QBCore

## Requirements
- qb-core
- Optional: pma-voice (voice range), qb-smallresources (seatbelt and cruise control), a fuel script listed in `config.lua`

## Install
1. Put this folder in your `resources` folder. Keep the same folder name when you update: saved settings belong to it.
2. In `server.cfg`, after the line that starts your QBCore resources, add (use this folder's name):
   ```
   stop qb-hud
   ensure your-folder-name
   ```
3. Restart the server.

The resource must run on a server whose license key belongs to the Cfx.re account that bought it.

## Use
- `/hud` or the `I` key opens the settings. Players can change the key in GTA Settings > Key Bindings > FiveM.
- **Move HUD** lets players drag each part where they want it.
- Settings are saved on each player's PC.

## Logo
Put your server logo in `html/logo.png` (PNG with a transparent background looks best). Without this file no logo is shown.
Players can hide it or change its size in the settings.

## Configure
- `config.lua`: language, commands, server name, fuel scripts, stress, minimap position, default look.
- `locales/`: menu texts. Copy `en.lua`, translate it, change `Locales.en` to your code, then set `Config.Locale`.

## Other resources
The HUD listens to the usual QBCore events: `hud:client:UpdateNeeds`, `hud:client:UpdateStress`,
`hud:client:OnMoneyChange`, `hud:server:GainStress`, `hud:server:RelieveStress`,
`seatbelt:client:ToggleSeatbelt`, `seatbelt:client:ToggleCruise`.

## Terms
One purchase covers the buyer's own servers. Do not resell, share or re-upload this resource.

This product is not affiliated with or endorsed by Rockstar Games, Take-Two Interactive or Cfx.re.
