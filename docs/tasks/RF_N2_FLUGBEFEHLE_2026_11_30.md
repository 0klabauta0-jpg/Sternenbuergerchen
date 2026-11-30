# RF-N2 · Flugbefehle vollständig replizieren und quittieren

Branch `task/rf-n2-flugbefehle-20261130` (Basis `5cf155cba` = Main `cbc63dc49` plus Doku). Paket N2 aus `REVIEWFIXES_AUFTRAG_2026_11_30.md`, Sammelübersicht `REVIEWFIXES_2026_11_30.md`.

## Ziel / Problem
Nach einem angenommenen Flugbefehl (Anflugstil, Anflugart, Ankunft) bleibt das Schiff beim Client bis zu 8 s für Folgebefehle gesperrt, obwohl der Host den Befehl übernommen hat und die Karte in der UI als „HOST OK“ gemeldet wird.

## Ursache (am Code bestätigt, zusätzlich durch roten Test)
1. `MultiplayerSnapshotContract._normalize_mission_drop_cards` übernahm `approach_angle`, verwarf aber `approach_style`, `approach_path` und `arrival_mode`. Der Host-Controller schreibt die Felder in jede Schiffskarte (`_write_current_mission_dropship_state_to_card`, `_sanitize_mission_dropship_card`), die Teamprojektion lässt sie durch, erst die Normalisierung vor dem Versand entfernt sie.
2. Der Client schreibt die Felder nie lokal (der Klick läuft über `request_network_authoritative_dropship_command`). `_does_authoritative_dropship_card_satisfy_pending` liest sie daher aus der gemergten Snapshot-Karte, bekommt den Standardwert (`sanitize_*("")`) und erkennt einen Nichtstandardwert nie als erfüllt. Die ausstehende Quittung bleibt bis `NETWORK_DROPSHIP_PENDING_TIMEOUT_SECONDS` (8 s) stehen, und `request_network_authoritative_dropship_command` verweigert jeden weiteren Befehl für dieses Schiff.
3. Zweitbefund aus dem Verifier, gleiches Symptom: `apply_authoritative_mission_dropship_snapshot` kehrt bei unverändertem Snapshot-JSON vor dem Quittungsvergleich zurück. Ein erneuter Klick auf den schon aktiven Wert (die aktive Taste ist bedienbar) ändert den Hoststand nicht, der nächste Snapshot ist identisch, die Quittung wurde nie geprüft, Sperre bis zum Timeout.

Pfad: Client-Klick → `request_network_authoritative_dropship_command` (pending je `craft_id`, Command-ID `dropship:<peer>:<seq>:<craft>:<typ>`) → `submit_multiplayer_command` (RPC, Laufzeitkontext) → Host `request_command` → `submit_network_command_for_peer` (Befehlsvertrag prüft Wert, Team, Schiff, Feuerteam) → `dropship_command_committed` → `apply_authoritative_dropship_command` → `_select_approach_style/_path/_arrival_mode` → `_store_selected_mission_dropship_plan` → Snapshot-Kontext → `MultiplayerSnapshotContract` → `MultiplayerVisibleSnapshotProjection._dropship` → Client `apply_authoritative_mission_dropship_snapshot` → `_apply_authoritative_dropship_pending_snapshot` → Freigabe.

## Schiffsbindung der Quittung (geprüft, kein Fix nötig)
Die ausstehende Quittung liegt je `craft_id` (`_pending_network_dropship_commands_by_craft`). Der Snapshot-Vergleich nimmt nur die Karte dieses Schiffs, die Hostantwort ordnet über `craft_id` und Command-ID zu (`_apply_network_dropship_command_result`). Ein fremdes Schiff mit dem erwarteten Wert, ein Snapshot mit altem Wert, eine Antwort mit veralteter Command-ID und eine Antwort für ein anderes Schiff lösen die Quittung nicht aus. Die Gegenprobe im Verifier belegt das; es wurde nichts geändert.

## Umfang
- `scripts/multiplayer/multiplayer_snapshot_contract.gd`: die drei Felder je Karte, optional (fehlend bleibt fehlend, Altstand), vorhandener Wert über `AirDefenseApproachPlan.sanitize_*` (unbekannt → Standard, wie im Controller).
- `scripts/tests/mission_tactical_sandbox_controller.gd`: im Dedupe-Zweig von `apply_authoritative_mission_dropship_snapshot` den vorhandenen Quittungsvergleich ausführen (7 Zeilen). Kein Umbau.
- Neuer Verifier `scripts/tests/flight_command_ack_enet_verifier.gd`.
- Vermerk in `docs/dev/multiplayer_snapshot_replication_contract.md`.

## Nicht-Ziele
`multiplayer_map_manifest.gd`, `multiplayer_world_runtime.gd`, `multiplayer_lobby_screen.gd` (Paket N1), Terrain/Navigation. Kein Umbau der Quittungslogik, kein neuer Timeout, keine Änderung an Befehlsvertrag oder Hostannahme. `set_lz`/`set_dropship_approach`/`call_dropship`/`return_dropship` waren nicht betroffen (ihre Felder wurden schon repliziert).

## Contracts / Dokumente
`docs/dev/multiplayer_snapshot_replication_contract.md`, `docs/dev/multiplayer_world_runtime_contract.md` (Laufzeitkontext auf Hex-Karten), `docs/tasks/FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15.md` (Stil/Art/Ankunft je Schiff).

## Akzeptanzkriterien
- Zwei echte Peers über ENet: der Client setzt je Feld einen zulässigen Nichtstandardwert (`aggressiv`, `tief`, `circle`); der Host-Zustand der Karte trägt den Wert, der Client empfängt ihn, die Quittung wird innerhalb des bestehenden Timeouts freigegeben (kein `HOST TIMEOUT`), `HOST OK` erscheint, der nächste gültige Befehl für dasselbe Schiff wird sofort angenommen (kein gesperrter Befehl), die andere Schiffskarte bleibt unverändert.
- Wiederholter identischer Wert wird freigegeben.
- Fremdes Schiff und veraltete Antwort lösen die Quittung nicht aus; erst die echte Hostantwort gibt frei.
- Fehlende optionale Felder bleiben verträglich (Dedupe/Merge unverändert).

## Betroffene Dateien
`scripts/multiplayer/multiplayer_snapshot_contract.gd`, `scripts/tests/mission_tactical_sandbox_controller.gd`, `scripts/tests/flight_command_ack_enet_verifier.gd` (neu), `docs/dev/multiplayer_snapshot_replication_contract.md`, diese Datei.

## Lokale Prüfung
Aufruf: `run_godot.sh <worktree> res://scripts/tests/<name>.gd` (isoliertes Profil; einmal `--import`).

Verifier `flight_command_ack_enet_verifier.gd` (zwei Peers, Laufzeitkontext `team_alpha` gebunden, damit der Weg über die echte Teamprojektion läuft; ohne Kontext sendet der Client auf Hex-Karten keinen Befehl):

| Stand | Schlusszeile |
|---|---|
| vorher (Stand `5cf155cba`) | `=== RESULTS: 19 passed, 20 failed ===` – Quittung nach 6001 ms nicht freigegeben, empfangener Wert fehlt, Folgebefehl gesperrt, `HOST TIMEOUT` |
| Snapshotvertrag gefixt | `=== RESULTS: 31 passed, 8 failed ===` – drei Befehle grün, Wiederholung desselben Werts bleibt gesperrt (Dedupe) |
| Dedupe gefixt | `=== RESULTS: 33 passed, 6 failed ===` – Rest war die Gegenprobe: der SceneTree pollt eigene MultiplayerAPIs selbst, der Host war nicht still (Verifier-Fehler) |
| Verifier korrigiert (`multiplayer_poll=false` in der Probe) | `=== RESULTS: 39 passed, 0 failed ===` (`RUN_GODOT exit=0`) |

Regression nach beiden Fixes (Stand `4c59a44a9`):

| Verifier | Schlusszeile |
|---|---|
| `task_168_multiplayer_snapshot_contract_verifier` | `=== RESULTS: 20 passed, 0 failed ===` |
| `multiplayer_visible_snapshot_projection_verifier` | `passed=20 failed=0` |
| `air_arrival_circle_verifier` | `passed=166 failed=0` |
| `approach_profile_flow_verifier` | `passed=39 failed=0` |
| `air_defense_approach_landing_verifier` | `passed=26 failed=0` |
| `flight_command_ack_enet_verifier` | `=== RESULTS: 39 passed, 0 failed ===` |
| `task_1113_...double_submit_guard` | `10 passed, 6 failed` – identisch zum Lauf vor den Fixes (siehe Risiken) |

## Risiken / offene Punkte
- Die Quittung gilt weiterhin schon, wenn ein Snapshot den Zielwert zeigt, auch bevor die Hostantwort eintrifft (unverändertes Verhalten, auch im Dedupe-Zweig). Kein Fehler: der Wert ist dann bereits Hoststand.
- Fehlt dem Host-Snapshot ein optionales Feld, behält der Client seinen lokalen Wert (Merge). Heute schreibt der Host die Felder immer; Altstände sind verträglich, aber nicht „zurücksetzend“.
- `task_1113_connected_dropship_pending_feedback_double_submit_guard.gd` ist bereits vor dieser Änderung rot (6 Fehler, Basislauf identisch): seine Fixture bindet keinen Laufzeitkontext, der Client sendet auf der Hex-Karte nichts. Nicht Teil von N2; Folgepunkt: Fixture wie im neuen Verifier um `bind_multiplayer_runtime_context` ergänzen.
- Die Worktree-Läufe zeigen Importfehler für `art/figuren_soldat_20261128/*` (fehlende Texturen im Worktree); sie berühren diesen Pfad nicht.

## Pflichttabelle (Abschnitt 4)

| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| RF-N2 `4c8226c3c` (Snapshotvertrag) und `4c59a44a9` (Dedupe-Quittung) | Flugbefehl je Schiff: vom Host angenommener Anflugstil, Anflugart und Ankunft (Gameplay-Wahrheit) sowie die ausstehende Clientquittung (kurzlebiger Ablaufzustand) | Host-Controller/`SimulationRoot` bleibt Owner der Karte; Client-Controller bleibt Owner der ausstehenden Quittung (Anzeige/Ablauf) → unverändert | keiner – der Fix betrifft das Drahtformat des Snapshotvertrags und einen Early-Return im Quittungsaufruf; Host bleibt Owner | Controller liest die Projektion der Karte für den Quittungsvergleich und schreibt Quittung/Rückmeldung selbst | `flight_command_ack_enet_verifier.gd`: zwei Peers, 39/0, nächster Befehl angenommen |
