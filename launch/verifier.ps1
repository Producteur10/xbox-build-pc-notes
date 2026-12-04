# Verification avant de lancer : dit ce qui manque et ce qui va limiter.
#   .\verifier.ps1
#   .\verifier.ps1 -JaxeRoot D:\jaxe -GameDir D:\GTA6
param(
    [string]$JaxeRoot,
    [string]$GameDir
)
$ErrorActionPreference = 'SilentlyContinue'
$ok = 0; $warn = 0; $bad = 0
function Line($state, $label, $detail) {
    $c = switch ($state) { 'OK' { 'Green' } 'WARN' { 'Yellow' } default { 'Red' } }
    Write-Host ("[{0,-4}] {1,-22} {2}" -f $state, $label, $detail) -ForegroundColor $c
    if ($state -eq 'OK') { $script:ok++ } elseif ($state -eq 'WARN') { $script:warn++ } else { $script:bad++ }
}

Write-Host "`n=== runtime ===" -ForegroundColor Cyan
if (-not $JaxeRoot) {
    foreach ($c in @($env:JAXE_ROOT, (Join-Path $PSScriptRoot '..\jaxe\extracted'), 'C:\dev\jaxe\extracted')) {
        if ($c -and (Test-Path (Join-Path $c 'jaxe.exe'))) { $JaxeRoot = (Resolve-Path $c).Path; break }
    }
}
if ($JaxeRoot -and (Test-Path (Join-Path $JaxeRoot 'jaxe.exe'))) {
    $ver = (Get-Content (Join-Path $JaxeRoot 'version.txt')).Trim()
    Line OK 'jaxe.exe' "$JaxeRoot ($ver)"
    $fx = Join-Path $JaxeRoot 'fidelityfx\amd_fidelityfx_framegeneration_dx12.dll'
    if (Test-Path $fx) { Line OK 'fidelityfx' 'frame generation disponible' } else { Line WARN 'fidelityfx' 'absent : pas de Frame Gen ni de FSR PC' }
    $cache = Join-Path $JaxeRoot 'cache'
    $mb = [int](((Get-ChildItem $cache -Recurse -File | Measure-Object Length -Sum).Sum) / 1MB)
    if ($mb -gt 50) { Line OK 'cache shaders' "$mb Mo" } else { Line WARN 'cache shaders' 'vide ou absent : le premier lancement compilera (lent)' }
} else {
    Line BAD 'jaxe.exe' 'introuvable : -JaxeRoot <dossier>'
}

Write-Host "`n=== jeu ===" -ForegroundColor Cyan
if (-not $GameDir) {
    $GameDir = $env:JAXE_GAME_DIR
    if (-not $GameDir) {
        $hit = Get-ChildItem 'C:\gta' -Directory | Where-Object {
            (Test-Path (Join-Path $_.FullName 'game_scarlett_master.exe')) -and (Test-Path (Join-Path $_.FullName 'shaders.rpf'))
        } | Select-Object -First 1
        if ($hit) { $GameDir = $hit.FullName }
    }
}
if ($GameDir -and (Test-Path (Join-Path $GameDir 'game_scarlett_master.exe'))) {
    Line OK 'game exe' $GameDir
    foreach ($f in 'shaders.rpf', 'levels.rpf', 'data.rpf', 'audio.rpf') {
        if (Test-Path (Join-Path $GameDir $f)) { Line OK $f ("{0} Mo" -f [int]((Get-Item (Join-Path $GameDir $f)).Length / 1MB)) }
        else { Line BAD $f 'manquant' }
    }
    $sz = [int](((Get-ChildItem $GameDir -Recurse -File | Measure-Object Length -Sum).Sum) / 1GB)
    if ($sz -ge 100) { Line OK 'taille build' "$sz Go" } else { Line WARN 'taille build' "$sz Go : build incomplete ?" }
} else {
    Line BAD 'game exe' 'introuvable : -GameDir <dossier>'
}

Write-Host "`n=== machine ===" -ForegroundColor Cyan
$ram = [int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
if ($ram -ge 24) { Line OK 'RAM' "$ram Go" } else { Line WARN 'RAM' "$ram Go : le runtime basculera la memoire du jeu sur le SSD" }

$gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'Radeon|NVIDIA|Arc' } | Select-Object -First 1
$vram = 0
Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' |
    ForEach-Object { $v = (Get-ItemProperty $_.PSPath).'HardwareInformation.qwMemorySize'; if ($v) { $vram = [math]::Max($vram, $v) } }
if ($gpu) { Line OK 'GPU' "$($gpu.Name) / pilote $($gpu.DriverVersion)" }
if ($vram -gt 0) {
    $gb = [math]::Round($vram / 1GB, 1)
    if ($gb -ge 12) { Line OK 'VRAM' "$gb Go (qualite Auto = Medium)" } else { Line WARN 'VRAM' "$gb Go (qualite Auto = Low)" }
}

$free = [int]((Get-PSDrive C).Free / 1GB)
if ($free -ge 20) { Line OK 'disque C:' "$free Go libres" } else { Line WARN 'disque C:' "$free Go libres : cache et copies temporaires" }

$plan = (powercfg /getactivescheme) -replace '.*\(|\)\s*$', ''
Line OK 'plan alimentation' $plan

$vbs = (Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard).VirtualizationBasedSecurityStatus
if ($vbs -eq 2) { Line WARN 'VBS/HVCI' 'actif : 5 a 15 % de CPU en moins (se desactive dans Securite Windows)' } else { Line OK 'VBS/HVCI' 'inactif' }

$hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode).HwSchMode
Line OK 'HAGS' $(if ($hags -eq 2) { 'actif' } else { 'inactif' })

Write-Host "`n$ok OK, $warn avertissement(s), $bad bloquant(s)." -ForegroundColor Cyan
if ($bad -gt 0) { Write-Host "Corrige les lignes rouges avant de lancer." -ForegroundColor Red }
