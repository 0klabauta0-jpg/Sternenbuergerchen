# RF P1 · Erste Kartenkonfiguration während des Anflugs entkoppeln (30.11.2026)

Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md`, Paket P1. Zweig `task/rf-p1-p3-gelaende-20261130` (Basis `5cf155cba` = main `cbc63dc49` + Doku), Worktree `C:\dev\SternenBuergerchen-worktrees\rf-p1-p3-gelaende-20261130`. Bearbeiter: Subagent (Opus, Reasoning wie zugewiesen).

## Ziel / Problem
Beim Anflug auf eine große Regionalkarte (Satellit, 131 072 Felder, 2 161 Ladestücke) wartet `meta_layer_flow.gd::_finish_space_approach` korrekt auf das Parsen im Thread, erzeugt dann aber eine versteckte `TerrainMap3DView` und ruft `configure_terrain_resource_prefill` → `configure_from_map` → `render_map` **synchron** auf. Dieser eine Aufruf blockiert den Hauptthread; Eingaben (auch „Anflug abbrechen“) werden erst danach verarbeitet.

## Ursache (eigene Ausgangsmessung, siehe Prüfung)
`render_map` im Vorbereitungsmodus erledigt in einem Bild: Kartenkopf/Grenzen, Knoten, Splat-Maske (`configure_surface_blend`), Ortsausstattung, Decklift, Feldindex, Stückzuordnung, **Höhenfeld backen** (`landscape_height_field.configure`, größter Einzelposten), Kulisse (Ring, Landmarkenplan) und die Kartenrevision (SHA-256 über alle Felder). Die Ladestücke selbst liefen schon vorher budgetiert (2 je Bild, 4 ms).

## Designentscheidung Threadgrenzen
- **Im WorkerThreadPool (reine Datenrechnung):** Höhenfeld backen, Prüfsumme der Felder (erster Teil der Kartenrevision), Splat-Maske (`terrain_surface_blend.build`), Landmarkenplan der Kulisse. Eingabe: die Felder der vorbereiteten Karte. Diese Karte gehört vom Parsen bis zur Übergabe (`_start_or_update_active_mission`) allein dem Anflugeintrag, niemand schreibt in sie; jede Aufgabe bekommt ihre eigene Feldliste (`get_tiles()` liefert eine Kopie) bzw. eigene Kopie der Decklift-Tabelle. Statische Tabellen des Höhenfelds werden vorher im Hauptthread angelegt (`prepare_threads`). Niedrige Priorität wie die Netze (A4: zu viele Fäden bremsen den Hauptthread mit).
- **Im Hauptthread, über Bilder verteilt:** alles mit Ansichtszustand (Dictionaries der Ansicht, Knoten, Materialien, ImageTexture, Kulissenknoten, Kartenrevision abschließen, Zwischenspeicher eröffnen). `render_map` macht im Vorbereitungsmodus nach jedem Teilschritt eine Pause bis zum nächsten Bild (`_prefill_step`, Signal `_prefill_setup_tick` aus `_process`); auf Pool-Ergebnisse wird je Bild nur abgefragt (`WorkerThreadPool.is_task_completed`), nie blockierend gewartet.
- **Lebenszyklus:** Generationszähler. Neuer Aufruf, `cancel_terrain_resource_prefill` und Freigabe der Ansicht (`_exit_tree`) erhöhen ihn; laufende Schritte enden beim nächsten Bild ohne Ergebnis. Offene Pool-Aufgaben werden **verwaist** (statische Liste) und später von irgendeiner Ansicht ohne Warten abgeholt – Abbruch und neuer Anflug blockieren nicht auf ein noch backendes Höhenfeld.
- **Unverändert:** API und Aufrufer in `meta_layer_flow.gd` (Fortschritt über `get_terrain_resource_preparation_snapshot`, Status bleibt `preparing_resources` bis `ready`), Begrenzung auf einen Vorbereiter, Zuordnung zu Schiff/Karte (Anflugeintrag mit Identität), Revision (Kontext-Fingerabdruck), 180-s-Grenze, Live-Pfad (`render_map` ohne Vorbereitungsmodus läuft wie bisher in einem Aufruf – die Pausenpunkte greifen nur bei `_terrain_resource_prefill_only`).

## Umfang / Nicht-Ziele
- Geändert: `scripts/terrain/terrain_map_3d_view.gd` (Vorbereitungsmodus von `render_map`, Pool-Hilfen, Snapshot-Felder `setup_complete`/`setup_phase`), `scripts/terrain/frontier_art_profile.gd` (`configure_surface_blend` nimmt optional eine vorgerechnete Maske).
- `meta_layer_flow.gd` (Anflugvorbereitung, 6 Zeilen): Ansicht-Skript als Konstante; verwaiste Pool-Aufgaben je Bild abholen und beim Szenenende abwarten. Der Ablauf des Anflugs selbst bleibt unverändert (pollt bereits je Bild).
- Nicht: Parsen (läuft schon im Thread), Ladestück-Phase (bereits budgetiert), Live-Kartenaufbau, Autosave (M2), Terminal/UI (O12), `terrain_connectivity.gd`/Bewegung (P2), Missionscontroller.

## Contracts / Dokumente
`docs/ARCHITECTURE.md`, `docs/CODEX_RULES.md`, `docs/gelaende/a4-ladezeit-bericht-20261129.md` (Messmethodik, historische Werte), `docs/gelaende/a4-schritt1-bericht-20261129.md`, `docs/dev/terrain_height_hill_rules.md` (Gelände, unverändert).

## Akzeptanz
1. Der `configure_terrain_resource_prefill`-Aufruf kehrt sofort zurück; die Einrichtung läuft über mehrere Bilder; Höhenfeld, Prüfsumme, Splat-Maske und Landmarkenplan laufen im Pool.
2. Ein während der Einrichtung ausgelöstes Eingabeereignis wird vor deren Abschluss verarbeitet; der daraus ausgelöste Abbruch wirkt (Orbit, Vorbereiter frei).
3. Erneuter Anflug direkt danach: eigener Vorbereiter, die verwaiste Aufgabe des alten wird abgeholt, Erstsortie entsteht, die Missionsansicht übernimmt den Zwischenspeicher.
4. Höhenfeld aus dem Pool bitgleich zum Hauptthread; Inhalt des Zwischenspeichers (Prüfsumme) gleich wie vorher; `landscape_mesh_determinism_verifier` grün.
5. Gesamtdauer sowie p95/Max der Hauptthread-Bilder ab Anflugbeginn vorher/nachher bei gleicher Karte, Schalter, Buildmodus.

## Betroffene Dateien
- `scripts/terrain/terrain_map_3d_view.gd`, `scripts/terrain/frontier_art_profile.gd`, `scripts/meta/meta_layer_flow.gd` (Z. ~173, ~9385, ~9522, ~9536)
- neu: `scripts/tests/rf_p1_anflug_vorbereitung_probe.gd` (Messprobe), `scripts/tests/rf_p1_anflug_einrichtung_verifier.gd` (Prüfer über den echten Aufrufer)

## Lokale Prüfung und Ergebnisse (eigene Messungen 30.11.2026)
**Szenario:** `rf_p1_anflug_vorbereitung_probe.gd`, kopflos (`godot_console --headless`, Release-Vorlage nicht benutzt, Editor-Binary 4.6.2), Satellitenkarte `maps/satellite_crash_site.json`, `SB_GELAENDE_LANDSCHAFT=1`, Fäden an (Vorgabe), Ablauf wie `meta_layer_flow` (Parsen im `Thread`, versteckte Ansicht, `configure_terrain_resource_prefill`, je Bild Stand abfragen bis `ready`). Je Lauf 3 Wiederholungen in einem Prozess; Bildzeit = Abstand zweier `process_frame` (kopflos läuft die Schleife mit rund 6,9 ms Grundtakt). Der synchrone `configure`-Anteil zählt als eigenes Bild. Kopflos werden keine GPU-Zeiten gemessen; Konfiguration/Übernahme sind CPU-seitig. Eine Messung mit Fenster wurde nicht gemacht (Sperrregel: nur kopflos).

**Rechnerlast:** parallel liefen durchgehend Godot-Prozesse anderer Pakete/eines anderen Chats außerhalb der Sperre (z. B. 8–10 `Godot_v4.6.2`-Prozesse laut `tasklist` um 15:00 und 17:50). Werte sind daher nur relativ (gleiche Last-Klasse vorher/nachher) zu lesen.

**Umgebung des Worktrees:** zuerst ohne vollständigen Import (Schriften/SVG/neue Bodenbilder fehlten im `.godot`-Cache), dann `--import` (16:00). Die Textur-JPGs von `frachtcontainer_01.glb` sind im Repo nicht eingecheckt (im Hauptcheckout untracked) – in beiden Messungen fehlt deshalb ein Ortsausstattungsmodell (Skriptfehler in `place_reference_dressing.gd`, vorher wie nachher gleich, nicht Teil dieses Pakets).

| Messgröße (Satellit, Landschaft an) | Vorher (Messcommit `9565dfa4d`, importiert, 15:57) | Nachher (Fix, 17:36) |
|---|---|---|
| `configure_terrain_resource_prefill`-Aufruf (Hauptthread am Stück) | Median 2 418 ms (2 277 / 2 418 / 2 741) | Median 2,2 ms (2,1 / 2,2 / 2,2) |
| Einrichtung bis Stückphase | im selben Aufruf (2,3–2,7 s, 0 Zwischenbilder) | 1,8–2,5 s über 180–250 Bilder |
| Gesamtdauer Anflugvorbereitung (Parsen + Vorbereitung) | Median 13 323 ms (12 900–13 374) | Median 12 368 ms (12 325–12 656) |
| davon Parsen (Thread) | 3,1–3,5 s | 3,1–3,5 s (unverändert) |
| Hauptthread-Bild p95 ab Anflugbeginn | 6,91 ms | 6,91 ms |
| Hauptthread-Bild Max ab Anflugbeginn | Median 2 418 ms (= configure) | Median 131 ms (120 / 131); erster Anflug im frischen Prozess 407 ms (s. Rest) |
| Prüfsumme Ressourcen-Zwischenspeicher (Inhalt, 2 161 Stücke) | `1b8bb5908f357193` | `1b8bb5908f357193` (gleich) |

Weitere Läufe nachher (gleiche Probe): 16:20 Max 463 / 128 / 120 ms, Gesamt 13 609 / 12 828 / 12 765 ms; 17:25 Max 402 / 123 / 146 ms. Vor dem Import (15:20 vorher / 15:40 nachher): configure 2 680 / 2 546 / 2 710 ms → 3,3 / 3,5 / 3,5 ms.

**Wo die Zeit vorher hinging** (Ladeprofil `get_load_profile`, vorher, 3 Wdh.): Höhenfeld backen 1 302–1 522 ms, Kartenrevision (SHA-256 aller Felder) 327–345 ms, Splat-Maske 211–223 ms, Landmarkenplan 167–190 ms, Kopf (Grenzen über alle Felder) 125–137 ms, Feldindex 106–119 ms, Stückzuordnung 94–97 ms, Kulissenring 73–83 ms, Ortsausstattung 59–72 ms.

**Nachher im Hauptthread verbliebene Schritte** (je eigenes Bild, Wdh. 2/3): Kopf ~120 ms, Feldindex + Leeren ~120 ms, Stückzuordnung ~105 ms, Landschaft/Kulissenring ~70–95 ms, Ortsausstattung ~77 ms, Splat-Textur/Materialien ~60 ms. Pool-Wartezeit Höhenfeld (nur Abfragen, kein Blockieren) 1,1–1,5 s; Prüfsumme, Splat-Maske, Landmarken sind bis dahin fertig. Ladestückphase unverändert (p95 6,9 ms).

**Prüfer:**
- `rf_p1_anflug_einrichtung_verifier.gd` (Lauf 18:49, P1-Stand): `RF_P1_EINRICHTUNG passed=23 failed=1` – der eine rote Punkt war eine zu enge eigene Schwelle (Freigabe-Bild 146 ms < 100 ms gefordert; das Bild enthält das Löschen der alten Ansicht und den ersten Schritt der neuen, ein Warten auf das Backen wäre > 1 s). Schwelle auf 500 ms gesetzt, Endlauf siehe „Endstand“. Inhalt:
  - A: Höhenfeld im Pool, alle 13 Tabellen + Kennzahlen bitgleich zum Hauptthread-Backen; Netze von 58 Stücken gleich.
  - Alter Job / neuer Job (Owner-Ebene): erneuter Aufruf mitten in der Einrichtung → neuer Lauf 2161/2161; Ansicht freigeben während das Höhenfeld backt und sofort neue starten → keine Blockade, neue Vorbereitung 2161/2161, verwaiste Aufgabe abgeholt.
  - B (echter Aufrufer `meta_layer_test.tscn`, Kampagnenstart → Orbit → Sprung `glut_1a_orbit` → Anflug): Taste (F13) während der Einrichtung → im nächsten Bild zugestellt, `setup_complete=false`, Phase „oberflaeche“; der Empfänger bricht über denselben Befehlsweg wie der Sternkarten-Knopf ab (`_request_star_map_operation("space_cancel_approach")`) → `ok`, Schiff im Orbit, Vorbereiter freigegeben, Stand „cancelled“, verwaiste Pool-Aufgabe abgeholt.
  - Erstsortie (frisches Spiel, Anflug ohne Abbruch): aktive Mission entsteht, Missionsansicht stellt 48 Stücke aus dem Zwischenspeicher wieder her (Kontext passt). Hauptthread-Bilder vom Anflug bis vor dem Ankunftsbild: p95 10,5 ms, Max 115,9 ms (1 666 Bilder).
- `landscape_mesh_determinism_verifier.gd`: `LANDSCAPE_MESH_DETERMINISM passed=16 failed=0` (16:43 und 17:26, P1-Stand) – Live-Pfad von `render_map` unverändert, Netz-Prüfsummen wie A4.
- Vorher-Nachweis Eingabe: im alten Stand ist die Einrichtung ein einziger synchroner Aufruf von 2,3–2,7 s ohne Zwischenbild (`einrichtung_fertig_ms` = `configure_aufruf_ms`), ein Ereignis kann dort nicht vor Abschluss verarbeitet werden. Der Prüfer selbst setzt das neue Snapshot-Feld `setup_complete` voraus und wurde deshalb nicht gegen den alten Stand gefahren.
- `review_completion_map_preparation_verifier.gd` nicht gelaufen: verlangt `SB_REVIEW2_USER_DIR` (genauer `user://`-Pfad), der mit dem Sperrskript nicht vorab bekannt ist; die Übergabe an die Missionsansicht prüft der eigene Prüfer (Wiederherstellungen > 0, kein Kontextfehler).

## Risiken / offene Punkte
- **Ankunftsbild 9,6 s (neuer Befund, nicht Teil von P1):** im Erstsortie-Lauf dauerte das eine Bild, in dem `_finish_space_approach` die Mission aufbaut (`_start_or_update_active_mission` mit vorbereiteter Karte und Zwischenspeicher), 9 561 ms. Die Ganzkarten-Vorbereitung davor ist entkoppelt; der Missionsaufbau selbst (Szene, Controller, Live-Ansicht `configure_from_map` mit erneutem Höhenfeld-Backen und Anfangsausschnitt) blockiert weiterhin am Stück. Aufteilung siehe Zeile `RF_P1_ERSTSORTIE_ANSICHT` im Endlauf. Eigenes Folgepaket nötig (berührt Missionsaufbau/Controller).
- **Erneuter Anflug nach Benutzerabbruch abgelehnt:** `space_begin_approach` über den Sternkarten-Weg liefert nach `space_cancel_approach` `request_id_conflict` aus der Abflugquittung (`simulation_root.gd::commit_singleplayer_departure` / `_commit_singleplayer_reapproach`). Der P1-Code berührt diesen Pfad nicht; nicht gegen den alten Stand geprüft. Für den Orchestrator: Domänenbefund Wiederanflug.
- **Absturz beim Beenden behoben (im Fix enthalten):** solange eine verwaiste Pool-Aufgabe beim Programmende noch im Pool lag, stürzte Godot beim Beenden ab (Signal 11, Prüferlauf 18:11). Deshalb holt `meta_layer_flow` verwaiste Aufgaben je Bild ab (`_poll_retired_terrain_workers`) und wartet sie in `_exit_tree` vollständig ab (`drain_orphan_pool_tasks(true)`).
- **Einmalige 0,34-s-Spitze im ersten Anflug eines Prozesses:** die erste Landschaftsmaterial-Erzeugung lädt und dekomprimiert vier L2-Normalentexturen (`frontier_art_profile._l2_normal_texture`, statisch zwischengespeichert). Nicht in den Pool verschoben, weil `CompressedTexture2D.get_image()` mit echtem Renderer eine Rücklesung über den RenderingServer ist (Fadensicherheit nicht belegt). Vorschlag: Bilddaten beim Import als Image-Ressource bereitstellen oder beim Spielstart vorwärmen.
- Verbleibende Hauptthread-Schritte 60–130 ms je Bild (Ansichtszustand: Dictionaries, Knoten, Materialien). Weitere Teilung (Schleifen über 131 072 Felder in Scheiben) wäre möglich, ist aber nicht umgesetzt.
- `render_map` ist durch die Pausenpunkte formal eine Koroutine; ohne Vorbereitungsmodus wird kein Pausenpunkt erreicht und der Aufruf läuft wie bisher synchron (Determinismusprüfer grün). Aufrufer, die `render_map` mit `await` aufrufen, gibt es nicht.
- Messungen nur kopflos und unter Fremdlast; keine Fenstermessung.

## Pflichtnachweis Zustandsbesitz
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| P1 `24d8c3cfe` (Messpunkte `9565dfa4d`) | Anflug → versteckte Vorbereitungsansicht → Ressourcen-Zwischenspeicher der Karte (reine Darstellungsressourcen, kein Gameplay-Zustand) | `TerrainMap3DView` (Vorbereitungsmodus) → unverändert `TerrainMap3DView`; Anflugeintrag in `MetaLayerFlow` besitzt weiterhin Vorbereiter, Karte und Identität | keiner – der Fix betrifft Geländeansicht/Anflugvorbereitung | `MetaLayerFlow` pollt den Vorbereitungsstand und übergibt Karte und Zwischenspeicher wie bisher an die Mission | `rf_p1_anflug_einrichtung_verifier` (Eingabe während Einrichtung, Abbruch, erneuter Anflug, Erstsortie, Übernahme) |

## Endstand (Prüferlauf 18:54, P1-Stand vor dem Commit)
- `rf_p1_anflug_einrichtung_verifier.gd`: **`RF_P1_EINRICHTUNG passed=24 failed=0`**.
- Erstsortie: Bilder vom Anflug bis vor dem Ankunftsbild p95 10,5 ms, Max 128,7 ms (1 660 Bilder); **Ankunftsbild 9 826 ms**. Davon Live-Ansicht `render_map` 2 905 ms (Höhenfeld erneut gebacken 1 164 ms, Kartenrevision 385 ms, Kopf 374 ms, 48 Anfangsstücke aus dem Zwischenspeicher 220 ms); rund 6,9 s entfallen auf den übrigen Missionsaufbau. → Folgepaket (Missionsaufbau/Live-Ansicht), siehe Risiken.
- `landscape_mesh_determinism_verifier.gd`: 16/0 (17:26, gleicher Ansichtscode bis auf Messpunkte und `drain_orphan_pool_tasks`).

## P1b · Folgeauftrag (30.11.2026, nach Abnahme P1/P3)

### 1. Aufnahmeproben an P3 angepasst
`gelaende_l0_measure_probe.gd` und `gelaende_l1_capture_probe.gd` warten beim Einschwingen zusätzlich, bis eine gewünschte Landschafts-Übersicht vollständig übernommen ist (`_overview_pending`, Obergrenze wie bisher `SETTLE_FRAMES_MAX`). Kopfloser Kurzlauf (19:17): l0 `MEASURE_DONE`, Satellit Zoom 120 `uebersicht=true`, 188 Bilder Einschwingen, `tris_uebersicht=776186`; l1 `MEASURE_DONE` (Aufnahmen 9/34, kopflos ohne Bilder).

### 2. Wiederanflug nach Abbruch – vorbestehend, nicht durch P1
Probe `rf_p1b_anflug_probe.gd --modus=wiederanflug` im temporären Worktree auf **5cf155cba** (vor P1; `.godot` und untracked Importdateien per robocopy übernommen, danach `git worktree remove`): erster Anflug ok, Vorbereiter entsteht, `space_cancel_approach` → `{ok, user_cancel}`, Phase `orbit`; erneuter Anflug über Sternkarte **und** Bildschirm-Weg (neue Anfrage-ID) → `request_id_conflict` – identisch zum P1-Stand. **Folgepunkt (Domäne):** `MetaLayerFlow._cancel_space_approach` setzt das Schiff über `enter_space_orbit` zurück; `SimulationRoot.commit_singleplayer_departure` findet für den Auftrag die alte Abflugquittung und verlangt in `_commit_singleplayer_reapproach` eine Rückkehr-Quittung `local-cancel:<departure_id>:…` (`_local_return_latest_by_craft`), die dieser Abbruchweg nicht anlegt → `request_id_conflict`. Nicht geändert.

### 3. Ankunftsbild
**a. Zerlegung** (temporäre Zeitmarken in `meta_layer_flow.gd`, `mission_test_setup.gd`, Missionscontroller; nach der Messung per `git checkout` entfernt): siehe `docs/tasks/ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`. Größte Posten (Satellit, kopflos): Live-Ansicht `configure_from_map` 2,75–2,96 s (vor P1b), erster Kriegsnebel-Abgleich 1,25 s, `prewarm_navigation` 1,0–1,1 s, TerrainRegistry 0,53–0,62 s, im ersten Anflug des Prozesses zusätzlich ~3,3 s Szenenladen.

**b. Fix (Ansicht/Zwischenspeicher):** Die Vorbereitung legt am Ende ihrer Einrichtung Feld-Prüfsumme, gebackenes Höhenfeld (mit seinen wirksamen Eingaben), Landmarkenplan und Splat-Maske in `TerrainChunkResourceCache.prepared_view_data`. Die empfangende Missionsansicht übernimmt sie nur für **dieselbe Karteninstanz** und nach Vergleich der **neu gerechneten Feld-Prüfsumme** (bleibt als Identitätsnachweis, wird dann für die Kartenrevision weiterverwendet statt ein zweites Mal gerechnet); das Höhenfeld zusätzlich nur bei gleichen wirksamen Eingaben (Höhenschritt, Feldgröße, Kartenname, Kulisse, Decklift-Zellen auf vorhandenen Nicht-Straßenfeldern – die Straßendecke der Live-Ansicht ändert das Feld nachweislich nicht, `landscape_height_field.configure`/`massif_layout.build` nehmen Straßen aus). Sonst bisheriger Weg. Die Kartenrevision ist jetzt SHA-256(Feld-Prüfsumme als Text + eigene Objektfelder) – in Vorbereitung und Ansicht gleich gebildet.
- Bitgleich: `rf_p1_anflug_einrichtung_verifier` backt in der Erstsortie ein frisches Feld mit der **vollständigen** Decklift-Tabelle der Missionsansicht und vergleicht: 13 Tabellen + Kennzahlen gleich, Netze 58/58 gleich.
- **Ankunftsbild vorher/nachher**, A/B abwechselnd im selben Prozess (gleiche Last; „alt“ verwirft die Übergabedaten, die Ansicht rechnet wie vor P1b), Lauf 19:36, 3 Paare, hohe Fremdlast (alle Teilzeiten ~1,4× höher als um 19:10):

| | alt (wie vor P1b) | neu (P1b) |
|---|---|---|
| Ankunftsbild Wdh. 1 (erster Anflug im Prozess beim alten Lauf) | 12 445 ms | 4 965 ms |
| Ankunftsbild Wdh. 2 / 3 | 8 675 / 8 843 ms | 7 360 / 6 886 ms |
| Median | 8 843 ms | 6 886 ms |
| Live-Ansicht `render_map` | 3 694 / 3 898 / 4 147 ms | 1 721 / 2 417 / 2 336 ms |
| davon Landschaft (Höhenfeld + Kulisse) | 1 928–2 186 ms | 70–110 ms |

Ohne A/B (getrennte Läufe, unterschiedliche Last): vorher 19:10 9 250 / 5 961 / 5 846 ms (Live-Ansicht 2 748–2 787 ms), nachher 19:24 8 455 / 5 065 / 5 011 ms (Live-Ansicht 1 709 ms, mit temporären Zeitmarken).
- Beobachtung: nach P1b wartet der Anfangsausschnitt länger auf seine Netz-Fäden (`prep_wait` 0,56–0,85 s statt ~0,1 s) – vermutlich, weil das bisher davor liegende 1,1-s-Backen den Fäden Vorlauf gab; Ursache nicht belegt, Option 4 im Folge-Task.

**c.** Alles Weitere: `docs/tasks/ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`.

### 4. Regression (P1b-Stand, ohne temporäre Zeitmarken)
- `rf_p1_anflug_einrichtung_verifier`: **`RF_P1_EINRICHTUNG passed=26 failed=0`** (19:28; neu: Übernahme Prüfsumme+Feld, Bitgleichheit).
- `landscape_mesh_determinism_verifier`: **`LANDSCAPE_MESH_DETERMINISM passed=16 failed=0`** (19:34).
- `rf_p3_uebersicht_zoom_probe`: **`RF_P3_ZOOM_RESULT passed=12 failed=0`**, erster Übergang max 6,9–8,1 ms (19:35).
- Erstsortie/Landung: Erstsortie-Fall im Prüfer (Mission entsteht, 48 Stücke aus dem Zwischenspeicher, Feld übernommen) und `rf_p1b_anflug_probe --modus=ankunft` (6 Ankünfte, alle mit aktiver Mission).

### Pflichtnachweis P1b
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| P1b `07bd7e70f` (Proben `f04933c7e`) | Ankunft nach Anflug → Live-Ansicht übernimmt Rechenergebnisse der Vorbereitung (reine Darstellungsdaten) | `TerrainMap3DView` (Vorbereitung) → `TerrainChunkResourceCache` (Übergabe) → `TerrainMap3DView` (Mission) | keiner – der Fix betrifft Geländeansicht/Anflugvorbereitung | `MissionSetup` reicht den Zwischenspeicher wie bisher an die Ansicht | Prüfer 26/0 (Bitgleichheit), A/B-Messung Ankunftsbild |
