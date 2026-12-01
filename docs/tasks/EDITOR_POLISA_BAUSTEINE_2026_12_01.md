# Editor: Polisa-Bausteine, gesetzte Modelle frei drehen, verschieben, skalieren (01.12.2026)

Status: **geplant**, nicht begonnen. Branch `task/editor-polisa-bausteine-20261201` (Basis main `5a8351bf9`).

## Ziel / Problem
Wunsch von Björn (01.12.2026):
1. Alle Modelle der Raumstation Polisa (und weitere Stationsteile) sollen als Bausteine in den Karten-Editor.
2. Ein gesetztes Modell soll sich nachträglich drehen, verschieben und skalieren lassen.
3. Die neue Tankstation (`basis_treibstofftank_01`) ist zu klein.

## Ursache / Bestand (Lesestand main `5a8351bf9`)
- **Polisa ist kein Kartenbau.** `maps/polisa_station.json` hat nur flache Bodenkacheln und genau einen Prop
  `res://scenes/terrain/polisa_station_visual.tscn` ohne `asset_id`; der Editor kann ihn weder auswählen noch bearbeiten
  (`building_layout_authoring.gd::supported()` verlangt einen Eintrag im Gebäudekatalog).
  Die Station selbst ist ein einziges Blender-Modell `Assets/curated/polisar_r09_20261114/polisar_station.glb`
  (Teile laut `art/polisar_r09_20261114/model_manifest.json`). Die Läden (Waffen, Rüstung, Technik, Versorgung, Fracht)
  sind keine eigenen Modelle, sondern Teil von `Struktur_Innenbereich`; ihre Grundrisse stehen in
  `art/polisar_r09_20261114/layout_compiled.json` → `rooms`. Dazu kommen `ring.glb`, `verwaltung.glb`, `krankenstation.glb`
  (`Assets/curated/polisa_raeume_20261201/`), fest im Skript `scripts/terrain/polisa_station_visual.gd` platziert.
  Kein Polisa-Modell steht in `data/terrain_tile_catalog.json`, `data/terrain_3d_asset_mapping.json` oder
  `data/frontier_building_visual_catalog.json`.
- **Drehen:** nur 90°-Schritte (`map_editor.gd::_normalize_object_rotation_degrees` rundet mit `snappedf(…, 90)`;
  Hex-Rampen 60°). Der Gebäudeplan (`building_layout_authoring.gd`, Aktion `rotate`) nimmt jeden Winkel an.
  Vertrag `docs/dev/map_editor_asset_workflow_contract.md` § Rotation legt 90° fest → muss geändert werden.
- **Verschieben:** nur Gebäude (`_begin_building_move`, rastet auf Feldmitte). Einfeld-Objekte nicht verschiebbar.
- **Skalieren:** Einfeld-Objekte nachträglich über `ObjectScaleSpinBox` (0,25–2,5). Gebäude nachträglich gesperrt
  (`set_selected_object_scale` bricht ab, `_tile_has_scalable_object` → false); Maßstab nur beim Platzieren.
- **Laufzeit** übernimmt Drehung und Maßstab bereits: Gebäude über `place_reference_dressing.gd::build()`
  (`scale`, `rotation_degrees`), Einfeld-Objekte über `terrain_map_3d_view.gd::_add_asset_model_visual`.
- **Tankstation:** Modell `art/tripo_models_20261124/basis_treibstofftank_01.glb`, Editor-Szene
  `scenes/terrain/editor_e4/basis_treibstofftank_01.tscn` (Faktor 1.0641116), Hülle in
  `data/frontier_building_visual_catalog.json`, Register `data/visual/editor_e4_modelle.json` (`hoehe_m` 3,0,
  `hoehe_soll_m` [2,5; 4,0]), Heimatbasis `data/visual/structure_model_overrides.json` (`scale` 1.2367, `block_rects`),
  Einsatzkarten mit eigenem `scale` (`maps/fortified_outpost.json`, `maps/Ground_Mission02_128x128.json`).
  Der Prüfer `editor_e4_modelle_verifier.gd` bindet Szenenfaktor, Register, Hülle und Höhenband aneinander.

## Umfang (Vorschlag, Reihenfolge)
- **S1 Tankstation größer:** Zielhöhe festlegen, Faktor in Szene, Register, Hülle, Heimatbasis-Override und
  Kartenmaßstäben gemeinsam anheben; Höhenband im Register mitziehen.
- **S2 Gebäude nachträglich skalieren:** Maßstab gesperrt aufheben; Skalieren läuft wie Drehen über `plan("scale")`,
  rechnet reservierte Felder neu und lehnt ab, wenn die neue Hülle Felder anderer Objekte trifft. Ein Undo-Schritt.
- **S3 Freier Drehwinkel:** Feinschritt (Vorschlag 15°, mit Umschalt 90°) für Gebäude und Einfeld-Objekte;
  Vertrag anpassen. Reservierte Felder bei Gebäuden aus der gedrehten Hülle.
- **S4 Einfeld-Objekte verschieben:** Ziehen/Klick-Ziel wie bei Gebäuden, Objekt wandert mit Drehung und Maßstab
  auf ein freies Feld (keine Position außerhalb der Feldmitte, weil Kacheln keine eigene Position speichern).
- **S5 Polisa-Bausteine:** Ring, Verwaltung, Krankenstation als Gebäude-Bausteine in eine neue Palettengruppe
  `polisa`. Die Läden aus `Struktur_Innenbereich` je Raum aus dem Blender-Modell (`blender/polisar_r09.blend`,
  `art/polisar_r09_20261114/build_station.py`) als eigene GLBs exportieren und ebenso eintragen.
  Die Spielkarte `polisa_station` bleibt bis zu einem eigenen Umbau-Task beim festen Visual-Skript.

## Durchführung S1 Tankstation (01.12.2026)
Entscheidung Björn: 5 m hoch (vorher 3,0 m). Faktor 5/3 an allen Stellen:
- Editor-Szene `basis_treibstofftank_01.tscn` 1.0641116 → 1.7735194; Register `massstab` 1.7735194, `hoehe_m` 5,0,
  `hoehe_soll_m` [4,5; 5,5], `anker_versatz` z −1,24.
- Heimatbasis `structure_model_overrides.json#treibstofftank`: `scale` 1.2367 → 2.0612, `real_height_range` [4,5; 5,5],
  `offset` z −0,97 → −1,24 (größerer Rahmen hält weiter ≥ 1 Abstand zum Landepad-Rand z 12,59), `block_rects`
  [25.6167, 10.2103, 2.1667, 1.3335] (alter Rahmen × 5/3 um die neue Mitte).
- Gebäudekatalog-Hülle x ±0,932162, z −0,579991..0,567368, Höhe 1,455707.
- Einsatzkarten (Ground_Mission02, fortified_outpost, satellite_crash_site, trade_outpost, windbruch_outpost ×3):
  `scale` 1.06287 → 1.77145. Nächstes Nachbarobjekt je Tank ≥ 2,19 Einheiten entfernt, Tank reicht ≤ 0,89 → keine Überschneidung.

Prüfung: `editor_e4_modelle_verifier` 276/0, `editor_e1_eight_maps_load_verifier` 24/0,
`structure_model_overrides_verifier` 152/2. Die zwei Fehler kommen von der Basisfigur, nicht vom Tank:
Der Prüfer misst gegen die heutige Basisfigur 0,520 Einheiten = 1,8 m. Alle Maßstäbe der Heimatbasis wurden mit
Figur 0,609 gebaut (0,609 × K 0,860444 = 0,524 = Einsatzfigur). Gegen 0,520 wirkt der Tank 5,86 m und das Tor von
`lager_werkstatt` (unverändert, vorbestehend) 2,46 m. Folgepunkt: Größe der Basisfiguren gegen den Maßstab der Gebäude klären
(Figur wieder 0,609 oder alle Basisgebäude anpassen).

## Durchführung S2 Gebäude nachträglich skalieren (01.12.2026)
- `building_layout_authoring.gd`: neue Aktion `scale` (setzt `scale`, Rest wie `rotate`: Hülle, reservierte Felder,
  Überschneidung, Untergrund, Marker/Patrouillen, ein Undo-Schritt über `request_building_operation`).
- `map_editor.gd`: `_tile_has_scalable_object` gibt für Gebäude `true` (Maßstab-Feld bedienbar);
  `set_selected_object_scale` schickt bei Gebäuden `scale` an den Gebäudeplan, gleicher Wert erzeugt keinen Schritt,
  abgelehnt → Feld zeigt wieder den Ist-Wert. GM01-Schutz bleibt (Plan lehnt ab).
- Vertrag `editor_building_authoring_contract.md` ergänzt.
- Prüfung: neu `editor_building_scale_verifier` 27/0 (echte Editor-Szene: größer/kleiner, Felder folgen, Undo,
  Überschneidung abgelehnt, Speichern/Laden, Grenze 2,5); `editor_building_controls_verifier` 29/0,
  `gm01_frontier_editor_guard_verifier` 24/0, `task_483_map_editor_asset_workflow_polish` 23/1 (Fehler
  „Palette nach Anzeigenamen sortiert“ besteht auch ohne diese Änderung).
- Hinweis: Die Drehknöpfe bleiben in diesem Schritt bei ±90° (S3).

## Durchführung S3 Drehen in 15-Grad-Schritten (01.12.2026)
- `map_editor.gd`: Konstanten `ROTATION_FINE_STEP_DEGREES` 15 und `ROTATION_COARSE_STEP_DEGREES` 90. Drehwerkzeug:
  Klick +15°, Umschalt 90°, Strg zurück (Rampen weiter 60°, zurück mit Strg oder Umschalt). Neue Knöpfe −15/+15 im
  Eigenschaftsbereich (gleiche Sperre wie ±90) und −15°/+15° bei Gebäuden. `_normalize_object_rotation_degrees` rastet
  auf 15° statt 90°. Laden, Speichern und 3D-Ansicht übernehmen beliebige Winkel bereits (keine Rundung außerhalb des Editors).
- Verträge `map_editor_asset_workflow_contract.md` (§ Rotation) und `editor_building_authoring_contract.md` angepasst.
- Prüfung: neu `editor_rotation_fine_verifier` 25/0 (Objekt und Gebäude, Klick/Umschalt/Strg, Knöpfe, Sperre, Undo,
  reservierte Felder = gedrehte Hülle, Speichern/Laden); `editor_building_scale_verifier` 27/0,
  `editor_building_controls_verifier` 29/0, `editor_e3_ui_layout_verifier` 285/0, `gm01_frontier_editor_guard_verifier` 24/0.
  Vorbestehend rot (auf main `c4aea50ab` ohne S3 gleich): `bugfix_map_editor_asset_rotation_context_menu` 40/1
  (3D-Modell `factory_building_a`), `task_491_map_editor_runtime_builder_workbench` (Werkbank-Leiste fehlt),
  `task_483_map_editor_asset_workflow_polish` 23/1 (Palettensortierung).
- Kontextmenü dreht weiter in 90°-Schritten.

## Durchführung S4 Einfeld-Objekte verschieben (01.12.2026)
- `map_editor.gd`: Objekt-Verschieben nutzt denselben Modus wie Gebäude (`_building_move_id` mit Präfix `obj:` + Quellfeld),
  damit Esc, Werkzeug-/Vorlagenwechsel und Undo ihn über die bestehenden Stellen beenden. Start über Knopf `Verschieben`
  (neue Zeile `ObjectMoveRow`, nur bei verschiebbarem Objekt sichtbar) oder Kontextmenü `Verschieben` (vorher „Gebäude verschieben“).
  `_move_object_to_grid` prüft Ziel (frei, kein Gebäude, freier Boden, in der Karte), nimmt Drehung, Maßstab und
  E2-Eigenschaften (`read_values`/`write_value`) mit; ein Undo-Schritt für beide Felder, Auswahl folgt.
- Vertrag `map_editor_asset_workflow_contract.md` § Objekte verschieben.
- Prüfung: neu `editor_object_move_verifier` 26/0 (Knopf, Zielklick, Werte wandern, Bodenwerte, Undo, vier Ablehnungen,
  Esc, Kiste behält Art/Inhalt/Menge, Speichern/Laden); `editor_building_controls_verifier` 29/0,
  `editor_rotation_fine_verifier` 25/0, `editor_building_scale_verifier` 27/0, `editor_e2_bestuecken_verifier` 84/0,
  `editor_e3_ui_layout_verifier` 285/0, `gm01_frontier_editor_guard_verifier` 24/0;
  `bugfix_map_editor_asset_rotation_context_menu` 40/1 (vorbestehend).
- Grenze: Missionsanker (Marker, Gruppe) werden beim Umzug neu angelegt; ihr Undo läuft wie beim Löschen über das Szenario, nicht über die Kachel-Historie.

## Durchführung S5 Polisa-Bausteine (01.12.2026)
- Neue Palettengruppe `polisa` mit sieben Bausteinen (Gebäudekatalog + Palette + Szene `scenes/terrain/editor_polisa/*.tscn`
  + Vorschau `art/editor_polisa_20261201/vorschau_*.png`, gerendert mit `tools/render_editor_vorschau.py`):
  - Fünf Läden Infanterie, Rüstung, Technik, Versorgung, Fracht: aus dem Stationsmodell geschnitten mit
    `art/polisa_bausteine_20261201/export_laeden.py` (Blender 5.1 kopflos; nutzt `build_station.py#build_structure`,
    Raumrechteck aus `layout.json` + 0,3 Rand, ab Deckplatte, um die Raummitte zentriert) → `Assets/curated/polisa_bausteine_20261201/laden_*.glb`,
    Maße und Hashes in `art/polisa_bausteine_20261201/manifest.json`. Je 16,6 × 16,6 Einheiten (1 Einheit = Hexfeldabstand, wie Polisa).
  - Verwaltung (21,8 × 28 × 9) und Krankenstation (20 × 17,8 × 9,3): Tripo-Modelle aus `polisa_raeume_20261201` mit den Breiten aus
    `polisa_station_visual.gd` (`REAR_ROOMS`).
- Läden sind **begehbar** (neues Katalogfeld `begehbar`, `building_layout_authoring.gd::walkable`): als Ganzes wählen, drehen,
  skalieren, verschieben, entfernen; sperren keine Felder, keine Untergrunddaten, keine Überschneidungsprüfung — wie Polisa heute
  (reine Darstellung). Verwaltung und Krankenstation sperren ihre Felder wie andere Gebäude. Vertrag `editor_building_authoring_contract.md`.
- **Nicht übernommen:** der Tripo-Ring (170 Einheiten Durchmesser). Als Baustein würde seine Hülle fast jede Karte umfassen und alles
  darin wäre „im Ring“ gewählt. Dafür bräuchte es eine eigene Regel (Auswahl nur über den Rand). Schilder, Schaufiguren und Beschriftungen
  der Läden sind in Polisa Godot-Knoten des Visual-Skripts und fehlen den Bausteinen.
- Prüfung: neu `editor_polisa_bausteine_verifier` 63/0 (Palette, Vorschau, Namen, Hülle = Modellgrenzen, Laden begehbar/wählbar/
  drehen/skalieren/verschieben, Verwaltung sperrt 743/743 Felder, Überschneidung, Speichern/Laden); `map_editor_hex_palette_verifier`
  63/0 (jetzt 11 Gruppen, 164 sichtbar), `editor_building_controls_verifier` 29/0, `editor_building_scale_verifier` 27/0,
  `editor_rotation_fine_verifier` 25/0, `editor_object_move_verifier` 26/0, `editor_e4_modelle_verifier` 276/0,
  `editor_e3_ui_layout_verifier` 287/0, `editor_e1_eight_maps_load_verifier` 24/0, `outpost_blocking_verifier` 130/0,
  `review_completion_building_material_verifier` 30/0.
- Folgepunkt: die Spielkarte Polisa aus diesen Bausteinen neu aufbauen (eigener Task, siehe Nicht-Ziele).

## Nicht-Ziele
- Kein Umbau der Spielkarte Polisa auf Kartenbausteine in diesem Task (eigener Folgeschritt nach S5).
- Keine freie Position zwischen Feldmitten, keine Kippung im Editor.
- Keine Änderung an Gameplay-Wahrheit: Editor schreibt nur Kartendaten.

## Relevante Contracts / Dokumente
- `docs/dev/map_editor_asset_workflow_contract.md` (Rotation, Scale, Gebäude)
- `docs/dev/editor_building_authoring_contract.md` (Prop-Felder, reservierte Felder, Undo)
- `docs/dev/graphics_reference_revision_contract.md` (Modellstatus, Maßstab)
- `docs/tasks/EDITOR_BUILDINGS_2026_11_10.md`, `TASK_668_map_editor_asset_scale_override_presets.md`,
  `TASK_669_map_editor_placement_rotation_overrides.md`, `TASK_296_map_editor_palette_taxonomy_space_station_assets.md`,
  `TASK_493_map_editor_station_builder_focus.md`

## Akzeptanzkriterien
- Tankstation hat die festgelegte Höhe in Editor, Heimatbasis und Einsatzkarten; `editor_e4_modelle_verifier` grün.
- Ein gesetztes Gebäude lässt sich nachträglich skalieren, frei drehen und verschieben; reservierte Felder folgen;
  Überschneidungen werden abgelehnt; je Aktion ein Undo-Schritt; Speichern/Laden erhält alle Werte.
- Ein gesetztes Einfeld-Objekt lässt sich frei drehen und auf ein anderes Feld verschieben, mit Maßstab und Drehung.
- Die Einsatzansicht zeigt gedrehte/skalierte Objekte wie der Editor (gleicher Renderer).
- Polisa-Bausteine stehen in der Palette mit Vorschaubild und deutschem Namen und lassen sich setzen.
- Bestehende Karten laden unverändert (`editor_e1_eight_maps_load_verifier`), alte 90°-Werte bleiben gültig.

## Betroffene Dateien (erwartet)
`scripts/editor/map_editor.gd`, `scripts/editor/building_layout_authoring.gd`, `scripts/editor/editor_bauteil_namen.gd`,
`data/terrain_tile_catalog.json`, `data/terrain_3d_asset_mapping.json`, `data/frontier_building_visual_catalog.json`,
`data/visual/editor_e4_modelle.json`, `data/visual/structure_model_overrides.json`,
`scenes/terrain/editor_e4/basis_treibstofftank_01.tscn`, neue Szenen/GLBs für Polisa-Bausteine, zwei Verträge, neue Prüfer.

## Lokale Prüfung
- Neue Prüfer je Schritt (Skalieren/Drehen/Verschieben über `building_layout_authoring` und die Editor-Szene, Speichern/Laden).
- Bestehend: `editor_e1_eight_maps_load_verifier`, `editor_e3_ui_layout_verifier`, `editor_e4_modelle_verifier`,
  Gebäude-Authoring-Prüfer.
- Sichtprobe im Editor und in einer Einsatzkarte (Aufnahme).

## Risiken / offene Punkte
- Freier Winkel bei Gebäuden: reservierte Felder aus gedrehter Hülle sind bei 15° gröber als die Sicht; Wege/Sicht können
  leicht vom Bild abweichen.
- Läden aus dem Blender-Modell herauslösen braucht saubere Ursprünge und Hüllen je Raum; Aufwand höher als für die Tripo-Räume.
- Entscheidungen Björn: Zielhöhe der Tankstation; Drehschritt (15° oder ganz frei); ob die Spielkarte Polisa später aus Bausteinen gebaut werden soll.
