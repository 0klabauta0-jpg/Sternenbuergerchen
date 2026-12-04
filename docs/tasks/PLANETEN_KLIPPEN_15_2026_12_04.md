# Klippenhöhe der aktiven Planetenkarten

Die auf Aschental freigegebene Höhe 1,5 wird auf GM01, GM02/Relaisgrat, Kestrel und Windbruch übertragen. Die Auswahl folgt der produktiven Kartenliste. Maßgeblich sind [Geländehöhen](../dev/terrain_height_hill_rules.md), [Terrain-Wahrheit](../dev/terrain_truth_visual_audit_contract.md), [GM01](../dev/gm01_frontier_map_contract.md) und die [Aschental-Referenz](ASCHENTAL_KLIPPEN_15_2026_12_04.md).

Die GM01-Mesas gehören ihrem vorhandenen Mesh-Generator. Bei den regionalen Karten erzeugt die Hexlandschaft die Höhenkanten. Die Projektion bleibt am jeweiligen Owner, und die vorhandenen Hexhöhen, Rampenrichtungen, Begehbarkeit, Deckungswerte, LOS-Markierungen und Checkpoint-Fingerprints entscheiden weiter über das Spiel. Auf erhöhten Zellen müssen Standpunkte und absolute Höhen von Aufbauten am Gelände bleiben. Polisa, Aschental, Basisräume sowie explizite Archiv- und Testkarten gehören nicht zur Revision.

Abnahme in Godot 4.6.2 über die produktive Kartenliste und die vorhandenen Verifier für GM01-Mesakappen, beide Landedecks, Relaisgrat, Windbruch sowie feste Kartenobjekte und ältere Checkpoints. Der Nachweis erfasst die Bauwerksauflagen und die Höhe des Geländeprofils jeweils getrennt.

## Regionaler Kartenstand

| Karte | Höchste begehbare Stufe vor / nach der Revision | Begehbare Zentren ohne Abweichung zur Sollhöhe | Requisiten mit angepasster Auflage |
| --- | ---: | ---: | ---: |
| GM02 / Relaisgrat | 4,50 / 6,75 WE | 14.606 | 28 |
| Kestrel | 6,00 / 9,00 WE | 128.529 | 1 |
| Windbruch | 4,50 / 6,75 WE | 126.176 | 78 |

Die physische Stufe beträgt 1,125 WE. Kartenlogik und Fingerprints sind im Vorher/Nachher-Lauf identisch. 11 feste Decks bleiben auf Stufe 0. Containerstapel behalten ihre Abstände, da beide Stützen um dieselbe Geländedifferenz angehoben werden. Die verwendeten Modellskalen sind gleich. Das Autorenskript `python scripts/tools/place_planet_cliffs.py QUELLORDNER ZIELORDNER` reproduziert die Revision aus den drei Originalkarten von `02ff2e908`.

Die Regio-Prüfung umfasst 79 Deck- und Landeprüfungen, 44 Festobjekt- und Historienprüfungen sowie die Standorte. Die Missionsverifier prüfen die Wege und die vorhandenen Rampen mit dem regulären Terrainvertrag. Der alte GM01-Sammelprüfer verfehlt bereits auf `02ff2e908` die Buccaneer-Landung auf einer Mesakappe. Die regulären GM01-Landedecks sind ein eigener Test.
