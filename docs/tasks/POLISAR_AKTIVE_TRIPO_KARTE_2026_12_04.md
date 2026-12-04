# Polisar aus aktiven Tripo-Modulen

## Ziel und Ursache

Der reguläre Stationsbesuch soll die eingebauten Tripo-Räume und Stationsbauteile mit den bisherigen Landeflächen zeigen. `polisa_visit` lädt `maps/polisa_station.json` mit `polisa_station_shops_extra_visual.tscn`. Diese Szene lädt noch den vollständigen erzeugten Stationskörper mitsamt Technikblöcken, dekorativen Dockköpfen, Gehäuse der Achse, separatem Platzboden und zusätzlichen Gangrahmen. In der bisherigen nativen Stations- und Lobbyansicht stehen diese Formen neben den Tripo-Originalen. Der große cyanfarbene Kartenrahmen ist ebenfalls sichtbar.

## Umfang und Abnahme

Die aktive Visualszene bezieht die vorhandenen Tripo-Module und Landeflächen unverändert und verwendet einen gezielten Export für die sichtbaren Anschlüsse. Die begehbare Deckfläche zwischen den Einzelmodulen, Brücken zu den Landeflächen, notwendige Randkennzeichnungen und Möbel an registrierten Hindernissen sowie die Anbindung der Achsteile erhalten passende sichtbare Flächen. Der separate Export enthält ausschließlich diese Anschlüsse. Alte Technikblöcke, Dockattrappen, zusätzliche Torrahmen und die sichtbare Orbitumrandung entfallen. Kein neuer Karten-, Kollisions-, Docking- oder Spielstandsowner.

- Die aktive Szene zeigt vier Lobbytüren, fünf Läden, je vier Segmente beider Dienstgänge, Klinik, Verwaltung, beide Ringe, beide Solarflügel und beide Tankgruppen. Die sieben bestehenden Decks bleiben sichtbar und funktional.
- Das bisherige Karten-JSON bleibt bytegleich. Bestehende Navigation, Stationsmarker und laufende Besuche benutzen weiterhin dieselbe Kartenidentität. Historische Szenen verwenden ihre bisherigen Ressourcen.
- Native Vorher-nachher-Ansichten bei gleicher Kamera sowie die tatsächliche Kartenroute, Landung, Lobby, Ladenwege, Stationsdienste, Rückflug und ältere Checkpoints prüfen.

## Grundlagen und Dateien

[Stilguide](../../STILGUIDE.md), [Grafikreferenzvertrag](../dev/graphics_reference_revision_contract.md), [Tripo-Originalmodule](POLISAR_TRIPO_ORIGINALE_2026_12_03.md), [fünf Läden](POLISAR_WEITERE_ORIGINAL_LAEDEN_2026_12_03.md) und [Landedecks](POLISAR_TRIPO_KLEINE_LANDEDECKS_2026_12_03.md). Betroffen sind `scripts/terrain/polisa_station_visual.gd`, der Export in `art/polisar_r09_20261114/`, der dazugehörige GLB-Import und die aktive Lobbyprüfung.

Die belegten Anschlüsse werden vor Ort geprüft. Zwischen bereits maßlich definierten Tripo-Öffnungen und den vorhandenen Landedecks gibt es keinen durchgehenden Tripo-Deckexport. Diese Lücke darf weder zu optisch unsichtbaren Gehwegen noch zu einem Versatz zwischen Geometrie und Raster führen.

## Umsetzung und Bildvergleich

`build_tripo_connections.py` exportiert den Grundkörper aus dem aktiven Layout als editierbare `blender/polisar_tripo_connections.blend` und als `polisar_tripo_connections.glb` für Godot. Reproduktion mit Blender 5.1.1 oder neuer per `blender -b --factory-startup --python-exit-code 1 -P art/polisar_r09_20261114/build_tripo_connections.py`. Der Export hat 848 Dreiecke für die Anschlussflächen, 192 für die bündigen Bodenmarkierungen, 92 für die Achsanbindung und 10.556 für die fünf Möbel aus den Tripo-Originalscans. SHA-256 des eingebauten GLB `d40837945a447df2fd55c9421da2bce3f75a42748d89bf374dc2b22cd12768fc`.

Die vorherigen Maßstabsanpassungen haben die übergroßen Originalmöbel aus den Raumscans entfernt. Der Export übernimmt das Datenterminal durch einen Ausschnitt aus `Assets/curated/polisa_raeume_20261201/verwaltung.glb` (SHA-256 `e6561624a3d50d3b3547ef372e86108314331be00a9c6417e7698d7a76f30b24`). Beide Behandlungsliegen und beide Klinikablagen verwenden Ausschnitte aus `krankenstation.glb` (SHA-256 `d208d67772c7e95d044f81e8a7d95103c7bd36849513264cbb19a0aee1c87d15`). Ihre Stellflächen kommen exakt aus `fitout` des unveränderten Kartenlayouts. Die beiden Bilder `capture-fitout/verwaltung.png` und `capture-fitout/klinik.png` zeigen den tatsächlichen Einbau. Quellenmesh, Material und Karte bleiben erhalten.

Die verbleibende sichtbare Anschlussgeometrie neben den Landeflächen ist in den folgenden Bereichen erforderlich. Dafür liegt kein fertiger Tripo-Ersatz im verwendeten Stationspaket vor.

| Sichtbares Bauteil | Aufgabe im Spielbild | Native Aufnahme |
| --- | --- | --- |
| Quergang und Vorplatz mit flachen Geländern, Schwellen und Auflagern | Fußwege zwischen Decks, Lobby, Läden und Dienstgängen abdecken und ihre gesperrten Ränder markieren | `capture-fitout/lobby_laeden.png` |
| Vier bündige Markierungen auf dem Vorplatz | Die weiterhin gesperrten Flächen der entfernten Bänke auf dem Boden kenntlich machen | `capture-fitout/lobby_laeden.png` |
| Durchgehende Achse, Streben und Tanksockel | Bestehende Tripo-Ringe, Solarmodule und Tankgruppen mit dem Deck verbinden | `capture-fitout/achsenende.png` |

Der vorhandene Tripo-Fenstergang ist mit Wänden und Stirnrahmen eine lineare Einheit. Der 92 Einheiten lange Quergang braucht dagegen fünf freie landeseitige Durchlässe und drei freie Anschlüsse zur Stationsseite. Die freistehenden Originalmodelle für Solarpaneele, Tanks und Ringe enthalten keine durchgehende Stationsachse. Der Export ergänzt deshalb nur die für diese Geometrie erforderlichen Flächen und Träger. An beiden Diensträumen bleiben die Originalrahmen der Tripo-Gänge sichtbar. Die zusätzlich darüber gesetzten alten Rahmen wurden entfernt.

Die beiden kleinen Deckbrücken sind einzeln exportiert, greifen aber im Spiel an die Flächen des separaten Pad-Modells an. Der Blender-Test des isolierten Exports meldet diese zwei Brücken als frei liegende Teile und innere Kontaktflächen an den Baugruppen. Der Export enthält keine entarteten, koplanar überlagerten oder falsch orientierten Dreiecke. Die ausgeschnittenen Scans behalten offen endende Kanten und doppelte Vertices an UV-Nähten. Ein eingefallener UV-Bereich der Liege wurde lokal korrigiert. Der native Vergleich verwendet für beide Stände Godot 4.6.2, Forward+ über D3D12, 1600 × 900 und dieselben Kamerapositionen. Die Nachher-Aufnahmen wurden geöffnet und gegen den früheren Stand geprüft.

Vorher-Aufnahmen und Quellnachweise liegen unter `E:/sb-verification-20261203/sb_polisar_tripo_quellen_20261203/final-station/`. Nachher-Aufnahmen, Prüfprotokolle und `floor.log` liegen unter `E:/sb-verification-20261204/orch-polisar/`. Die Bodenprobe setzt im Test temporäre Kollisionsabfragen auf die geladenen sichtbaren Modelle. Alle 3812 begehbaren Hexzentren haben im neuen Stand eine Bodenfläche nahe der Gehebene. Vorher fehlte diese Fläche an 12 Hexzentren innen vor der Verwaltungstür. Die Produktionsszene besitzt weiterhin keine separate Kollisionsinstanz.

`maps/polisa_station.json` (`89042b843937ab59c7849a36048eb2133264287f8da9b68511f4b20b795c076d`), `polisar_pads_tripo.glb` (`7c0d92d1a81b2bdda8f9a5e4730dce2376c313798ef57cb94f41296392bb0975`) und das kompilierte Layout sind bytegleich zur Ausgangsrevision `7c994bf18`. Die laufende Kartenrevision bleibt `polisar_shops_extra`. Historische Karten wählen weiterhin ihre eigenen Szenen.

## Lokale Spielprüfung

- Vier strukturelle Godot-Verifier bestanden. Aktive Tripo-Module, vier Lobbytüren und sichtbarer Boden über allen 3812 begehbaren Hexzentren **29/0**, kleine Decks **22/0**, tatsächliche Station-Landekollision **43/0** und Ausstieg/Wiedereinstieg **10/0**.
- Reguläre Landung und Anwerbung am Globus **27/0**, Weg und Käufe in Infanterie und Rüstung **45/0**, regulärer Fußweg durch die drei übrigen Ladentüren **38/0**. Verwaltung mit Fußweg, Upload und Chipverbrauch **53/0**. Klinik mit Heilung im normalen Laufzeitbesitz und fünf historischen Kartenfingerprints **50/0**.
- Der reguläre Abholpfad hat den Rückflug, die Ankunft auf der Heimatbasis und Fortsetzen aus dem gespeicherten Teststand in **83/0** Prüfungen bestätigt. Die ältere Rundreiseprobe erreicht in beiden Revisionen die Landung und scheitert mit **12/1** an ihrer Erwartung zum Ausstieg. Gegenprobe der Basis in `C:/Users/bjoer/Pictures/Sternenbuergerchen-Orchestrierung-20261204/QA/Polisar-Rundreise-Basis-Wiederholung.log`.
- Der Win32-Fensterrahmen der finalen nativen Aufnahme lag von (−2400, 80) bis (−784, 1019), vollständig auf dem linken Monitor.
