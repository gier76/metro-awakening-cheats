# Metro Awakening – MamaCheats (UE4SS)

Trainer-/Cheat-Mod für **Metro Awakening** (VR, UE4) mit **UE4SS v4** – für den
Meta-PC-Build (Oculus/AirStream) und Steam-Layout.

| Funktion | Config-Key | Wirkung |
|---|---|---|
| God Mode | `god = 1` | Leben wird automatisch aufgefüllt, Schaden wird ignoriert |
| Unbegrenzte Munition | `ammo = 1` | Magazine **aller** Waffen (Pistole, Gewehr, Schrotflinte, Armbrust …) werden automatisch nachgeladen; `InfiniteAmmo` auf dem Ammo-Slot |
| Taschenlampe | `flashlight = 1` | Akku bleibt voll |
| Gasfilter | `filter = 1` | Filterhaltbarkeit bleibt voll |

In-Game verifiziert am 15.12.2026 auf dem Meta-PC-Build: God Mode +
unbegrenzte Munition für Pistole, Gewehr und Armbrust.

---

## Voraussetzungen

1. **Metro Awakening** installiert (Oculus/Meta-PC-Build oder Steam).
2. **UE4SS v4** im Spielordner – *nicht* Teil dieses Pakets.
   Download: <https://github.com/UE4SS/UE4SS/releases> → Entpacken nach
   `…\Impact\Binaries\Win64\` (danach existiert `ue4ss\UE4SS.dll`).
3. **PowerShell 5.1+** (Standard unter Windows 10/11).

## Installation

PowerShell **als Administrator** öffnen (Schreibzugriff auf `Program Files`),
dann in diesem Ordner:

```powershell
.\install.ps1
```

Der Installer:

* findet das Spiel automatisch (Oculus- und Steam-Layout) – überschreiben mit
  `.\install.ps1 -GameDir "D:\Games\Metro Awakening"` (egal ob der Pfad den
  Spielordner oder direkt `Impact\Binaries\Win64` ist),
* prüft, ob UE4SS vorhanden ist,
* kopiert `mods\MamaCheats` nach `…\Win64\ue4ss\Mods\` und setzt die absoluten
  Pfade in `main.lua` ein,
* trägt `MamaCheats : 1` in `ue4ss\Mods\mods.txt` ein,
* setzt die nötigen Hooks in `UE4SS-settings.ini`
  (`HookProcessInternal`, `HookInitGameState`, `HookProcessLocalScriptFunction`,
  `HookEngineTick` = 1, `HookLoadMap` = 0 – `HookLoadMap = 1` zerstört den
  VR-Handshake),
* legt die Config-Datei an, falls keine existiert.

`.\install.ps1 -DryRun` zeigt nur an, was passieren würde. Nach Game-Updates
einfach erneut ausführen (idempotent).

## Konfiguration

`%USERPROFILE%\mama_config.txt`, wird bei der ersten Installation angelegt:

```ini
god = 1
ammo = 1
flashlight = 1
filter = 1
```

Wert auf `0` setzt die jeweilige Funktion aus. Die Datei wird alle 2 Sekunden
eingelesen – Schalter umlegen ohne Spiel-Neustart möglich.

## Spiel starten

Immer über die **Meta-Quest-App / AirStream** (bzw. Steam) starten.
`Impact-Win64-Shipping.exe` direkt starten endet auf dem Meta-Build nach ~1 s
(VR-Handshake). Das ist eine UE4SS/Oculus-Eigenheit, kein Mod-Fehler.

## Fehlerbehebung

| Symptom | Prüfen |
|---|---|
| Gar keine Cheats | `…\Win64\ue4ss\Mods\MamaCheats\mama_log.txt` – frische Session muss eine Zeile `main.lua loaded v…` enthalten. Fehlt sie: steht `MamaCheats : 1` in `mods.txt` (Doppelpunkt, nicht `=`)? Liegt UE4SS wirklich in `Win64\ue4ss\`? |
| God Mode ja, Munition nein | In `mama_log.txt` nach `ammo:`-Zeilen und der periódischen Zeile `ammo: summary mags ok=… err=…` schauen |
| Spiel crasht beim Start | `UE4SS-settings.ini`: `HookLoadMap` muss `0` sein; GUI-Konsole aus (`GuiConsoleEnabled = 0`) stört den VR-Compositor ebenfalls |
| Logs | `…\Mods\MamaCheats\mama_log.txt` (Mod), `…\Win64\ue4ss\UE4SS.log` (Engine) |

## Deinstallation

```powershell
.\uninstall.ps1        # fragt vorher nach
.\uninstall.ps1 -Force # ohne Nachfrage
```

Entfernt den Mod-Ordner und den `mods.txt`-Eintrag; die Config-Datei bleibt
erhalten.

## Hinweise / Disclaimer

* Singleplayer-Fun-Mod. Nicht in Online- oder Ranglisten-Kontexten verwenden;
  in Spielen mit Mix-Betrieb droht ein Bann durch Anti-Cheat.
* Offsets/Klassen sind an den ausgelieferten Spielstand gebunden; ein Game-
  Update kann einzelne Funktionen brechen (der Mod degradiert sauber und loggt
  den Grund).
* Nicht affiliated mit Vertigo Games, Snowblind oder Meta.

## Lizenz

MIT – siehe [LICENSE](LICENSE).
