# Weltpause — Vertrag (01.12.2026)

Task: `docs/tasks/MANUELLE_PAUSE_2026_12_01.md`. Entscheidung: `docs/DECISIONS.md`
("Echtzeit mit manueller Pause").

## Regeln
1. Die Welt ist durchgaengig simuliert. Sie steht nur, wenn der Spieler die
   **manuelle Pause** einschaltet (Taste `P` oder `Pause`, Knopf oben mittig).
2. In der Pause steht alles, was Spielzeit hat: Einsatz (SimulationRoot-Ticks
   und daraus `get_game_msec`: Kampf, Erkennung, Einnahme, Sanitaeter-/
   Verblutzeiten), Basis (Personal, Einsteigen, Pad-Fluege), Reise
   (Weltraumflug, Anflug) und die Meta-Uhren (Verwundung/Ausfallzeiten,
   Zinsen, Dauerauftraege/Nottankdienst, Autosave-Abstand, Missionsuhr).
3. In der Pause bleibt bedienbar: Planen (Wegpunkte, Plan-/GO-Bedienung,
   Auswahl), HUD, Kamera, Menues der Meta-Ebene. Befehle, die dabei entstehen,
   werden erst nach dem Fortsetzen von der Simulation verarbeitet.
4. Esc-Menue und Einstellungen pausieren **nicht**.
5. Ohne Spielwelt (Hauptmenue, Lobby) gibt es keine Pause; verlaesst die
   letzte Spielwelt den Baum, endet eine laufende Pause.
6. Mehrspieler: Nur der Host pausiert und setzt fort. Clients bekommen den
   Stand und den Namen des Pausierenden angezeigt; ihre Anfragen lehnt der
   Host mit `host_only` ab. Ein spaeter verbundener Client erhaelt die
   laufende Pause beim Verbinden.

## Besitz und Weg
- Besitzer: Autoload `WorldPause` (`scripts/core/world_pause_runtime.gd`).
  Er allein schaltet `SceneTree.paused`. Gruende: `manual` und Systemhalte
  (`bankruptcy`, `scene_loading`) ueber `set_system_hold()`; der Baum steht,
  solange einer gilt. Unter einem Systemhalt ist keine manuelle Pause moeglich.
- UI (`scripts/ui/world_pause_indicator.gd`) liest `get_state()` und sendet
  `request_toggle()`; sie speichert keinen Pausenzustand.
- Gruppen:
  - `world_pause_context`: Knoten, die eine Spielwelt anzeigen
    (MetaLayerFlow, Einsatzorte des MP-Weltlaufs bis `clear_world`).
  - `world_pause_presentation`: werden fuer die manuelle Pause auf
    `PROCESS_MODE_ALWAYS` gehoben, sofern sie gerade laufen
    (MetaLayerFlow, Taktik-Controller samt `TacticalUI`/`MissionCamera`/
    `Primary3DView` ueber `get_world_pause_extra_presentation_nodes()`,
    Rohstoffanzeige, MP-Lobbybildschirm).
  - `world_pause_world`: bleiben stehen, auch unter gehobenen Knoten
    (`INHERIT` -> `PAUSABLE`): MissionHost (SP und MP), SingleplayerRuntime,
    TransportTimer, HomebaseRuntime, MultiplayerWorldRuntime.
  - Beim Fortsetzen wird jeder Modus zurueckgesetzt, sofern niemand ihn
    inzwischen geaendert hat. Die Gruppen werden nur beim Umschalten gelesen,
    nie je Bild.
- Mischknoten, die gehoben werden und eigene Uhren haben, pruefen
  `get_tree().paused` und ueberspringen dann nur die Uhren: MetaLayerFlow
  `_process`, Taktik-Controller `_process`, HomebaseScreen (Einsteigen),
  ExplorableHomebase (Laufen per Tastatur, Pad-Effekte). Neue Knoten mit
  Spielzeit unter einem Darstellungsknoten muessen das ebenso tun oder in
  `world_pause_world` stehen.
- Wanduhr: Spielfristen auf der Wanduhr nehmen
  `WorldPause.world_now_msec(tree)` (Wanduhr ohne Halt-Zeiten). Reine
  Anzeige-Fristen (Funknotizen, Bestaetigungsfenster, Sprechblasen) bleiben
  auf `Time.get_ticks_msec()`.
- Mehrspieler: Pausenstand ist ein eigener zuverlaessiger RPC des Autoloads
  (`_receive_pause_state`), nicht Teil des Tick-Snapshots — der Host sendet in
  der Pause keine Snapshots, weil seine Ticks stehen.

## Offen
- Verbindungsverlust waehrend der Pause (User, 01.12.2026: bewusst offen).

## Pruefung
`world_pause_verifier` (Einsatz), `world_pause_meta_verifier` (Basis/Reise,
Wegwerfprofil), `world_pause_multiplayer_verifier` (localhost-ENet).
