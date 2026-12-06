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
Siehe Commit; Kern: `scripts/meta/explorable_homebase.gd`, `scripts/terrain/frontier_art_dressing.gd`, `data/visual/structure_model_overrides.json`, neuer Verifier unter `scripts/tests/`.

## Lokale Prüfung
Kriterien-Verifier `basis_schlaefer_wege_verifier`, Nachbarn `structure_model_overrides_verifier`, `base_real_personnel_geometry_verifier`.

## Risiken / offene Punkte
- Kein langer Spiel-Lauf; Wege-/Schlafbild im Playtest der exe bestätigen.
