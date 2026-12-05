# MC3 / MC5 / MC6: Folgeflugwahl und Restzeit bei mehreren Schiffen mit Absetzfolge (2026-12-05)

Befunde aus [CODEREVIEW_2026_12_04.html](../reports/CODEREVIEW_2026_12_04.html), Vorgeschichte R06 (`next_approach_angle`). Alle drei nur im Einzelspiel mit mehreren Schiffen.

## Ziel / Problem
- MC3: `next_approach_angle` blieb auf der Karte eines nicht gewählten Schiffs nach dem Ende seiner Absetzfolge stehen. Gelöscht wurde es nur für das gewählte Schiff.
- MC5: Nach A→B→A kam nur der Winkel der Folgeflugwahl zurück. Landezone und Bereitstellung kamen aus der laufenden Folge (Stil überlebte schon, weil die Folgefelder ihn nicht überschreiben).
- MC6: Die Karte eines Schiffs mit Parallelfolge trug `eta_seconds` des gerade gewählten Schiffs.

## Ursache
- MC3: `_write_current_mission_dropship_state_to_card` räumt `next_approach_angle` nur für `_cards.craft_id` ab. Für andere Schiffe gab es keine Stelle, die beim Folgenende übernahm.
- MC5: `_build_drop_sequence_card_fields` überschreibt `has_lz_position`, `lz_position` und `drop_ship_staged` der Karte mit Werten der laufenden Folge. Nur der Winkel hatte einen `next_*`-Zusatz.
- MC6: `_build_drop_sequence_card_fields` schrieb immer `_cards.eta_seconds` (Restzeit des gewählten Schiffs).

## Zustandsbesitz
Unverändert: Die Folgeflugwahl liegt in der Arbeitskopie (`MissionDropshipCardsState`) des gewählten Schiffs und wird je Schiff als `next_*`-Zusatz auf der Karte (Kartenliste im Controller) abgelegt. Neue Zusätze: `next_has_lz_position`, `next_lz_position`, `next_drop_ship_staged`. Kein neuer Besitzer, keine zweite Wahrheit; die Zusätze werden beim Folgenende übernommen und gelöscht.

## Umfang
- `_write_current_mission_dropship_state_to_card` schreibt bei laufender Folge die drei neuen Zusätze zum Winkel.
- `_build_next_flight_card` (neu) legt die `next_*`-Zusätze über die Karte; `_apply_mission_dropship_card_selection` liest die Folgeflugwahl darüber (Winkel, Landezone, Bereitstellung).
- `_adopt_next_flight_choice_into_card` (neu) übernimmt beim Folgenende Winkel und Landezone nach `approach_angle`/`has_lz_position`/`lz_position` und löscht alle `next_*`. Aufgerufen in `_update_mission_dropship_card_fields`, wenn der Zustand auf `to_fob`/`to_homebase` wechselt (alle drei Folgenenden: Hauptfolge, Parallelfolge, gewähltes Schiff).
- `_sanitize_mission_dropship_cards` lässt die neuen Zusätze durch.
- MC6: `eta_seconds` steht in den Folgefeldern nur noch für das gewählte Schiff; sonst bleibt die Karte unberührt.

## Nicht-Ziele
Kein Umbau der Kartenliste, keine neue Zustandsklasse. Bereitstellung wird beim Folgenende nicht übernommen (der Rückflug setzt sie ohnehin auf aus). `drop_ship_requested` bleibt Sache der laufenden Folge.

## Akzeptanz
- Nach dem Ende der Folge eines nicht gewählten Schiffs hat dessen Karte kein `next_approach_angle` mehr, `approach_angle` trägt die Folgeflugwahl.
- A→B→A stellt Winkel, Stil, Landezone und Bereitstellung der Folgeflugwahl wieder her.
- Die Karte eines Schiffs mit Parallelfolge behält ihre eigene `eta_seconds`.

## Betroffene Dateien
- `scripts/tests/mission_tactical_sandbox_controller.gd`
- `scripts/tests/mc3_mc5_mc6_folgeflugwahl_verifier.gd` (neu, Fixture von `mca_r2c_dropship_cards_verifier`)

## Lokale Prüfung
`mc3_mc5_mc6_folgeflugwahl_verifier`: vorher rot (8/4 beim ersten Lauf: MC3 zwei, MC5 Landezone, MC6; die Bereitstellungsprüfung wurde danach auf „nicht bereitgestellt" verschärft, weil die Folge immer `staged=true` schreibt), nachher 12/0. Nachbarn: `review_r06_checkpoint_verifier` 38/0, `mca_r2c_dropship_cards_verifier` 58/0, `mp_receipts_20261205_verifier` 17/0.

## Risiken / offene Punkte
- Mehrspieler: `multiplayer_snapshot_contract.gd` reicht nur `next_approach_angle` durch, nicht die neuen `next_*`-Zusätze. Im Einzelspiel ohne Wirkung; für Mehrspieler als eigener Schritt offen.
- Nach Continue lädt `_load_approach_choice_from_selected_card` weiterhin nur den Winkel aus `next_approach_angle`; Landezone/Bereitstellung kommen dort aus den gespeicherten Arbeitskopie-Feldern.
- Nur headless geprüft.
