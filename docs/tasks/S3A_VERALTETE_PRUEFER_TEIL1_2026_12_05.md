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

## S4b Diagnose (2026-12-05, nur gelesen und gemessen, nichts geändert)
Messung: Wegwerf-Probe auf dem Einsatzlader des Prüfers; Zusammenhangskomponenten über `get_legal_hex_neighbors`, Kontrolle (Kartenfelder) gegen Registry (mit Sperre); alle Marken und Streifenwege-Punkte beider Karten. Alle Szenario-Marken (`data/mission_scenarios/*.json`) sind Kartenmarken, also mitgeprüft; `place_presentation` hat keine eigenen Dienst-/Händlerpunkte außer Pads, Aufzug und Pad sind erreichbar.
**Ergebnis: alle 12 Fehler sind veraltete Prüfpunkte bzw. Folge natürlicher Kartenlage; kein Spielpunkt (Spawn, Landefeld, Ziel, Streife, Aufzug, Pad) liegt in einer abgeschnittenen Tasche** (jeder Punkt: begehbar, nicht in Hülle, Komponente >= 11000 Felder auf beiden Karten).
- **Templanon (`windbruch_outpost`), 7 Fehler: veraltet.** Die Kreuzungspunkte des Prüfers (Ost-West (-20,110) und (4,110), Nord-Süd-Ziel (-16,126)) liegen auf einem Plateau von 1780 Feldern (-78..20, 93..161), das schon in der Kontrolle ohne Sperre nicht an die Hauptfläche (98976) angeschlossen ist. Das Gebäude (Felder -24..8 x 97..123) teilt dieses Plateau mit Sperre in Taschen von 40/439/703 Feldern (daher „40 statt 1780"). Nord-Süd: Start (0,94) liegt in der Hauptfläche, Ziel auf dem Plateau, der Kontrollweg (93 Felder) führt gar nicht mehr durch das Gebäude (0 Felder darin), also kein Umweg. Plateau ist nur über den Aufzug gedacht (nicht in der Wegesuche modelliert); ob die Aufzug-Oberstation in der Tasche vor dem Gebäude landet, ist offen und im Spiel zu sichten.
- **Shady Lab (GM02), 4 Fehler + 63 Felder: veraltet bzw. harmlos echt.** Ost-West: Ziel (98,42) liegt in der Hülle des Aufzugs `shady_lab_lift` (Felder 96..104 x 38..46), den der Prüfer als Zielseite wählt. Nord-Süd: Ziel (76,58) liegt in einer 54-Felder-Tasche (65..84 x 57..65) unmittelbar nördlich der Hülle der Relaisstation `relay_ridge` (Felder 65..83 x 59..71). Diese Sperre trennt dort einen Randstreifen ab (54 Felder + etwa 9 Einzelfelder = die 63 verlorenen). Es liegt kein Spielpunkt darin; der Streifen ist reine Geländefläche am Grat.
- **Vorschlag (Prüfer, keine Kartenänderung nötig):** Querungspunkte nur aus der Hauptkomponente der Kontrolle wählen und außerhalb aller Hüllen (Lift- und Relaishülle ausnehmen), Plateaus/Taschen überspringen; Erreichbarkeitsprüfung („kein Feld geht verloren") auf Felder der Hauptkomponente ohne Hüllennachbarn von Taschen < 100 Feldern beschränken oder auf Spielpunkte umstellen (die sind alle grün). Optional später prüfen: Relaisstation-Hülle auf GM02 etwas schmaler, falls der Streifen nördlich davon begehbar bleiben soll (Designentscheidung, kein Fehler).
- Nebenbefund Templanon: Hauptfläche nachher 100350 statt 98976 Felder (mehr erreichbar mit Sperre), vermutlich durch begehbaren Innenraum (`gebaeude_innenraum.gd`); nicht weiter verfolgt.

## Nacharbeit (2026-12-05, `outpost_blocking_verifier`)
Ergebnis: 106/12 vorher, jetzt 130 bestanden / 0 Fehler, Exit 0. Nur der Prüfer geändert, keine Karte, kein Spielcode.
- Querungspunkte kommen aus der Menge der Felder, die in Kontrolle und mit Sperre vom Start (`spawn_alpha`) erreichbar sind, und liegen außerhalb aller Hüllen (Aufzug, Relaisstation). Seitlich versetzte Paare werden probiert, bis der Kontrollweg durch die Hülle geht und der Weg mit Sperre das Ziel erreicht.
- Templanon: Das Gebäude liegt auf dem 1780-Felder-Plateau und der Kontrollweg führt schon ohne Sperre um die Hülle herum. Dann gilt ein Ersatzpaar aus der Plateau-Komponente; geprüft wird nur noch, dass der Weg mit Sperre ankommt, keine Hüllenfelder betritt und nicht kürzer als die Kontrolle ist (die Prüfpunkte „mitten durch" und „Umweg" entfallen dort, im Log als INFO vermerkt).
- „Kein Feld geht verloren" ist ersetzt durch: kein Spielpunkt (Marke, Streifenweg, Aufzug, Pad) liegt in einer abgeschnittenen Tasche. Kleine Taschen ohne Spielpunkt sind erlaubt (Zahl steht als INFO im Log); ein Spielpunkt darin ergibt FAIL.
- Offen: Ob die Aufzug-Oberstation auf Templanon im Plateau-Teil vor dem Gebäude landet, bleibt eine Sichtung im Spiel. Der Negativfall (Spielpunkt in Tasche → FAIL) ist nicht mit einer präparierten Karte durchgespielt, nur im Code so angelegt.
