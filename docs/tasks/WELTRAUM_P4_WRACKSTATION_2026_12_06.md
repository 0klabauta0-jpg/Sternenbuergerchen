# Weltraum P4 – Wrackstation als Karte

Stand 06.12.2026. Paket P4 aus [weltraum_einsaetze_entwurf.md](../dev/weltraum_einsaetze_entwurf.md) (Abschnitte 1.4, 3 und 7). Nutzerentscheidung: Station aus den Polisa-Bauteilen umbauen, „ein bisschen andere Farbe, rostig und so“.

## Ziel / Problem

Es gibt nur eine Raumstation (Polisa), und ihr Lande- und Friedlich-Pfad ist fest an Polisa gebunden. Für die Weltraum-Einsätze W1–W3 braucht es eine zweite, kleinere, kaputte Station als Ortskarte: landen, aussteigen, durch die Station laufen. Gegner und Aufträge folgen in P5.

## Sinnhaftigkeit / Ursache

- `polisa_station_craft_runtime.station_pads()` liest immer `layout_field_compiled.json` von Polisa. Eine zweite Station hätte deshalb Polisa-Pads oder gar keine.
- `mission_a5_hud_layout.PEACEFUL_STATION_SCENARIOS` ist eine ID-Liste mit `polisa_visit`. Eine Station mit Kampf (W1) bräuchte sonst eine zweite Liste.
- Die Karte ist nicht in `productive_ground_maps.gd` eingetragen.

## Umfang

1. **Layout:** `art/wrackstation_20261206/author_wrack_layout.py` → `layout_wrack.json`. Die Wrackstation ist ein Ausschnitt des Westteils der aktiven Polisa-Produktion (`layout_tripo_clinic.json`) an **denselben Koordinaten**. Dadurch bleiben die Sperrzellen von Laden, Verwaltung und Gangwänden ohne Umrechnung gültig. Enthalten sind zwei M-Decks (`wrack_pad_01/02`), ein verkürzter Quergang, der Versorgungsladen als „Frachtraum“, der Verwaltungsgang und die Verwaltung. 512×256-Raster wie Polisa.
2. **Kaputte Stellen:** fehlende Deckplatten als `blocked_zones` der Art `missing_plates` (gesperrt, ohne Deckkachel), Geländerlücken, abgebrochenes Quergang-Ende, ein abgebrochenes, schräg treibendes Ringsegment ohne Anschluss und `cutless_wrack_01.glb` am Bruchende angedockt.
3. **Marker:** Spieler-, Bravo-, Rückkehr- und Zielmarker (`spawn_bravo` braucht jede spielbare Karte, `review_completion_maps_verifier`); `wrack_enemy_01..05` (Typ `custom`, das Szenario spricht Gegnerstarts über `spawn_marker_id` an, der Markerkatalog kennt keinen Gegnertyp) in beiden Innenräumen und im Verwaltungsgang und `wrack_loot_*` (`loot_cache`). Nur Marker, keine Gegner.
4. **Kartenbau:** `build_candidate.py` bekommt den Modus `SB_WRACKSTATION=1` mit derselben Kachelregel und eigener Prüfliste; `tools/build_wrackstation.py` schreibt `maps/wrackstation.json`. Die Polisa-Zweige bleiben unverändert (Gegenprobe: gleiche Kacheln wie die Live-Karte).
5. **Optik:** `scenes/terrain/wrackstation_assembly.tscn` ist der passende Ausschnitt der Polisa-Baugruppe, gefiltert von `art/wrackstation_20261206/build_wrack_assembly.py`. `scenes/terrain/wrackstation_visual.tscn` + `scripts/terrain/wrackstation_visual.gd` laden Baugruppe, Räume, Wrack und Ringsegment. Neuer Shader `shaders/terrain/wrack_decay.gdshader` (Rost mit Kantenmaske, Ruß von unten, Risse, Entsättigung) als Material-Override über die Präfix-Färbung. Bis zu 6 `OmniLight3D` flackern an einem gemeinsamen Takt (ein `_process`). Trümmer als MultiMesh nach dem Muster der Polisa-Füllung. Asteroiden-Kulisse als MultiMesh je Brocken aus `felsen_20261129`, ohne Kollision und ohne Schatten. Die Bodenfelsen sind unten offen und wüstenrot; der kleine Shader `shaders/terrain/wrack_asteroid.gdshader` zeichnet sie beidseitig und entsättigt die Textur zu dunklem Mondgrau. Nahe Brocken liegen 80+ Einheiten entfernt und tief unter dem Deck, damit sie den Spielblick nicht überdecken.
6. **Landevertrag:** optionales Kartenfeld `place_presentation.station_layout_facts`. `station_pads()` liest dort die Pads, sonst wie bisher die Polisa-Fassung. Polisa setzt das Feld nicht und bleibt unverändert. Ausstieg: Der Controller setzt den Ausstiegsanker auf Stationsdecks an die Gangkante des Decks (`walkway_world`), bisher nur bei `location_id == "polisa"`. Die Regel steht jetzt als reine Funktion `polisa_station_craft_runtime.uses_walkway_exit(map, location_id)`: Polisa über die Ortskennung wie bisher, zusätzlich jede Station mit eigenem Ortslayout. Ohne das füllt der Cutlass-Rumpf das Wrackdeck, der Ausstieg landet in einer Einzelzellen-Tasche am Deckrand und die Gruppe wartet dauerhaft (`insufficient_admission_space`, im roten Lauf gefunden).
7. **Friedlich-Flag:** Szenariofeld `peaceful_station`. `polisa_visit.json` setzt es. `scripts/mission/peaceful_station_contract.gd` liest das Feld einmal je Szenariokennung und hält es zwischengespeichert. Die Anzeige (`mission_a5_hud_layout.is_peaceful_station`) und die Kampftasten-Sperre im Controller lesen denselben Wert. Die Liste `PEACEFUL_STATION_SCENARIOS` entfällt.
8. `maps/wrackstation.json` in `productive_ground_maps.PLAYABLE`, nicht in `SELECTABLE`, damit sie nicht vor P5 in Lobbylisten erscheint. Szenario `data/mission_scenarios/wrackstation_visit.json` ohne Gegner, mit `peaceful_station: true`.

## Nicht-Ziele

`data/singleplayer/locations.json`, `star_system*.json`, Orbit- und Raumflugdateien, `simulation_root.gd` und `campaign_space_encounter.gd` gehören P1/P2. Keine Ortsanbindung an die Sternkarte, kein Andocktor im Orbit (P5). Keine Gegner, Beute oder Aufträge (P5). Keine neuen Tripo-Teile ohne Freigabe der Credits durch den Nutzer. Die übrigen `== "polisa"`-Prüfungen (Shuttle, Verwaltung, Klinik, Stationsdienst) bleiben Polisa-only.

## Zustandsbesitz

Unverändert. Die Karte ist Ortsgeometrie (`TerrainMapData`). Landung, Belegung und Bodenpräsenz gehören weiter dem Transportowner bzw. `SimulationRoot`. `station_pads()` bleibt eine reine Lesefunktion, die jetzt den Layoutpfad aus der Karte liest. `peaceful_station` ist Szenariodatum und wird nur gelesen. Die Visualszene ist Leseschicht ohne Kollision, Navigation oder Belegung. Flackertakt und MultiMesh-Instanzen sind reine Darstellung.

## Relevante Dokumente

`docs/dev/weltraum_einsaetze_entwurf.md`, `STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/tasks/POLISAR_LANDUNG_2026_12_03.md`, `docs/tasks/POLISA_TOTE_RAEUME_2026_12_05.md`, `docs/dev/homebase_direct_dropship_flow_contract.md`, `docs/dev/performance_warning_gate.md`.

## Akzeptanzkriterien

- `maps/wrackstation.json` lädt als `hex_axial_v1` 512×256 und hat eine zusammenhängende begehbare Fläche von etwa einem Drittel von Polisa (Polisa: 3.415).
- `station_pads()` liefert auf der Wrackstation genau `wrack_pad_01/02` aus dem eigenen Layout. Die Feldlandung nimmt einen Klick auf ein Wrack-Deck an und zentriert ihn. Die Cutlass passt mit realer Rumpfmaske. Der Trupp steigt auf echten Bodenzellen außerhalb des Rumpfs aus.
- Die Innenräume Frachtraum und Verwaltung sind vom Landedeck aus zu Fuß erreichbar; alle Gegner- und Beutemarker liegen auf erreichbaren Zellen.
- Fehlende Deckplatten sind gesperrt und haben keine Deckkachel.
- Polisa: `station_pads()` liefert unverändert 7 Pads; Polisa-Landung, Ausstieg und `polisa_visit` verhalten sich wie vorher; die Polisa-Karte ist byte-gleich.
- Friedlich: `polisa_visit` und `wrackstation_visit` blenden Kampfbefehle aus; ein Szenario ohne Feld nicht.
- Höchstens 6 dynamische Lichter mit einem gemeinsamen Takt; Trümmer und Asteroiden als MultiMesh ohne Kollision und Schatten.
- Bildbelege ohne `--headless` bei 1280×720 und 1920×1080, Polisa gegen Wrack; Leistungsmessung mit und ohne Asteroiden-Kulisse.

## Betroffene Dateien

- neu: `art/wrackstation_20261206/` (Autor-, Baugruppenskript, Layout, kompilierte Fakten), `tools/build_wrackstation.py`, `maps/wrackstation.json`, `scenes/terrain/wrackstation_assembly.tscn`, `scenes/terrain/wrackstation_visual.tscn`, `scripts/terrain/wrackstation_visual.gd`, `shaders/terrain/wrack_decay.gdshader`, `shaders/terrain/wrack_asteroid.gdshader`, `data/mission_scenarios/wrackstation_visit.json`, `scripts/tests/wrackstation_p4_verifier.gd`, `scripts/tests/wrackstation_p4_capture.gd`
- neu: `scripts/mission/peaceful_station_contract.gd`
- geändert: `art/polisar_r09_20261114/build_candidate.py` (Modus `SB_WRACKSTATION`), `scripts/mission/polisa_station_craft_runtime.gd`, `scripts/ui/mission_a5_hud_layout.gd`, `scripts/tests/mission_tactical_sandbox_controller.gd` (Friedlich-Taste liest das Feld, Ausstiegsanker über `uses_walkway_exit`), `scripts/mission/productive_ground_maps.gd`, `data/mission_scenarios/polisa_visit.json`

## Lokale Prüfung

Ergebnis 06.12.2026 (Godot 4.6.2, Worktree mit eigenem Importcache):

- `wrackstation_p4_verifier`: auf HEAD rot 7/8 (Friedlich-Feld, Registrierung, Karte fehlen), danach grün **59/0**. Zwischenstand zeigte zwei echte Fehler: Innenraumanker auf der Thekenreihe und Ausstieg in der Decktasche (siehe Umfang 6).
- Nachbarn, auf HEAD und danach gleich: `polisa_actual_station_collision_verifier` PASS, `polisa_actual_ground_deployment_verifier` PASS, `polisa_tote_raeume_verifier` 10/0, `polisa_tripo_production_verifier` 35/0, `polisa_verwaltung_verifier` 53/0 (Wegwerfprofil), `polisa_landen_knopf_l3_a6_verifier` 13/0 (Wegwerfprofil), `polisa_shuttle_pad_reservation_verifier`, `field_standard_pads_verifier`, `playtest_20261110_free_landing_verifier` grün, `usability_e346_verifier` 16/0, `usability_m1_paket_d_verifier` 28/0.
- Vorbestehend rot, gleiche Fehlzeilen auf HEAD: `review_completion_maps_verifier` 2 (station_outpost objective_point; mit Wrackkarte 324/2), `review_n1_product_map_identity_verifier` 2, `review_r02_map_selection_verifier` 6, `homebase_pads_testmaps_verifier` 1, `playtest_20261109_satellite_recovery_verifier` 40/7.
- Polisa-Kartenbau mit den Polisa-Schaltern: Ausgabe byte-gleich zu vorher. `homebase_source_hash_matches` ist schon auf main falsch (vorbestehend).
- Bilder ohne `--headless` (`wrackstation_p4_capture.gd`, `SB_WRACK_SIZE`), 1280×720 und 1920×1080: Wrack 6 Ansichten, Polisa 5 Ansichten.
- Messung (RTX 4070, Forward+, 1920×1080, Vsync aus, 240 Bilder nach 60 Aufwärmbildern, 2 Läufe, nur Stationsszene): Laden+Instanziieren Polisa 1,67 s, Wrack 1,0 s mit / 0,79 s ohne Asteroiden. Spielblick GPU p50 Polisa 1,0–1,14 ms, Wrack 0,27 ms mit / 0,22 ms ohne Asteroiden; Draw Calls 167 / 95 / 91; Primitive 767k / 294k / 288k. Asteroiden (373 Instanzen, 4 MultiMeshes) kosten +4 Draw Calls, ~0,05 ms GPU und ~0,2 s Ladezeit. Ganzspiel-Bildrate nicht gemessen.

## Risiken / offene Punkte

- Die Räume tragen die Polisa-Ausstattung (Ware im Frachtraum, Terminal in der Verwaltung). Der Verfallsshader färbt um, „Läden ohne Ware“ bräuchte eigene Modelle (Tripo-Freigabe).
- Bruchkanten sind nur angedeutet (fehlende Kacheln, Wrackteile). Echte Bruchkanten wären neue Tripo-Teile (Paket 3 des Entwurfs, Freigabe nötig).
- Stationsdienst, Kauf-Landung und Stationsabholung bleiben `location_id == "polisa"`. Für P5 reicht der normale Feld-Landeweg; der Ausstieg an der Gangkante gilt bereits für die Wrackstation.
- Die Wrackstation ist noch keinem Ort zugeordnet (`locations.json` gehört P1/P2). Der Landeweg ist nur über Karte und Szenario geprüft, nicht im echten Kampagnenflug.
- Die Flackerlichter sind in den Aufnahmen mit hellem Umgebungslicht kaum zu sehen; im Spiel mit der Stationsbeleuchtung prüfen.
- Die Verwaltung zeigt einen leeren Raum (Polisa-Terminal steht in der Polisa-Ausstattung, nicht im Raummodell).
