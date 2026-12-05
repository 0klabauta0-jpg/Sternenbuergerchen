# S3a: Drei veraltete Prüfer auf den aktuellen Stand bringen (2026-12-05)

Teil von [BLOCK1_SPIELBARKEIT_2026_12_05.md](BLOCK1_SPIELBARKEIT_2026_12_05.md). Regel: Eine Erwartung wird nur angepasst, wenn am aktuellen Code und an der Historie bestätigt ist, dass das neue Verhalten gewollt ist. Echte Fehler werden gemeldet, nicht im Code behoben.

## Ziel / Problem
Drei Prüfer sind rot, obwohl der Code richtig ist: `outpost_blocking_verifier` (107/23), `gebaeude_dach_verifier` (17/2), `orbit_om_map_verifier` (80/2).

## Ursache je Prüfer
- `outpost_blocking_verifier`: Der Prüfer las Scale 0,2908, Drehung und Versatz aus dem Grundeintrag (`data/visual/outpost_structure_models.json`). Die Karten überschreiben das über `place_presentation.outpost_field_sites` (Scale 1,1632, Muellers Farm Drehung 90, Shady Lab Drehung 0, neue Offsets; Zusammenführung in `outpost_structure_models.gd` `entries_for_map`), seit `38e88feff` (Nebenorte versetzen, Spielmaß). Dort sperren auch die Aufzüge (`*_lift`) und auf GM02 die Relaisstation per `blocks_movement`.
- `gebaeude_dach_verifier` (a): `gebaeude_dach.gd` bekommt zusätzlich je Dachzone der Pumpstation (`props[].roof_zones`, vier auf `satellite_crash_site`) einen Knoten (`_register_prop_roofs`, seit `f2247ff67`, Originaldächer). 2 Gebäude + 4 Zonen = 6. (b) Heimathafen-Pod: `elevation` 3,398449 gegenüber Feldstufe 3,0. Die Karte hat `aschental_reference` (Referenzlandschaft); im 3D-Blick stehen Dinge dort auf der Referenzhöhe, nicht auf Stufe x Schritt (`_tile_ground_top_y` in `terrain_map_3d_view.gd`). Das Pad auf derselben Karte steht ebenso auf 4,0898, der Pod liegt auf einem Hang (Stufen 2 bis 4 im Umkreis). Der Wert stammt aus `4ed2b92ce` (Referenzlandschaft nach Aschental), also gewollt.
- `orbit_om_map_verifier`: Seit `70c4a2287` (Schiffsband) sitzt das Gruppenpanel in der Spalte `ShipServices` (`_details_tools`), nicht mehr direkt in `_details_information` (`star_map_screen.gd` `_place_wing_panel`, `_add_detail_column`).

## Zustandsbesitz
Unverändert. Nur Prüfer ändern sich, kein Spielcode, keine Karte, keine Daten.

## Umfang
- `outpost_blocking_verifier`: wirksamen Eintrag über `MODELS.entries_for_map` lesen. Erwartete Hülle = Katalogmaß x (wirksame Scale / Scale des Grundeintrags), Achsen getauscht bei 90 Grad Drehunterschied. Gebäudemitte mit wirksamem Offset. Alle Sperrhüllen der Karte (Aufzug, Relaisstation) zählen als gesperrt bei „außerhalb ändert sich kein Feld" und bei den Weg-Start/Ziel-/Betretenprüfungen.
- `gebaeude_dach_verifier`: erwartete Knotenzahl = Gebäude + Dachzonen. Innenboden: auf Karten mit `aschental_reference` Toleranz eine halbe Stufe statt 0,02.
- `orbit_om_map_verifier`: Panel-Elternteil `_details_tools` statt `_details_information`.

## Nicht-Ziele
Kein Eingriff in Spielcode, Karten, Katalog. `data/frontier_building_visual_catalog.json` zeigt noch das alte Maß (6,98 statt 27,9 Einheiten): nur gemeldet.

## Akzeptanz
- `orbit_om_map_verifier`: 80/0 (vorher 80/2). `gebaeude_dach_verifier`: 19/0 (vorher 17/2).
- `outpost_blocking_verifier`: 106/12 (vorher 107/23), Hüllen-, Mitte-, Außenfeld-Prüfungen und Muellers Farm grün. Die restlichen 12 sind unten als offener Punkt, nicht angepasst.

## Betroffene Dateien
- `scripts/tests/outpost_blocking_verifier.gd`
- `scripts/tests/gebaeude_dach_verifier.gd`
- `scripts/tests/orbit_om_map_verifier.gd`

## Lokale Prüfung
Je Prüfer headless mit Wegwerfprofil (siehe Akzeptanz).

## Risiken / offene Punkte
- Offen (`outpost_blocking_verifier`, 12 Fehler, Shady Lab und Templanon): Die Querungs- und Erreichbarkeitsprüfungen scheitern, weil mit Sperre das Ziel nicht mehr erreichbar ist, mit Kontrolle ohne Sperre aber schon (Templanon Ost-West: Startgebiet 40 statt 1780 Felder; Shady Lab: 63 Felder außerhalb der Hüllen, nicht mehr erreichbar, u. a. um (65..84, 57..65) und Reihen bei y=94/106). Ursache nicht geklärt: neue Karten-/Landschaftslage der versetzten Nebenorte oder echte abgeschnittene Taschen. Braucht eine Kartensichtung, danach neue Querungspunkte oder Kartenkorrektur; deshalb nicht angepasst.
- Pod-Boden (b): Toleranz ist weicher als vorher. Ob der Boden exakt auf der Referenzhöhe liegt, weiß nur der 3D-Blick; ein Blick-Beleg (Figur im Pod, Stiefelkontakt) steht aus.
- Der Gebäudekatalog (`frontier_building_visual_catalog.json`) passt nicht zum Spielmaß; der Prüfer rechnet das mit dem Scale-Verhältnis aus.
