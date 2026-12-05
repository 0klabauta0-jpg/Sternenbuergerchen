# ED5: Begehbare Läden geben im Editor ihre Felder frei (05.12.2026)

Status: **umgesetzt (Editor-Teil)**, nur headless geprüft, auf `task/ed5-laeden-editor-20261205` (Basis `origin/main` `7909656d7`).
Anlass: Befund ED5 aus dem [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html), Beleg und Optionen in
[EDITOR_REVIEW_BEFUNDE_2026_12_04.md](EDITOR_REVIEW_BEFUNDE_2026_12_04.md) (Abschnitt „ED5: Beleg und Optionen“).
Entscheidung des Nutzers: **Option 3**. Dieser Task ist der Editor-Teil (Option 2). Die Innenraum-Datensätze für den Einsatz
(`scripts/terrain/gebaeude_innenraum.gd`, `gebaeude_innenraum.json`) baut ein eigener Task; dieser Task fasst sie nicht an.

## Ziel / Problem
Ein begehbarer Baustein (Katalogfeld `begehbar: true`, heute die fünf Polisa-Läden) sperrt im Karteneditor alle Felder seiner
`reserved_grids`: Ein Klick auf eine Kiste im Laden wählt den Laden, die Kiste lässt sich nicht verschieben, Pinsel und
Kachelwerte auf freien Ladenfeldern werden abgelehnt („Belegtes Gebäudefeld …“), Löschen auf der Kiste entfernt den Laden.
Ein Laden lässt sich so nicht einrichten.

## Ursache
`building_layout_authoring.gd::id_at_grid` meldet jedes Feld aus `reserved_grids` als Gebäudefeld, auch bei begehbaren
Bausteinen. Alle Editorwege fragen darüber (`map_editor.gd::_building_owns_grid`, `_building_id_at_selected`): Pinsel,
Kachelwerte, Auswahl, Verschieben, Löschen/Radierer, Drehen, Maßstab, Netzwerk- und Höhenwerkzeuge.

## Festlegung „Rand“ (aus dem Datenmodell)
Ein Gebäude in `place_presentation.props` besitzt `center`, `rotation_degrees`, `scale` und `reserved_grids`; die Hülle
(`building_layout_authoring.gd::hull`) ist das gedrehte, skalierte Rechteck der Modellgrenzen aus dem Katalog
(`data/frontier_building_visual_catalog.json`, `min`/`max`, vom Verifier gegen die echten Modellgrenzen geprüft).
`reserved_grids` sind alle Felder, deren Zellpolygon die Hülle schneidet (`footprint`).

- **Rand** eines begehbaren Bausteins (endgültig, Nacharbeit) = Felder aus `reserved_grids`, die **nicht vollständig in der um
  die Randdicke nach innen versetzten Hülle** liegen (`Geometry2D.offset_polygon(hull, -dicke)`, Dicke 0,5 Feldabstände oder
  Katalogfeld `rand_dicke`, heute nirgends gesetzt). Jedes Feld, durch das die Hüllkante läuft, ist damit Rand; der Ring ist
  geschlossen und mindestens etwa ein Feld dick. Er wird aus Hülle und echten Zellpolygonen berechnet, kein gespeichertes Feld.
  Die erste Fassung („Hülle deckt das Feld nicht ganz“) war bei Maßstäben, deren Hüllkante knapp innerhalb einer Feldgrenze
  liegt, fast randlos (siehe Nacharbeit).
- **Anker** = das Feld unter `center` (`center` ist beim Setzen/Verschieben die Ebenenmitte des angeklickten Feldes; dasselbe
  Feld wählt der Editor nach jeder Gebäudeaktion).
- **Innenraum** = alle übrigen Felder aus `reserved_grids` (von der Hülle ganz überdeckt, nicht Anker). Sie gehören im Editor
  niemandem und verhalten sich wie freier Boden.
- Grenze der Festlegung: Die Hülle ist das Rechteck der Modellgrenzen, nicht die tatsächliche Wandgeometrie. Ein Laden mit
  zurückgesetzter Wand oder offener Theke hat dort Innenraumfelder, die optisch noch „Wand“ sind. Was im Einsatz sperrt, regeln
  die Innenraum-Datensätze des anderen Tasks, nicht dieser Rand.

## Zustandsbesitz
- **Kartendaten** (`TerrainMapData`): Kacheln (auch Objekte im Laden), `place_presentation.props` (Laden mit Mitte, Drehung,
  Maßstab, `reserved_grids`), Marker. Unverändert Eigentum der Karte; das Format ändert sich nicht.
- **Auftrag** (`MissionScenarioData`): E2-Einträge von Objekten im Laden, unverändert über `editor_bestuecken.gd`.
- **Editor** (`map_editor.gd`): nur Auswahl (`_selected_grid_position`, `_selected_grids`, nach der Nacharbeit auch die
  ausdrückliche Gebäudeauswahl `_selected_building_id`), Undo-/Redo-Stapel und die Gebäudeliste als Anzeige. Die Liste liest `place_presentation.props` bei jeder Auffrischung und speichert nichts.
- Rand und Anker sind abgeleitete Werte (`building_layout_authoring.gd`), kein gespeicherter Zustand.

## Umfang
- `building_layout_authoring.gd`: neu `anchor_grid(map, prop)` und `owns_reserved_grid(map, prop, grid)`; `id_at_grid` zählt begehbare
  Bausteine nur an Anker und Rand. Nicht begehbare Gebäude unverändert (alle `reserved_grids`).
- `map_editor.gd`: Gebäudeliste „Gebäude auf der Karte“ im Eigenschaftsbereich (Auswahlliste); ein Eintrag wählt das Gebäude
  über seinen Anker. Bei gewähltem Gebäude wendet die Hex-Geländeauswahl (Höhe/Rampe auf Auswahl) nichts auf die Innenfelder
  an (die Hervorhebung des ganzen Ladens ist keine Feldauswahl).
- Alle übrigen Wege folgen ohne eigene Änderung, weil sie über `_building_owns_grid`/`_building_id_at_selected` fragen.

## Nicht-Ziele
- Keine Innenraum-Datensätze, keine Änderung an `gebaeude_innenraum.gd/.json` oder an Einsatz-Kachelwerten.
- Einrichtung wandert beim Verschieben, Drehen oder Entfernen des Ladens **nicht** mit; sie bleibt auf ihren Feldern.
- Kein neues Kartenformat, keine Migration (Rand/Anker sind abgeleitet).
- Nicht begehbare Gebäude, Gebäudeplan (`plan`/`apply`), Undo-Format: unverändert.

## Relevante Contracts / Dokumente
- `docs/dev/map_editor_asset_workflow_contract.md` (neuer Abschnitt „Begehbare Läden einrichten“)
- `docs/dev/editor_building_authoring_contract.md` (begehbare Bausteine)
- `docs/tasks/EDITOR_REVIEW_BEFUNDE_2026_12_04.md`, `docs/tasks/EDITOR_UNDO_BAUSTEINE_MARKER_2026_12_04.md` (ED1/ED2)

## Akzeptanzkriterien (über den echten Editorpfad, `editor_polisa_bausteine_verifier`)
1. Laden „Versorgung“ setzen; Anker und mindestens ein Randfeld wählen den Laden, ein Innenfeld nicht.
2. Kiste mit dem Pinsel auf ein Innenfeld: angenommen, Marker angelegt, keine Meldung „Belegtes Gebäudefeld“.
3. Klick auf die Kiste wählt die Kiste (kein Gebäude), sie ist verschiebbar; Verschieben auf ein anderes Innenfeld gelingt,
   Strg+Z stellt sie zurück; Verschieben auf ein Randfeld wird abgelehnt („gehört zu einem Gebäude“).
4. Kiste drehen um 15 Grad ändert die Kachel, nicht den Laden.
5. Kachelwerte (Deckung) auf einem freien Innenfeld werden übernommen; auf einem Randfeld abgelehnt.
6. Löschen auf der Kiste entfernt die Kiste, der Laden bleibt; Strg+Z bringt die Kiste zurück, Strg+Y entfernt sie wieder.
7. Eine vor dem Laden gesetzte Kiste auf einem späteren Innenfeld bleibt wählbar und löschbar.
8. Gebäudeliste nennt den Laden; Auswahl über die Liste wählt ihn (Gebäudeleiste sichtbar), Drehen danach dreht den Laden.
9. Speichern und Laden: Laden, Kiste im Laden und das Verhalten 1/3 bleiben.
10. Regression: nicht begehbare Verwaltung meldet weiter alle Felder als Gebäudefelder; Pinsel darauf abgelehnt.
11. Bestehende Prüfungen (S5, ED1, Nacharbeiten) bleiben grün.

## Betroffene Dateien
- `scripts/editor/building_layout_authoring.gd`
- `scripts/editor/map_editor.gd`
- `scripts/tests/editor_polisa_bausteine_verifier.gd`
- `docs/dev/map_editor_asset_workflow_contract.md`, `docs/dev/editor_building_authoring_contract.md`

## Lokale Prüfung
Erst rot am unveränderten Code (erweiterter `editor_polisa_bausteine_verifier`), dann Änderung, dann grün. Nachbarn vorher und
nachher, je Lauf eigenes Wegwerfprofil (`APPDATA` unter `%TEMP%\sb_ed5_*`). Ergebnisse unter Durchführung.

## Durchführung (05.12.2026)
- `building_layout_authoring.gd`: neu `_cell_polygon`, `anchor_grid`, `owns_reserved_grid`; `id_at_grid` überspringt Felder,
  die ein begehbarer Baustein nicht besitzt. `footprint` nutzt `_cell_polygon` (gleiche Geometrie wie vorher).
- `map_editor.gd`: Gebäudeliste `BuildingList/Picker` (vor der Gebäudeleiste im Eigenschaftsbereich, nur sichtbar, wenn die
  Karte Gebäude hat), `select_building_by_id`, `_refresh_building_list` aus `_refresh_building_controls`;
  `_explicit_terrain_selection` lässt bei gewähltem Gebäude Felder aus, die es nicht besitzt.
- Eine Gebäudeliste gab es vorher nicht (die Optionsbeschreibung setzte sie voraus); sie ist hier neu und minimal.
- Im Prüffall (Laden Versorgung, Hexkarte): Anker 1 Feld, Rand 59 Felder, Innenraum 185 Felder.

Prüfung (`APPDATA` je Lauf unter `%TEMP%\sb_ed5_*`; „vorher“ = Stand `origin/main` bzw. Code vor der Änderung):
- `editor_polisa_bausteine_verifier`: alter Verifier 99/0 → erweiterter Verifier am alten Code 112/20 rot (alle 20 FAIL sind
  ED5-Prüfungen) → nach der Änderung 133/0. Die Prüfung „Geländeauswahl ohne Innenfelder“ kam nach dem Rotlauf dazu und
  ist nur grün gesehen.
- Unverändert grün vorher/nachher: `editor_object_move_verifier` 41/0, `editor_building_controls_verifier` 29/0,
  `editor_building_authoring_verifier` 49/0, `editor_verdrahtung_verifier` 126/0, `review_editor_scenario_switch_verifier`
  90/0, `editor_building_scale_verifier` 27/0, `editor_rotation_fine_verifier` 25/0, `editor_e4_modelle_verifier` 276/0.
- Vorbestehend rot, vorher und nachher mit denselben FAIL-Zeilen: `editor_e2_bestuecken_verifier` 82/2 (Testkartenkopie),
  `editor_wall_gate_verifier` 41/1 („actual private-profile canary“, hängt am umgeleiteten Profil).

## Nacharbeit nach unabhängiger Prüfung (05.12.2026)
Anlass: Prüfung des Zweigs mit Proben (`probe_geo.gd`, `probe_editor.gd`). Jeder Punkt erst am Code nachgestellt, dann roter
Prüfer über den echten Editorpfad, dann Änderung.

1. **Rand fehlte bei bestimmten Maßstäben – bestätigt.** Schwelle `Fläche < 0,999 · Zelle`: Liegt die Hüllkante knapp innerhalb
   einer Feldgrenze, galt der äußerste reservierte Ring als ganz überdeckt. Rot (alte Regel): auf `square8` bei 1,024 nur 5 von
   289 Feldern besessen, Rand offen (von außen 284 Innenfelder erreichbar). **Neu:** Rand = nicht vollständig in der um 0,5
   nach innen versetzten Hülle (`inner_hull`, `owns_reserved_grid`). Geprüft auf Hex und Rechteck bei 0,25/0,5/1,0/1,024/1,265/
   1,506/2,0/2,5 und 0/15/45/90 Grad: Anker besessen, jedes reservierte Feld auf der Hüllkante besessen, Flutung von außen
   erreicht kein Innenfeld, Innenfeldmitten ≥ 0,95 von der Hüllkante. **Kein Innenraum** gibt es nur beim kleinsten Maßstab
   0,25 (Hülle 4,15) auf dem Rechteckraster bei 15 Grad Drehung (alle 29 Felder Anker/Rand); auf Hex bleiben dort mindestens
   6 Innenfelder. Ab Maßstab 0,5 hat jeder Laden Innenraum. Orakel im Prüfer bewusst ohne die Umsetzungsformel (Punkte auf
   der Kante, Flutung, Mittenabstand); auch das Orakel in `editor_polisa_bausteine_verifier` ist entsprechend umgestellt.
2. **Löschen traf den Laden statt des Objekts – bestätigt** (Drehen um 45 Grad: Kisten unter Anker/Rand; Laden auf eine Kiste
   verschoben). **Regel „Objekt vor Laden“:** `id_at_grid` gibt ein Anker-/Randfeld mit Objekt nicht dem begehbaren Baustein.
   Klick wählt das Objekt, es ist verschiebbar; Löschen, Radierer und Entf entfernen erst das Objekt, danach gehört das leere
   Feld wieder dem Laden. Entf entfernt jetzt allgemein das Objekt des gewählten Feldes, wenn kein Gebäude und kein Marker
   gewählt ist (vorher tat Entf auf einem Objekt nichts). Setzen, Verschieben, Drehen und Skalieren melden „N Objekte liegen
   jetzt unter Wand oder Anker.“ (`objects_under_walls`) in Gebäudeleiste und Statuszeile.
3. **Liste wählte nicht jedes Gebäude – bestätigt** (Fracht-Laden auf der Mitte der Verwaltung). **Neu:** ausdrückliche
   Editor-Auswahl `_selected_building_id` mit Auswahlzelle; gilt nur, solange dieselbe Zelle gewählt ist und das Gebäude
   existiert, sonst verfällt sie. Jede Gebäudeaktion wählt das bearbeitete Gebäude ausdrücklich; Undo/Redo stellen die
   Gebäudeauswahl von vorher wieder her (Feld `building_selected_id_before` im Undo-Eintrag, nicht in der Karte). Eine
   unbekannte Kennung meldet „Gebäude … nicht gefunden“.
4. **Höhe im Innenraum – bestätigt.** Entscheidung des Dirigenten umgesetzt: `_apply_tile_patch` lehnt Änderungen an Höhe, Rampe
   und Kante im ganzen Grundriss eines begehbaren Ladens ab (`walkable_footprint_id`, Meldung „Höhe im Laden nicht änderbar …
   Laden zuerst versetzen.“); das trifft Eigenschaftsfeld, Höhenwerkzeug und Hex-Geländeauswahl. Die Höhenvorschau sperrt
   dieselben Felder (`_height_blocked_grid`), die Klippenlinie (`cliff_*`) wird dort abgelehnt. Untergrund, übrige Kachelwerte,
   Objekte und Rohre bleiben frei.
5. **Leistung – bestätigt.** `_building_feedback` erneuert nur noch den Text; die Liste baut sich nur bei geänderten Gebäuden
   neu (Zähler `_building_list_rebuilds`, 20 abgelehnte Pinselstriche: kein Neuaufbau), sonst wird nur der Eintrag markiert.
   `_explicit_terrain_selection` gibt bei gewähltem Gebäude nur das Ankerfeld weiter (eine Prüfung statt einer je Feld).
   Folgepunkt, nicht hier: linearer Durchlauf über alle Gebäude und `reserved_grids` in `id_at_grid` (Prüfer maß rund 8 ms bei
   30 Läden).
6. Doku: Name `owns_reserved_grid` in „Umfang“ berichtigt; Verträge ergänzt.

Prüfung Nacharbeit (Profil je Lauf unter `%TEMP%\sb_ed5_*`):
- Neu `editor_ed5_laeden_nacharbeit_verifier`: am Code vor der Nacharbeit **195/119 rot** (84 Geometrie, 35 Editor); nach der
  Änderung zwei Prüffehler im Prüfer behoben (Kistenfeld am Kartenrand; Kantenpunkte in Feldern, die die Hülle nur in einer
  Ecke berührt und die `footprint` nicht reserviert, zählen jetzt getrennt), dann **370/0**.
- `editor_polisa_bausteine_verifier` mit unabhängigem Orakel: 133/0 vorher (Orakel getauscht, alter Code) und 133/0 nachher.
- Nachbarn nach der Nacharbeit, unverändert gegenüber vorher: `editor_object_move_verifier` 41/0, `editor_verdrahtung_verifier`
  126/0, `editor_building_controls_verifier` 29/0, `editor_building_authoring_verifier` 49/0,
  `review_editor_scenario_switch_verifier` 90/0, `editor_building_scale_verifier` 27/0, `editor_rotation_fine_verifier` 25/0,
  `editor_e4_modelle_verifier` 276/0; vorbestehend rot mit denselben FAIL-Zeilen `editor_e2_bestuecken_verifier` 82/2,
  `editor_wall_gate_verifier` 41/1.
- Die `.uid` des neuen Verifiers ist im Projekt per `.gitignore` ausgeschlossen und nicht eingecheckt.

## Risiken / offene Punkte
- Objekt vor Laden gilt nur für Objekte in `object_type_id`. Strukturen, die über `type_id` liegen (z. B. Mauerkacheln), bleiben
  auf Anker/Rand unter dem Laden; Löschen dort trifft den Laden.
- Automatische Klippenbilder an Nachbarfeldern (`_apply_auto_cliff_visual_tile`) sind nicht eigens gesperrt; sie entstehen nur bei
  Höhenunterschieden, die im Laden nicht mehr gesetzt werden können.
- Entf entfernt jetzt auch auf freiem Boden das Objekt des gewählten Feldes (Bedienerweiterung).
- Einrichtung wandert beim Verschieben/Drehen des Ladens nicht mit (Nicht-Ziel); ein verschobener Laden kann über alter
  Einrichtung oder ohne sie stehen.
- Nur headless geprüft, kein Bildbeleg der Gebäudeliste; Bedienung per echtem Mausklick nicht geprüft (Prüfer ruft die
  Editorfunktionen und das Signal der Liste).
- Überschneidende Gebäude: Die Liste wählt jetzt ausdrücklich über die Kennung (Nacharbeit 3). Ein Klick auf das gemeinsame
  Ankerfeld wählt weiter das Gebäude mit der nächstgelegenen Mitte (bei Gleichstand das zuerst gelistete).
- Undo-Einträge tragen die Gebäudeauswahl (`building_selected_id_before`) nur im Speicher der Historie, nicht in der Karte.
- Geländeauswahl mit Hexgitter (`_explicit_terrain_selection`) ist nur über den Funktionsaufruf geprüft; die Prüfkarte nutzt
  kein explizites Hexgelände.
