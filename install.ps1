#requires -Version 5.1
<#
.SYNOPSIS
    Installer for the Metro Awakening "MamaCheats" UE4SS mod.
.DESCRIPTION
    - locates the game's Win64 folder (Oculus or Steam layout, or via -GameDir)
    - verifies UE4SS is installed
    - copies Mods\MamaCheats (main.lua + UEHelpers.lua) into ue4ss\Mods
    - replaces the path placeholders in main.lua with the detected absolute paths
    - enables the mod in ue4ss\Mods\mods.txt  ("MamaCheats : 1")
    - patches the required [Hooks] keys in UE4SS-settings.ini
    - writes %USERPROFILE%\mama_config.txt with sane defaults (unless it exists)
    Idempotent: safe to re-run after game/mod updates.
.EXAMPLE
    .\install.ps1
    .\install.ps1 -GameDir "D:\Games\Metro Awakening" -DryRun
#>
param(
    [string]$GameDir,
    [switch]$DryRun,
    [switch]$ResetConfig
)

$ErrorActionPreference = "Stop"
$modRoot = Join-Path $PSScriptRoot "mods\MamaCheats"
$cfgPath = Join-Path $env:USERPROFILE "mama_config.txt"

function Step([string]$m) { Write-Host "[*] $m" }
function Ok([string]$m)   { Write-Host "[+] $m" -ForegroundColor Green }
function Warn([string]$m) { Write-Host "[!] $m" -ForegroundColor Yellow }
function Die([string]$m)  { Write-Host "[x] $m" -ForegroundColor Red; exit 1 }

function Find-GameWin64 {
    param([string]$Hint)
    if ($Hint) {
        if (Test-Path (Join-Path $Hint "Impact-Win64-Shipping.exe")) { return (Resolve-Path $Hint).Path }
        $w = Join-Path $Hint "Impact\Binaries\Win64"
        if (Test-Path (Join-Path $w "Impact-Win64-Shipping.exe")) { return (Resolve-Path $w).Path }
    }
    $roots = @(
        "C:\Program Files\Oculus\Software\Software",
        "C:\Program Files (x86)\Oculus\Software\Software",
        "D:\Program Files\Oculus\Software\Software",
        "E:\Program Files\Oculus\Software\Software",
        "C:\Program Files (x86)\Steam\steamapps\common",
        "D:\Steam\steamapps\common",
        "D:\SteamLibrary\steamapps\common",
        "E:\SteamLibrary\steamapps\common",
        "F:\SteamLibrary\steamapps\common"
    )
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "*metro*awakening*" } |
            ForEach-Object {
                $w = Join-Path $_.FullName "Impact\Binaries\Win64"
                if (Test-Path (Join-Path $w "Impact-Win64-Shipping.exe")) { return $w }
            }
        foreach ($d in (Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like "*metro*awakening*" })) {
            $w = Join-Path $d.FullName "Impact\Binaries\Win64"
            if (Test-Path (Join-Path $w "Impact-Win64-Shipping.exe")) { return $w }
        }
    }
    return $null
}

$win64 = Find-GameWin64 -Hint $GameDir
if (-not $win64) {
    Die "Metro Awakening not found. Re-run with:  .\install.ps1 -GameDir `"C:\path\to\Impact\Binaries\Win64`""
}
Ok "Game folder: $win64"

$ue4ss    = Join-Path $win64 "ue4ss"
$modsDir  = Join-Path $ue4ss "Mods"
$target   = Join-Path $modsDir "MamaCheats"
$settings = Join-Path $ue4ss "UE4SS-settings.ini"

if (-not (Test-Path (Join-Path $ue4ss "UE4SS.dll"))) {
    Warn "UE4SS is not installed under $ue4ss"
    Write-Host "    Install UE4SS v4 first (unzip its contents into the game's Win64 folder):"
    Write-Host "    https://github.com/UE4SS/UE4SS/releases"
    Write-Host "    Then re-run this installer."
    exit 1
}
Ok "UE4SS found"

# ---------- 1) UE4SS-settings.ini: required hooks ----------
$hookWant = [ordered]@{
    HookProcessInternal          = 1
    HookInitGameState            = 1
    HookProcessLocalScriptFunction = 1
    HookEngineTick               = 1
    HookLoadMap                  = 0
}
if (Test-Path $settings) {
    $txt = [System.IO.File]::ReadAllText($settings)
    $changed = $false
    foreach ($k in $hookWant.Keys) {
        $want  = [string]$hookWant[$k]
        $regex = "(?m)^[;# ]*$k\s*=\s*\d+\s*\r?$"
        if ($txt -match $regex) {
            $cur = [int]($Matches[0] -replace '.*=\s*(\d+)\s*\r?$', '$1')
            if ($cur -ne $want) {
                $txt = [regex]::Replace($txt, $regex, { param($m) "$k = $want" })
                $changed = $true
                Step "hook $k = $want (was $cur)"
            }
        } else {
            if ($txt -match "(?m)^\[Hooks\]\s*\r?$") {
                $txt = [regex]::Replace($txt, "(?m)^\[Hooks\]\s*\r?$", "[Hooks]`r`n$k = $want`r`n")
            } else {
                $txt = $txt.TrimEnd() + "`r`n`r`n[Hooks]`r`n$k = $want`r`n"
            }
            $changed = $true
            Step "hook $k = $want (added, key was missing)"
        }
    }
    if ($changed) {
        if (-not $txt.EndsWith("`n")) { $txt += "`r`n" }
        if ($DryRun) { Step "[DryRun] would patch UE4SS-settings.ini" }
        else { [System.IO.File]::WriteAllText($settings, $txt); Ok "UE4SS-settings.ini patched" }
    } else {
        Ok "UE4SS-settings.ini hooks already correct"
    }
} else {
    Warn "UE4SS-settings.ini not found - skipping hook patch (check UE4SS docs manually)"
}

# ---------- 2) mod files ----------
$tplPath = Join-Path $modRoot "Scripts\main.lua"
if (-not (Test-Path $tplPath)) { Die "package incomplete: $tplPath missing" }
$tpl     = [System.IO.File]::ReadAllText($tplPath)
$luaDir  = $target.Replace('\', '\\')
$luaCfg  = $cfgPath.Replace('\', '\\')
$main    = $tpl.Replace('@@MOD_DIR@@', $luaDir).Replace('@@CONFIG_FILE@@', $luaCfg)
if ($main.Contains('@@MOD_DIR@@') -or $main.Contains('@@CONFIG_FILE@@')) { Die "placeholder replacement failed" }

$dstScripts = Join-Path $target "Scripts"
if ($DryRun) {
    Step "[DryRun] would copy mod to $target (main.lua + UEHelpers.lua, paths injected)"
} else {
    New-Item -ItemType Directory -Force -Path $dstScripts | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $dstScripts "main.lua"), $main)
    Copy-Item (Join-Path $modRoot "Scripts\UEHelpers.lua") (Join-Path $dstScripts "UEHelpers.lua") -Force
    Ok "mod installed: $dstScripts"
}

# ---------- 3) mods.txt enablement ----------
$modsTxt = Join-Path $modsDir "mods.txt"
if (-not (Test-Path $modsTxt)) { New-Item -ItemType File -Force -Path $modsTxt | Out-Null }
$mt = [System.IO.File]::ReadAllText($modsTxt)
if ($mt -notmatch '(?m)^\s*MamaCheats\s*:\s*1\s*\r?$') {
    if ($DryRun) { Step "[DryRun] would add 'MamaCheats : 1' to mods.txt" }
    else {
        [System.IO.File]::AppendAllText($modsTxt, "MamaCheats : 1`r`n")
        Ok "mod enabled in mods.txt"
    }
} else {
    Ok "mod already enabled in mods.txt"
}

# ---------- 4) config ----------
if ((-not (Test-Path $cfgPath)) -or $ResetConfig) {
    $cfg = "god = 1`r`nammo = 1`r`nflashlight = 1`r`nfilter = 1`r`n"
    if ($DryRun) { Step "[DryRun] would write default config to $cfgPath" }
    else { [System.IO.File]::WriteAllText($cfgPath, $cfg); Ok "config written: $cfgPath" }
} else {
    Ok "config kept: $cfgPath"
}

if ($DryRun) { Ok "DryRun finished - nothing was changed."; exit 0 }
Ok "Installation complete."
Write-Host ""
Write-Host "  Config : $cfgPath   (god / ammo / flashlight / filter = 1 or 0)"
Write-Host "  Log    : $target\mama_log.txt"
Write-Host "  Start the game through the Meta Quest app / AirStream (NOT the exe directly)."
Write-Host "  If cheats do not appear, check $target\mama_log.txt for a 'loaded v' line."
