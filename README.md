# Metro Awakening – MamaCheats (UE4SS)

Trainer/cheat mod for **Metro Awakening** (VR, UE4) running on **UE4SS v4** – Meta Quest PC build (Oculus/AirStream) and Steam layout.

| Feature | Config key | What it does |
|---|---|---|
| God mode | `god = 1` | Health is kept topped up; damage is ignored |
| Infinite ammo | `ammo = 1` | Magazines of **all** weapons (pistol, rifle, shotgun, crossbow…) are refilled automatically; ammo slot `InfiniteAmmo` enabled |
| Flashlight | `flashlight = 1` | Battery charge kept full |
| Gas-mask filter | `filter = 1` | Filter durability kept full |

Verified in-game 2026-12-15 on the Meta-PC build: god mode + unlimited ammo on pistol, rifle and crossbow.

---

## Voraussetzungen / Requirements

1. **Metro Awakening** installed (Oculus/Meta PC build or Steam).
2. **UE4SS v4** installed in the game folder – *not* included here.
   Download: <https://github.com/UE4SS/UE4SS/releases> → unzip the contents into
   `…\Impact\Binaries\Win64\` (so that `ue4ss\UE4SS.dll` exists).
3. **PowerShell 5.1+** (standard on Windows 10/11).

## Installation

Open PowerShell **as Administrator** (writing to `Program Files` needs elevation),
then, from this folder:

```powershell
.\install.ps1
```

The installer:

* finds the game automatically (Oculus and Steam layouts) – override with
  `.\install.ps1 -GameDir "D:\Games\Metro Awakening"` (any path that contains, or is, `Impact\Binaries\Win64`),
* checks that UE4SS is present,
* copies `mods\MamaCheats` into `…\Win64\ue4ss\Mods\` and injects the correct
  absolute paths into `main.lua`,
* adds `MamaCheats : 1` to `ue4ss\Mods\mods.txt`,
* sets the hooks the mod needs in `UE4SS-settings.ini`
  (`HookProcessInternal`, `HookInitGameState`, `HookProcessLocalScriptFunction`,
  `HookEngineTick` = 1, `HookLoadMap` = 0 – `HookLoadMap = 1` breaks the VR handshake),
* writes the config file if none exists.

`.\install.ps1 -DryRun` shows what would happen without touching anything.
Re-running the installer after a game update is safe (idempotent).

## Configuration

`%USERPROFILE%\mama_config.txt`, created on first install:

```ini
god = 1
ammo = 1
flashlight = 1
filter = 1
```

Set any key to `0` to disable that feature. The file is re-read every 2 s –
no game restart needed to toggle.

## Start the game

Always start through the **Meta Quest app / AirStream** (or the Steam launch).
Starting `Impact-Win64-Shipping.exe` directly exits after ~1 s on the Meta build
(VR handshake). This is a UE4SS/Oculus limitation, not a mod bug.

## Troubleshooting

| Symptom | Check |
|---|---|
| No cheats at all | `…\Win64\ue4ss\Mods\MamaCheats\mama_log.txt` – a fresh session must contain a `main.lua loaded v…` line. Missing = mod never loaded: is `MamaCheats : 1` in `mods.txt` (colon, not `=`)? Is UE4SS actually in `Win64\ue4ss\`? |
| God mode works, ammo doesn't | Look in `mama_log.txt` for `ammo:` lines and the periodic `ammo: summary mags ok=… err=…` line |
| Game crashes on launch | `UE4SS-settings.ini`: `HookLoadMap` must be `0`; GUI console off (`GuiConsoleEnabled = 0`) can also disturb the VR compositor |
| Logs | `…\Mods\MamaCheats\mama_log.txt` (mod), `…\Win64\ue4ss\UE4SS.log` (engine) |

## Uninstall

```powershell
.\uninstall.ps1        # asks before removing
.\uninstall.ps1 -Force # no question
```

Removes the mod folder and its `mods.txt` entry; keeps your config file.

## Notes / Disclaimer

* Single-player fun mod. Do not use in any online or ranked context; you may
  get banned by anti-cheat in games that mix both.
* Reverse-engineered offsets/classes are tied to the shipped game build; a game
  update can break individual features (the mod degrades gracefully and logs why).
* Not affiliated with Vertigo Games, Snowblind or Meta.

## License

MIT – see [LICENSE](LICENSE).

---

## English summary

UE4SS v4 Lua trainer for Metro Awakening (VR): god mode, automatic magazine
refill for every weapon including the crossbow, flashlight battery, gas-mask
filter. `install.ps1` locates the game (Oculus/Steam), installs the mod into
`ue4ss\Mods`, enables it in `mods.txt`, patches the required UE4SS hooks and
writes `%USERPROFILE%\mama_config.txt` (`god/ammo/flashlight/filter = 1|0`).
Requires UE4SS v4 (separate download). Start the game via the Meta Quest app /
AirStream, never the exe directly. Logs: `Mods\MamaCheats\mama_log.txt`.
MIT licensed.
