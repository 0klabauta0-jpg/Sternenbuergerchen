# Mehrspieler: offene Punkte aus MP1–MP8/C1 (2026-12-05)

Folgt auf `docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md` (Abschnitte „Risiken / offene Punkte“ und „MP5: bewusst offen“).

## Ziel / Problem
1. **MP5:** Laden scheitert mit `staged_actor_state_mismatch`, wenn ein nicht registrierter An-Bord-Akteur (Pilot) einen anderen
   Zustand trägt als beim Erfassen. Ob das im Spiel erreichbar ist, war unbelegt.
2. **MP3, Host-Seite:** Der Client sieht seit MP3 den Grund für den grauen Bereit-Knopf (Karte zu groß, Angebot ungültig).
   Der Host sieht nur „NICHT BEREIT“.
3. **Rückkehr im Zustand `outbound`:** Eine Rückkehr für ein gelandetes Schiff setzt die Karte auf `outbound`
   (`_apply_selected_mission_dropship_return` → `_begin_drop_sequence_outbound*`). Die Client-Quittung bestätigt nur
   `to_fob`/`to_homebase`, deshalb läuft der Befehl nach 8 s als „HOST TIMEOUT“ ab (vorbestehend).

## Sichtung gegen `origin/main` 7c036c446
| Punkt | Befund im Code | Ergebnis |
|---|---|---|
| MP5 | Der Gleichheitszweig (`mission_actor_checkpoint_batch.gd`, `registry.get_unit(id) != actor`) greift nur für Akteure, die nicht im Einheitenregister stehen. Einsteigen trägt nicht aus dem Register aus: Hex-Pfad `SimulationRoot.embark_hex_ground_actor_group` → `release_hex_ground_unit` gibt nur Hex-Feld und Bewegung frei; Nicht-Hex-Pfad `_apply_dropship_embark_unit_effect` setzt nur `dropship_embarked` und blendet aus. Ausgetragen wird nur bei `tree_exiting` (Akteur weg). Ein Pilot, der ausgestiegen ist, bleibt nach dem Wiedereinsteigen registriert und läuft über `prepare_mission_actor_restore`. Verwundete steigen bei aktiven Verlustregeln gar nicht ein (`request_campaign_crew_boarding` überspringt nicht-`fit`). Nicht registriert an Bord ist damit nur ein Pilot, der nie abgesetzt wurde: er trägt den Frischzustand. | nach Codelage nicht erreichbar, keine Änderung |
| MP3 Host | Peer-Datensatz kennt keinen Kartenzustand; Einrichtungsanfrage des Clients (`_build_player_setup_request`) trägt ihn nicht. | behoben |
| Rückkehr `outbound` | bestätigt, `card_satisfies_pending` kennt `outbound` nicht | behoben |

## Zustandsbesitz
- Kartenzustand des Clients: Client-Sitzung (`multiplayer_session.gd`, `_map_transfer_state`). Der Host hält im Peer-Datensatz
  nur eine gemeldete Kopie (`map_state`, Positivliste) zur Anzeige; sie steuert weder Bereitschaft noch Start.
- Lobby zeigt den Peer-Datensatz nur an.
- Schiffskarten und Rückkehr: Host-Controller (unverändert). Die Client-Quittung hält nur „warte auf Host“.

## Umfang
- MP3: Client sendet `map_state` in der Einrichtungsanfrage und schickt die Anfrage erneut, wenn sich sein Kartenzustand nach einem
  Host-Schnappschuss ändert. Host übernimmt `map_state` (nur bekannte Zustände) in der Lobbyphase. Lobby-Rollenzeile hängt
  „KARTE ZU GROSS“ bzw. „KARTENANGEBOT UNGUELTIG“ an.
- Rückkehr: `outbound` bestätigt `return_dropship`.

## Nicht-Ziele
- Keine Änderung an `mission_tactical_sandbox_controller.gd` (gesperrt), `meta_layer_flow.gd`, Ladepfad des Feldzugs.
- Keine Bereitschafts- oder Startlogik auf Basis des gemeldeten Kartenzustands.

## Akzeptanzkriterien
- `mp_host_map_hint_20261205_verifier` und die neuen Zeilen in `mp_receipts_20261205_verifier` sind vorher rot, danach grün.
- Nachbarn `mp_lobby_map_hint_20261205_verifier`, `review7_lobby_map_consent_verifier` bleiben grün.

## Betroffene Dateien
- `scripts/mission/mission_network_command_receipts.gd`
- `scripts/multiplayer/multiplayer_session.gd`
- `scripts/ui/multiplayer_lobby_screen.gd`
- Prüfer: `scripts/tests/mp_host_map_hint_20261205_verifier.gd` (neu), `scripts/tests/mp_receipts_20261205_verifier.gd`

## Lokale Prüfung
`<godot> --headless --path . -s res://scripts/tests/<name>.gd` mit Wegwerfprofil (`APPDATA`, `SB_REVIEW2_USER_DIR`).

## Risiken / offene Punkte
- MP5 ist nur per Codelesung ausgeschlossen. Ändert ein späterer Pfad den Zustand eines nie registrierten Piloten an Bord
  (etwa Schaden am Schiff, der auf den Piloten durchschlägt), wird der Punkt wieder erreichbar.
- Rückkehr: Wird `return_dropship` für ein Schiff gesendet, das schon `outbound` fliegt, quittiert die Karte sofort; der Host lehnt
  den Befehl dann ab oder ignoriert ihn. Für die Anzeige ist das gleichwertig.
- Nur headless geprüft, kein Zwei-Rechner-Test.
- Gegenprüfung (Sonnet, nur Diff und Task-Datei): keine Fehler. Hinweis: frühe Quittung bei schon fliegendem `outbound`
  (siehe oben, nur Anzeige; eine Ablehnung des Hosts überschreibt die Rückmeldung). Keine RPC-Schleife, Host übernimmt nur
  bekannte Zustände des Absenders.

## Prüfer (headless, Wegwerfprofil)
| Prüfer | vorher | nachher |
|---|---|---|
| `mp_receipts_20261205_verifier` (zwei neue Zeilen zu `outbound`) | 18/1 rot | 19/0 |
| `mp_host_map_hint_20261205_verifier` (MP3 Host, neu) | 1/4 rot | 7/0 |
| Nachbar `mp_lobby_map_hint_20261205_verifier` | – | 3/0 |
| Nachbar `review7_lobby_map_consent_verifier` | – | 36/0 |
| Nachbar `task_1105_coop_lobby_active_spectator_role_readability` | – | 16/0 |

Lange Prüfer, die im Sammellauf mitlaufen sollten: Mehrspieler-Mehrprozessläufe `review_h1_session_disconnect_multiprocess`,
`task_1104_product_lobby_multi_client_parallel_interaction_playtest` (Einrichtungsanfrage trägt jetzt `map_state`).

## Statuseintrag (Entwurf)
- 2026-12-05 Mehrspieler offene Punkte (`docs/tasks/MEHRSPIELER_MP_OFFENE_PUNKTE_2026_12_05.md`): Rückkehr eines gelandeten
  Schiffs (`outbound`) wird beim Client quittiert statt nach 8 s abzulaufen; der Client meldet seinen Kartenzustand mit der
  Spieler-Einrichtung, die Host-Lobby zeigt „KARTE ZU GROSS“ bzw. „KARTENANGEBOT UNGUELTIG“ beim Spieler. MP5 per Codelesung
  als nicht erreichbar eingestuft (Einsteigen trägt nicht aus dem Register aus), keine Änderung. Nur headless geprüft.
