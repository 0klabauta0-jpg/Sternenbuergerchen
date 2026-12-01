# Missionscontroller-Aufteilung R2b: Verhalten und Kompatibilitaet (Vorher, 01.12.2026)

Stand: Aufteilungs-Worktree auf 94096c922 (Controller vor R2b unveraendert). Serielle Laeufe ueber run_godot.sh, isoliertes Profil.
Grenze R2b: `_drop_sequence_*` (phase, units, unit_index, hex_admission, timer, position, prev_position, tick_position, step_limit, last_presented, fireteam_name, visual_only, circle_reason, circle_note, arrival_mode, craft_id, display_name, lz_position, approach_angle, embarked_unit_ids) und `_parallel_drop_sequences_by_craft`.

## Baseline (vorher)
| Lauf | Ergebnis | exit | Dauer |
|---|---|---|---|
| mca_r2b_drop_sequence_verifier (neu) | 20/0 | 0 | 10 s |
| transport_checkpoint_verifier (Besitzerebene, Sequenzen im Wire) | 66 checks, 0 failures | 0 | 8 s |
| mca_r2a_transport_presence_verifier | 26/0 | 0 | 17 s |
| polisa_recruit_controller_verifier (Stationsschiff-Wiederanflug, Landung/Ausstieg/Abbau) | exit 0, nur PASS-Zeile | 0 | 7 s |
| polisa_shuttle_real_ground_verifier (echte Aufnahme, Abflug-Endpunkt) | 16/0 | 0 | 11 s |
| mca_g3_station_receipts_verifier | 30/0 | 0 | 11 s |
| air_crash_rules_verifier (Absturz) | 51/0 | 0 | 2 s |
| air_shootdown_verifier | exit 0, keine Zaehlzeile | 0 | 11 s |
| air_defense_approach_landing_verifier | 26/0 | 0 | 21 s |
| mission_drop_refusal_message_verifier (echte Szene: Landung abgelehnt, Wiederholung, Absetzen) | 121/0 | 0 | 425 s |
| playtest_20261109_actual_craft_return_binding_verifier (Rueckflug/Bindung) | 19/0 | 0 | 27 s |
| pilot_aboard_save_20261128_verifier (Landung, Absetzen, Speichern/Continue, erneutes Absetzen) | 53/0 (Loop 55/0) | 0 | 143 s |
| air_arrival_circle_verifier (Anflug, circle, Landung, Hex-Aufnahme, Abflug, Wiedereinstieg) | 166/0 | 0 | 377 s |
| campaign_active_mission_continue_verifier (Datei-Continue mit gelandetem Schiff) | 89/0 | 0 | 445 s |
| **vorbestehend rot** hex_admission_slots_verifier | 68/1 (`invalid H8 ramp cannot be an admission anchor`) | 1 | 3 s |
| **vorbestehend rot** bugfix_mission_multi_dropship_cards | 41/20 | 1 | 24 s |

ENet: es gibt keinen gruenen Referenzlauf fuer die Client-Sicht der Absetzfolge (task_1115 ist seit R2a-Baseline rot, 8/17). Die Client-Sicht ueber den Dropship-Snapshot deckt mca_r2a (direkter Snapshot-Aufruf) nur fuer Praesenz ab.
bugfix_mission_multi_dropship_cards ist rot, weil der Landeplatz in der Szene mission_reactivity_test verweigert wird ("Landeplatz ist noch nicht bereit", `_prepare_ground_ship_landing`); damit ist auch der Versuch gescheitert, zwei Schiffe in dieser Szene ueber `call_dropship` oder `_try_start_drop_sequence` zu starten. Mehrschiffige Anflugpfade sind am Ausgangsstand nur ueber die Fixture-Laeufe (transport_checkpoint, polisa_*, mca_r2b) und die echten Kampagnenlaeufe (air_arrival_circle, mission_drop_refusal_message, pilot_aboard_save, campaign_active_mission_continue) abgedeckt.

## Neuer Verifier scripts/tests/mca_r2b_drop_sequence_verifier.gd (20/0)
Besitzer-Fixture (Controller ohne laufende Szene, wie transport_checkpoint_verifier), Beobachtung ueber export_/prepare_/validate_transport_checkpoint_* und `_publish_transport_checkpoint` (derselbe Einstieg wie campaign_active_scene_preflight.gd:160) sowie get_planning_state.
- Export mit aktiver Sequenz (craft, complete) plus zwei geparkten parallelen Sequenzen; Wire: Einheiten als IDs, Pilot an Bord; zweiter Export identisch.
- Kaputte Sequenzen werden abgelehnt (falsche Phase, fehlender Schluessel, fremde Einheit, Doppelbesitz, falsches Schiff in der aktiven Sequenz); Livezustand danach unveraendert exportierbar.
- Altstand ohne den optionalen Schluessel `arrival_mode` wird angenommen.
- Laden in einen frischen Controller: Export danach identisch, drei Schiffskarten.
- Einzige private Zugriffsstelle fuer G5-Felder: `_seed_sequences` (setzt `_drop_sequence_phase/craft_id/units/unit_index`, `_parallel_drop_sequences_by_craft` und Karten-/Praesenzfelder). Nach der Extraktion dort auf den Besitzer-Einstieg umstellen. Die Messung ruft `_update_drop_sequence` (Controller-Methode) direkt.

## Laufzeitmessung (Vorher), Mikrosekunden je Aufruf, Fixture mit n geparkten Stationsschiffen (Hauptschiff in Phase complete)
| geparkte Sequenzen | `_update_drop_sequence(0.1)` | `export_transport_checkpoint()` |
|---|---|---|
| 0 | 2.2 us | 337 us |
| 1 | 143.5 us | 596 us |
| 4 | 1092.5 us | 1227 us |
| 8 | 3661.1 us | 2049 us |
Zeile im Lauf: `MCA_R2B_PERF parked=N update_drop_sequence_us=.. export_checkpoint_us=..`. Auffaellig: der Schritt waechst ueberlinear mit der Zahl geparkter Sequenzen (4 -> 8: Faktor 3.4), das ist der Hotpath-Vergleichswert fuer nachher. Echter Absetzlauf als Dauer-Referenz: air_arrival_circle 377 s Wand (166 checks), pilot_aboard_save 143 s, mission_drop_refusal_message 425 s (headless, Engine.time_scale wie in den Verifiern). Eine Frames-pro-Sekunde-Messung in der echten Szene ist ohne startbare Absetzung dort nicht moeglich gewesen (Szene lief mit rund 25 fps im Leerlauf, nicht aussagekraeftig).

## String- und Direktzugriffe von aussen auf die G5-Felder (Datei:Zeile Feld; ds = _drop_sequence_, PAR = _parallel_drop_sequences_by_craft)
Produktiv: nur `scripts/mission/transport_checkpoint.gd`: lesen `owner.get("_parallel_drop_sequences_by_craft")` Zeile 30, 31 (Index `[id]`, nur Lesen am geholten Dict), 241 (Dictionary-Kopie); setzen Zeile 301 `owner.set("_drop_sequence_arrival_mode", ...)`, 304 `owner.set("_parallel_drop_sequences_by_craft", parallel)` (ersetzt das Dict); dynamisch Zeile ~300 `owner.set("_drop_sequence_" + key, primary[key])` (Namen per Konkatenation, nicht per Grep sichtbar; Schluessel aus `primary`: phase, units, unit_index, timer, position, lz_position, visual_only, craft_id, display_name, approach_angle, hex_admission, fireteam_name, embarked_unit_ids, ...) sowie `owner.call("_capture_active_drop_sequence")` (Zeilen 26, 150, 241). Weitere produktive Aufrufer privater Sequenzmethoden: `scripts/meta/meta_layer_flow.gd:1281-1282` ruft `_complete_drop_sequence_deployment` und `_advance_primary_drop_sequence_unloading(999.0)`.
Private Methoden mit Sequenzbezug, die Tests direkt rufen: `_update_drop_sequence` (air_arrival_circle:384, bugfix_dropship_mission_flow:1227,1514, bugfix_mission_multi_dropship_cards:236,306, playtest_20261109_actual_craft_return_binding:75,98, playtest_20261109_campaign_landed_craft:57-84, playtest_20261109_satellite_recovery:163, mca_g3:65, polisa_shuttle_full_loop:106,167, polisa_shuttle_real_ground:89), `_complete_drop_sequence_deployment` (task_1045:164, tactical_map_frame_budget_harness:93), `_advance_primary_drop_sequence_unloading` (frame_budget_harness:94).


### Index-Mutation / erase / clear direkt am Feld (`controller._parallel_drop_sequences_by_craft[...] = ...`) - haertester Fall, bricht bei Getter mit Kopie (12)
- scripts/tests/mca_g3_station_receipts_verifier.gd: 42:PAR
- scripts/tests/polisa_actual_station_collision_verifier.gd: 59:PAR 78:PAR
- scripts/tests/polisa_real_visit_board_retire_probe.gd: 51:PAR 114:PAR
- scripts/tests/polisa_recruit_controller_verifier.gd: 98:PAR 99:PAR 112:PAR 124:PAR
- scripts/tests/polisa_regular_visit_pilot_guard_verifier.gd: 21:PAR
- scripts/tests/polisa_shuttle_full_loop_verifier.gd: 83:PAR
- scripts/tests/polisa_shuttle_real_ground_verifier.gd: 66:PAR

### Ersetzendes Setzen per set(...) (34)
- scripts/mission/transport_checkpoint.gd: 301:ds.arrival_mode 304:PAR
- scripts/tests/campaign_stationary_use_verifier.gd: 72:PAR
- scripts/tests/game_time_rules_verifier.gd: 343:ds.phase 344:ds.visual_only 345:ds.position 346:ds.lz_position 347:ds.tick_position 390:ds.position 394:ds.prev_position 398:ds.prev_position
- scripts/tests/mca_r2a_transport_presence_verifier.gd: 192:ds.phase 193:ds.craft_id 194:ds.units 195:ds.unit_index
- scripts/tests/playtest_20261109_actual_craft_return_binding_verifier.gd: 85:ds.position 86:ds.lz_position
- scripts/tests/playtest_20261110_review_regression_verifier.gd: 61:PAR
- scripts/tests/transport_checkpoint_verifier.gd: 52:ds.phase 54:ds.phase 114:ds.arrival_mode 121:ds.arrival_mode 125:ds.arrival_mode 133:ds.arrival_mode 200:PAR 261:ds.phase 262:ds.craft_id 263:ds.units 264:ds.unit_index
- scripts/tests/transport_pilot_choice_20261130_verifier.gd: 133:ds.phase 134:ds.craft_id 135:ds.units 136:ds.unit_index 159:PAR

### Direktes Zuweisen am Feld (3)
- scripts/tests/review_completion_ship_access_verifier.gd: 66:ds.phase 69:ds.phase 69:PAR

### Lesen per get(...) (Tests: ds.phase u.a. Zustandsabfragen) (123)
- scripts/mission/transport_checkpoint.gd: 30:PAR 31:PAR 241:PAR
- scripts/tests/air_arrival_circle_verifier.gd: 286:ds.lz_position 299:ds.phase 380:ds.phase 380:ds.arrival_mode 383:ds.phase 387:ds.phase 435:ds.phase 491:ds.arrival_mode 595:ds.phase 596:ds.arrival_mode 596:ds.circle_note 596:ds.circle_reason 600:ds.timer 609:ds.phase 609:ds.arrival_mode 609:ds.position 609:ds.lz_position 609:ds.timer
- scripts/tests/air_defense_approach_landing_verifier.gd: 59:ds.phase 158:ds.phase
- scripts/tests/approach_profile_flow_verifier.gd: 199:ds.phase
- scripts/tests/bugfix_dropship_mission_flow_verifier.gd: 143:ds.phase 614:ds.position 620:ds.visual_only 621:ds.phase 622:ds.position 782:ds.phase 783:ds.position 786:ds.position 1057:ds.phase 1204:ds.phase 1212:ds.phase 1228:ds.phase 1515:ds.phase
- scripts/tests/bugfix_mission_multi_dropship_cards.gd: 200:ds.phase 201:ds.lz_position 209:ds.craft_id 209:ds.phase 218:ds.lz_position 229:PAR 231:ds.craft_id 231:ds.phase 307:ds.phase 309:ds.phase 314:PAR 319:ds.phase
- scripts/tests/game_time_rules_verifier.gd: 361:ds.phase 363:ds.position 366:ds.phase 381:ds.position 383:ds.position 389:ds.position 396:ds.position 400:ds.position
- scripts/tests/mission_drop_refusal_message_verifier.gd: 58:ds.phase 59:ds.phase
- scripts/tests/pilot_choice_continue_20261130_verifier.gd: 92:ds.units 94:ds.phase 94:ds.phase 98:ds.phase
- scripts/tests/pilot_stays_aboard_20261127_verifier.gd: 77:ds.phase 77:ds.phase 119:ds.phase
- scripts/tests/playtest_20261109_actual_craft_return_binding_verifier.gd: 78:ds.position 79:ds.phase
- scripts/tests/playtest_20261110_review_regression_verifier.gd: 64:PAR 64:PAR
- scripts/tests/polisa_real_roundtrip_verifier.gd: 121:ds.phase 123:ds.phase
- scripts/tests/polisa_shuttle_full_loop_verifier.gd: 171:PAR 177:PAR
- scripts/tests/task_1045_mission_first_contact_end_to_end_timing_trace.gd: 153:ds.phase 157:ds.units
- scripts/tests/task_160_tactical_playability_verifier.gd: 50:ds.phase 159:ds.phase
- scripts/tests/task_186_mission_map_unit_presence_registry_audit.gd: 166:ds.phase 180:ds.phase
- scripts/tests/task_192_mission_map_npc_behavior_playability_smoke.gd: 246:ds.phase 260:ds.phase
- scripts/tests/task_250_asset_audio_background_playability_smoke.gd: 300:ds.phase 314:ds.phase
- scripts/tests/task_390_homebase_direct_mission_transit_cards.gd: 115:ds.phase 123:ds.phase
- scripts/tests/task_392_parallel_boarding_transit_feedback.gd: 114:ds.phase 121:ds.phase 126:ds.phase 133:ds.phase 139:ds.phase
- scripts/tests/task_393_direct_dropship_independence_lz_vector.gd: 154:ds.phase 158:ds.position 161:ds.phase
- scripts/tests/task_394_per_craft_shipcard_commands.gd: 151:ds.craft_id 151:ds.phase 158:PAR 162:ds.craft_id
- scripts/tests/task_395_manual_dropship_parallel_flow.gd: 159:PAR 163:ds.craft_id
- scripts/tests/task_397_mission_dropship_ux_hotfix.gd: 68:ds.craft_id 68:ds.phase 72:PAR 76:ds.craft_id 151:ds.phase
- scripts/tests/task_398_mission_dropship_outbound_command_hotfix.gd: 90:ds.craft_id 90:ds.phase 219:ds.phase 227:ds.phase
- scripts/tests/task_399_dropship_flow_contract_performance_pass.gd: 37:ds.phase 130:ds.phase
- scripts/tests/task_505_frontier_probe_large_map_playtest_hotfix.gd: 61:ds.phase 62:ds.phase 65:ds.phase 192:ds.phase
- scripts/tests/transport_checkpoint_verifier.gd: 27:ds.units 27:ds.units 28:ds.phase 124:ds.arrival_mode 135:ds.arrival_mode 213:PAR 215:PAR 215:PAR

### Direktes Lesen am Feld (14)
- scripts/tests/polisa_real_visit_board_retire_probe.gd: 133:PAR 180:PAR 215:PAR
- scripts/tests/polisa_recruit_controller_verifier.gd: 103:PAR 103:PAR 127:PAR 128:PAR 141:PAR
- scripts/tests/polisa_regular_visit_pilot_guard_verifier.gd: 24:PAR 26:PAR
- scripts/tests/review_completion_ship_access_verifier.gd: 64:ds.phase 65:PAR 67:PAR 67:PAR

### Kommentar (1)
- scripts/tests/mca_g3_station_receipts_verifier.gd: 9:PAR

## Folgerung fuer die Kompatibilitaetsform
1. `_parallel_drop_sequences_by_craft` wird in 12 Test-Stellen direkt per Index gesetzt oder geleert (polisa_*, mca_g3) und in 14 weiteren direkt gelesen: der Controller muss dasselbe Dictionary-Objekt zeigen (Referenz-Property) oder diese Tests muessen auf eine Besitzer-API.
2. Der Checkpoint ersetzt das Dict als Ganzes (`owner.set`) und setzt die Primaersequenz ueber die dynamischen Namen `_drop_sequence_<key>`; die Referenz-Property muss einen Setter besitzen, und die Schluessel-Konkatenation ist per Suche nicht auffindbar (Besitzer braucht eine explizite Einlese-Methode statt dynamischer `set`).
3. Die Primaersequenz-Felder werden von Tests fast nur gelesen (`ds.phase`, `ds.position`, `ds.craft_id`, `ds.lz_position`); Setzer nur in game_time_rules_verifier (Zeilen 343-398), transport_checkpoint_verifier, transport_pilot_choice, mca_r2a, playtest_20261109_actual_craft_return_binding.
4. Hotpath: `_update_drop_sequence` wird je Frame bzw. Tick gerufen; nach der Extraktion keine Kopien des Parallel-Dicts je Aufruf und keine Vollscans (Vergleichswerte in der Messtabelle).

