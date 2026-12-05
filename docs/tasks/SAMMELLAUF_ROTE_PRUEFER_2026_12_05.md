# Sammellauf: rote Prüfer nachziehen (2026-12-05)

Folgekarte zu [S1_DURCHLAUF_UPLOAD_POLISA_2026_12_05.md](S1_DURCHLAUF_UPLOAD_POLISA_2026_12_05.md).

## Ziel / Problem
Sechs Prüfer waren im Sammellauf rot, weil sie hinter dem Spiel zurückgeblieben sind. Sie sollen wieder grün laufen und dabei dieselbe Aussage prüfen wie vorher.

## Ursache je Prüfer
- `playtest_20261109_singleplayer_loop_smoke` (10/2): Der Prüfer startet Skirmish ohne Voreinstellung. Seit der Pilotanwesenheitsprüfung (`singleplayer_runtime_adapter.gd`, `launch_to_moon_orbit` / `validate_space_launch` fragen `_base_personnel.is_pilot_aboard`) hebt ein Schiff nur ab, wenn eine Basis-Personallaufzeit existiert und der Pilot an Bord ist. Skirmish hat diese Laufzeit nur mit Voreinstellung (`skirmish_preset_id`, `singleplayer_runtime_adapter.gd` ca. Zeile 253). Ohne sie lehnt der Abflug mit `pilot_not_aboard` ab, das Schiff bleibt `grounded`. Gemessen: `singleplayer_departure_error = pilot_not_aboard`, `is_campaign_mission() = true`.
- `campaign_intro_loop_smoke` (103/1): „outpost_recovery actual map click places selected safe LZ". Der Klickpunkt war fest der Marker `spawn_alpha` (`_landing_target` im Basisprüfer). Auf der Außenpostenkarte passt der Rumpf im Feldmaßstab dort nicht hin („Die gesamte Schiffsfläche muss frei, eben und tragfähig sein").
- `campaign_five_actual_sorties_verifier` (76/4), `campaign_two_moon_roundtrips_real_verifier` (49/1), `side_job_report_b1_verifier` (1/4), `campaign_completion_and_exit_save_verifier` (33/7): rufen `campaign_upload` noch am Heimterminal auf. Seit Commit `ae5f84214` lädt nur die Polisa-Verwaltung hoch (`upload_requires_station`). Im Side-Job- und im Abschlussprüfer lag der Chip zudem im Basislager (`base:homebase`); der Polisa-Zweig bucht nur aus Schiffslager oder Besatzungsrucksack (`_station_chip_container`).

## Zustandsbesitz
Unverändert. Flug, Pilot, Landezone, Chip, Auftrag und Belohnung gehören dem Adapter, `SingleplayerSupplyState`, dem Kampagnenzustand und dem Missionscontroller. Die Prüfer lesen und senden dieselben Befehle wie der Spielweg und speichern keine zweite Wahrheit.

## Umfang
- `playtest_20261109_singleplayer_loop_smoke.gd`:
  - `_configure_entry` startet Skirmish mit der Voreinstellung `early` (nur sie hat eine Basis-Personallaufzeit); `_prepare_sortie_base` steigt wie die Kampagne über den echten Befehl `base_board` ein und wartet, bis Pilot und Ladung an Bord sind.
  - `_landing_target`: Marker `spawn_alpha`, solange die echte Landeprüfung (`_validate_campaign_field_lz`) ihn annimmt (andere Szenarien bleiben unverändert). Sonst die Mitte eines authored Landedecks (`FIELD_LANDING.authored_decks`), sonst das erste Feld in Ringen um den Marker, das die Prüfung besteht (Vorbild `_reachable_edge` in `massif_landing_probe.gd`, `gefechts_save_fortsetzen_verifier._landing_target`). Unterklassen mit eigenem `_landing_target` (`campaign_open_outposts_verifier`, `small_outposts_visit_flight_verifier`, `pilot_stays_aboard_20261127_verifier`, `playtest_schiff_anflug_sprung_probe`, `playtest_bedienfaelle_landing_base`) rufen weiter `super` auf.
- `campaign_five_actual_sorties_verifier.gd`, `campaign_two_moon_roundtrips_real_verifier.gd`: Heimterminal muss mit `upload_requires_station` ablehnen, Upload über den geerbten Helfer `_upload_chip_at_polisa`.
- `side_job_report_b1_verifier.gd`, `campaign_completion_and_exit_save_verifier.gd`: eigener Helfer `_upload_chip_at_polisa` (beide erben nichts), Chip wird ins Schiffslager (`craft:<id>`) gelegt statt ins Basislager.
- `campaign_intro_loop_smoke.gd`: keine Änderung nötig (erbt Helfer und `_landing_target`).

## Nicht-Ziele
Kein Spielcode. Kein echter Flug und Fußweg nach Polisa (abgedeckt von `polisa_verwaltung_verifier`, `guided_campaign_c_probe`). `mission_success_d3_verifier` und weitere Prüfer mit altem Heim-Upload sind nicht Teil dieser Karte.

## Akzeptanz
- Skirmish-Schleife: Abflug erreicht den Mondorbit, Einsatz 1 und 2 laufen durch.
- Außenposten-Klick setzt eine gültige Landezone, Landung entlädt die Crew.
- Heimterminal lehnt den Upload ab, der Polisa-Zweig nimmt ihn an, genau eine Belohnung.

## Betroffene Dateien
- `scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd`
- `scripts/tests/campaign_five_actual_sorties_verifier.gd`
- `scripts/tests/campaign_two_moon_roundtrips_real_verifier.gd`
- `scripts/tests/side_job_report_b1_verifier.gd`
- `scripts/tests/campaign_completion_and_exit_save_verifier.gd`

## Lokale Prüfung
Syntaxprüfung (`--check-only`) aller Dateien ohne Befund. Läufe (vorher -> nachher): siehe Abschnitt Ergebnis.

## Ergebnis
(wird nach den Läufen ergänzt)

## Risiken / offene Punkte
- Der Helfer nutzt private Adapter-Methoden (`_commit`, `_book_job_reward`, `_station_chip_container`), wie `side_jobs_campaign_flow_verifier`.
- Die drei oben genannten Restfehler und der abgebrochene Lauf von `campaign_two_moon_roundtrips_real_verifier` brauchen eine eigene Karte (Diagnose, ggf. Spielcode).
- Die Skirmish-Voreinstellung `early` ändert Crew und Ausrüstung des Basisprüfers gegenüber dem menügebauten Standardteam; `playtest_20261110_two_location_runtime_verifier` nutzt dieselbe Voreinstellung bereits.
