# S6: Wegpunkt 2 der Streife `wreck_looter_route` ist zu Fuss erreichbar (2026-12-05)

Folgepunkt aus [ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md](ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md) (Risiken, Wegpunkt 2).

## Ziel / Problem
Die Streife der Plünderer in `wreck_crater_salvage` lief nach der Ortsverschiebung (`tools/orte_verschieben_a4.py`) nicht ihre Runde: Wegpunkt 2 lag auf (-73,-7) und war vom vorherigen Wegpunkt aus zu Fuss nicht erreichbar. Der bisherige Prüfschritt (Zelle begehbar, nicht sichtsperrend) bemerkte das nicht.

## Ursache
Kartendaten. Die Route wurde mit der Absturzstelle gedreht und schneidet jetzt einen Hang: Wegpunkt 0 und 1 liegen auf Höhenstufe 10, Wegpunkt 3 bis 5 auf Stufe 5 und 4. Wegpunkt 2 sass auf Stufe 8 mitten in der Klippenkante; die Hex-Fusswege (`TerrainRegistry.get_legal_hex_neighbors`, Höhenübergänge) erlauben von dort weder den Weg hinein noch hinaus.

## Zustandsbesitz
Unverändert: Die Karte (`maps/satellite_crash_site.json`, `patrol_paths`) besitzt den Streifenweg, die `TerrainRegistry` besitzt die Begehbarkeit. Kein Spielcode, keine Laufzeitkopie.

## Umfang
Wegpunkt 2 auf das nächste Feld, das von Wegpunkt 1 und zu Wegpunkt 3 zu Fuss erreichbar, begehbar und nicht sichtsperrend ist: (-73,-7) auf (-71,-9) (zwei Felder, Höhenstufe 10 wie Wegpunkt 0 und 1). Weltkoordinate aus dem Zellabstand der Nachbarpunkte berechnet, sie fällt zurück auf Zelle (-71,-9). Nur dieses Koordinatenpaar in der Kartendatei geändert, Rest bytegleich.

## Nicht-Ziele
Kein Spielcode, keine Änderung der anderen Wegpunkte, kein neuer Hangweg.

## Akzeptanz
- Von jedem Wegpunkt führt eine echte Wegsuche (`TerrainPathfinder.find_path` über die `TerrainRegistry` der Karte) zum nächsten.
- Alle Wegpunkte bleiben begehbar und nicht sichtsperrend.

## Betroffene Dateien
- `maps/satellite_crash_site.json` (ein Koordinatenpaar)
- `scripts/tests/wreck_crater_salvage_verifier.gd` (Fall 10 erweitert)

## Lokale Prüfung
`wreck_crater_salvage_verifier`: vorher 41/1 (unerreichbar: (-68,-12)->(-73,-7) und (-73,-7)->(-76,-4)), nachher 42/0. Nachbar `satellite_massif_verifier` siehe Bericht.

## Risiken / offene Punkte
- Die Hochebene (Stufe 10) und das Tiefland (Stufe 4/5) sind nur über einen Umweg verbunden: von Wegpunkt 1 zu Wegpunkt 3 sind es 54 Schritte statt etwa 6. Die Streife läuft diesen Umweg; die Etappe 2 zu 3 ist jetzt etwa 55 Schritte lang. Wer eine kurze Runde will, muss die Route ganz auf eine Höhenstufe legen (eigener Task).
- Nur headless geprüft, die Streife nicht live beobachtet.
