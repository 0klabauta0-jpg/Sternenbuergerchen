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

- **Rand** eines begehbaren Bausteins = Felder aus `reserved_grids`, die die Hülle **nicht vollständig** überdeckt
  (Schnittfläche Zelle ∩ Hülle kleiner als die Zellfläche). Das ist der Feldring, durch den die Hüllkante läuft – dort stehen
  Außenwand bzw. Front des Modells. Er wird aus denselben Daten berechnet wie `reserved_grids` (Hülle und echte Zellpolygone),
  es gibt kein neues gespeichertes Feld.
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
- **Editor** (`map_editor.gd`): nur Auswahl (`_selected_grid_position`, `_selected_grids`), Undo-/Redo-Stapel und die
  Gebäudeliste als Anzeige. Die Liste liest `place_presentation.props` bei jeder Auffrischung und speichert nichts.
- Rand und Anker sind abgeleitete Werte (`building_layout_authoring.gd`), kein gespeicherter Zustand.

## Umfang
- `building_layout_authoring.gd`: neu `anchor_grid(map, prop)` und `owns_grid(map, prop, grid)`; `id_at_grid` zählt begehbare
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

## Risiken / offene Punkte
- Ein Objekt auf dem Anker- oder einem Randfeld bleibt wie bisher unter dem Laden gesperrt (Klick wählt den Laden).
- Innenfelder sind für Höhen-, Netzwerk- und Mauerwerkzeuge freier Boden; eine Höhenänderung unter dem Laden verschiebt den
  Boden gegen die feste Ladenhöhe (`elevation` bleibt). Nicht abgefangen.
- Einrichtung wandert beim Verschieben/Drehen des Ladens nicht mit (Nicht-Ziel); ein verschobener Laden kann über alter
  Einrichtung oder ohne sie stehen.
- Nur headless geprüft, kein Bildbeleg der Gebäudeliste; Bedienung per echtem Mausklick nicht geprüft (Prüfer ruft die
  Editorfunktionen und das Signal der Liste).
- Überschneiden sich zwei Gebäude, wählt die Liste über den Anker; liegt dort auch ein näheres Gebäude, gewinnt dieses
  (`select_building_by_id` meldet dann `false`). Nicht nachgestellt.
- Geländeauswahl mit Hexgitter (`_explicit_terrain_selection`) ist nur über den Funktionsaufruf geprüft; die Prüfkarte nutzt
  kein explizites Hexgelände.
