#requires -Version 5.1
<#
.SYNOPSIS
    Removes the Metro Awakening "MamaCheats" mod again.
.DESCRIPTION
    Deletes ue4ss\Mods\MamaCheats, removes its line from mods.txt.
    The config file (%USERPROFILE%\mama_config.txt) is kept on purpose.
.EXAMPLE
    .\uninstall.ps1
    .\uninstall.ps1 -GameDir "D:\Games\Metro Awakening" -Force
#>
param(
    [string]$GameDir,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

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
        foreach ($d in (Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like "*metro*awakening*" })) {
            $w = Join-Path $d.FullName "Impact\Binaries\Win64"
            if (Test-Path (Join-Path $w "Impact-Win64-Shipping.exe")) { return $w }
        }
    }
    return $null
}

$win64 = Find-GameWin64 -Hint $GameDir
if (-not $win64) { Write-Host "[x] Metro Awakening not found."; exit 1 }
$target = Join-Path (Join-Path $win64 "ue4ss") "Mods\MamaCheats"

if (-not (Test-Path $target)) {
    Write-Host "[+] Mod not installed at $target - nothing to do."
    exit 0
}

if (-not $Force) {
    $ans = Read-Host "Remove $target ? [y/N]"
    if ($ans -notmatch '^(y|j|yes)$') { Write-Host "Aborted."; exit 0 }
}

Remove-Item -Path $target -Recurse -Force
Write-Host "[+] Removed $target"

$modsTxt = Join-Path (Join-Path $win64 "ue4ss") "Mods\mods.txt"
if (Test-Path $modsTxt) {
    $lines = Get-Content $modsTxt | Where-Object { $_ -notmatch '^\s*MamaCheats\s*:' }
    [System.IO.File]::WriteAllLines($modsTxt, $lines)
    Write-Host "[+] Removed entry from mods.txt"
}

Write-Host "[+] Uninstall done. Config file was kept: $env:USERPROFILE\mama_config.txt"
