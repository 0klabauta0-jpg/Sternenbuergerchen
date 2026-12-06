# Heimatbasis: Schläfer im Pod, Wege bis an die Türen, Gebäude ans Landepad (06.12.2026)

## Ziel / Problem
Playtest der exe (Stand 0c4a4030f), Kampagnen-Heimatbasis:
1. Schlafende Figuren im Pod-Schlafraum stecken mit dem Kopf im Bett und in der Wand.
2. Die Wege enden vor den Türen statt bündig an ihnen.
3. Das Lagerhaus (Lager/Werkstatt) soll um 90° gedreht werden.
4. Die Tankstation soll näher ans Landepad.
5. Der Frachtaufzug soll näher ans Landepad.

## Ursache
- Schläfer: Die Bettdaten der Pod-Betten (`maps/base_interior_navigation.json`, `beds`) nennen die Bettmitte als `sleep_plane`. Der Drehpunkt der Figur liegt aber an den Füßen. Die Pose (`rotation.z = 90°`) legt den Kopf nach −x, also läuft die ganze Figurlänge von der Bettmitte in Richtung Kopfwand: Kopf im Kopfteil und in der Wand.
- Wege: `FrontierArtDressing.build_homebase_paths` beginnt an den alten Türfeldern (`interiors.door_grid`) des ausgetauschten Habitats und der alten Halle. Die neuen Modelle (Pod, Lager/Werkstatt) haben ihre Türen woanders; die Pod-Tür liegt rund 0,9 Einheiten weiter nördlich, das Lagertor liegt an einer ganz anderen Seite.
- Lager, Tank, Frachtaufzug: reine Layoutdaten in `data/visual/structure_model_overrides.json`.

## Umfang
- Liegepose aus der Bettgeometrie herleiten: Kopf ans Kopfende, Körper mittig auf der Matratze, Höhe auf der Matratzenoberkante.
- Wege lesen die Türlage der aktiven Gebäudemodelle (gleiche Quelle wie das Modell), nicht mehr die alten Türfelder.
- Lager/Werkstatt drehen, Tank und Frachtaufzug näher ans Landepad; Sperrrechtecke und Terminals mitführen.

## Nicht-Ziele
- Keine neuen Modelle, keine Änderung an Figurenvorschau/Paperdoll (parallele Sitzung).
- Keine neue Navigation der Wege (Wege bleiben reine Dekoration).

## Relevante Dokumente
`STILGUIDE.md` (Eingang am Feld ausrichten), `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/model_scale_contract.md`.

## Akzeptanzkriterien
- Kopf und Körper jedes Schläfers liegen innerhalb der Bettfläche und unterhalb der Wandflucht, ohne zu schweben.
- Jedes Wegende liegt höchstens wenige Zentimeter vor seiner Tür.
- Keine Gebäudeüberlappung, Landepads und Anflug bleiben frei.
- Vorher-Nachher-Bilder 1920×1080 bei gleicher Kamera: Schlafraum nah, Basisübersicht.

## Betroffene Dateien
- `scripts/meta/homebase_sleeper_pose.gd` (neu): Liegepose als eine Quelle für Basis, Verifier und Bildsonde. Pod-Betten: Fußdrehpunkt eine halbe Figurlänge vor der Matratzenmitte Richtung Fußende, Höhe = Matratzenoberkante + Abstand der Liegeseite aus den gestellten Knochen.
- `scripts/meta/explorable_homebase.gd`: nutzt die Liegepose, misst die Figur einmal (`_sleeper_dims`).
- `scripts/meta/structure_model_blocking.gd`: `entry_transform`, `model_point`, `entrances` (Türen aus `entrance_model` der Modelle) und Bettdaten aus dem Modell (`bed_model`, `bed_top_model`, `bed_head_yaw_model`).
- `scripts/meta/structure_model_overrides.gd`: Platzierung über `entry_transform` (gleiche Rechnung wie Türen und Betten).
- `scripts/terrain/frontier_art_dressing.gd`: Wege beginnen an den Modelltüren und laufen 0,8 m gerade nach außen.
- `data/visual/structure_model_overrides.json`: Pod-Betten und -Tür, Lager 90° gedreht (Tor nach Süden), Tank quer zwischen den Pads, Frachtaufzug an die Ostkante von PAD 02 südlich der Rampe, Sperrrechtecke und Terminals nachgeführt.
- Tests: `basis_schlaefer_wege_verifier.gd` (neu), `basis_schlaefer_wege_capture_probe.gd` (neu), `structure_model_overrides_verifier.gd` und `base_real_personnel_geometry_verifier.gd` (lesen Tore aus `entrances`).

## Lokale Prüfung
Kriterien-Verifier `basis_schlaefer_wege_verifier`, Nachbarn `structure_model_overrides_verifier`, `base_real_personnel_geometry_verifier`.

## Ergebnis
- `basis_schlaefer_wege_verifier` 81/0; Gegenprobe auf dem alten Stand 67/8 (Kopf bei x 10,42 über Kopfteil und Wand, keine Modellbetten, Wege ohne Eingang).
- `structure_model_overrides_verifier` 154/0 (vorher 154/0; Pad-Abstand 0,5 statt 1,0 m, Deck und Rampe getrennt geprüft).
- `base_real_personnel_geometry_verifier`: vorbestehend rot, 323 Fehler vorher wie nachher, kein neuer, keiner weggefallen.
- Bilder 1920×1080 bei gleicher Kamera (Schlafraum nah, Basisübersicht, Türen nah) im Notizordner der Sitzungsgruppe, `basis_schlaefer_wege/*_vorher.png` und `*_nachher.png`.

## Risiken / offene Punkte
- Kein langer Spiel-Lauf; Schlaf- und Wegebild im Playtest der exe bestätigen (Entscheidung beim Nutzer).
- Ob die Schläfer mit Gesicht nach oben oder unten liegen, ist nicht geprüft (Liegeseite unverändert).
- Altpfad ohne Hex-Container (`base_capacity_layout.gd`): Wohncontainer-Kopien übernehmen weiter die Pod-Betten des alten Habitats; dort gilt die neue Pose nicht geprüft.
- `base_real_personnel_geometry_verifier` bleibt vorbestehend rot (323).
