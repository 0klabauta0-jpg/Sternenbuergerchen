# Polisar aus den Tripo-Originalen

## Ziel

Pad, Globuslobby, lange Gänge und Läden aus den vom Nutzer gezeigten Modellen in der aktiven Stationskarte wiedererkennen. Die ursprüngliche Stationsgrafik verwendet noch prozedural erzeugte Blender-Baukörper. Der Ring und die begehbaren Service-Räume sind bereits eigene Tripo-Ableitungen.

## Umfang und Zuständigkeit

Die Tripo-Quellen werden vom unveränderten Original aus als spielmaßstäbliche, editierbare Varianten eingebaut. Kartenfelder, Kollision, Stationszugänge und Servicepunkte kommen aus den vorhandenen Layouts und Steuerungen. Für jedes neue Modul werden Boden, Öffnungen und Blocker gegen die Bewegungsfläche geprüft. Historische Spielstände verweisen weiterhin auf ihren jeweiligen Stationsstand. Pilot- und Schiffszustand gehören zur vorhandenen Kampagnenlogik.

## Abnahme und Prüfung

- Sichtvergleich derselben Originalform und des tatsächlich geladenen Modells im nativen Spielwinkel. Original, bearbeitete Variante und aktive Ressource sind identifizierbar.
- Körperhöhe 1,80 m bei 1,1632 Welteinheiten/m. Türen und Durchgänge in verständlicher Breite mit freier Passage. Bodenzellen und Wandflächen decken die sichtbare Geometrie ab.
- Reguläre Landung und Weg durch die eingebauten Abschnitte. Aktive und historische Verwaltung, Krankenstation, Landedecks und Shops bleiben erreichbar.
- Zuerst beide bestehenden langen Servicegänge. Lobby und Läden folgen mit aus den Originalen abgeleiteten Tür- und Einrichtungsmaßen. Dabei sind mehrere Quelldurchgänge geschlossen und Möbel fest mit den Wänden verbunden. Ihre Spielgeometrie muss explizit geprüft werden.

Grundlagen sind `STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/hex_grid_v1_contract.md`, der Verwaltungs- und Krankenstationstask, `scripts/terrain/polisa_station_visual.gd` und die Stationsdaten unter `art/polisar_r09_20261114/`. Die konkreten Blender- und Godot-Exporte und die Prüfnachweise werden beim Abschluss jedes Einbaus ergänzt.

## Servicegänge

Die unbearbeitete GLB-Datei `art/polisar_r09_20261114/source/gang_fenster_red.glb` (SHA-256 `96de4d104a516d65d27ed68842ab88b14629275434aeb02e75b14e49b80f1845`) stammt aus `Assets/Trip/Ganggerade`. Der Blender-Export `gang_begehbar.glb` (SHA-256 `f1e22956f133c28af50160117c6c3d7aada1a9c2c2015d9ab856fd69adf38351`) erhält Material, Fenster, Boden und Rahmen des Originals. Die Durchfahrt zwischen den Modulen wird über 35 horizontale Prüfstrahlen im Gehbereich kontrolliert. Der verglaste Wandkörper beginnt am gesperrten Rand der bisherigen Kartengänge. Die Originaldaten und die editierbare `blender/gang_begehbar.blend` sind im Projekt erhalten.

`build_tripo_corridor.py` erzeugt den bearbeiteten Gang. `build_station.py` bezieht in der Klinikfassung die beiden alten Gangwandpaare aus der erzeugten Modellgruppe heraus. Die Layouts definieren die vorhandenen Bodenzellen und Wände. Vier Segmente pro Dienstgang folgen den beiden vorhandenen Rechtecken der Klinikfassung. Frühere Stationsszenen benutzen ihre bisherigen Wände und Geometrien. Die Gangrahmen sind statische Durchgänge.

Blender-Assetprüfung bestanden, 4.510 Dreiecke pro Segment. Doppelte UV-Nahtpunkte und das Unterdeck unter der Gehebene sind Bestandteil der bearbeiteten Quelle. In der nativen Godot-D3D12-Szenenaufnahme bleiben die Zugänge sichtbar offen. Beide Korridore wurden aus derselben Kameraposition und mit demselben Licht wie zuvor aufgenommen. Die Karten- und Layoutdateien sind bytegleich.
