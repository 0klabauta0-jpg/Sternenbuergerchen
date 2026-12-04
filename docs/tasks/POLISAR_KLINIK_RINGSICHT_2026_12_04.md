# Polisar-Klinik mit fünf Betten und freier Sicht

## Ziel

Die begehbare Krankenstation rückt zur Hauptanlage und ist aus der regulären Spielkamera frei zu sehen. Fünf Tripo-Liegen, medizinischer Arbeitsplatz und Schränke bleiben vom Eingang aus über einen freien Mittelgang erreichbar. Der östliche Ring rückt aus der Sichtlinie.

## Umfang und Zuständigkeit

Ausgangsstand ist `143c880c4`. Die Stationsautoren führen die versetzte Klinik, den Gang und die sichtbaren Möbel auf der Ebene des bestehenden Decks zusammen. Die aktive Karte führt das Behandlungshex über den vorhandenen Marker. Behandlung, Patientenzustand und Stationsoberfläche folgen weiterhin dem bestehenden Laufzeitvertrag. Sieben Landeflächen, ihre Reserven, die übrigen Räume und die Kamerabedienung bleiben erhalten. Frühere Stationsbesuche laden ihren hinterlegten Kartenstand.

Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikrevisionsvertrag](../dev/graphics_reference_revision_contract.md), [Hex-Grid-Vertrag](../dev/hex_grid_v1_contract.md), [Klinikvertrag](POLISAR_KRANKENSTATION_2026_12_03.md) und [aktive Fensterverbindungen](POLISAR_TRIPO_VERBINDUNGEN_2026_12_04.md).

## Abnahme

Vergleiche die Ist-Referenz und den Kandidaten mit denselben Koordinaten der nativen Spielkamera. Die Sichtprüfung misst den rechten Ring gegen den begehbaren Klinikboden und kontrolliert Innenraum und fünf Liegen in Nahaufnahme. Alle begehbaren Hexe brauchen Boden und Anschluss. Die bestehende Behandlung muss nach realem Fußweg durch Gang und Tür funktionieren. Die Anflug- und Ausstiegspfade sowie historische Karten-Fingerprints werden geprüft.

Betroffen sind das Stationslayout und der Autor unter `art/polisar_r09_20261114/`, seine Modell- und Kartenrevision, der Kartenhistorien-Resolver und die gezielten Verifier. Zu prüfen sind der Platz für rechte Tankhalterungen an der längeren Achse und eine tatsächliche, gut sichtbare Öffnung am neuen Klinikgang.

## Aktive Fassung

Die neue Kartenrevision `polisar_tripo_clinic` lädt `res://scenes/terrain/polisa_station_tripo_clinic_visual.tscn`. Die Klinik verschiebt sich in der Stationsebene von (37, −32) nach (32,7, −31,5) WE. Der ca. 17 × 17,75 WE große Tripo-Raum hat einen 3,67 WE breiten Eingang. Der östliche Flur ist 5,0 × 43,624 WE groß. Die verlängerte Schwellenplatte reicht an den Innenboden. Drei hintere und zwei seitlich gestaffelte Behandlungsliegen lassen die Mitte frei. Drei Schränke, ein medizinisch genutzter separater Tripo-Terminal und der Monitorwagen befinden sich am Rand.

Der rechte Ring und seine Anschlüsse sitzen bei x=56 statt x=50. Der Abstand zum ersten Tankbereich beträgt nach den Autorabmessungen 0,30 WE. Portal-, Fracht-, Pad- und Fluganflugpositionen bleiben erhalten. Die Technikfläche zwischen Laden und Klinikgang endet am neuen Gangrand. Der Heilpunkt wandert mit der Klinik auf das Hex (93, −117). Die übrigen 14 Kartenmarker sind identisch.

Die Karten-SHA-256 lautet `986a0335a6d6831490bf2f895186b55d3751f35122d840eae080598e127459b7`, der Registry-Fingerprint `d82d892ef7e19c71a45d46f885fa8d8b8c57c36d20239fbbce5a3a7a5b8c5933`. Der vorige Fingerprint `a0c35d7380e47638a4b605d5ec17ff199974f2cd882c1744524c90908ad02e78` stellt das bytegleiche `143c880c4`-Archiv inklusive alter Grafikroute wieder her.

## Grafikquellen

- 2D-Zielbild `C:/Users/bjoer/Pictures/Polisar-Krankenstation-20261204/Klinik-Innenausbau-Zielbild.png`, SHA-256 `b380af26fec1ab51f4dca155ce332b5fdeea68270131b4cfe634435338d58d90`. Ziel sind zwei erkennbare Bettgruppen, der medizinische Arbeitsplatz und eine freie Mitte.
- Hülle und Möbel verwenden die vorhandenen Tripo-Quellen `krankenstation_begehbar.glb`, `krankenstation.glb` und `verwaltung.glb` unter `Assets/curated/polisa_raeume_20261201/`. Für die neue Möbelbaugruppe teilen sich gleichartige Stücke die Geometrie. Bearbeitbare Quelle ist `art/polisar_r09_20261114/blender/polisar_tripo_klinik_fitout.blend`. Der Fitout-Export hat SHA-256 `1987c03662c04023e966e5d02ea89ed6ddcc8eea1ae893438b2b92f2fd4e8f8d`.
- Monitorwagen aus der ImageGen-Vorlage `Monitorwagen-Tripo-Vorlage.png`, SHA-256 `ef7d30eb0b78d93d2d13338547a0116d789fd1c15920e230be84d5769d365da6`. Tripo-Ausgabe `01a24069-ba54-78d4-9c93-52919569f580`, Roh-GLB SHA-256 `a2af4fd2776b54912365c1907914fb1af47d9a2054b85b318a229f96465d6c60`. Der eingebundene Export ist 0,85 × 0,65 × 1,45 WE groß, mit Bodenpivot und Front +Z. Blender-Quelle `polisar_tripo_klinik_monitorwagen.blend`, Export-SHA-256 `f6851f68db82122dcd8410883fe30b0746729fb5465f1587e9b03a5be8ffd855`.

Zum Wiederaufbau im Projektstamm `author_tripo_clinic.py` mit Python und `build_tripo_clinic_fitout.py` sowie `bake_tripo_network.py -- --clinic` mit Blender 5.1.1 ausführen. Für `build_candidate.py` die bestehenden fünf Feld-/Verwaltungs-/Klinik-/Shop-Schalter und `SB_POLISA_TRIPO_CLINIC_FITOUT=1` verwenden. `assemble_tripo_production.py --clinic` erzeugt die Szenenbaugruppe. Mit `SB_POLISA_ADOPT_FIELD=1` schreibt der Compiler die aktive Karte.

## Vergleich und Prüfung

- Dieselbe normale Spielkamera zeigt den Klinikmittelpunkt 0,83 WE höher im Kamerabild und 3,14 WE näher am Globusraummittelpunkt. Die Ringkörper und -streben blockierten an Eingang und Anlauf zuvor 27 von 105 Sichtproben, aktuell 0. Die 1.015 Innenbodenproben sind in beiden Ständen frei. Matratzenproben durch die Klinikbrüstung ergeben für die fünf Betten [15, 15, 15, 15, 12] von je 15 freien Strahlen.
- Die aktive Baugruppe besteht in Godot 4.6.2 alle 35 Prüfungen. 3.415 von 3.415 begehbaren Hexen sind verbunden und haben sichtbaren Boden. Landekollision und Ausstieg bestehen ihre gezielten Verifier. Blender-Spielprofil der drei ursprünglichen Möbeltypen und des Monitorwagens jeweils 0 Fehler. Die Originalbett-Quelle enthält ein verdecktes rückseitiges Flächenpaar. UV-/Normalkanten bleiben beim GLB-Import getrennt.
- Der reguläre Kliniklauf besteht 56 Prüfungen ohne Engine- oder Skriptfehler. Er stellt die acht historischen Polisar-Karten wieder her. Eine kontrolliert verletzte Besatzungsperson läuft vom Landedeck durch die versetzte Tür und wird über die bestehende Klinikbedienung auf 100/100 LP behandelt. Der unabhängige Globus- und Anwerbelauf besteht 27 Prüfungen.
- Lokale Nachweise unter `E:/sb-verification-20261204/polisar-klinik/`, gleiche Vergleichskamera in `vorher/klinik_gleicher_blick.png` und `abnahme/klinik_gleicher_blick.png`, normaler Startblick in `abnahme/spielblick.png`, Möbel in `abnahme/klinik_detail.png`. Die native Godot-Aufnahme lief links, Win32 `right=-792`.
