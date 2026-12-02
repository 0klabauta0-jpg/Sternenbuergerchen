# Rohstoff-Snapshot auf der Satellitenkarte

Godot 4.6.2, Windows, Ryzen 7 7800X3D, Headless, isoliertes Profil, ohne weitere Godot-Prozesse. Der Verifier lädt `satellite_crash_site.json`, den echten Terrain- und Supply-Owner und die drei regulären Kampagnenvorkommen. Der zweite Fall registriert zusätzlich 100 gültige Editorvorkommen beim echten Supply-Owner auf derselben Karte; alle Vorkommen gelten für die Messung als entdeckt. Je 30 direkt aufeinanderfolgende Messungen, zunächst die nachgebildete frühere Schleife mit wiederholtem `_sites`-Getter, dann der heutige Snapshot. Beide Ergebnisse werden auf Gleichheit geprüft. Die nachgebildete Schleife nutzt dynamische Getter und ist keine Messung eines gesonderten historischen Builds. Zeit in Mikrosekunden; keine Gesamtbildzeit oder GPU-Messung.

| Fall | Alt Median / p95 | Neu Median / p95 |
| --- | ---: | ---: |
| 3 Kampagnenvorkommen | 81,5 / 97 | 22,5 / 27 |
| 3 Kampagnen- und 100 Editorvorkommen | 46.888,5 / 58.839 | 662,5 / 1.124 |

Sortierte Einzelwerte, drei Vorkommen:

- Alt: 44, 44, 46, 46, 51, 51, 54, 60, 66, 68, 71, 72, 76, 79, 81, 82, 85, 86, 87, 88, 88, 90, 90, 91, 91, 91, 91, 96, 97, 100.
- Neu: 12, 12, 12, 13, 14, 16, 16, 18, 19, 20, 21, 22, 22, 22, 22, 23, 23, 24, 24, 24, 24, 25, 25, 26, 26, 26, 27, 27, 27, 29.

Sortierte Einzelwerte, 103 Vorkommen:

- Alt: 41074, 42870, 43150, 43214, 43270, 43286, 43794, 43977, 44376, 44672, 44821, 45087, 45199, 45514, 46781, 46996, 48825, 49013, 49238, 49309, 49514, 51180, 51383, 54009, 55283, 57235, 57377, 58202, 58839, 59968.
- Neu: 424, 458, 460, 461, 469, 474, 475, 489, 504, 520, 554, 564, 588, 642, 658, 667, 689, 703, 707, 738, 753, 788, 827, 899, 914, 926, 960, 1007, 1124, 1285.

Beide Vergleiche bestanden, Exit 0, keine Engine- oder Skriptfehler. Die Reihenfolge wurde nicht randomisiert; die 100 zusätzlichen Vorkommen sind eine synthetisch bestückte Karte, keine gespeicherte Spielerkarte.
