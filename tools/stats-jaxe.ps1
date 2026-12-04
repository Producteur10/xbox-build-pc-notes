# Compare des logs jaxe a nombre de draws egal (le seul invariant honnete entre deux runs).
# .\stats-jaxe.ps1 -Logs 'logs\direct.log','logs\bench-threads.log'
param(
    [Parameter(Mandatory = $true)][string[]]$Logs,
    [int]$MinDraws = 3000,
    [int]$Bucket = 1000,
    [int]$LastMinutes = 0,
    [string]$Root = 'C:\dev\jaxe\extracted'
)
$pat = 'T(\d{2}:\d{2}:\d{2})\.\d+Z.*?([\d.]+) fps, ([\d.]+) ms/frame \((.*?), (\d+) draws/frame'
$re = New-Object System.Text.RegularExpressions.Regex($pat, [System.Text.RegularExpressions.RegexOptions]::Compiled)

function Get-Rows([string]$path) {
    $rows = New-Object System.Collections.ArrayList
    $fs = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    $rd = New-Object IO.StreamReader($fs)
    try {
    while ($null -ne ($line = $rd.ReadLine())) {
        if ($line.IndexOf(' draws/frame') -lt 0) { continue }
        $m = $re.Match($line)
        if (-not $m.Success) { continue }
        $par = $m.Groups[4].Value
        $prep = 0.0; $gpu = 0.0; $back = 0.0
        $mp = [regex]::Match($par, '([\d.]+) preparing')
        if ($mp.Success) { $prep = [double]$mp.Groups[1].Value }
        $mg = [regex]::Match($par, '([\d.]+) on the GPU')
        if ($mg.Success) { $gpu = [double]$mg.Groups[1].Value }
        $mb = [regex]::Match($par, '([\d.]+) copying back')
        if ($mb.Success) { $back = [double]$mb.Groups[1].Value }
        [void]$rows.Add([pscustomobject]@{
                t = [TimeSpan]::Parse($m.Groups[1].Value)
                fps = [double]$m.Groups[2].Value
                ms = [double]$m.Groups[3].Value
                prep = $prep; gpu = $gpu; back = $back
                draws = [int]$m.Groups[5].Value
            })
    }
    } finally { $rd.Dispose(); $fs.Dispose() }
    $rows
}

function Med($a) {
    $s = @($a | Sort-Object)
    if ($s.Count -eq 0) { return [double]::NaN }
    $s[[int][Math]::Floor($s.Count / 2)]
}

$sets = @{}
foreach ($l in $Logs) {
    $p = if ([IO.Path]::IsPathRooted($l)) { $l } else { Join-Path $Root $l }
    if (-not (Test-Path $p)) { "absent : $p"; continue }
    $rows = @(Get-Rows $p)
    if ($rows.Count -eq 0) { "vide : $p"; continue }
    if ($LastMinutes -gt 0) {
        $end = ($rows | Measure-Object t -Maximum).Maximum
        $rows = @($rows | Where-Object { ($end - $_.t).TotalMinutes -le $LastMinutes })
    }
    $name = [IO.Path]::GetFileNameWithoutExtension($p)
    $sets[$name] = $rows
    $dense = @($rows | Where-Object { $_.draws -ge $MinDraws })
    if ($dense.Count -eq 0) { "$name : aucune fenetre >= $MinDraws draws"; continue }
    "{0} : {1} fenetres >= {2} draws | ms median {3:N1} | fps median {4:N1} | prep {5:N1} | GPU {6:N1} | retour {7:N1} | draws {8:N0}" -f `
        $name, $dense.Count, $MinDraws, (Med $dense.ms), (Med $dense.fps), (Med $dense.prep), (Med $dense.gpu), (Med $dense.back), (Med $dense.draws)
}

if ($sets.Count -lt 2) { return }

"`n-- par tranche de draws (ms/image median, n) --"
$names = @($sets.Keys)
$header = "draws  " + (($names | ForEach-Object { "{0,-22}" -f $_ }) -join '')
$header
foreach ($b in ($sets[$names[0]] | Where-Object { $_.draws -ge $MinDraws } | ForEach-Object { [int]([Math]::Floor($_.draws / $Bucket) * $Bucket) } | Sort-Object -Unique)) {
    $line = "{0,-7}" -f $b
    foreach ($n in $names) {
        $sel = @($sets[$n] | Where-Object { $_.draws -ge $b -and $_.draws -lt ($b + $Bucket) })
        if ($sel.Count -eq 0) { $line += "{0,-22}" -f '-' }
        else { $line += "{0,-22}" -f ("{0:N1} ms ({1})" -f (Med $sel.ms), $sel.Count) }
    }
    $line
}
