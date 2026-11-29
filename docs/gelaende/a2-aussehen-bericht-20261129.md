# A2 Aussehen in Runden: Schlussbericht (29.11.2026)

Zweig `task/gelaende-a2-aussehen-20261129` (Baum `spielrunde-basis-main`), Commits je Runde (`A2 Runde N: ...`), nicht gepusht.
Tafeln, Rundentabelle mit Kritikerpunkten: `C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\` (`runde_0` ... `runde_8`, `schluss\`, `protokoll.md`).
Alles wirkt NUR mit dem Schalter „Gelaende: Landschaft" (Hoehenfeld, Landschaftsmaterial, `apply_landscape_light`, `apply_landscape_environment`). Schalter aus = Bild wie vorher.

## Ergebnis zuerst
- Acht Runden mit unabhaengigem Kritiker; Summe von 6 (Runde 0) auf 9 bis 10 (Runden 1 bis 7). Das Ziel 14/18 ist nicht erreicht; der Auftrag endet nach acht Runden.
- Messwerte (A0) jetzt nah am Ziel: Saettigung und Hauptfarben treffen (z34 76/76 %, Farben `#dc5c2c #e36932` gegen `#cb5627 #e36d34`), Kantenschaerfe Uebersicht 2,6/2,6, Hellanteil Uebersicht 12,2/12,7. Helligkeit Runde 8: Groesse 14 46/42, Zoom 34 46/45, Zoom 120 47/46 (Spiel/Ziel).
- Schlusstafeln `schluss\tafel_z9/z34/z120.png`: linke Spalte = Runde 0 (Beschriftung des Tafelskripts lautet weiter "Runde davor"; bei z9 ist Runde 0 noch der Zoom-9-Ausschnitt), Mitte = Runde 8, rechts Zielbild.
- **Wichtigster Fund: Sonnenschatten fehlten im ganzen Spiel** (auch Schalter aus, Hexmodus): `apply_light` setzt `SHADOW_ORTHOGONAL`; damit zeichnet Godot 4.6 bei der orthogonalen Kamera keinen Schatten (Gegenprobe: Pruefklotz, eigene Sonne; D3D12 und Vulkan gleich). Mit Landschaft jetzt `PARALLEL_4_SPLITS`. Der Hexmodus ist NICHT angefasst - eigener Punkt (`shadow_distance_steps_verifier` prueft dort ausdruecklich ORTHOGONAL).

## Was geaendert wurde (Stellschrauben)
| Nr | Was | Wo / Konstanten |
|---|---|---|
| 1 Wand/Form | Massiv (nicht begehbar, Sichtsperre, kein Objekt, ab Stufe 2) 2,2-fach hoch GEZEICHNET (Wege/Sicht/Figuren unveraendert); Oberkante aus staerker geglaettetem Stufenbild (5 Punkte, 0,55 Felder: keine Sechseck-Zacken) plus grosser runder Versatz und Zellen-Bloecke; drei Absaetze in der Wand | `landscape_height_field.gd`: `MASSIF_SCALE 2,2`, `MASSIF_BLUR`, `MASSIF_WARP 0,35`, `BREAK_*`, `NOTCH_*`, `LEDGES 3`, `LEDGE_SHARE`, `MASSIF_WALL_MAX 0,50`, `REGION_MARGIN 1,8` |
| 2 Schatten/Licht | 4 Teilungen statt ORTHOGONAL, Sonne 35 Grad hoch, Gierung -10 (vorn links: Vorderseite hell, rechte Seite im Schatten, Schatten nach rechts), Deckkraft 0,96, Weichzeichnung 0,8, Versaetze 0,10/1,2 (gegen Akne), Umgebungslicht 0,15, Sonne 1,18; Schattenseite der Wand im Shader erdiger | `frontier_art_profile.gd`: `L2_SUN_PITCH_DEGREES 35`, `L2_SUN_YAW_DEGREES -10`, `A2_*`; Shader `a2_shade_side`, `landscape_wall_bounce` |
| 3 Schuttfuss | Die aeusseren zwei Massivringe sind Halde (gesperrt, ohne feste Regel; Bjoern 10:54): echter schraeger Hang auf 15 %/35 % der Hoehe, im Bild "Fels" weich; eigene helle Schuttfarbe, Rinnen, Steinchen; Brocken auf der Halde und am Auslauf; Schuttfuss-Bild je Feld ins Netz (`CUSTOM0.w`, Netz RGBA) | `HALDE_SHARE`, `APRON_RINGS`, `_fill_halde`, `_fill_apron`; `cliff_foot_rubble.gd` `landscape_halde_points`; Shader `a2_apron_*` |
| 4 Hochflaeche | Goldbraunes Gestein statt Cremeweiss, Farbe nach Hoehe; Schollen als Geometrie (Plattenversatz 0,13 mit gerundeter Fuge), rau-fleckig mit Staub und Steinchen (Rissnetz der Runden 2-6 wieder entfernt) | `PLATE_*`; Shader `a2_plateau_*` |
| 5/6 Ebene, Farbton | Bodenart-Flecken im Landschaftsmodus durch einheitlichen rost-/goldorangen Ton ersetzt (nicht Strasse/Pfad/Wand/Hochflaeche), Duenenwellen ~5 Einheiten, Rippel, Steinchen; Wand: Sandstein-Baender nach Welthoehe (6 Farben, braeunlich-orange, ungleich dick, dunkle Fugen, heller Kappenwulst), Kacheltextur auf der Wand fast aus | Shader `a2_ground_*`, `a2_wall_calm`, `a2_band_color`; Profil `A2_GROUND_UNIFY`, `A2_WALL_CALM`, `A2_BAND_STRENGTH`, `A2_WALL_TEXTURE_MIX` |
| 7 Wege | **offen** (Pfad/Furche wirken graubraun gegen das neue Orange; Sandkachel hat noch die alte Farbe) | - |
| 8 bespielbare Hoehe | nicht eigens bearbeitet; unterste Wandbaender hell, damit niedrige Waende nicht dunkelrot wirken | - |

Zum Abschalten einzelner Teile: Profilkonstanten auf 0 (`A2_APRON_STRENGTH`, `A2_PLATEAU_STRENGTH`, `A2_WALL_CALM`, `A2_SHADE_SIDE`, `A2_GROUND_UNIFY`), `MASSIF_SCALE = 1`, `HALDE_SHARE = []`.

## Schaukasten (nur Szene)
- Massiv 14 x 11 statt 12 x 8 (aeussere zwei Ringe = Halde); Umland als wenige grosse, zusammenhaengende Plateaus mit Schluchten statt Bloecken in Reihen (`tools/schaukasten_karte_bauen.py`).
- Aufnahme "z9" ist ab Runde 4 der ganze Berg bei Kameragroesse 14 (Ziel 8, 21,2), Dateiname bleibt `z9`; Tafelueberschrift nennt es. Werte z9 ab Runde 4 nicht direkt mit Runde 0-3 vergleichbar.
- `schaukasten_hoehe_verifier`: Massiv 160-195 Felder; Plateauhoehe nur auf Kernfeldern ohne Haldennachbarn (erster Kernring = gebrochene Kante).
- Aufnahmeprobe: Zeilen `LICHT`/`KAMERA`/`INFO schuttfuss`; `SB_SCHAUKASTEN_SCHATTENTEST=1` macht die Gegenprobe Schatten an/aus und den Pruefklotz.

## Was das fuer die Satelliten-Karte (A3/A4) bedeutet
1. **Massiv-Hoehe x2,2** wird automatisch gezeichnet fuer jedes nicht begehbare, sichtsperrende Feld ohne Objekt ab Stufe 2 - auch fuer einzelne Felsfelder; die werden zu kleinen Kegeln. Massive muessen als zusammenhaengende Flaechen gesetzt werden.
2. **Schuttring als gesperrte Felder:** die aeusseren zwei Ringe jedes Massivs sind Halde. Ein Massiv braucht darum **mindestens 6 Felder Breite** (2 + 2 Ringe Halde + Kern), sonst bleibt nur Halde.
3. **Uebersichtsnetz (ab Zoom ~84) hat die Glaettung/den Versatz der Kante nicht** - dort bleiben die Umrisse sechseckig gezackt. Noetig: `overview_sample` mit derselben Glaettung (eigenes Paket).
4. **Ladezeit:** Ladestueck-Rand 1,8 statt 0,8 Felder (gegen Naehte bei Versatz/Glaettung) - Schaukasten laden + Aufnahme 31 bis 34 s statt ~27 s (A1-Grenze 30 s). Auf der Satelliten-Karte Nachladen messen.
5. **Bodenarten:** der einheitliche Orange-Ton nimmt Lehm/Geroell die Farbunterscheidung; Vorschlag: Bodenart ueber Feinmuster/Steinchen.
6. **Schatten im Hexmodus** fehlen weiterhin (siehe oben) - eigener Punkt.

## Offen
- Wege (Stellschraube 7), bespielbare Hoehe (8) nicht bearbeitet.
- Pruefer auf dem Endstand: a2p10 `schaukasten_hoehe_verifier` 16/0, `landscape_height_verifier` 22/0; kopfloser Import 0 Fehlerzeilen. Kuerzel a2p1 bis a2p10 verbraucht.
- Uebersicht ohne Kantenglaettung; Bild 1-4 Punkte zu hell; Schatten am Boden etwa 0,55 x Licht (Tonumsetzung begrenzt, Umgebungslicht aenderte fast nichts).
- Brocken wirken weissgrau (Material des Geroells).
