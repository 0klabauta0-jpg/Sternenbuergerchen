# Aschental · Freistehende Plateaus und begehbare Klippenübergänge

## Ziel und Ursache

Die aktuelle Aschental-Revision hebt den Grundkörper vieler Klippen nur vertikal an. Die ausgewählten dunklen, freistehenden Plateaufelsen sollen gegenüber der ursprünglichen Quelle in X, Y und Z je dreimal so groß sein. Geeignete helle Klippenhügel erhalten lesbare Einschnitte und echte, beidseitig begehbare Hexrampen mit Zwischenstufen.

## Umfang und Zuständigkeit

Aschental lädt die Kartenrevision aus `maps/satellite_crash_site.json`. Der Geländebau leitet sichtbare Formen und Hexdaten aus derselben revidierten Höhenquelle ab. `TerrainRegistry`, Navigation und Sicht lesen weiterhin die Kartendaten. Landeflächen, Gebäude, Ziele, Spawns und Wege des Satellitenauftrags sind Bezugspunkte. Die historischen Aschental-Kartenversionen behalten ihre Raster- und Szenendaten. Andere Orte verwenden ihre bestehenden Geländequellen.

Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikrevisionsvertrag](../dev/graphics_reference_revision_contract.md), [Terrain-Wahrheit](../dev/terrain_truth_visual_audit_contract.md), [Hex-Grid-Vertrag](../dev/hex_grid_v1_contract.md) und [bisherige 1,5-fache Aschental-Fassung](ASCHENTAL_KLIPPEN_15_2026_12_04.md). Ausgangsstand `2c93df4fc`.

## Akzeptanz und Nachweis

Die neuen Felsmaße müssen in drei Achsen am importierten Ergebnis nachgewiesen sein. Die physischen Rampenenden stimmen mit Raster, Wegkanten und sichtbarer Oberfläche überein. Alle bestehenden Anker und Landeflächen werden verglichen. Alte aktive Saves stellen das bisherige Kartenregister mit exaktem Fingerprint wieder her. Technische Abnahme erfolgt in Godot 4.6.2 headless mit isoliertem Profil.

## Kartenstand

Die zwei isolierten Originalkonturen beginnen bei 1,50 m über dem Labornullpunkt. Der westliche Felssockel wächst von rund 6,75 × 0,94 × 3,75 m auf 20,25 × 2,83 × 11,25 m, der südliche von 10,75 × 0,93 × 8,75 m auf 32,25 × 2,78 × 26,25 m (X/Y/Z oberhalb des Sockels). Der westliche Pivot rückt beim Skalieren um 3,75 m vom Wrack nach Westen. Der Geländeboden überdeckt die auslaufenden Felskonturen an ihren Kontaktstellen.

- Westlicher Einschnitt von Hex `(-71, 0)` bis `(-63, 0)` mit zwei Rampen und ebenen Absätzen von Stufe 8 bis Stufe 10.
- Östlicher Einschnitt von Hex `(45, -17)` bis `(45, -29)` mit vier Rampen und ebenen Absätzen von Stufe 4 bis Stufe 8.
- 1.394 Rasterzellen ändern sich. 1.180 zuvor freie Hexe werden in den neuen massiven Felskörpern gesperrt. Alle bisherigen Routenprüfpunkte bleiben vom Pad erreichbar. Das Kartenregister ändert ausschließlich Geländezellen, die Karte referenziert die neue Reliefszene und den neuen Höhenraster. Die bestehenden Anker, Ziele, Gebäude, Props, Wege und Landedaten entsprechen der Ausgangsdatei.
- Der vorherige Fingerprint `ec7d1ba312fdf8148b9dced2e34ffa717b246c3a461f59bec77014e2deceb72c` baut die komplette frühere Karte aus dem archivierten Delta wieder auf. Ältere Revisionen werden über ihre bestehende Kette aufgelöst.

## Bake und Prüfung

Aus dem Projektstamm `python scripts/tools/place_aschental_plateaus.py PFAD_ZUR_UNVERÄNDERTEN_AUSGANGSKARTE` mit NumPy und SciPy ausführen. Anschließend `godot --headless --path . --script res://art/aschental_reference/bake_plateaus.gd` ausführen. Der Bake übernimmt die drei Produktionsmeshes mit den zugehörigen Materialien und verformt sie an den ausgewählten Konturen. Horizont und Aschental-Details sind Ressourcen der bestehenden 1,5-Fassung.

- `terrain_plateaus_3.scn` SHA-256 `70360f1a191a8118fdc4673459027c9ee27dd0dff1015d66e248bea154a096ff`
- `heightmap_plateaus_3.f32` SHA-256 `76fb62213dc8f5fa57678c7d75fdc548fb2218e658b779deb9c39df3518c9dfe`
- Godot 4.6.2 headless. 22 Vertikalstrahlen auf die reimportierten Dreiecke beider Laufwege lagen maximal 0,050 WE vom neuen Höhenraster entfernt. Der Fixture-Verifier prüft zusätzlich echten A*-Auf- und Abstieg auf beiden Wegen sowie bestehende und ältere Fingerprints (50/0). Je ein zusätzlicher Strahl traf beide Plateaukörper bei 8,73 und 8,68 WE. Das Raster wies dort die neuen Bewegungs- und Sichtblocker nach.
- Das Standardlandedeck mit Cutlass und Buccaneer sowie der bisherige Deckfingerprint bestanden 13/0. Der Pumpstation-Verifier bestand sämtliche Proben inklusive Figurenbewegung durch Gebäude und über die eingegrabene Leitung.
- Profile und Lage der Einschnitte aus dem Produktionshöhenraster sind in `E:/sb-verification-20261204/aschental-felsen-rampen/Aschental-Gelaende-und-Hexrampen.png` dokumentiert. Die Prüfung umfasst die Geländedreiecke und Navigation. Die Abnahme des gerenderten Spiels erfolgt separat.
