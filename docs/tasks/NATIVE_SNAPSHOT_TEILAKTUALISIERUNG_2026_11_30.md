# Folge-Task · Nativen Navigations-Snapshot ohne Vollneuaufbau aktualisieren

**Status 30.11.2026:** geplant, nicht begonnen. Entstanden aus Reviewfix P2b (`RF_P2_ERREICHBARKEIT_2026_11_30.md`, Abschnitt P2b).

## Ziel / Problem
Jede Änderung von `TerrainRegistry.get_revision()` – auch eine reine Deckungs-, Sicht- oder Objekthöhenänderung – macht den nativen Terrain-Snapshot ungültig. Die nächste Wegsuche baut ihn synchron im Hauptthread neu. Gemessen auf `satellite_crash_site` (131.072 Felder): gesamter Tick 1189 bzw. 1305 ms, davon ~1193 ms Extraktion, ~57 ms native Kanten, ~41 ms Laden (Probe C4b in `scripts/tests/connectivity_cold_tick_probe.gd`, Rechnerlast 76–97 % durch fremde Läufe).

## Ursache
`native_navigation.gd::_load_terrain` extrahiert je Kachel Begehbarkeit, Deckung, Sichtblockade, Höhe, Standhöhe/Rampen, Objekthöhe und Oberflächenkosten. Deckung und Sicht gehen produktiv in die Kosten ein (`native_costs.cpp` cover_aware/exposure/clearance; `fireteam_movement_controller.gd` setzt `navigation_cover_aware` für Fireteam-Etappen). Eine Entkopplung über eine reduzierte Revision ist deshalb fachlich falsch; nötig ist eine Aktualisierung ohne Vollneuaufbau.

## Umfang (Optionen, Auswahl im Task)
1. Kernel-API `update_cells` für Deckung/Sicht/Objekthöhe einzelner Zellen; die Registry liefert die geänderten Zellen über einen eigenen Änderungszeitstempel (nicht `get_dirty_grid_positions`, das andere Verbraucher leeren).
2. Extraktion im Worker auf stabiler Kopie mit atomarem Austausch; bis dahin gilt der alte Snapshot nur für nicht deckungsbewusste Suchen – sorgfältig gegen Revisionsgleichheiten in `hex_ground_runtime.gd`, `hex_checkpoint_transaction.gd`, `bottleneck_reservation_resolver.gd`, `hex_ground_admission.gd` prüfen.
3. Zeitscheiben-Extraktion (fortsetzbare Schleife) mit definiertem Rückfall.

## Nicht-Ziele
Keine Änderung an der P2-Erreichbarkeitstabelle (`get_navigation_open_revision`), keine pauschale Lockerung von `must_reset`.

## Relevante Dokumente
`docs/dev/native_navigation_runtime_contract.md`, `docs/tasks/RF_P2_ERREICHBARKEIT_2026_11_30.md`.

## Akzeptanz
Deckungs-/Sichtänderung → nächster Bewegungsbefehl: gesamter Tick deutlich unter einem Frame-Budget-Vielfachen (Ziel < 50 ms) bei gleichen Routen wie mit Vollneuaufbau (Vergleich deckungsbewusster Routen); echte Begehbarkeitsänderung weiterhin korrekt; native_navigation_main/runtime/load, hex_movement(+save_state), hex_door_guard, frontier_hex_movement, Massiv-Verifier grün.

## Risiken
Gemeinsame Revision vieler Verbraucher; Atomizität beim Austausch; Checkpoint-Publikation.
