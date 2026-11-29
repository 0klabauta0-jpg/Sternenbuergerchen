# Dach von Home-Pod und Lager & Werkstatt nachgebessert (29.11.2026)

Zweig `task/gelaende-dach-20261129` (von origin/main d0cfc59d0), Baum `spielrunde-tanker-20261121`. Bearbeiter Dach (Sonnet).
Anlass: Björn 29.11., Bildmarkierung: „Das Dach scheint mir irgendwie komisch von dem Gebäude, wo ich den Kreis drum gemacht habe." (Home-Pod auf der Satelliten-Karte).

## Ergebnis kurz
- Das Dach beider geschlossenen Fassungen ist neu gebaut: Umriss aus der Wandkrone (folgt den Rundungen/Abschrägungen), Rand/Brüstung in Wandfarbe mit orangem Streifen, Dachfläche dunkel grau-beige mit Paneelfugen und Nieten, kleine Aufbauten. Kein aufgelegter Deckel mehr, nichts steht über den Eingang hinaus.
- Der Knoten heißt weiter `Dach` (Ausblenden bei eigener Figur geht, `gebaeude_dach_verifier` 19/0). Staub greift (beide Dachmaterialien haben eine Albedo-Textur; `frontier_model_dust_verifier` 46/0, im Spiel-Bild sichtbar als Fleckenschleier auf der Dachfläche).
- Dreiecke im Knoten `Dach`: Pod 201, Lager 271 (Vorgabe ≤ ~800).
- Originale `*_01.glb` (Heimatbasis) unverändert. Nur die beiden `_geschlossen.glb` ersetzt.

## Was vorher falsch war (Befund)
Altes Dach = ein flaches Rechteck (36 Dreiecke), größer als die Wandkrone (Pod: etwa 0,05 Rohmaß = 17 cm Überstand je Seite, über den Eingangsvorbau hinaus), Textur nur eine helle Wandfarbe (im Spiel durch den Staub rosa-weiß fleckig), zwei Würfel als „Lüfter". Beim Pod stand der Tank des Originals halb über der Dachkante; Innenteile (`tripo_part_131/217/220`, bis 0,09 über der Krone) ragten an die Dachfläche.

## Wie das Dach gebaut ist
Skript `tools/gebaeude_dach_neu_blender.py` (Blender kopflos, getestet mit 5.1; gleicher Weg wie N3: vorhandene GLB importieren, `Dach` ersetzen, GLB exportieren; läuft auch auf der eigenen Ausgabe, ohne etwas zu verdoppeln):

    blender -b --factory-startup -P tools/gebaeude_dach_neu_blender.py -- <pod|lager> <Eingabe.glb> <Ausgabe.glb> [bericht.json]

Eingabe war der N3-Stand (`git show d0cfc59d0:art/tripo_models_20261124/basis_*_01_geschlossen.glb`).

| | Pod | Lager & Werkstatt |
|---|---|---|
| Umriss | Hülle der Oberkante der Außenwand (`tripo_part_2`, Rohpunkte über 0,205), 11 Punkte, Rundungen bleiben | Strahlabtastung der Wandkrone (Raster 5 cm, Höhe 2,7 ± 0,2), Ausreißer (Rohre, Türsturz) über den Median der Seitenmitten abgeschnitten, Hülle, 11 Punkte, abgeschrägte Ecken bleiben |
| Überstand | 0,004 Rohmaß = 1,4 cm Welt (×3,4; Satellit ×3,872: 1,5 cm) | 0,02 Rohmaß; gemessen links 0,05, rechts 0,025, vorn 0, hinten 0,075 Rohmaß = 0,8 bis 2,8 cm Welt (×0,32 bis ×0,375) |
| Brüstung | 2,4 cm Rohhöhe, 1,2 cm dick, Außenfläche mit orangem Streifen | 0,30 hoch, 0,16 dick |
| Dachfläche | Platte 0,006 über der Krone, Plattenmaß 0,157 | Platte 0,06 über der Krone, Plattenmaß 1,25 |
| Aufbauten im `Dach` | Klimakasten (Lamellen), Lüfter; Antenne und Tank bleiben die des Originals | Klimakasten, zwei Lüfter, Antennenmast mit rotem Licht |
| Vorbau | eigenes niedrigeres Vordach (Oberkante des Vorbaus 0,22, Brüstung 1,4 cm) in Form des Vorbaus, endet an der Hauswand, nichts über die Stufen | keiner (keine Anbauten; Rampe und Tür bleiben offen) |
| Innenteile gekürzt | `tripo_part_131/217/220`: 40/40/38 Flächen über der Dachunterseite entfernt | großes Netz: 2556 Flächen über der Dachunterseite im Innenbereich (Wandring 0,8 ausgenommen) entfernt |
| Tank | um 0,035 nach innen und 0,004 abgesenkt (steht auf der Dachfläche statt über der Kante) | – |

Texturen (im Skript gezeichnet, in die GLB eingebettet, UV wie vorher): Material `dach_deck` = eine kachelnde Dachplatte 128 × 128 (dunkles Grau-Beige 120/114/99, Fugen, helle Kante, Nieten, leichte Maserung; UV in Welt-Platten); Material `dach_teile` = kleiner Atlas 256 × 256 (Brüstungsstreifen, Wandfarbe, Stahl, Lamellen, Lüfterkappe, Türkis, Rot). Farben aus dem Texturatlas der Modelle abgenommen: Wand ≈ 150/146/130, Orange ≈ 165/98/36.

## Prüfung
- Kopfloser Import (Wegwerf-APPDATA): 0 Zeilen `SCRIPT ERROR`/`Parse Error` (vorher-Stand und neuer Stand).
- Prüflauf da1 und da2 (da2 = Endstand): `gebaeude_dach_verifier` 19/0, `gebaeude_innenraum_verifier` 202/0, `frontier_model_dust_verifier` 46/0, `outpost_structure_models_verifier` 105/0, `n3_einsatzkarten_modelle_verifier` 45/0. Endlauf da2 18:04 bis 18:06.
- Kontrolle der Kante (`tools/gebaeude_dach_pruefen_blender.py`, Strahlen von oben): Lager: äußerste Wandkrone x −3,68 bis 3,66, y −6,38 bis 7,66; Dachumriss x −3,73 bis 3,69, y −6,38 bis 7,73. Außerhalb des Umrisses nur der Türrahmen vorn (z. B. x 2,2 bis 2,5, y −6,6) und kleine Rohre; das ist Gebäudeteil, kein Dach.

## Bilder (`C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\dach\`)
Satelliten-Karte (Probe `n3_einsatzkarten_capture_probe`, Fenster, Wegwerf-Profil), vorher = Stand d0cfc59d0 mit altem Dach, nachher = neu:
- `vorher_pod_z9.png` / `nachher_pod_z9.png`, `vorher_lager_z9.png` / `nachher_lager_z9.png` (Zoom 9)
- `vorher_sicht_z34.png` / `nachher_sicht_z34.png` (Zoom 34, Pod und Lager im Bild)
- `vorher_pod_z5.png` / `nachher_pod_z5.png`, `vorher_lager_z5.png` / `nachher_lager_z5.png` (Zoom 5, Nahaufnahme im Spiel)
- Blender-Nahansicht je Gebäude von schräg oben (`_iso`) und tiefer (`_low`): `nahansicht_pod_vorher_iso.png` / `_nachher_iso.png`, `nahansicht_lager_vorher_iso.png` / `_nachher_iso.png`

## Offen / Hinweise
- Die Dachfarbe wirkt im Spiel durch den Staub (Oberseiten bis etwa 55 % Staubfarbe) heller und rötlicher als die Textur; Fugen bleiben sichtbar. Wenn dunkler gewünscht: Wert `DECK` im Skript ändern und neu erzeugen (zwei Befehle).
- Pod: Die zwei Geräteboxen und der Tankkasten an der Rückwand sind geschlossene Teile des Originals (eigene Oberseite) und haben deshalb kein eigenes Dach; nur der Eingangsvorbau bekam eines.
- Lager: Der Antennenmast ist 2,4 Rohmaß hoch (etwa 0,9 m Welt); falls zu hoch, `h` im Eintrag `mast` ändern.
- Das Skript hat `Material.use_nodes` (in Blender 6.0 entfernt) – Warnung beim Lauf, noch kein Fehler.
- Eine Aufnahme der Dächer bei Zoom 34 mit eigener Figur drin (Dach aus) wurde nicht neu gemacht; `gebaeude_dach_verifier` deckt das Ein/Aus ab.
