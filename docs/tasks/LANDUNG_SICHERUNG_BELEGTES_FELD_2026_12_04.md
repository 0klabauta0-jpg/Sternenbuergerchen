# 360-Sicherung nach der Landung vergibt kein belegtes Feld

## Ziel / Problem

Nach einer Kampagnenlandung am Handelsaußenposten (`outpost_recovery`) bekommt der Pilot von der automatischen 360-Sicherung das Feld (77, 29). Im Bodenstand gilt dieses Feld als belegt. Sein Bewegungsauftrag bleibt in `waiting_reservation`/`target_occupied` stehen. Speichern über das Escape-Menü meldet dann dauerhaft `mission_movement_pending`, und der Autosave scheitert alle 30 s, bis der Spieler selbst einen Befehl gibt.

Ziel: Die Sicherung vergibt kein Feld, das belegt oder reserviert ist. Gibt es kein freies Feld, bleibt der Soldat mit Halten stehen und hat keinen offenen Bewegungsauftrag.

## Sinnhaftigkeit / Ursache

`mission_tactical_sandbox_controller.gd: _issue_fireteam_post_drop_360_security_positions` wählt das Ziel über `_resolve_post_drop_cover_position` (Deckungsfelder, Abstand zu bereits vergebenen Punkten) und prüft es mit `_post_drop_reachable_position` nur auf Begehbarkeit und Bodenkomponente (Nachbesserung A4, 29.11.). Die Bewegung (`hex_movement_command_runtime.gd`, Planung um Z.304–348) sperrt aber zusätzlich Schiffsmaske, Aufnahmefelder und stehende Einheiten. Ein solches Ziel wird nie erreicht.

Ursache eingegrenzt (Lauf red2_4, 04.12., Diagnose im Verifier): Das Ziel des Piloten (77, 29) liegt in der Schiffsmaske des gelandeten Fahrzeugs (`"in_ship_mask": true`, 247 Maskenfelder, kein Aufnahmefeld, kein anderer Halter). Die 360-Sicherung vergibt Felder unter dem eigenen Landungsschiff.

## Zustandsbesitz

Unverändert. Der Taktik-Controller erzeugt den Sicherungsbefehl und liest dafür nur. Die Schiffsmaske kommt von seinem eigenen `get_ground_ship_blocked_cells`, Belegung und Aufnahmefelder kommen aus `SimulationRoot.get_hex_ground_planning_snapshot()`. Kein neuer Zustand, keine zweite Wahrheit.

## Umfang

- `_post_drop_reachable_position`: Zielfeld und Ersatzfelder nur, wenn sie nicht in der Schiffsmaske, nicht Aufnahmefeld, nicht von einer anderen Einheit belegt und nicht schon einem anderen Mitglied derselben Sicherung zugewiesen sind. Sonst gilt wie bisher Halten am Anker.

## Nicht-Ziele

- Keine Änderung an `_build_mission_dropship_visual_entries` oder `_get_drop_staging_position` (parallel auf anderem Zweig).
- Keine Änderung an der Hex-Bewegung oder an Kartendaten.

## Relevante Verträge und Dokumente

`docs/gelaende/a4-schritt4-bericht-20261129.md` (A4: unerreichbare Sicherungsziele), `docs/tasks/GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md`.

## Akzeptanzkriterien

1. Echte Landung am Handelsaußenposten ohne Spielerbefehl: Speichern über das Escape-Menü gelingt innerhalb von 30 s.
2. Kein Sicherungsmitglied hat danach einen Bewegungsauftrag mit `target_occupied`.
3. Bestehende Prüfer zur 360-Sicherung unverändert.

## Betroffene Dateien

- `scripts/tests/mission_tactical_sandbox_controller.gd` (nur `_issue_fireteam_post_drop_360_security_positions` und `_post_drop_reachable_position`)
- `scripts/tests/gefechts_save_fortsetzen_verifier.gd` (Prüffall, Behelf entfernt)

## Lokale Prüfung

Mit Wegwerfprofil: `gefechts_save_fortsetzen_verifier`. Regression: `air_arrival_circle_verifier`, `task_111_verifier`, `task_160_tactical_playability_verifier`, `playtest_20261109_satellite_recovery_verifier`.

## Risiken / offene Punkte

- Die Belegung ist ein Stand zum Zeitpunkt des Befehls. Betritt später eine andere Einheit das Feld, wartet der Auftrag wie bisher (die Bewegung lenkt bei unpassenden Haltern um).

## Nachweis

Alle Läufe headless mit Wegwerfprofil (`APPDATA` unter `%TEMP%\sb_*`, `SB_REVIEW2_USER_DIR`), Godot 4.6.2.

| Verifier | vorher | nachher |
|---|---|---|
| `gefechts_save_fortsetzen_verifier` | red2_4 (04.12.): `FAIL: nach der Landung ohne Spielerbefehl ist Speichern ueber das Spielmenue moeglich (mission_movement_pending)` | green2_3 (05.12.): `=== RESULTS: 74 passed, 0 failed ===`, `GEFECHTS_SAVE_LANDING_SAVE result={ "ok": true, ... }` |
| `air_arrival_circle_verifier` | `AIR_ARRIVAL_CIRCLE passed=102 failed=9` | `AIR_ARRIVAL_CIRCLE passed=102 failed=9`, dieselben Fehlzeilen |
| `task_111_verifier` | `=== RESULTS: 33 passed, 0 failed ===` | `=== RESULTS: 33 passed, 0 failed ===` |
| `task_160_tactical_playability_verifier` | `=== RESULTS: 12 passed, 10 failed ===` | `=== RESULTS: 12 passed, 10 failed ===`, dieselben Fehlzeilen |
| `playtest_20261109_satellite_recovery_verifier` | `SATELLITE_RECOVERY: 40 passed, 7 failed` | `SATELLITE_RECOVERY: 40 passed, 7 failed`, dieselben Fehlzeilen |

Die roten Zeilen der drei Nachbarprüfer bestehen schon auf dem unveränderten Stand (Vergleich der sortierten FAIL-Zeilen vorher/nachher).
