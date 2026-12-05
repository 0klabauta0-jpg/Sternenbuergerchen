# Sammellauf: rote PrÃ¼fer nachziehen (2026-12-05)

Folgekarte zu [S1_DURCHLAUF_UPLOAD_POLISA_2026_12_05.md](S1_DURCHLAUF_UPLOAD_POLISA_2026_12_05.md).

## Ziel / Problem
Sechs PrÃ¼fer waren im Sammellauf rot, weil sie hinter dem Spiel zurÃ¼ckgeblieben sind. Sie sollen wieder grÃ¼n laufen und dabei dieselbe Aussage prÃ¼fen wie vorher.

## Ursache je PrÃ¼fer
- `playtest_20261109_singleplayer_loop_smoke` (10/2): Der PrÃ¼fer startet Skirmish ohne Voreinstellung. Seit der PilotanwesenheitsprÃ¼fung (`singleplayer_runtime_adapter.gd`, `launch_to_moon_orbit` / `validate_space_launch` fragen `_base_personnel.is_pilot_aboard`) hebt ein Schiff nur ab, wenn eine Basis-Personallaufzeit existiert und der Pilot an Bord ist. Skirmish hat diese Laufzeit nur mit Voreinstellung (`skirmish_preset_id`, `singleplayer_runtime_adapter.gd` ca. Zeile 253). Ohne sie lehnt der Abflug mit `pilot_not_aboard` ab, das Schiff bleibt `grounded`. Gemessen: `singleplayer_departure_error = pilot_not_aboard`, `is_campaign_mission() = true`.
- `campaign_intro_loop_smoke` (103/1): â€žoutpost_recovery actual map click places selected safe LZ". Der Klickpunkt war fest der Marker `spawn_alpha` (`_landing_target` im BasisprÃ¼fer). Auf der AuÃŸenpostenkarte passt der Rumpf im FeldmaÃŸstab dort nicht hin (â€žDie gesamte SchiffsflÃ¤che muss frei, eben und tragfÃ¤hig sein").
- `campaign_five_actual_sorties_verifier` (76/4), `campaign_two_moon_roundtrips_real_verifier` (49/1), `side_job_report_b1_verifier` (1/4), `campaign_completion_and_exit_save_verifier` (33/7): rufen `campaign_upload` noch am Heimterminal auf. Seit Commit `ae5f84214` lÃ¤dt nur die Polisa-Verwaltung hoch (`upload_requires_station`). Im Side-Job- und im AbschlussprÃ¼fer lag der Chip zudem im Basislager (`base:homebase`); der Polisa-Zweig bucht nur aus Schiffslager oder Besatzungsrucksack (`_station_chip_container`).

## Zustandsbesitz
UnverÃ¤ndert. Flug, Pilot, Landezone, Chip, Auftrag und Belohnung gehÃ¶ren dem Adapter, `SingleplayerSupplyState`, dem Kampagnenzustand und dem Missionscontroller. Die PrÃ¼fer lesen und senden dieselben Befehle wie der Spielweg und speichern keine zweite Wahrheit.

## Umfang
- `playtest_20261109_singleplayer_loop_smoke.gd`:
  - `_configure_entry` startet Skirmish mit der Voreinstellung `early` (nur sie hat eine Basis-Personallaufzeit); `_prepare_sortie_base` steigt wie die Kampagne Ã¼ber den echten Befehl `base_board` ein und wartet, bis Pilot und Ladung an Bord sind.
  - `_landing_target`: Marker `spawn_alpha`, solange die echte LandeprÃ¼fung (`_validate_campaign_field_lz`) ihn annimmt (andere Szenarien bleiben unverÃ¤ndert). Sonst die Mitte eines authored Landedecks (`FIELD_LANDING.authored_decks`), sonst das erste Feld in Ringen um den Marker, das die PrÃ¼fung besteht (Vorbild `_reachable_edge` in `massif_landing_probe.gd`, `gefechts_save_fortsetzen_verifier._landing_target`). Unterklassen mit eigenem `_landing_target` (`campaign_open_outposts_verifier`, `small_outposts_visit_flight_verifier`, `pilot_stays_aboard_20261127_verifier`, `playtest_schiff_anflug_sprung_probe`, `playtest_bedienfaelle_landing_base`) rufen weiter `super` auf.
- `campaign_five_actual_sorties_verifier.gd`, `campaign_two_moon_roundtrips_real_verifier.gd`: Heimterminal muss mit `upload_requires_station` ablehnen, Upload Ã¼ber den geerbten Helfer `_upload_chip_at_polisa`.
- `side_job_report_b1_verifier.gd`, `campaign_completion_and_exit_save_verifier.gd`: eigener Helfer `_upload_chip_at_polisa` (beide erben nichts), Chip wird ins Schiffslager (`craft:<id>`) gelegt statt ins Basislager.
- `campaign_intro_loop_smoke.gd`: keine Ã„nderung nÃ¶tig (erbt Helfer und `_landing_target`).

## Nicht-Ziele
Kein Spielcode. Kein echter Flug und FuÃŸweg nach Polisa (abgedeckt von `polisa_verwaltung_verifier`, `guided_campaign_c_probe`). `mission_success_d3_verifier` und weitere PrÃ¼fer mit altem Heim-Upload sind nicht Teil dieser Karte.

## Akzeptanz
- Skirmish-Schleife: Abflug erreicht den Mondorbit, Einsatz 1 und 2 laufen durch.
- AuÃŸenposten-Klick setzt eine gÃ¼ltige Landezone, Landung entlÃ¤dt die Crew.
- Heimterminal lehnt den Upload ab, der Polisa-Zweig nimmt ihn an, genau eine Belohnung.

## Betroffene Dateien
- `scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd`
- `scripts/tests/campaign_five_actual_sorties_verifier.gd`
- `scripts/tests/campaign_two_moon_roundtrips_real_verifier.gd`
- `scripts/tests/side_job_report_b1_verifier.gd`
- `scripts/tests/campaign_completion_and_exit_save_verifier.gd`

## Lokale PrÃ¼fung
SyntaxprÃ¼fung (`--check-only`) aller Dateien ohne Befund. LÃ¤ufe (vorher -> nachher): siehe Abschnitt Ergebnis.

## Ergebnis
(wird nach den LÃ¤ufen ergÃ¤nzt)

## Risiken / offene Punkte
- Der Helfer nutzt private Adapter-Methoden (`_commit`, `_book_job_reward`, `_station_chip_container`), wie `side_jobs_campaign_flow_verifier`.
- Die drei oben genannten Restfehler und der abgebrochene Lauf von `campaign_two_moon_roundtrips_real_verifier` brauchen eine eigene Karte (Diagnose, ggf. Spielcode).
- Die Skirmish-Voreinstellung `early` Ã¤ndert Crew und AusrÃ¼stung des BasisprÃ¼fers gegenÃ¼ber dem menÃ¼gebauten Standardteam; `playtest_20261110_two_location_runtime_verifier` nutzt dieselbe Voreinstellung bereits.

## Nacharbeit (Runde 2)
Zahlen nach der Runde (headless): `playtest_20261109_singleplayer_loop_smoke` 43/1, `campaign_intro_loop_smoke` 115/1, `campaign_five_actual_sorties_verifier` 252/1 (Lauf mit 30-min-Wrapper).

- (a) Skirmish-Schleife, Stillstand beim Marsch zu `ship_return`: Diagnose mit Hex-Zustand der vier Personen: `movement_state.moving = false`, `route_state.has_commitments = false`, Ziel war die Schiffsmitte (`_campaign_landed_craft_position`), also eine Zelle im Rumpf. Der Befehl wird angenommen, aber es entsteht kein Marschweg. Kein Spielfehler nachgewiesen (Ziel im Rumpf nicht begehbar; die Kampagnen-Schwesterprüfer nutzen dafür den Bodenzugang `get_campaign_ground_ship_access`). Änderung im Basisprüfer, nur für Nicht-Kampagnenmodus: Ziel ist der Bodenzugang. Danach wird `ship_return` nutzbar (43 statt 40 bestanden). Offen: der anschließende Use (Halten 3 s) startet nicht (`hold_elapsed` 0, `movement` leer, Zielmarker 3267,-289 rund 400 Einheiten vom Zugang); Fixture oder Spielfehler ungeklärt. Diagnosezeilen entfernt.
- (b) `campaign_intro_loop_smoke`: Ohne Auftrag lädt `trade_outpost` in der Kampagne gewollt das freie Besuchsszenario `trade_outpost_open_visit` (Beleg: `data/singleplayer/open_outposts.json`, `SingleplayerCampaignState.free_visit_scenario_id`, `SingleplayerRuntimeAdapter._destination_scenario_id`). `campaign_intro_loop_smoke._expected_scenario` leitet das aus dem Spielzustand ab; die Prüfzeile ist grün. Die Prüfzeile im Basisprüfer nennt das geladene Szenario. Rest: „Flow-owned service UI offers purchase and refuel after Use": Kaufen und Tanken sind gesperrt mit „Versorgung erst nach Landung am passenden Versorgungsort". Der Dienst gilt nur, wenn das Schiff in einer authored Versorgungsfläche (`place_presentation.ground_services`, `ground_service_access.at_position`) steht; der Prüfer landet auf dem ersten Deck. `_landing_target` versucht jetzt zuerst die Mitten der Versorgungsflächen, danach Felder nahe dem Händler (`_trader_landing`), aber die Landeprüfung nimmt diese Mitten nicht an (Landung weiter `deck_center`). Offen: ob ein Rumpf auf `trade_pad_01/02` (5,5 x 4,2 Planeneinheiten) überhaupt landen darf (Spielregel) oder der Prüfer eine andere Zelle der Fläche wählen muss.
- (c) `campaign_five_actual_sorties_verifier`: Der Timeout „benit_delivery actual mission instance exists" ist im Wiederholungslauf nicht aufgetreten (Lauf kam bis `outpost_chip_recovery`); Ursache ungeklärt, vermutlich nicht stabil reproduzierbar (Ortsinstanz `satellite_crash` war aktiv, aber `_active_mission` leer). Neu sichtbar: „actual combat defeats outpost guards" (60 s) im Windbruch-Einsatz; die Landung liegt dort mit dem neuen `_landing_target` auf der Deckmitte (-1658,2845) statt am Marker (-108,2454). Möglicher Zusammenhang mit der gewählten Landezone; ungeklärt.
