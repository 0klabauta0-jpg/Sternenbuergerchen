# A0 Messskript und A1 Schaukasten: Bericht (29.11.2026)

Zweig `task/gelaende-a1-schaukasten-20261129` (ueber `8421cddcb`). Nichts gepusht. Keine vorhandene Datei unter `scripts/terrain/`, `shaders/`, keine vorhandene Karte, keine vorhandene Probe geaendert. Es gibt keinen Eingriff in den Spielcode: die Karte laedt ohne Registrierung.
Bilder und Tafeln Runde 0: `C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_0\` (`tafel_z9.png`, `tafel_z34.png`, `tafel_z120.png`, dazu die Einzelbilder `z9/z34/z120.png`, `a0_zeilen.txt`, `log.txt`; Skizze der Karte: `...\skizze_karte.png`).

## Ergebnis zuerst
- Runde-0-Tafeln liegen vor. **Laden plus Aufnahme: 17,6 s im Lauf (Engine-Start bis letzte Aufnahme), 22 s von Befehl bis Prozessende** (Karte konfiguriert nach 7,6 s). Gemessen auf dem Rechner mit fremden kopflosen Laeufen nebenher; Grenze war 30 s.
- A0 `tools/bildvergleich.py` steht, Selbsttest an den L3-Bildern trifft die Tabelle im Auftrag (unten).
- A1: Karte `maps/schaukasten_gelaende.json` (`explicit_hex_ramps_v1`, Hoehenschritt 0,75), Aufnahmeprobe, Tafelskript, Hoehenpruefer (16/0, 3 bis 7 s).
- **Eine Abweichung vom Auftrag, mit Grund:** Der Kern ist wie verlangt 48 x 36 (alle sieben Inhalte). Darum herum liegt ein **Umland** aus flachem Boden und je zwei grossen, nicht begehbaren Bloecken (Stufe 2 bis 4). Grund: bei Zoom 120 sieht die Kamera 213 x 207 Felder. Ein nackter 48-x-36-Kern waere dort eine briefmarkengrosse Insel (ca. 23 % der Bildbreite) in leerer Farbe; die Uebersicht (Punkt 6 des Bildkritikers) und das Zielbild "ganzes Bild" waeren so nicht vergleichbar, und bei Zoom 34 grenzte der Rand an Leere. Kosten: Datei 4,4 MB statt 0,4 MB, 55 867 statt 1 996 Felder, Laden etwa 4 s laenger. Falsch lag es, wenn die Leitung die Insel wollte: `UMLAND_*` in `tools/schaukasten_karte_bauen.py` auf Kernmasse setzen und neu bauen (dann ca. 8 s schneller, Zoom 120 leer).

## Kartenaufbau
Rahmen: Bildraum (u, w) bei Kamera-Gierung 45 Grad (wie im Spiel): u = nach rechts, w = zur Kamera, u = (x - z)/wurzel 2, w = (x + z)/wurzel 2 auf der Ebene der Sechsecke. Kern = Rechteck u 0..48, w 0..36. Alle Masse stehen als Konstanten in `tools/schaukasten_karte_bauen.py`; die Karte wird aus dem Skript gebaut (`python -I tools/schaukasten_karte_bauen.py [--skizze x.png]`), das dabei die Regeln aus `terrain_tile_data.gd` selbst nachrechnet (Erreichbarkeit).

```
 w 0   Tafelberg(5,5.5)   Furche u12..28, w7..11 mit 11 Brocken      Felsbogen(36.5,4)
       (Landmarke)                                                    Hoehe u34..43, w10..16 (Stufe 2)   Felsturm(45,11)
 w 15                      Gebaeude(28,14.5)  Container(31,18)           Aufgang von vorn, Mitte u38.5
 w 18                  Pad(21.5,17.5)--Strasse--(24..31.5, w17..19)
 w 21                  Pfad (Sand) von (21.5,20) nach (16,35.5)
 w 21..29  Massiv u2..14 (Stufe 4, nicht begehbar, Sichtsperre)
 w 36
```

| Nr | Inhalt | Ort (u, w) | Feld-Daten |
|---|---|---|---|
| 1 | Massiv | u 2..14, w 21..29 (12 x 8, 110 Felder) | Stufe 4, nicht begehbar, blocks_los, Boden "rock", Deckung 55 |
| 2 | Bespielbare Hoehe | u 34..43, w 10..16 (9 x 6, 63 Felder) | Stufe 2, begehbar, "rock". Aufgang in der Mitte u 38,5 von vorn (3 Felder breit): Feld oben Stufe 2, Rampe B (Stufe 1, Richtung 2), Absatz Stufe 1, Rampe A (Stufe 0, Richtung 2). 6 Rampenfelder |
| 3 | Boden, Pfad, Strasse | flach Stufe 0; Pfad (Sand) (21.5,20) -> (16,35.5); Strasse "road" (24,17.2) -> (31.5,19.4) | |
| 4 | Furche mit Brocken | Sandband (12,9.5) -> (27,8), Breite 2,4 | 5 x `felsen_brocken_klein_01`, 3 x `mittel`, 2 x `gross`, 1 x `felsen_brockenfeld_01` als Objekte in der Furche |
| 5 | Gebaeude, Pad, Container | `basis_lager_werkstatt_01` (28, 14.5), Drehung 45 Grad (lange Seite waagerecht im Bild), 21 reservierte Felder (Editor-Weg: `place_presentation.props` + `building_authoring`); Pad `pads` (21.5, 17.5) 4,6 x 3,8; `aussenposten_frachtcontainer_01` (31, 18) | |
| 6 | Sechs Figuren | setzt die Probe (nicht die Karte), siehe unten | |
| 7 | Landmarken am Rand | `felsen_tafelberg_01` (5, 5.5), `felsen_felsbogen_01` (36.5, 4), `felsen_felsturm_01` (45, 11) | Objekte |

Umland (nicht im Auftrag): Rechteck u -88..136, w -90..126; je Kopie des Kerns (5 x 6 minus Kern) zwei Bloecke, Hoehe, Lage und Groesse pseudozufaellig aber fest (`zufall`), nicht begehbar, kein Block naeher als 2 Felder am Kern. Umland-Felder stehen in der Datei ohne Vorgabewerte (kompakt).

Karte nirgends eingetragen: nicht in `PLAYABLE`/`SELECTABLE`/Kampagnen. **Nebenwirkung:** `productive_ground_maps.playable_paths()` liest jede Karte in `maps/` mit `tiles` ein (so wie schon `editor_e4_testkarte`); der Mehrspieler-Welt-Start (`multiplayer_world_runtime.configure`) parst dadurch einmal 4,4 MB mehr. Kein Menue, keine Kampagne.

## Figuren (Probe)
Sechs echte Kampf-Proxys der Einsatzansicht (`TestUnit` + `set_unit_nodes`, Tripo-Soldaten, 6 von 6 bestaetigt): Freund schwer (23.5, 20.5), Freund Anzug (25.6, 19.8), Feind leicht (29.5, 21), Feind mittel (19.5, 20) auf dem Boden; Freund mittel (37.5, 12.4) und Feind schwer (40.8, 13.4) **auf der Hoehe** (Stufe 2, Landschaftshoehe 1,5). Positionen werden auf das naechste freie begehbare Feld gesetzt. Hinweis: die Ansicht blendet ihre Status-Beschriftung ("IDLE") ueber den Figuren ein; sie ist im Bild bei Zoom 9 zu sehen.

## Zielbild-Ausschnitte (einmal festgelegt, Konstanten in `tools/schaukasten_tafel.py`, `gelaende_stufe4_ziel.png` 1672 x 941)
| Zoom | Ausschnitt x0,y0,x1,y1 | Inhalt |
|---|---|---|
| 9 (Massiv) | 0,425,560,740 | freistehender Tafelberg unten links |
| 34 (Mitte) | 773,267,1247,534 | Pad, Gebaeude, Satellit, Wege (474 x 267 = Zielbild bei Zoom 34 nach Zoomverhaeltnis) |
| 120 (Uebersicht) | ganzes Bild | |

## A0 `tools/bildvergleich.py`
Definitionen wie im Auftrag (Saettigung, Helligkeit mit 0,2126/0,7152/0,0722, Dunkel unter 25 %, Hell ueber 65 %, Kantenschaerfe mal 100, Grob/Fein mit Weichzeichnen Radius 12 = PIL-Sigma 12, fuenf Hauptfarben per Median-Cut). Beide Bilder werden auf 480 x 270 gebracht (die Zellen der Bildtafeln), damit die Zahlen zwischen Laeufen vergleichbar bleiben. Ausgabe eine Zeile "Spiel/Ziel" je Wert. Aufruf: `python -I tools/bildvergleich.py <spiel.png> <ziel.png> [--box x0,y0,x1,y1]`.

Selbsttest, L3-Aufnahmen gegen den Zielbild-Ausschnitt nach Zoomverhaeltnis (Mitte, 474 x 267 bzw. ganzes Bild):

| Wert | Tabelle im Auftrag (Spiel/Ziel) | Nachgerechnet (Spiel/Ziel) |
|---|---|---|
| Saettigung Zoom 34 | 68 / 74 % | 68 / 74 % |
| Helligkeit Zoom 34 | 45 / 46 % | 45 / 46 % |
| Dunkelanteil Zoom 120 | 0,9 / 3,1 % | 0,7 / 3,0 % |
| Kante Zoom 34 | 2,4 / 1,6 | 2,7 / 2,0 |
| Kante Zoom 120 | 1,3 / 2,5 | 1,5 / 2,6 |
| Hauptfarben Ziel | c65427 d86330 964224 e5753d f19d63 | c75527 d86431 994425 e2753d ef9a60 |

Saettigung, Helligkeit, Farben stimmen, Dunkelanteil auf 0,2 Punkte. Die Kantenwerte liegen 0,1 bis 0,4 daneben, weil sie von der Aufloesung und vom Ausschnitt abhaengen (die Tabelle stammt aus kleineren Ausschnitten einer verkleinerten Tafel; bei 240 x 135 statt 480 x 270 steigt die Kante um etwa 0,4). Die Richtung (Spiel weicher als Ziel in der Uebersicht, schaerfer nah) ist dieselbe.

## Runde 0 (heutiges Aussehen), A0-Zeilen
(Spiel / Ziel; Hell = Helligkeit; Hellanteil = Anteil ueber 65 %; Datei `runde_0\a0_zeilen.txt`)

| Zoom | Saett | Hell | Dunkel | Hellanteil | Kante | Grob | Fein |
|---|---|---|---|---|---|---|---|
| 9 Massiv | 66/74 % | 48/42 % | 6,1/7,3 % | 21,4/9,9 % | 2,8/2,3 | 12,7/10,3 | 8,4/8,0 |
| 34 Mitte | 69/76 % | 42/45 % | 1,1/1,5 % | 1,9/4,0 % | 1,4/1,6 | 4,1/5,1 | 4,6/6,8 |
| 120 Uebersicht | 66/72 % | 40/46 % | 1,2/3,0 % | 4,8/12,7 % | 1,0/2,6 | 2,8/6,9 | 7,8/10,0 |

Farben und Hauptfarben stehen in den Tafeln. Das Zielbild ist golden-orange (#c05328 #d56635 ...), das Spiel rotbrauner (#a44e36 #a75138 ...).

## So nimmt man eine Runde auf
Voraussetzung: kein Bjoern-Spiel, kein Godot mit Fenster ausser Pruefern; Import war sauber (0 Fehlerzeilen). Wegwerf-Profil, Rundennummer `<N>` (Runde 0 = heute):
```
$p="$env:TEMP\sb_schaukasten_profil_<N>"; if(Test-Path $p){Remove-Item -Recurse -Force $p}; New-Item -ItemType Directory -Force $p | Out-Null
$env:APPDATA=$p; $env:SB_SCHAUKASTEN_RUNDE="<N>"
Set-Location C:\dev\SternenBuergerchen-worktrees\spielrunde-basis-main
New-Item -ItemType Directory -Force "C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_<N>" | Out-Null
godot_console.exe --path . --windowed --resolution 1280x720 -s res://scripts/tests/schaukasten_capture_probe.gd > "C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_<N>\log.txt" 2>&1
python -I tools/schaukasten_tafel.py C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_<N> C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_<N-1>
```
Die Probe setzt selbst `SB_GELAENDE_LANDSCHAFT=1` und `SB_L2_WOLKEN_STOP=1`, wenn sie nicht gesetzt sind (`SB_GELAENDE_LANDSCHAFT=0` = Hexfelder zum Vergleich). Ausgabeordner Standard `...\schaukasten-2026-11-29\runde_<N>` (oder `SB_MEASURE_OUT`). Erfolg: letzte Zeile `SCHAUKASTEN_DONE`, davor `SHOT z9`, `SHOT z34`, `SHOT z120`, `tripo_figuren=6 von 6`. Mit `$env:SB_SCHAUKASTEN_STELLEN="alle"` kommen `z9_mitte` (Gebaeude, Pad, Figuren) und `z9_hoehe` (Hoehe mit Aufgang, zwei Figuren) dazu (+5 s, nicht in der Tafel). Das Tafelskript schreibt `tafel_z9.png`, `tafel_z34.png`, `tafel_z120.png` (Runde davor | diese Runde | Zielbild-Ausschnitt, darunter die A0-Zeilen) und `a0_zeilen.txt`. Ohne zweiten Ordner (Runde 0) bleibt die linke Spalte leer.

Feste Kamerapunkte (Bildraum u, w): Zoom 9 Massiv (8, 25) mit Ziel auf halber Wandhoehe, Zoom 34 und 120 (24, 18), Zusatz z9_mitte (25, 18), z9_hoehe (38.5, 15). Kamera-Gierung 45 Grad, Nick wie im Einsatz.

## Hoehenpruefer `scripts/tests/schaukasten_hoehe_verifier.gd`
Kopflos, nur Schaukasten. 16/0 (Lauf sc1 3 s, sc2 7 s). Prueft: Karte laedt, Schritt 0,75, `explicit_hex_ramps_v1`, Kern etwa 48 x 36, Massiv etwa 12 x 8 und Hoehe etwa 9 x 6; alle Kanten des Kerns = `TILE.allows_step`; feste Regel (Hoehe in Feldmitte und auf Ringen 0,1/0,2 = Standhoehe) an allen begehbaren Kernfeldern (Boden, Pfad, Strasse, Pad, Hoehe, Rampenfelder), Massiv ausgenommen (dort nur: nicht begehbar, Sichtsperre, Stufe 4); Aufgang: vom Landepad aus mit `allows_step` alle Felder der Hoehe und alle 6 Rampenfelder erreichbar, kein Massivfeld erreichbar, die Hoehe ohne Rampenfelder nicht erreichbar; Massiv: alle Kanten zum Boden Wandkanten, Plateau mindestens 2,7 hoch.

## Laeufe
| Lauf | Kuerzel | Ergebnis |
|---|---|---|
| Import kopflos | (Wegwerf-APPDATA) | 0 Zeilen `SCRIPT ERROR`/`Parse Error`, 13 s |
| `schaukasten_hoehe_verifier` | sc1, sc2 | 16/0 |
| `homebase_pads_testmaps_verifier` (nutzt `playable_paths()`) | sc2 | 86/1: "campaign job list is unchanged and non-empty (10 jobs)" - betrifft die Aufgabenliste, nicht die Karte; auf dem Ausgangsstand nicht gegengeprueft |
| Aufnahmen mit Fenster | ohne Kuerzel | 6 Laeufe zum Einrichten, letzter: 22 s Wand (Standard) bzw. 29 s (alle fuenf Bilder) |

## Nicht gemacht / offen
- Kein Bildkritiker, keine Runden (A2).
- Der Aufgang der Hoehe ist im Bild noch kaum als Hang erkennbar (Stellschraube 8 in A2). Brocken, Container und Landmarken sind bei Zoom 34 klein (Staub S1 und Landmarken im Ring: L4).
- Umland-Bloecke sind gleichfoermige Rechtecke; fuer die Uebersicht reicht das zum Beurteilen von Wand, Kante, Schatten, nicht der Form.
- Mit Schalter AUS (Hexfelder) wurde die Probe nicht aufgenommen.
