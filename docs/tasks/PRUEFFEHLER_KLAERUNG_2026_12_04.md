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
- diese Task-Datei

## Lokale Prüfung

Godot 4.6.2 headless, Prüfer einzeln; Kampagnenprüfer mit `APPDATA` unter `%TEMP%\sb_*` und `SB_REVIEW2_USER_DIR`. Nachbarprüfer: `field_standard_pads_verifier`, `polisa_tripo_production_verifier`, `polisa_actual_station_collision_verifier`, `prop_scale_verifier`; für den Basispersonal-Owner die Basisprüfer laut Ergebnisabschnitt.

## Risiken / offene Punkte

- Parallel laufende Godot-Prozesse können Zeitlimits verfälschen; zeitabhängige Fehlschläge erst nach zweitem Lauf werten.
- Fall 3 hängt nach bisheriger Diagnose an Engine-Interna; eine belegbare Ursache braucht eventuell einen Debugbuild.

## Ergebnis

### Fall 1: `field_fixtures_verifier` – Prüfer veraltet

Vorher 140 Prüfungen, 11 Fehler, alle `FAIL: Polisa fixture <id> has a saved blocker` (infantry_counter, infantry_goods0/1, engineering_counter, engineering_goods1, engineering_rack, armor_counter, showcase_light/medium/heavy, supplies_counter). Der Prüfer las die generierte r09-Einrichtung aus `art/polisar_r09_20261114/layout_field_compiled.json` (Stand 38e88feff). Seit den Tripo-Originalläden (e64eb2178, fb4eff602) und der Tripo-Zentralhalle (d587f7ad9) entfernt `author_layout.py` diese Möbel (`add_original_shops`, `add_tripo_production_lobby`); die aktive Karte trägt `place_world.layout_revision = polisar_tripo_clinic`, deren Fakten `layout_tripo_clinic_compiled.json` keine generierten Möbel mehr enthalten. Die Befunde betrafen also Möbel, die es auf der Karte nicht mehr gibt; keine Kartenänderung.

Der Prüfer liest jetzt die Fakten der aktiven Revision und verlangt deren Übereinstimmung mit der Karte. Er prüft alle eingebauten Möbel der Station (Klinik und Verwaltung: zwei Terminals, fünf Betten, drei Schränke, ein Monitor) auf gespeicherte Sperren, verlangt für jedes Ladenzimmer ein Tripo-Originalmodul und behält die Zugangsprüfung aller fünf Läden. Die Höhenprüfungen für Theke und Bank gelten weiter für jede generierte Einrichtung, die eine künftige Revision wieder einführt. Nachher 119 Prüfungen, 0 Fehler. Nachbarn: `field_standard_pads_verifier` 130/0, `polisa_tripo_production_verifier` 35/0, `polisa_actual_station_collision_verifier` 0 Fehler, `prop_scale_verifier` 56/0.

### Fall 2: `base_personnel_runtime_verifier` – Prüfer veraltet, dazu ein kleiner echter Validierungsfehler

Vorher (Wegwerfprofil, unveränderter Stand) 61 PASS, sechs FAIL, danach Skriptfehler und Hänger bis zum Zeitlimit, keine Ergebniszeile:
`continue restores actual sleeping person and exclusive bed`, `unassigned-team pilot loadout survives checkpoint restore`, `wake frees sleeping person`, `continue retains actual positions/presence and identities`, `pilot loadout survives boarded refresh and second Continue`, `checkpoint accepts any actual roster person as pilot and other person as leader`, dann `SCRIPT ERROR: Invalid access to property or key 'base_personnel'`. Der Prüfer schrieb ohne Wächter in `user://`.

Ursachen, alle im Prüfer:
- Beide Testspeicherungen riefen `save_home_checkpoint` ohne `force`. Nach dem Startspeicher greift die Hex-Autosave-Drossel und meldet `{"ok":true,"unchanged":true,"throttled":true}` ohne Schreiben (`campaign_start_configuration.gd`, Kommentar „explicit saves bypass the interval only“). Daraus folgen die ersten fünf FAIL. Gleiches Muster nutzt bereits `campaign_housing_hex_verifier`.
- Mit `force` scheiterte die zweite Speicherung an `runtime_unavailable`: Direkt nach `base_unboard` meldet der Hex-Export `movement_save_pending_stop`; nach einem Simulationstick ist der Stand speicherbar. Der Prüfer wartet jetzt drei Ticks.
- Die Formatprüfungen setzten das abgeschaffte oberste Feld `base_personnel` mit freien Positionen und `fleet[0] == craft` voraus. Das heutige Hex-Format lehnt diesen Spiegel ab (`_validate_hex_payload`: `invalid_hex_checkpoint_mirror`). Alte Formate werden nicht migriert. Die Prüfungen laufen jetzt auf dem heutigen Format: gültiger Hex-Stand ohne Spiegel, abgelehnter Spiegel, Pilot-/Führertausch über `fleet[].pilot_id` und `hex_tactical.transport`, beschädigte Basisperson.

Die portierte Prüfung mit typfremdem Status (`status = 7`) brachte `_validate_hex_payload` zum Skriptfehler (`Invalid operands 'int' and 'String'`), statt die Datei abzulehnen. Echter, kleiner Fehler in `campaign_checkpoint_store.gd`: typfremder Status wird jetzt mit `invalid_hex_checkpoint_roster` abgelehnt. Der Export schreibt den Status immer als Text.

Nachher 68 PASS, `BASE_PERSONNEL failed=0`, Exit 0. Der Prüfer bricht ohne Wegwerfprofil über `review2_isolated_user_guard.gd` ab.

Nachbarn im Wegwerfprofil: `hex_base_personnel_owner_verifier` 68/0, `campaign_housing_hex_verifier` 44/0 (die `ERROR`-Zeilen zu Stellplatz 1 sind dessen absichtliche Negativprobe). Store-Nachbarn vorher und nachher gleich: `campaign_recruit_checkpoint_verifier` 98/0 (nur nachher), `gunner_checkpoint_20261128_verifier` 23/0 (nur nachher), `campaign_casualty_roster_verifier` 330/0, `main_legacy_checkpoint_verifier` PASS (braucht `POLISA_TEST_PROFILE`; ohne diese Variable meldet er `FAIL: isolated POLISA_TEST_PROFILE required`).

### Fall 3: `review_p2_resource_preload_verifier` – Engine-Rest des Threaded-Loaders, keine Änderung

Vorher 12 Läufe mit `--verbose` im Wegwerfprofil: jeder Lauf 5/0, in 3 von 12 Läufen `Leaked instance: RefCounted:<id> - Reference count: 0` und `WARNING: ObjectDB instances leaked at exit`. Kein Scriptpfad, keine Ressource.

Gegenprobe ohne Projektbesitzer (Probe außerhalb des Repos, lädt dieselben sieben GLBs aus `landscape_kulisse.gd`): `load_threaded_request` plus `load_threaded_get` 6 von 15 Läufen mit demselben Rest; vorher bis `THREAD_LOAD_LOADED` gepollt 2 von 15; synchrones `load()` 0 von 15. Der Rest entsteht damit im Threaded-Loader von Godot 4.6.2, nicht im Kulissen-Vorladebesitzer. Eine einfache Projektumgehung gibt es nicht, und ein Umbau auf synchrones Laden würde den Vorladezweck aufheben. Die genaue Engine-Klasse ist ohne Debugbuild nicht benannt; verdächtig ist ein interner `RefCounted`-Nachfahr ohne eigene Klassenregistrierung im Ladepfad (etwa das Ladetoken). Nächster Schritt: Godot-Debugbuild mit Instrumentierung der ObjectDB-Erzeugung im ResourceLoader oder Upstream-Fehlerbericht mit der Minimalprobe.
