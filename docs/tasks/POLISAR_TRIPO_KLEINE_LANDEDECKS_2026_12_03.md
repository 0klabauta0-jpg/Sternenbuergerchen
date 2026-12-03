# Polisar · Kleine Landedecks aus dem Tripo-Original

## Ziel und Umfang

Die Landeflächen S04 bis S07 sollen aus dem vorhandenen Tripo-Modell `SpacePad.fbx` stammen. Deckmitten, Größe, Zugang und Kollisionskarte bleiben durch das bestehende Polisar-Layout vorgegeben. Die Landeflächen M01, M02 und L03 sowie die historischen Stationsfassungen behalten ihre bisherige Darstellung.

Die Tripo-Datei enthält Deckfläche, Verbindungssteg und einen geschlossenen Raumbaukörper. Der Raumbaukörper liegt beim Übertragen der Originalanordnung in der inneren Reihe im Stationsgang und bei der äußeren Reihe auf dem inneren Landedeck. Die Probe übernimmt daher das originale Deck einschließlich Markierung und Leuchten. Die vorhandenen offenen Übergänge verbinden die Decks weiterhin mit dem Stationsgang.

Grundlagen sind der [Stilguide](../../STILGUIDE.md), der [Grafikreferenzvertrag](../dev/graphics_reference_revision_contract.md) und die [Landetests für Polisar](POLISAR_LANDUNG_2026_12_03.md). Maßgebend bleibt das bestehende Klinik-Layout unter `art/polisar_r09_20261114/`. Die Visualszene darf keine neue Kollisions- oder Navigationsgeometrie registrieren.

## Abnahme

- Die Tripo-Decks nutzen exakt die vier vorhandenen S-Deckmitten und deren 8 × 6 Einheiten große Fläche.
- Originale Markierungen und Leuchten sind aus der Einsatzkamera sichtbar. Nichts ragt in die bestehenden Gangzugänge oder verdeckt die Schiffslandefläche.
- Die aktive Klinikdarstellung lädt den separaten Export. Historische Szenen verwenden weiterhin ihre eigene visuelle Variante. Die Karten- und Checkpoint-Identitäten bleiben erhalten.
- Blender-Prüfung, Godot-Import, Test der Stationsdecks und native Vorher-nachher-Aufnahmen dokumentieren die erreichte Abnahme.

## Umsetzung und Reproduktion

`source/spacepad_tripo_original.zip` enthält die ursprüngliche FBX-Datei und ihre 93 Texturen. Das Manifest hinterlegt die SHA-256-Werte von Quelle, Archiv, Layout und Export sowie die übernommenen 22 ursprünglichen Teilmeshes. Der Blender-Builder richtet die originale Markierungsebene auf die vorhandene Landehöhe aus und instanziiert das Deck auf S04 bis S07. Er exportiert die bestehenden M-/L-Flächen und Übergänge zusammen mit den vier Originaldecks in `polisar_pads_tripo.glb`. Die Klinikszene aktiviert das Modell über `tripo_small_pads`. Das bestehende Klinik-GLB und die übrigen Stationsszenen bleiben verfügbar.

```powershell
blender -b --factory-startup --python-exit-code 1 -P art/polisar_r09_20261114/build_tripo_small_pads.py
$env:SB_POLISAR_TRIPO_PAD_OUTPUT = 'E:/sb-verification-20261203/polisar-pads'
godot --path . --rendering-method forward_plus --rendering-driver d3d12 --resolution 1600x900 --script res://scripts/tests/polisa_tripo_small_pads_verifier.gd
```

Für einen rein funktionalen Prüflauf `--headless` verwenden und `SB_POLISAR_TRIPO_PAD_OUTPUT` auslassen. Der Verifier erzeugt Checkbilder, wenn der Ausgabeordner gesetzt ist.

## Befunde

- Blender 5.1.1 exportierte in zwei Builds dieselbe GLB-Datei. Der Reimport prüfte das wiederverwendete Deck mit 2.831 Dreiecken auf schwebende Geometrie, deckungsgleiche Flächen, Normalen und nicht-mannigfaltige Kanten. Die 22 ursprünglichen Materialgruppen verwenden jeweils eigene Texturen und UV-Inseln. Ihre UVs dürfen sich materialübergreifend überschneiden.
- Godot 4.6.2 meldete 22 bestandene Prüfungen im Headless-Lauf und 24 bestandene Prüfungen in Forward+ über D3D12 bei 1600 × 900. Der native Vergleich zeigt weiße Landekreise, die erkennbaren gelben Leuchten und freie vorhandene Zugänge. [Vorher](../qa/polisar_tripo_small_pads_20261203/small-pads-before.png) · [Nachher](../qa/polisar_tripo_small_pads_20261203/small-pads-after.png)
- Der Verifier für die tatsächliche Stationskollision meldete null Fehler. Die Kollisionskarte `maps/polisa_station.json` hat weiter den Git-Blob `217e7760a394094ddfc34cb44cc3e1bb95526567`. Die Karte und beide Klinik-Layoutdateien stimmen bytegenau mit der Ausgangsbasis überein.
- Der originale geschlossene Baukörper braucht einen anderen Standort. Die jetzigen Übergänge messen drei Einheiten in der Breite und etwa 2,66 Einheiten in der Länge. Eine spätere optische Übernahme von Bestandteilen des Originalstegs müsste sich in dieses Maß und in die offenen Zugänge einfügen. Die zusätzlichen Materialflächen wurden hier funktional und visuell geprüft. Framezeiten wurden in dieser Probe nicht erhoben.
