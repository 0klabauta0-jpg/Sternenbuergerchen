# Zaehlt feste Stilwerte in scripts/ui und scripts/meta (Paket O0 Oberflaeche).
# Nur git grep, liest nichts ausserhalb von Git. Aufruf im Repo-Baum:
#   powershell -NoProfile -File tools/ui_stil_zaehler.ps1 [-Rev <commit>]
# Ohne -Rev wird HEAD gezaehlt (eingecheckter Stand, nicht die Arbeitskopie).
param(
	[string]$Rev = "HEAD"
)

$ErrorActionPreference = "Stop"
$pfade = @("scripts/ui", "scripts/meta")
$ausnahmen = @("scripts/ui/ui_tokens.gd", "scripts/ui/tactical_ui_theme.gd", "scripts/ui/smart_mobile_theme.gd", "scripts/ui/base_management_skin.gd")

$muster = [ordered]@{
	Farben   = 'Color\("[^"]+"\)'
	Groessen = 'font_size"?, *[1-9][0-9]*'
	Stilbox  = 'StyleBoxFlat\.new'
	Radien   = 'corner_radius[a-z_]* *[=(] *[0-9]+|set_corner_radius_all\( *[0-9]+'
}

function Get-Treffer([string]$pattern) {
	# Ausgabe von git grep -o mit Rev: "<rev>:<datei>:<treffer>"
	# Muster ueber Datei (-f): Windows PowerShell 5.1 verschluckt Anfuehrungszeichen in Argumenten.
	$musterDatei = [IO.Path]::GetTempFileName()
	[IO.File]::WriteAllText($musterDatei, $pattern + "`n", (New-Object Text.UTF8Encoding($false)))
	$zeilen = & git grep -o -E -f $musterDatei $Rev -- @pfade 2>$null
	Remove-Item $musterDatei
	$liste = @()
	foreach ($z in $zeilen) {
		$rest = $z.Substring($Rev.Length + 1)
		$i = $rest.IndexOf(":")
		$liste += [pscustomobject]@{ Datei = $rest.Substring(0, $i); Wert = $rest.Substring($i + 1) }
	}
	return $liste
}

$treffer = @{}
foreach ($name in $muster.Keys) { $treffer[$name] = @(Get-Treffer $muster[$name]) }

$dateien = $treffer.Values | ForEach-Object { $_ } | ForEach-Object { $_.Datei } | Sort-Object -Unique
$tabelle = foreach ($d in $dateien) {
	$zeile = [ordered]@{ Datei = $d }
	foreach ($name in $muster.Keys) { $zeile[$name] = @($treffer[$name] | Where-Object { $_.Datei -eq $d }).Count }
	$zeile["Ausnahme"] = if ($ausnahmen -contains $d) { "ja" } else { "" }
	[pscustomobject]$zeile
}
$tabelle | Sort-Object @{ Expression = { $_.Farben + $_.Groessen + $_.Stilbox + $_.Radien }; Descending = $true } |
	Format-Table -AutoSize | Out-String -Width 200 | Write-Output

$ohne = { param($l) @($l | Where-Object { $ausnahmen -notcontains $_.Datei }) }
$f = & $ohne $treffer["Farben"]
$g = & $ohne $treffer["Groessen"]
$s = & $ohne $treffer["Stilbox"]
$r = & $ohne $treffer["Radien"]
$fVerschieden = @($f | ForEach-Object { $_.Wert.ToLower() } | Sort-Object -Unique).Count
$gWerte = @($g | ForEach-Object { [int]([regex]::Match($_.Wert, '[0-9]+$').Value) })
$gVerschieden = @($gWerte | Sort-Object -Unique).Count
$gKlein = @($gWerte | Where-Object { $_ -lt 14 }).Count
$tween = @(& git grep -o 'create_tween' $Rev -- @pfade 2>$null).Count

Write-Output ("SUMME (ohne Ausnahmen) {0}: Farben {1} Stellen / {2} verschieden; Schriftgroessen {3} Stellen / {4} Groessen / {5} unter 14; StyleBoxFlat.new {6}; Radien {7}; create_tween {8}" -f `
	$Rev, $f.Count, $fVerschieden, $g.Count, $gVerschieden, $gKlein, $s.Count, $r.Count, $tween)
