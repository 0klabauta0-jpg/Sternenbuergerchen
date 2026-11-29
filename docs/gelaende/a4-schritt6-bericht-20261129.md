# A4 Schritt 6: Aussehen auf der Satelliten-Karte (Bericht, 29.11.2026)

Zweig `task/gelaende-a4-aussehen-20261129` (Baum tanker, auf A4-Stand fe3cccaaa, nicht gepusht). Kein Spielcode, keine Karte, nicht der Controller geändert; nur Probe und Tafelskript neu.

## Ergebnis
Tafeln heute · neu · Zielbild liegen vor: `C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\a4\aussehen\tafel_z34.png` und `tafel_z120.png` (je mit A0-Zeilen; Einzelbilder `z34_*.png`, `z120_*.png`, Zahlen in `messwerte.txt`, Marken `heute`, `neu`, `hexneu`). Die Satelliten-Karte mit Schalter Landschaft läuft auf der echten Karte ohne Fehler. Profilwerte oder Shader habe ich **nicht** geändert (siehe Punkt 3).

## 1. Aufnahmen
Fenster 1280x720, Wolken still (`SB_L2_WOLKEN_STOP=1`), Bildmitte Ebenenpunkt (24, 2) (zwischen Landepad (12,5/9,5) und Außenposten, mit zwei Massiven am rechten Bildrand bei Zoom 34), vier echte Figuren am Pad.
- **neu** = Karte des Baums (Massive, Orte auseinander), Schalter an.
- **heute** = Karte VOR den Massiven (`builds\...\a4\satellite_crash_site.vorher.json`, Stand main), Schalter aus (Hexmodus), gleiche Kamera. Sie liegt nicht im Hauptordner, weil die Probe nicht auf main liegt; der Baum tutorial hat keine Aufnahmeprobe und wurde nicht angefasst. Weil Satellit und Wrack dort noch am alten Platz stehen, sieht man bei „heute“ Satellit und Schiff im Bild, bei „neu“ nicht (sie sind verschoben).
- Zusätzlich `hexneu`: neue Karte mit Schalter aus (nur für die Zeiten).
- Zielbild-Ausschnitt: Zoom 120 = ganzes Bild; Zoom 34 = 28 % der Breite um die Basis (Pixel 990, 430).

A0 (Spiel/Ziel), aus `tools/bildvergleich.py`:
| | Sättigung | Hell | Dunkel | Hellanteil | Kante | Grob | Fein |
|---|---|---|---|---|---|---|---|
| Zoom 34 heute | 66/75 | 46/46 | 0,6/1,5 | 1,9/5,3 | 1,9/1,7 | 2,5/5,5 | 5,4/7,2 |
| Zoom 34 neu | 76/75 | 47/46 | 0,6/1,5 | 1,9/5,3 | 1,4/1,7 | 3,7/5,5 | 5,2/7,2 |
| Zoom 120 heute | 66/72 | 49/46 | 0,6/3,0 | 9,7/12,7 | 1,9/2,6 | 4,0/6,9 | 6,7/10,0 |
| Zoom 120 neu | 75/72 | 48/46 | 2,2/3,0 | 10,3/12,7 | 2,0/2,6 | 6,7/6,9 | 7,6/10,0 |

## 2. Zeiten (Fenster, Windows, vsync aus; Last: auf dem Rechner liefen währenddessen andere kopflose Prüfläufe, Zahlen also eher obere Werte)
| | Karte laden (Parsen) | configure_from_map | 10 Bilder danach | Einschwingen Zoom 34 | Zoom 120 | Bildzeit Zoom 34 (Mittel / p95) | Zoom 120 |
|---|---|---|---|---|---|---|---|
| neu, Lauf 1 | 3,9 s | 11,1 s | 1,8 s | 16,8 s (kalt) | 6,0 s | 19,2 / 36,0 ms | 22,5 / 62,0 ms |
| neu, Lauf 2 | 4,5 s | 11,3 s | 2,4 s | 9,9 s | 5,2 s | 12,8 / 20,7 ms | 13,2 / 21,9 ms |
| heute (Hexmodus, alte Karte) | 3,5 s | 5,6 s | 0,4 s | 2,5 s | 2,0 s | 8,2 / 13,1 ms | 13,5 / 21,6 ms |
| hexneu (Schalter aus, neue Karte) | 6,8 s* | 7,6 s | 0,6 s | 2,4 s | 2,0 s | 8,6 / 12,5 ms | 10,6 / 17,9 ms |

*Ausreißer durch andere Last. Mit Landschaft kostet das Laden also rund 5 bis 6 s mehr (Hoehenfeld, Massiv-Layout), das Einschwingen 5 bis 10 s, die Bildzeit nach dem Einschwingen rund 13 ms (statt 8 bis 13 ms), p95 rund 21 ms. Ein Ruckler beim Zoomen ist durch das Einschwingen (Nachladen der Stücke) zu erwarten; im Dauerbild ist die Zahl unauffällig. Karte-Laden und Aufbau passieren einmal je Einsatz.

## 3. Unterschiede zum Schaukasten (nicht geändert, für die Bildkritik)
Verglichen mit der Tafel A4-1b (`schaukasten-2026-11-29\a4_1b\tafel_z120.png`):
1. **Weniger Schattenwurf, weniger Kontrast an den Wänden** bei Zoom 120 (Dunkel 2,2 % statt 11 % im Schaukasten, Ziel 3,0 %). Hauptgrund ist die niedrigere Höhe der Terrassen-Massive (9/6/4/1 statt T = 12 überall, Björn 13:35); damit liegt der Wert zufällig nah am Ziel. Nichts geändert, weil Björn die Höhe gewollt hat.
2. **Treppenkanten an der Oberkante**: die Krone folgt den Sechsfeldern, Kante wirkt als Treppe, mit hellem, stark gesättigten Randband (Wandkrone, F_CROWN). Im Schaukasten sind die Massive größere, rundere Klötze; die echten Hochflächen der Karte sind schmaler und gewundener. Das hängt an der Kartenform, nicht an einem Profilwert, und eine Korrektur wäre ein Umbau von Krone/Warp (MASSIF_WARP, BREAK_AMP), den ich nicht ohne Bildkritik anfasse.
3. **Terrassen als Doppelrand**: Hauptplateau und Terrasse bilden zwei dicht liegende Ränder; bei Zoom 120 wirkt das wie Höhenlinien. Entspricht Björns Wunsch (Stufen dran), ist aber im Zielbild ruhiger.
4. Der Boden bei Zoom 120 hat die „ruhiger“-Wellung (Schichtlinien) wie im Schaukasten; Zoom 34 ist ruhig und deckt sich mit dem Ziel (Sättigung 76/75, Hell 47/46).
Kein Fehler gesehen: keine abgeschnittenen Massive, keine Löcher, Pad, Straße, Gebäude und Figuren stehen auf dem Boden; Massive am Zoom-34-Bildrand stehen sauber.

## 4. Prüfer auf dem Endstand (Kürzel a6p1, HEAD fe3cccaaa + Probe/Tafelskript, Import 0 Fehlerzeilen)
`landscape_height_verifier` 22/0 (256 s), `landscape_kulisse_verifier` 48/0, `landscape_surface_placement_verifier` 27/0, `satellite_massif_verifier` 15/0.

## Neu im Baum
- `scripts/tests/gelaende_a4_capture_probe.gd`: Aufnahme und Zeiten (Umgebung: `SB_GELAENDE_LANDSCHAFT`, `SB_A4_KARTE`, `SB_A4_MITTE`, `SB_A4_ZOOMS`, `SB_A4_FIGUREN`, `SB_MEASURE_OUT/TAG`).
- `tools/gelaende_tafel_a4_6.py`: Tafeln heute · neu · Zielbild mit A0-Zeilen.
