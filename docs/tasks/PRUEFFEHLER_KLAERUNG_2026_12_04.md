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

### Fall 3: `review_p2_resource_preload_verifier` – Engine-Rest des Threaded-Loaders, keine Änderung

Vorher 12 Läufe mit `--verbose` im Wegwerfprofil: jeder Lauf 5/0, in 3 von 12 Läufen `Leaked instance: RefCounted:<id> - Reference count: 0` und `WARNING: ObjectDB instances leaked at exit`. Kein Scriptpfad, keine Ressource.

Gegenprobe ohne Projektbesitzer (Probe außerhalb des Repos, lädt dieselben sieben GLBs aus `landscape_kulisse.gd`): `load_threaded_request` plus `load_threaded_get` 6 von 15 Läufen mit demselben Rest; vorher bis `THREAD_LOAD_LOADED` gepollt 2 von 15; synchrones `load()` 0 von 15. Der Rest entsteht damit im Threaded-Loader von Godot 4.6.2, nicht im Kulissen-Vorladebesitzer. Eine einfache Projektumgehung gibt es nicht, und ein Umbau auf synchrones Laden würde den Vorladezweck aufheben. Die genaue Engine-Klasse ist ohne Debugbuild nicht benannt; verdächtig ist ein interner `RefCounted`-Nachfahr ohne eigene Klassenregistrierung im Ladepfad (etwa das Ladetoken). Nächster Schritt: Godot-Debugbuild mit Instrumentierung der ObjectDB-Erzeugung im ResourceLoader oder Upstream-Fehlerbericht mit der Minimalprobe.
