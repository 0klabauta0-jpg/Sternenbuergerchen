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

(wird nach der Prüfung ergänzt)
