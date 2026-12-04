# Ruckler nach GO und Ladezeit der Basis

Der normale GM01-Spielweg über Landung und GO zeigt CPU-Spitzen in der Hexgitterprojektion und wiederholter Gefechtsarbeit. Beim Kampagnenstart lädt das Briefing dieselbe Karte doppelt. Das Fortsetzen prüft den Checkpoint mit einer temporären Basis und lädt hierfür überschneidende Kartendaten mehrfach. Die [Ausgangsmessung](FRONTIER_DAECHER_MENUE_PERFORMANCE_2026_12_03.md) dokumentiert den normalen Einstieg und die Renderer-Messwerte.

## Umfang und Abnahme

- Gitterdarstellung aus begrenzten Änderungen aktualisieren. Sichtgrenzen, Höhen, Rampen und Editor bleiben prüfbar.
- Identische Gefechtsberechnungen wiederverwenden. Sicht, Gegnerentscheidungen, Taktfolge und Spielregeln bleiben beim bestehenden Owner.
- Überschneidende Kartendaten im Briefing und Basisaufbau wiederverwenden. Die bestehende Checkpoint-Prüfung und Save/Load bleiben wirksam.
- Normalen GM01-Ablauf und Kampagnenstart mit „Neu“ und „Fortsetzen“ vom Baseline-Commit und vom Fix unter gleichen Bedingungen messen. Bestehende zielgerichtete Verifier ergänzen den nativen Spieltest.
- Betroffene Pfade und Messwerte werden mit dem verifizierten Stand ergänzt.

Grundlagen sind der [Hexvertrag](../dev/hex_grid_v1_contract.md), der [GM01-Vertrag](../dev/gm01_frontier_map_contract.md) und die [Architektur](../ARCHITECTURE.md).

## Umsetzung

- `TerrainMap3DView` hält große Karten vollständig resident und teilt die Gitterprojektion in 8×8-Abschnitte. Sicht- und Registry-Änderungen prüfen nur die betroffenen Abschnitte und ihre Grenzkanten. Ein Vergleich der tatsächlich erzeugten Dreiecke, Normalen und UVs deckt Rampen und negative Abschnittsgrenzen ab.
- Die Hex-Gefechtssicht liest die aktuelle Zelle, Blickrichtung und Standhöhe direkt aus `SimulationRoot`. Die Gegnertaktik verwendet die aktuellen, typisierten Eingaben als Revisionsgrenze und löst gemeinsame Werte der Deckungsbewertung pro Figur einmal auf.
- Das eigene Missionsschiff bewegt sein bereits gebautes Modell und seinen Pfeil weiter. Ein Pfeil entsteht erst bei ausreichendem Abstand. Modellwechsel, Änderungen der Sichtregeln und fremde Schiffe verwenden die vorhandenen Aufbau- und Sichtprüfungen. Der zusätzliche native Profillauf ordnete einen großen Teil der verbleibenden Spitzen beim Absetzen der Schiffsprojektion zu.
- Briefing und Minikarte verwenden denselben gelesenen Kartenstand. Die Vorprüfung beim Laden eines Hex-Spielstands behält ihren eigenen temporären Navigations- und Simulationsbesitzer. Die geprüften Ausgangsdaten werden danach einmalig an die Live-Basis übergeben. Die vorhandene Finalisierung startet die Navigation für den tatsächlich wiederhergestellten Stand.

## Spielprüfung

Godot 4.6.2 `71f334935`, Windows, Ryzen 7 7800X3D, RTX 4070 Ti SUPER, Forward+ Vulkan. GM01 mit 1920 × 1080 aus dem normalen Gefechtseinstieg mit echtem Cutlass-Anflug, Landezone, Trupp und GO. Pro Phase werden mindestens 360 Simulationstakte über normale Prozessframes gemessen. Die Bildzeit umfasst die jeweilige Prozessperiode einschließlich weiterer CPU-Arbeit. Der Basislauf mit 1280 × 720 beginnt jeweils mit einem frischen, isolierten Profil und prüft „Neu“, den Speichern-Button, die Rückkehr zum Menü sowie „Fortsetzen“ desselben Spielstands. Erhaltene IDs, Zweierroster und gespeicherter Zustand wurden mit dem normalen Menüpfad und dem Hex-Continue-Verifier geprüft.

| Basis bis zurück im Spiel | Vorher | Nachher |
| --- | ---: | ---: |
| Kampagne „Neu“ | 32,49 s | 25,15 s |
| Kampagne „Fortsetzen“ | 35,48 s | 19,63 s |

Der vollständige Menüablauf bestand vor und nach der Änderung 26/26 Prüfungen. Die Basisdaten stammen von `89e7949e9` und `a164c5e6e`. Die nativen Rohdaten, Logs und Vergleichsbilder befinden sich in `Pictures/Sternenbuergerchen-GO-Basis-20261203`. Baseline und Kandidat verwenden dieselben vorbereiteten Godot-Importprodukte. Die vollständige Export- und Release-Prüfung gehört zu einem separaten Schritt.

| GM01 pro rund 6 s simulierter Spielzeit | Vorher | Gitter und Gefecht optimiert |
| --- | ---: | ---: |
| Nach GO, Median | 106,11 ms | 27,96 ms |
| Nach GO, p95 | 251,26 ms | 113,83 ms |
| Nach GO, Frames über 100 ms | 30 | 11 |
| Nach GO, GPU p95 | 13,55 ms | 5,78 ms |

Die erste Vergleichsmessung verwendet `89e7949e9` und `a164c5e6e`. Beim anschließenden Flugfix bleibt die Schiffsinstanz beim laufenden Anflug und Abflug erhalten. Die Folgemessungen mit `33f7be7ca` hatten parallel laufende Godot-Arbeit. Sie absolvierten auf demselben Spielweg 36/36 Prüfungen. Die feste Taktstrecke nach der Landung dauerte 6,13–6,29 s gegenüber 13,21 s im ursprünglichen Lauf. Ihre GO-p95-Werte von 195–235 ms sind durch die parallele Last keine gleichwertige Referenz zur ersten Vergleichsmessung.

Die gezielten Godot-Prüfungen decken den Gitter-Cache (17/17), Hexoberflächen (246/246), Flug-/FoW-Darstellung (131/131), Gefechts- und Sichtpfade (3.865/3.865), Briefing-Cache (30/30), Minikarten-Overlay (36/36), Basislayout (7/7) und Hex-Continue (17/17) ab. Die bestehende Default-Gitter-Assertion in der GM01 FoW-Prüfung (51/52) und die Sichtbarkeitsassertion des älteren TASK_530 (31/32) traten auf Kandidat und Baseline gleich auf.

Die Gitter-Cache-Fixture prüft die regionale Gitterroute mit `SB_GELAENDE_LANDSCHAFT=0`. Unter dieser Einstellung bestand sie auch auf dem Merge-Kandidaten nach Übernahme des aktuellen Main. Die Flug-/Sichtprüfung bestand dort ebenfalls.
