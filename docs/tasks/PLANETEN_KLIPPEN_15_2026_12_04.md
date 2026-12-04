# Klippenhöhe der aktiven Planetenkarten

Die auf Aschental freigegebene Höhe 1,5 wird auf GM01, GM02/Relaisgrat, Kestrel und Windbruch übertragen. Die Auswahl folgt der produktiven Kartenliste. Maßgeblich sind [Geländehöhen](../dev/terrain_height_hill_rules.md), [Terrain-Wahrheit](../dev/terrain_truth_visual_audit_contract.md), [GM01](../dev/gm01_frontier_map_contract.md) und die [Aschental-Referenz](ASCHENTAL_KLIPPEN_15_2026_12_04.md).

Die GM01-Mesas gehören ihrem vorhandenen Mesh-Generator. Bei den regionalen Karten erzeugt die Hexlandschaft die Höhenkanten. Die Projektion bleibt am jeweiligen Owner, und die vorhandenen Hexhöhen, Rampenrichtungen, Begehbarkeit, Deckungswerte, LOS-Markierungen und Checkpoint-Fingerprints entscheiden weiter über das Spiel. Auf erhöhten Zellen müssen Standpunkte und absolute Höhen von Aufbauten am Gelände bleiben. Polisa, Aschental, Basisräume sowie explizite Archiv- und Testkarten gehören nicht zur Revision.

Abnahme in Godot 4.6.2 über die produktive Kartenliste und die vorhandenen Verifier für GM01-Mesakappen, beide Landedecks, Relaisgrat, Windbruch sowie feste Kartenobjekte und ältere Checkpoints. Der Nachweis erfasst die Bauwerksauflagen und die Höhe des Geländeprofils jeweils getrennt.
