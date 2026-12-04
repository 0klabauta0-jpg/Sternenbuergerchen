# Karteneditor: Review-Befunde ED3 bis ED7 (04.12.2026)

Status: **umgesetzt** (ED3, ED4, ED6, ED7), **Entscheidung offen** (ED5, Weitertragen des Auftrags bei ED6) auf
`task/editor-review-befunde-20261204`.
Anlass: Befunde ED3–ED7 aus dem [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html) (alle „plausibel“,
aus dem Code gelesen, Stand der Review 02.12.).

**Zweigbasis:** Dieser Zweig baut bewusst auf `task/editor-undo-bausteine-marker-20261204` (Spitze `4cb1f7fe9`, noch nicht
in `main`) auf, weil beide dieselben Editor-Dateien ändern (Undo/Redo für Gebäudeplan, Markerumfang beim Wiederherstellen
der Anker, Ankermarker im Marker-Werkzeug gesperrt; siehe [EDITOR_UNDO_BAUSTEINE_MARKER_2026_12_04.md](EDITOR_UNDO_BAUSTEINE_MARKER_2026_12_04.md)).
Er muss nach jenem Zweig integriert werden.

## Einordnung je Befund (geprüft am Code von `4cb1f7fe9`)

| Befund | Ergebnis |
|---|---|
| ED3 Gegnergruppen-Bereich überschreibt Taktik | **stimmt** |
| ED4 Boden-Bauteil übermalen löscht E2-Objekt | **stimmt** |
| ED5 Begehbare Läden sperren ihre Felder im Editor | **Entscheidung nötig** (Verhalten belegt, nicht geändert) |
| ED6 Laden/Neu fragt nicht nach ungespeichertem Auftrag | **stimmt** (Rückfrage); Weitertragen des Auftrags: Entscheidung nötig |
| ED7 Objekt verschieben verliert eigene Kachelwerte | **stimmt** (Kachelwerte); Ankerfolgen: offen |

## Ziel / Problem
- **ED3:** `editor_bestuecken.gd::write_group` ersetzt das Taktikprofil, sobald es nicht einem der drei bekannten Profile
  (`guard_hold`, `patrol_probe`, `defensive_cover`) entspricht; `read_group` zeigt unbekannte Profile als „Wache“. Jede
  Änderung im Bereich „Gegnergruppen“ (z. B. nur die Zahl) schreibt so `guard_hold`, setzt `armor_id` und damit über
  `_refresh_roster` `vertical_slice.finite_enemy_roster = true`, und löscht die Streifenbindung einer solchen Gruppe.
- **ED4:** `map_editor.gd::_apply_brush_at_world_position` ruft `_on_object_removing` für jedes Feld mit Objekt, sobald der
  Pinseltyp ein anderer ist, auch wenn der Typ (Oberflächenpinsel `ground_flat`, Strukturebene) das Objekt stehen lässt.
  Danach legt `_on_object_placed` den Anker mit Standardwerten neu an: eingestellte Werte (Kisteninhalt, Gruppenzahl) sind weg.
- **ED5:** `building_layout_authoring.gd::id_at_grid` zählt auch begehbare Bausteine; alle Editorwege, die über
  `_building_owns_grid`/`_building_id_at_selected` laufen, behandeln die Felder eines Ladens wie Gebäudefelder.
- **ED6:** `_on_load_pressed` und `_on_new_map_pressed` prüfen nur `_dirty` (Karte), nicht `_scenario_dirty` (Auftrag);
  das Hauptmenü (`_on_main_menu_pressed`) und „Auftrag laden“ prüfen beides.
- **ED7:** `_move_object_to_grid` setzt das Ziel über `apply_type_to_tile` auf Katalogwerte und übernimmt nur Drehung,
  Maßstab und E2-Schemawerte; im Kachelbereich geänderte Werte (Begehbarkeit, Sichtsperre, Deckung, Objekthöhe) gehen verloren.

## Zustandsbesitz
- **Kartendaten** (`TerrainMapData`: Kacheln, `place_presentation`, Marker): unverändert Eigentum der Karte.
- **Auftrag/Szenario** (`MissionScenarioData`: Gegnergruppen, Interaktionspunkte, Vorkommen, `wave_config`,
  `vertical_slice`): unverändert Eigentum des Szenarios; `editor_bestuecken.gd` ist der Schreibweg.
- **Editor-Historie** (`map_editor.gd`: Undo/Redo-Stapel mit Kacheln, Gebäudeplan, externen Ankern): unverändert.
- Kein Fix verschiebt Zustand. ED3 begrenzt, was `write_group` überschreibt; ED4 begrenzt, wann ein Anker entfernt wird;
  ED7 übernimmt mehr Quellwerte in denselben Undo-Schritt; ED6 erweitert nur die Bedingung der vorhandenen Rückfrage.

## Umfang
- ED3: Unbekanntes Profil bleibt erhalten (Auswahl zeigt „Eigenes Profil (<id>)“), Profil wechselt nur bei geändertem
  Verhalten; `armor_id` nur bei Gruppen, die schon eine haben, E2-Gruppen (`e2_…`) oder ausdrücklich geänderter Rüstung;
  Waffe nur bei neuen Gruppen, vorhandener `weapon_id` oder geänderter Waffe; Streifenbindung bei eigenem Profil unverändert.
- ED4: Anker nur entfernen, wenn der neue Typ das Objekt der Kachel tatsächlich ersetzt oder leert (Probe auf einer Kopie der
  Kachel über denselben Katalogpfad).
- ED6: Laden und Neu fragen wie das Hauptmenü bei `_dirty or _scenario_dirty` mit dem vorhandenen Dialog.
- ED7: Felder `walkable`, `blocks_los`, `cover_value`, `object_height`, die an der Quelle vom Katalogwert des Objekts abweichen,
  wandern mit.

## Nicht-Ziele
- ED5: keine Verhaltensänderung (Regelentscheidung, siehe unten).
- ED6: kein neuer Dialog; das Weitertragen eines geladenen oder ungespeicherten Auftrags auf eine andere Karte bleibt (Entscheidung).
- ED7: Anker werden weiter entfernt und neu angelegt (Kennung folgt dem Feld); nur Schemawerte wandern mit.
- Kein Undo-Schritt für den Szenario-Bereich „Gegnergruppen“ (vorbestehend: dieser Bereich schreibt ohne Historie).

## Relevante Contracts / Dokumente
- `docs/dev/map_editor_asset_workflow_contract.md` (Objekte verschieben, E2-Objekte und Marker in der Historie)
- `docs/dev/editor_building_authoring_contract.md` (begehbare Bausteine)
- `docs/tasks/EDITOR_UNDO_BAUSTEINE_MARKER_2026_12_04.md` (Zweigbasis)
- `scripts/editor/editor_bestuecken.gd` (Kopfkommentar: E2-Schreibweg)

## Akzeptanzkriterien
- ED3: Gruppe mit `aggressive_push`, ohne Rüstung, mit Streifenbindung; Zahl im Bereich „Gegnergruppen“ von 4 auf 5:
  Profil, Bindung und `finite_enemy_roster` bleiben, keine `armor_id`; „Verhalten: Wache“ setzt weiterhin `guard_hold`.
- ED4: Gegnergruppe (Zahl 3) und Kiste (Munition) mit `ground_flat` übermalen: Objekte, Marker und Szenariowerte bleiben;
  Strg+Z/Strg+Y stellen die Kacheln her. Ein Typ, der das Objekt leert, entfernt den Anker weiter.
- ED6: Bei ungespeichertem Auftrag öffnen Laden und Neu die Rückfrage; Abbrechen ändert nichts.
- ED7: Deckung 80 und Sichtsperre an der Quelle wandern beim Verschieben mit; Strg+Z stellt beide Felder her.

## Betroffene Dateien
- `scripts/editor/editor_bestuecken.gd`, `scripts/editor/map_editor_mission_scenario_panel.gd` (ED3)
- `scripts/editor/map_editor.gd` (ED4, ED6, ED7)
- Verifier: `editor_verdrahtung_verifier.gd` (ED3, ED4), `review_editor_scenario_switch_verifier.gd` (ED6),
  `editor_object_move_verifier.gd` (ED7), `editor_polisa_bausteine_verifier.gd` (ED5-Beleg)

## Lokale Prüfung
Erst rot am unveränderten Code, dann Änderung, dann grün; Nachbar-Verifier vorher/nachher mit umgeleitetem `APPDATA`.
Ergebnisse unter Durchführung.

## Durchführung (04.12.2026)
- ED4 `map_editor.gd`: neu `_brush_type_replaces_object(tile, type_id)`; `_apply_brush_at_world_position` ruft
  `_on_object_removing` nur noch, wenn sie wahr ist.
- ED3 `editor_bestuecken.gd`: `read_group` meldet unbekannte Profile mit ihrer Kennung; `write_group` wie unter Umfang
  (Waffe wird nach einem Profilwechsel neu gesetzt, wenn sie vorher gesetzt war). `map_editor_mission_scenario_panel.gd`:
  Verhaltensauswahl erhält den Eintrag „Eigenes Profil (<id>)“.
- ED7 `map_editor.gd`: neu `_object_own_fields(tile, object_id)` (Probe auf Kopie, Vergleich mit Katalogwert).
- ED6 `map_editor.gd`: `_on_load_pressed`, `_on_new_map_pressed` prüfen `_dirty or _scenario_dirty`.
- Vertrag `map_editor_asset_workflow_contract.md` ergänzt (Verschieben, Übermalen, Gegnergruppen-Bereich).

Prüfung (rot = erweiterter Verifier am unveränderten Code; `APPDATA` je Lauf unter `%TEMP%\sb_edrev_*`):
- `editor_verdrahtung_verifier` 86/0 (Basis) → 96/9 rot (ED4 4, ED3 5) → 105/0.
- `editor_object_move_verifier` 32/0 → 38/3 rot → 41/0.
- `review_editor_scenario_switch_verifier` checks=55 failures=0 → 77/4 rot → 77/0.
- `editor_polisa_bausteine_verifier` 99/0 → 99/0 (ED5 nur BELEG-Zeilen, keine Prüfung).
- Nachbarn unverändert grün: `editor_building_controls_verifier` 29/0, `review_editor_version_conflict_verifier` 16/0.
- Vorbestehend rot, vorher und nachher mit denselben FAIL-Zeilen: `editor_e2_bestuecken_verifier` 82/2,
  `task_358_mapeditor_undo_stroke_transactions` 13/4, `bugfix_map_editor_station_floor_structure_undo` 53/11,
  `explicit_hex_ramp_editor_test` 18/1, `gm01_frontier_editor_guard_verifier` 21/3, `editor_wall_gate_verifier` 41/1
  („actual private-profile canary“; im Vorgängertask 42/0, hängt am umgeleiteten Profil).

## ED5: Beleg und Optionen (keine Änderung)
Ablauf im Prüffall (`editor_polisa_bausteine_verifier`, BELEG-Zeilen): Kiste setzen, Laden „Versorgung“ darüber setzen
(angenommen) → Klick auf die Kiste wählt den Laden, Kiste nicht verschiebbar → Pinsel auf freiem Ladenfeld abgelehnt
(„Belegtes Gebäudefeld …“) → Kachelwerte abgelehnt → Löschen auf der Kiste entfernt den Laden, die Kiste bleibt.
Einsatz: Laden sperrt keine Kachel; `gebaeude_innenraum.json` hat keinen Eintrag für die Ladenmodelle, Wegfindung und
Sicht laufen also durch Wände und Theke.

Betroffene Stellen im Editor: `building_layout_authoring.gd::id_at_grid` (zählt begehbare Bausteine), darüber
`map_editor.gd::_building_owns_grid`/`_building_id_at_selected` in Pinsel, Kachelwerten, Auswahl, Verschieben, Löschen,
Drehen, Netzwerkwerkzeugen. Im Einsatz: `scripts/terrain/gebaeude_innenraum.gd` (nur Modelle mit Datensatz),
`TerrainRegistry`-Kachelwerte.

Optionen:
1. **Wie heute (Vertrag):** Laden ist Hülle, Felder gesperrt fürs Bepinseln. Einfach, aber Läden lassen sich nicht einrichten,
   und Löschen auf einem Objekt darin trifft den Laden.
2. **Begehbare Bausteine geben ihre Felder frei:** `id_at_grid` überspringt begehbare Bausteine außer am Anker/Rand;
   Auswahl des Ladens über Rand oder Gebäudeliste. Objekte darin wie auf freiem Boden.
3. **Wie 2, zusätzlich Innenraum-Datensätze** für die fünf Ladenmodelle, damit Wände im Einsatz sperren.
Empfehlung: 3 (2 im Editor, Innenraum-Datensätze als eigener Task), weil ein begehbarer Laden ohne sperrende Wände im
Einsatz keine Spielwirkung hat und das Einrichten sonst unmöglich bleibt.

## ED6: Weitertragen des Auftrags (Entscheidung)
`_load_map` und `_create_new_map` behalten `_mission_scenario` und `_current_scenario_path`, wenn ein Auftrag geladen oder
ungespeichert ist (`map_editor.gd` in `_load_map`/`_create_new_map`: `if _current_scenario_path.is_empty() and not _scenario_dirty`).
Nach „Fortfahren“ hängt der alte Auftrag also an der neuen Karte; der nächste Abgleich räumt Anker der alten Karte ab,
„Auftrag speichern“ schreibt in die alte Datei (aus dem Code gelesen, nicht nachgestellt). Vorschlag: nach bestätigtem Laden/Neu ein Standard-Szenario anlegen und den
Auftragspfad leeren, außer der Auftrag gehört zur neuen Karte (`map_file_path`).

## Risiken / offene Punkte
- ED5 und ED6 (Weitertragen des Auftrags) brauchen eine Entscheidung.
- Der Bereich „Gegnergruppen“ hat keinen Undo-Schritt (vorbestehend).
- ED7 Ankerfolgen: Anker werden beim Verschieben entfernt und neu angelegt; Werte außerhalb des Schemas (z. B. Name einer
  E2-Gruppe) gehen dabei verloren. Nicht nachgestellt.
- Gruppe ohne Taktikprofil (leeres `profile_id`) zeigt weiter „Wache“ und erhält beim Schreiben `guard_hold`.
