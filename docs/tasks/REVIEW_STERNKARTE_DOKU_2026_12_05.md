# Review-Restpunkte Sternkarte (ST1–ST4, ST6–ST8) und Doku (DO1, DO2) – 05.12.2026

## Ziel / Problem
Die Befunde ST1–ST4, ST6–ST8 und DO1–DO2 aus `docs/reports/CODEREVIEW_2026_12_04.html` gegen den aktuellen Code pruefen und die noch vorhandenen beheben. ST5 ist bereits erledigt (`ST5_SCHIFFE_OHNE_MAUS_2026_12_05.md`).

## Sichtung gegen `origin/main` 349dd06b3

| Befund | noch vorhanden | betrifft Spielen | Aufwand |
|---|---|---|---|
| ST1 Ortsdaten-Wechsel ohne Neuzeichnen | nein, `set_location_snapshot` endet inzwischen mit `queue_redraw()` | – | – |
| ST2 Klick auf Schiffsmarke trifft nicht | ja, `craft_at` misst 12 px um die Rohposition | ja | klein |
| ST3 Hauptmenue ueberschreibt Landschaftsschalter | ja | ja | klein |
| ST4 Quantumflug: Schilder je Bild neu gestapelt | ja, Signatur enthaelt bewegte Schiffs- und Blasenflaechen | indirekt (Bildrate) | klein |
| ST6 kaputte Einstellungsdatei laesst sich nie speichern | ja, auch in `comic_bubble_settings.gd` | ja, nach Absturz | klein |
| ST7 direkter Szenenwechsel bei ERR_BUSY bricht Laden nicht ab | ja (Lobby, Meta, Kartenbau) | selten | klein |
| ST8 externe Wartezeit ohne Besitzer | ja | selten, dann Eingabe gesperrt | klein |
| DO1 absolute Pfade im Bildmanifest | ja, 29 Stueck | nein | klein |
| DO2 Stilblatt bettet Bilder ein | ja, inzwischen 11,8 MB mit 16 Einbettungen | nein | klein |

## Umfang und Nicht-Ziele
- Umfang: `scripts/ui/star_map_canvas.gd`, `scripts/ui/main_menu_screen.gd`, `scripts/ui/game_settings_contract.gd`, `scripts/ui/comic_bubble_settings.gd`, `scripts/ui/scene_loading_service.gd`, `docs/art/pumpstation_stil/*`, ein Wort in `STILGUIDE.md`.
- Nicht-Ziele: `meta_layer_flow.gd`, `singleplayer_runtime_adapter.gd`, `mission_tactical_sandbox_controller.gd`, `hex_movement_command_runtime.gd`, `singleplayer_services_presenter.gd`, `location_resource_runtime.gd` (andere Sitzung). ST7 und ST8 werden deshalb im Ladedienst geloest, nicht bei den Aufrufern.

## Zustandsbesitz
- ST2/ST4: reine Darstellung der Sternkarte; Schiffs- und Reisezustand bleibt beim Reise-Snapshot der Simulation.
- ST3/ST6: Besitzer ist die Einstellungsdatei ueber `game_settings_contract.gd`/`comic_bubble_settings.gd`. Das Hauptmenue haelt nur einen Entwurf und schreibt ab jetzt nur Schluessel, die es selbst geaendert hat.
- ST7/ST8: Besitzer des Szenenwechsels ist der Autoload `SceneLoadingService`. Er bindet sein Laden und die externe Wartezeit an die Szene, aus der sie angefordert wurden.

## Akzeptanzkriterien
- ST2: Klick auf die Mitte jeder Schiffsmarke waehlt dieses Schiff, auch die zweite, 30 px versetzte Marke.
- ST3: Anwenden im Hauptmenue laesst `terrain_landscape` so, wie es zuletzt in der Datei stand.
- ST4: Positionsmeldungen im Flug stapeln die Schilder hoechstens alle 0,25 s neu; Kamera-, Filter- und Ortsaenderungen sofort.
- ST6: Speichern ueber eine kaputte Datei gelingt; die alte Datei liegt als `.defekt` daneben.
- ST7: Wird waehrend des Hintergrundladens direkt gewechselt, bleibt die direkt gewaehlte Szene und der Baum ist frei.
- ST8: Wird die Szene des Aufrufers ersetzt, endet die externe Wartezeit.
- DO1: keine absoluten Pfade im Manifest. DO2: Stilblatt verweist auf die JPGs daneben.

## Lokale Pruefung
- `scripts/tests/sternkarte_st2_st4_20261205_verifier.gd`
- `scripts/tests/einstellungen_st3_st6_20261205_verifier.gd`
- `scripts/tests/ladedienst_st7_st8_20261205_verifier.gd`
- Nachbarn: `star_map_o9_verifier`, `task_226_main_menu_settings_shell_display_audio_input_gameplay`, `scene_loading_busy_20261128_verifier`

## Risiken / offene Punkte
- ST4: Die Sprungblasen werden je Bild weiterhin mehrfach berechnet (`get_warp_bubbles` in Signatur, Zeichnen und `_bubbles_wanted`). Das ist kleiner als das Stapel-Layout und nicht gemessen; kein Profiler-Lauf, nur der Zaehler im Pruefer.
- ST7: Der Rueckfall in Lobby, `meta_layer_flow.gd` und `map_builder_workbench.gd` bleibt unveraendert. Der Dienst verwirft jetzt sein Laden, sobald die Szene direkt gewechselt wurde. Eine Abbruch-API am Dienst ist damit nicht noetig.
- ST8: Die Wartezeit endet, wenn die aktuelle Szene ersetzt wird. Wird nur der Aufrufer-Knoten innerhalb derselben Szene freigegeben, bleibt sie bestehen. `meta_layer_flow.gd` uebergibt keinen Besitzer (Datei gesperrt).
- ST8: `begin_external_wait` setzt den Merker jetzt auch kopflos (das Ladebild bleibt kopflos aus). Kopflose Pruefer, die waehrend des Wartens Esc pruefen, sehen dort jetzt „laedt“.
- Nur kopflos geprueft; kein Spieltest der Klicks auf Schiffsmarken.
- Lange Pruefer, die beruehrt sein koennten (fuer den Sammellauf von Etappe A): `playtest_20261112_ship_click`, `playtest_20261112_one_marker`, `playtest_20261112_right_click`, `landschaft_standard_verifier`, `review_loading_draw_wait_verifier`, `m2b_autosave_setting_verifier`, `campaign_active_mission_continue_verifier` (externe Wartezeit beim Fortsetzen).

## Statuseintrag (Entwurf)
- 05.12.2026 Review-Restpunkte Sternkarte und Doku (`docs/tasks/REVIEW_STERNKARTE_DOKU_2026_12_05.md`): ST1 war bereits behoben. ST2: Ein Klick auf die gezeichnete Schiffsmarke waehlt das Schiff, auch bei versetzten Marken. ST3: Das Hauptmenue schreibt nur Einstellungen, die es selbst geaendert hat, und der Landschaftsschalter aus dem Esc-Menue bleibt erhalten. ST4: Im Quantumflug stapelt die Sternkarte ihre Schilder hoechstens alle 0,25 s neu. ST6: Eine kaputte Einstellungsdatei wird als `.defekt` gesichert und neu geschrieben. ST7: Der Ladedienst verwirft sein Laden, wenn die Szene direkt gewechselt wurde. ST8: Die externe Wartezeit endet mit der Szene ihres Aufrufers. DO1: Das Bildmanifest verwendet relative Pfade. DO2: Das Stilblatt verweist auf die JPGs daneben (11,8 MB → 23 KB). Pruefer: `sternkarte_st2_st4_20261205_verifier` 7/0, `einstellungen_st3_st6_20261205_verifier` 10/0, `ladedienst_st7_st8_20261205_verifier` 12/0. Nachbarn gruen: `star_map_o9_verifier` 222/0, `task_226_…` 31/0, `scene_loading_busy_20261128_verifier` 26/0, `scene_loading_service_20261127_verifier` 25/0.
