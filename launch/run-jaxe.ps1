# Lance jaxe avec la configuration de reference du depot.
# Aucun binaire n'est fourni : ce script suppose que jaxe.exe et les fichiers du jeu sont deja la.
#
#   .\run-jaxe.ps1                      # detection automatique + reglages de reference
#   .\run-jaxe.ps1 -FrameGen            # + generation d'images (~28 affichees pour ~13 reelles)
#   .\run-jaxe.ps1 -DryRun              # affiche la config sans lancer
#   .\run-jaxe.ps1 -Extra @{ JAXE_AMBIENT = '1.0' }
param(
    [string]$JaxeRoot,
    [string]$GameDir,
    [string]$Settings,
    [string]$Console = 'series-s',
    [string]$Log,
    [switch]$FrameGen,
    [hashtable]$Extra = @{},
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

function Fail($msg) { Write-Host "ERREUR : $msg" -ForegroundColor Red; exit 1 }

# --- 1. ou est le runtime -------------------------------------------------
if (-not $JaxeRoot) {
    foreach ($c in @($env:JAXE_ROOT, (Join-Path $PSScriptRoot '..\jaxe\extracted'), 'C:\dev\jaxe\extracted')) {
        if ($c -and (Test-Path (Join-Path $c 'jaxe.exe'))) { $JaxeRoot = (Resolve-Path $c).Path; break }
    }
}
if (-not $JaxeRoot -or -not (Test-Path (Join-Path $JaxeRoot 'jaxe.exe'))) {
    Fail "jaxe.exe introuvable. Passe -JaxeRoot <dossier contenant jaxe.exe>."
}
$JaxeRoot = (Resolve-Path $JaxeRoot).Path

# --- 2. ou est le jeu ----------------------------------------------------
$exeName = 'game_scarlett_master.exe'
if (-not $GameDir) {
    $GameDir = $env:JAXE_GAME_DIR
    if (-not $GameDir) {
        $hit = Get-ChildItem 'C:\gta' -Directory -ErrorAction SilentlyContinue |
            Where-Object { (Test-Path (Join-Path $_.FullName $exeName)) -and (Test-Path (Join-Path $_.FullName 'shaders.rpf')) } |
            Select-Object -First 1
        if ($hit) { $GameDir = $hit.FullName }
    }
}
if (-not $GameDir -or -not (Test-Path (Join-Path $GameDir $exeName))) {
    Fail "jeu introuvable ($exeName). Passe -GameDir <dossier du jeu>."
}
$GameDir = (Resolve-Path $GameDir).Path
foreach ($f in 'shaders.rpf', 'levels.rpf', 'data.rpf') {
    if (-not (Test-Path (Join-Path $GameDir $f))) { Fail "$f manquant dans $GameDir : build incomplete." }
}

# --- 3. reglages ---------------------------------------------------------
if (-not $Settings) {
    $c = Join-Path $PSScriptRoot '..\docs\jaxe-reglages-reference.txt'
    if (Test-Path $c) { $Settings = $c }
}
if ($Settings -and -not (Test-Path $Settings)) { Fail "fichier de reglages absent : $Settings" }

Get-Process jaxe -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 3

$applied = 0
if ($Settings) {
    foreach ($line in Get-Content $Settings) {
        if ($line -match '^\s*([A-Z][A-Z0-9_]+)\s*=\s*(.*)$') {
            Set-Item -Path "Env:$($Matches[1])" -Value $Matches[2].Trim()
            $applied++
        }
    }
}

$env:JAXE_GAME_DIR = $GameDir
# chemins du runtime : le fichier de reglages du depot est portable et ne les contient pas
$env:JAXE_CACHE_DIR = Join-Path $JaxeRoot 'cache'
$env:JAXE_DATA_DIR = Join-Path $JaxeRoot 'data'
$env:JAXE_FIDELITYFX_DIR = Join-Path $JaxeRoot 'fidelityfx'
foreach ($k in $Extra.Keys) { Set-Item -Path "Env:$k" -Value $Extra[$k] }

if ($FrameGen) {
    Set-Item -Path Env:JAXE_FIDELITYFX_FRAMEGEN -Value '1'
    Set-Item -Path Env:JAXE_FRAME_INTERVAL_MS -Value '33.333'
} else {
    Set-Item -Path Env:JAXE_FIDELITYFX_FRAMEGEN -Value '0'
}

if (-not $Log) { $Log = Join-Path $JaxeRoot 'logs\direct.log' }
New-Item -ItemType Directory -Force -Path (Split-Path $Log) | Out-Null
Set-Item -Path Env:JAXE_LOG_FILE -Value $Log

# --- 4. resume -----------------------------------------------------------
$ver = if (Test-Path (Join-Path $JaxeRoot 'version.txt')) { (Get-Content (Join-Path $JaxeRoot 'version.txt')).Trim() } else { '?' }
Write-Host "runtime      $JaxeRoot ($ver)"
Write-Host "jeu          $GameDir"
Write-Host "console      $Console"
$src = if ($Settings) { Split-Path $Settings -Leaf } else { 'aucun fichier' }
Write-Host "reglages     $applied variables ($src)"
Write-Host "frame gen    $(if ($FrameGen) { 'ON (images affichees x2)' } else { 'OFF' })"
foreach ($k in $Extra.Keys) { Write-Host "override     $k = $($Extra[$k])" }
Write-Host "journal      $Log"

if ($DryRun) { Write-Host "`n-DryRun : rien n'a ete lance."; return }

# --- 5. lancement --------------------------------------------------------
$p = Start-Process -FilePath (Join-Path $JaxeRoot 'jaxe.exe') -WorkingDirectory $JaxeRoot `
    -ArgumentList @('run', '--console', $Console, "`"$GameDir\$exeName`"", '--execute') -PassThru
Write-Host "`njaxe pid $($p.Id) - le monde met 1 a 4 minutes a apparaitre." -ForegroundColor Green
Write-Host "F1 = reglages, F3 = overlay."
