# Polisar: Begehbare Verwaltung und Datenterminal

## Ziel

Vom Landedeck durch den Stationsgang und eine echte Türöffnung zum Datenterminal laufen. Im vorhandenen Verwaltungsmenü kann der ausgewählte Stationsbesuch einen wartenden Chip hochladen, sobald eine einsatzfähige Person seiner Besatzung am Terminal steht.

## Ursache und Umfang

Die bisherige Tripo-Verwaltung ist außerhalb des Kartengitters platziert und hat eine geschlossene Tür. Die Freigabe prüft bislang nur das geparkte Serviceschiff. Der linke Abzweig am Quergang verbindet die Verwaltung mit dem bisherigen Boden. Layout, Modell und Stellfelder verwenden dieselben Maße. SimulationRoot bestätigt die Bodenposition, der vorhandene Kampagnenadapter autorisiert den Upload und die bisherigen Owner führen ihn aus. Krankenstation und Handel gehören nicht zum Ausbau. Alte laufende Polisar-Karten behalten ihren historischen Fingerprint und bisherigen Zugang für den Abschluss des Besuchs.

## Abnahme

- Figuren erreichen den Terminalplatz über Gang und Tür mit einem regulären Bodenbefehl. Seitliche Wände sperren Bewegung und Sicht.
- Upload am Schiff oder aus einer anderen Schiffsbesatzung wird abgewiesen, auch wenn ein gültiger Chip vorhanden ist. Die bestehende Datenträger- und Auftragsprüfung gilt am Terminal.
- Aus dem Verwaltungspanel lässt sich der Weg zum Terminal anweisen. Die Upload-Freigabe verfolgt die tatsächlich bestätigte Bodenposition.
- Ein nativer Kampagnenlauf belegt Landung, ausgeführten Weg und erfolgreichen Upload. Alte Kartenstände werden über den bestehenden Checkpoint-Vertrag geprüft.

Grundlagen: `docs/dev/hex_grid_v1_contract.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/tasks/POLISAR_LANDUNG_2026_12_03.md`. Betroffen sind Polisar-Layout, Blender-/Tripo-Ressourcen, Karte, Stationsdarstellung, taktischer Bodenbefehl und Verwaltungsadapter.

## Modell und Spielfeld

Das westliche Ende des Quergangs führt über einen 6 Kartenebenen-Einheiten breiten Gang zur Verwaltung. Die Tripo-Hülle sitzt mittig bei lokal (−37, −32), mit einer 4,32 × 3,06 Einheiten weiten lichten Türöffnung. Der vorhandene innere Arbeitstisch bleibt stehen, der Pfad führt daran vorbei zum beschrifteten Datenterminal. Der Floor-Offset richtet den Raumboden an der Schwelle aus. Layoutdaten besitzen Deck, Schwellposition, physische Hindernisse und Terminalfeld. Die installierte Blender-Version war 5.1.1.

- Eigene Quellenreferenz `art/editor_polisa_20261201/vorschau_polisa_verwaltung.png`, SHA-256 `94d7f1b0d110225d93a14a7097ef09c529cfa68b94d0ee34ea87e38bac3144ae`.
- Tripo-Ausgangsmodell `Assets/curated/polisa_raeume_20261201/verwaltung.glb`, SHA-256 `e6561624a3d50d3b3547ef372e86108314331be00a9c6417e7698d7a76f30b24`.
- Einsatzexport `Assets/curated/polisa_raeume_20261201/verwaltung_begehbar.glb`, SHA-256 `ebb63c4a5a21c0cc907bd6f2c73f8e2e3fe59af21629c1c2b3c79fa703a43f6a`. Editierbar in `art/polisar_r09_20261114/blender/verwaltung_begehbar.blend`.
- Stationsstruktur einschließlich Gang: `art/polisar_r09_20261114/layout_administration.json` und `art/polisar_r09_20261114/blender/polisar_administration.blend`. Prüfsummen für Layout, Modell und Blender-Szene stehen in `art/polisar_r09_20261114/model_administration_manifest.json`.

Für die Reproduktion `SB_POLISA_FIELD_SCALE=1` und `SB_POLISA_ADMINISTRATION=1` setzen, dann `author_layout.py` und `build_candidate.py` ausführen. `SB_POLISA_ADOPT_FIELD=1` beim Compiler übernimmt die Karte in `maps/polisa_station.json`. `build_station.py` und `build_administration_room.py` im Blender-Hintergrund exportieren die beiden GLBs.

## Prüfung

- Offline sind 3.583 begehbare Felder zusammenhängend. Die sieben Decks, bestehenden Marker, äußeren Docks und Shopzugänge passieren die Layoutprüfungen. Der Blender-Export der Verwaltung besteht die Türstrahlprüfung und Asset-QA mit 59.710 Dreiecken. UV-Nähte und verdeckte, rückseitig aufeinanderliegende Scanflächen wurden übernommen. Der stationseigene Blender-Baukörper verwendet flächige Farbmaterialien ohne UV-Mapping und überlappende Baugruppen. Der Vergleich per Spielkamera prüft die sichtbaren Übergänge.
- Die native Kampagnenprobe mit echten Mausklicks besteht 57 Prüfungen und setzt für den Upload einen vorhandenen Chip in einem frischen Testprofil voraus. Landung, Ausstieg, Weg über 75 tatsächlich bestätigte Hexfelder, Türquerung, Upload und Chipverbrauch laufen über die normalen Owner. Der Versuch auf dem Landedeck wird abgewiesen. Das Terminal schaltet frei, sobald eine Person am Arbeitsplatz ankommt.
- Die Kompatibilitätsprüfung bestätigt die exakten Registry-Fingerprints beider alten Polisar-Karten. Der bisherige Menüzugang bleibt für diese bereits laufenden Besuche erhalten. Für Landedecks, Bodenausstieg, Stationsshuttle und Rekrutierungsmenü bestehen alle vier Prüfprogramme. Die separate V4-Probe besteht 35 Prüfungen mit im Spiel geborgenem Satellitenchip: neue Landung, Terminalweg, Upload, Fußweg zum Schiff, Rückflug und validierter Heimcheckpoint mit abgeschlossenem Auftrag.
