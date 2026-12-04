# GM01 · Große Tafelberge und begehbare Terrassen

Die dunklen, flach gedeckelten Einzelgruppen im Wirkbereich des GM01-Spielausschnitts verwenden ihre ursprünglichen Erosionsmodelle in allen drei Achsen mit Faktor 3. Die helle, niedrige Frachtterrasse trägt die neuen Wege. Referenz ist der Originalausschnitt der GM01-Mission vor der Skalierung. [Kartenvertrag](../dev/gm01_frontier_map_contract.md) · [Terrain- und Sichtvertrag](../dev/terrain_truth_visual_audit_contract.md).

| Dunkle Gruppe | Mittelpunkt vorher X/Z | Mittelpunkt aktiv X/Z |
| --- | ---: | ---: |
| MesaCluster_5 | 1,50 / 14,00 | 11,50 / 20,00 |
| MesaCluster_6 | 23,00 / 16,10 | 37,00 / 14,40 |
| MesaCluster_8 | 19,40 / 2,40 | 18,20 / 3,00 |
| MesaCluster_9 | 2,35 / 7,00 | 3,30 / 5,50 |
| SouthwestRidge | 3,40 / 24,50 | 0,25 / 27,00 |
| SouthernBrokenRidge | 10,00 / 29,30 | 18,10 / 31,00 |

Kleinere Splitter, Hintergrundzüge und die übrige Geologie bleiben im 1,5-fachen Relief. Die größere westliche Fracht und beide Landedecks passen auf die weiterhin freien Flächen. Geänderte Felsgrundrisse sind über die echte Meshhöhe an den Hexzentren in den Kartendaten gespeichert. Die finale Karte enthält 233 vollständige begehbare Kappen und 340 neue blockierende Felskörperzellen mit gemessener Höhe und LOS im Registry-Vertrag. 118 zuvor belegte Zellen wurden im Autorenschritt freigegeben. Der Renderer unterdrückt die doppelten Hexkörper nur mit gültigem Mesh-Owner. Die helle Terrasse erhält eine Nordrampe `(9,21)` sowie zwei südliche Rampen `(8,26)` und `(9,26)`. Die bestehenden Zugänge auf der Westseite bleiben erhalten.

Die Westlandung erreicht das Missionsziel und die reguläre Feindposition. Der Geländetest weist blockierte Sicht quer durch den dunklen Felskörper und freie Sicht entlang der benachbarten Gasse nach. Der Karten-/Pickingtest besteht einschließlich aller Kappen, Blockerzellen und der physischen 3D-Skalierung. Der Landungs- und Historienprüfer besteht 38 Checks. Der alte Sammelprüfer verfehlt auch in der Basis die Landung eines vollständigen Buccaneer-Rumpfes auf einer Mesakappe. Die regulären Landedecks werden separat geprüft.

Der Kartenaufbau ist aus `8c7e39870` reproduzierbar. Den damaligen GM01-JSON-Stand als Quelldatei exportieren und Godot 4.6.2 `--headless --path . --script res://scripts/tools/author_gm01_plateaus.gd -- QUELLE KARTE DELTA` ausführen. Die frühere 1,5×-Fassung mit revidierten Requisiten und ältere Stände haben getrennte Registry-Fingerprints. Gefechtsabnahme aus dem Windows-Build bleibt ein eigener Lauf.

## Südlicher Anmarsch im Windows-Lauf

Der größere `MesaCluster_5` liegt bei `(11,50 / 22,75)`. Der Versatz hält die südliche Annäherung von `(-5,19)` nach `(-2,19)` frei. Der Karten- und Deckprüfer bestehen auf dieser Variante. Der Windows-Lauf mit der vorherigen Position zeigte einen langen Umweg und anschließend freie taktische Sicht ohne erkannten Kontakt. Die alte Schusszelle `(3,16)` und die Gegnerstellung `(4,17)` sind in beiden Layouts frei. Die neu belegten Container-Hexe `(-9,20)` und `(-7,20)` liegen weiter westlich und bleiben außerhalb des Fels-Grundrisses. Ein kompletter Feuerkontakt ist mit dem Geländeprüfer allein nicht nachgewiesen.
