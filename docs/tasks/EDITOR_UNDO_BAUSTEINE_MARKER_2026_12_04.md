# Editor-Historie: begehbare Bausteine, Landepunkt-Marker, Objekt-Verschieben (04.12.2026)

Status: **umgesetzt** auf `task/editor-undo-bausteine-marker-20261204` (Basis main `ca18b0c5b`).
Anlass: Befunde ED1, ED2 und ED8 aus dem [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html).

## Ziel / Problem
- **ED1:** Wer einen begehbaren Baustein (Polisa-Laden) setzt, dreht, skaliert, verschiebt oder entfernt und Strg+Z drückt,
  sieht den Laden unverändert in der 3D-Ansicht, obwohl `place_presentation` zurückgesetzt ist. Strg+Y bringt den Laden
  in die Daten zurück, legt aber keinen Undo-Eintrag an; das nächste Strg+Z nimmt den Schritt davor zurück.
- **ED2:** Ein Kachel-Undo (z. B. Pinselstrich) setzt einen mit dem Marker-Werkzeug angelegten oder gezogenen einmaligen
  Marker (Landepunkt Spieler, Startpunkt Gegner, Einsatzziel …) zurück oder löscht ihn.
- **ED8:** Strg+Z während „Objekt verschieben" beendet den Modus nicht; jeder Klick meldet danach
  „Hier steht kein verschiebbares Objekt".

## Ursache (geprüft am Code von `ca18b0c5b`)
Die Editor-Historie kennt drei Zustandsarten:
1. **Kacheln** (`tile_states`: `TerrainTileData.to_dict()` je betroffenem Feld),
2. **Gebäudeplan** (`place_presentation_before` + `building_selection_before`: ganze `place_presentation` der Karte),
3. **externe Anker** (`extern_before`: Schnappschuss aus `editor_extern_undo.gd` – Marker, Interaktionspunkte, Gruppen,
   Streifenbindungen, Vorkommen der E2-Objekte).

- **ED1:** Begehbare Bausteine ändern keine Kachel; `request_building_operation` legt den Undo-Eintrag deshalb mit leeren
  `tile_states` an. `_undo_last_change` setzt zwar den Gebäudeplan zurück, steigt aber bei leerer Feldliste vor 3D-Refresh,
  Auswahl und Dirty-Markierung aus. `_redo_last_change` steigt bei leerer Feldliste aus, **bevor** der Gegeneintrag auf den
  Undo-Stapel kommt.
- **ED2:** `editor_extern_undo.gd::_is_owned_marker` zählt jeden einmaligen Markertyp, für den es ein E2-Markerobjekt gibt,
  immer als E2-Eigentum. `build_marker_id` liefert für einmalige Typen genau die Typkennung, deshalb sind Werkzeug-Marker
  und E2-Anker dieselbe Kennung. `restore` löscht oder versetzt sie bei jedem Kachel-Undo. Die vorhandene engere Prüfung
  `is_anchor_marker` fragt die ganze Karte zum aktuellen Zeitpunkt ab; beim Undo ist die E2-Kachel je nach Richtung schon
  zurückgesetzt oder noch nicht da, deshalb taugt sie hier nicht.
- **ED8:** `_building_move_id` wird beim Undo nur für Einträge mit `place_presentation_before` geleert.

## Umfang
- ED1: Undo und Redo behandeln einen Eintrag mit Gebäudeplan auch ohne Kacheln als echten Schritt (3D-Refresh,
  Auswahl, Dirty, Gegeneintrag auf den jeweils anderen Stapel).
- ED2: Ein Kachel-Undo fasst einmalige Marker nur an, wenn eine Kachel derselben Transaktion (Stand vorher oder nachher)
  das passende E2-Markerobjekt trägt. Marker mit Kennung `e2_...` bleiben unverändert E2-Eigentum.
- ED8: Undo und Redo beenden einen laufenden Verschiebe-Modus (Gebäude und Einfeld-Objekt), wenn sie einen Schritt ausführen.

**Zustandsbesitz bleibt unverändert:** Kacheln und `place_presentation` gehören den Kartendaten (`TerrainMapData`),
Marker der Karte, Szenarioanker dem Missionsszenario; Historie und Verschiebe-Modus gehören weiter dem Editor
(`map_editor.gd`). Es wird kein Zustand verschoben, nur die Wiederherstellung vervollständigt bzw. enger begrenzt.

## Nicht-Ziele
Taktikprofile, Übermalen, Begehbarkeit in Läden, Rückfrage bei ungespeichertem Auftrag, Kachelwerte beim Verschieben
(weitere Review-Befunde). Kein Umbau der Historie, kein eigenes Marker-Undo.

## Relevante Contracts / Dokumente
- `docs/dev/editor_building_authoring_contract.md` (Undo von Gebäuden, begehbare Bausteine)
- `docs/dev/map_editor_asset_workflow_contract.md` (Objekte verschieben)
- `docs/tasks/EDITOR_POLISA_BAUSTEINE_2026_12_01.md`, `docs/tasks/TASK_358_mapeditor_undo_stroke_transactions.md`
- `scripts/editor/editor_extern_undo.gd` (Kopfkommentar: E2-Anker-Historie, Editor-Verdrahtung 28.11.2026)

## Akzeptanzkriterien
- Laden setzen, drehen, entfernen: Strg+Z setzt Daten **und** 3D-Darstellung zurück, Strg+Y stellt beides wieder her;
  nach jedem Schritt stimmen Undo- und Redo-Tiefe.
- Pinselstrich, dann Landepunkt mit dem Marker-Werkzeug anlegen bzw. ziehen, dann Strg+Z: Marker bleibt, wo er ist.
- Ein über die Palette gesetzter E2-Landepunkt wird beim Undo seiner Kachel weiter samt Marker zurückgenommen.
- Strg+Z während „Objekt verschieben" beendet den Modus.

## Betroffene Dateien
- `scripts/editor/map_editor.gd` (Undo/Redo, Restore-Aufruf)
- `scripts/editor/editor_extern_undo.gd` (Markerumfang je Transaktion)
- `scripts/tests/editor_polisa_bausteine_verifier.gd`, `scripts/tests/editor_verdrahtung_verifier.gd`,
  `scripts/tests/editor_object_move_verifier.gd` (erweitert)

## Lokale Prüfung
Erst rot, dann Änderung, dann grün; danach Nachbar-Verifier (Undo-Transaktionen, Gebäude, Drehen, Skalieren, Marker, E2).
Ergebnisse siehe Abschnitt Durchführung.

## Durchführung (04.12.2026)
- ED1 `map_editor.gd`: `_undo_last_change` und `_redo_last_change` werten einen Eintrag mit `place_presentation_before`
  auch ohne Kacheln als Schritt, rufen `_queue_3d_map_refresh()` und legen den Gegeneintrag ab.
- ED2 `editor_extern_undo.gd`: neu `single_marker_scope(tile_states, map_data)`; `restore(..., single_scope)` fasst
  einmalige Marker nur innerhalb dieses Umfangs an. `_restore_tile_from_undo_state` bestimmt den Umfang vor dem
  Zurückschreiben der Kacheln (Stand vorher aus `tile_dict`, Stand nachher aus der aktuellen Kachel).
- ED8 `map_editor.gd`: Undo und Redo rufen `_cancel_building_move()`, sobald sie einen Schritt ausführen.
- Vertrag `editor_building_authoring_contract.md` um Gebäudeplan-Schritt und Undo/Redo-Ende des Verschiebens ergänzt.

Prüfung (rot = unveränderter Code mit erweiterten Verifiern):
- `editor_polisa_bausteine_verifier` 84/7 → 91/0 (ED1: Setzen, Drehen, Entfernen je Undo/Redo; Daten, Modelle unter
  `PlaceReferenceDressing`, Undo-/Redo-Tiefe).
- `editor_verdrahtung_verifier` 77/3 → 80/0 (ED2: Werkzeug-Landepunkt angelegt und gezogen bleibt; E2-Landepunkt folgt seiner Kachel).
- `editor_object_move_verifier` 29/3 → 32/0 (ED8: Strg+Z und Strg+Y über `_unhandled_input` beenden das Verschieben).
- Nachbarn unverändert: `editor_building_controls_verifier` 29/0, `editor_building_scale_verifier` 27/0,
  `editor_rotation_fine_verifier` 25/0, `editor_wall_gate_verifier` 42/0 (Wegwerfprofil unter `%TEMP%\sb_a883`).
- Vorbestehend rot, vor und nach der Änderung mit denselben FAIL-Zeilen: `task_358_mapeditor_undo_stroke_transactions` 13/4,
  `editor_e2_bestuecken_verifier` 82/2 (Testkarte ≠ aktuelle GM01-Kopie), `bugfix_map_editor_station_floor_structure_undo` 53/11
  (Palettenvorschau), `explicit_hex_ramp_editor_test` 18/1.

## Nacharbeit nach Prüfung (04.12.2026)
Unabhängige Prüfung: kein blockierender Fehler. Sechs Punkte, je zuerst am Code geprüft, dann roter Fall, dann Änderung.
1. **Redo stellt die Auswahl her – bestätigt.** `_redo_last_change` rief nur `_restore_explicit_terrain_selection`,
   das auf Karten ohne explizites Hexgitter sofort zurückkehrt. Die Polisa-Testkarte (`create_empty`, ohne
   explizite Höhenregeln) ist so eine Karte: nach Strg+Z, Strg+Y blieb die Auswahl `(-1, -1)`. Redo setzt jetzt wie
   Undo `building_selection_before`; Laden gewählt, Gebäudeleiste sichtbar.
2. **Ankermarker im Marker-Werkzeug – bestätigt.** `BESTUECKEN.sync` → `ensure_anchor` → `_materialize` setzt den
   Marker eines vorhandenen E2-Markerobjekts auf dessen Kachel (`set_marker_position`) bzw. legt ihn neu an. Das läuft
   nach jedem Undo/Redo mit Kacheln und vor dem Speichern/Live-Test (`_sync_object_anchors`). Im roten Lauf ließ sich
   der Ankermarker versetzen und löschen; der nächste fremde Strg+Z legte ihn wieder auf seine Kachel.
   Jetzt lehnen `_move_marker_to_world_position` und `_delete_selected_marker` einen Ankermarker
   (`is_anchor_marker`) ab: „Dieser Marker gehört zum Objekt auf Feld x,y. Verschiebe das Objekt." bzw. „… Lösche das
   Objekt." Neu `EXTERN_UNDO.anchor_tile_grid`. Ziehen war schon vorher ausgeschlossen (Auswahl auf der Karte
   überspringt Ankermarker); der Weg lief über Liste/„Hinzufügen" plus Klick.
3. **Markerumfang verpflichtend – umgesetzt.** `restore(..., single_scope)` und `_restore_extern_anchors(state, marker_scope)`
   ohne Standardwert; Prüfer liest `default_args` von `restore`.
4. **Doku – umgesetzt.** Neuer Abschnitt „E2-Objekte und Marker in der Historie" in
   `docs/dev/map_editor_asset_workflow_contract.md` (kein eigener E2-Vertrag vorhanden); „Kein Redo" in
   `editor_building_authoring_contract.md` richtiggestellt.
5. **Kosten – umgesetzt.** Undo/Redo eines Eintrags ohne Kacheln ruft `_sync_external_object_properties()` nicht mehr.
   Gefahrlos, weil ein reiner Gebäudeplan keine E2-Kachel und keinen Anker ändert und solche Einträge vor ED1 nie bis
   zum Abgleich kamen. Prüffall: Kistenmarker absichtlich entfernt; Undo/Redo des Ladens legen ihn nicht an (Abgleich
   lief nicht), Daten und 3D-Ansicht stimmen, `_sync_object_anchors()` vor dem Speichern legt ihn wieder an.
6. **Editor ohne Szenario – widerlegt.** `_load_map` und `_create_new_map` legen ohne geladenen Auftrag sofort
   `_create_default_mission_scenario()` an; geladene Aufträge ersetzen es nur. `_mission_scenario` ist nur vor dem
   ersten Laden in `_ready` null. Prüffälle: neue Karte und geladene Karte ohne Szenariodatei haben ein Szenario;
   „Strg+Z entfernt den neu angelegten E2-Landepunkt samt Marker" bleibt grün. Keine Änderung.

Prüfung nach der Nacharbeit (rot vorher in Klammern): `editor_polisa_bausteine_verifier` 99/0 (96/3),
`editor_verdrahtung_verifier` 86/0 (83/3), `editor_object_move_verifier` 32/0; Nachbarn `editor_building_controls_verifier`
29/0, `editor_building_scale_verifier` 27/0, `editor_rotation_fine_verifier` 25/0, `editor_wall_gate_verifier` 42/0,
`task_115_verifier` 19/0. Vorbestehend rot, unverändert: `gm01_frontier_editor_guard_verifier` 21/3 (Speicher-Rundlauf;
mit den Editor-Dateien von `ca18b0c5b` ebenso 21/3) sowie die vier oben genannten.

Prüfläufe der Nacharbeit mit umgeleitetem `APPDATA` unter `%TEMP%\sb_a883_nach`. Die ersten Läufe dieses Tasks
schrieben noch in Scratch-Unterordner des echten `user://` (`polisa_bausteine_<pid>`, `object_move_<pid>`,
`editor_verdrahtung_verifier_*`, `e2_verifier`).

## Risiken / offene Punkte
- 3D-Darstellung nur strukturell geprüft (Knoten unter `PlaceReferenceDressing`, Drehwinkel gegen Daten), kein Bildbeleg.
- Marker mit Kennung `e2_...` folgen weiter jedem Kachel-Undo, das einen Ankerstand gesichert hat (unverändert, nicht Teil von ED2).
- Undo/Redo bei leerem Stapel lässt einen laufenden Verschiebe-Modus bestehen (es passiert kein Schritt).
