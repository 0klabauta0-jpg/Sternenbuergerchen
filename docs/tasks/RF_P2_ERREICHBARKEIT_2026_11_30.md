# RF P2 · Erreichbarkeitsdaten pro Karte besitzen und rechtzeitig vorbereiten (30.11.2026)

Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` (Paket P2). Sammelbericht: `docs/tasks/REVIEWFIXES_2026_11_30.md`.
Branch: `task/rf-p2-erreichbarkeit-20261130` (Basis `5cf155cba` = main `cbc63dc49` + Doku). Bearbeiter: Subagent (Claude Opus 5.5).

## Ziel / Problem
Der erste Bewegungsauftrag ohne Route baute die Erreichbarkeitstabelle (`terrain_connectivity.gd`, Zusammenhangskomponenten des
begehbaren Bodens, A4) **synchron im Befehlstick und vor dem Navigationsbudget** auf (`hex_movement_command_runtime.gd`,
`CONNECTIVITY.for_registry(_registry)`). Der Cache hatte einen einzigen statischen Eintrag (Registry-Id + `get_revision()`).

## Ursache (am Code und gemessen bestaetigt)
1. Aufbau synchron im Tick: auf der Satelliten-Karte (131.072 Felder) 360–520 ms im selben Tick wie der Befehl.
2. Ein statischer Eintrag: zwei gleichzeitig aktive Orte verdraengen sich, jeder Befehl nach Ortswechsel baut neu (Anlass `andere_registry`).
3. Schluessel `get_revision()` steigt bei **jeder** Registry-Aenderung, auch bei Deckung/Sicht/Objekthoehe (`set_runtime_tile_overrides`
   mit `blocks_los_override`/`cover_value_override`) und beim Schliessen eines Tores. Die Tabelle haengt aber nur an begehbar + Hoehe + Rampe.
4. Nie freigegeben: der statische Eintrag hielt die Tabelle einer entladenen Registry bis zum naechsten Aufbau (Leak).

## Umfang
- `TerrainRegistry.get_navigation_open_revision()`: steigt nur bei Aenderungen, die Verbindungen **oeffnen** koennen (Kacheln
  registrieren/leeren, `notify_tile_data_changed`, Rastertopologie, `walkable_override` macht ein Feld begehbar, auch Rueckkehr zum begehbaren
  Kachelwert, Checkpoint-Veroeffentlichung). `get_revision()` bleibt unveraendert und steigt wie bisher bei allem.
- `terrain_connectivity.gd`: Daten als Meta an der konkreten Registry (Lebenszyklus = Registry, `release()` bei Ortsende), gueltig fuer die oeffnende
  Revision (Schliessen/Deckung/Sicht lassen die Tabelle gueltig: sie ueberschaetzt dann nur, weist nie einen moeglichen Weg ab), Aufbau in
  Zeitscheiben (`advance(registry, budget_usec)`, Standard 2 ms), `ready_table()` liefert nur eine fertige gueltige Tabelle, `for_registry()`
  bleibt als synchroner Weg fuer Werkzeuge/Pruefer. Messzaehler `get_stats()` (Aufbauten, Abbrueche, Anlass, Dauer).
- `hex_movement_command_runtime.gd`: `tick` ruft `CONNECTIVITY.advance` (2 ms); die Abweisung "unerreichbar" nutzt nur `ready_table()`.
  Solange keine gueltige Tabelle existiert, laeuft die vorhandene budgetierte Suche (24/96 Expansionen) als korrekter Weg; ein laufender
  Suchjob wird abgebrochen, sobald die Tabelle "unerreichbar" meldet (vorher nur bei `search==null`).
- Pruefer: `scripts/tests/connectivity_cold_tick_probe.gd` (neu), `massif_enemy_unreachable_probe.gd` (Kopf/Schwellen: dort ist die Tabelle durch die
  Ortswahl vorgewaermt, der Kaltfall wird nicht mehr als dort geprueft beschrieben).

### Nicht-Ziele
- Kein Eingriff in `terrain_map_3d_view.gd`, `meta_layer_flow.gd` (P1/P3), Multiplayer-Manifest/Lobby/Snapshot, Missionscontroller.
- Kein neues Gameplay-Verhalten: Entscheidung "unerreichbar" bleibt Status `blocked` / Grund `unreachable_target`.
- Kein Aufbau im Ladevorgang (`prewarm_navigation`), kein Worker-Thread; kein Umbau des nativen Navigations-Snapshots (siehe Risiken).

## Contracts / Dokumente
`docs/dev/native_navigation_runtime_contract.md` (neuer Abschnitt "Erreichbarkeitstabelle · Lebenszyklus und Invalidierung"),
`docs/dev/multiplayer_world_runtime_contract.md` (mehrere Orte = mehrere SimulationRoots/Registries), `docs/gelaende/a4-schritt1-bericht-20261129.md`,
`docs/gelaende/a4-ladezeit-bericht-20261129.md`.

## Akzeptanzkriterien
1. Kalter erster Bewegungsbefehl (Satellit): kein Tick laenger als 80 ms; kein synchroner Aufbau im Tick.
2. Abwechselnd Befehle an zwei gleichzeitig aktive Orte: null Neuaufbauten, null Abbrueche.
3. Reine Deckungs-/Sichtaenderung: kein Neuaufbau; unerreichbares Ziel bleibt `blocked`/`unreachable_target`.
4. Verbindung geoeffnet: Tabelle verworfen, Einheit nutzt die Verbindung (keine falsche Abweisung durch veraltete Komponente); geschlossen: Tabelle
   bleibt gueltig, Wegsuche entscheidet `blocked`.
5. Entladen: Tabelle der Registry nach `free()` freigegeben; Neuladen korrekt, anderer Ort ohne Neuaufbau.
6. Entscheidung gegen die bestehende Wegsuche stimmt in der Stichprobe ueberein.
7. Verwandte Verifier gruen (siehe Pruefung).

## Betroffene Dateien
`scripts/terrain/terrain_connectivity.gd`, `scripts/terrain/terrain_registry.gd` (nur Revisionszaehler), `scripts/core/hex_movement_command_runtime.gd`
(nur Erreichbarkeitsaufruf), `scripts/tests/connectivity_cold_tick_probe.gd` (neu), `scripts/tests/massif_enemy_unreachable_probe.gd`,
`docs/dev/native_navigation_runtime_contract.md`, diese Datei.

## Pflichtnachweis Zustandsbesitz
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlaesst den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| P2 Erreichbarkeitstabelle (`846331290`, `ed97cffa4`, `b94761050`) | Gegnerbefehl mit Ziel auf unerreichbarer Insel: Entscheidung "unerreichbar" aus Komponententabelle des Bodens (abgeleitete Navigationsdaten, keine Gameplay-Wahrheit) | statischer Ein-Eintrag-Cache in `TerrainConnectivity` → Meta an der konkreten `TerrainRegistry` (Ort); Gueltigkeit an neue Registry-Revision `get_navigation_open_revision` | keiner – der Fix betrifft Terrain-Konnektivitaet | `mission_tactical_sandbox_controller.gd` ruft weiter synchron `for_registry` (Signatur unveraendert) | `connectivity_cold_tick_probe.gd`: Zwei Orte, Kalt, Deckung, Verbindung offen/zu, Entladen |

## Lokale Pruefung (Godot 4.6.2 headless, isoliertes Profil, serielle Sperre)
Szenario: `res://maps/satellite_crash_site.json` (131.072 Felder), echte `SimulationRoot` + `TerrainRegistry` + Sechseck-Bewegungslaufzeit je Ort, nach
`prewarm_navigation` (wie Missionsladeabschluss; ~1,1–1,5 s je Ort, **nicht** Teil des gemessenen Ticks). Eine Zahl = ein Lauf, Einheit ms je gesamtem
`sim._physics_process(0.25)`. Rechnerlast: 16 logische Kerne; die Laeufe fanden bei gleichzeitigen Godot-Laeufen anderer Chats statt (CPU-Last 76–97 %
laut Win32_Processor), Absolutwerte sind daher eher Obergrenzen.

| Fall | Vorher (`5cf155cba` + Messzaehler) | Nachher |
|---|---|---|
| C1 kalter erster Befehl, unerreichbares Ziel, Ort A | 1 Tick = **454 ms**; 1 Aufbau 446 ms | erster Tick 13–16 ms, laengster weiterer 5–8 ms; Aufbau in Scheiben ueber 176–186 Takte (409–436 ms CPU gesamt), Abweisung danach; bis dahin budgetierte Suche |
| C2 kalter erster Befehl, erreichbar, Ort B (Anlass `andere_registry`) | erster Tick **488 ms** | erster Tick 15–17 ms, weitere ≤ 3,3 ms, kein Aufbau im Tick |
| C2b Vorbereitung beider Orte | – | Tabelle B nach 159–161 Takten, laengster Tick 5,5–6,3 ms |
| C3 10 abwechselnde Runden A/B/A/B… (je 6 Takte) | **10 Neuaufbauten** (438–518 ms, Anlass `andere_registry`), erster Tick je Runde 445–527 ms, Summe 4796 ms | **0 Neuaufbauten, 0 Abbrueche**, laengster Tick 2,6–4,3 ms, Summe 18–20 ms |
| C4 reine Deckungs-/Sichtaenderung (Registry-Revision 131073→131074) | 1 Neuaufbau 493 ms, Tick 1900 ms (davon ~1,4 s native Snapshot, siehe Risiken) | 0 Neuaufbauten, Tick 0,2–0,4 ms, Ziel bleibt `blocked`/`unreachable_target` |
| C5 Verbindung offen/zu (10x3-Karte) | je Aenderung 1 Neuaufbau | oeffnen: Tabelle verworfen (`ready_table`=null), 1 Neuaufbau, Einheit erreicht Ziel; schliessen: kein Neuaufbau, Wegsuche meldet `blocked`/`unreachable_target`; Revisionsregeln einzeln geprueft |
| C6 Stichprobe Tabelle vs. Wegsuche | 6/6 gleich | 6/6 gleich (3 Weg, 2 kein Weg nach 210 Slices, 1 Randpaar) |
| C7 Entladen B / Neuladen | Tabelle nach `free()` **nicht freigegeben** (Leak bis zum naechsten Aufbau); Neuladen 475 ms im Tick; Ort A danach 487 ms Neuaufbau | Tabelle freigegeben; B2 erster Tick 17–20 ms; Ort A ohne Neuaufbau |
| Probe gesamt | passed=17 failed=11 | passed=37 failed=0 |

Rohausgabe Vorher: `…\scratchpad\baseline_probe_output.txt` (Sitzungsdatei, nicht im Repository); Nachher: `scripts/tests/connectivity_cold_tick_probe.gd` neu ausfuehrbar.

Regression (Nachher, gleicher Stand):
| Verifier | Ergebnis |
|---|---|
| `connectivity_cold_tick_probe` | `CONNECTIVITY_COLD_TICK passed=37 failed=0` |
| `massif_enemy_unreachable_probe` | `MASSIF_ENEMY passed=14 failed=0` |
| `hex_movement_verifier` | `RESULTS: 47 passed, 0 failed` / `HEX_MOVEMENT_PASS` |
| `hex_movement_save_state_verifier` | `HEX_MOVEMENT_SAVE_STATE passed=33 failed=0` |
| `satellite_massif_verifier` | `SATELLITE_MASSIF passed=15 failed=0` |
| `massif_rules_verifier` | `MASSIF_RULES passed=73 failed=0` |
| `massif_landing_probe` | `MASSIF_LANDING passed=68 failed=0` |
| `air_defense_massif_route_verifier` | `MASSIF_ROUTE passed=76 failed=0` |
| `native_navigation_main_verifier` | `NATIVE_NAVIGATION_MAIN 668/0` |
| `native_navigation_runtime_verifier` | `NATIVE_NAVIGATION_RUNTIME 172/0` |
| `frontier_hex_movement_verifier` | JSON-Zeile mit `passed:25`, `failed:0` |
| `hex_door_guard_verifier` | `RESULTS: 63 passed, 0 failed` / `HEX_DOOR_GUARD_PASS` |
| `native_navigation_load_verifier` | `NATIVE_NAVIGATION_LOAD 24/0` |

## Risiken / offene Punkte
- **Nicht in meinem Zustaendigkeitsbereich, aber im Messlauf sichtbar (C4b):** Jede Registry-Aenderung (auch reine Deckung/Sicht oder Tor zu) macht
  den nativen Terrain-Snapshot ungueltig; die naechste Wegsuche baut ihn **synchron** neu (gemessen 1,19–1,30 s, davon `terrain_extract_usec` ~1,19 s auf
  131.072 Feldern). Das ist derselbe Schluessel-Fehler (`get_revision()` statt Begehbarkeit) in `native_navigation`/`simulation_root`. Eigener
  Folgepunkt; die neue Registry-Revision koennte dort ebenfalls verwendet werden (vorsichtig: Hoehen/Oberflaeche/Kosten haengen teils an Deckung).
- Bewegungsbefehle setzen ihre Route bei jeder `get_revision()`-Aenderung zurueck (`hex_movement_command_runtime.gd`, `must_reset`) – unveraendert, nicht Teil von P2.
- Bis die Tabelle fertig ist (~160–190 Takte bei 2 ms/Tick, auf 131.072 Feldern; rund 3 s bei 60 Hz) sucht ein unerreichbares Ziel ueber die budgetierte Suche
  (GDScript-Rueckfall rund 4 s inkrementell, nativ ~45–60 ms gesamt). Das ist das vor A4 gueltige Verhalten, nur seltener.
- Tore, die schneller oeffnen als der Aufbau dauert, halten die Tabelle im Rueckfall (korrekt, aber ohne Abkuerzung). Falls das spielrelevant wird:
  inkrementelles Nachfuehren oeffnender Aenderungen als eigener Task.
- Kein Aufbau im Ladevorgang: Vorbereitung beginnt mit dem ersten Takt der Bewegungslaufzeit. Wer sie sofort braucht, nutzt `for_registry()`.
- Der Vorher-Lauf verwendete einen Zwischenstand der Probe (ohne die Vorbereitungsphase C2b und das Abwarten vor C4); die Fallzahlen oben sind davon unberuehrt.

## P2b · Native Snapshot und Routenruecksetzung bei Deckung/Sicht (Folgeauftrag, 30.11.2026)

Auftrag: pruefen, ob der native Terrain-Snapshot und `must_reset` an eine Navigationsrevision (ohne Deckung/Sicht) gebunden werden duerfen.
**Ergebnis: nein, nicht ohne Eingriff in die Kostenberechnung. Befund dokumentiert, Code unveraendert** (Vorgabe: gehen Deckung/Sicht in Kosten ein, nicht aendern).

### Was der native Snapshot extrahiert (`native_navigation.gd::_load_terrain`, je Kachel)
`is_walkable`, **`_oracle._get_cover_score`** (Deckung), **`blocks_los_at_grid`** (Sicht), `height_level`, **`get_object_height_at_grid`**, `stand_height`
(Rampen), `surface_cost`, Rampenrichtung und Merkmale. Daraus entstehen Kanten/Kosten (nativ gebaut) und die Felder `cover`, `blocks_los`, `object_height`
im Kernel.

### Wo Deckung/Sicht/Objekthoehe in Kosten oder Routen eingehen (Beleg)
- Kern `native_costs.cpp:189`: bei `cover_aware` `cost + exposure_weight*exposure - cover_weight*cover[target]`; `exposure_score` nutzt `line_of_sight`
  (`blocks_los_[id]`, `height_ + object_height_`, Z. 309–311); `clearance_penalty` (Z. 260) nutzt `blocks_los_` auch ohne `cover_aware`
  (Korridor/Spur/Blocker-Abstand `blocker_clearance_weight`). GDScript-Gegenstueck: `terrain_pathfinder.gd` Z. 202/354/521/548/557–566/619/679–687.
- Produktiver Einsatz: `fireteam_movement_controller.gd` Z. 1375 setzt fuer Fireteam-Etappen (move/engage/take/defend) `navigation_cover_aware: true`
  zusammen mit Korridor/Spur; `hex_movement_command_runtime` baut die Optionen daraus (`_build_navigation_cost_options`). Fuer einfache Einzelbefehle
  ist `navigation_cover_aware_enabled` standardmaessig `false`.
- Folge: Der **Snapshot ist fuer alle Abfragen gemeinsam**, einzelne Abfragen lesen Deckung/Sicht/Objekthoehe tatsaechlich. Eine Ausnahme dieser Daten aus der
  Invalidierung machte Fireteam-Routen und den Ergebnis-Cache (`_result_cache`, nach Revision) stillschweigend falsch bzw. veraltet. Gleiches gilt fuer
  `RegionalSearch.advance` (bricht bei jeder `get_revision()`-Aenderung ab) und die Ground-/Reservierungs-Revisionspruefungen
  (`hex_ground_runtime.gd`, `hex_checkpoint_transaction.gd`, `bottleneck_reservation_resolver.gd`, `hex_ground_admission.gd`: `terrain_revision == get_revision()`).
  `must_reset` (`hex_movement_command_runtime.gd`) haengt daran; es allein zu lockern waere nur fuer nicht-deckungsbewusste Auftraege richtig, wuerde aber an den
  Revisionsgleichheiten der Ground-Schicht scheitern. **Daher keine Aenderung** und keine neue "Navigationsrevision" ohne Verbraucher.
- Einbahn der Aenderung: Die in P2 eingefuehrte `get_navigation_open_revision()` bleibt allein fuer die Erreichbarkeitstabelle richtig (Tabelle kennt nur
  begehbar/Hoehe/Rampe, nicht Kosten).

### Messung (unveraendert gegenueber P2, Stand `0beb01473`)
Probe C4b (`connectivity_cold_tick_probe`): reine Deckungs-/Sichtaenderung auf der Satelliten-Karte, naechster erreichbarer Befehl: gesamter Tick **1189–1305 ms**
(Lauf `…145934`: 1305 ms, Lauf `…152035`: 1189 ms), davon `terrain_extract_usec` ≈ 1193 ms (GDScript-Schleife ueber 131.072 Kacheln, vier Registry-Lesungen je Kachel),
`terrain_edges_usec` ≈ 57 ms (nativ), `terrain_load_usec` ≈ 41 ms. Die Konnektivitaetstabelle ist an diesem Tick nicht beteiligt (Probe prueft +0 Aufbauten).
Rechnerlast wie oben (76–97 %, fremde Godot-Laeufe).

### Inkrementell/budgetiert moeglich? (kurz geprueft, nicht umgesetzt)
- Die Extraktion (91 % der Zeit) ist eine reine, fortsetzbare Schleife ueber `get_all_tiles()`; eine Zeitscheiben-Variante (wie `terrain_connectivity.gd`) ist
  technisch moeglich. Nicht trivial, weil (a) waehrend des Aufbaus jede Suche einen Rueckfall braucht, und der GDScript-Rueckfall ist die ~4-s-Suche,
  (b) `RegionalSearch`-Jobs, Ergebnis-Cache, HPA-Graph-Cache und der Ground-/Reservierungspfad an derselben Revision haengen, (c) `load_terrain` den Kernel
  atomar ersetzt (laufende Jobs werden dabei ungueltig).
- Naeherliegende Folgeoptionen (eigener Task, mit Zustandsbesitz): 1. Deckungs-/Sicht-/Objekthoehen-Arrays je Zelle patchen (braucht neue Kernel-API
  `update_cells`, Kanten bleiben), 2. Extraktion pro Kachel auf vorhandene Registry-Dirty-Grids stuetzen (`get_dirty_grid_positions` wird von anderen
  Verbrauchern geleert, daher eigener Zeitstempel noetig), 3. Extraktion im Worker auf stabiler Eingabekopie.

### Lesebefund Controller (nur gelesen, nichts geaendert) – synchrones `for_registry`
- `_campaign_same_ground_component` (`mission_tactical_sandbox_controller.gd` ~Z. 14774) wird von `_campaign_unit_near_boarding_ship` (Z. 14761, Einsteigepruefung)
  und `_campaign_level_mismatch_text_for_cells` (Z. 14795; Aufrufer Z. 14860, 39881, 40007, 40028: Einsteigen/Absetzen) aufgerufen – Spielerpfad der Oberflaeche,
  nicht des Bewegungstick.
- `_post_drop_reachable_position` (Z. 36040) wird in der Nachabsetz-Sicherung (Z. 35917, fuer Einheiten mit Index > 0) vor dem Erteilen der Bewegungsbefehle gerufen,
  also **vor** dem ersten Bewegungsbefehl der Absetzung.
- Kalter Synchronaufbau (360–520 ms) ist dort nur moeglich, wenn bis dahin keine gueltige Tabelle existiert: Die Bewegungslaufzeit baut ab ihrem ersten Tick
  (`advance` in `tick()`, ~160–190 Takte); die Flugzeit bis zur Landung liegt vermutlich weit darueber, ist aber **nicht gemessen**. Sicher moeglich: nach
  einer oeffnenden Aenderung (Tor auf) und bei Landung/Einsteigepruefung kurz nach Missionsstart oder in Tests ohne Bewegungstakt.
- Empfehlung Folgepunkt (Controller-Task): `ready_table()` verwenden und bei `null` "unbekannt" behandeln (`_campaign_same_ground_component` liefert dann
  schon `true`; `_post_drop_reachable_position` gaebe das Ziel unveraendert zurueck, was den A4-Schutz gegen blockierte Auftraege nur bis zur fertigen Tabelle aussetzt) oder
  `advance(registry, groesseres Budget)` aufrufen. Nicht Teil von P2b.

### Regression
Kein Code seit `ed97cffa4` geaendert; die P2-Laeufe (alle gruen) gelten unveraendert fuer den Stand. Es wurden keine erneuten Godot-Laeufe gestartet.
