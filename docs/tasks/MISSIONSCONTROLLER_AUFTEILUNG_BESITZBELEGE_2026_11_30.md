# Missionscontroller-Aufteilung · Besitzbelege G1–G3 (Phase A, 30.11.2026)

Bezug: `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`. Stand: Worktree `task/missionscontroller-aufteilung-20261130`, Controller `scripts/tests/mission_tactical_sandbox_controller.gd` (41.105 Zeilen). Nur gelesen, kein Code geändert. Zeilen = Controller, sofern nicht anders genannt.

Lebenszeit allgemein: Der Controller lebt so lange wie seine Ortsinstanz. `meta_layer_flow.gd` hält Orte resident in `_location_registry` und nutzt sie beim erneuten Besuch weiter (9364-9372). Im Mehrspieler gilt: eine Missionsszene pro Sitzung (`multiplayer_lobby_screen._active_mission/TacticalController`). Ein Datei-Continue baut eine neue Szene, also einen neuen Controller mit leeren Feldern. `_exit_tree` (4461) räumt keine der drei Gruppen ab.

## G1 · Client-Netzquittungen (Missionsschiff- und Truppbefehle)

**Felder (590-599), nur im Arbeitsspeicher, kein Speicherformat**

- `_network_dropship_command_sequence:int` und `_network_fireteam_command_sequence:int` sind Zähler für die `command_id` (`dropship:<peer>:<seq>:<craft>:<type>`, `fireteam:<peer>:<seq>:<ft>:<type>`).
- `_pending_network_dropship_commands_by_craft`: craft_id → {command_id, command_type, phase `request_sent`/`accepted_waiting_snapshot`, remaining_seconds (Timeout 8 s), payload, compact_line}. Der Eintrag bleibt bis zur Bestätigung durch den Host-Snapshot, bis zur Ablehnung oder bis zum Timeout.
- `_network_dropship_feedback_by_craft`: craft_id → {compact_line, tone `blocked`/`success`, remaining_seconds 3 s}. Kurzlebige Rückmeldung nach dem Ende eines Pending-Eintrags.
- `_network_dropship_pending_timeout_count` und `_network_dropship_pending_blocked_submit_count` sind Diagnosezähler.
- `_pending_network_fireteam_commands`: fireteam_id → Kopie des Commands. **Kein Timeout.**
- `_network_fireteam_command_feedback`: einzelnes Dict mit der letzten Truppquittung.

**Schreiber**

- Lokaler Auftrag: `request_network_authoritative_dropship_command` (2881) erhöht den Zähler, löscht das Feedback, setzt den Pending-Eintrag und erhöht `blocked_submit_count`. `request_network_authoritative_fireteam_intent` (2930) erhöht den Zähler und setzt den Pending-Eintrag.
- Hostresultat: `_apply_network_dropship_command_result` (2676) setzt die Phase oder löscht den Eintrag und ruft `_set_network_dropship_result_feedback` auf (2744). `_apply_network_fireteam_command_result` (2972) löscht den Pending-Eintrag und setzt das Feedback.
- Remote-Snapshot: `_apply_authoritative_dropship_pending_snapshot` (2756) läuft aus `apply_authoritative_mission_dropship_snapshot` (2573-2576 bei Dedupe, 2602). Es löscht den Pending-Eintrag und setzt Feedback `success`, sobald die Karte den Befehl erfüllt (`_does_authoritative_dropship_card_satisfy_pending` 2778).
- Zeit: `_advance_network_dropship_pending(delta)` (2712) baut Pending-Einträge und Feedback ab und erhöht `timeout_count`.
- Auf dem Host ruft `request_*` das Resultat sofort synchron auf (2921, 2962).

**Eintrittspunkte**

- Hostresultat: Signal `SimulationRoot.network_command_result_received` → `Callable(self,"_on_network_command_result_received")` (2426-2428). Die Verteilung läuft über `source_context` (`mission_dropship_ui`, `mission_fireteam_go`, `mission_interaction_use_intent_command`; sonst fire_rule).
- Spieler-UI: 3830, 4192, 13993, 15392/15402/15412/15460 sowie `_try_submit_connected_client_fireteam_orders` (1806, 1819).
- Pro Frame: `_process` → `_advance_network_dropship_pending` (890).

**Leser**

- `_is_network_dropship_command_pending` (2697) wird bei Panel-/Kartenbau gelesen: 13650, 13843, 13908, 13937, 13972, 14200, 15364.
- `_is_completed_empty_mission_dropship_card` (12969).
- `_get_mission_dropship_card_feedback_text/_tone` (15740-15756).
- Diagnose: `get_network_dropship_pending_debug_snapshot` (2701, `duplicate(true)`) und `get_network_fireteam_command_feedback_snapshot` (2996).

**Externe Zugriffe, auch über Strings**

- Produktiv:
  - `scripts/ui/mission_a5_dropship_presenter.gd` ruft 209 `call("_is_network_dropship_command_pending")` und 308/317 `call("_get_mission_dropship_card_feedback_text/_tone")` auf.
  - `scripts/ui/multiplayer_lobby_screen.gd` ruft 216 und 425 `get_network_fireteam_command_feedback_snapshot` auf, außerdem 401 `get_network_dropship_pending_debug_snapshot` (nur `pending_count`) und 406/411 `request_network_authoritative_dropship_command`.
- Tests mit `set`/`get` auf rohe Felder:
  - `review_20261102_p2_dropship_hud_verifier.gd` 149/152 setzt `_pending_network_dropship_commands_by_craft`.
  - `task_1114_connected_dropship_pending_card_visual_polish.gd` 29/64 macht dasselbe.
  - `task_1155_contact_focus_empty_dropship_surface_retirement.gd` 43/46 setzt Feedback und Pending.
  - `flight_command_ack_enet_verifier.gd` 86 liest `get("_network_dropship_feedback_by_craft")`.
- Tests mit `call` auf private Methoden:
  - `flight_command_ack_enet_verifier.gd` 117/120 ruft `_on_network_command_result_received` auf.
  - `task_1113_…` 74 und `task_1114_…` 93 rufen `_advance_network_dropship_pending` auf.
  - `task_1114_…` 51 ruft `_apply_network_dropship_command_result` auf.
  - `campaign_casualty_departure/_player_boarding/_craft_loss_crew_verifier` rufen `_get_mission_dropship_card_feedback_text` auf.
- Diagnose-API: `task_1113`, `task_1115` und `task_1116` lesen über die Debug- und Feedback-Snapshots.
- Checkpoints und `scenes/**` enthalten keine Treffer.

**Identität und Lebenszeit:** Die Einträge gelten pro Schiff bzw. Trupp und pro lokalem Peer. Sie bleiben so lange wie die Missionsszene der Sitzung bestehen. Für Szenenabbau, Rejoin oder Peer-Wechsel gibt es keinen Reset. Fehlt die Hostantwort, gibt der Schiffseintrag nach 8 s frei. **Der Trupp-Pending-Eintrag bleibt dann ohne Timeout für immer gesperrt („WARTE AUF HOST“).** Das ist ein bestehender Befund und wird nicht nebenbei behoben.

**Netzwerk-Interaktion (`_network_mission_interaction_*`, 587-601): getrennt halten.** `_network_mission_interaction_feedback` hat zwei Schreiber:

- die Quittung, also Submit 3249 und Resultat 3281,
- die replizierte Fortschrittsprojektion `_apply_network_mission_interaction_progress_surface` (3063, Fingerprint/Count 3107-3112).

Das Feld ist damit überwiegend Anzeigeprojektion des Host-Snapshots und keine reine Quittung. Sieben Tests setzen es direkt per `set`: task_1095, 1096, 1098, 1100, 1103, 1104 (×2). Es fließt außerdem in die periodische HUD-Signatur ein (6012-6013). Echter Quittungszustand ist nur `_network_mission_interaction_request_pending`, ebenfalls ohne Timeout.

Empfehlung: In G1 die Quittungs-API so schneiden, dass ein späterer Schritt `interaction_pending` aufnehmen kann. Feedback- und Fortschrittsprojektion bleiben vorerst am Controller. Ein Folgeschritt trennt erst die Quittung von der Fortschrittsprojektion. Ebenfalls nicht in G1: `_fire_rule_authority_feedback` (773, 2661), das dieselbe Signalverteilung nutzt.

**Vorschlag Owner `scripts/mission/mission_network_command_receipts.gd` (RefCounted, hält den Zustand selbst)**

- Erzeugung: einmal im Controller beim Deklarieren oder in `_ready`.
- Lebensende: mit dem Controller. Zusätzlich `reset()` für Rejoin oder neue Sitzung.
- Commands:
  - `begin_dropship(peer_id, craft_id, command_type, payload) -> {ok, command_id, reason:"pending"}`. Erhöht bei Sperre selbst `blocked_submit_count` und löscht altes Feedback.
  - `apply_dropship_result(result) -> {matched, accepted, line}`.
  - `apply_dropship_cards(cards) -> int` (Anzahl der bestätigten Einträge).
  - `advance(delta) -> {expired:[craft_ids], feedback_expired:bool}`, mit frühem `return` bei zwei leeren Dicts.
  - `begin_fireteam(peer_id, ft, type, command) -> {ok, command_id}`.
  - `apply_fireteam_result(result) -> feedback`.
- Lesen: `is_dropship_pending(craft)`, `get_dropship_card_feedback(craft) -> {text, tone}` (ohne Kopie, einzelnes Feld), `is_fireteam_pending(ft)`, `get_pending_count()`, `get_dropship_debug_snapshot()` (deep copy, nur für Diagnose), `get_fireteam_feedback_snapshot()`.
- Reine Hilfen ins Owner: `action_label(type)` und `card_satisfies_pending(card, pending)` (preload `AIR_DEFENSE_PLAN` und `APPROACH_ANGLES`; `_sanitize_approach_angle_name` als statische Kopie oder als Callable).
- Am Controller bleiben `_last_command_text`, `_update_ui`, das Senden über `SimulationRoot` und die `source_context`-Verteilung.

**Kompatibilität (dünn delegierend, Speicher nur im Owner)**

- Methoden bleiben: `_on_network_command_result_received` (Signal-Callable und Test), `_apply_network_dropship_command_result`, `_advance_network_dropship_pending`, `_is_network_dropship_command_pending`, `_get_mission_dropship_card_feedback_text/_tone`, beide `get_*_snapshot`, beide `request_network_authoritative_*`.
- Eigenschaften mit get/set auf das Owner-Dict: `_pending_network_dropship_commands_by_craft` und `_network_dropship_feedback_by_craft`. Die Tests ersetzen das ganze Dict, also braucht das Owner-API `replace_dropship_pending(dict)` und `replace_dropship_feedback(dict)`.
- Die übrigen G1-Felder haben keinen externen Zugriff und können entfallen.

**Hotpath**

- `advance()` läuft pro Frame. Ohne `is_empty()`-Fast-Path entsteht unnötige Arbeit. `Dictionary(x)` kopiert nicht, es entstehen also keine Kopien.
- Die Lobby-Playtestschleife (`_process` → 401) ruft pro Frame die Debug-Snapshot-Funktion mit `duplicate(true)` auf. Empfehlung: auf `get_pending_count()` umstellen (eigener kleiner Schritt in der Lobby-Datei).

## G2 · Entscheidung über die nächste Absetzung

**Feld:** `_pilot_stays_aboard_by_craft` (713) bildet craft_id auf bool ab. Ohne Eintrag gilt `PILOT_STAYS_ABOARD_DEFAULT = true` (712). Das Feld ist fachlich getrennt von der aktuellen Besatzung (`_embarked_unit_ids` / `_deployed_unit_ids`).

**Schreiber**

- Spieler-UI und lokaler Command: `request_campaign_pilot_disembark_toggle` (14960). Der Weg läuft über `_on_mission_dropship_pilot_disembark_pressed` (14974) aus `mission_a5_dropship_presenter.gd` 268 (Methodenname als String). Das Kommando kippt den Wert, ruft `_emit_planning_state_changed` auf und liefert `{ok, pilot_disembarks}`.
- Checkpoint-Restore: `transport_checkpoint.publish` (294-296) mit `owner.set("_pilot_stays_aboard_by_craft", …)`. Fehlt das Feld im Altstand, gilt `{}`.
- Es gibt keinen Netzcommand: Die Wahl ist rein lokal und wird nicht repliziert. Es gibt auch kein Aufräumen beim Ausmustern eines Schiffs. Verwaiste Schlüssel filtert erst der Checkpoint-Capture (`_optional_field_for_capture`).

**Leser**

- `_is_pilot_kept_aboard` (14943) → `_drop_units_without_kept_pilot` (14951, Absetzsequenz 38363/38391) und 14986.
- `_is_pilot_disembark_selected` (14970) für den Presenter-Toggle (`mission_a5_dropship_presenter.gd` 300).
- Checkpoint: `capture` (`owner.get`), `owner_stamp` (240 mit `fields.duplicate(true)`), `validate_data` (128-130).

**Externe Zugriffe**

- `transport_checkpoint.gd` liest und schreibt per `owner.get/set(field)` für alle `OPTIONAL_FIELDS`.
- `transport_pilot_choice_20261130_verifier.gd` macht `get/set(FIELD)` (54, 66, 69, 84).
- `call("_is_pilot_kept_aboard"/"_is_pilot_disembark_selected"/"request_campaign_pilot_disembark_toggle")` kommt vor in: pilot_stays_aboard_20261127 (plus die erbenden m2_active_autosave_probe, m2b_autosave_flow, pilot_aboard_save_20261128), pilot_choice_continue_20261130, air_arrival_circle (479), playtest_20261109_singleplayer_loop_smoke (296), ui_runde0_capture_probe (794).

**Identität und Lebenszeit:** Der Wert gilt pro Schiff in der Ortsinstanz. Er überdauert erneute Besuche, weil die Instanz resident bleibt. Datei-Continue stellt ihn über den Transport-Checkpoint wieder her.

**Vorschlag Owner `scripts/mission/transport_next_drop_choice.gd` (RefCounted)**

- Daten: `_stays_aboard_by_craft: Dictionary`.
- Commands: `toggle(craft_id) -> bool` (neuer Wert für „bleibt an Bord“) und `replace_all(map)` für Restore und Tests.
- Lesen: `stays_aboard(craft_id) -> bool` mit Default, `disembark_selected(craft_id)` und `export_for(craft_ids: Dictionary) -> Dictionary` (die heutige Filterlogik des Captures, optional).
- Weitere Commands: `forget(craft_id)` (optional, für das spätere Ausmustern) und `reset()`.
- Kartenprüfung (`_find_mission_dropship_card_entry`) und `_emit_planning_state_changed` bleiben am Controller.

**Kompatibilität:** `_pilot_stays_aboard_by_craft` bleibt als Eigenschaft mit get/set auf den Owner. Der Checkpoint und der Verifier brauchen den String-Feldnamen und den Typ Dictionary. `validate_data` prüft `typeof(... ) == typeof(OPTIONAL_FIELDS[field])`. Der Getter muss deshalb das Owner-Dict zurückgeben und nicht null. `owner_stamp` kopiert per `duplicate(true)`, deshalb reicht die Rückgabe der Referenz. Methoden bleiben: `request_campaign_pilot_disembark_toggle`, `_is_pilot_disembark_selected`, `_is_pilot_kept_aboard`, `_on_mission_dropship_pilot_disembark_pressed`.

**Hotpath:** keiner. Gelesen wird nur bei Absetzung, Panelbau oder Checkpoint.

## G3 · Stationsshuttle-Belege (Polisa)

**Felder (40654-40663)**

- Idempotenz-Belege: `_station_craft_requests` und `_station_handoff_requests` (request_id → {signature, result}).
- Belege je Schiff: `_station_shuttle_departure_receipts`, `_station_shuttle_arrival_receipts` (craft → {landing_polisa, disembark_polisa}), `_station_shuttle_retirement_receipts`, `_station_shuttle_home_cleanup_receipts` und `_station_shuttle_cancel_receipts` (target craft).
- Halbfertige mehrstufige Commits: `_station_shuttle_retirement_pending`, `_station_shuttle_home_cleanup_pending` und `_station_shuttle_cancel_pending`.
- Die Belege enthalten `controller_id = get_instance_id()` und Actor-Instanz-IDs. `verify_*` prüft gegen die Controller-Instanz, ein Beleg ist also an die Szeneninstanz gebunden.

**Schreiber**

| Methode | Zeilen | Was sie schreibt |
|---|---|---|
| `record_polisa_service_departure` | 40667 | Departure-Beleg |
| `record_polisa_service_landing` | 40707 | Arrival-Beleg `landing_polisa` |
| `record_polisa_service_disembark` | 40720 | Arrival-Beleg `disembark_polisa` |
| `retire_polisa_service_ship` | 40750 | Pending, dann Beleg |
| `retire_polisa_service_after_home` | 40808 | Pending, dann Beleg |
| `cancel_polisa_service_transfer` | 14675 | Pending, dann Beleg (14688-14722) |
| `admit_station_craft` | 40941 | Craft-Request |
| `commit_station_crew_handoff` | 41026 | Handoff-Request |

Aufgerufen wird intern aus der Sequenz: 38549, 38788 (departure), 38660 (landing) und 38681 (disembark). Leser sind `verify_polisa_service_*` (40696, 40739, 40797, 40848), `get_polisa_service_departure/_arrival` (40704, 40736) und `begin_polisa_service_return_landing` (40856, nur lesend).

**Externe Zugriffe (nur über öffentliche Methoden, keine Rohfeld-Treffer in scripts/** oder scenes/**)**

- `scripts/meta/meta_layer_flow.gd` 11062-11249: preview/admit/handoff/finalize, teils über Methodenliste mit `has_method`.
- `scripts/meta/singleplayer_runtime_adapter.gd` 1722-1817: verify, get, retire, begin_return.
- `scripts/mission/polisa_shuttle_dispatcher.gd` 117-228: get_departure, can_cancel/cancel, verify_departure.
- `scripts/mission/polisa_shuttle_station_lifecycle.gd` 44-76.
- Tests: die polisa_*-Verifier (8 Dateien), nur über diese Methoden.

**Identität und Lebenszeit:** Die Belege gelten pro Schiff bzw. request_id innerhalb der Polisa-Ortsinstanz. Sie bleiben über erneute Besuche erhalten, weil die Instanz resident ist. Sie werden nicht gespeichert. Nach einem Continue ist die Instanz neu, und `verify_*` schlägt wegen `controller_id` gezielt fehl. Ein Reset findet nie statt.

**Vorschlag Owner `scripts/mission/polisa_station_service_ledger.gd` (RefCounted)**

- Hält nur Belege und Pending-Einträge, mit `_init(controller_instance_id)`. Die `controller_id` in den Belegen bleibt die Instanz-ID des Controllers, sodass extern gehaltene Belege gleich bleiben.
- API: `lookup_request(kind, request_id, signature) -> {state:"new"/"replay"/"conflict", result}`, `store_request(kind, request_id, signature, result)`, `put_receipt(kind, craft_id, receipt)`, `get_receipt(kind, craft_id) -> Dictionary` (Kopie), `get_pending(kind, craft_id)`, `set_pending(kind, craft_id, pending)`, `clear_pending(kind, craft_id)` und `reset()`.
- Die Prüf- und Mutationslogik (Actor-/Hex-/Visit-/Karten-Checks, `MissionSetup.retire_polisa_service_actors`, Kartenfilter, `_parallel_drop_sequences_by_craft`) bleibt am Controller. Sie schreibt Transportzustand, der G3 nicht gehört.
- Der Ledger hat keine Nodes und keine Signale.

**Kompatibilität:** Alle öffentlichen Methoden bleiben am Controller. Feldnamen entfallen, weil es keinen externen Zugriff per String gibt. Das ist die risikoärmste Gruppe.

**Hotpath:** keiner. Die Belegkopien (`duplicate(true)`) entstehen nur bei Ereignissen.

## Reihenfolge und Nachweise (Vorschlag)

1. **G3 zuerst:** keine Rohfeldzugriffe, nur öffentliche Methoden. Nachweis: `polisa_shuttle_full_loop_verifier` und `polisa_shuttle_dispatcher_verifier`.
2. **G2:** Eigenschaft und Checkpoint. Nachweis: `transport_pilot_choice_20261130_verifier`, `pilot_choice_continue_20261130_verifier` (Datei-Continue) und `pilot_stays_aboard_20261127_verifier`.
3. **G1:** Signalpfad, ENet und Eigenschaften für 4 Tests. Nachweis: `flight_command_ack_enet_verifier`, `task_1113`, `task_1114`, `task_1115`, `task_1116` und `task_1155`.

Offene Befunde, nicht Teil dieser Extraktion:

- Truppquittung und Interaktionsquittung haben keinen Timeout und kein Reset bei Rejoin.
- Die Lobby-Playtestschleife ruft pro Frame `duplicate(true)` auf.
- Die Pilotwahl wird im Mehrspieler nicht repliziert. Sie ist ein reiner Kampagnenpfad.
