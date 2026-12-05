# Klärung von drei offenen Prüffehlern (04.12.2026)

## Ziel / Problem

Die Übergabe vom 04.12.2026 nennt drei rote Prüfer nur in Worten. Je Fall wird der Prüfer bestimmt, auf dem unveränderten Stand ausgeführt und entschieden, ob er veraltet ist oder einen echten Fehler zeigt.

1. Elf Polisa-Blockerbefunde im Requisitenlauf: `scripts/tests/field_fixtures_verifier.gd` (Belege `docs/tasks/GM01_NEHMEN_WINDOWS_2026_12_04.md`, `E:/sb-verification-20261204/polisa-fixture-baseline/baseline.log`).
2. Sechs Fehler im älteren Kampagnen-Continue-Prüfer: `scripts/tests/base_personnel_runtime_verifier.gd` (Beleg `docs/tasks/REVIEW_HOME_MISSION_CREW_HANDOFF_2026_12_03.md`, `E:/sb-verification-20261203/sb_base_personnel_e48377430_20261203/pristine.log`).
3. Sporadisch zurückbleibende Objektinstanz im Ressourcen-Ladetest: `scripts/tests/review_p2_resource_preload_verifier.gd` (Beleg `docs/tasks/REVIEW_P8_REFCOUNT_EXIT_DIAG_2026_12_03.md`).

## Sinnhaftigkeit / Ursache

Rote Prüfer, die bekannt rot bleiben, verdecken neue Fehler. Jede geänderte Erwartung braucht einen Beleg aus Task, Vertrag oder Commit; ein echter Fehler wird an der zuständigen Stelle behoben.

## Umfang und Nicht-Ziele

- Umfang: die drei Prüfer, ihre Diagnose und kleine Korrekturen am Prüfer oder an der zuständigen Stelle.
- Nicht-Ziele: keine Migration alter Spielstandsformate (Projektentscheidung: alte Stände verfallen), keine gelockerten Schwellen, keine Kartenänderung ohne eindeutigen Datenfehler, keine Änderungen an den parallel bearbeiteten Dateien (`atomic_file_writer.gd`, `mission_shell_hud.gd`, `map_editor.gd`, `editor_extern_undo.gd`, `meta_layer_flow.gd`, `campaign_save_projection.gd`, `campaign_active_checkpoint_store.gd`, `hex_checkpoint_transaction.gd`, `scripts/mission/*checkpoint*`, `mission_tactical_sandbox_controller.gd`).

## Relevante Contracts / Dokumente

- `docs/tasks/POLISAR_TRIPO_PRODUKTIONSKANDIDAT_2026_12_04.md`, `docs/tasks/POLISAR_ORIGINAL_LAEDEN_2026_12_03.md` (Läden und Lobby ersetzen die generierte Einrichtung)
- `docs/tasks/REVIEW_HOME_MISSION_CREW_HANDOFF_2026_12_03.md`, `docs/tasks/SP1_KAMPAGNE_ERSETZEN_2026_12_04.md`
- `docs/tasks/REVIEW_P8_REFCOUNT_EXIT_DIAG_2026_12_03.md`, `docs/dev/performance_warning_gate.md`
- `scripts/tests/review2_isolated_user_guard.gd` (Wegwerfprofil)

## Akzeptanzkriterien

- Je Fall: Ergebnis vorher und nachher wörtlich, Urteil mit Beleg.
- Veraltete Prüfer prüfen danach dieselbe Absicht am heutigen Vertrag; keine Prüfung entfällt ohne Beleg.
- Prüfer, die Kampagnenstände schreiben, laufen nur im Wegwerfprofil und brechen ohne dieses ab.
- Fall 3: Häufigkeit über mindestens zehn Läufe; ohne belegte Ursache keine Änderung.

## Betroffene Dateien

- `scripts/tests/field_fixtures_verifier.gd`
- `scripts/tests/base_personnel_runtime_verifier.gd`
- `scripts/meta/campaign_checkpoint_store.gd` (Ablehnung typfremder Werte, Fall 2)
- `scripts/tests/review_p8_threaded_loader_leak_probe.gd` (Minimalprobe, Fall 3)
- diese Task-Datei

## Lokale Prüfung

Godot 4.6.2 headless, Prüfer einzeln; Kampagnenprüfer mit `APPDATA` unter `%TEMP%\sb_*` und `SB_REVIEW2_USER_DIR`. Nachbarprüfer: `field_standard_pads_verifier`, `polisa_tripo_production_verifier`, `polisa_actual_station_collision_verifier`, `prop_scale_verifier`, `polisa_original_shops_verifier`, `polisa_additional_shops_verifier`; für den Basispersonal-Owner die Basisprüfer laut Ergebnisabschnitt.

## Risiken / offene Punkte

- Parallel laufende Godot-Prozesse können Zeitlimits verfälschen; zeitabhängige Fehlschläge erst nach zweitem Lauf werten.
- Fall 3 hängt nach bisheriger Diagnose an Engine-Interna; eine belegbare Ursache braucht eventuell einen Debugbuild.
- `polisa_station_craft_runtime.gd:4,21` liest die Landeplätze aus `layout_field_compiled.json` (r09), nicht aus der aktiven Revision `layout_tripo_clinic_compiled.json`. Heute stimmen die Landeplätze überein; ändert eine Revision die Plätze, laufen beide auseinander.
- Die Hex-Autosave-Drossel meldet `{"ok":true,"unchanged":true,"throttled":true}` (`campaign_start_configuration.gd:406`), auch wenn sich der Stand seit dem letzten Schreiben geändert hat. `unchanged` ist dort also „nicht geschrieben“, nicht „gleich“. Aufrufer, die daraus „nichts zu tun“ schließen, liegen falsch.
- Die alte Prüfung „malformed optional base position rejects restore“ hat in diesem Prüfer keinen Ersatz, weil Basispersonen im Hex-Format keine eigene Position mehr tragen; die Position steht in `hex_tactical.ground.units[].grid`. Abdeckung anderswo: `hex_ground_save_state_verifier` prüft auf Ground-Ebene doppelte Belegung, fremde Karte, unbekanntes Schema, ungültige Segmentzeiten und Durchgangskonflikte; `mission_actor_checkpoint_verifier:17` prüft abweichende Akteursposition; `local_flight_fleet_checkpoint_verifier:24` eine Flugposition außerhalb der Karte. Keinen Prüfer gefunden, der ein typfremdes oder kartenfremdes `grid` über `validate_payload`/`prepare_hex_checkpoint_restore` ablehnen lässt. Lücke, eigener Task nötig.

## Folgetask: Typvergleiche in `hex_checkpoint_transaction.gd`

`validate_shape` vergleicht in Zeile 62 (`state.schema != SCHEMA`), 66 (`ground.schema`, `movement.schema`, `map_id`, `tick`), 67 (`base_personnel.version != 2`) und 69 (`frame.topology`) ohne Typvorlauf; typfremde Werte (etwa `schema = 5`) brechen mit `Invalid operands` ab, statt mit `invalid_hex_checkpoint_version`/`_context`/`invalid_hex_base_version`/`invalid_hex_grid_frame` abzulehnen. Diese Prüfung läuft im Store vor der hier behobenen Statusprüfung (`_validate_hex_payload` ruft zuerst `validate_shape`). Die Datei war in diesem Task gesperrt; Härtung samt Testfällen als eigener Task, gleiche Regel: Typvorlauf, kein Umwandeln, Exportwege nennen.

## Ergebnis

### Fall 1: `field_fixtures_verifier` – Prüfer veraltet

Vorher 140 Prüfungen, 11 Fehler, alle `FAIL: Polisa fixture <id> has a saved blocker` (infantry_counter, infantry_goods0/1, engineering_counter, engineering_goods1, engineering_rack, armor_counter, showcase_light/medium/heavy, supplies_counter). Der Prüfer las die generierte r09-Einrichtung aus `art/polisar_r09_20261114/layout_field_compiled.json` (Stand 38e88feff). Seit den Tripo-Originalläden (e64eb2178, fb4eff602) und der Tripo-Zentralhalle (d587f7ad9) entfernt `author_layout.py` diese Möbel (`add_original_shops`, `add_tripo_production_lobby`); die aktive Karte trägt `place_world.layout_revision = polisar_tripo_clinic`, deren Fakten `layout_tripo_clinic_compiled.json` keine generierten Möbel mehr enthalten. Die Befunde betrafen also Möbel, die es auf der Karte nicht mehr gibt; keine Kartenänderung.

Der Prüfer liest jetzt die Fakten der aktiven Revision und verlangt deren Übereinstimmung mit der Karte. Er prüft alle eingebauten Möbel der Station (Klinik und Verwaltung: zwei Terminals, fünf Betten, drei Schränke, ein Monitor) auf gespeicherte Sperren, verlangt für jedes Ladenzimmer ein Tripo-Originalmodul und behält die Zugangsprüfung aller fünf Läden. Die Höhenprüfungen für Theke und Bank laufen nur über `furniture` der aktiven Revision; `polisar_tripo_clinic` enthält keine generierten Möbel, die Prüfungen greifen heute also nicht und erst wieder, wenn eine künftige Revision generierte Theken oder Bänke einführt. Nachher 119 Prüfungen, 0 Fehler.

Nacharbeit (Ladensperren): Der Umbau hatte die Prüfung der Ladensperren mit entfernt, denn die kompilierten Fakten tragen keine `blocked_cells` mehr (`build_candidate.py`). Der Prüfer liest jetzt zusätzlich die unkompilierte Quelle `art/polisar_r09_20261114/layout_tripo_clinic.json` (Revision muss zur Karte passen) und verlangt: jedes `blocked_cells`-Feld der fünf Läden, das in der Karte eine Kachel hat, ist nicht begehbar; die Rechtecke `administration.blockers` und `medical.blockers` werden vollständig geprüft (jedes Hexfeld, das ein Rechteck nach demselben Trenntest wie der Kompilierer schneidet). Von 647 gespeicherten Ladenfeldern haben 608 eine Kachel in der Karte, alle gesperrt; 39 liegen außerhalb des Kachelbestands und werden nur gezählt. Ein Selbsttest setzt im Speicher ein Infanteriefeld begehbar und erwartet, dass die Prüfung genau dieses Feld meldet. Ergebnis vorher `FIELD_FIXTURES checks=119 failures=0`, nachher `FIELD_FIXTURES checks=129 failures=0` (Infanterie 169, Panzerung 142, Versorgung 91, Technik 127, Fracht 79 Felder; Verwaltung 118, Klinik 130; Selbsttest rot für `(31, -109)`). Karte und Layoutdateien unverändert. Ladennachbarn nach der Nacharbeit: `polisa_original_shops_verifier` `ORBIT_QUANTUM_FLOW passed=45 failed=0`, `polisa_additional_shops_verifier` `ORBIT_QUANTUM_FLOW passed=38 failed=0`. Nachbarn: `field_standard_pads_verifier` 130/0, `polisa_tripo_production_verifier` 35/0, `polisa_actual_station_collision_verifier` 0 Fehler, `prop_scale_verifier` 56/0.

### Fall 2: `base_personnel_runtime_verifier` – Prüfer veraltet, dazu ein kleiner echter Validierungsfehler

Vorher (Wegwerfprofil, unveränderter Stand) 61 PASS, sechs FAIL, danach Skriptfehler und Hänger bis zum Zeitlimit, keine Ergebniszeile:
`continue restores actual sleeping person and exclusive bed`, `unassigned-team pilot loadout survives checkpoint restore`, `wake frees sleeping person`, `continue retains actual positions/presence and identities`, `pilot loadout survives boarded refresh and second Continue`, `checkpoint accepts any actual roster person as pilot and other person as leader`, dann `SCRIPT ERROR: Invalid access to property or key 'base_personnel'`. Der Prüfer schrieb ohne Wächter in `user://`.

Ursachen, alle im Prüfer:
- Beide Testspeicherungen riefen `save_home_checkpoint` ohne `force`. Nach dem Startspeicher greift die Hex-Autosave-Drossel und meldet `{"ok":true,"unchanged":true,"throttled":true}` ohne Schreiben (`campaign_start_configuration.gd`, Kommentar „explicit saves bypass the interval only“). Daraus folgen die ersten fünf FAIL. Gleiches Muster nutzt bereits `campaign_housing_hex_verifier`.
- Mit `force` scheiterte die zweite Speicherung an `runtime_unavailable`: Direkt nach `base_unboard` meldet der Hex-Export `movement_save_pending_stop`; nach einem Simulationstick ist der Stand speicherbar. Der Prüfer wartet jetzt drei Ticks.
- Die Formatprüfungen setzten das abgeschaffte oberste Feld `base_personnel` mit freien Positionen und `fleet[0] == craft` voraus. Das heutige Hex-Format lehnt diesen Spiegel ab (`_validate_hex_payload`: `invalid_hex_checkpoint_mirror`). Alte Formate werden nicht migriert. Die Prüfungen laufen jetzt auf dem heutigen Format: gültiger Hex-Stand ohne Spiegel, abgelehnter Spiegel, Pilot-/Führertausch über `fleet[].pilot_id` und `hex_tactical.transport`, beschädigte Basisperson.

Die portierte Prüfung mit typfremdem Status (`status = 7`) brachte `_validate_hex_payload` zum Skriptfehler (`Invalid operands 'int' and 'String'`), statt die Datei abzulehnen. Echter, kleiner Fehler in `campaign_checkpoint_store.gd`: typfremder Status wird jetzt mit `invalid_hex_checkpoint_roster` abgelehnt. Der Export schreibt den Status immer als Text.

Nacharbeit (typfremde Vergleiche im Store): GDScript 4.6.2 bricht `==`/`!=` zwischen Text, Zahl, Wahrheitswert und Liste mit `Invalid operands` ab (Probe; nur `null` gegen `bool` ist harmlos). Je genannter Stelle ein Testfall im Prüfer:
- Zeile 412 `home` und `pilot` im Transport sowie Zeile 421 (`gunner == pilot`): nicht erreichbar. `validate_shape` → `_valid_transport` (`hex_checkpoint_transaction.gd`) läuft vorher und lehnt typfremde Werte mit `invalid_hex_transport` ab. Testfälle grün ohne Änderung.
- Zeile 412 `fleet[].pilot_id` als Zahl: Skriptfehler, jetzt `invalid_hex_checkpoint_transport`.
- Zeile 146 `craft.definition.craft_type` als Zahl: Skriptfehler, jetzt `invalid_campaign_craft`.
- Zeile 340 `lost_craft[].definition.craft_type` als Zahl (erreichbar über 146, wenn das Hauptschiff kein Landungsschiff ist): Skriptfehler, Ergebnis war zufällig schon eine Ablehnung; jetzt ohne Skriptfehler `false` → `invalid_campaign_craft`.
- Zeile 351 `receipt.side` als Text (erreichbar über Zeile 236): Skriptfehler, Ergebnis zufällig `false`; jetzt ohne Skriptfehler `false`.
- Zusätzlich gleiches Muster in Zeile 96 (`schema_version` als Text): Skriptfehler, jetzt `invalid_checkpoint`.

Keine Umwandlung; nur ein Typvorlauf vor dem bestehenden Vergleich. Kein vom Spiel geschriebener Stand trifft die neuen Ablehnungen: `schema_version` schreibt nur `singleplayer_runtime_adapter.gd:2467` als Zahl 1 (nach JSON Gleitkomma, weiter zugelassen); `fleet[].pilot_id` schreibt `campaign_start_configuration.gd:339/349` per `String(...)`, der Ersatzwert aus `craft.pilot_id` ist durch Zeile 146 schon Text; `craft_type` wird überall als Text geschrieben (`aircraft_manager.gd:40,49`, `singleplayer_supply_state.gd:2579`, `campaign_start_configuration.gd:167`, `explorable_homebase.gd:892`); `side` schreibt nur `singleplayer_campaign_state.gd:540` als `true`, andere Quittungen haben kein `side` (`null`, wie vorher `false`).

Vorher (neue Testfälle, Store unverändert): `BASE_PERSONNEL failed=3` mit fünf `SCRIPT ERROR` in `campaign_checkpoint_store.gd:96, 412, 146, 340, 351`. Nachher 75 PASS, `BASE_PERSONNEL failed=0`, kein Skriptfehler, Exit 0. Store-Nachbarn nachher im Wegwerfprofil: `CAMPAIGN_CASUALTY_ROSTER passed=330 failed=0`, `MAIN_LEGACY_CHECKPOINT_PASS`, `CAMPAIGN_RECRUIT_CHECKPOINT passed=98 failed=0`, `GUNNER_CHECKPOINT checks=23 failures=0 passed=23`, `CAMPAIGN_CRAFT_LOSS_LOAD passed=21 failed=0`, `CAMPAIGN_CRAFT_LOSS_SAVE passed=17 failed=0`, `benit_checkpoint_20261202_verifier` `CAMPAIGN_FIVE_CHAIN: 69/0`.

Erster Durchgang: nachher 68 PASS, `BASE_PERSONNEL failed=0`, Exit 0. Der Prüfer bricht ohne Wegwerfprofil über `review2_isolated_user_guard.gd` ab.

Nachbarn im Wegwerfprofil: `hex_base_personnel_owner_verifier` 68/0, `campaign_housing_hex_verifier` 44/0 (die `ERROR`-Zeilen zu Stellplatz 1 sind dessen absichtliche Negativprobe). Store-Nachbarn vorher und nachher gleich: `campaign_recruit_checkpoint_verifier` 98/0 (nur nachher), `gunner_checkpoint_20261128_verifier` 23/0 (nur nachher), `campaign_casualty_roster_verifier` 330/0, `main_legacy_checkpoint_verifier` PASS (braucht `POLISA_TEST_PROFILE`; ohne diese Variable meldet er `FAIL: isolated POLISA_TEST_PROFILE required`).

### Fall 3: `review_p2_resource_preload_verifier` – Engine-Rest des Threaded-Loaders, keine Änderung

Vorher 12 Läufe mit `--verbose` im Wegwerfprofil: jeder Lauf 5/0, in 3 von 12 Läufen `Leaked instance: RefCounted:<id> - Reference count: 0` und `WARNING: ObjectDB instances leaked at exit`. Kein Scriptpfad, keine Ressource.

Gegenprobe ohne den Kulissen-Vorladebesitzer (`scripts/tests/review_p8_threaded_loader_leak_probe.gd`, Modus über `SB_PROBE_MODE`; lädt dieselben sieben GLBs aus `landscape_kulisse.gd`). Die Probe ist ein `SceneTree`-Skript im Projekt; Godot lädt dabei die Projekt-Autoloads, darunter `SceneLoadingService`. Sie ist also nicht „ohne Projektcode“; der Schluss beruht auf dem Vergleich der drei Lademodi bei gleichen Autoloads: `load_threaded_request` plus `load_threaded_get` 6 von 15 Läufen mit demselben Rest; vorher bis `THREAD_LOAD_LOADED` gepollt 2 von 15; synchrones `load()` 0 von 15. Der Rest entsteht damit im Threaded-Loader von Godot 4.6.2, nicht im Kulissen-Vorladebesitzer. Eine einfache Projektumgehung gibt es nicht, und ein Umbau auf synchrones Laden würde den Vorladezweck aufheben. Die genaue Engine-Klasse ist ohne Debugbuild nicht benannt; verdächtig ist ein interner `RefCounted`-Nachfahr ohne eigene Klassenregistrierung im Ladepfad (etwa das Ladetoken). Nächster Schritt: Godot-Debugbuild mit Instrumentierung der ObjectDB-Erzeugung im ResourceLoader oder Upstream-Fehlerbericht mit der Minimalprobe.
