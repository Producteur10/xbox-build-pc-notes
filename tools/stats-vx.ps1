param([string]$Log, [int]$MinDraws = 500)
$pat = '([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?; ([\d.]+) copying back.*?\), (\d+) draws/frame, dropped (\d+)'
$re = New-Object Text.RegularExpressions.Regex($pat, [Text.RegularExpressions.RegexOptions]::Compiled)
$fs = New-Object IO.FileStream($Log, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
$rd = New-Object IO.StreamReader($fs)
$rows = @()
while ($null -ne ($l = $rd.ReadLine())) {
    if ($l.IndexOf(' draws/frame') -lt 0) { continue }
    $m = $re.Match($l)
    if (-not $m.Success) { continue }
    $rows += [pscustomobject]@{
        fps  = [double]$m.Groups[1].Value
        ms   = [double]$m.Groups[2].Value
        prep = [double]$m.Groups[3].Value
        back = [double]$m.Groups[4].Value
        dr   = [int]$m.Groups[5].Value
        drop = [int]$m.Groups[6].Value
    }
}
$rd.Dispose(); $fs.Dispose()
function Med($a) { $s = @($a | Sort-Object); if (-not $s.Count) { return [double]::NaN }; $s[[int][Math]::Floor($s.Count / 2)] }
"fenetres totales {0}" -f $rows.Count
$w = @($rows | Where-Object { $_.dr -ge $MinDraws })
if (-not $w.Count) { "aucune fenetre >= $MinDraws draws"; return }
"monde : n {0} | fps {1:N1} | ms {2:N1} | prep {3:N1} | retour {4:N1} | draws {5:N0} | dropped {6:N0}" -f `
    $w.Count, (Med $w.fps), (Med $w.ms), (Med $w.prep), (Med $w.back), (Med $w.dr), (Med $w.drop)
"`npar tranche :"
foreach ($b in 1000, 2000, 3000, 4000, 5000, 6000, 8000, 10000) {
    $s = @($w | Where-Object { $_.dr -ge $b -and $_.dr -lt ($b + 1000) })
    if ($s.Count) { "{0,6}-{1,-6} n {2,3} | fps {3,5:N1} | ms {4,5:N1} | prep {5,5:N1} | draws {6,6:N0}" -f $b, ($b + 999), $s.Count, (Med $s.fps), (Med $s.ms), (Med $s.prep), (Med $s.dr) }
}
