# Drei offene Bedienfälle aus dem Kampagnen-Spieltest (04.12.2026)

## Ziel und Problem

Aus dem Kampagnen-Spieltest vom 01.12.2026 (Liste `docs/tasks/PLAYTEST_KAMPAGNE_2026_12_01.md` im Worktree `playtest-kampagne-20261201`, Vorrang 1) sind drei Bedienfälle offen:

1. **Schiffssprung beim Anflug:** Nach dem Laden der Einsatzkarte steht das eigene Schiff mitten auf der Karte. Beim Start des Landeanflugs verschwindet es und erscheint woanders.
2. **Befehl auf das Wrackfeld:** Ein Trupp hängt nach einem Bewegungsbefehl auf das Satelliten-/Wrackfeld fest.
3. **Rückweg in den laufenden Einsatz:** Aus Basis oder Sternkarte findet man nicht verlässlich zurück in den laufenden Einsatz.

## Ursache und Sinnhaftigkeit

Je Fall wird zuerst über den echten Kampagnenweg nachgestellt und gemessen, erst dann geändert. Ergebnisse stehen unten bei den Fällen.

## Umfang und Nicht-Ziele

- Umfang: je Fall ein Prüfer über den echten Spielweg (Basis → Orbit → Quantum → Anflug → `satellite_crash_site` → LZ → Absetzen) und, wo die Ursache eindeutig ist, eine kleine Korrektur an der zuständigen Stelle.
- Nicht-Ziele: keine Änderung an Karte, Anflugroute oder Landeplatzwahl; kein Umbau der Meta-Navigation; keine Änderung an Spielständen; keine Grafikfreigabe aus Headless-Läufen. Nicht angefasst werden `scripts/ui/mission_shell_hud.gd`, `scripts/meta/meta_layer_flow.gd` (paralleler Agent) und die Checkpoint-Dateien.

## Relevante Verträge und Dokumente

- `docs/dev/mission_interaction_point_contract.md` (Datenaufnahme, „Wrackfeld muss nicht betreten werden“)
- `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`, `docs/tasks/GM01_NEHMEN_WINDOWS_2026_12_04.md`
- `docs/dev/ui_native_design_contract.md` (Nachweis: Struktur und Bild getrennt)

## Zustandsbesitz

- **Fall 1:** Die Schiffslage besitzt der `TacticalController` mit `_cards` (Karte, Zustand, LZ) und `_drop_seq` (laufende Abwurffolge). `TerrainMap3DView` zeigt nur das Bild aus `dropship_visuals`. Die Korrekturen bleiben im Controller: in der Bildaufbereitung und in `_get_drop_staging_position()`, das ohne LZ den Haltepunkt des Kartenpfads liefert. Der Besitz ändert sich nicht.
- **Fall 2:** Die Bewegung besitzt `SimulationRoot` mit dem Hex-Bewegungsowner. `FireteamMovementController` plant die Etappen. Hier wurde nichts geändert. Der Besitz bleibt gleich.
- **Fall 3:** Den laufenden Einsatz besitzt `meta_layer_flow.gd` mit `_active_mission` und dem Ortsregister. Basis und Sternkarte senden nur Befehle. Geändert wurde nur die Verteilung der Basisbefehle in `homebase_screen.gd` (`_request_operation_from_base`): `open_location_view` für einen geladenen Ort wird dort zum vorhandenen `focus_location`. Der Besitz bleibt bei `meta_layer_flow.gd`. Ein künftiger Rückwegknopf darf nur `focus_location` des bestehenden Einsatzes auslösen und keinen neuen Einsatz starten.

## Gemeinsamer Prüfweg

`scripts/tests/playtest_bedienfaelle_landing_base.gd` nutzt den echten Kampagnenweg aus `pilot_stays_aboard_20261127_verifier.gd` mit einem Wegwerfprofil (`review2_isolated_user_guard`). Der LZ-Klick geht wie in `aschental_pumpstation_campaign_verifier.gd` neben das Standard-Landedeck (25,-22).

Grund: Der geerbte Klick auf `spawn_alpha` (7,11) scheitert seit der Aschental-Klippenrevision. Die Nachbarfelder liegen auf Höhe 2 und 3, deshalb meldet der Feldlandevertrag `footprint_blocked`. Derselbe Klick ist in `pilot_stays_aboard_20261127_verifier` vorbestehend rot (36/1).

## Fall 1: Schiff vor dem Anflug

Prüfer: `scripts/tests/playtest_schiff_anflug_sprung_probe.gd` (Schlusszeile `SCHIFF_ANFLUG_SPRUNG passed=N failed=M`).

Der Prüfer protokolliert je Bild Lage und Sichtbarkeit des Schiffs in der Hauptansicht. Er verweilt 180 Bilder auf der geladenen Karte, bevor die LZ gesetzt wird.

- **A:** Solange das Schiff vor dem Anflug sichtbar ist, liegt es nicht im Karteninneren. Als Rand gilt ein Band von 8 % des kleineren Kartenmaßes.
- **B:** Das Schiff springt nicht sichtbar. Zwischen zwei sichtbaren Bildern bewegt es sich höchstens 900 Welteinheiten, auch über kurzes Ausblenden hinweg. Zum Vergleich: Der Reiseflug schafft bei Tempo 4 bis zu 480 Einheiten je Bild.

Befund und Änderung: siehe Abschnitt Ergebnis.

## Fall 2: Befehl auf das Wrackfeld

Prüfer: `scripts/tests/playtest_wrackfeld_befehl_verifier.gd` (Schlusszeile `WRACKFELD_BEFEHL passed=N failed=M`).

Kartenauszug um den Datenmarker (-86,6): Südwestlich liegt ein Block aus 118 gesperrten Feldern mit `frontier_scene_solid`.

Ablauf und Prüfungen:

- **B:** Bewegungsbefehl vom Landedeck auf das Wrackfeld (-90,12), dann GO.
- **C:** Folgebefehl auf ein freies Nachbarfeld des Markers.
- **D:** Die Datenaufnahme ist danach bedienbar.
- **E/F:** Aus dem Nahbereich ein Bewegen- und ein Nehmen-Befehl auf das Wrackfeld (-88,7), jeweils mit Folgebefehl.

## Fall 3: Rückweg in den Einsatz

Prüfer: `scripts/tests/playtest_einsatz_rueckweg_verifier.gd` (Schlusszeile `EINSATZ_RUECKWEG passed=N failed=M`).

Ablauf:

1. Einsatzleiste „Heimatbasis“: Der Einsatz bleibt dieselbe Instanz und läuft weiter.
2. In der Basis: Gibt es einen sichtbaren, bedienbaren Knopf mit „Einsatz“ in Text oder Hinweis?
3. Basisleiste „Sternkarte“: dieselbe Frage dort.
4. Bestandsweg „Ansehen: <Ort>“: Führt er zur selben Instanz?

## Akzeptanzkriterien

- Fall 1: Vor dem Anflug steht kein sichtbares Schiff im Karteninneren. Beim Anflugstart springt das Schiff nicht sichtbar. Landung und Absetzen funktionieren weiter. Nachbarprüfer, die dieselbe Bildaufbereitung lesen, bleiben auf ihrem Ausgangswert.
- Fall 2: Ein Befehl auf das Hindernis macht den Trupp nicht dauerhaft bewegungsunfähig. Der Auftrag lässt sich vom erreichbaren Nachbarfeld bedienen.
- Fall 3: Aus Basis und Sternkarte führt ein sichtbarer, erkennbarer Weg in denselben laufenden Einsatz, ohne neuen Einsatz. Die Stelle dafür ist eine Produktentscheidung (siehe offene Punkte).

## Betroffene Dateien

- `scripts/tests/mission_tactical_sandbox_controller.gd`: Bildaufbereitung des Schiffs und Lage ohne LZ (Fall 1)
- `scripts/meta/homebase_screen.gd`: `open_location_view` → `focus_location` in `_request_operation_from_base` (Fall 3)
- `scripts/meta/singleplayer_region_map_presenter.gd`: trug die Übersetzung zwischenzeitlich (Commit `39b155679`); seit `4301a8553` wieder unverändert gegenüber `origin/main`
- `scripts/tests/playtest_bedienfaelle_landing_base.gd`, `playtest_schiff_anflug_sprung_probe.gd`, `playtest_schiff_ohne_lz_lage_verifier.gd`, `playtest_wrackfeld_befehl_verifier.gd`, `playtest_einsatz_rueckweg_verifier.gd` (neu)
- diese Task-Datei

## Lokale Prüfung

Je Prüfer: `<godot> --headless --path . -s res://scripts/tests/<name>.gd`. Dabei zeigen `APPDATA` und `SB_REVIEW2_USER_DIR` auf einen neuen `sb_*`-Ordner unter `%TEMP%`. Ohne diese Umgebung bricht der Wächter ab.

## Risiken und offene Punkte

- Fall 1: Der Anflugstart liegt weiter 3200 Einheiten vor der LZ im Karteninneren (siehe Ergebnis).
- Fall 3 braucht eine Produktentscheidung über die Stelle des Rückwegs (siehe Ergebnis).
- Der geerbte LZ-Klick auf `spawn_alpha` ist in mehreren Kampagnenprüfern vorbestehend rot. Das ist ein eigener Folgetask (Prüferziel oder Kartenpad).

## Ergebnis

### Fall 1: behoben (strukturell und im Bild geprüft)

Der Fall ist nachgestellt. Im Zustand `waiting` ohne LZ stand das Schiff in allen 180 Verweilbildern sichtbar bei (-2717, -1691), also im Karteninneren. Beim Anflugstart sprang es in einem Bild um 4202 Einheiten.

Ursache: `mission_tactical_sandbox_controller.gd`, Ersatzeintrag in `_build_mission_dropship_visual_entries`. Der Kartenpfad verbirgt den Rumpf für `waiting`/`to_mission` ohne LZ und liefert deshalb keinen Eintrag. Der Ersatzeintrag zeigte das Schiff trotzdem an `_get_drop_staging_position()`. Dort ist `_cards.lz_position` ohne LZ `Vector2.ZERO`, und die Distanz ist auf 3200 begrenzt.

Änderung: Der Ersatzeintrag entsteht nur noch bei laufender Abwurffolge, mit LZ oder in einem Zustand mit sichtbarem Rumpf. Damit gilt wieder die bestehende Regel „Waiting dropship stays offscreen“.

Prüfung:

- `playtest_schiff_anflug_sprung_probe`: vorher 41/2, nachher 43/0. Der größte Schritt im Anflug beträgt 640 Einheiten.
- Nachbarn: `task_160_tactical_playability_verifier` 12/10 → 13/9, `task_192_mission_map_npc_behavior_playability_smoke` 36/22 → 37/21. In beiden wird die Waiting-Prüfung grün, alle übrigen FAIL-Zeilen sind identisch. `task_311_dropship_lz_target_pick_accuracy_contract` bleibt 7/1 (identisch). `task_842` und `air_radar_marker_verifier` bleiben grün. `bugfix_dropship_mission_flow_verifier` meldet nur „Historical monolith superseded“ (vorbestehend).

Bildbeleg: Es gibt zwei sichtbare Läufe mit 1280×720, Vulkan und Forward+. Die Kamera zeigt jeweils vor dem LZ-Klick auf die alte Ersatzlage. Vorher ist der Rumpf mit Schatten oben in der Bildmitte zu sehen, der Lauf endet mit 42/2. Nachher ist an derselben Stelle kein Schiff, der Lauf endet mit 44/0. Die Bilder liegen nur lokal unter `%TEMP%/claude/.../scratchpad/playtest_belege/{vorher,nachher}/`.

Nacharbeit: Ohne LZ rechnete `_get_drop_staging_position()` weiter mit `_cards.lz_position = Vector2.ZERO`. Davon lasen der veröffentlichte Schiffskontext, die 2D-Planmarke, `_get_air_asset_position()` (Luftziel-Status und Rückmeldungseffekte) und das Abflugziel. Jetzt liefert die Funktion ohne LZ den Haltepunkt der gewählten Karte (`_get_mission_dropship_hold_position`), also dieselbe Lage wie der Kartenpfad für `waiting`. Mit LZ bleibt die Rechnung unverändert. Die Abwurffolge rechnet weiter mit ihrer eigenen LZ (`_get_drop_sequence_staging_position`); der Anflug beginnt also wie bisher. Prüfer `playtest_schiff_ohne_lz_lage_verifier`: vorher 4/4, nachher 8/0.

Folgeauftrag Abflugstrecke ohne LZ: Ein Schiff im Zustand `to_fob`/`to_homebase` ohne LZ zielt im Controller jetzt auf den Haltepunkt. Der Kartenpfad (`_get_mission_dropship_card_target_position`, `to_fob`) zielt dagegen auf die ungekappte Staging-Lage vom Haltepunkt aus (auf `satellite_crash_site` rund (-47804, -50535), weit außerhalb der Karte). Beide Wege nutzen auch mit LZ unterschiedliche Abstände (gekappt 720–3200 gegen 1,8 × Kartenmaß). Ablauf: wartendes Schiff ohne LZ → Rückzug oder Heimflug → Anflugpfeil und Rückmeldungen zeigen auf den Haltepunkt, die Kartenbewegung läuft zur fernen Staging-Lage. Das zu vereinheitlichen ändert die Abflugroute und gehört in einen eigenen Task.

Offen: Die Anflugfolge beginnt weiter 3200 Einheiten vor der LZ und damit im Inneren der großen Karte. Das Schiff taucht dort auf, springt aber nicht. Ein Start am Kartenrand wäre eine Änderung der Anflugroute (`DROP_OFFMAP_MAX_DISTANCE`) und gehört in einen eigenen Task.

### Fall 2: auf dem aktuellen Stand nicht nachstellbar

`playtest_wrackfeld_befehl_verifier` 54/0. Geprüft wurden:

- Bewegen vom Landedeck auf (-90,12) im Wrackfeld: Der Trupp kommt am Rand bei (-88,16) zur Ruhe.
- Folgebefehl und Datenaufnahme vom Nachbarfeld: funktionieren.
- Bewegen und Nehmen aus dem Nahbereich auf (-88,7): Der Trupp kommt bei (-88,6) zur Ruhe, Folgebefehle greifen.

Seit dem Spieltest kamen `ed3701b1f` (Hüllenausweg beim Neuerteilen, 03.12.) und `ad05796a2` (blockierte Nehmen-Etappen, 04.12.) hinzu. Welcher davon den Fall behoben hat, ist nicht belegt.

Nicht geprüft:

- ein Trupp mit mehr als einer Person am Boden (der Pilot bleibt an Bord)
- ein bereits festhängender Spielstand (keiner liegt vor)

Code wurde nicht geändert.

### Fall 3: teilweise behoben, Rest ist Produktentscheidung

`playtest_einsatz_rueckweg_verifier`: vorher 46/3, nachher 47/2.

Befunde:

- Die Einsatzleiste „Heimatbasis“ blendet den Einsatz aus. Er läuft als dieselbe Instanz weiter.
- In der Basis gibt es keinen sichtbaren Knopf zurück in den Einsatz. Der alte `MissionNavButton` ist im abgeschalteten Altpanel unsichtbar.
- Die Basisleiste „Sternkarte“ öffnet eine in die Basis eingebettete Sternkarte (`RegionMap`). Dort steht „Ansehen: Aschental“.
- Dieser Knopf blieb wirkungslos: `open_location_view` wird von `homebase_screen.gd` (`_request_operation_from_base`) nicht weitergeleitet.

Änderung: `homebase_screen.gd` (`_request_operation_from_base`) übersetzt `open_location_view` für geladene Orte in das vorhandene `focus_location`. Dieselbe Einsatzinstanz und dieselbe Uhr erscheinen wieder (D grün). Vorher lehnte der Sammelzweig `_:` die Operation mit `unknown_operation` („Aktion nicht verfügbar“) ab.

Der Prüfer führt B und C als `OFFEN (Produktentscheidung)` und nicht als Fehlschlag. Schlusszeile: `EINSATZ_RUECKWEG passed=47 failed=0 offen=2`, Exit-Code 3, solange etwas offen ist.

Rot bleiben B und C: Weder Basis noch Sternkarte bieten einen als „Einsatz“ erkennbaren Rückweg. Wo er sitzen soll, ist offen.

Nachbarn, deren FAIL-Zeilen vor und nach der Änderung identisch sind:

- `homebase_shell_verifier` 106/0
- `star_map_o9_verifier` 222/0
- `orbit_quantum_entry_verifier` 6/8 (vorbestehend)
- `playtest_20261109_campaign_views_verifier` (vorbestehend rot)
