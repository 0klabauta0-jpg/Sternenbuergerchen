# Aschental · 1,5-fache Klippen und breitere Felsspalten

## Ziel

Björn hat die 1,5-fache Reliefprobe gewählt und breitere Risse zwischen den Plateaus beauftragt. Die aktive Aschental-Karte übernimmt die sichtbare Höhe aus der Probe. Zwei vorhandene Engstellen werden lokal geöffnet. Der Grafikbeleg zeigt dieselbe Station, Kamera und Beleuchtung. Grundlagen sind der [Stilguide](../../STILGUIDE.md), der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md), der [Hexvertrag](../dev/hex_grid_v1_contract.md) und die [vorherige Referenzlandschaft](ASCHENTAL_REFERENZLANDSCHAFT_2026_12_03.md).

## Umsetzung und Akzeptanz

Renderrelief, Höhenraster, Standflächen und Rampen verwenden dieselbe autorisierte Geländeform. Kartenhöhe und Geländebesitz bleiben getrennt von der Darstellung. Landeflächen, Bauwerksauflagen, Rohrquerung, Deckung und Sicht werden am aktiven Kartenstand geprüft. Das Gameplay-Hex und die Koordinaten von Mission, Pumpstation und Landeplatz sind gesetzt. Die Kartenrevision enthält eine Rückwärtsdatei für den genauen Fingerprint des früheren Aschental. Die vorhandenen weiter zurückliegenden Fingerprints bleiben geprüft. Andere Welten gehören nicht zum Auftrag.

Betroffen sind `art/aschental_reference`, der Kartenautor `scripts/tools/place_aschental_reference.py`, `maps/satellite_crash_site.json` und der bestehende Checkpoint-Lader. Die lokale Abnahme umfasst Vergleichsbilder, die Messung der Risse, die aktiven Wege, eine Landung am Standarddeck und im Feld sowie Speichern/Fortsetzen. Die Quantisierung an hohen Plateaus ist ein eigener Messpunkt.

## Messung und Spielprüfung

Die Autorenwerkzeuge heben das Relief oberhalb 1,00 m der lokalen Quelle um Faktor 1,5 an. Zwei begrenzte seitliche Verschiebungen öffnen am Westplateau den Querschnitt von 5,00 auf 6,25 m und zwischen den Nordplateaus von 8,25 auf 9,00 m. Die Dreiecke, der Außenrand, das Höhenraster, die Bodendekoration und die Auflagen verwenden dieselbe Form. Die revidierten Ressourcen und ihre SHA-256-Werte stehen in [provenance.json](../../art/aschental_reference/provenance.json).

| Messung | Vorher | Aktive Karte |
| --- | ---: | ---: |
| Regionale Höhenstufe | 0,75 WE | 1,00 WE |
| 70.819 begehbare Zentren im Referenzrelief, Median / P95 / Maximum | 0,138 / 0,326 / 0,459 WE | 0,197 / 0,460 / 0,500 WE |
| Begehbare Zentren auf Stufe 16, maximale Abweichung | 0,459 WE | 0,498 WE |
| Rampen im Referenzrelief, Höhenfehler am Übergang, P95 / Maximum | 0,405 / 1,474 WE | 0,548 / 0,952 WE |
| Tatsächliche Deckoberfläche nach Stichprobe | 4,089797 WE | 4,089797 WE |

Der Kartenautor prüft alle 11 Bezugspunkte der Missionsroute aus einer zusammenhängenden Fläche von 99.612 Hexen. 7.050 Rampen erfüllen die mit der Kartenstufe skalierten Steigungs- und Mittelpunktgrenzen. Übersteigt der lokale Höhenunterschied an einem Anschluss die Kartenstufe, wird dort keine Rampe gesetzt. Fest geprüfte Auflagen sind Standarddeck `(25,-22)`, freie Landestelle `(-38,6)`, Vorplatz `(-20,3)`, Tür `(-18,0)` und Werkstatt `(4,-6)`. Die Betriebssicht ohne Waffenreichweite bleibt an den beiden beprobten Risslinien frei. Ihre Endzellen behalten Deckung 0. Die Rohrdeckung und die begehbare unterirdische Rohrquerung sind zusätzlich geprüft.

Die vorherige Reliefrevision behält 0,75 WE, ihre Ressourcen und ihren exakten Registry-Fingerprint. Die Kartenprüfer vergleichen außerdem die Fassungen vor dem Referenzrelief, vor den festen Requisiten, vor dem Standarddeck und vor der ursprünglichen Feldskalierung. Die Kampagnenprüfung fährt mit echten Passagieren nach Aschental, prüft die Landung und den Weg in die Werkstatt und lädt den neuen aktiven Checkpoint mit Fortsetzen. Der verifizierte ältere aktive Ein-Schiff-Spielstand wurde in einem eigenen Wegwerfprofil geladen und gelangte bis zur vollständigen Landung. Im Headless-Renderer treten Warnungen zu Vorschau-Skeletten auf. Die native Aufnahme zeigt die Szene mit Shadern und Figuren.

## Reproduktion

1. Die unveränderte Karte von `f508c37d4` als Quelldatei bereitstellen.
2. In einem nativen Godot-4.6.2-Fenster `--script res://art/aschental_reference/revise_cliffs.gd -- --out=DIR` ausführen und die vier Ausgaben in `art/aschental_reference` übernehmen.
3. `python scripts/tools/place_aschental_cliffs.py DATEI` generiert die aktive Karte und ihren Rückwärtsdelta. Mit `--output` und `--history` lassen sich beide in einen Vergleichsordner schreiben.
4. `field_fixtures_verifier.gd` und `field_standard_pads_verifier.gd` jeweils mit `-- res://maps/satellite_crash_site.json` ausführen. `aschental_pumpstation_verifier.gd` prüft die Station. `aschental_pumpstation_campaign_verifier.gd` verwendet standardmäßig das Deck und mit `-- --free-field` die freie Landestelle. Kampagnenläufe verwenden getrennte temporäre Profile.
