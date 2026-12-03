# Polisar · Originale Tripo-Globuslobby

Die niedrigere und kompaktere Lobby aus `Lobby.fbx` ersetzt den bisherigen erzeugten Globus. Das Original aus einem zusammenhängend exportierten Mesh bringt Wände, Boden, vier markierte Türen, Sitze und den Globus mit. Der bestehende Rekrutierungspunkt bleibt in der Mitte der Lobby. Die Stationsfläche um die Lobby verbindet Landedecks und Shops weiterhin über die freien Wege.

## Abnahme

- Uniformer Originalmaßstab mit mindestens 2,10 m lichter Höhe in jeder Originaltür relativ zu einer 1,80-m-Figur. Der Raum bleibt zwischen den Shop-Schwellen und dem vorderen Stationsgang.
- Das Kollisionslayout folgt der exportierten Lobby. Eine Einheit kann an allen vier Türen passieren, den Globus umrunden und die Rekrutierung am bisherigen Ziel erreichen. Wände und Globussockel blockieren die Begehung.
- Der Kandidat hat eine eigene Karten- und Visualszene. Die ursprüngliche Klinikdarstellung bleibt für bestehende Checkpoints erhalten. Die gemeinsame Stationsbinärdatei bleibt für die parallele Gangintegration verfügbar.
- Native Aufnahmen aus dem gleichen Blickwinkel zeigen den alten und den neuen Raum. Lokale Laufzeittests prüfen die Geometrie, die Begehbarkeit und die Rekrutierung.

Grundlagen sind der [Stilguide](../../STILGUIDE.md), der [Grafikreferenzvertrag](../dev/graphics_reference_revision_contract.md), die vorhandene Klinik-Map und der Polisar-Rekrutierungsowner.

## Umsetzung und Reproduktion

Der Export `polisar_lobby_tripo.glb` nutzt das Original mit seiner Textur, unveränderten Proportionen und einem uniformen Faktor von 12,5. Das entspricht 12,49 × 12,41 Layout-Einheiten Grundfläche und 4,06 Layout-Einheiten Höhe. Alle Türen haben in der gemessenen mittleren Öffnung 2,50 Einheiten Breite und zwischen 2,62 und 2,66 Einheiten lichte Höhe. Bei 1,1632 Layout-Einheiten pro Meter liegen die Durchgänge rund 2,25 bis 2,29 m hoch. Die 1,80-m-Referenzfigur im Bild ist auf demselben Feldmaßstab skaliert.

`layout_original_lobby.json` dokumentiert Quellenhashes, Maßstab, Türen und die aus den Originaldreiecken abgeleiteten 134 festen Axialzellen. Der ursprüngliche Rekrutierungspunkt bleibt bei lokal (0, 10). Die separate Karte verwendet die gleichen Lande-, Handels- und Dienstmarker und hat 127 geänderte Kollisionszellen. Die ursprünglichen Klinikdaten und der aktive Kartenpfad bleiben für die Kombinationsarbeit erhalten. In der Gesamtszene die generierte `globe`-Möblierung aus der Struktur und Kollisionsberechnung auslassen, die Axialblocker aus den Lobbyfakten berücksichtigen und `original_lobby` an der neuen Visualszene aktivieren. `lobby_candidate_support` ist für die separate Probe mit der älteren Klinikstruktur vorgesehen.

```powershell
blender -b --factory-startup --python-exit-code 1 -P art/polisar_r09_20261114/build_tripo_lobby.py
python art/polisar_r09_20261114/build_tripo_lobby_candidate.py
godot --headless --path . --script res://scripts/tests/polisa_tripo_lobby_verifier.gd
$env:SB_POLISAR_TRIPO_LOBBY_OUTPUT = 'E:/sb-verification-20261203/polisar-lobby'
New-Item -ItemType Directory -Force $env:SB_POLISAR_TRIPO_LOBBY_OUTPUT
godot --path . --rendering-method forward_plus --rendering-driver d3d12 --resolution 1600x900 --script res://scripts/tests/polisa_tripo_lobby_verifier.gd
```

Das ZIP enthält `Lobby.fbx` und die unveränderte Originaltextur. Zwei Builds erzeugten bytegleiche Lobby-GLBs und identische Blockerzellen. Die separat erzeugte Teststruktur übernimmt den bestehenden Blender-Strukturgenerator. Ihre Binärserialisierung variiert zwischen Blender-Läufen. Der Manifestwert verweist auf den mit diesem Commit geprüften Export.

## Prüfstand

- Godot 4.6.2 akzeptierte beide Assets. Headless 21 bestandene Prüfungen. Nativ unter Forward+ und D3D12 bei 1600 × 900 bestanden 24 Prüfungen ohne Godot-Warnung oder Skriptfehler. [Vorher](../qa/polisar_tripo_globuslobby_20261203/lobby-before.png) · [Nachher](../qa/polisar_tripo_globuslobby_20261203/lobby-after.png)
- Die Runtime-TerrainRegistry findet Wege durch jede Originaltür und entlang beider Seiten des Globussockels. Der bestehende Rekrutierungszugang ermittelt neben dem Globus eine legale, von innen erreichbare Position. Die Aktion aus einer geflogenen Kampagnenmission folgt als separate Abnahme.
- Alle 18.451 Originaldreiecke sind im Export enthalten. Die technische Prüfung meldet aus dem Tripo-Mesh stammende koplanare Überlappungen, inkonsistente Kanten und drei UV-Flächen ohne Ausdehnung. Die visuelle Prüfung der nativen Kamera und der Blender-Ansichten zeigt den Originalraum mit allen vier Türen. Das Ausgangsmodell ist als Kandidat geprüft. Eine Mesh-Bereinigung mit Neuabnahme wäre eine weitere Modellrevision.
