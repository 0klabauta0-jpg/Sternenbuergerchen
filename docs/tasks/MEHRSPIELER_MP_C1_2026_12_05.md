# Mehrspieler-Befunde MP1–MP8 und C1 aus dem Code-Review vom 04.12. (2026-12-05)

## Ziel / Problem
Die Review-Gruppe MP1–MP8 aus `docs/reports/CODEREVIEW_2026_12_04.html` und Punkt C1 (Review-Kennung MC1) aus
`docs/tasks/ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md` §9 gegen den aktuellen Code prüfen und die noch vorhandenen beheben.

## Sichtung gegen `origin/main` 349dd06b3

| Befund | noch vorhanden | Wirkung | Aufwand | Ergebnis |
|---|---|---|---|---|
| C1 Folgeflugwinkel fehlt im Snapshot | ja | Client-Anzeige springt zurück, Anflugbefehl wird nie quittiert (läuft nach 8 s als TIMEOUT ab) | klein | behoben |
| MP1 Hostname löst Kartenprüfung aus | ja | Client liest/hasht die Karte bei jeder Namensänderung des Hosts neu | klein | behoben |
| MP2 Ortskatalog hasht alle Karten | ja | jeder Kandidat wird frisch gelesen und geparst, Negativergebnis nicht gemerkt | klein | behoben |
| MP3 too_large_for_transfer ohne Hinweis | ja | Bereit-Knopf grau ohne Grund | klein | beim Client behoben; Host-Anzeige offen |
| MP4 Truppbefehl ohne Zeitgrenze | ja | Trupp bleibt bis Szenenende „WARTE AUF HOST“ | klein | behoben |
| MP5 An-Bord-Akteur macht Laden unmöglich | ja (Code) | Laden scheitert mit `staged_actor_state_mismatch`, Erreichbarkeit unbelegt | mittel | offen, siehe unten |
| MP6 Sekunden-Cache veraltet | ja | zweites Speichern in derselben Sekunde liefert alten Hash | klein | behoben |
| MP7 Orbit-Layout ungecacht im Tick | ja | Layout je Radarabfrage neu gebaut | klein | behoben |
| MP8 Rückkehr bei jedem `to_`-Zustand bestätigt | ja | falsches „HOST OK“ im Anflug | klein | behoben |

## Zustandsbesitz
- Missionsschiffkarten und Anflugwinkel: Host-Controller (`mission_tactical_sandbox_controller.gd`, unverändert). Der Snapshot-Vertrag
  reicht `next_approach_angle` nur durch; die Client-Quittungen (`mission_network_command_receipts.gd`) halten nur „warte auf Host“.
- Kartenidentität: `multiplayer_map_manifest.gd` (statischer Identitäts-Cache); Angebotsstand des Clients: `multiplayer_session.gd`.
- Lobby zeigt nur den Zustand aus dem Sitzungsschnappschuss an, sie hält keine eigene Wahrheit.
- Orbit-Layout: reine Autorendaten in `orbit_approach_layout.gd`; `SimulationRoot` liest sie nur.

## Umfang
- C1: `next_approach_angle` (nur gültige Winkel) im Snapshot-Vertrag; Quittung vergleicht bevorzugt diesen Schlüssel.
- MP1: Sitzung kehrt früh zurück, wenn sich das Angebot nur im Feld `author` ändert, und übernimmt das neue Angebot.
- MP2: `check_local_map` vergleicht die Kartenkennung über den gecachten Kern, hasht nur Kandidaten gleicher Kennung frisch
  und merkt sich ein Negativergebnis je Pfad, Dateistand und erwartetem Hash.
- MP6: Dateien, deren Änderungszeit nicht mindestens 2 s zurückliegt, werden nicht gecacht (gleiche Regel wie Gits „racy clean“).
- MP3: Statuszeile der Lobby für `too_large_for_transfer` und `invalid_manifest`.
- MP4: ausstehende Truppbefehle laufen nach `PENDING_TIMEOUT_SECONDS` ab, Rückmeldung „… HOST TIMEOUT“.
- MP7: `SimulationRoot` nutzt an allen 15 lesenden Stellen `build_cached`; `gate_cells` ebenso, mit eigener Kopie.
- MP8: Rückkehr nur bei `to_fob` oder `to_homebase` bestätigt.

## Nicht-Ziele
- Keine Änderung an `meta_layer_flow.gd`, `singleplayer_runtime_adapter.gd`, `mission_tactical_sandbox_controller.gd`,
  `hex_movement_command_runtime.gd`, `singleplayer_services_presenter.gd`, `location_resource_runtime.gd`, `world_pause_runtime.gd`.
- Kein neues Netzprotokoll (Host-Anzeige des Client-Kartenzustands, siehe offen).

## Akzeptanzkriterien
- Die vier neuen Prüfer sind vor der Änderung rot und danach grün.
- Nachbarprüfer zu Manifest, Lobby-Karte und Snapshot bleiben grün.

## Betroffene Dateien
- `scripts/multiplayer/multiplayer_snapshot_contract.gd`, `multiplayer_session.gd`, `multiplayer_map_manifest.gd`
- `scripts/mission/mission_network_command_receipts.gd`, `orbit_approach_layout.gd`
- `scripts/core/simulation_root.gd` (nur `build` → `build_cached`)
- `scripts/ui/multiplayer_lobby_screen.gd` (Statuszeile)
- Prüfer: `scripts/tests/mp_receipts_20261205_verifier.gd`, `mp_map_identity_20261205_verifier.gd`,
  `mp_lobby_map_hint_20261205_verifier.gd`, `mp_orbit_layout_cache_20261205_verifier.gd`

## Lokale Prüfung
`<godot> --headless --path . -s res://scripts/tests/<name>.gd` mit Wegwerfprofil (`APPDATA`, `SB_REVIEW2_USER_DIR`).

## Risiken / offene Punkte
- MP5 (siehe unten).
- MP3: Der Host sieht weiterhin nicht, warum ein Client nicht bereit ist; dafür müsste der Kartenzustand des Clients im
  Peer-Datensatz mitgesendet werden (Protokollerweiterung).
- MP4: Ein abgelaufener Truppbefehl kann vom Host trotzdem noch ausgeführt werden; die nächste Hostantwort mit fremder
  `command_id` wird wie bisher ignoriert. Das gleicht dem Verhalten der Schiffsbefehle.
- Alles nur headless geprüft, kein Mehrspieler-Playtest mit zwei Rechnern.
- Gegenprüfung (Sonnet, nur Diff und Task-Datei): keine Fehler. Hinweise: (1) MP4 entsperrt den Trupp, die Zeile
  „… HOST TIMEOUT“ steht aber nur im Truppfeedback; `_last_command_text` setzt der Controller nur für Schiffe
  (`mission_tactical_sandbox_controller.gd:3010`, gesperrte Datei). (2) Vorbestehend: Eine Rückkehr für ein gelandetes Schiff
  setzt den Kartenzustand `outbound` und wird deshalb nie quittiert, sondern läuft nach 8 s ab. (3) Lobby-Hinweis ergänzt jetzt
  die Statuszeile, statt sie zu überschreiben.

## MP5: bewusst offen
Beim Erfassen (`campaign_active_mission_capture.gd`) dürfen nur der Pilot an Bord oder noch anfliegende Leute außerhalb
des Registers stehen. Anfliegende Leute waren nie abgesetzt und tragen daher immer den Frischzustand; die Gleichheitsprüfung
in `mission_actor_checkpoint_batch.gd:60` greift für sie zu Recht. Fehlschlagen kann sie nur, wenn ein Pilot aussteigt,
verwundet wird und wieder einsteigt. Ob das im Spiel möglich ist, ist nicht belegt. Eine Behebung (gespeicherten Zustand auf den
nicht registrierten Akteur anwenden statt Gleichheit verlangen) gehört in den Ladepfad des Feldzugs und braucht einen langen
Kampagnen-Prüfer (`pilot_aboard_save_20261128_verifier`). Empfehlung: erst Erreichbarkeit im Playtest klären.

## Prüfer (headless, Wegwerfprofil)
| Prüfer | vorher | nachher |
|---|---|---|
| `mp_receipts_20261205_verifier` (C1, MP4, MP8) | 9/8 rot | 17/0 |
| `mp_map_identity_20261205_verifier` (MP1, MP2, MP6) | 8/4 rot | 12/0 |
| `mp_lobby_map_hint_20261205_verifier` (MP3) | 1/2 rot | 3/0 |
| `mp_orbit_layout_cache_20261205_verifier` (MP7) | 4/2 rot | 6/0 |
| Nachbar `review_n3_manifest_identity_cache_verifier` | – | 17/0 |
| Nachbar `review7_lobby_map_consent_verifier` | – | 36/0 |
| Nachbar `mca_r2c_dropship_cards_verifier` | – | 58/0 |
| Nachbar `mca_owner_units_verifier` (Zeile zu MP4 angepasst: prüfte den alten Befund) | – | 48/0 |
| `review_r02_map_selection_verifier` | 17/6 rot | 17/6, vorbestehend rot (Zusatzkarte `editor_e4_testkarte`), unverändert |

Lange Prüfer, die im Sammellauf mitlaufen sollten: `pilot_aboard_save_20261128_verifier`, `anflugwahl_continue_20261201_verifier`,
`orbit_om_map_verifier` (vorher schon 80/2 rot), Mehrspieler-Mehrprozessläufe `review_h1_session_disconnect_multiprocess`,
`m1_host_tick_multilocation_probe`.

## Statuseintrag (Entwurf)
- 2026-12-05 Mehrspieler-Review MP1–MP8 und C1 (`docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md`): Folgeflugwinkel erreicht den
  Client und wird quittiert; Truppbefehle laufen nach 8 s ab; Rückkehr nur auf dem Rückweg bestätigt; Kartenprüfung des Clients
  nicht mehr bei Namensänderung des Hosts und nur für Kandidaten gleicher Kennung, Negativergebnis gemerkt; frisch geschriebene
  Karten werden nicht aus dem Sekunden-Cache bedient; Lobby nennt den Grund bei zu großer oder ungültiger Karte; Orbit-Layout
  gecacht. Offen: MP5 (Erreichbarkeit unbelegt), Host-Anzeige des Client-Kartenzustands. Nur headless geprüft.
