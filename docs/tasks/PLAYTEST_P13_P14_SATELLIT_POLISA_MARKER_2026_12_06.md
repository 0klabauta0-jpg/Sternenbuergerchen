# Playtest exe 53acf8a, Punkte 13 und 14: Abheben mit den Satellitendaten direkt nach Polisa, Kartenbeschriftungen nur in der Nähe

Stand: 06.12.2026 · Quelle: Playtest-Befunde `PLAYTEST_BEFUNDE_2026_12_06_exe_53acf8a.md` (Punkte 13 und 14) und Fehlersuche R9 (`FEHLERSUCHE_EXE_2026_12_06.md`)

## Ziel / Problem

**Punkt 13 (Satellitenmission):** Nach dem Bergen und Aufsitzen steht auf dem Schiffsknopf „Rückzug“, obwohl der Auftrag erfüllt ist und das Schiff nur abhebt. Danach kann der Spieler das Datenpad nicht direkt nach Polisa fliegen. Die Hinweiskette schickt ihn erst zur Heimatbasis, und ein Anflug auf Polisa aus dem Orbit wird abgelehnt.

**R9 (Fehlersuche):** Im freien Spiel startete der zweite Ausflug zum Handelsposten beim Abheben direkt Einsatz und Einsatzuhr, ohne Sternkarte.

**Punkt 14 (Karte):** Über der Karte schweben dauerhaft „VICTORY“, „Winner team_alpha“, „objective_capture“ und Ziel- und Routenbeschriftungen aller Schritte („Satellitendaten · sichern“, „Mit dem Schiff zurückkehren · erledigt“). Gewünscht ist:
- Zielbeschriftungen erscheinen erst in der Nähe, etwa 10 bis 20 Felder.
- Händler und Tankservice bleiben sichtbar.
- Englische Debugtexte sieht der Spieler gar nicht.

Nachtrag des Nutzers (über den Dirigenten, 06.12.2026):
- Der Hinweis „Mit dem Chip zum Schiff zurückkehren“ stand schon am Anfang beim Landepad, obwohl man dort gar nicht landen muss. Er soll erst erscheinen, wenn der Chip gesichert ist.
- „Satellitendaten sichern“ soll erst in etwa 10 Feldern im Kreis erscheinen.
- Über dem Satelliten soll eine Rauchsäule stehen, die man von weit sieht.

## Ursache (geklärt am Code, main 53acf8ac7)

- **Knopf:** `mission_a5_dropship_presenter.gd` beschriftet den Rückflugknopf fest mit „Rückzug“. Die Regel, ob ein Abflug ein Rückzug ist, steht schon in `_confirm_campaign_retreat_press`. Bleiben offene Schritte, kommt eine Rückfrage. Ist nur noch der Rückkehr-Schritt offen, zählt der Abflug als erfüllt. Die Beschriftung nutzte diese Regel nicht.
- **Polisa:** Ja, der Einsatz endet heute nach dem Abheben, ohne dass ein Direktflug möglich ist. Zwei Stellen sind beteiligt:
  1. `_on_mission_combat_resolved` (`meta_layer_flow.gd`) setzt nach dem Einsatzende die Einsatzplanung zurück. `_validate_departure_gates` (`singleplayer_runtime_adapter.gd`) verlangt im Zielorbit aber `_has_mission_start_payload()`. Deshalb lehnte der Anflug auf Polisa mit `launch_payload_invalid` („Schiff und Payload sind nicht startbereit“) ab. Belegt im neuen Verifier vor der Änderung.
  2. Die Hinweiskette (`m1_fly_home`, Polisa-Schritte nur mit `chip_home_seen`) und der vorgemerkte Heimkurs der Sternkarte (`home_course_wanted`) führten ausdrücklich erst nach Hause (Entscheidung 01.12.2026, jetzt vom Nutzer überholt).
- **R9:** `SingleplayerRuntimeAdapter.is_campaign_mission()` erkannte im freien Spiel nur `satellite_recovery` und `trade_outpost_visit` als Raumflug. Der Handelsposten lädt seit `e4b407fe0` das Szenario `outpost_recovery`. Deshalb lief der zweite Ausflug über den alten Direktstart (`_begin_active_mission_timer` und `_start_or_update_active_mission`). Das war kein Rest der ersten Sortie.
- **Rückkehrpunkt:** Die Position folgt dem geparkten Schiff (`get_campaign_ground_ship_access`). Solange das Schiff noch nicht steht oder der Schritt `secure_satellite` offen ist, ist der Punkt gesperrt (`blocked`). Er stand dann am Kartenmarker des Landepads, und die Karte zeigte ihn trotzdem mit Ring und Text.
- **Rauch:** Am Satelliten hing die kleine Wolke `grey` mit etwa 2,6 Feldern Steighöhe. Von weit war sie nicht zu sehen.
- **Karte:** `terrain_map_3d_view.gd` zeichnet nach dem Einsatzende `MissionResultLabel3D` (Ergebnis, Gewinnerteam, Siegbedingung, alles englische Kennungen). Ziel- und Routenbeschriftungen entstehen ohne Rücksicht auf die Entfernung.

## Umfang

1. Der Schiffsknopf heißt „Abheben“, wenn der Abflug nichts aufgibt:
   - Ziel erfüllt, nur noch der Rückkehr-Schritt offen,
   - Besuch ohne Auftrag,
   - ein anderes Schiff als das des Auftrags.
   „Rückzug“ bleibt bei offenen Schritten und außerhalb des Einzelspielers. „Rückzug?“ mit Rückfrage bleibt unverändert. Owner der Regel bleibt der Controller (`_dropship_return_is_retreat`, nur lesend).
2. Direkt nach Polisa:
   - Die Sternkarte merkt bei einem Auftrag im Status `pending_upload` den Kurs nach Polisa vor statt nach Hause (`auto_course_location`).
   - Die Hinweiskette führt nach dem Einsatz direkt zum Polisa-Sprung (`m1_fly_home` entfällt, `chip_home_seen` nur noch für den Start an der Basis).
   - Im Zielorbit baut der Flow die Einsatzplanung wie beim Heimstart aus der Schiffsbelegung neu auf (`restage_orbit_payload_for_approach`).
3. R9: Im freien Spiel ist jeder auf der Sternkarte gewählte Ort (außer der Heimatbasis) ein Raumflug. Die Prüfung liest `SingleplayerCampaignState.selected_location_scenario_id()`.
4. Karte:
   - Kein Ergebnisschild mehr.
   - Text und Tafel von Ziel- und Routenbeschriftungen erscheinen nur, wenn eine eigene, lebende Einheit näher als 10 Felder steht. Die Prüfung ist auf 0,25 s getaktet, nie je Bild.
   - An friedlichen Kampagnenorten zeigt die Karte gesperrte Auftragspunkte gar nicht (`is_hidden_until_unlocked`). „Mit dem Chip zum Schiff“ erscheint erst nach dem Sichern und dann am gelandeten Schiff.
   - Rauchsäule über dem Satellitenwrack: neues Preset `column` in `data/fx/wreck_smoke.json`, 24 Teilchen, 9 s, etwa 20 Welteinheiten Steighöhe, ein Draw Call. Neue optionale Preset-Werte im Baustein `wreck_smoke.gd`: `keep_scale`, `alpha_hold` und `puff_core`. `grey` und `black` bleiben unverändert. Die Messwerte gingen vor dem Einbau an den Dirigenten.
   - Der Bodenring bleibt. Händler und Tankservice (`trade_service`, `refuel`) sind immer beschriftet.

## Nicht-Ziele

- Kein neuer Auftragsschritt „Daten nach Polisa“. Hochladen bleibt in der Polisa-Verwaltung (`campaign_upload`).
- Kein Umbau des Mehrspieler-Evakuierungsablaufs.
- Die englische Zielanzeige „OBJ … CAP %“ der Eroberungsmodi (nicht in der Kampagne) bleibt. Sie ist als Folgepunkt notiert.
- Keine Änderung an Treibstoffpreisen oder Routen.

## Contracts / Dokumente

- `docs/dev/mission_evacuation_abort_contract.md` (Abschnitt „Beschriftung des Schiffsknopfs“ ergänzt)
- `docs/dev/campaign_casualty_retreat_contract.md` (Rückzugsregel, unverändert)
- `docs/dev/orbit_quantum_travel_contract.md` (Abheben getrennt vom Missionsanflug)
- `docs/dev/mission_interaction_point_contract.md` (Abschnitt „Beschriftung auf der Karte“ ergänzt)

## Akzeptanzkriterien

- Ziel erfüllt und alle an Bord: Der Knopf heißt „Abheben“. Er beendet den Einsatz als erfüllt, der Auftrag steht auf `pending_upload`.
- Danach ist auf der Sternkarte der Kurs nach Polisa vorgemerkt, und der Pfeil zeigt auf „Start“. Sprung, Anflug, Landung, Weg zum Datenterminal und Hochladen gelingen ohne Heimatbasis.
- Im freien Spiel startet der zweite Ausflug zum Handelsposten beim Abheben weder Einsatz noch Uhr.
- Fern vom Satelliten (über 10 Felder) zeigt die Karte keine Zielbeschriftung, nah (8 Felder) schon. Vor dem Sichern zeigt die Karte keinen Rückkehrpunkt. Danach steht er am gelandeten Schiff. Über dem Wrack steigt die Rauchsäule auf und kostet höchstens 0,5 ms GPU. Händler und Tankservice sind immer beschriftet. Nach dem Einsatz steht kein „VICTORY“, „Winner“ oder „objective_capture“ auf der Karte.

## Betroffene Dateien

- `scripts/tests/mission_tactical_sandbox_controller.gd` (Knopfbeschriftung)
- `scripts/ui/star_map_screen.gd` (vorgemerkter Kurs)
- `data/campaign_hint_arrows.json` (Kette Mission 1)
- `scripts/meta/meta_layer_flow.gd`, `scripts/meta/singleplayer_runtime_adapter.gd`, `scripts/core/singleplayer_campaign_state.gd` (Planung im Orbit, R9)
- `scripts/terrain/terrain_map_3d_view.gd` (Beschriftungen, gesperrte Punkte)
- `scripts/terrain/place_reference_dressing.gd`, `scripts/terrain/wreck_smoke.gd`, `data/fx/wreck_smoke.json` (Rauchsäule)
- Verifier:
  - neu: `satellite_direct_polisa_verifier.gd`, `map_marker_proximity_labels_verifier.gd`, Messsonde `wreck_smoke_column_cost_probe.gd`, Bildsonde `wreck_smoke_column_capture_probe.gd`
  - angepasst: `wreck_smoke_verifier.gd` (Satellit hat die Säule)
  - angepasst: `guided_campaign_c_probe.gd` (Haken nach dem Abheben, Knopftext), `usability_m1_paket_a_verifier.gd`, `task_160/170/505` (kein Ergebnisschild)

## Lokale Prüfung

Siehe Abschnitt „Ergebnisse“ unten und `docs/IMPLEMENTATION_STATUS.md`.

## Risiken / offene Punkte

- `restage_orbit_payload_for_approach` liest die Schiffsbelegung des Heimatbildschirms, wie der Heimstart. Bei mehreren Schiffen im All muss der Playtest zeigen, dass immer das richtige Schiff gewählt wird.
- Die Naehe-Regel braucht das Nebel-Team der Ansicht. Ohne Nebel-Team bleibt alles beschriftet, wie bisher.
- Der Weg Heimatbasis → Polisa mit Daten an Bord funktioniert weiter (Kettenschritte `m1_polisa_pilot/board/takeoff`).
- `wreck_smoke` `grey`/`black` (Wracks): Die Billboards verwerfen die Teilchengröße (ohne `keep_scale`), jedes Teilchen ist etwa 1 Einheit groß. Absichtlich unverändert, Folgepunkt.
- Repo: `satellit_01.glb.import` samt Textur und zwei svg-Importe (`inspect`, `orbit_map`) fehlen im Repo. In frischen Checkouts lädt der Satellit deshalb nicht. Lokal nur unversioniert ergänzt, Folgepunkt.

## Ergebnisse (06.12.2026)

Headless, sofern nicht anders genannt; jeder Lauf mit eigenem `--log-file`.

| Prüfer | Vorher (HEAD 53acf8ac7) | Nachher |
|---|---|---|
| `satellite_direct_polisa_verifier` (Fenster, Bilder) | 27/6 (Knopf „Rückzug“, Kette Heimflug, Sprungziel Heimat, Polisa nicht erreicht, keine Nähe-Regel) | 58/0 |
| `guided_campaign_c_probe` | – | 48/0 |
| `map_marker_proximity_labels_verifier` | 5/9 | 17/0 |
| `usability_m1_paket_a_verifier` | – | 57/0 |
| `wreck_smoke_verifier` | – | 37/0 |
| `wreck_smoke_column_cost_probe` (Fenster 1920×1080) | – | 9/0 |
| `task_1046_terrain_mission_status_payload_signature_guard` | – | 12/0 |
| `task_160_tactical_playability_verifier` | 13/9 | 14/8 (die 8 sind vorbestehend) |
| `task_170_performance_warning_gate_verifier` | 59/3 | 59/3 (gleiche Liste, vorbestehend) |
| `task_505_frontier_probe_large_map_playtest_hotfix` | 7 Fehler | 6 Fehler (vorbestehend) |
| `playtest_20261109_singleplayer_loop_smoke` (R9) | 34/1 (Zeitüberschreitung beim Anmarsch zu `satellite_data`) | 85/1 (R9-Prüfung „outpost_recovery takeoff loads no mission and starts no mission timer“ grün; verbleibend Zeitüberschreitung beim Anmarsch zu `trade_service`, gleiche Fehlerklasse wie vorher) |

Rauchsäule, gemessen mit `wreck_smoke_column_cost_probe`, 4 Blockpaare zu je 240 Bildern:
- GPU: fern +0,008 ms, nah +0,019 ms.
- Draw Calls: +1.
- CPU: Der Unterschied liegt unter der Schwankung, weil parallele Godot-Läufe die Maschine belasten.

Bildbelege im Notizordner `p13_p14_bilder/`:
- `vorher/` und `nachher/`: Fern am Landeplatz, nah am Satelliten, Abheben-Knopf und Sternkarte nach dem Einsatz. `nachher/` enthält zusätzlich die Polisa-Verwaltung.
- `rauch/`: fern und nah, je `before` und `after`, dazu `rauch_vergleich_vorher_nachher.png`.

