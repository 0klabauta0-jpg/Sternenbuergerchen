# Polisar · Originalmodelle an der Stationsachse

## Ziel und Umfang

Die sichtbare Ausstattung an den Achsenenden soll Björns bereits vorhandene Stationsbausteine verwenden. Die Katalogbilder zeigen eine Gruppe stehender Tanks und mehrere Außenmodule. Die Zuordnung erfolgt nach der sichtbaren Form. Die Quellen aus `Assets/Trip` bleiben im Original erhalten.

Der erste Schritt betrifft die dekorative Ausstattung am bestehenden Querträger. Das Polisar-Layout führt weiterhin Ursprung, Achse, beide Ringe, Docks und Spielzellen. Landedecks, Gang, Türen, Stationsdienste und Logik für laufende Besuche gehören nicht zu diesem Schritt. Die historische Kartenansicht behält ihre eigene Visual-Scene.

## Grundlagen und Abnahme

Grundlagen sind [Stilguide](../../STILGUIDE.md), [Grafikreferenz- und Revisionsvertrag](../dev/graphics_reference_revision_contract.md), [Polisar-Landung](POLISAR_LANDUNG_2026_12_03.md) und [Krankenstation](POLISAR_KRANKENSTATION_2026_12_03.md). Die neue Platzierung nutzt die Maße der Achse in `art/polisar_r09_20261114/layout_clinic_compiled.json`. Die Kartendatei und alle bekannten Registry-Fingerprints werden verglichen.

- Vorhandene Tripo-Quellen mit den Katalogbildern vergleichen und die konkrete Auswahl mit SHA-256 festhalten.
- Anschlussfläche, Ursprung, Ausrichtung, Platzierung und Kontur der tatsächlichen Godot-Modelle messen. Die Modelle dürfen Wege, Ringlauf und Dockzugänge nicht verdecken.
- Aktive Karte und historische Varianten prüfen. Native Aufnahmen vor und nach der Änderung verwenden dieselbe Kamera und dasselbe Licht.
- Betroffen sind die Stationsdarstellung, aufbereitete Modellressourcen, ein reproduzierbarer Export und die gezielte Prüfung. Die Nutzerabnahme des Bildes bleibt offen.

## Auswahl der Originale

| Baustein | Nachweis | Lokale Quelle |
|---|---|---|
| Drei stehende Tanks in Türkis, Orange und Türkis auf einer Konsole | Form und Farbreihenfolge entsprechen Katalogbild 1, Reihe 8 links. FBX und vorhandener GLB führen die Tripo-Objekt-ID `789bed70-38bf-43be-8380-a611669a5297` und je 4.128 Dreiecke. | `C:/dev/SternenBuergerchen/Assets/Trip/Treibstofftank/Treibstofftank.fbx`, SHA-256 `46246798c643ac912f0f2c89d88f1f2a5274b769279a82a6d0f001586cffde9e` |
| Solarpaneele mit rundem Wellenanschluss | Das lokale Modell zeigt zwölf Paneele auf einem Sparren. Die runde Kappe und der schmale Umriss treffen die sichtbaren Merkmale des dünnen Katalogbilds in Reihe 4 rechts. Die Titel waren im Screenshot ausgeblendet. | `C:/dev/SternenBuergerchen/Assets/Trip/Solar-space/Solar-space.fbx`, SHA-256 `33c91b1fffcaab791d9042d9bbcf516233429527489f850c9e736cbed0926711` |

Der horizontale Drucktank in Reihe 5 links entspricht `Assets/Trip/Fuel-tank-space/Fuel-tank-space.fbx`. Der eigentliche Gang liegt unter `Assets/Trip/Ganggerade/gang_fenster_red.glb`. Katalogbild 1 hat SHA-256 `81c71e5b53cfd3f06161dfc901a5e5cc17333b7b97f8447465676ab5c18ed432`. Die geöffnete Katalogminiatur belegt keine separate Isolator-Datei.

## Import und Einbau

Der stehende Tank verwendet den vorhandenen `art/tripo_models_20261124/basis_treibstofftank_01.glb` (SHA-256 `89dae13eb6813a26b6dece1015602e28e280c070e2c4633ed107bbc8b1121775`). Zwei Gruppen stehen auf Haltern beidseits der Welle. Ihre Maße betragen je 12,99 × 10,67 × 7,78 Kartenebeneneinheiten (X, Höhe, Z). Die Pivots liegen bei (74, −5,8, 16) und (74, −5,8, 32).

Blender 5.2.3 exportiert die Solaranlage mit dem Pivot im äußeren Ende der runden Kappe. Sechs schmale Querhalter schließen die Spalte zwischen Rahmen und Sparren. Die editierbare Quelle liegt in `art/polisar_r09_20261114/blender/polisar_solar_space.blend`, der Import in `Assets/curated/polisar_r09_20261114/polisar_solar_space.glb` (SHA-256 `6995e8b179214f707ba3806affed1a71e967a27b2a088fa97d2a921c8c633513`). Die Pivots sitzen bei (−74, −2,2, 22,72) und (−74, −2,2, 25,28). Beide Sparren laufen 28,72 Einheiten entlang ±Z von der X-Achse weg. Der Export lässt sich mit `build_axis_solar.py` reproduzieren, wenn die lokale FBX hinter `--` übergeben wird.

Die aktuelle Klinikszene schaltet die Originalmodelle für beide Achsenenden ein. Das Kartengitter, der Feldursprung, die Stationsdienste und vorhandene Landedecks verwenden weiterhin den bisherigen Karteninhalt. Der exakte aktive Karten-SHA-256 lautet `41891903c75a95ee34c04fedd90715dc8018b46faf04b0948a78c2b916ae1c32`, der Registry-Fingerprint lautet `792c01c636fa49dd02f49add0d228389f9657b745f937dbc72e060c2ff45fd72`. Die drei referenzierten älteren Spielstände behalten ihre physische Karte und bisherige Achsendarstellung.

## Prüfbelege

- Vergleich der aktiven Karten in Godot 4.6.2 Forward+ mit D3D12 und 1920 × 1080 Aufnahmeauflösung. Gesamtansicht, Tankseite und Solarflügel haben jeweils dieselbe Kamera und dasselbe Stationslicht. Die Originalformen sind erkennbar. Ringe und Dockköpfe bleiben frei. Die native Nachheraufnahme meldete keine Fehler oder Warnungen. Lokale Dateien unter `E:/SternenBuergerchen-polisar-axis-qa-20261203/before-clean` und `E:/SternenBuergerchen-polisar-axis-qa-20261203/after`.
- Geometrie, Pivots, Freiräume und historische Registry-Fingerprints 21/0. Stationskollision 43/0, Bodenausstieg und Wiederaufstieg 10/0. Protokolle im gleichen Prüfverzeichnis.
- Solar-QA 9.787 Dreiecke, zwei Materialien, eine UV-Map, keine Fehler bei 0,00001 Quellen-Einheiten Prüftoleranz für koplanare Flächen. UV-Überlagerungen durch untexturierte Querhalter und die Pivotlage in der Kappe sind beabsichtigt. Der bestehende Tank-GLB übernimmt zwei UV-Sliver und bei gleicher Toleranz ein nahes koplanares Dreieckspaar aus der Vorlage. Diese Stellen fallen in der Stationsaufnahme nicht auf. Die vier dekorativen Modelle erhöhen die Dreiecksanzahl. Importierte LODs sind aktiv, native Bildzeiten wurden nicht gemessen.
