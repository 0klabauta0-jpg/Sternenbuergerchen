# Polisar · Originale Waffen- und Rüstungsläden

## Ziel und Umfang

Die beiden bestehenden Ladenplätze für Infanterie und Rüstung erhalten Björns Waffen- und Rüstungsläden aus Tripo Studio. Eine Person soll aus dem Globusraum durch jede echte Tür eintreten können. Sichtbare Wände und Möbel benötigen die dazu passenden Sperrflächen. Handel und Ausrüstung verwenden weiterhin die vorhandenen Stationsdienste.

Die beiden Räume bleiben auf ihren bisherigen Grundflächen. Globusraum, Landedecks, Verwaltung, Krankenstation und Achse werden separat bearbeitet. Die ursprünglichen FBX-/GLB-Quellen bleiben im lokalen Modellbestand erhalten.

## Grundlagen und Abnahme

Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikreferenz- und Revisionsvertrag](../dev/graphics_reference_revision_contract.md), [Hex-Vertrag](../dev/hex_grid_v1_contract.md), [Krankenstation](POLISAR_KRANKENSTATION_2026_12_03.md) und die bestätigte Originalansicht `originale-quelle-uebersicht.jpg`, Modelle 4 und 5.

- Vorhandene Tripo-Quellen mit ihrer Ladenansicht zuordnen. Maße, Ausrichtung, Öffnung und technische Befunde der Blender-Exporte dokumentieren.
- Die Öffnungen bei 1,1632 Welteinheiten/m am Spielmaß messen. Bodenpfad, reale Wand- und Möbelbelegung und erreichbaren servicefähigen Innenraum prüfen.
- Die normale Polisar-Karte lädt die beiden Modelle und behält die bisherigen Dienste. Vorherige laufende Besuche können mit ihrem alten Kartenstand fortgesetzt werden.
- Native Spielansicht und Türaußenansicht prüfen. In einem echten Besuch mit normal gelandeter Besatzung einen Fußweg in beide Läden und eine reguläre Stationsaktion belegen.

Betroffen sind zwei Modellquellen und Exporte, die abgeleitete Polisar-Kartenversion, Stationsdarstellung und Kartenhistorie. Die Freigabe des sichtbaren Ergebnisses durch Björn bleibt ein eigener Schritt.

## Einbau und Nachweis

- Original 4 stammt aus `Assets/Trip/shop_waffen/shop_waffen.glb`, Original 5 aus `Assets/Trip/shop_ruestung/shop_ruestung.fbx`. Quellhashes und abgeleitete Sperrzellen stehen in `original_shop_modules.json`. Die vorhandenen Plätze bleiben bei X −16 und 0 sowie Z −10. Beide Modelle erhalten an Z −2 eine freie Öffnung mit mindestens 4,10 × 2,44272 Welteinheiten, etwa 3,52 × 2,10 m. Fünf waagerechte Positionen auf drei Höhen wurden je Öffnung mit Strahlen geprüft.
- Die ursprüngliche Fachöffnung in der Rüstungsrückwand erhält eine kleine matte Rückwand hinter den Auslagen. Die begehbare Fläche und die Sperrzellen bleiben dadurch gleich. Die Kartenansicht auf 1.920 × 1.080 Pixeln zeigt beide Türen, Regale, Ladentische und die korrigierte Beschriftung.
- Der Offline-Kompilierer prüft 28 Bedingungen. Von 6.320 vorhandenen Kartenfeldern ändern sich 224 im Bereich der beiden Räume. Alle 4.018 betretbaren Felder sind vom bestehenden Handelsknoten aus erreichbar. Die Koordinaten und Marker der bisherigen Funktionen sind identisch.
- Im isolierten Kampagnenprofil startet die Crew an der Heimatbasis, fliegt über den regulären Orbit an, landet auf Deck 01 und geht durch beide neuen Öffnungen. Die Simulation protokolliert die Türschwellen (27, −83) und (43, −83), jeweils sieben beobachtete Wegzellen ab Vorplatz. Der normale Verkauf bucht je eine Pistole und einen Rucksack auf den Stationslift und zieht den Kaufbetrag ab. Der direkte Kauf der Leichtrüstung bleibt bei fehlender Blaupause gesperrt.
- Der native Lauf über die Stationsmenüs mit Mausereignissen prüft zusätzlich Wände, Tresen, beide Durchgänge und zeichnet den Besuch der geladenen Spielfigur auf. Windows/Forward+ mit D3D12 meldet 47/0, der passende Headless-Lauf 45/0.
- Vier ältere Feldstände rekonstruieren ihre vollständigen Registry-Fingerprints, ihre bisherige Szene und den gemeinsamen Kartenursprung. Aktueller oder unbekannter Fingerprint sowie fremde Karten-ID und fremder Pfad fallen nicht irrtümlich auf einen historischen Stand zurück. Prüflauf 23/0.
- Blender bereinigte doppelte Punkte, Geometrie ohne Flächen und degenerierte UV-Dreiecke. Der Quellencheck meldet weiter koplanare Teilflächen sowie uneinheitliche Winding-Kanten an den Tripo-Modellen. Vier getrennte Ausstellungsdetails im Rüstungsshop fallen beim Distanzcheck auf. Native Vorder- und Spielwinkel zeigen in diesem Bereich zusammenhängende Ladeneinbauten und saubere Kanten des Durchgangs. Die Originaltexturen bleiben erhalten und verwenden je Teil ein eigenes Material.

## Reproduktion

1. `build_original_shops.py` in Blender 5.2.3 im Hintergrund aufrufen. Nach `--` das lokale Verzeichnis `Assets/Trip` mit den Originaldateien übergeben.
2. `SB_POLISA_FIELD_SCALE`, `SB_POLISA_ADMINISTRATION`, `SB_POLISA_CLINIC` und `SB_POLISA_SHOPS` auf `1` setzen. Zuerst `author_layout.py`, dann `build_candidate.py` mit Python und `build_station.py` mit Blender ausführen. Für die aktive Karte beim Kartencompiler zusätzlich `SB_POLISA_ADOPT_FIELD=1` setzen.
3. Godot 4.6.2 frisch importieren. `scripts/tests/polisa_original_shops_verifier.gd` mit dem isolierten Testprofil ausführen. Ohne `--headless` und mit `-- --capture` werden die regulären Menüs mit nativen Mausereignissen bedient und die Shopansichten aufgezeichnet.
