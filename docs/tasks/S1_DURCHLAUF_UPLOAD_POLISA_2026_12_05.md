# S1: Kampagnen-Durchlauf bis zur ersten Heimkehr lädt in Polisa hoch (2026-12-05)

Teil von [BLOCK1_SPIELBARKEIT_2026_12_05.md](BLOCK1_SPIELBARKEIT_2026_12_05.md).

## Ziel / Problem
`campaign_intro_loop_smoke` (60/1) und `campaign_chapter_one_sortie_verifier` (57/3) sind rot: „Real home upload accepted", Folgefehler „upload completes first mission" und „one exact reward".

## Ursache
Veraltete Prüfer. Der Datenupload wurde gewollt an die Polisa-Verwaltung verlegt (Commit `ae5f84214`, 01.12.2026). `singleplayer_runtime_adapter.gd:3174-3177` lehnt `campaign_upload` ohne `service_location_id == "polisa"` und ohne Service-Kontext Polisa mit `upload_requires_station` ab. Der Spielcode ist richtig; andere Prüfer (`campaign_active_mission_continue_verifier`, `polisa_verwaltung_verifier`, `playtest_l01_upload_active_job_verifier`) erwarten die Ablehnung bereits.

## Zustandsbesitz
Unverändert. Chip, Auftrag und Belohnung gehören `SingleplayerSupplyState` und dem Kampagnenzustand, die Befehle laufen über den Adapter. Die Prüfer speichern nichts.

## Umfang
- `playtest_20261109_singleplayer_loop_smoke.gd`: `_upload_pending_chip` prüft, dass das Heimatterminal mit `upload_requires_station` ablehnt, und lädt über den neuen Helfer `_upload_chip_at_polisa` hoch. Der Helfer geht dieselben Befehle wie der Polisa-Zweig des Adapters (Chip aus Schiffs-/Besatzungslager buchen, `upload_job` mit Stationskontext, Belohnung buchen), ohne zweiten Flug.
- `campaign_chapter_one_sortie_verifier.gd`: nutzt denselben Helfer (erbt über `campaign_intro_loop_smoke`); Prüfzeilen-Texte angepasst.
- `campaign_intro_loop_smoke.gd`: keine Änderung nötig, erbt den Helfer.

## Nicht-Ziele
Kein Spielcode. Kein echter Flug und Fußweg in Polisa (abgedeckt von `polisa_verwaltung_verifier`, `guided_campaign_c_probe`). Die weiteren Prüfer mit altem Heim-Upload (`campaign_five_actual_sorties_verifier:443`, `campaign_two_moon_roundtrips_real_verifier:31`, `campaign_completion_and_exit_save_verifier:123`, `side_job_report_b1_verifier:177`, `mission_success_d3_verifier`) sind nicht Teil dieser Karte.

## Akzeptanz
- Heimatterminal lehnt den Upload mit `upload_requires_station` ab.
- Der Polisa-Zweig schließt `satellite_recovery` ab, genau eine Belohnung (+150 Credits), danach speichert der Heim-Checkpoint.

## Betroffene Dateien
- `scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd`
- `scripts/tests/campaign_chapter_one_sortie_verifier.gd`

## Lokale Prüfung
Syntaxprüfung (`--check-only`) der drei Dateien ohne Befund. Die beiden langen Läufe (3-8 Minuten) folgen im Sammellauf am Ende.

## Risiken / offene Punkte
- Der Chip muss nach der Heimkehr im Schiffslager oder im Rucksack der Besatzung liegen (`_station_chip_container`); liegt er im Basislager, meldet der Helfer `missing_cargo`. Das wäre dann ein Befund zum Spielweg, nicht zum Prüfer.
- Der Helfer nutzt private Adapter-Methoden (`_commit`, `_book_job_reward`, `_station_chip_container`), wie `side_jobs_campaign_flow_verifier`.
- Nur headless geprüft, bislang ungelaufen.
