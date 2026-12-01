# Missionscontroller-Aufteilung R2a: Verhalten und Kompatibilitaet (Vorher, 01.12.2026)

Stand: Aufteilungs-Worktree auf Runde-1-Commit 0927262e4 (Controller vor R2a unveraendert). Serielle Laeufe ueber run_godot.sh, isoliertes Profil.

## Baseline (vorher)
| Lauf | Ergebnis | exit | Dauer |
|---|---|---|---|
| transport_checkpoint_verifier (Besitzerebene, ungueltige Kandidaten) | 66 checks, 0 failures | 0 | 9 s |
| campaign_active_mission_continue_verifier (Datei-Continue) | 89/0 | 0 | 477 s |
| pilot_aboard_save_20261128_verifier (Continue, Pilot an Bord, Trupp am Boden) | 53/0 (Loop 55/0) | 0 | 187 s |
| campaign_casualty_player_boarding_verifier (echte Szene: Einsteigen, Aufsitzen) | 247/0 | 0 | 739 s |
| compact_team_actual_boarding_verifier | Loop 98/0 | 0 | 202 s |
| air_arrival_circle_verifier (Landung, Absetzen, Abflug) | 166/0 | 0 | n/a |
| hex_base_boarding_verifier | 65/0 | 0 | n/a |
| campaign_mission_handoff_test (Rueckgabe an den Metafluss) | exit 0, keine Zaehlzeile | 0 | 61 s |
| task_1115 ENet deboard/return (Praesenz bei Client) | 8/17 rot, vorbestehend | 1 | 26 s |
| bugfix_dropship_mission_flow_verifier | Stub "superseded by run_task_1145..." | 1 | 12 s |
| **mca_r2a_transport_presence_verifier (neu)** | **26/0** | 0 | 15 s |

task_1115 ist rot (Peer 1 und 2 sehen Rueckkehr der Schiffe nicht, keine Konvergenz auf deployed/embarked; gleiche Ursache wie task_1113/1116: Fixture ohne Laufzeitkontext). bugfix_dropship_mission_flow ist ein ausgemusterter Stub.

## Neuer Verifier scripts/tests/mca_r2a_transport_presence_verifier.gd
- Echte Szene mission_reactivity_test.tscn (nur oeffentlich): Praesenz ua Boden / ub an Bord ueber set_planning_state, Positionen, Client-Konvergenz ueber apply_authoritative_mission_dropship_snapshot (deployed/embarked drehen), get_unit_presence_audit_snapshot.
- Besitzer-Fixture (wie transport_checkpoint_verifier): Export, Wire-Inhalt, zweiter Export identisch, ungueltige Kandidaten (Doppelpraesenz, fremde Einheit, falscher Typ) abgelehnt und Livezustand danach gleich und exportierbar, veralteter Kandidat nach Positionsaenderung, Laden in frischen Controller (Praesenz und Position entsprechen dem Stand, erneuter Export identisch).
- Einzige private Zugriffsstelle fuer R2a-Felder: `_seed_presence` im Checkpoint-Abschnitt (set auf die drei Praesenzfelder, weil set_planning_state im baren Fixture die Praesenz nicht setzt). Nach der Extraktion dort auf den Besitzer-Einstieg umstellen. Weitere Fixture-Eingaben betreffen andere Felder (_mission_drop_cards, _drop_sequence_*, _live_drop_bootstrap_consumed), `_get_fireteam_units` und `_publish_transport_checkpoint`.
- Luecke: ENet Host+Client mit Absetzung. task_1115 ist rot; die Client-Konvergenz wird nur ueber den direkten Snapshot-Aufruf geprueft.

## Zugriffe per String (get/set) und direkt auf die R2a-Felder ausserhalb des Controllers
Felder: _embarked_unit_ids, _deployed_unit_ids, _deployed_unit_positions, _runtime_activation_pending_fireteam_ids, _post_drop_security_pending_fireteam_ids, _field_landing_by_craft, _selected_team_boarding_requests, _campaign_extraction_craft_id.

### Produktivdateien
- scripts/mission/transport_checkpoint.gd: generisch ueber FIELDS (Zeile 25 und 239 lesen `owner.get(field)` als Live-Referenz bzw. in Kopie; 294 `owner.set(field, data.fields[field])` setzt die geladenen Dictionaries direkt als neues Feld; 111 Typvergleich `typeof(owner.get(field))`); explizit: 63 liest _selected_team_boarding_requests und _campaign_extraction_craft_id (stable); 131-132 Pruefung _field_landing_by_craft im Datenblock; 164-182 Praesenz im Datenblock (kein Controllerzugriff).
- scripts/mission/campaign_active_mission_capture.gd:56 `controller.get("_deployed_unit_ids")` (lesen, is_empty, duplicate, has), :61 `controller.get("_embarked_unit_ids")` (lesen, Index aboard_ids[pilot]).
- scripts/mission/campaign_active_scene_preflight.gd:112-113 liest die Felder aus dem Checkpointblock (nicht vom Controller).
- scripts/mission/polisa_shuttle_dispatcher.gd:46 `controller.get("_deployed_unit_ids")` lesen.
- scripts/meta/singleplayer_runtime_adapter.gd:2715 `controller.get("_deployed_unit_ids")` lesen (has).
- scripts/core/location_resource_runtime.gd:152 `_controller.get("_deployed_unit_ids")` lesen.
- scripts/core/base_personnel_runtime.gd:828 liest `controller.get("_deployed_unit_ids")` (nur lesen, has).
- scripts/meta/meta_layer_flow.gd:8097-8164: Planungsschluessel `deployed_unit_ids` (Draht), keine Controllerfelder.
- Oeffentlicher Draht, der bleibt: get_/set_planning_state-Schluessel `embarked_unit_ids`, `deployed_unit_ids`, `deployed_unit_positions`; apply_authoritative_mission_dropship_snapshot.

### Tests
- Index-Mutation am geholten Dictionary (haertester Fall): campaign_respawn_pickup_recruit_verifier.gd:281,294 `get("_deployed_unit_ids").erase(RK_ID)`; polisa_recruit_controller_verifier.gd:84-85 (erase auf `_deployed_unit_ids`, `_deployed_unit_positions`), :135 (`[...] = true`); polisa_real_visit_board_retire_probe.gd:50,113,214 (`_deployed_unit_ids[...]=true`, `_embarked_unit_ids["pilot"]=true`), :213 `.clear()`; location_resource_runtime_verifier.gd:68; polisa_regular_visit_pilot_guard_verifier.gd:34; polisa_shuttle_dispatcher_verifier.gd:103; review_completion_hex_use_verifier.gd:108; polisa_actual_station_collision_verifier.gd:60 (`controller._field_landing_by_craft[id] = {...}`), :78 (`.clear()`).
- Ersetzendes Setzen per `controller.set(...)`: game_time_rules_verifier.gd:182,193 (_selected_team_boarding_requests); playtest_20261110_review_regression_verifier.gd:62 (_deployed_unit_ids); transport_checkpoint_verifier.gd:71,89,156 (_field_landing_by_craft), :259-260 (_deployed_unit_ids, _deployed_unit_positions); transport_pilot_choice_20261130_verifier.gd:131-132; task_567 bis task_1172 (Familie, je zwei Zeilen `_deployed_unit_ids` und `_deployed_unit_positions`, 24 Dateien).
- Lesen per get: campaign_casualty_player_boarding_verifier.gd (Hilfe `_in_set` liest `_controller.get(field)`, ca. 25 Stellen), pilot_choice_continue_20261130_verifier.gd, pilot_stays_aboard_20261127_verifier.gd, pilot_aboard_save_20261128_verifier.gd, air_arrival_circle_verifier.gd, playtest_20261109_*, playtest_l03_boarding_repro_verifier.gd, compact_team_actual_boarding_verifier.gd, flugdeck_pilot_actual_sortie_verifier.gd, campaign_five_actual_sorties_verifier.gd, campaign_first_sortie_player_path_probe.gd, campaign_intro_loop_smoke.gd, m2_active_autosave_probe.gd, task_1045_..., review_completion_ship_access_verifier.gd:54 (`controller._field_landing_by_craft[_craft_id]`, liest ein Unterdictionary).
- Fremde Doppelgaenger gleichen Namens (lokale Fixtureklassen mit eigenem Feld, nicht zu migrieren): ammo_drag_drop_verifier.gd:34, campaign_respawn_pickup_dispatcher_verifier.gd:11, campaign_retry_boundary_test.gd:33, cpu_hud_r5_20261108_status_verifier.gd:74-76, location_resource_runtime_verifier.gd:11, polisa_player_ship_recruit_board_verifier.gd:10, polisa_recruit_integration_verifier.gd:22,43,51, polisa_shuttle_dispatcher_verifier.gd:4.

## Folgerung fuer die Kompatibilitaetsform
1. Es gibt Index-Mutationen am Controllerdictionary in Tests (mindestens 12 Stellen) und das produktive `owner.set(field, ...)` im Checkpoint-Publish sowie die Live-Referenz in `capture`. Ein Besitzer, der die Dictionaries haelt, muss entweder dem Controller `_deployed_unit_ids` usw. weiter als dieselbe Referenz zeigen (Property: Getter liefert das Besitzer-Dictionary, Setter ersetzt es) oder die Tests werden auf die Besitzer-API umgestellt. Ein Getter mit Kopie bricht die Index-Mutationen und die Referenzsemantik.
2. Produktive Leser (capture, adapter, dispatcher, location_resource_runtime) lesen nur `_deployed_unit_ids`/`_embarked_unit_ids`, nie mutierend; sie koennen auf einen Lese-Einstieg umgestellt werden.
3. Zugriffe im Controller selbst (Hotpath) sind hier nicht aufgelistet.

## Anhang: alle erfassten Fundstellen ausserhalb des Controllers (Datei:Zeile | Feld | Art)
Art: GET = get("..."), SET = set("..."), MUT = get(...).erase/[]=, DIRECT-SET = `obj.feld[...] = `, DIRECT-GET/MUT = `obj.feld...`, OTHER = Deklaration, Kommentar oder Schleife ueber FIELDS (maschinell klassifiziert, Naeherung).

- scripts/core/base_personnel_runtime.gd:828 | _deployed_unit_ids | GET
- scripts/core/location_resource_runtime.gd:152 | _deployed_unit_ids | GET
- scripts/meta/meta_layer_flow.gd:8097 | _deployed_unit_ids | OTHER
- scripts/meta/meta_layer_flow.gd:8121 | _deployed_unit_ids | OTHER
- scripts/meta/meta_layer_flow.gd:8162 | _deployed_unit_ids | OTHER
- scripts/meta/meta_layer_flow.gd:8164 | _deployed_unit_ids | OTHER
- scripts/meta/singleplayer_runtime_adapter.gd:2715 | _deployed_unit_ids | GET
- scripts/mission/campaign_active_mission_capture.gd:56 | _deployed_unit_ids | GET
- scripts/mission/campaign_active_mission_capture.gd:59 | _deployed_unit_ids | OTHER
- scripts/mission/campaign_active_mission_capture.gd:61 | _embarked_unit_ids | GET
- scripts/mission/campaign_active_scene_preflight.gd:112 | _embarked_unit_ids | GET
- scripts/mission/campaign_active_scene_preflight.gd:113 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/mission/polisa_shuttle_dispatcher.gd:46 | _deployed_unit_ids | GET
- scripts/mission/transport_checkpoint.gd:11 | _embarked_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:11 | _deployed_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:11 | _deployed_unit_positions | OTHER
- scripts/mission/transport_checkpoint.gd:12 | _field_landing_by_craft | OTHER
- scripts/mission/transport_checkpoint.gd:14 | _runtime_activation_pending_fireteam_ids | OTHER
- scripts/mission/transport_checkpoint.gd:14 | _post_drop_security_pending_fireteam_ids | OTHER
- scripts/mission/transport_checkpoint.gd:18 | _embarked_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:18 | _deployed_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:63 | _selected_team_boarding_requests | GET
- scripts/mission/transport_checkpoint.gd:63 | _campaign_extraction_craft_id | GET
- scripts/mission/transport_checkpoint.gd:131 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:132 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:164 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:171 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:178 | _deployed_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:178 | _embarked_unit_ids | OTHER
- scripts/mission/transport_checkpoint.gd:181 | _deployed_unit_positions | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:182 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:182 | _deployed_unit_positions | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:205 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:205 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:209 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:209 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:210 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/mission/transport_checkpoint.gd:246 | _field_landing_by_craft | GET
- scripts/mission/transport_checkpoint.gd:270 | _field_landing_by_craft | GET
- scripts/mission/transport_next_drop_choice.gd:4 | _embarked_unit_ids | OTHER
- scripts/mission/transport_next_drop_choice.gd:4 | _deployed_unit_ids | OTHER
- scripts/tests/air_arrival_circle_verifier.gd:391 | _embarked_unit_ids | GET
- scripts/tests/air_arrival_circle_verifier.gd:393 | _deployed_unit_ids | GET
- scripts/tests/air_arrival_circle_verifier.gd:427 | _embarked_unit_ids | GET
- scripts/tests/air_arrival_circle_verifier.gd:428 | _deployed_unit_ids | GET
- scripts/tests/air_arrival_circle_verifier.gd:472 | _embarked_unit_ids | GET
- scripts/tests/air_shootdown_verifier.gd:490 | _embarked_unit_ids | GET
- scripts/tests/air_shootdown_verifier.gd:492 | _deployed_unit_ids | GET
- scripts/tests/ammo_drag_drop_verifier.gd:34 | _deployed_unit_ids | OTHER
- scripts/tests/campaign_casualty_boarding_verifier.gd:45 | _deployed_unit_ids | GET
- scripts/tests/campaign_casualty_boarding_verifier.gd:46 | _embarked_unit_ids | GET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:80 | _campaign_extraction_craft_id | GET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:83 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:88 | _deployed_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:115 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:141 | _campaign_extraction_craft_id | GET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:191 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:191 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:203 | _campaign_extraction_craft_id | GET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:204 | _campaign_extraction_craft_id | GET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:207 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:208 | _deployed_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:208 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:228 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:229 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:230 | _deployed_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:230 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:244 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:245 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:247 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:248 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:249 | _deployed_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:249 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:273 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:309 | _embarked_unit_ids | SET
- scripts/tests/campaign_casualty_player_boarding_verifier.gd:309 | _deployed_unit_ids | SET
- scripts/tests/campaign_first_sortie_player_path_probe.gd:66 | _deployed_unit_ids | GET
- scripts/tests/campaign_first_sortie_player_path_probe.gd:67 | _embarked_unit_ids | GET
- scripts/tests/campaign_first_sortie_player_path_probe.gd:69 | _campaign_extraction_craft_id | GET
- scripts/tests/campaign_five_actual_sorties_verifier.gd:91 | _deployed_unit_ids | GET
- scripts/tests/campaign_five_actual_sorties_verifier.gd:389 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/campaign_five_actual_sorties_verifier.gd:389 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/campaign_intro_loop_smoke.gd:27 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/campaign_intro_loop_smoke.gd:27 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/campaign_intro_loop_smoke.gd:33 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_no_dead_end_verifier.gd:198 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_dispatcher_verifier.gd:11 | _deployed_unit_ids | OTHER
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:165 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:213 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:221 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:281 | _deployed_unit_ids | MUT
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:284 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_recruit_verifier.gd:294 | _deployed_unit_ids | MUT
- scripts/tests/campaign_respawn_pickup_verifier.gd:253 | _deployed_unit_ids | GET
- scripts/tests/campaign_respawn_pickup_verifier.gd:263 | _deployed_unit_ids | GET
- scripts/tests/campaign_retry_boundary_test.gd:33 | _deployed_unit_ids | OTHER
- scripts/tests/campaign_stationary_use_verifier.gd:112 | _embarked_unit_ids | GET
- scripts/tests/campaign_stationary_use_verifier.gd:115 | _embarked_unit_ids | GET
- scripts/tests/compact_team_actual_boarding_verifier.gd:41 | _campaign_extraction_craft_id | GET
- scripts/tests/compact_team_actual_boarding_verifier.gd:81 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/compact_team_actual_boarding_verifier.gd:81 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/cpu_hud_r5_20261108_status_verifier.gd:74 | _embarked_unit_ids | OTHER
- scripts/tests/cpu_hud_r5_20261108_status_verifier.gd:76 | _deployed_unit_ids | OTHER
- scripts/tests/editor_e2_bestuecken_verifier.gd:443 | _deployed_unit_ids | GET
- scripts/tests/flugdeck_pilot_actual_sortie_verifier.gd:79 | _deployed_unit_ids | GET
- scripts/tests/flugdeck_pilot_actual_sortie_verifier.gd:80 | _embarked_unit_ids | GET
- scripts/tests/flugdeck_pilot_actual_sortie_verifier.gd:81 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/flugdeck_pilot_actual_sortie_verifier.gd:81 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/game_time_rules_verifier.gd:182 | _selected_team_boarding_requests | SET
- scripts/tests/game_time_rules_verifier.gd:187 | _selected_team_boarding_requests | GET
- scripts/tests/game_time_rules_verifier.gd:193 | _selected_team_boarding_requests | SET
- scripts/tests/location_resource_runtime_verifier.gd:11 | _deployed_unit_ids | OTHER
- scripts/tests/location_resource_runtime_verifier.gd:68 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/m2_active_autosave_probe.gd:168 | _embarked_unit_ids | GET
- scripts/tests/m2_active_autosave_probe.gd:168 | _deployed_unit_ids | GET
- scripts/tests/m2_active_autosave_probe.gd:170 | _deployed_unit_ids | GET
- scripts/tests/massif_landing_probe.gd:121 | _campaign_extraction_craft_id | GET
- scripts/tests/massif_landing_probe.gd:130 | _embarked_unit_ids | GET
- scripts/tests/mission_drop_refusal_message_verifier.gd:39 | _deployed_unit_ids | GET
- scripts/tests/mission_embarked_member_use_range_verifier.gd:249 | _deployed_unit_ids | GET
- scripts/tests/pilot_aboard_save_20261128_verifier.gd:31 | _deployed_unit_ids | GET
- scripts/tests/pilot_aboard_save_20261128_verifier.gd:31 | _embarked_unit_ids | GET
- scripts/tests/pilot_aboard_save_20261128_verifier.gd:65 | _deployed_unit_ids | GET
- scripts/tests/pilot_aboard_save_20261128_verifier.gd:65 | _embarked_unit_ids | GET
- scripts/tests/pilot_aboard_save_20261128_verifier.gd:72 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:62 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:62 | _embarked_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:66 | _embarked_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:66 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:96 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:96 | _embarked_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:98 | _embarked_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:98 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:104 | _deployed_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:104 | _embarked_unit_ids | GET
- scripts/tests/pilot_choice_continue_20261130_verifier.gd:109 | _deployed_unit_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:37 | _deployed_unit_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:43 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:43 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:67 | _deployed_unit_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:68 | _embarked_unit_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:121 | _deployed_unit_ids | GET
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd:121 | _embarked_unit_ids | GET
- scripts/tests/playtest_20261109_satellite_recovery_verifier.gd:168 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_satellite_recovery_verifier.gd:168 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_satellite_recovery_verifier.gd:171 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_satellite_recovery_verifier.gd:182 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_satellite_recovery_verifier.gd:182 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd:430 | _deployed_unit_ids | GET
- scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd:434 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd:434 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd:465 | _deployed_unit_ids | GET
- scripts/tests/playtest_20261110_review_regression_verifier.gd:62 | _deployed_unit_ids | SET
- scripts/tests/playtest_20261110_review_regression_verifier.gd:64 | _deployed_unit_ids | GET
- scripts/tests/playtest_20261110_review_regression_verifier.gd:64 | _deployed_unit_ids | GET
- scripts/tests/playtest_20261110_two_location_runtime_verifier.gd:170 | _deployed_unit_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:322 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:323 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:366 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:366 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:378 | _selected_team_boarding_requests | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:381 | _embarked_unit_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:388 | _deployed_unit_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:395 | _post_drop_security_pending_fireteam_ids | GET
- scripts/tests/playtest_l03_boarding_repro_verifier.gd:395 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/polisa_actual_station_collision_verifier.gd:60 | _field_landing_by_craft | DIRECT-SET
- scripts/tests/polisa_actual_station_collision_verifier.gd:78 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/polisa_player_ship_recruit_board_verifier.gd:10 | _deployed_unit_ids | OTHER
- scripts/tests/polisa_real_roundtrip_verifier.gd:55 | _deployed_unit_ids | GET
- scripts/tests/polisa_real_visit_board_retire_probe.gd:50 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/polisa_real_visit_board_retire_probe.gd:64 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:113 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/polisa_real_visit_board_retire_probe.gd:133 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:133 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:149 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:162 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:166 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:180 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:207 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:213 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:214 | _embarked_unit_ids | DIRECT-SET
- scripts/tests/polisa_real_visit_board_retire_probe.gd:267 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:280 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_real_visit_board_retire_probe.gd:284 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:75 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:84 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:85 | _deployed_unit_positions | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:88 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:91 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/polisa_recruit_controller_verifier.gd:135 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/polisa_recruit_controller_verifier.gd:135 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/polisa_recruit_integration_verifier.gd:22 | _deployed_unit_ids | OTHER
- scripts/tests/polisa_recruit_integration_verifier.gd:43 | _deployed_unit_ids | OTHER
- scripts/tests/polisa_recruit_integration_verifier.gd:51 | _deployed_unit_ids | OTHER
- scripts/tests/polisa_regular_visit_pilot_guard_verifier.gd:34 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/polisa_shuttle_dispatcher_verifier.gd:4 | _deployed_unit_ids | OTHER
- scripts/tests/polisa_shuttle_dispatcher_verifier.gd:103 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/review_completion_authentic_legacy_continue.gd:102 | _deployed_unit_ids | GET
- scripts/tests/review_completion_hex_use_verifier.gd:108 | _deployed_unit_ids | DIRECT-SET
- scripts/tests/review_completion_ship_access_verifier.gd:54 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/task_1045_mission_first_contact_end_to_end_timing_trace.gd:155 | _embarked_unit_ids | GET
- scripts/tests/task_1045_mission_first_contact_end_to_end_timing_trace.gd:414 | _deployed_unit_ids | GET
- scripts/tests/task_1045_mission_first_contact_end_to_end_timing_trace.gd:426 | _runtime_activation_pending_fireteam_ids | GET
- scripts/tests/task_1151_connected_release_movement_pace_contact_approach_hardening.gd:76 | _post_drop_security_pending_fireteam_ids | OTHER
- scripts/tests/task_1170_first_move_decision_preview_readability_recapture.gd:165 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_1170_first_move_decision_preview_readability_recapture.gd:166 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_1171_first_move_execution_feedback_release_recapture.gd:169 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_1171_first_move_execution_feedback_release_recapture.gd:170 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_1172_first_contact_readability_release_recapture.gd:144 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_1172_first_contact_readability_release_recapture.gd:145 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_567_frontier_probe_first_move_threat_preview_readability_pass.gd:163 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_567_frontier_probe_first_move_threat_preview_readability_pass.gd:164 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_568_frontier_probe_risky_contact_preview_fixture.gd:239 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_568_frontier_probe_risky_contact_preview_fixture.gd:240 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_569_frontier_probe_threat_preview_visual_review.gd:253 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_569_frontier_probe_threat_preview_visual_review.gd:254 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_576_suppress_fire_preview_readability_spike.gd:167 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_576_suppress_fire_preview_readability_spike.gd:168 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_577_suppress_fire_visual_evidence_pass.gd:273 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_577_suppress_fire_visual_evidence_pass.gd:274 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_578_suppress_fire_visual_polish_findings.gd:165 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_578_suppress_fire_visual_polish_findings.gd:166 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_580_suppress_fire_visual_tuning_findings.gd:167 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_580_suppress_fire_visual_tuning_findings.gd:168 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_581_suppress_fire_intent_outcome_smoke.gd:243 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_581_suppress_fire_intent_outcome_smoke.gd:244 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_582_suppress_fire_outcome_aar_diagnostic_stub.gd:255 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_582_suppress_fire_outcome_aar_diagnostic_stub.gd:256 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_583_suppress_fire_aar_report_panel_readability.gd:255 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_583_suppress_fire_aar_report_panel_readability.gd:256 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_584_mini_aar_combat_metrics_shell.gd:257 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_584_mini_aar_combat_metrics_shell.gd:258 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_585_mini_aar_debrief_screen_stub.gd:268 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_585_mini_aar_debrief_screen_stub.gd:269 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_603_mission_hud_density_interaction_polish.gd:195 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_603_mission_hud_density_interaction_polish.gd:196 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_604_core_loop_host_client_feel_smoke.gd:196 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_604_core_loop_host_client_feel_smoke.gd:197 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_605_host_client_f6_visual_review_pass.gd:303 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_605_host_client_f6_visual_review_pass.gd:304 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_606_host_client_f6_visual_polish_findings.gd:210 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_606_host_client_f6_visual_polish_findings.gd:211 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_607_two_instance_host_client_runtime_smoke.gd:345 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_607_two_instance_host_client_runtime_smoke.gd:346 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_608_host_client_runtime_visual_capture.gd:626 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_608_host_client_runtime_visual_capture.gd:627 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_658_frontier_probe_one_screen_player_decision_drill.gd:215 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_658_frontier_probe_one_screen_player_decision_drill.gd:216 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_659_frontier_probe_decision_drill_f6_evidence.gd:311 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_659_frontier_probe_decision_drill_f6_evidence.gd:312 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/task_665_host_client_decision_drill_technical_click_guard.gd:344 | _deployed_unit_ids | SET (Fixture)
- scripts/tests/task_665_host_client_decision_drill_technical_click_guard.gd:345 | _deployed_unit_positions | SET (Fixture)
- scripts/tests/transport_checkpoint_verifier.gd:40 | _embarked_unit_ids | DIRECT-SET
- scripts/tests/transport_checkpoint_verifier.gd:71 | _field_landing_by_craft | SET
- scripts/tests/transport_checkpoint_verifier.gd:78 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/transport_checkpoint_verifier.gd:85 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/transport_checkpoint_verifier.gd:86 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/transport_checkpoint_verifier.gd:89 | _field_landing_by_craft | SET
- scripts/tests/transport_checkpoint_verifier.gd:156 | _field_landing_by_craft | SET
- scripts/tests/transport_checkpoint_verifier.gd:164 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/transport_checkpoint_verifier.gd:170 | _field_landing_by_craft | DIRECT-GET/MUT
- scripts/tests/transport_checkpoint_verifier.gd:259 | _deployed_unit_ids | SET
- scripts/tests/transport_checkpoint_verifier.gd:260 | _deployed_unit_positions | SET
- scripts/tests/transport_pilot_choice_20261130_verifier.gd:52 | _embarked_unit_ids | DIRECT-GET/MUT
- scripts/tests/transport_pilot_choice_20261130_verifier.gd:52 | _deployed_unit_ids | DIRECT-GET/MUT
- scripts/tests/transport_pilot_choice_20261130_verifier.gd:131 | _deployed_unit_ids | SET
- scripts/tests/transport_pilot_choice_20261130_verifier.gd:132 | _deployed_unit_positions | SET
