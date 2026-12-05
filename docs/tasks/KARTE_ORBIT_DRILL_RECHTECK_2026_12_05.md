# KARTE_ORBIT_DRILL_RECHTECK_2026_12_05

Zweig `claude/karte-orbit-drill-rechteck-d7381d`. Teil der Kartenumstellung auf Offset-Rechtecke (Dirigent, 05.12.2026).
Muster: `scripts/tools/reshape_homebase_offset_rows.py` (Heimatbasis, `origin/main` f0dbc0d93).

## Ziel / Problem

`maps/distress_orbit.json` und `maps/fireteam_command_drill_24x24.json` sind axiale Parallelogramme
(jede Zeile r hat q = 0..23). Im Iso-Bild läuft der Kartenrand dadurch entlang der 60°-Achse, nicht parallel zu den
Gebäudekanten. Zielform (vom Nutzer bestätigt): Offset-Rechteck (odd-r), q-Start je Zeile um ⌊r/2⌋ versetzt.

## Bestand (gelesen 05.12.2026)

| | distress_orbit | fireteam_command_drill_24x24 |
|---|---|---|
| Herkunft | `build_campaign_chapter_one.py` (Block „Orbit scene data“) | `generate_fireteam_command_drill_24x24.gd` + späterer Hex-Umzug (affc40ebc) |
| Felder | 576, alle `ground_flat`/`ground`, flach | 576, Boden, 106 Straße, Sand/Erde, 12 Container, 8 Felsen, 8 Büsche |
| Marker (axial) | spawn_alpha (3,12), spawn_bravo/cutlass_contact (20,12), objective_point/buccaneer_contact (15,12) | spawn_alpha (4,19), spawn_bravo (6,20), spawn_enemy_drill (17,8), objective_point (14,11), move_lane (8,16), defend_area (11,14), contact_line (13,12), flank_north (10,10), flank_south (13,18) |
| Patrouillen | keine | 4 Routen, Punkte zwischen (14,9) und (21,11) |
| Nutzung | `TEST_ONLY`; Orbit-Begegnung läuft über `campaign_space_encounter.gd`, die Felder sind Platzhalter | `TEST_ONLY`; Übungs- und Mehrspieler-Prüfer |

Marker und Patrouillenpunkte liegen in Weltpixeln exakt auf Feldmitten (Rückrechnung ergibt ganze axiale Werte).

## Umrechnung statt Neugenerierung

- Rechteck: `col_min = middle_row_col_min(0, 0, 24) = 6`, Zeile r behält `offset_q_range(r, 6, 24)`.
  Die mittlere Zeile r = 12 behält q 0..23; je Karte fallen 72 Felder weg und 72 kommen hinzu.
- Zulässige `col_min` für alle Marker/Routen: Orbit 3..9, Drill 3..13. 6 liegt in beiden Bereichen in der Mitte.
- **Im abgeschnittenen Dreieck liegt bei beiden Karten nur leerer Boden** (`ground_flat`, `ground`, ohne Objekt, ohne
  Deckung). Kein Marker, keine Route, keine Straße, kein Objekt muss verlegt werden.
- Neue Randfelder: dieselbe Grundfläche wie `_apply_base_ground` des Drill-Generators bzw. der Orbit-Block
  (`ground_flat`, begehbar, Höhe 0). Beim Orbit ist das der ganze Inhalt; beim Drill liegen Straßen, Deckung und Ziele
  in der Kartenmitte und reichen nicht in die neuen Dreiecke. Keine Naht, weil auch die alten Randfelder leerer Boden sind.
- Umrechnung ist einfacher als Neugenerierung: Der Drill-Generator ist veraltet (legt `square8` an, die Datei wurde
  später auf `hex_axial_v1` umgezogen); ein Neulauf würde die heutige Karte nicht wiederherstellen. Die Umrechnung mit
  `reshape_rows` erhält alle bestehenden Felder bytegleich.
- Phase 2: kleines Werkzeug `scripts/tools/reshape_orbit_drill_offset_rows.py`, importiert `reshape_rows`,
  `offset_q_range`, `middle_row_col_min`, `mark_offset_layout` aus dem Heimatbasis-Konverter (keine Kopie).
- `build_campaign_chapter_one.py` (nur Orbit-Block): Felder gleich als versetzte Zeilen anlegen, damit ein Neulauf die
  Rechteckform erzeugt.
- `generate_fireteam_command_drill_24x24.gd`: Felder als versetzte Zeilen in `hex_axial_v1` über
  `TerrainMapData.load_from_dictionary` anlegen, damit ein Neulauf dieselbe Form liefert. Falls das den Rahmen sprengt:
  Generator ausdrücklich als „nicht erneut ausführen, Karte über Konverter gepflegt“ kennzeichnen und melden.

## Umfang und Nicht-Ziele

- Nur diese zwei Karten, der Drill-Generator und der Orbit-Block in `build_campaign_chapter_one.py`.
- Nicht: Szenariodaten (Markernamen unverändert), Kampagnenlogik, Heimatbasis, GM02, Stationen, Test-/Vorlagekarten,
  Modelle, `mission_tactical_sandbox_controller.gd`.
- `field_scale_checkpoint_map.gd` listet beide Karten nicht; keine Rekonstruktionsprüfer betroffen.

## Prüfer

Neu (rot vor, grün nach der Umstellung): `scripts/tests/karte_orbit_drill_rechteck_verifier.gd`
- je Karte 576 Felder, Zeile r genau `offset_q_range(r, 6, 24)`, keine doppelten Felder
- alle bisherigen Felder im Rechteck unverändert, verlorene nur aus dem Dreieck (leerer Boden)
- alle Marker und Patrouillenpunkte liegen auf einem Feld der Karte

Bestehend (Nachbarn, nur kurze Läufe):
- `task_416_fireteam_command_drill_map` (24×24, 576 Felder, Marker, Straßen/Deckung)
- `task_441_fireteam_map_tool_drill_rebuild` (lädt im Karteneditor, Routen, Szenario gültig)
- `task_424_fireteam_drill_enemy_visibility_grounding`, `task_436_fireteam_sight_security_visuals` (Drill-Szene)
- `orbit_map_view_verifier` (Orbit-Ort anfliegbar)
- längere Mehrspieler-Prüfer (`shared_team_multimap_enet_verifier`, `m1_host_tick_multilocation_probe`) nur, wenn der
  Dirigent sie freigibt

## Bildbelege

Je Karte vorher/nachher ganz herausgezoomt (1920×1080, Standard-Iso Gier 45°), ganze Karte im Bild, angelehnt an
`karten_grundflaeche_capture_probe.gd`. Import in eigenem Cache abwarten; keine weißen/pinken Flächen.
Ablage außerhalb des Repos im Notizordner der Sitzungsgruppe.

## Akzeptanzkriterien

- Beide Karten sind Offset-Rechtecke 24×24 (`place_world.layout = odd_r_offset`).
- Alle Marker, Ziele, Spawnpunkte und Patrouillenpunkte unverändert und im Rechteck.
- Neuer Prüfer grün, Nachbarprüfer wie vorher.
- Bildbelege zeigen Kanten parallel zu den Gebäudekanten.

## Risiken / offen

- Kamera-/Kartengrenzen, die aus `grid_size` statt aus den Feldern rechnen, würden negative q abschneiden. GM01 und
  Aschental haben bereits negative q, daher unwahrscheinlich; Bildbeleg prüft es.
- `load_from_dictionary`/`save_to_file` muss `place_world` erhalten (beim Drill-Generator prüfen).

## Umsetzung (Phase 2, 05.12.2026)

- `scripts/tools/reshape_orbit_drill_offset_rows.py` importiert `reshape_rows`, `middle_row_col_min`, `mark_offset_layout`,
  `is_offset_layout`, `load_json`, `save_json` aus `reshape_homebase_offset_rows.py`. Lauf: je Karte kept 504, added 72,
  removed 72; zweiter Lauf erkennt das Layout. Gegen den alten Stand: 504 Felder bytegleich, Marker und Patrouillen
  unverändert, nur `tiles` und `place_world` neu. Drill-Diff ist groß, weil die Felder jetzt zeilenweise sortiert und
  einheitlich eingerückt sind; inhaltlich gleich.
- `build_campaign_chapter_one.py` (Orbit-Block): Felder über `offset_q_range`, Kennung über `mark_offset_layout`.
- `generate_fireteam_command_drill_24x24.gd`: legt die Karte jetzt in `hex_axial_v1` mit versetzten Zeilen über
  `load_from_dictionary` an (vorher `square8`). Vergleichslauf mit `SB_DRILL_MAP_OUT`/`SB_DRILL_SCENARIO_OUT` in einen
  Scratch-Ordner: alle 576 Felder gleich der umgerechneten Karte. Abweichungen nur vorbestehend durch das Speichern von
  `TerrainMapData` (Marker als float32, Patrouillenpunkte ganzzahlig, leere `lz_threat_zone_id` als `null`).
  Die Repo-Dateien kommen aus der Umrechnung, nicht aus dem Generatorlauf.
- Prüfer `karte_orbit_drill_rechteck_verifier`: alte Karten 32/38 (6 FAIL: Zeilenbereich, fehlende Rechteckfelder,
  Layout-Kennung), neue Karten 38/38.
