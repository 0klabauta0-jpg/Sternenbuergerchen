# KE3–KE8 Kernlaufzeit und Restpunkt C2 (2026-12-05)

## Ziel / Problem
Die Befunde KE3–KE8 aus `docs/reports/CODEREVIEW_2026_12_04.html` gegen den Stand `349dd06b3` prüfen und die noch vorhandenen beheben. KE3 ist derselbe Befund wie C2 aus dem Arbeitsauftrag vom 05.12. (Host-Pause für späte Clients).

## Sichtung gegen den aktuellen Code

| Befund | noch vorhanden | betrifft das Spielen | Aufwand | Ergebnis |
|---|---|---|---|---|
| KE3 / C2 später Client verliert die Host-Pause | ja | ja, Mehrspieler | klein | behoben |
| KE4 Ausbruch-Detailzeile fehlt im Ereignis | ja | ja, Einzelspiel (Ereignisprotokoll) | klein | behoben |
| KE5 Systemhalt in der manuellen Pause stoppt nicht den ganzen Baum | ja | ja, Einzelspiel (Pause + Hauptmenü/Laden) | klein | behoben |
| KE6 Landewiederholung kann sich endlos einreihen | ja | selten, Einzelspiel (Einfrieren) | klein | behoben |
| KE7 Luftaufträge buchen Treibstoff in der Pause | ja | kaum | mittel | offen, siehe unten |
| KE8 totes Feld `_projection_entries_by_id` | ja | nein | klein | behoben |

## Zustandsbesitz
- Pause: Autoload `WorldPause` (`scripts/core/world_pause_runtime.gd`) bleibt einziger Besitzer; nur der Host ändert die manuelle Pause. Neu ist nur ein interner Merker `_manual_applied`, ob die Pause den Baum gerade anhält.
- Landewiederholung: `SimulationRoot` bleibt Besitzer; neuer Merker `_air_landing_retry_tick` (craft_id → Tick).
- Ereignisprotokoll und Ausbruch: kein neuer Zustand; KE8 entfernt einen.

## Umsetzung
- **KE3/C2:** Clients löschen die Host-Pause ohne Spielwelt nicht mehr. Sie behalten den Stand und halten den Baum erst an, wenn ein `world_pause_context` da ist; ohne Spielwelt laufen Ladebild und Menüs weiter. Der Host und das Einzelspiel beenden die Pause wie bisher, wenn die Spielwelt verschwindet.
- **KE4:** `build_communication_event` gibt `detail_text` des Ausbruchs wieder an den Funk-Resolver, wenn er nicht leer ist. Der Funksatz bleibt die Kurzzeile.
- **KE5:** Kommt während der manuellen Pause ein Systemhalt dazu, werden angehobene Darstellungsknoten zurückgesetzt; nach dem Halt werden sie neu angehoben. Die Anhebeprüfung `_runs_while_unpaused()` sieht dabei vom angehaltenen Baum ab.
- **KE6:** Höchstens ein verzögerter Landeversuch je Tick; danach wiederholt der 0,2-s-Takt.
- **KE8:** Feld und beide Schreibstellen entfernt.

## Nicht-Ziele
- Keine Änderung an `meta_layer_flow.gd`, `singleplayer_runtime_adapter.gd`, `mission_tactical_sandbox_controller.gd`, `hex_movement_command_runtime.gd`, `singleplayer_services_presenter.gd`, `location_resource_runtime.gd`.
- KE5-Teilpunkt „Knoten, die erst während der Pause in die Gruppe kommen“: nicht behoben, siehe offene Punkte.

## Offene Punkte
- **KE7** bleibt offen (Designentscheidung, Nit). Start, Landung, Kreisen und Angriff gehen über `singleplayer_runtime_adapter.gd` direkt an `SimulationRoot`; der Start legt die Sortie sofort an. Eine Warteschlange bis zum Fortsetzen bräuchte eine Rücknahme in derselben Pause und eine andere Quittung an die Schiffskarte. Der Adapter ist gesperrt. Vorschlag: eigener Task, wenn der Nutzer Luftbefehle in der Pause anders haben will.
- **KE5-Rest:** Ein Darstellungsknoten, der erst während einer laufenden manuellen Pause in die Gruppe kommt und `INHERIT` hat, bleibt stehen. Menüs der Meta-Ebene sind heute `ALWAYS`; kein Spielpfad bekannt.

## Akzeptanz und Prüfer
- `scripts/tests/world_pause_late_client_verifier.gd` (neu, KE3/C2): echtes localhost-ENet, Client tritt ohne Spielwelt bei.
- `scripts/tests/ke_kernlaufzeit_verifier.gd` (neu, KE5, KE6, KE8).
- `scripts/tests/task_276_tactical_breakout_and_exception_behavior.gd` (erweitert, KE4).
- Nachbarn: `world_pause_verifier`, `world_pause_multiplayer_verifier`, `world_pause_meta_verifier`, `task_365_tactical_event_log_data_layer`, `review_r13_event_log_verifier`, `air_support_laser_verifier`.

## Prüfergebnisse (headless, 05.12.)
- Neu bzw. erweitert, erst rot gegen `349dd06b3`, dann grün: `ke_kernlaufzeit_verifier` 9/0 (vorher 4 FAIL, KE6 51 Landeversuche in einem Bild), `world_pause_late_client_verifier` 11/0 (vorher 6 FAIL), `task_276_…` 92/0 (vorher 1 FAIL).
- Nachbarn grün: `world_pause_verifier` 36/0, `world_pause_multiplayer_verifier` 21/0, `world_pause_meta_verifier` 23/0 (braucht `TEMP` mit `sb_*`-Profil direkt darunter), `task_365_tactical_event_log_data_layer` 24/0, `review_r13_event_log_verifier` 43/0.
- Vorbestehend rot: `air_support_laser_verifier` (Abbruch nach 180 s; `show_air_support_laser` fehlt in `TerrainMap3DView`, unabhängig von dieser Änderung).
- Gegenprüfung C2 (Sonnet, nur Diff und Task-Datei): keine Befunde.
- Für den Sammellauf: `campaign_air_support_real_mission_verifier` (Landewiederholung), `gefechts_save_feuerpause_verifier` (Pause).

## Betroffene Dateien
`scripts/core/world_pause_runtime.gd`, `scripts/core/simulation_root.gd`, `scripts/tactical/tactical_breakout_resolver.gd`, `scripts/tactical/tactical_event_log.gd` und die drei Prüfer.

## Risiken
- KE3: Ein Client, dessen Verbindung während einer Host-Pause abbricht, gilt danach nicht mehr als Client; steht er in einer Spielwelt, bleibt er pausiert, bis die Welt geht. Das war vorher ebenso.

## Statuseintrag (Entwurf)
- 2026-12-05 KE3–KE8 Kernlaufzeit und C2: Späte Mehrspieler-Clients behalten die Host-Pause und halten erst mit geladener Spielwelt an (KE3/C2). Die Ausbruch-Detailzeile steht wieder im Ereignisprotokoll (KE4). Ein Systemhalt in der manuellen Pause stoppt auch Planung und HUD (KE5). Die Landewiederholung kann das Spiel nicht mehr einfrieren (KE6). Totes Feld im Ereignisprotokoll entfernt (KE8). KE7 (Luftbefehle in der Pause) bleibt als Designfrage offen. Task: `docs/tasks/KE_KERNLAUFZEIT_2026_12_05.md`.
