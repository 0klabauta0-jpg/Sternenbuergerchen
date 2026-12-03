# Sternkarte – Wüstenwelt und Stationsmarkierung

## Ziel und Ursache

Das native V4-Bild zeigt Blankenstein blaugrau, weil der 3D-Viewport direkt die historische Katalogfarbe verwendet. Das kleine Polisar-Hex verwendet im Normalzustand dieselben kühlen Farben wie die Körperhexe. Die verkürzte Führungslinie kann Kestrel vom sichtbaren Punkt auf Vesper trennen.

## Umfang und Besitz

Darstellung in `scripts/ui/star_map_canvas.gd`. Blankenstein erhält warmen Sandstein am sichtbaren Körper. Polisar erhält ein orangefarbenes Stationshex mit sichtbarer Verbindung zum rechts stehenden Namen. Die V4-Oberflächenorte erscheinen als Punkte ohne zusätzlichen Außenring. Ihre Beschriftungen bleiben auch bei längerem Abstand mit dem Punkt verbunden. Vorhandene Orts-/Orbitkennungen, Zielrechte, Positionen, Klickflächen und gespeicherte Katalogfingerprints gehören ihren bestehenden Besitzern.

## Referenzen und Abnahme

Nutzerübergabe vom 03.12., `STERNKARTE_BLANKENSTEIN_PRODUKTPFAD_2026_12_02.md`, `STERNKARTE_POLISA_STATIONSHEX_2026_12_02.md` und `STERNKARTE_KOERPERGROESSE_VESPER_KESTREL_2026_12_02.md`. Die native Ausgangsaufnahme aus dem dokumentierten Produktpfad zeigt die tatsächlichen Abweichungen zur Zielbeschreibung. Vorher und nachher in Godot 4.6.2 mit demselben V4-Reiseowner, sichtbaren Orten, Renderer, Kamera und Auflösung prüfen. Den bestehenden V4-Verifier um die Anzeigenfarbe und Stabilität des Katalogs erweitern. Orbit- und Stationsklicks sowie Kestrel, Hintergrund und V2 nachprüfen.

## Grenzen

Die V4-Menü- und Teamfreigabe sowie Export und menschliches Designurteil bleiben von dieser Änderung getrennte Abnahmen. Mögliche Überlagerungen bei kleineren Fenstergrößen gesondert untersuchen.

## Ergebnis

D3D12/Forward+, RTX 4070 Ti SUPER, 1280 × 720, gleiche Canvas-Aufnahme mit echtem V4-Reiseowner und vorhandenen Ortskennungen. Vorher ist Blankenstein blaugrau; nachher bildet die vorhandene Kugel Sandstein heller und wärmer ab. Das orange Stationshex sitzt rechts an Eldaron. Polisar ist im Zoom mit beschriftetem Punkt und Verbindung sichtbar. Vesper trägt seinen eigenen Namen am Körperhex und Kestrel den eigenen Punkt auf dem Körper. Börners Hintergrund bleibt im Gesamtbild auf der Sonne. Aufnahmen unter `E:/sb-verification-20261203/map-before/` und `E:/sb-verification-20261203/map-after/`; SHA-256 der Gesamtansicht vor/nach: `c951d7cdc1679027dce6c4f7b26e871fb4c5f9f30c5b4b0799743001830da252` / `8264051f2a9077d842bb559ca458f114a2d3e9f06c95729a3a098bcd805229b0`. Drei Aufnahmen nach der Änderung, alle Exit 0 ohne Fehler-/Warnzeilen.

Godot 4.6.2 mit bestehendem Importcache und separaten Testprofilen. Der Materialtest war **50/1** mit dem alten Farbwert und ist nach der Korrektur **51/0**. Der Nachweis prüft auch den unveränderten Körperkatalog. Sieben Nachbarprüfer: Stationshex **19/0**, Orbithexe **14/0**, Vesper/Kestrel **11/0**, Hintergrund **7/0**, Börner-Geometrie **17/0**, O9 **218/0**, Doppelklick **50/0**. Alle acht Exit 0 ohne Fehler-/Warn- oder Ressourcenrestzeilen. Fokus der Änderung ist die native Projektion; kein neuer Katalog und kein freigeschalteter Hauptmenüpfad.
