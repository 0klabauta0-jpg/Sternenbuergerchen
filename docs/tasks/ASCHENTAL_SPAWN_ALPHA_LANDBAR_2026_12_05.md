# Aschental · Landemarker `spawn_alpha` wieder landbar

## Ziel / Problem

Der Marker `spawn_alpha` („Landepad / Schiff“) der Karte Aschental (`maps/satellite_crash_site.json`) lag auf Feld `(7,11)`. Seit der Klippenrevision ([ASCHENTAL_KLIPPEN_15_2026_12_04](ASCHENTAL_KLIPPEN_15_2026_12_04.md), [ASCHENTAL_PLATEAUS_RAMPEN_2026_12_04](ASCHENTAL_PLATEAUS_RAMPEN_2026_12_04.md)) liegt dieses Feld am Hang zwischen Höhe 2, 3 und 4. Die echte Landeprüfung (`_validate_campaign_field_lz`, Feldlandevertrag) meldet dort `footprint_blocked`. Die Anfangskamera des Einsatzes zeigt genau auf diese Stelle: Der Spieler erwartet, dort landen zu können, und kann es nicht. Mehrere Kampagnenprüfer, die den Marker anklicken, sind deshalb vorbestehend rot.

Björn hat entschieden: Die Stelle muss landbar sein. Zur Wahl standen (1) eine ebene Landefläche an `(7,11)` ins Gelände legen oder (2) den Marker auf die nächstgelegene landbare Stelle verschieben. Nur die Prüfer anzupassen (3) ist ausgeschlossen. Vorgabe: (2) bevorzugen, weil das Aschental-Gelände in anderen Zweigen überarbeitet wird.

## Sinnhaftigkeit / Ursache

Die Karte hat schon ein eigenes Landedeck: `place_presentation.pads[0]` „LANDEFELD · 01“ (`satellite_pad_01`, Mitte im Ebenenmaß `(14,-19.05)`, Größe 13×16, Höhe 4,09 WE, Feldmitte `(25,-22)`). Der Eintrag `singleplayer_site.landing_pads` trägt dieselbe Kennung `satellite_pad_01` und zeigt mit `marker_id: ship_return` auf `[7,11]`. Marker, Rückkehrmarke und Landepad-Eintrag sind beim Umzug des Decks auf `(25,-22)` am alten Ort stehen geblieben.

Messung mit der echten Landeprüfung im echten Kampagnenweg (Fußabdruck und Rumpf des tatsächlich fliegenden Schiffs, `aschental_spawn_alpha_landung_verifier -- --scan`, alle Felder bis Abstand 60 nach Weltabstand sortiert):

| Stelle | Feld | Abstand zum alten Marker | Ergebnis |
| --- | --- | ---: | --- |
| alter Marker | `(7,11)`, Höhe 3 | – | `footprint_blocked` |
| 1512 nächste Felder | bis 24 Felder | < 1304 WE | alle `footprint_blocked` |
| nächster anklickbarer Landepunkt | `(14,-13)`, Ecke des Landedecks | 24 Felder / 1304 WE | gültig, der Controller führt den Klick zur Deckmitte |
| Deckmitte Landefeld 01 | `(25,-22)`, Höhe 4 | 33 Felder / 2111 WE | gültig, dort steht das Schiff nach der Landung |
| nächste freie Feldstelle außerhalb des Decks | `(8,-20)`, Höhe 4 | 31 Felder / 1541 WE | gültig |

Im Umkreis von 24 Feldern um `(7,11)` gibt es keine Stelle, die die Rumpfprüfung besteht (statisch eben sind z. B. `(9,7)` oder `(3,7)`, aber nur für den Sieben-Feld-Kern, nicht für den Rumpf). Für Variante (1) müsste ein Rumpf-großes ebenes Feld in den Hang zwischen den Plateaus geschnitten werden, also genau in das Gelände, das gerade in anderen Zweigen bearbeitet wird. Die nächste landbare Stelle ist das vorhandene Landefeld 01; ein Klick auf seine nächste Ecke landet, und das Schiff steht danach an der Deckmitte.

**Entscheidung: Variante (2).** `spawn_alpha` und `ship_return` liegen jetzt an der Deckmitte `(25,-22)` (Welt `(3651.36, -97.68)`), der Landepad-Eintrag zeigt auf `[25,-22]`. Damit stimmen Marker, Anfangskamera, Landestelle des Schiffs und Rückkehrmarke überein. Gelände, Landeprüfung und UI bleiben unverändert.

Abstände zu den Auftragszielen (Luftlinie in WE / Hexabstand):

| Ziel | alter Marker `(7,11)` | neuer Marker `(25,-22)` |
| --- | ---: | ---: |
| Satellitendaten / `objective_point` `(-86,6)` | 6652 / 98 | 8102 / 111 |
| Händler `trade_service` `(38,-8)` | 2434 / 31 | 1145 / 27 |
| Pumpstation `(-18,6)` | 1782 / 30 | 3380 / 43 |

Echter Fußweg (kürzeste Schrittzahl per Breitensuche über `TILE.allows_step` auf der aktiven Karte, alter → neuer Marker): Satellit 98 → 112 Felder, Händler 31 → 28, Pumpstation 30 → 60. Der Weg zur Pumpstation verdoppelt sich also, weil das Deck auf dem Plateau liegt und der Weg hinunter über die Rampen führt; der Weg zum Satelliten wird 14 Felder länger. Bei etwa 0,9 s je Feld (Schätzung des unabhängigen Prüfers, nicht von mir gemessen) sind das rund 13 s mehr zum Satelliten und rund 27 s mehr zur Pumpstation. Alle Ziele liegen in derselben begehbaren Komponente (98 502 Felder, `TILE.allows_step`), gleich groß wie vom alten Marker aus.

## Zustandsbesitz

| Zustand | Owner | In diesem Task |
| --- | --- | --- |
| Marker `spawn_alpha`, `ship_return`, Landepad-Eintrag | Kartendaten `maps/satellite_crash_site.json` | verschoben (einzige Datenänderung) |
| Landbarkeit eines Feldes | `field_landing_contract.gd` + `_validate_campaign_field_lz` / `_validate_ground_ship_pose` im Controller | unverändert, keine Sonderregel |
| Landestelle des Schiffs | Transport-Owner im Controller (`_resolve_campaign_field_lz`, Deckführung `authored_deck_center`) | unverändert |
| Anfangskamera | `mission_test_setup.gd` (`configure_from_map` + `fit_start_view` mit `spawn_alpha`, `objective_point`, `trade_service`) | unverändert, liest den neuen Marker |
| Kachel-Vorbereiter (P2) | `terrain_map_3d_view.gd: _p2_start_landscape_preparation` sortiert Chunks um `spawn_alpha` | unverändert, liest den neuen Marker |

## Wer liest `spawn_alpha` auf Aschental

- Anfangskamera: `scripts/tests/mission_test_setup.gd` (regionale Karten: Fokus und Einpassung).
- Kachel-Vorbereiter: `scripts/terrain/terrain_map_3d_view.gd` (`_p2_start_landscape_preparation`, siehe [REVIEW_P2_LANDSCHAFT_ANFLUG_2026_12_02](REVIEW_P2_LANDSCHAFT_ANFLUG_2026_12_02.md)).
- Szenarien `satellite_recovery`, `satellite_crash_visit`, `benit_delivery`, `wreck_crater_salvage`: `vertical_slice.team_slots[].spawn_marker_id` (Teamstart außerhalb der Kampagne, Minimap-Overlay). Die Rückkehr läuft über `ship_return` (Interaktionspunkt „Mit dem Chip zum Schiff zurückkehren“); in der Kampagne zielt sie auf das tatsächlich gelandete Schiff.
- Prüfer: Alle Kampagnenprüfer mit geerbtem `_landing_target` aus `playtest_20261109_singleplayer_loop_smoke.gd` klicken den Marker an (u. a. `pilot_stays_aboard_20261127_verifier`, `campaign_active_mission_continue_verifier`). `satellite_massif_verifier` liest `singleplayer_site.landing_pads` nur über eine Methode, die `TerrainMapData` nicht hat, und fällt deshalb immer auf `(7,11)` zurück.
- Prüfer mit fester Koordinate `(7,11)`: `massif_landing_probe` nutzte sie für „Boden am Landepad“ und liest dafür jetzt den Marker aus der Karte (Sortierung und Erreichbarkeit nutzen `PAD` weiter als Bodenbezug). `luftraum_satellit_probe` nennt `(7,11)` jetzt „Boden am früheren Marker“ und prüft zusätzlich das Landefeld laut Marker. Unverändert, weil `(7,11)` dort nur als begehbares Bodenfeld dient: `massif_enemy_unreachable_probe`, `connectivity_cold_tick_probe`, `benit_live_kampagne_20261202_verifier`, `location_resource_runtime_verifier`.
- Werkzeuge (`tools/dress_satellite_crash_site.py`, `tools/orte_verschieben_a4.py`, `tools/massive_setzen_a4.py`, `tools/gelaende_entstufen_vorschlag.py`) lesen die Marker aus der Karte und schreiben keine feste alte Lage zurück. Ausnahme: `tools/orte_verschieben_a4.py:25` rechnet mit dem fest eingetragenen `PAD = (7, 11)` (siehe offene Punkte).

Andere Karten (`spawn_alpha_footprint_maps_probe`, statischer Teil der Landeprüfung): Alle Karten mit Feldmaß (`Ground_Mission01`, `Ground_Mission02`, `trade_outpost`, `windbruch_outpost`) haben am Marker eine gültige Fläche. Blockiert sind außer Aschental nur die 8×8-Testkarten `test_mission` und `wall_test_4x4`, die keine Kampagnenlandung tragen. Nicht geändert.

## Umfang und Nicht-Ziele

- Umfang: Markerlage `spawn_alpha`, `ship_return`, `singleplayer_site.landing_pads[0].grid` in `maps/satellite_crash_site.json`; neuer Prüfer; Kartenprobe.
- Nicht-Ziele: Gelände, Klippen, Rampen und Deck bleiben unverändert. Keine Änderung an Landeprüfung, Controller oder UI. Keine Anpassung der vorbestehend veralteten Massivzahlen in `satellite_massif_verifier`.

## Relevante Verträge / Dokumente

- [Stilguide](../../STILGUIDE.md) (keine sichtbare Geländeänderung; Marker sind `editor_only`)
- [dropship_lz_target_accuracy_contract](../dev/dropship_lz_target_accuracy_contract.md), `scripts/mission/field_landing_contract.gd`
- [PLAYTEST_BEDIENFAELLE_2026_12_04](PLAYTEST_BEDIENFAELLE_2026_12_04.md) (Folgetask „Prüferziel oder Kartenpad“), [GEFECHTS_SAVE_FORTSETZEN_2026_12_04](GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md)

## Akzeptanzkriterien

1. Ein Klick auf `spawn_alpha` im echten Kampagnenweg landet; der Trupp ist abgesetzt, das Schiff steht am Marker.
2. Die Anfangskamera zeigt den Marker (er liegt im Bild, bevor ein Prüfer die Kamera bewegt).
3. `ship_return` und der Landepad-Eintrag liegen auf dem Markerfeld.
4. Satellitendaten, Händler und Pumpstation sind vom Marker aus zu Fuß erreichbar.
5. Die vorbestehend am Markerklick roten Prüfer werden ohne Änderung ihrer Prüflogik grün; die Aschental-, Klippen- und Playtest-Prüfer bleiben bei ihrem Stand.

## Betroffene Dateien

- `maps/satellite_crash_site.json`
- `scripts/tests/aschental_spawn_alpha_landung_verifier.gd` (neu)
- `scripts/tests/spawn_alpha_footprint_maps_probe.gd` (neu; Bestandsaufnahme, endet immer mit Exit 0 und gehört nicht als Prüfer in eine Prüfliste)
- `scripts/tests/playtest_bedienfaelle_landing_base.gd` (nur Kommentar)
- `scripts/tests/massif_landing_probe.gd` (Bodenprüfung am Marker)
- `scripts/tests/luftraum_satellit_probe.gd` (Landefeld laut Marker ergänzt, alter Eintrag umbenannt)
- `docs/qa/aschental_spawn_alpha_20261205/` (Bildbeleg)

## Lokale Prüfung

Godot 4.6.2 headless, jeder Lauf in einem eigenen Wegwerfprofil (`APPDATA`, `SB_REVIEW2_USER_DIR`, `POLISA_TEST_PROFILE`). „Vorher“ lief auf der unveränderten Karte von `origin/main` (`7909656d7`), „Nachher“ mit verschobenem Marker. Kein Lauf zeigte `SCRIPT ERROR` oder `Parse Error`.

| Prüfer | Vorher | Nachher | Bemerkung |
| --- | ---: | ---: | --- |
| `aschental_spawn_alpha_landung_verifier` (neu) | 40/3 | 47/0 | rot am Markerklick, `footprint_blocked` |
| `pilot_stays_aboard_20261127_verifier` | 36/1 | 61/0 | scheiterte am Markerklick und brach dort ab |
| `campaign_active_mission_continue_verifier` | 30/1 | 89/0 | gleiche Ursache wie oben (Aschental ist die Satellitenkarte `satellite_crash_site`), nicht eine andere Karte |
| `gefechts_save_fortsetzen_verifier` | 74/0 | 74/0 | sucht die Landestelle selbst (Ring um die Wache) |
| `playtest_schiff_anflug_sprung_probe` | 43/0 | 43/0 | landet am Standarddeck |
| `playtest_wrackfeld_befehl_verifier` | 54/0 | 54/0 | landet am Standarddeck |
| `playtest_schiff_ohne_lz_lage_verifier` | 8/0 | 8/0 | |
| `aschental_pumpstation_verifier` | 0 Fehler | 0 Fehler | |
| `aschental_pumpstation_campaign_verifier` | 48/0 | 48/0 | |
| `field_standard_pads_verifier -- res://maps/satellite_crash_site.json` | 13/0 | 13/0 | |
| `field_fixtures_verifier -- res://maps/satellite_crash_site.json` | 50/0 | 50/0 | |
| `cliff_foot_verifier` | 55/0 | 55/0 | |
| `satellite_massif_verifier` | 7/8 | 7/8 | vorbestehend rot, gleiche acht Fehlzeilen (Massivzahlen vor der Klippenrevision) |
| `massif_landing_probe` | 37/4 (Exit 1) | 37/4 unverändert; nach Umstellung der Bodenprüfung auf den Marker 38/3 (Exit 1) | „Boden am Landepad“ jetzt grün; die drei Zeilen zur Plateau-Landung `(184,-2)` bleiben vorbestehend rot |
| `luftraum_satellit_probe` | 50/0 (Exit 0) | 59/0 (Exit 0) | neun Prüfungen mehr durch den Eintrag „Landefeld laut Marker (25,-22)“ |
| `spawn_alpha_footprint_maps_probe` (Bestandsaufnahme, Exit immer 0) | 14 gültig / 3 blockiert | 15 / 2 | blockiert bleiben die 8×8-Testkarten |

Der gerenderte Lauf (`--rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720`, `-- --beleg=<Ordner>`) bestand 48/0 und schrieb die Bilder unter `docs/qa/aschental_spawn_alpha_20261205/`:

- `aschental_spawn_alpha_anfangsansicht_1280x720.png`: Anfangsansicht des Einsatzes vor dem LZ-Klick. Rechts der Pumpstation liegt das leere graue Landefeld 01; der Marker trifft dort den Bildpunkt (1101, 418). Oben steht noch „Kartenausschnitt wird aufgebaut …“, links oben die Diagnosezeilen des Testlaufs. Die Satelliten-Absturzstelle liegt außerhalb des Bildes.
- `aschental_spawn_alpha_gelandet_1280x720.png`: Nach dem Klick auf den Marker steht die Entermesser auf dem Landefeld neben der Pumpstation, zwei Operatoren sind abgesetzt, die Schiffskarte meldet „Abgesetzt“.

Ein Vorher-Bild der alten Stelle wurde nicht erzeugt.

## Risiken / offene Punkte

- Der Fußweg zum Satelliten ist 14 Felder länger, zur Pumpstation 30 Felder länger als vom alten Marker. Wenn Björn den Einsatz näher am Satelliten beginnen lassen will, braucht es ein zweites Landedeck oder eine geebnete Fläche im Gelände (Variante 1); das kollidiert derzeit mit der laufenden Geländearbeit.
- Außerhalb der Kampagne starten die Teams von `satellite_crash_visit`, `benit_delivery`, `wreck_crater_salvage` und `satellite_recovery` jetzt am Landedeck. Händler liegt näher, Pumpstation weiter weg.
- `singleplayer_site.landing_pads` wird von `TerrainMapData` nicht durchgereicht; `satellite_massif_verifier` liest deshalb weiter `(7,11)` als Pad. Das ist vorbestehend und nicht Teil dieses Tasks.
- `massif_landing_probe` (Plateau-Landung) und `satellite_massif_verifier` sind nach der Klippenrevision veraltet rot; das braucht einen eigenen Task.
- `tools/orte_verschieben_a4.py:25` trägt `PAD = (7, 11)` fest ein; das Werkzeug wurde nicht geändert.
- Wegpunkt 2 der Patrouille `wreck_looter_route` auf `(-73,-7)` ist vom Boden aus nicht erreichbar (vorbestehend, betrifft `wreck_crater_salvage`).
- Der Kommentar in `gefechts_save_fortsetzen_verifier` („`spawn_alpha` liegt auf einem abgetrennten Geländeteil“) ist veraltet und war schon vorher falsch: Marker und Ziele liegen in derselben Komponente.
