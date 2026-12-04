# Polisar mit Kreuzungen und Fensterverbindungen

## Ziel

Die bisherige Tripo-Station hat freie Vorplätze und kurze offene Zwischenräume. Der Spieler soll von den sieben Landeflächen über erkennbare Kreuzungen und Fensterflure zu den fünf Läden, zum Globus, zur Klinik und zur Verwaltung gelangen. Vor Waffen, Rüstung und Technik liegen eigene Kreuzungen. Die Kreuzung vor Rüstung verbindet zugleich den Globusraum. Die zusammenhängende Ladenreihe bleibt als Gebäudeblock erhalten. Alle Angebote und Stationsdienste behalten ihre bisherigen Zuständigkeiten.

## Umfang und Maßbezug

- Waffen, Rüstung und Technik erhalten nach hinten versetzte, weiterhin benachbarte Räume. Die sichtbare Beschriftung lautet Waffen, die Gameplay-ID bleibt `infantry`. Versorgung und Fracht erhalten nach +Z orientierte Türen wie die drei übrigen Läden und die beiden Dienstflügel.
- Das vorhandene eigene Tripo-Kreuzungsmodell `Assets/Trip/Kreuzung/kreuzung_red.glb` wird in ein 6,4-WE-Modul mit mittigem Bodenpivot und vier freien Anschlüssen überführt. Die bisherigen Fensterflure liefern Wand-, Boden- und Rahmenteile für längere, zusammenhängende Abschnitte. Pro Serviceflügel ist im Spiel ein Gang vorgesehen.
- Der bisher auskragende Quergang jenseits der äußeren Dienstgänge endet auf Höhe der neuen Anschlüsse. Die sieben echten Landeflächen behalten Position, Klasse und Aufsetzmaß. Der normale Kameraausschnitt zeigt lesbare Laden-, Dienst- und Padbeschriftungen.
- Das Hexraster besitzt Bewegung und Sicht. Räume und Gänge liefern dazu vermessene statische Blocker. Alte Spielstände stellen ihre alte Kartenrevision und zugehörige Grafik wieder her.

## Abnahme und Dateien

Die neue offizielle Karte behält die normale Kampagnenroute `polisa_visit`. Prüfe alle sieben Pad-Anker, die vier Globustüren, echte Shop- und Dienstpassagen, Sichtblocker, belegte Bodenflächen, die aktuelle sowie frühere Save-Identitäten und den Rückflug. Vergleiche normale native Stationskamera und Nahansichten. Quellen und Referenzen werden mit Hash und Herkunft belegt. Betroffen sind die Stationsautoren in `art/polisar_r09_20261114/`, die neuen Modell- und Kartenrevisionen, `polisa_station_visual.gd`, `field_scale_checkpoint_map.gd` und die gezielten Verifier.

Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikrevisionsvertrag](../dev/graphics_reference_revision_contract.md), [Hex-Grid-Vertrag](../dev/hex_grid_v1_contract.md) und [bisherige Tripo-Station](POLISAR_TRIPO_PRODUKTIONSKANDIDAT_2026_12_04.md). Ausgangsstand `d587f7ad9`.

## Aktive Fassung

`maps/polisa_station.json` lädt als `polisar_tripo_network` die Baugruppe `polisa_station_tripo_network_visual.tscn`. Die 33 Verbindungsstücke umfassen die drei Shopkreuzungen, die Abzweige an beide Seitentüren des Globusraums, die Anlegerkreuzungen und die beiden Fensterstege zu 06 und 07. 01 bis 05 schließen direkt an die Anlegerkreuzungen an. Um die Ringe und Antriebe bleiben 7 echte Pads sichtbar. Die vorherige 46-WE-Auskragung des Anlegerquergangs endet jetzt bei 40,2 WE Abstand von der Mitte.

Der Registry-Fingerprint `81d9a22865da904b98b89be379e1b96fb9f6616e6891c63e9eb3dd2ed8832ed0` stellt die eingefrorene Karte samt alter Produktionsszene wieder her. Der aktive Fingerprint lautet `a0c35d7380e47638a4b605d5ec17ff199974f2cd882c1744524c90908ad02e78`, der SHA-256 der Kartendatei `ce78cfe24de09b7c78fc8d4db7fd535a5b29340a1e04403486ceebe5c2100f68`. Die 15 Kartenmarker sowie Pads, Padklassen und Aufsetzmaße stimmen mit dem Ausgangsstand überein. Geschlossene Bodenfelder zwischen Flur und Lobbyhülle sind ohne Laufweg und ohne zusätzliche Sichtblockade ausgewiesen.

### Modellschnittstelle

| Modell | Herkunft und Maß | SHA-256 |
|---|---|---|
| `polisar_tripo_kreuzung.glb` | `Assets/Trip/Kreuzung/kreuzung_red.glb`, auf 6,4 × 6,4 WE und Bodenpivot auf y=0 qualifiziert, Originalportal 5,0 × 2,443 WE | `bad5af4aacb4c673f86ed835de6c7e6b98c86ab645e95550c4924c436b2d4696` |
| `polisar_tripo_verwaltungsgang.glb` | Qualifizierter Fensterflur `gang_begehbar.glb` mit wiederholtem Mittelstück und zwei äußeren Rahmen. 43,0 WE, ein Mesh mit 12.457 Dreiecken | `96338707b3fdb38affe3720f705bf7941dac2d2f7f1373bf6675ea1ea9abba17` |
| `polisar_tripo_klinikgang.glb` | Gleiche Fensterflurquelle, 44,124 WE, ein Mesh mit 12.457 Dreiecken | `848aa8b79550d8a3b8ded123a5ffa57ba666a6ba32409e76c9e70b3db36a085d` |

Die begehbare Flurquelle hat SHA-256 `f1e22956f133c28af50160117c6c3d7aada1a9c2c2015d9ab856fd69adf38351`; die rohe Kreuzungsquelle `e254b4a2f56027fb7b715d145d7c68bf355d2de53d53025ba0d9417687f15a85`. Bearbeitbare Blender-Dateien liegen unter `art/polisar_r09_20261114/blender/`. Die Dienstgang-UVs der wiederholten Mittelteile teilen absichtlich dieselbe Texturregion. Die niedrigste Stelle liegt 0,1652 WE unter dem Gehboden an der Bodenunterseite.

### Wiederholung

Im Projektstamm in derselben Umgebung: `build_tripo_network_corridors.py` mit Blender 5.1.1 ausführen, anschließend `author_tripo_network.py` mit Python und `bake_tripo_network.py` mit Blender. Alle Skripte liegen unter `art/polisar_r09_20261114/`. Für den Kartencompiler `SB_POLISA_FIELD_SCALE`, `SB_POLISA_ADMINISTRATION`, `SB_POLISA_CLINIC`, `SB_POLISA_SHOPS`, `SB_POLISA_SHOPS_EXTRA` und `SB_POLISA_TRIPO_NETWORK` auf `1` setzen und `build_candidate.py` ausführen. Die Szenenbaugruppe entsteht über `assemble_tripo_production.py --network`. Für die aktive Karte erst danach zusätzlich `SB_POLISA_ADOPT_FIELD=1` setzen und den Compiler erneut ausführen.

## Nachweise

- Offline-Compiler 29 Prüfungen, alle 21 geprüften Passagen erreichbar, 3.655/3.655 begehbare Hexe zusammenhängend, freie Reserven auf allen sieben Landedecks.
- Godot 4.6.2: 26/26 Prüfungen der aktiven Baugruppe. Physikstrahlen durch jede der drei Ladenkreuzungen, beide langen Flure und alle vier Globustüren. Sichtbarer Boden unter jedem begehbaren Hex. Aktuelle Landekollision und realer Bodenausstieg bestanden.
- Isolierte Kampagnenverifier: 27/27 für Globus und Anwerbung, 45/45 für Waffen/Rüstung mit echten Käufen, 38/38 für Technik/Versorgung/Fracht, 53/53 für Verwaltung und Chip-Upload, 83/83 für Crew-Abholung, Abflug und Rückkehr sowie 54/54 für Klinik und Wiederherstellung aller sieben historischen Kartenstände.
- Beide GLB-Dienstgangmodelle im Blender-Reimport mit 0 Fehlern. Warnungen betreffen absichtlich wiederholte Atlas-UVs, getrennte glTF-Vertices an UV-/Normalkanten und die Plattenunterseite. Je 35 körperhohe Längsstrahlen und 23 Längsproben auf dem Gehboden. Visuelle Godot-Prüfung der durchgehenden Mittelstücke und der lesbaren Pad- und Ladenbeschriftungen. Kleine dunkle Stellen in der ursprünglichen Tripo-Padtextur bleiben in der Nahaufnahme sichtbar.
- Lokale Nachweise unter `E:/sb-verification-20261204/polisar-verbindungen/`, Bilder unter `abnahme/` mit `spielblick.png`, `station.png`, `laeden_oben.png`, `dienstgang.png`, `landedecks.png` und `achsenende.png`. Das Godot-Fenster war links (`right=-792`).
