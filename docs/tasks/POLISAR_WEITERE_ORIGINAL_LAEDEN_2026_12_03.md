# Polisar · Originale für Versorgung, Dinge und Werkstatt

## Ziel und Umfang

Die drei bestätigten Tripo-Vorlagen für Versorgung, Dinge sowie Lager und Werkstatt als weitere Stationsräume vorbereiten. Sie belegen die vorhandenen Plätze Versorgung, Technik und Fracht. Türen folgen den ursprünglichen Zuläufen von der Lobby. Sichtbare Wände und Einrichtungen bestimmen die Sperrflächen.

Die Kandidaten bauen auf `e64eb2178` mit den bereits eingebauten Waffen- und Rüstungsläden auf. Die Produktkarte bleibt in diesem Zweig auf diesem Stand. Die kombinierte Produktkarte und ihre Versionshistorie entstehen im Integrationszweig.

## Grundlagen und Abnahme

Die Sichtvorlage `originale-quelle-uebersicht.jpg` zeigt Modelle 6–8. Maß, Quelle, Blickwinkel und Einbau folgen dem [Stilguide](../../STILGUIDE.md), dem [Grafikreferenz- und Revisionsvertrag](../dev/graphics_reference_revision_contract.md), dem [Hex-Vertrag](../dev/hex_grid_v1_contract.md) und dem [ersten Ladeneinbau](POLISAR_ORIGINAL_LAEDEN_2026_12_03.md).

- Originaldateien nachweisen und ihre charakteristischen Formen erhalten. Die Werkstatt bleibt ein längliches Modul mit Rampe.
- Alle drei Türen freischneiden, Eingangsbreite und Sperrflächen messen und keine Kartenmarker versetzen.
- Den Kandidaten aus Spielwinkel und von außen prüfen. Der Kartencompiler muss alle begehbaren Flächen weiterhin verbinden.

Die Abnahme betrifft die drei Mesh-Exporte und die zugehörigen Platzierungs-, Kollisions- und Kandidatendaten. Die nachgelagerte Integration berücksichtigt zusätzlich den Gang, die Polisar-Globuslobby und die anderen gleichzeitig bearbeiteten Stationsmodule.

## Einbau und Messwerte

| Platz | Lokale Originaldatei unter `Assets/Trip` | Tür und Zulauf | Oberflächen im GLB | Dreiecke |
|---|---|---|---|---|
| Versorgung | `shop_versorgung/shop_versorgung.fbx` | (−18, 10) von +X | 1 | 18.407 |
| Dinge / Technik | `shop-dinge/shop-dinge.fbx` | (16, −2) von +Z | 93 → 2 | 9.073 |
| Lager und Werkstatt | `Lager&Workshop/Lager&Workshop.fbx` | (18, 10) von −X | 149 → 2 | 26.934 |

- Die drei Öffnungen messen mindestens 4,10 × 2,44272 Welteinheiten (rund 3,52 × 2,10 m). Die Werkstatt behält den langen Baukörper und die Rampe. Versorgung und Werkstatt sind um je 90° zur Lobby gedreht.
- Dinge und Werkstatt behalten ihre jeweilige 2048er Haupttextur bytegleich. Die kleinen Texturen teilen sich je einen 2048er Atlas mit acht Randtexeln. Ein Pixelvergleich gegen die unoptimierten GLBs ergibt für alle tatsächlich verwendeten Kacheln 92/92 beziehungsweise 148/148 ohne Abweichung. Die einheitlichen ursprünglichen Materialwerte bleiben erhalten.
- Der Kandidatenkompilierer meldet 28/0. Alle 3.913 begehbaren Felder der 6.320 vorhandenen Kartenfelder hängen zusammen. Alle fünf offenen Ladenzugänge werden in der jeweiligen Richtung geprüft. 355 Sperrwerte ändern sich in oder unmittelbar neben den drei Räumen. Ein bisher betretbares Feld am benachbarten Rüstungsregal bei X 7/Z −16,60 ist durch die neue Technikseitenwand vom Laufweg getrennt. Bestehende Marker und der Kartenursprung bleiben identisch.
- Die Werkstatt gibt 489 flache Originaldreiecke an das durchgehende Stationsdeck ab. Die große sichtbare Dreieckskante am Boden entfällt. Die originale Flachrampe liegt über der Deckschale. Die drei Sperrzellenlisten sind vor und nach der Anpassung identisch.
- Asset-QA hat UV-Degenerationen und lose Drahtgeometrie bereinigt. Die verbleibenden Winding-Hinweise betreffen ausschließlich Kanten mit mindestens drei angrenzenden Flächen. Es gibt keine beanstandeten koplanaren Flächen mit demselben Eckpunkttripel. In der Versorgung konzentrieren sich die Meldungen auf die originale Boden-/Regalgeometrie. Bei der Werkstatt liegen sie hauptsächlich in rückwärtigen und seitlichen Schränken. Die originalen Ladenauslagen wurden in Blender aus vier Richtungen und nativ im Spielwinkel geprüft.
- Der native D3D12-Viewport bestätigt je eine Mesh-Instanz mit 1, 2 und 2 Oberflächen. Die gemessenen sichtbaren Draw Calls des ganzen Viewports gehen in der Übersichtsaufnahme von 216 auf 219 und in den drei näheren Kamerawinkeln von 124 auf 127, 100 auf 102 sowie 126 auf 130.
- Im isolierten Kampagnenprofil endet der reguläre Landeflug auf Deck 01. Ein realer Crewcharakter passiert die Türzellen (59, −84), (16, −69) und (53, −69) und erreicht jeweils das Innere. 38/0 Prüfungen.

## Reproduktion

1. `build_original_shops.py` mit Blender 5.2.3 im Hintergrund aufrufen. Nach `--` das lokale Verzeichnis `Assets/Trip` und `--extra` übergeben. Die erste Ladengruppe wird dabei übersprungen.
2. Zusätzlich zu den Variablen des [ersten Ladeneinbaus](POLISAR_ORIGINAL_LAEDEN_2026_12_03.md) `SB_POLISA_SHOPS_EXTRA=1` setzen. `author_layout.py`, `build_candidate.py` und anschließend `build_station.py` ausführen. Mit `SB_POLISA_ADOPT_FIELD=1` übernimmt der Compiler die Geometrie in `maps/polisa_station.json`. Ohne diese Variable liegt der Kartenentwurf unter `output/native_glut_maps/polisar_r09_20261114/polisa_station_shops_extra.json`.
3. Godot 4.6.2 mit separatem Testprofil und `--headless --fixed-fps 60 --script res://scripts/tests/polisa_additional_shops_verifier.gd` auf der aktiven Karte starten. Für eine Probe mit einem Kartenentwurf den isolierten Checkout vorbereiten und eine abweichende Kartenrevision über `SB_POLISAR_EXPECT_REVISION` benennen.

## Gemeinsame Karte mit Globuslobby

Die Produktkarte kombiniert die drei Räume mit der begehbaren Tripo-Globuslobby, den vorhandenen Original-Ladentüren, beiden langen Stationsgängen, den kleinen Tripo-Landedecks und den Originalteilen an der Ringachse. Der Compiler bestätigt alle 28 Prüfungen. Die 3.812 begehbaren Felder sind über Decks, Lobby und Stationsflügel verbunden. Alle Marker bleiben an den bisherigen Positionen. Der zuvor veröffentlichte Kartenstand hat einen eigenen Checkpoint-Fingerprint, sodass begonnene Besuche auf ihrer ursprünglichen Karte fortgesetzt werden können.

Der zusammengeführte Stand besteht 38 Prüfungen an den drei neuen Ladentüren und nativ 47 Prüfungen zum Weg und Kauf im Waffen- und Rüstungsladen. Die separaten Kampagnenläufe bestätigen Anwerben am Globus (27/0), Behandlung in der Klinik (50/0, einschließlich fünf historischen Kartenständen) und Upload in der Verwaltung (53/0). Die D3D12-Aufnahme lädt anhand der aktiven Kartenreferenz ausschließlich den vorgesehenen Stationskörper. Laufprotokolle und drei Ansichten liegen unter `E:/sb-verification-20261203/sb_polisar_tripo_quellen_20261203/final-*`.
