# Manuelle Pause der ganzen Welt — 01.12.2026

Branch: `task/manuelle-pause-20261201` (von `main` 3513a922b; dort liegen die
Reviewfixes vom 30.11., auf denen diese Arbeit aufsetzt).

## Ziel / Problem
SternenBuergerchen ist eine durchgaengig simulierte Echtzeitwelt. Bisher gab es
keine Pause ("Einsatz ist Echtzeit ohne Pause", harte Designentscheidung). Der
User hat am 01.12.2026 entschieden: Es gibt eine **manuelle Pause**, die die
ganze Welt anhaelt — Einsatz, Basis, Reise und alle Echtzeit-Uhren. Waehrend der
Pause kann man planen (Wegpunkte setzen, Menues bedienen), aber nichts laeuft
weiter.

## Entscheidungen des Users (01.12.2026, fest)
- Die Pause gilt nur, wenn der Spieler sie ausdruecklich einschaltet.
  Esc-Menue und Einstellungen pausieren **nicht**.
- Mehrspieler: Nur der Host kann pausieren und fortsetzen. Alle anderen sehen
  eine Pausenanzeige mit dem Namen dessen, der pausiert hat.
- Verbindungsverlust waehrend der Pause: bewusst offen (siehe Risiken).

## Ursache / Bestand
- Zeit laeuft an drei Stellen: `SimulationRoot._physics_process` (Ticks, daraus
  `get_game_msec()` fuer Kampfschleife, Erkennung, Einnahme, Sanitaeter-/
  Verblutzeiten), `_process(delta)` vieler Knoten (Meta-Ebene: Verwundungen,
  Zinsen, Dauerauftraege/Nottank-Uhr, Weltraumanflug; Basis: Einsteigen,
  Basisfiguren; Einsatz: Absetzfolge, Befehlsausfuehrung) und Wanduhr
  `Time.get_ticks_msec()` (Autosave-Intervall, Missionsuhr der Meta-Ebene,
  Wanduhr-Rueckfall der Kampfschleife ohne lokale Autoritaet, Nottank-Anzeige).
- `get_tree().paused` nutzen bereits der Pleite-Bildschirm
  (`meta_layer_flow.gd`) und der Ladedienst (`scene_loading_service.gd`).
- Die Taktik-Eingabe (`MissionTacticalSandboxController._unhandled_input`) haengt
  am selben Knoten wie die Absetz-/Befehlsuhr in `_process`.

## Bauart
- **Besitzer:** neuer Autoload `WorldPause` (`scripts/core/world_pause_runtime.gd`).
  Er allein schaltet `SceneTree.paused`. Gruende: `manual` (Spieler) und
  Systemhalte (`bankruptcy`, `scene_loading`); der Baum steht, solange einer
  gilt. UI sendet nur `request_toggle()` / `request_set_paused()`.
- **Alles steht:** Die Pause haelt den Szenenbaum an. Damit stehen
  SimulationRoot-Ticks, alle `_process`/`_physics_process` der Welt, Timer-
  Knoten, Animationen und Physik ohne Einzelanschluesse.
- **Planen geht:** Beim Einschalten hebt `WorldPause` die Knoten der Gruppe
  `world_pause_presentation` auf `PROCESS_MODE_ALWAYS` (nur die, die gerade
  laufen), Knoten der Gruppe `world_pause_world` unter ihnen auf
  `PROCESS_MODE_PAUSABLE` (nur, wenn sie `INHERIT` hatten). Beim Ausschalten
  wird zurueckgesetzt (nur, wenn niemand den Modus inzwischen geaendert hat).
  - Darstellung: MetaLayerFlow (Menues, Basisbildschirm), Taktik-Controller,
    `TacticalUI`, `MissionCamera`, `Primary3DView`, Rohstoffanzeige, MP-Lobby/Ortsleiste.
  - Welt: `MissionHost`, `SingleplayerRuntime` (Basispersonal, Basis-SimulationRoot,
    Reise), `TransportTimer`, `HomebaseRuntime`, MP-`MissionHost`/`MultiplayerWorldRuntime`.
  - Kontext: MetaLayerFlow; im MP die Einsatzorte des Weltlaufs (bis `clear_world`).
  - Mischknoten pruefen `get_tree().paused` und ueberspringen dann nur ihre
    Uhren: MetaLayerFlow `_process` (nur Anzeige der Missionsuhr), Controller
    `_process` (Absetzfolge, Befehle, Abkuehlung, Sicherung), Heimatbildschirm
    (Einsteigen), begehbare Basis (Laufen per Tastatur, Pad-Flugeffekte).
- **Wanduhr:** `WorldPause.world_ticks_msec()` = Wanduhr minus angehaltene Zeit.
  Damit laufen Autosave-Intervall, Missionsuhr der Meta-Ebene, Wanduhr-Rueckfall
  der Kampfschleife und Nottank-Anzeige nicht weiter.
- **Taste:** `P` (und `Pause`), Aktion `world_pause_toggle`. Leertaste ist belegt
  (Auswahl im Controller, Knopfdruck fokussierter Buttons). Kein Konflikt in
  `project.godot [input]`.
- **Knopf und Anzeige:** `scripts/ui/world_pause_indicator.gd` (vom Autoload
  angelegt, CanvasLayer 120, oben mittig): Knopf "Pause (P)" / "Fortsetzen (P)",
  bei Pause Band "PAUSE · pausiert von <Name>". Sichtbar nur mit Spielwelt
  (Gruppe `world_pause_context`). Im MP-Client: Knopf gesperrt, Hinweis
  "Nur der Host kann pausieren".
- **Mehrspieler:** Host meldet jeden Wechsel per zuverlaessigem RPC
  (`_receive_pause_state`) an alle; neue Peers erhalten den Stand beim
  Verbinden. Client-Anfragen (`_request_pause_from_peer`) lehnt der Host ab
  (`host_only`), zaehlt sie und meldet die Ablehnung zurueck. Snapshots laufen
  in der Pause nicht (Host-Ticks stehen); der Pausenstand ist deshalb ein
  eigener Kanal und nicht Teil des Tick-Snapshots.
- **Esc/Einstellungen:** unveraendert ohne Pause (Verifier belegt das).
- **Kein Welt-Kontext, keine Pause:** Verlaesst der letzte Kontext den Baum
  (Hauptmenue, Lobby nach Einsatzende), hebt `WorldPause` die manuelle Pause
  auf, damit Menues nie eingefroren bleiben. Das ist eine technische
  Absicherung, keine Entscheidung zum Verbindungsverlust.

## Nicht-Ziele
- Zeitlupe/Zeitraffer, Pause im Hauptmenue/Lobby, Pause durch Esc-Menue.
- Pausieren durch Clients oder Abstimmung.
- Darstellungsanimationen im Bild (Wolken, Triebwerksglimmen, Lauf-Animation
  einer stehenden Figur) muessen nicht einfrieren; Spielzustand steht.
- Reine Anzeige-Fristen auf Wanduhr (Funknotizen, Bestaetigungsfenster
  "Rueckzug?"/"Aufgeben?", Sprechblasen) bleiben Wanduhr.

## Relevante Dokumente
`docs/PROJECT_BRIEF.md`, `docs/DECISIONS.md`, `docs/dev/plan_mode_input_contract.md`,
`docs/dev/multiplayer_authority_command_contract.md`,
`docs/dev/multiplayer_snapshot_replication_contract.md`,
neu `docs/dev/world_pause_contract.md`.

## Akzeptanz
1. Pause per Taste P und per Knopf an/aus.
2. Einsatz: SimulationRoot-Tick und Spielzeit (`get_game_msec`) stehen,
   Absetzfolge/Befehle laufen nicht; Wegpunkte setzen und GO/Plan-Bedienung
   geht; nach Fortsetzen laeuft alles weiter.
3. Basis/Reise: Meta-Uhren (Verwundung, Zinsen, Dauerauftraege/Nottank,
   Weltraumanflug), Einsteigen und Basisfiguren stehen; Menues bedienbar.
4. Wanduhr-Timer (Autosave, Missionsuhr) verschieben sich um die Pausendauer.
5. Esc-Menue und Einstellungen pausieren nachweislich nicht.
6. MP: nur der Host kann pausieren; Client-Anfrage wird abgelehnt; Client
   bekommt Pause und Namen angezeigt.
7. Pleite-Pause und Ladedienst funktionieren wie bisher (ueber Systemhalte).
8. Bestehende Planmodus-, Kampagnen- und MP-Verifier bleiben gruen.

## Betroffene Dateien
- neu: `scripts/core/world_pause_runtime.gd`, `scripts/ui/world_pause_indicator.gd`,
  `docs/dev/world_pause_contract.md`, `scripts/tests/world_pause_verifier.gd`,
  `scripts/tests/world_pause_multiplayer_verifier.gd`
- `project.godot` (Autoload, Eingabeaktion)
- `scripts/meta/meta_layer_flow.gd`, `scripts/meta/homebase_screen.gd`,
  `scripts/meta/explorable_homebase.gd`, `scripts/meta/singleplayer_runtime_adapter.gd`
- `scripts/tests/mission_tactical_sandbox_controller.gd`,
  `scripts/tests/mission_test_setup.gd`, `scripts/tests/mission_combat_loop_driver.gd`
- `scripts/ui/scene_loading_service.gd`, `scripts/ui/multiplayer_lobby_screen.gd`,
  `scripts/multiplayer/multiplayer_session.gd`, `scripts/core/emergency_tanker_service.gd`
- Doku: `PROJECT_BRIEF.md`, `DECISIONS.md`, `plan_mode_input_contract.md`,
  `multiplayer_snapshot_replication_contract.md`, `IMPLEMENTATION_STATUS.md`

## Lokale Pruefung
- `scripts/tests/world_pause_verifier.gd` (Einsatz, Meta, Esc, Wanduhr, Systemhalte)
- `scripts/tests/world_pause_multiplayer_verifier.gd` (echtes localhost-ENet: Host
  pausiert, Client sieht es, Client-Anfrage abgelehnt)
- Regression: Planmodus-, Kampagnen- und MP-Verifier (Liste und Ergebnisse unten).

## Risiken / offene Punkte
- **Offen (User):** Was passiert bei Verbindungsverlust waehrend der Pause
  (Host weg: Clients bleiben angehalten bis Sitzungsende? Client weg: Pause
  bleibt? Wiederverbinden in die Pause)? Heute (technisch, nicht entschieden):
  Clients behalten die Pause, bis die Welt endet; der Weltkontext im MP sind
  die Einsatzorte, `clear_world` (Einsatzende, Trennen) nimmt sie heraus, damit
  endet auch die Pause. Ein spaeter verbundener Client erhaelt die laufende Pause.
- Laufzeitknoten, die ausserhalb der genannten Gruppen eigene UI unter dem
  Einsatz-Wurzelknoten anlegen, sind in der Pause nicht bedienbar. Gefunden
  und angeschlossen: Rohstoffanzeige. Weitere Faelle beim Playtest melden.
- netfox `NetworkTime` (nur Zeitabgleich, kein Simulationstakt) steht auf dem
  Host mit; Folgen fuer lange Pausen im MP-Playtest beobachten.
- Manuelles Spielen (Bild, Gefuehl) steht aus; Verifier pruefen Zustand.

## Ergebnis (01.12.2026, Windows headless, Wegwerfprofil unter %TEMP%)
Neue Verifier:
- `world_pause_verifier`: `WORLD_PAUSE passed=36 failed=0`
- `world_pause_meta_verifier`: `WORLD_PAUSE_META passed=23 failed=0`
- `world_pause_multiplayer_verifier`: `WORLD_PAUSE_MULTIPLAYER passed=21 failed=0`

Bestehende Verifier auf dem Branch:
- `playtest_20261110_plan_mode_verifier`: `PLAN_MODE failed=0`
- `campaign_bankruptcy_verifier` 92/0, `campaign_bankruptcy_flow_verifier` 42/0
- `m2b_autosave_flow_verifier` 52/0, `m2b_autosave_setting_verifier` 85/0, `campaign_hex_autosave_interval_verifier` 17/0
- `scene_loading_service_20261127_verifier` 25/0
- `campaign_active_mission_continue_verifier` 89/0, `campaign_casualty_recovery_flow_verifier` 143/0, `tanker_emergency_flow_verifier` 114/0
- `task_166_multiplayer_authority_command_contract_verifier` 15/0, `astra_network_fixes_20261113` 71/0, `astra_menu_fixes_20261113` 60/0
- `ui_native_r2_lobby_actions_verifier` 44/0, `review7_lobby_map_consent_verifier` 36/0

Auf dem unveraenderten Ausgangsstand (main 3513a922b) mit identischem Ergebnis, also nicht durch diese Arbeit:
- `campaign_bankruptcy_visit_verifier` 57/1 ("V1: die ganze Besatzung steigt aus")
- `scene_loading_busy_20261128_verifier` 21/3 (Abschnitt 4: gescheitertes Fortsetzen erreicht das Hauptmenue nicht)
- `cpu_hud_r8_20261108_waypoint_verifier` ohne Ausgabe (haengt in beiden Staenden)

Sichtpruefung: `docs/qa/manuelle_pause_20261201/pause_off.jpg` / `pause_on.jpg`
(Missionsszene 1920x1080: Knopf und Band in der freien Mitte der Kopfleiste).
Manuelles Spielen (Gefuehl, MP mit zwei Rechnern) steht aus.
