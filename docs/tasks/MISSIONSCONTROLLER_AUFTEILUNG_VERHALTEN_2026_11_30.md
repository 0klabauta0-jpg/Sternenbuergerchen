# Missionscontroller-Aufteilung: Verhalten und Kompatibilitaet (Vorher/Nachher, 30.11./01.12.2026)

Vorher = Worktree `missionscontroller-baseline-20261130` (main 3513a922b, plus nur die drei mca_-Dateien). Nachher = Aufteilungs-Worktree mit umgebautem Controller (E1/E2/E3). Beide nach `--import`, serielle Laeufe ueber run_godot.sh, isoliertes Profil.

## Neue Verifier (nur oeffentliche Einstiege, keine privaten Felder per String)
- `scripts/tests/mca_g1_client_ack_verifier.gd` (zwei ENet-Peers, echte Szene): Flugbefehl -> ausstehend -> Zweitabgabe blockiert (Command-ID unveraendert, Zaehler) -> Quittung -> naechster Befehl; zwei Schiffe parallel; Truppbefehl-Kette mit Rueckmeldung; Host schweigt -> Timeout des Flugbefehls, naechster Befehl wird angenommen, spaete Hostantwort stoert die neue Quittung nicht; Szenenneuaufbau mit ausstehendem Befehl.
- `scripts/tests/mca_g2_pilot_choice_verifier.gd` (echte Szene): Schalter je Schiff, unbekanntes Schiff, Wire-Wert, Speichern/Laden (Wahl wird ueber den Schalter beobachtet), Altstand ohne Feld, kaputte Werte. Nutzt `_publish_transport_checkpoint` (gleicher Einstieg wie campaign_active_scene_preflight.gd:160).
- `scripts/tests/mca_g3_station_receipts_verifier.gd` (erbt von polisa_shuttle_real_ground_verifier): Abflugbeleg lesbar/verifizierbar, fremde Person/Schiff/gefaelscht, zweite Controllerinstanz erkennt den Beleg nicht, Anfragekennung bei Aufnahme (fehlend, Konflikt), Besatzungsuebergabe ohne Kennung, Wiederholung des Heimat-Aufraeumens liefert denselben Beleg.

## Vorher/Nachher
| Lauf | vorher | nachher |
|---|---|---|
| mca_g1 | 39/0 | 39/0 |
| mca_g2 | 21/0 | 21/0 |
| mca_g3 | 30/0 | 30/0 |
| mca_owner_units | n/a | 48/0 |
| flight_command_ack_enet | 39/0 | 39/0 |
| task_1114 pending card | 13/0 | 13/0 |
| task_1155 | 17/0 | 17/0 |
| review_20261102_p2_dropship_hud | 27/0 | 27/0 |
| transport_pilot_choice | 24 checks, 0 fail | gleich |
| pilot_stays_aboard_20261127 | 61/0 (+Loop 63/0) | gleich |
| pilot_choice_continue (Datei-Continue) | 66/0 (+Loop 68/0) | gleich |
| polisa_shuttle_real_ground | 16/0 | 16/0 |
| polisa_recruit_controller, polisa_shuttle_dispatcher | exit 0, PASS-Zeile | gleich |
| **vorbestehend rot, identisch** task_1113 | 10/6 | 10/6 |
| **vorbestehend rot, identisch** task_1116 | 10/6 | 10/6 |
| **vorbestehend rot, identisch** polisa_shuttle_full_loop | 16/2 | 16/2 |
| **vorbestehend rot, identisch** polisa_real_roundtrip | `Entire crew exits to ground` (12/1) | gleich |

Keine Abweichung zwischen vorher und nachher.

## Vorbestehende rote Faelle (am unveraenderten main)
- task_1113 / task_1116: Fixture ohne Laufzeitkontext (Hex-Karten verlangen ihn, siehe RF_N2): Quittung per Snapshot, Host-Reject, Timeout-Probe und Truppbefehl-Host-OK schlagen fehl. flight_command_ack_enet und mca_g1 (mit Kontext) decken dieselben Pfade gruen ab.
- polisa_shuttle_full_loop: `actual base Hex movement and boarding starts return flight`, `return flight completes station landing...`.
- polisa_real_roundtrip: `Entire crew exits to ground`.

## Tests mit privaten Controllerfeldern per String
- flight_command_ack_enet_verifier.gd:86 get `_network_dropship_feedback_by_craft`
- review_20261102_p2_dropship_hud_verifier.gd:149,152 set `_pending_network_dropship_commands_by_craft`
- task_1114_...polish.gd:29,64 set `_pending_network_dropship_commands_by_craft`
- task_1155_...retirement.gd:43 set `_network_dropship_feedback_by_craft`, :46 set `_pending_network_dropship_commands_by_craft`
- task_1113_...guard.gd:74 call `_advance_network_dropship_pending`
- transport_pilot_choice_20261130_verifier.gd: FIELD `_pilot_stays_aboard_by_craft` per get/set; plus Aufruf `_is_pilot_kept_aboard`, `_is_pilot_disembark_selected`
- Private Methodenaufrufe G2: air_arrival_circle_verifier.gd:479, pilot_stays_aboard_20261127_verifier.gd:26-30,112, playtest_20261109_singleplayer_loop_smoke.gd:296, ui_runde0_capture_probe.gd:794, pilot_choice_continue_20261130_verifier.gd, scripts/ui/mission_a5_dropship_presenter.gd:300 (`_is_pilot_disembark_selected`) und :268 (Methodenname per String `_on_mission_dropship_pilot_disembark_pressed`)
- G3: keine Test greift per String auf `_station_*`-Felder zu. Externe Aufrufer ueber Methodennamen: meta_layer_flow.gd:11062-11249, singleplayer_runtime_adapter.gd:1715-1817, polisa_shuttle_dispatcher.gd:117,228, polisa_shuttle_station_lifecycle.gd:44-76; produktiver Aufruf des privaten `_publish_transport_checkpoint` in campaign_active_scene_preflight.gd:160; transport_checkpoint.gd liest/schreibt `_pilot_stays_aboard_by_craft` per `owner.get`.

## Befunde
1. Truppquittung (`_pending_network_fireteam_commands`) hat keinen Timeout: bleibt der Host stumm, bleibt der Feuerteam-GO bis zur Hostantwort gesperrt; es gibt keinen Reset beim Szenenwechsel ausser durch die neue Instanz (Aufrufer request_network_authoritative_fireteam_intent, mission_tactical_sandbox_controller.gd ~2940; Zweit-GO-Sperre bei ~1806). mca_g1 gibt das als `MCA_INFO fireteam_pending_has_no_timeout=true` aus (keine Pruefung).
2. Stationsbelege (`_station_shuttle_*`, `_station_craft_requests`, `_station_handoff_requests`) werden nie geloescht, nur ungueltig (Aktoren frei); sie sind nicht im Transport-Checkpoint, ueberleben also Continue/Neuaufbau nicht (neue Instanz erkennt alte Belege nicht, durch mca_g3 belegt).
3. Die Pilotenwahl wird nach einer Absetzung nicht zurueckgesetzt (gilt dauerhaft je Schiff, nicht nur "naechste Absetzung") und nicht ueber das Netz geroutet (nur lokal).
4. Dropship-Timeout wird je Frame mit `delta` heruntergezaehlt; headless-Laeufe brauchen dafuer mehr als 8 s Wandzeit, mca_g1 wartet daher ereignisbasiert (max 30 s).
5. Barlow-Font-"No loader found": nur im Aufteilungs-Worktree vor dem `--import`; im Baseline-Worktree nach Import 0 Treffer. Kopier-/Importartefakt, kein Befund.
6. G3-Fixtures (real_ground, full_loop) erben vom Controller und nutzen weitere private Felder (`_parallel_drop_sequences_by_craft`, `_update_drop_sequence`, `_apply_selected_mission_dropship_return`) nur als Fixture-Eingabe, ausserhalb der G3-Felder.
7. `commit_station_crew_handoff` hat ausser meta_layer_flow keinen Aufrufer und keinen Erfolgstest; mca_g3 prueft nur die Fehlerpfade.
