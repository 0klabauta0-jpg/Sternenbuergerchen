# Stationskarten: Kartenform umstellen (05.12.2026)

> **Zielform (vom Nutzer bestätigt, 05.12.):** Offset-Rechteck (odd-r) im Speicher, q-Start je Zeile um ⌊r/2⌋
> versetzt. Im Iso-Spielbild laufen die Kartenkanten dann parallel zu den Gebäude- und Wandkanten
> (Skizze des Dirigenten: https://claude.ai/artifact/LLxMx55rDLDFquzqZtMmJo).

Sitzung karte-stationen-rechteck, Dirigent: Sitzung dirigent-2. Vorbild: `BASIS_KARTE_RECHTECK_2026_12_05.md`
(Heimatbasis, Konverter `scripts/tools/reshape_homebase_offset_rows.py`) und `KARTE_GM02_RECHTECK_2026_12_05.md`.

## Ziel / Problem

`maps/station_outpost_64x64.json` und `maps/station_outpost_192x192.json` sind axiale Parallelogramme: Jede Zeile r
hat q = 0..63 bzw. 0..191. In der Ebene (x = q + r/2) laufen linker und rechter Rand entlang der 60°-Achse, quer zu
den Stationswänden. Die Stationen selbst sind schon achsparallel (`station_module_layout.schema = warehouse_axes_v1`,
Wandzeilen versetzt um ⌊r/2⌋, Ebene x 37,5 … 57 im 64er). Nur der Kartenrand ist schräg.

## Ursache / Sinnhaftigkeit

Die Kartenform ist reine Datenform. `TerrainMapData` nimmt jede Zellmenge (GM01: q −60..84). Die Umstellung ist
eine Datenkonvertierung ohne Laufzeitcode. Beide Karten sind `TEST_ONLY` in `scripts/mission/productive_ground_maps.gd`,
also nicht in der Spielerauswahl. Sie werden aber von Szenarien (`frontier_probe`, `station_route_one_screen_multiplayer_drill`),
dem Karteneditor (Standardkarte 64er) und vielen Prüfern geladen.

## Bestand (gemessen am 05.12. auf `d73b2b40c`)

| | 64×64 | 192×192 |
|---|---|---|
| Felder | 4096, q 0..63, r 0..63 | 36864, q 0..191, r 0..191 |
| `grid_origin` | (4608, 96) | wie 64er |
| Marker | 7 (Iso-Pixel) | 8 (Iso-Pixel), alle im Mittelsektor (+64,+64) |
| Patrouillen | 2 Wege × 4 Punkte | 2 × 4, Mittelsektor |
| Pads | LAGER (52,14), RESERVE (15,48) | 18 (je Sektor 2) |
| Props | 2 Gebäude (Habitat, Halle) | 18 |
| Stationen | 1 Region `station_0_0` | 9 Regionen `station_i_j` (3×3 Sektoren) |
| Inhalt (Station, Fabrik, Pads, Props) in Ebene x | 36,5 … 57 (Pads 12 … 62) | **19 … 254,1** |

**Die Generatoren erzeugen die heutigen Karten nicht mehr.** `generate_station_outpost_64x64.gd` und
`generate_station_outpost_192x192.gd` stammen aus der Quadratraster-Zeit (90°-Sektordrehung mit
`(63−y, x)`, Rohrleitungen, Fenster- und Türvarianten). Danach haben Werkzeugläufe die Karten verändert:
`migrate_station_building_maps.gd` (Gebäude), `migrate_station_warehouse_layout_20261113.py` (Lagerachsen),
`migrate_station_outer_ensembles_20261113.py`, `migrate_station_nature_clusters_20261113.py`,
`remove_station_pipes_20261113.py`, `author_map_services_20261114.py` (Pads). Ein Neulauf würde all das verlieren.
**Entscheidung: umformen, nicht neu erzeugen.** Bestandsfelder bleiben bytegleich, nur neue Felder kommen aus
der Grundregel des 64er-Generators.

## Wahl des Rechtecks

### 64×64: `col_min = 16` (= `middle_row_col_min(0, 0, 64)`), 64 Spalten

Zeile r bekommt q = 16 − ⌊r/2⌋ … 79 − ⌊r/2⌋, Ebene x ∈ [16, 80). 3584 Felder bleiben, 512 fallen weg,
512 kommen neu dazu. Summe 4096, `grid_size` bleibt 64×64.

| Inhalt im abgeschnittenen Dreieck | Anzahl | Verbleib |
|---|---|---|
| Marker, Patrouillenpunkte, Pads, Props, `base_tiles`, Stationsregion | 0 | unverändert |
| Wände, Türen, Stations- und Fabrikobjekte | 0 | unverändert |
| Gelände (352 `ground_flat`, 144 Fels, 12 Gras, 4 Klippenzier) | 512, davon 54 Höhe 1 (Hangfuß) | entfallen |
| Naturobjekte (15 `nature_rock_cover`, 7 `nature_tree_blocker`) | 22 | entfallen, neue Felder bekommen Natur nach Generatorregel |

Nächste Punkte zum neuen Rand: Spawn Alpha (8,55) → Zeile 55 hat q −11..52, Abstand 19; RESERVE-Pad (15,48)
Abstand 23. Nichts muss verlegt werden.

### 192×192: breiteres Rechteck `col_min = 16`, **242 Spalten**, 192 Zeilen

Ein Rechteck mit 192 Spalten kann die heutige Karte nicht halten: Der Inhalt reicht in der Ebene von x 19
(Fabrik in Sektor 0_0) bis x 254 (LAGER-Pad in Sektor 2_2), also 236 Felder breit. Mit 192 Spalten und
`col_min = 48` lägen 450 Nicht-Natur-Felder im Schnitt: Station 0_0 und 2_2 würden angeschnitten (73 Wände,
4 Türen, Einrichtung, Fabrik), dazu ein RESERVE- und ein LAGER-Pad, zwei Gebäude-Props und ihre 21 `base_tiles`.

Geprüfte Alternative „Sektorzeilen um −32·j verschieben, dann 192 breit“: hält 192 nur knapp nicht (x 15 … 207,5)
und ändert die axialen Koordinaten von zwei Dritteln der Karte samt Markern, Pads, Props, Regionen und den
Türzellen im Szenario `station_route_one_screen_multiplayer_drill` ((103,95),(104,95)). Verworfen.

**Gewählt:** Zeile r bekommt q = 16 − ⌊r/2⌋ … 257 − ⌊r/2⌋, Ebene x ∈ [16, 258). Alle axialen Koordinaten bleiben.
35722 Felder bleiben, 1142 fallen weg, 10742 kommen neu dazu: 46464 Felder (+26 %), `grid_size` 242×192.

| Inhalt im abgeschnittenen Dreieck | Anzahl | Verbleib |
|---|---|---|
| Marker, Patrouillen, Pads, Props, `base_tiles`, Stationsregionen, Szenario-Türzellen | 0 | unverändert |
| Wände, Türen, Stations- und Fabrikobjekte | 0 | unverändert |
| Gelände | 1142, davon 195 über Höhe 0 | entfallen |
| Naturobjekte (35 Fels, 13 Baum) | 48 | entfallen |

Der Kartenname bleibt `station_outpost_192x192` (Umbenennen beträfe `meta_layer_flow.gd`, `productive_ground_maps.gd`,
`terrain_map_3d_view.gd`, Szenarien und Prüfer außerhalb dieses Tasks). **Offener Punkt für den Dirigenten:**
Name und Größe passen danach nicht mehr zusammen.

## Füllung der neuen Randfelder (keine Naht)

Die Nahtfelder (erhaltene Felder neben neuen) sind in beiden Karten ausschließlich Natur auf Höhe 0:
64er 64 Felder (59 `ground_flat`), 192er 292 Felder (259 `ground_flat`). Die neuen Felder werden deshalb schlicht
auf Höhe 0 gefüllt, ohne Hänge oder Klippen:

1. Boden nach `_paint_base_terrain()` des 64er-Generators: `ground_flat`, Grasflecken nach
   `posmod(q·13 + r·17, 31) == 0`. Die Rinne (`_is_wash`) und die Felsfelder (`_is_rock_field`) liegen nicht im
   neuen Gebiet. Im 192er läuft dieselbe Regel in Sektor-lokalen Koordinaten (q mod 64, r mod 64).
2. Natur nach `_place_cover_and_nature()`, aber nur mit den Objekten, die heute noch in den Karten liegen:
   `nature_tree_blocker` (Selector 0) und `nature_rock_cover` (Selector 1). Busch und Kaktus wurden nachträglich
   entfernt (`migrate_station_nature_clusters_20261113.py`) und kommen nicht zurück.
3. Feldwerte (`walkable`, `blocks_los`, `cover_value`, `object_height`, Rotation) werden von einem bestehenden
   Feld gleicher Art in derselben Karte übernommen. Keine `object_scale` für neue Platzierungen
   (Modellgrößen gehören der Sitzung modellgroessen-zentral).
4. Der wiederverwendbare Teil des Heimatbasis-Konverters (`offset_q_range`, `reshape_rows`, `mark_offset_layout`)
   wird importiert, nicht kopiert. Die Kartenfüllung liegt in einem eigenen Werkzeug
   `scripts/tools/reshape_station_outpost_offset_rows.py`.
5. Die Datei wird im Godot-Format geschrieben (Tab-Einrückung). Vorher wird geprüft, dass ein Hin-und-zurück-Schreiben
   der unveränderten Karte bytegleich ist, damit der Diff nur echte Änderungen zeigt.

Die beiden Generatoren bekommen einen Kopfhinweis, dass sie die heutige Karte nicht mehr erzeugen und die Form
durch das Umformwerkzeug entsteht. Ihre Logik wird nicht umgebaut.

## Nicht-Ziele

- Keine Neugestaltung der Stationen, Pads oder Gebäude.
- Kein Umbenennen der 192er-Karte.
- Keine Änderung an Heimatbasis, GM02, distress_orbit, fireteam_command_drill, Modellen, Katalogen oder
  `mission_tactical_sandbox_controller.gd`.

## Relevante Contracts / Dokumente

- `docs/tasks/BASIS_KARTE_RECHTECK_2026_12_05.md`, `docs/tasks/KARTE_GM02_RECHTECK_2026_12_05.md`
- `docs/dev/graphics_reference_revision_contract.md` (Bildbelege)
- `scripts/mission/field_scale_checkpoint_map.gd`: die Stationskarten stehen dort **nicht** (geprüft),
  die Feld-Patch-Rekonstruktion ist also nicht betroffen.

## Prüfer, die die Karten nutzen

Neu (rot → grün): `station_outpost_offset_rows_verifier.gd`
- beide Karten: jede Zeile hat genau den q-Bereich des Rechtecks, keine Doppelfelder, Feldanzahl = Spalten × Zeilen;
- jedes erhaltene Feld ist bytegleich zum Stand vor der Umformung (Fingerabdruck der Bestandsfelder im Prüfer);
- alle Marker, Patrouillenpunkte, Pads, Prop-Reservierungen, `base_tiles` und Stationsregionen liegen im Rechteck;
- alle Wand-, Tür-, Stations- und Fabrikobjekte sind noch da (Anzahl je Typ unverändert);
- Nahtfelder: neue Felder neben erhaltenen haben Höhe 0 und keine Klippe.

Bestehende Nachbarn (Ausgangswert vor der Änderung festhalten, „vorbestehend“ von „neu“ trennen):

| Prüfer | was er an den Karten prüft | Erwartung |
|---|---|---|
| `task_494_station_outpost_64_map.gd` | 64×64, 4096 Felder, Marker, Zählwerte | bleibt grün |
| `task_504_startmap_expansion_performance_pass.gd` | „exactly 192x192“, 36864 Felder, Mittelsektor = 64er | **muss angepasst werden**: Größe 242×192, Mittelsektorvergleich nur auf dem alten 64×64-Parallelogramm; vermutlich schon vorher rot (Rohrzählung nach `remove_station_pipes`) |
| `review_completion_station_layout_verifier.gd` | Lagerachsen, Regionen | bleibt grün |
| `review_completion_station_building_verifier.gd` | Wandgrenzen, Böden | bleibt grün |
| `review_completion_station_restore_verifier.gd` | Laden/Speichern beider Karten | bleibt grün |
| `review_completion_cliff_station_revision_verifier.gd` | 684/76 Ensembles, Klippen | bleibt grün |
| `frontier_building_migration_verifier.gd` | Gebäude-Props | bleibt grün |
| `homebase_pads_testmaps_verifier.gd` | Pads auf den Testkarten | bleibt grün |
| `task_726_one_screen_multiplayer_station_scenario_drill.gd` | Szenario auf dem 192er | bleibt grün |

## Akzeptanzkriterien

- Beide Karten sind Offset-Rechtecke (odd-r), `place_world.layout = "odd_r_offset"`.
- Kein Feld doppelt, keine erhaltene Zelle verändert, kein Marker, Pad, Prop, Raum oder Szenarioziel außerhalb.
- Neue Ränder ohne sichtbare Naht.
- Bildbeleg je Karte vorher/nachher, ganz herausgezoomt, ganze Karte im Bild, Kanten parallel zu den Wandkanten,
  Import in eigenem Cache abgewartet, keine weißen oder pinken Flächen.

## Betroffene Dateien

- `maps/station_outpost_64x64.json`, `maps/station_outpost_192x192.json`
- `scripts/tools/reshape_station_outpost_offset_rows.py` (neu)
- `scripts/tools/generate_station_outpost_64x64.gd`, `generate_station_outpost_192x192.gd` (nur Kopfhinweis)
- `scripts/tests/station_outpost_offset_rows_verifier.gd` (neu), `scripts/tests/task_504_startmap_expansion_performance_pass.gd`
- `docs/IMPLEMENTATION_STATUS.md` (Anhang)

## Lokale Prüfung

Phase 2, nach Rebase auf `origin/main` mit dem Heimatbasis-Konverter: neuer Prüfer rot, Umformung, Prüfer grün,
dann die Nachbarn aus der Tabelle (kurze Läufe). Bildbelege mit eigener Importablage.

## Risiken / offene Punkte

- 192er wird 26 % größer (46464 Felder). `task_504` prüft Ladezeit < 2,5 s und Streaming ≤ 9000 gerenderte Felder.
  Die Ladezeit kann knapper werden; wird gemessen.
- Name `station_outpost_192x192` passt nicht mehr zur Größe 242×192 (Entscheidung beim Dirigenten).
- Die Generatoren bleiben Altbestand. Ein Neulauf würde die Karten zerstören; der Kopfhinweis warnt davor.

## Ergebnis (Phase 2, 05.12.2026)

- Umgeformt mit `reshape_station_outpost_offset_rows.py`: 64er 3584 behalten / 512 neu / 512 entfernt; 192er 35722 / 10742 / 1142.
  Python-Abgleich gegen die Altdateien: 0 veränderte Bestandsfelder; außer `tiles` ändern sich nur `place_world` (und beim 192er `grid_size`).
  Die Feldreihenfolge der Altdatei (nach q, dann r) bleibt, das Tab-Format ist im Rundlauf bytegleich.
- Prüfer (Wegwerfprofil unter `%TEMP%\sb_*`, Importablage nur lesend als Junction auf den Cache der Sitzung basis-karte-rechteck):

| Prüfer | vorher | nachher |
|---|---|---|
| `station_outpost_offset_rows_verifier` (neu) | 13/8 | 21/0 |
| `task_494_station_outpost_64_map` | 32/1 (Rohre) | 32/1 (gleich) |
| `task_504_startmap_expansion_performance_pass` | 30/5 | 30/5 (gleiche 5: Mittelsektor, Marker, Fabrik, Rohre) |
| `review_completion_station_layout_verifier` | 26/8 | 26/8 (gleich, inkl. SCRIPT ERROR `grid`) |
| `review_completion_station_building_verifier` | 282/0 | 282/0 |
| `review_completion_station_restore_verifier` | 32/2 | 32/2 (gleich) |
| `review_completion_cliff_station_revision_verifier` | 3357/2 | 3357/2 (gleich) |
| `frontier_building_migration_verifier` | 26/1 | 26/1 (gleich) |
| `homebase_pads_testmaps_verifier` | 86/1 | 86/1 (gleich) |
| `task_726_one_screen_multiplayer_station_scenario_drill` | 30/0 | 30/0 |

  „vorher“ lief mit den Altkarten und dem alten `task_504`. Alle FAIL-Zeilen der Nachbarn sind vorher und nachher identisch.
  Fehlende Modelltexturen (Soldat, Basismodelle) in `homebase_pads_testmaps` und `task_726` kommen aus der geliehenen Importablage, nicht aus den Karten.
- Bildbelege (1920×1080, Vulkan, Iso-Standardkamera Gier 45°, ganze Karte; für den Beleg alle Chunks geladen):
  `karte_stationen_rechteck_2026_12_05/station_64_weit_{vorher,nachher}.png`, `station_192_weit_{vorher,nachher}.png`.
  Vorher schräg zur Wand, nachher parallel. Keine reinweißen oder pinken Pixel. Die hellbeigen Flächen im 192er sind Landedeck-Böden, vorher genauso.

### Nachtrag: Sichtfenster `_hex_plane_window_chunks` (Stand `origin/main` 9cc1ce12f)

- Gesamtbilder auf diesem Stand neu aufgenommen (`station_{64,192}_weit_nachher.png`): unverändert, weil die Probe für den Beleg alle Chunks lädt.
- Zusätzlich das echte Spiel-Streaming bei der größten Spielzoomstufe (Kamera 120), `station_{64,192}_spielfenster_nachher.png`:
  - 64er (4096 Felder) streamt nicht, ganze Karte sichtbar.
  - 192er: Das Bodenfenster ist ein Rechteck um die Kamera, seine Kanten laufen parallel zu den Wänden, sind aber in Chunk-Blöcken
    gestuft. Pads und Gebäude-Props außerhalb des Fensters stehen auf dem Hintergrund (Props werden nicht mitgestreamt).
    Beides gehört zu `terrain_map_3d_view.gd` (Sitzung basis-karte-rechteck) und war mit dem alten Parallelogrammfenster genauso
    (Streifen statt Treppen); die Kartenumformung ändert daran nichts.
