# Heimatbasis-Karten als Rechteck entlang der Gebäudeachsen, 05.12.2026

## Ziel / Problem

Nachfolger von [KARTEN_GRUNDFLAECHE_ISO_2026_12_05](KARTEN_GRUNDFLAECHE_ISO_2026_12_05.md). Dort wurde nur die
Darstellung angepasst (Bodenschürze, Straßenkreuz ausgeblendet). Die Heimatbasis-Karten blieben ein axiales
Parallelogramm, und in der Weitsicht zeichnet das Hexraster diese schräge Kante nach. Der Nutzer will die echte
Korrektur: „abschneiden und auf der anderen Seite ankleben“. Die Karte soll in Weltkoordinaten ein Rechteck entlang
der Gebäudeachsen sein, und das Gelände an den neuen Rändern soll nahtlos an die Nachbarn anschließen.

Erweiterung durch den Nutzer: Das Problem betrifft alle Karten. Diese Sitzung stellt die Heimatbasis als Muster um.
Für die übrigen Karten liefert sie eine Bestandsaufnahme und einen Plan (Abschnitt „Plan für die übrigen Karten“).
Dirigent 2 verteilt den Rest.

Zielform (vom Nutzer bestätigt): Im Spielbild ist jede Karte ein Parallelogramm, dessen Kanten parallel zu den
Gebäudekanten laufen. Im Speicher ist das das Rechteck in versetzten Zeilen (odd-r), wie bei GM01 und Aschental.

Umfangsänderung: Die Größe der Plateaus übernahm die Sitzung „Modellgrößen zentral“ (`cf0058c3b`, Katalog
`reference_mesa` 18 × 7 m). Auf ihren Wunsch setzt diese Sitzung `object_scale` der Plateaufelder auf 1 und sperrt
die feinen Laufzellen unter den nun 6–7 Felder breiten Plateaus.

## Ursache

- `maps/campaign_intro_base.json` und `maps/homebase_frontier_exploration.json`: Jede Zeile r = −30…67 hat q = −30…65.
  In der Ebene gilt x = q + r/2. Jede Zeile ist deshalb um ein halbes Feld gegen die vorige versetzt, und die
  Seitenkanten laufen entlang der r-Achse (60°).
- `maps/base_interior_navigation.json` ist die feine Laufkarte (Faktor 4) der Basis. Sie ist ebenso ein
  Parallelogramm (q −120…263, r −120…271).
- Alle drei Karten entstanden mit `scripts/tools/build_playtest_20261110_places.py` aus der Vorlage
  `frontier_workyard_24x20`. Der Generator ist deterministisch (SHA-Rauschen über Kartenname, q, r).
- Loader, Registry und Ansicht erzwingen keine Form. `TerrainMapData` ist ein Feld-Wörterbuch, und Aschental, GM01,
  Handelsposten und Windbruch sind bereits in versetzten Zeilen gespeichert.

## Umsetzung

Konverter `scripts/tools/reshape_homebase_offset_rows.py` (einmalig, ein zweiter Lauf tut nichts):

1. Grobe Karten: Je Zeile r gilt q = Spalte − ⌊r/2⌋ mit Spalten −21…74. Die mittlere Zeile r = 18 behält genau ihren
   alten Bereich. Felder, die im Rechteck schon existierten, werden unverändert übernommen. Das betrifft Kern, Gebäude,
   Landeplätze, Straßenfelder, die handgesetzten Nordfelsen und `homebase_exploration`.
2. Neue Randfelder erzeugt dieselbe Außenregel wie der Ortsgenerator (Sand/Boden-Bänder, Felsgruppen nach Rauschen).
   Gegenprobe: Der Generator reproduziert alle vorhandenen Außenfelder, ausgenommen die Kernerweiterung und die zwei
   bzw. drei handgesetzten Nordfelsen. Neue Felsen bekommen kein `object_scale` (Modellgrößen zentral).
3. Feine Laufkarte: gleiche Zeilenversetzung mit Spalten −84…299. Neue feine Felder übernehmen die Begehbarkeit ihres
   groben Kampagnenfeldes (Hex-Rundung wie `HomebaseRockRules.apply_fine`). Der Kern mit Raum- und Kapselfreiraum
   bleibt bytegleich.
4. `place_world` nennt `layout = odd_r_offset`, `offset_min`, `offset_size`. `grid_size` bleibt Spalten × Zeilen
   (96 × 98 bzw. 384 × 392), wie im Aschental.
5. Plateaufelder (`spacekit_rock_large_a`): `object_scale` auf 1 (61 bzw. 66 Felder; die Größe steht zentral im
   Katalog). In der feinen Laufkarte sind die Zellen innerhalb des Katalogradius jedes Plateaus der Kampagnenbasis
   gesperrt (`walkable=false`, `blocks_los=true`; 97 Plateaus, 11 373 Zellen). Radius wie
   `FrontierPlaceProps.mesa_footprint_radius` mit seed = q·1709 + r·73. Die neun `HomebaseRockRules`-Felder
   bleiben ausgenommen, weil sie als Einzelhexfelsen dargestellt werden.

Darstellung (`scripts/terrain/terrain_map_3d_view.gd`):

6. Das sichtbare Hexraster endete vorher gar nicht am Kartenrand, sondern am Sichtfenster der Kartenansicht. Dieses
   wählte 8×8-Blöcke als Quadrat in axialen Blockindizes, also wieder als Parallelogramm um den Fokus.
   `_hex_plane_window_chunks` wählt für Hexkarten jetzt die Blöcke, deren Mitte in einem Rechteck der Ebene liegt.
   Der Radius bleibt gleich.
7. Die Heimatbasis (`_homebase_visuals_enabled`, 9408 Felder, feste flache Bühne) nutzt kein Sichtfenster mehr und
   bleibt ganz geladen. Herausgezoomt ist so der echte Kartenrand sichtbar.

## Schnittstelle des Konverters (für die Folgesitzungen)

`scripts/tools/reshape_homebase_offset_rows.py`, importierbar ohne Nebenwirkung. Den Ortsgenerator lädt er erst im
Heimatbasis-Teil.

| Funktion | Zweck |
|---|---|
| `offset_q_range(r, col_min, cols)` | q-Werte einer Zeile: q = Spalte − ⌊r/2⌋ |
| `middle_row_col_min(q_min, r_min, rows)` | Spaltenstart, bei dem die mittlere Zeile ihren q-Bereich behält |
| `reshape_rows(tiles, col_min, row_min, cols, rows, fill)` | Liefert `(Felder, {kept, added, removed})`. Vorhandene Felder bleiben bytegleich, `fill(q, r)` liefert neue Felder als Dictionary |
| `mark_offset_layout(data, col_min, row_min, cols, rows)` | Setzt `grid_size` und `place_world.layout/offset_min/offset_size/axial_min` |
| `is_offset_layout(data)` | Prüft, ob die Karte schon umgestellt ist (Idempotenz) |
| `round_axial(qf, rf)` | Hex-Rundung, z. B. feines Feld auf grobes Feld |
| `load_json` / `save_json` | UTF-8, LF, kompakt wie die Kartendateien |

Beispiel für eine Einsatzkarte:
`tiles, stats = reshape_rows(data["tiles"], middle_row_col_min(0, 0, 128), 0, 128, 128, lambda q, r: generator_feld(q, r))`,
danach `mark_offset_layout(data, …)`.

Feldkoordinaten bleiben axial. Gebäude, Terminals, Spawn, Landeplätze, Betten, Türen und Kameraziel bleiben an ihren
Weltpositionen. Kampagnenlogik, Speicherformat und Sternkarten-Code sind nicht berührt. Alte Spielstände dürfen
verfallen (Nutzerentscheidung).

## Nicht-Ziele

- Plateau- und Felsgröße selbst (Sitzung „Modellgrößen zentral“).
- GM02, Stationen, distress_orbit, Übungskarte (Plan unten, Verteilung durch Dirigent 2). Test- und Vorlagekarten
  bleiben unverändert, ebenso `frontier_workyard_24x20`.
- Kampagnen-/Sternkarten-Code, `mission_tactical_sandbox_controller.gd`.

## Relevante Verträge / Dokumente

`docs/dev/hex_grid_v1_contract.md`, `docs/dev/gm01_frontier_map_contract.md`,
`docs/dev/productive_hex_rollout_contract.md`, `docs/dev/graphics_reference_revision_contract.md`, `STILGUIDE.md`.

## Akzeptanzkriterien

- Alle drei Karten: jede Zeile lückenlos, q-Start = Spaltenstart − ⌊r/2⌋. Grob 9408 Felder, x −21…74,5. Fein 150 528.
- 357 Straßenfelder und alle Layout-Rasterpunkte erhalten. Alle Layout-Rasterpunkte sind vom Spawn aus erreichbar.
- Neue Randfelder haben Felsgruppen in Generatordichte und keine eigene Skala.
- Herausgezoomt zeigt die Karte ein Rechteck entlang der Gebäudeachsen. An der alten Schnittkante gibt es keine Naht.
- Heimatbasis-, Grundflächen- und Kampagnenstartprüfer sind grün bzw. vorbestehend rot und unverändert.

## Betroffene Dateien

- `maps/campaign_intro_base.json`, `maps/homebase_frontier_exploration.json`, `maps/base_interior_navigation.json`
- `scripts/tools/reshape_homebase_offset_rows.py` (neu)
- `scripts/terrain/terrain_map_3d_view.gd` (Sichtfenster als Rechteck, Heimatbasis ohne Sichtfenster)
- `scripts/tests/basis_karte_rechteck_verifier.gd` (neu), `scripts/tests/basis_karte_rechteck_capture_probe.gd` (neu)
- `scripts/tests/karten_grundflaeche_verifier.gd` (Achsenbereich → Rechteckform)

## Lokale Prüfung

Siehe „Ergebnis“.

## Ergebnis

Bildbelege nicht kopflos, Forward+/Vulkan, 1920 × 1080, Kampagnenbasis mit ihrer Kamera (Gier 24°, Neigung 40°) und
festen Fokusfeldern. Vorher entspricht dem Dateistand `origin/main` 064adf557 (Parallelogramm, zentrale Plateaus,
altes Sichtfenster), nachher diesem Stand. Gleiche Kamera, Sonde `scripts/tests/basis_karte_rechteck_capture_probe.gd`.

![Ganze Karte, Schnittlinie und wandernde Dreiecke](basis_karte_rechteck_2026_12_05/vergleich_a_gesamt.png)

- (a) ganze Karte (Größe 150): Vorher zeigt das Hexraster das schräge Parallelogramm (rot). Nachher läuft der Rand
  parallel zu den Gebäudekanten (grün, gelb = Gebäudeachse). Oben links und unten rechts fallen Dreiecke weg, oben
  rechts und unten links kommen sie mit Felsgruppen in Generatordichte dazu. Einzelbilder:
  `diagnose_a_gesamt_vorher_markiert.png`, `a_gesamt_nachher_markiert.png`.
- (b) mittlere Zoomstufe (`vergleich_b_mittel.png`): Basis, Wege und Landeplätze unverändert. Die westliche
  Felsgruppe war vorher an der Kante abgeschnitten und ist nachher vollständig.
- (c) Hintergrund-Felsen (`vergleich_c_plateaus.png`): Die Nordfelsen hinter der Basis sind unverändert. Die
  Plateaugröße stammt aus „Modellgrößen zentral“.
- Alte Schnittkanten (`vergleich_e_schnittkante_ost.png`, `vergleich_f_schnittkante_west.png`): Boden, Farbflecken und
  Felsgruppen setzen sich ohne Naht fort. Höhen gibt es in der Basis nicht (alle Felder Höhe 0).
- Einsatzkarten ganz herausgezoomt (`einsatzkarten_ganz_herausgezoomt.png`: GM01, Aschental, Handelsposten, Windbruch,
  Befestigt, je Standard-Iso-Kamera der Kartenansicht, Gier 45°; Einzelbilder `ganz_<karte>.png`): Bei allen fünf laufen die Kartenkanten parallel zu
  den Gebäudekanten. Die Datenform stimmt, keine Umstellung nötig.

Leistung (Sonde, Standardkamera der Basis, je 120 Bilder):

| Stand | Aufbau bis ruhig | mittlere Bildzeit | größte Bildzeit | gerenderte Felder |
|---|---|---|---|---|
| vorher (Sichtfenster) | 10,1–11,7 s | 2,02–2,22 ms | 4,5–6,0 ms | 3124–3136 |
| nachher (ganz geladen) | 11,1–13,5 s | 2,22–2,49 ms | 4,4–13,3 ms (ein Ausreißer) | 9408 |

Der Aufbau wird bis etwa 1,5 s länger, und die Bildzeit steigt um rund 0,2 ms. Dafür entfällt der Neubau von
Blöcken beim Kameraschwenk in der Basis.

Prüfer (kopflos, Strukturprüfung; Bildbeleg oben getrennt):

| Prüfer | Ergebnis |
|---|---|
| `basis_karte_rechteck_verifier` (neu: Form, Ecken, Plateauskala, Plateau-Sperren, Erreichbarkeit aller Layout-Rasterpunkte) | 26/0 |
| `karten_grundflaeche_verifier` (Achsenbereich auf versetzte Zeilen angepasst) | 18/0 |
| `model_scale_contract_verifier` | 37/0 |
| `playtest_20261105_explorable_homebase_verifier` | 28/0 |
| `campaign_base_map_test` | grün (failed=0) |
| `campaign_start_integration_test` | 38/0 |
| `campaign_start_equipment_verifier` (Wegwerfprofil) | 55/0 |
| `hex_campaign_continue_verifier` | 17/0 |
| `homebase_rock_rules_verifier` | grün |
| `homebase_refuel_terminal_verifier` (Wegwerfprofil) | 16/0 |
| `editor_e1_eight_maps_load_verifier` | 24/0 |
| `task_412_large_map_streaming_incremental_hpa` | 27/0 (vorher 27/0) |
| `playtest_20261109_base_interior_pad_verifier` | 137/2, vorbestehend (gleiche zwei FAIL mit altem Stand) |
| `homebase_visual_coherence_verifier` | 2 FAIL, vorbestehend (gleiche zwei FAIL mit altem Stand) |

Wegwerfprofil: `APPDATA` auf `%TEMP%\sb_basis_rechteck`, `SB_REVIEW2_USER_DIR` auf dessen
`Godotpp_userdata\Sternenbuergerchen`.

## Risiken / offene Punkte

- **Aschental, Handelsposten, Befestigt ganz herausgezoomt:** Die Datenform stimmt, aber die Darstellung zerfällt.
  Aschental zeigt versetzte Geländeplatten mit hellen Fugen und ein durchscheinendes rechtes unteres Viertel.
  Handelsposten und Befestigt zeigen nur den Randring und einen kleinen Mittelfleck. Ursache vermutlich Kulisse bzw.
  regionale Blöcke in der Weitsicht. Nicht behoben (Dirigent 2), eigener Task.
- Eine feine Laufkarte für zwei Basiskarten: Sperren und neue Felder kommen aus der Kampagnenbasis. Die freie
  Heimatbasis hat abweichende Felsfelder und damit andere Plateaus als die Sperren. Das war schon vorher so.
- Plateau-Sperren sind Kreise mit dem Katalogradius. Die echte Plateaukontur ist erodiert und kann am Rand etwas
  abweichen.
- Sichtfenster (`_hex_plane_window_chunks`) wählt ganze 8×8-Blöcke. Auf großen Hexkarten ohne regionalen Pfad
  (z. B. Station 192²) ist der Fensterrand deshalb achsparallel, aber gestuft.
- Alte Spielstände mit Basispositionen in den weggefallenen Dreiecken verfallen (Nutzerentscheidung).

## Plan für die übrigen Karten

Bestandsaufnahme (gemessen aus `maps/*.json`):

| Karte | Form | Größe | Herkunft | Inhalte mit Spiellogik |
|---|---|---|---|---|
| Ground_Mission01_32x32 (GM01) | versetzte Zeilen | 96×98 | gm01_frontier_outpost_v1 | – (fertig) |
| satellite_crash_site (Aschental) | versetzte Zeilen | 512×256 | place-v1 + regional | – (fertig) |
| trade_outpost, fortified_outpost, windbruch_outpost | versetzte Zeilen | 512×256 | place-v1/regional bzw. `tools/build_windbruch_outpost.py` | – (fertig) |
| Ground_Mission02_128x128 (GM02) | Parallelogramm | 128×128 | `tools/build_ground_mission02.py`, regional v3, Höhen 0…6 | 8 Marker, 2 Patrouillen, Einsatzziele |
| station_outpost_64x64 / _192x192 | Parallelogramm | 64² / 192² | `scripts/tools/generate_station_outpost_*.gd`, `author_map_services_20261114.py` | 7/8 Marker, 2 Patrouillen |
| distress_orbit | Parallelogramm | 24×24 | `scripts/tools/build_campaign_chapter_one.py` | 5 Marker, Raumbegegnung |
| fireteam_command_drill_24x24 | Parallelogramm | 24×24 | `scripts/tools/generate_fireteam_command_drill_24x24.gd` | 9 Marker, 4 Patrouillen |
| polisa_station, schaukasten_gelaende | eigene Form | – | `tools/build_polisa_station.py`, `tools/schaukasten_karte_bauen.py` | keine Rechteckfrage |
| test_mission*, wall_test_4x4, editor_e4_testkarte, *_legacy_theme_fixture, frontier_workyard_24x20 | Parallelogramm | klein | Testdaten/Vorlage | nicht umstellen (Prüfer erwarten die Form) |

Vorgehen je Karte (Muster: `reshape_homebase_offset_rows.py`):

1. Spaltenstart so wählen, dass die mittlere Zeile ihren q-Bereich behält:
   `col_min = q_min + ⌊r_mitte/2⌋`. Für GM02 (r 0…127, q 0…127) ergibt das `col_min = 32`, also q = 32 − ⌊r/2⌋ … +127.
2. Vor dem Umspeichern prüfen, dass alle Marker (Weltpositionen → Feld), Patrouillenpunkte, Spawns, Landeplätze,
   Ziele und `enemy_team_configs`-Bereiche im Rechteck liegen. Liegt etwas im wegfallenden Dreieck: Stopp, Meldung
   an Dirigent 2 (Ziel verschieben ist Spielinhalt).
3. Neue Randfelder mit dem Generator der Karte erzeugen. Bei GM02 müssen Höhen, Rampen und Klippen nahtlos an die
   Schnittkante anschließen. Deshalb den Generator mit seinem Seed über das Rechteck laufen lassen und für vorhandene
   Felder bytegleich die gespeicherten übernehmen. Danach an der Kante prüfen, dass zwischen alt und neu kein
   Höhensprung > 1 entsteht, der keine Rampe ist. Stationskarten: Leere/Wand-Zellen nach der Regel des Generators.
4. Kartenspezifische Prüfer (Einsatz-, Navigations-, Minimap-Prüfer der Karte) vorher/nachher laufen lassen,
   Erreichbarkeit aller Ziele vom Spawn aus prüfen, dazu ein ganz herausgezoomtes Vorher/Nachher-Bild.
5. Aufwand je Karte etwa ½–1 Tag. GM02 zuerst, weil sie spielbar ist und als einzige Höhen hat.
