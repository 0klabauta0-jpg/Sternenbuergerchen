# Leistung D6 und HB4: Basisstart und Hinweisflächen (2026-12-05)

## Ziel / Problem

- D6 (Usability M1, Paket D): Nach dem Laden einer Kampagne friert das Fenster 15–20 s ein, der Ladebalken bleibt stehen. Gemessen im Fenster: etwa 2 s beim Instanzieren und 3,5–4,4 s im Basis-`_ready`.
- HB4 (Review HB/HU): Bei eingeschalteten Hinweisen rechnet `campaign_tutorial_presenter` die Ausweichflächen des Hinweispfeils alle 0,5 s neu (Abstieg durch den sichtbaren UI-Baum), auch wenn sich nichts geändert hat.

## Ursache (gemessen)

Kopflose Messprobe `basis_ladezeit_d6_probe` (neue Kampagne, Windows 10, Godot 4.6.2, 1920×1080, Rechner durch parallele Sitzungen belastet). Zerlegung des Basis-`_ready` mit vorübergehenden Zeitmarken (nicht eingecheckt):

| Abschnitt | Zeit |
|---|---|
| `SingleplayerRuntime.configure` → `BasePersonnelRuntime.configure`: feine Basiskarte `base_interior_navigation.json` (27 MB, 150 528 Felder) über `BaseInteriorNavigation.load_map` | 6,1 s (isoliert: `load_from_file` 4,3 s, davon JSON 0,9 s) |
| derselbe Aufruf: Geländeregister und Navigationsgraph | 1,6 s |
| derselbe Aufruf: Personen anlegen | 1,9 s |
| erstes `_refresh_homebase_screen`: `homebase_screen.set_mission_context` → Briefing-Schnappschuss der Satellitenkarte (25 MB) für das in der Kampagne unsichtbare Missionsfeld | 6,0 s |
| erstes `_refresh_homebase_screen`: 3D-Basis (`explorable_homebase._initialize_runtime`), davon `terrain_map_3d_view.configure_from_map` 1,9–2,2 s und `set_external_terrain_object_visuals` 1,7 s | rund 5 s |
| jedes `_update_mission_info`: Briefing-Quellsignatur hasht alle Quelldateien neu (SHA-256 über die 25-MB-Karte), beim Start rund 20 Aufrufe | je rund 100 ms |
| Startstand speichern (`save_home_checkpoint`) | 2,2–2,8 s |
| `_show_homebase` | 1,3 s |
| `homebase_screen._ready` (Operations-Presenter) | 1,2–2,0 s |

## Umfang

1. Vorabbau der feinen Basiskarte: `SceneLoadingService.change_scene` stößt beim Wechsel in die Meta-Szene `BaseInteriorNavigation.request_prefetch_for_start` an. Der Bau läuft im `WorkerThreadPool` parallel zum Hintergrundladen der Szene (nur Datei, JSON, RefCounted; kein Szenenbaum). `load_map` übernimmt das Ergebnis genau einmal und liefert wie bisher ein frisches Objekt; ohne Vorabbau baut es wie vorher selbst. Der Vorabbau startet nur, wenn die Startanfrage eine Basis mit Personal aufbaut (Kampagne, Skirmish mit Vorgabe oder Punktekauf). Ein verworfener Ladevorgang verwirft den Vorabbau.
2. Prüfsummen-Cache der Briefing-Quellen (`homebase_screen._cached_source_sha256`): Eine gespeicherte Prüfsumme gilt, solange Änderungszeit und Größe gleich sind und die Datei vor der Sekunde des Hashens zuletzt geändert war (Git-Regel für „racy“ Dateien). Eine Änderung in derselben Sekunde mit gleicher Größe wird nie aus dem Cache beantwortet (`gm01_frontier_briefing_cache_verifier`).
3. Briefing-Schnappschüsse je Quellsignatur (höchstens 6, nur mit dem zustandslosen Standard-Presenter): Ein erneuter Basisaufbau in derselben Sitzung baut die Briefing-Karte nicht noch einmal.
4. HB4: `_refresh_arrow_avoid` rechnet nur noch bei Anlass. Ein billiger Schlüssel (Bildschirm, Fenstergröße, Hinweise an/aus, aktiver Hinweis, stabile Hinweisfakten, Zielrechteck des Pfeils, Ansicht der Basis, Charakterblatt, Einsatz-Ebenen, Versorgung, offenes Rahmenfenster) oder `_avoid_dirty` (Fenstergröße, Schrittwechsel) löst das Neurechnen aus. Die laufende Uhr in den Laufzeitfakten zählt nicht.

Zustandsbesitz: unverändert. Die Karte gehört weiter `BasePersonnelRuntime`, der Vorabbau hält nur ein Zwischenergebnis bis zur Übergabe. Caches enthalten nur abgeleitete Anzeigedaten.

## Nicht-Ziele

- `terrain_map_3d_view.gd` (Darstellungssitzung): `configure_from_map` 1,9–2,2 s und `set_external_terrain_object_visuals` 1,7 s nur als Befund gemeldet.
- Das Speichern des Startstands (Sperren, atomares Schreiben) bleibt unverändert.
- Das Briefing des unsichtbaren Missionsfelds wird beim ersten Basisaufbau weiter gebaut (6 s). Verzögert bauen hieße, auch die Bereitschaftsanzeige verzögert zu bauen; `meta_layer_flow` liest sie an mehreren Stellen. Das ist ein eigener Task.
- Kein gestaffelter Aufbau von `meta_layer_flow._ready` über mehrere Bilder (großer Umbau mit Verhaltensrisiko).

## Relevante Dokumente

`AGENTS.md` Abschnitt 5, `docs/ARCHITECTURE.md` (UpdateManager, Dirty-Flags), `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md` (D6), `docs/tasks/REVIEW_HB_HU_2026_12_05.md` (HB4), `docs/tasks/DIRIGENT_UEBERGABE_2026_12_05.md`.

## Akzeptanz

- Messprobe vorher und nachher mit gleicher Last: Basis-`_ready` sinkt deutlich, `load_map` auf dem Hauptfaden unter 50 ms, wenn der Vorabbau während der Ladezeit fertig wird.
- Kriterienprüfer unter 60 s: `_ready`-Budget, Übernahme des Vorabbaus, Prüfsummen je Datei einmal, Briefing-Cache, HB4 ohne Rechnung bei unveränderten Hinweisen und mit Rechnung bei Anlass.
- Nachbarprüfer bleiben auf ihrem Ausgangswert.

## Messwerte (kopflos, `basis_ladezeit_d6_probe`, je 3 Läufe)

| | Basis-`_ready` | Mittel | Szene laden (im Fenster Hintergrund) |
|---|---|---|---|
| vorher | 28,4 / 29,3 / 34,8 s | 30,8 s | 6,1 / 7,2 / 7,7 s |
| nur Vorabbau | 23,8 / 23,7 / 20,4 s | 22,6 s | 9,1 / 8,2 / 7,0 s |
| nachher (alles) | 22,3 / 18,9 / 19,2 s | 20,1 s | 7,2 / 6,5 / 6,0 s |
| nachher, zweiter Aufbau in derselben Sitzung | 17,3 / 14,4 / 14,1 s | 15,3 s | – |
| Kriterienprüfer | 17,0 s | – | – |

- `load_map` auf dem Hauptfaden: vorher 6,1 s im Ablauf, nachher 0,0–0,6 s (Rest = Warten auf den noch laufenden Vorabbau).
- Briefing-Prüfsummen beim Basisstart: vorher je `_update_mission_info` alle Quelldateien (rund 100 ms), nachher 5 insgesamt.
- Erneuter Briefing-Aufbau mit Cache: 14,8 ms statt rund 6 s.
- HB4: 0 Rechnungen in 2,5 s Leerlauf (vorher bis zu 5), 1 Rechnung nach Größenänderung.
- Das Szenenladen läuft im Fenster im Hintergrund mit Ladebildschirm. Es wird durch den parallelen Vorabbau etwas länger, das Fenster bleibt dabei bedienbar.
- Kopflos ist der Aufbau langsamer als im Fenster gemessen; die Werte sind nur untereinander vergleichbar. Im Fenster ist nicht gemessen.

## Betroffene Dateien

- `scripts/meta/base_interior_navigation.gd` (Vorabbau, Übernahme, Diagnose)
- `scripts/ui/scene_loading_service.gd` (Anstoß beim Szenenwechsel, Verwerfen, Abwarten beim Beenden)
- `scripts/meta/homebase_screen.gd` (Prüfsummen-Cache, Briefing-Cache)
- `scripts/meta/campaign_tutorial_presenter.gd` (HB4)
- `scripts/tests/basis_ladezeit_d6_probe.gd` (Messprobe, neu)
- `scripts/tests/leistung_d6_hb4_20261205_verifier.gd` (Kriterienprüfer, neu)

## Lokale Prüfung

Headless, eigenes `APPDATA` im Scratchpad.

| Prüfer | Ergebnis | Dauer |
|---|---|---|
| `leistung_d6_hb4_20261205_verifier` (neu) | 16/0 (`_ready` 17,0 / 21,6 / 24,0 s, Budget 26 s) | 31–40 s |
| `gm01_frontier_briefing_cache_verifier` | 30/0 | 9 s |
| `review_hb_homebase_20261205_verifier` | 11/0 | 39 s |
| `campaign_hint_arrows_toggle_verifier` | 57/0 | 1 s |
| `homebase_shell_verifier` | 107/0 | 47 s |
| `hex_campaign_continue_verifier` | 17/0 | 45 s |
| `scene_loading_service_20261127_verifier` | 25/0 | 1 s |
| `review_loading_draw_wait_verifier` | beendet, kopflos ohne Bild (wie vorher) | 4 s |
| `scene_loading_busy_20261128_verifier` | 23/1, vorbestehend 21/3 auf unverändertem Stand | 8 s |
| `task_530_briefing_panel_renderer_mvp` | 31/1, vorbestehend gleich | 11 s |
| `task_534_pre_mission_readiness_checklist` | 28/2, vorbestehend gleich | 12 s |

`scene_loading_busy` beendet Godot während des Hintergrundladens. Ohne Abwarten des Vorabbaus stürzte das Beenden ab (Signal 11); `SceneLoadingService._exit_tree` wartet einen offenen Vorabbau jetzt ab. Der verbleibende rote Fall („Hauptmenü nach gescheitertem Fortsetzen“) ist zeitabhängig und auf dem unveränderten Stand ebenfalls rot.

Das `_ready`-Budget von 26 s ist kopflos gemessen und liegt unter dem kleinsten Vorher-Wert (28,4 s). Unter Last durch parallele Sitzungen streut der Nachher-Wert zwischen 17 und 24 s.

## Risiken / offene Punkte

- Restliche Zeit im Basis-`_ready` (kopflos rund 19 s): Briefing des unsichtbaren Missionsfelds 6 s (eigener Task: verzögert bauen samt Bereitschaftsanzeige), 3D-Ansicht `terrain_map_3d_view` rund 3,6 s (Darstellungssitzung), Startstand speichern 2,2–2,8 s, Personal-Laufzeit 3,5 s (Register, Navigationsgraph, Personen), `_show_homebase` 1,3 s, Operations-Presenter 1,2–2 s, `_rebuild_ui` läuft beim Start rund achtmal.
- Der Vorabbau nutzt einen Worker-Faden. Wird er nicht abgeholt (Ladevorgang verworfen), hält er die Karte bis zum nächsten `load_map` oder `discard_prefetch`.
- Der Ladebalken zeigt beim blockierenden Aufbau weiter keinen echten Fortschritt; das bräuchte den gestaffelten Aufbau.
