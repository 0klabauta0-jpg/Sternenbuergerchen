# Polisar als zusammenhängende Tripo-Station

## Ziel und Grundlage

Die bisherige Polisar-Station kombiniert Tripo-Räume und Anlagen mit sichtbaren Zwischenflächen, Schwellenteilen, Achsträgern und Landedecks aus früheren Fassungen. Die Produktion soll den großen Tripo-Zentralraum und passende Tripo-Deck-, Verbindungs- und Achsenteile als zusammenhängende Anlage zeigen. Die vorhandenen fünf Tripo-Läden, Dienstgänge, Klinik, Verwaltung, Ringe, Solarflügel und Tanks werden anhand ihrer Anschlüsse und ihres Erscheinungsbildes beurteilt.

Die aus dem bisherigen Tripo-Raum weiterentwickelte 2D-Zielvorlage für die Lobby liegt unter `C:/Users/bjoer/Pictures/Sternenbuergerchen-Orchestrierung-20261204/Polisar-Zentralraum/Zentralraum-Tripo-Vorlage.png` (SHA-256 `1135885ad3f33f39e11e350b2606d67dee66bf86b0752f0b2f3db6db5012685a`). Der separate Tripo-Rohexport `Zentralraum-Tripo-Original.glb` (SHA-256 `9735ed6ca79c2123a9959fa114e923bec3485a2f397a7ce924a7873931f83a55`) zeigt einen Modellkandidaten. Der verwendete Spiel-GLB wird mit Maßbezug, Blickrichtung, Türen und Prüfsumme festgehalten.

## Modellanschlüsse

| Modul | Ursprung und Anschluss |
| --- | --- |
| Lobby | Y-up, +X ost, +Z zu den Landeflächen. Pivot mittig unter dem Globus auf Fußbodenhöhe. Zielgröße 21,63 × 21,49 WE um Stationsposition (0, 10), Bodenhöhe 0,04 WE. Vier freie Öffnungen mit mindestens 2,50 WE lichter Breite und 2,443 WE lichter Höhe. Der Globus bleibt im Zentrum. |
| Deck, Hub und Stege | Bodenoberseite y=0 im Bauteil. Quergang lokal x=−46 bis 46, z=21 bis 27,4641. Bestehende fünf Öffnungen zu den Landedecks und drei Durchgänge zur Stationsseite freihalten. Ein wiederholbares maßhaltiges Bodenstück ohne Einbauten und separat einsetzbare Rand- oder Stegstücke genügen für die Anpassung. |
| Achse und Auflager | X als Längsachse, Pivot auf der Mitte der Achse, Stationslage y=−2,2, z=24. Anschlussbereich x etwa −83 bis 83, funktionaler Querschnitt etwa 3,2 WE. Ringe bei x=±50, Solar und Tankgruppen etwa x=±74. Auflager können eigene Teile sein. |
| Landedecks | Pivot auf der Mitte der Aufsetzfläche. Erste Integrationsmaße sind 13,5 × 18,5 WE (M), 16 × 19 WE (L) und 8 × 6 WE (S). Klassen und Aufsetzzentren folgen dem Kartenlayout. Änderungen der Geometrie werden gegen Schiffshüllen und Bodenwege geprüft. |

Die Raummodelle tragen keine zusätzliche Laufzeitkollision. Der Kartencompiler schreibt die statischen Bewegungs- und Sichtblocker. Der Maßstab bleibt 1,1632 WE pro Meter. Bei der weiten Lobby bleiben hinter der Nordwand nominell 1,255 WE bis zur Rüstungstür. Beide Öffnungen müssen in x=0 fluchten. Im Süden schließt der zentrale Auslass an den Quergang an. West und Ost führen zur Versorgung und zur Fracht. Die vier alten Bank-Footprints überdecken Teile des neuen Grundrisses und werden im neuen Layout durch die vermessenen Raumhindernisse ersetzt.

## Kartenweg, Umfang und Abnahme

Neue Besuche verwenden nach der Abnahme weiter `polisa_visit` und `maps/polisa_station.json` mit einer neuen Layoutrevision. Laufende Besuche restaurieren die bisherige Karte mit ihrer Szene über den Registry-Fingerprint. Reise-, Versorgungs-, Service-, Navigations- und Checkpoint-Owner behalten ihre Zuständigkeit. Historische Spielstände können ihren Besuch im vorigen Stationsstand beenden.

- Tatsächlichen importierten Raum vermessen und sichtbare Sperren auf das feste taktische Hexraster übertragen. Die vier Türen und beide Wege um den Globus passieren. Die vorhandenen Marker für Handel, Dienste, Landung und Rückkehr erreichen.
- Im normalen Stationsbesuch anfliegen, landen, aussteigen, fünf Läden und Stationsdienste erreichen, wieder aufsitzen und abfliegen. Globe-Rekrutierung, Klinik und Verwaltungsupload laufen über ihre bestehenden Befehle.
- Durchgehende sichtbare Gehflächen in der geladenen Szene für jedes begehbare Stationshex prüfen. Die neue Szene zeigt nur die ausgewählten Tripo-Module und Spielbeschriftung.
- Aktuelle und historische Registry-Fingerprints prüfen und denselben nativen Kamerablick mit der vorherigen Station vergleichen. Der Produktionswechsel setzt geprüfte Deck-/Verbindungs- und Achsenmodelle voraus.

Betroffen sind Autoren und Blender-Prüfung unter `art/polisar_r09_20261114/`, die Karten- und Visualszene sowie `scripts/mission/field_scale_checkpoint_map.gd` und die gezielten Polisar-Verifier. Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikrevisionsvertrag](../dev/graphics_reference_revision_contract.md), [Hex-Grid-Vertrag](../dev/hex_grid_v1_contract.md), [bisherige Tripo-Station](POLISAR_AKTIVE_TRIPO_KARTE_2026_12_04.md) und [Original-Lobby](POLISAR_TRIPO_GLOBUSLOBBY_2026_12_03.md).

## Eingebaute Fassung

`polisa_visit` lädt aus `maps/polisa_station.json` den Stand `polisar_tripo_production` mit `polisa_station_tripo_production_visual.tscn`. Die neue Baugruppe instanziiert das Tripo-Bodenmodul, die modulare Achse mit abgeleiteten Streben und Auflagern, die auf die vorhandenen M-, L- und S-Anker angepassten Tripo-Landeflächen und die aus dem originalen Fensterflur geschnittenen Tripo-Geländer. Vier doppelt aufliegende raue Dreiecke wurden am Geländerausschnitt entfernt. Die Reimport-Prüfung meldet für das Geländer keine Fehler und behält die UV-Nahtduplikate der Vorlage.

Die fünf eingebauten Tripo-Läden, beide Fenstergänge, Tripo-Klinik, Verwaltung samt den Möbeln aus deren Originalscans, beide Ringe, Solarflügel und Tankgruppen kommen aus dem bisherigen Tripo-Bestand. Die neue Zentralhalle nutzt das größere Originalmodell mit dem Globus und vier auf Spielmaß bearbeiteten Türen. Die alten generierten Platten, Randkörper, Padmodelle und Achsstützen werden in dieser Version nicht geladen. An Achse, Decks und Pads übernehmen die Instanzen einen gemeinsamen gedämpften Materialton pro Quelle mit anisotropen Mipmaps. Die Tripo-Texturen bleiben vollständig erhalten.

| Tripo-Modul | Modell-ID | Eingebauter GLB / SHA-256 |
| --- | --- | --- |
| Zentralhalle | `01a24014-7613-7329-806a-64b9566068ef` | `polisar_lobby_tripo_large.glb` · `abdfdc99ea68b51f899f1c5cf791815ee97104fbae1a129555246b3b1e451d58` |
| Deck | `01a24019-3b7a-7943-a7df-4d6907bda83e` | `polisar_tripo_deck_tile.glb` · `0f17009e36a5a70b150a596e1236293eba7d9e5bcf9b7dac4a08fc02d5999d18` |
| Achse | `01a2401a-71bd-7586-8e10-75070b3fa24d` | `polisar_tripo_axle.glb` · `66b3f4503448d55aacf5328b340695eb88bc142a4faa0647ea394c8bb8419f8e` |
| Landepad | `01a2401c-4952-79ae-a918-21a532a9a47a` | `polisar_tripo_landing_pad.glb` · `5d6721e6cc16c7e26a7273235c8192daf35c1f9c4c8b5b07d0d526263a927534` |

Die vier Quelldateien liegen editierbar unter `art/polisar_r09_20261114/blender/`. Originale, separate Vorlagen, Modellmessungen, Modell-IDs und die Blender-Reimportprüfungen liegen im [Tripo-Quellenmanifest](<C:/Users/bjoer/Pictures/Sternenbuergerchen-Orchestrierung-20261204/Polisar-Zentralraum/Polisar-Tripo-Quellenmanifest.json>). Der Spielraum hat 21,633 × 21,495 WE Grundfläche und 29.882 Dreiecke. 265 lokale Axialblocker leiten sich aus seinen sichtbaren Raumdreiecken ab. Gegen die Altkarte ändern sich ausschließlich Bewegung, Sicht und Deckungswerte von 351 vorhandenen Hexen. 3.769 Hexe sind begehbar und verbunden. Die Karte behält alle Landestellen und übrigen Marker an ihren exakten Weltkoordinaten. Der Kandidat hat Karten-SHA-256 `b808d11e14545a2f7a903b7a8a5f6c4c2a28e04428351b33e48839200e1f1e09`. Laufende Besuche können die eingefrorene Karte samt alter Visualszene am Fingerprint `9fd58fb92bdb0f1dc70b1132e59ec515cbced23480a74154fc16b6ab4ba1a7ff` wieder laden.

## Reproduktion

1. `bake_tripo_production_lobby.py` mit Blender im Hintergrund und `-- --model Assets/curated/polisar_r09_20261114/polisar_lobby_tripo_large.glb --output <Lobby-Fakten.json>` aufrufen. Der Lauf prüft die vier Türquerschnitte und schreibt die aus den festen Dreiecken gemessenen Blocker.
2. `SB_POLISA_FIELD_SCALE`, `SB_POLISA_ADMINISTRATION`, `SB_POLISA_CLINIC`, `SB_POLISA_SHOPS` und `SB_POLISA_SHOPS_EXTRA` auf `1` und `SB_POLISA_TRIPO_PRODUCTION_FACTS` auf die Fakten-Datei setzen. `author_layout.py` und anschließend `build_candidate.py` erzeugen den Kartenentwurf unter `output/native_glut_maps/polisar_r09_20261114/tripo_production/`.
3. `build_tripo_production_accessories.py` in Blender erstellt die Ausschnitte des Tripo-Fenstergeländers und der Serviceeinrichtung. `assemble_tripo_production.py` setzt alle vorgesehenen Tripo-Bauteile als getrennte Modellinstanzen an die im Kartenlayout festgelegten Anschlüsse.
4. Nach Prüfung des Kartenentwurfs und der neuen Visualszene kann `SB_POLISA_ADOPT_FIELD=1` beim Compiler die Produktionskarte umschalten. Der Compiler verlangt zunächst alle Modellressourcen und den zum Lobby-Raster gehörigen GLB-Hash. Danach den regulären Kampagnenbesuch prüfen.

## Prüfung und sichtbarer Stand

- 28/28 Autorierungsprüfungen, 18/0 Schritte im Godot-4.6.2-Verifier. Die vier physischen Türöffnungen und alle 3.769 begehbaren Hexzentren haben in Godot freie Öffnungen beziehungsweise sichtbaren Boden. Das frühere Stationslayout lässt sich mit identischem Fingerprint und seiner bisherigen Visualszene restaurieren.
- Godot-Import der eingebetteten Tripo-Texturen, Fenster- und Geländerprüfung sowie ein kurzer Forward+-Vergleich mit D3D12 bei 1600 × 900. Fensterrahmen laut Win32 vollständig links (−2408, 49) bis (−792, 988). Die geprüften Ansichten liegen unter `E:/sb-verification-20261204/polisar-production/capture-active-final/`. Vorher-Ansichten liegen unter `E:/sb-verification-20261204/orch-polisar/capture-fitout/`.
- Die beidseitigen Tripo-Streben greifen nach der korrigierten Matrixreihenfolge in die Ringlager. Die Übergangsböden unter den Fenstergängen liegen tiefer als der Quergang und dessen Flächen übernehmen die Anschlussfuge. Nahe Oberflächen an einigen modellierten Kanten sind im Prüflog ausgewiesen. An den Pad-Markierungen sind im Nahblick kleine dunkle Texturartefakte des Tripo-Modells erkennbar.
- Die Szene meldet 521.503 statische Modelldreiecke vor LOD und 151 Meshknoten im Stationswurzelmodell. Unter der parallelen Last des laufenden Spiels wurde keine Bildzeitmessung durchgeführt.

- Reguläre Landung mit Hüllen-/Padprüfung **43/0**, Ausstieg und Wiederaufstieg **10/0**, Anwerbung mit tatsächlichem Weg durch die neue südliche Lobbytür **27/0**, zwei Ladeneinkäufe **45/0** und die drei anderen Ladenzugänge **38/0**.
- Klinik und sechs rekonstruierte frühere Kartenfingerprints **52/0**, Verwaltung mit echtem Gehweg und Chipupload **53/0**, regulärer Polisar-Abhol- und Rückflugpfad einschließlich Speichern und Fortsetzen auf der Heimatbasis **83/0**. Die älteren Varianten behalten ihre eigenen Grafikpfade.
- `polisa_tripo_production_verifier.gd` prüft die aktive Produktionsszene. `polisa_tripo_lobby_verifier.gd -- --archived-compact` prüft die zuvor aktive kompakte Szene anhand der gespeicherten Kartenversion. Die Protokolle liegen unter `E:/sb-verification-20261204/polisar-production/`.
