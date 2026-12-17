# RELLAX HUD

A clean, modern and fully customizable HUD for FiveM.
Made by **Rellax Development**. 100% free.

## Features

- **Info panel**: players, ID, server name, time, job, cash, bank, weapon and street
- **Status icons**: health, armor, hunger, thirst, stress, stamina, oxygen and voice
- **Icon shapes**: circle, square, diamond, fill or bar, with a color for each icon
- **Speedometer**: Ring, Ticks or Digital style, with KM/H or MPH
- **Minimap** with street name and direction
- **Cinematic mode**: hides the HUD and adds black bars
- **Server logo**: resize it, animate it or hide it
- **Move HUD**: drag every part anywhere on the screen
- Settings are saved on each player's PC
- Performance mode to save FPS

## Requirements

- qb-core
- Optional: pma-voice (voice range), qb-smallresources (seatbelt and cruise control), a fuel script listed in `config.lua`

## Install

1. Download the latest version from [Releases](../../releases).
2. Put the `rs-hud` folder in your `resources` folder. Keep the same folder name when you update: saved settings belong to it.
3. In `server.cfg`, after the line that starts your QBCore resources, add:
   ```
   stop qb-hud
   ensure rs-hud
   ```
4. Restart the server.

## Use

- `/hud` or the `I` key opens the settings. Players can change the key in GTA Settings > Key Bindings > FiveM.
- **Move HUD** lets players drag each part where they want it.

## Logo

Put your server logo in `html/logo.png` (PNG with a transparent background looks best). Without this file no logo is shown.
Players can hide it or change its size in the settings.

## Configure

- `config.lua`: language, commands, server name, fuel scripts, stress, minimap position, default look.
- `locales/`: menu texts. Copy `en.lua`, translate it, change `Locales.en` to your code, then set `Config.Locale`.

## Support

Need help or want more free scripts? Join our Discord:
**https://discord.gg/uu8pezmHva**
