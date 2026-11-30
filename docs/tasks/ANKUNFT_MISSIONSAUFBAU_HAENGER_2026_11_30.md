# Folge-Task · Ankunftsbild beim Anflug: Missionsaufbau in einem Bild (30.11.2026)

Herkunft: Reviewfix P1/P1b (`docs/tasks/RF_P1_ANFLUG_EINRICHTUNG_2026_11_30.md`). Status: **geplant**, nicht umgesetzt.

## Ziel / Problem
Nach der entkoppelten Kartenvorbereitung (P1) baut `meta_layer_flow.gd::_finish_space_approach` die Mission weiterhin in **einem** Bild auf (`_start_or_update_active_mission` → `_start_mission` → `mission_host.add_child` → `MissionSetup`/Controller-`_ready` → aufgeschobene Aufrufe am Bildende). Auf der Satellitenkarte (kopflos, Landschaft an) dauert dieses Ankunftsbild 5–6 s (erster Anflug im frischen Prozess 8,5–9,7 s). Die Simulation ist in dieser Zeit nicht bedienbar. Ziel: Ankunft ohne Einzelbild über einer vereinbarten Grenze (Vorschlag ≤ 100 ms je Bild), Missionsstart funktional unverändert.

## Gemessene Posten (eigene Messung 30.11., Probe `scripts/tests/rf_p1b_anflug_probe.gd --modus=ankunft`, temporäre Zeitmarken, danach entfernt)
Ein typischer Lauf (Wiederholung 3, Lauf 19:24, P1b-Stand, Ankunftsbild 5 011 ms), in Reihenfolge der Ausführung:

| Posten | Owner | Zeit |
|---|---|---|
| Szene instanziieren + `_configure_mission_instance` | `MetaLayerFlow` | 55 ms |
| `MissionSetup._setup_terrain_registry` (TerrainRegistry aus 131 072 Feldern) | `mission_test_setup.gd` | 530–620 ms |
| `SimulationRoot.prewarm_navigation` (aus `MissionSetup`) | `SimulationRoot`/NativeNavigation | 1 020–1 145 ms |
| übriger `_ready`-Baum (Einheiten, Ziele, Controller-`_ready` 126–180 ms) | `MissionSetup`, `MissionTacticalSandboxController` | ~200 ms |
| Orte/Ressourcen/Signale, Mission zeigen | `MetaLayerFlow` | ~85 ms |
| **aufgeschoben:** `MissionSetup._configure_primary_3d_view` → Live-Ansicht `configure_from_map` | `TerrainMap3DView` | 2 750–2 960 ms vor P1b, **1 710–1 760 ms nach P1b** |
| **aufgeschoben:** `MissionSetup._sync_fog_of_war_visual_state(true)` (erster vollständiger Kriegsnebel-Abgleich) | `mission_test_setup.gd` / Ansicht | **1 250 ms** |
| weitere aufgeschobene Aufrufe des Controllers (`_connect_order_tick_signal`, Overlays, `_maybe_bootstrap_live_drop` …) | Controller | ~20 ms |
| Freigabe der Vorbereitungsansicht am Bildende | `MetaLayerFlow`/Ansicht | ~30–45 ms |
| nur erster Anflug im Prozess: Laden/Instanziieren der Missionsszene vor dem Einhängen | `MetaLayerFlow` | ~3 200–3 350 ms |

Live-Ansicht nach P1b im Detail (Ladeprofil): Kopf/Grenzen ~110 ms, Straßendecke ~300 ms, Feld-Prüfsumme 270–280 ms (bleibt als Identitätsnachweis), Anfangsausschnitt 48 Stücke 660 ms (davon Warten auf Netz-Fäden 560 ms), Kulissenring ~70 ms.

## Optionen (nicht umgesetzt)
1. **Ankunft in Phasen über mehrere Bilder** (wie P1): `MissionSetup` richtet Terrain-Registry, Navigation, Ansicht und Kriegsnebel in Schritten ein; die Mission wird erst nach dem letzten Schritt freigegeben (Ladezustand bleibt sichtbar). Berührt `mission_test_setup.gd`, `meta_layer_flow.gd`, die Reihenfolge der ersten Simulationstakte und den Controller (Freigabe der Befehle).
2. **TerrainRegistry und Navigationsvorbereitung in die Anflugvorbereitung ziehen** (Daten aus derselben Karte, Worker wo möglich, Übergabe wie der Ressourcen-Zwischenspeicher). Navigation: prüfen, ob `prewarm_navigation` nativ fadenfähig ist.
3. **Kriegsnebel-Erstaufbau budgetieren** (`_sync_fog_of_war_visual_state(true)` auf mehrere Bilder oder vorbereiten).
4. **Anfangsausschnitt**: Netz-Vorrechnung für die Anfangsstücke schon in der Vorbereitung (sie kennt Fokus und Zoom aus der Präsentation) – spart das Warten auf die Fäden (~0,5 s).
5. **Missionsszene vorladen** (`ResourceLoader.load_threaded_request` beim Anflugbeginn) gegen die einmaligen ~3,3 s beim ersten Anflug.

## Akzeptanz (Vorschlag)
- Ankunft auf Satellit: kein Hauptthread-Bild > 100 ms vom Anflugbeginn bis zur ersten bedienbaren Mission (kopflos, 3 Wiederholungen, Last vermerkt); erster Anflug im Prozess separat ausgewiesen.
- Missionsstart funktional gleich: `rf_p1_anflug_einrichtung_verifier` (Erstsortie, Übergabe), Erstsortie-Prüfer (`campaign_first_sortie_player_path_probe`), Navigation (`native_navigation_main`), Kriegsnebel-Prüfer, `landscape_mesh_determinism_verifier`.
- Keine Befehle an die Mission, bevor sie vollständig steht (Controller-Freigabe).

## Betroffene Owner
- `MetaLayerFlow` (`_finish_space_approach`, `_start_mission`) – Ablauf der Ankunft.
- `MissionSetup` (`scripts/tests/mission_test_setup.gd`, produktive Legacy-Brücke) – TerrainRegistry, Navigation, Kriegsnebel, Ansicht.
- `SimulationRoot` / NativeNavigation – `prewarm_navigation`.
- **Missionscontroller** `MissionTacticalSandboxController` – aufgeschobene Initialisierung, Freigabe der Befehle; Abstimmung mit `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`.
- `TerrainMap3DView` – Live-Aufbau (Anfangsausschnitt, Straßendecke).

## Risiken
- Reihenfolge der ersten Takte (Registry → Navigation → Einheiten → Kriegsnebel) ist heute implizit synchron; jede Phasenteilung braucht einen klaren „bereit“-Zustand.
- Messung bisher nur kopflos; mit Fenster kommen GPU-Uploads hinzu.
