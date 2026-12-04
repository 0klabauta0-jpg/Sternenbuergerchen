# Quaternius-Animationen auf den vier Einsatzfiguren

## Ziel und Umfang

Die Quaternius-Bibliotheken UAL1 und UAL2 auf Anzug, leichter, mittlerer und schwerer Tripo-Rüstung überprüfen. Die sichtbaren Spielzustände verwenden die vorhandenen Bewegungs-, Anschlag- und Vitaldaten. Die Rohclips dienen im Retarget-Test als Vergleich. Für einzelne Katalogaktionen ohne Anbindung wird keine neue Spielaktion eingeführt.

## Akzeptanz

- Alle verfügbaren Quaternius-Clips an die vier echten Skelett- und Skin-Importe binden und Stichproben abspielen.
- Im normalen Figurenpfad die erreichbaren Clips mit unbewaffneter Figur, Kompaktwaffe und Standardgewehr prüfen. Lauf, Hockgang, Anschlagvarianten und die Wechsel der Fortbewegung auf Sohlenkontakt, Facing, Griff, Waffenlage und sichtbare Sprünge prüfen.
- Die Einsatzkarte und den Polisa-Pfad getrennt ausweisen. Bei einem Fehler Rüstung, Ausrüstung, Aktion und Kartenpfad nennen.
- Die belegten Steh-, Geh- und Gehanschlag-Posen erneut prüfen. Die bestehende Figurenvorschau bleibt eine A-Pose.

## Verträge und betroffene Dateien

[Figurenrotation und Waffenanker](../dev/unit_facing_visual_contract.md), [Grafikrevision](../dev/graphics_reference_revision_contract.md), [Stilguide](../../STILGUIDE.md), [UAL-Retargeting](../figuren/retarget_test_20261128.md), [Hocke](FIGUREN_HOCKE_BODENKONTAKT_2026_12_03.md), [Griff](FIGUREN_VORSCHAU_WAFFENGRIFF_2026_12_03.md).

Betroffen sind die bestehenden visuellen Quaternius-Clipkopien und deren Höhenprofile in `data/visual/personnel_tripo_soldiers.json` sowie ihr Verifier. Der Simulationszustand bleibt bei SimulationRoot und den vorhandenen Command- und Statusverträgen.

## Lokale Prüfung und offene Punkte

Godot 4.6.2 in einem isolierten Profil. Die geometrischen Prüfungen verwenden den importierten Skin in den Originalkarten und im deterministischen Übergangsprüfstand.

## Umsetzung

Quaternius UAL1 liefert die Grundclips im taktischen Figurenpfad. UAL2 gehört zum Retarget-Katalog. Die Quaternius-Dateien sind CC0. Der aktive Gewehranschlag verwendet `gewehr_zielen_02_motion.glb`. Die drei vorhandenen Tripo-Bewegungsimporte hatten Augen- und Kieferspuren ohne passenden Knochen in allen vier Spielrigs. Die Godot-BoneMaps entfernen sie beim Import. Die vier vorhandenen GLB-Figuren und ihre Gewichte waren die Messbasis.

Die Einsatzansicht kalibriert die niedrigsten verformten Geometriepunkte in Jog, Hockgang, Pistolen- und Gewehranschlag sowie beim Zusammenbrechen. Der Jog behält seine Flugphasen mit 28 % der unkalibrierten Höhe. Die letzte Höhenprobe des einmaligen Todesclips bleibt bis zum nächsten Zustand gesetzt. Stand und Gehen verwenden ihre eingemessenen Kurven. Die abgeleiteten Kampfclips übernehmen die Höhenkurve der jeweiligen Beinanimation.

Beim Umschalten zwischen Clips mit gleicher Beinanimation bleibt die Schrittphase erhalten. Der AnimationMixer mischt auch den Oberkörper. Die Waffenpose wird während des Mischens weder direkt auf die Knochen gesetzt noch auf die Ruhepose zurückgesetzt. Zwischen zwei bodengebundenen Clips können die gemischten Beindrehungen den Stiefel weiter strecken als beide Einzelposen. In diesen 0,15 Sekunden hebt der Visualpfad die Figur anhand von 12 bis 18 gewichteten Punkten der verformten Stiefel an, soweit sie unter ihrer Auflage liegen. Die Punkte stammen aus der importierten Meshoberfläche der jeweiligen Rüstung. Sie werden bei der Modellinitialisierung einmal je Figurentyp zu Skin-Stützpunkten aufgelöst. Die Berechnung braucht keine Geometriesuche während der Animation.

## Abnahme auf den Karten

Für beide Karten echte Figuren in den autoritativen Hex-Owner aufgenommen und Halte- und Bewegungsbefehle durch `SimulationRoot` an die reguläre 3D-Ansicht gesendet. Die Todeszeile setzt über `TestUnit.apply_damage` den Vitalzustand des Prüflings auf Down und prüft das Ende des einmaligen Clips. Die Anschlagfälle setzen den vorgesehenen Befehlszustand `aimed`.

| Kartenpfad | Rüstungen und Ausrüstung | Befund |
| --- | --- | --- |
| `maps/satellite_crash_site.json`, Aschental bei Hex (5, 16) | Anzug, leicht, mittel, schwer. Je Gewehr, Kompaktwaffe und unbewaffnet | 132/132 Zustände. Mündungsrichtung im Anschlag 0,951–1,000 relativ zur Körperachse |
| `maps/polisa_station.json`, Polisa bei Hex (7, −55) | Anzug, leicht, mittel, schwer. Je Gewehr, Kompaktwaffe und unbewaffnet | 132/132 Zustände. Mündungsrichtung im Anschlag 0,883–1,000 relativ zur Körperachse |

Pro Waffe und Rüstung geprüft sind Stehen, Bereitschaft, Standanschlag, Gehen und Joggen jeweils mit und ohne Anschlag, Hockgang mit und ohne Anschlag, schneller Hockgang im Anschlag, stationäre Hocke mit und ohne Anschlag und Down. Unbewaffnet gilt die Matrix für Stehen, Bereitschaft, Gehen, Joggen, Hockgang, stationäre Hocke und Down. Im mittleren Gewehranschlag ist zusätzlich die Auflage der Stützhand gemessen. Bewaffnete Kartenstichproben zeigen jeweils zwei bis drei rechte Fingerflächen in weniger als 10 mm Entfernung zum Griffstück.

Bei 88 Übergängen mit 60 Simulationsbildern pro Sekunde sank die höchste gemessene Drehung der Waffenhand zwischen zwei Bildern von 179,0° auf 19,0°. Der größte vorübergehende Bodendurchtritt fiel von 26,7 cm auf 1,0 cm. Beim Wechsel aus dem Hockgang in die stationäre Hocke mit Anschlag lag der tiefste Punkt der schweren Variante im Vergleich ohne Übergangsstützung 13,4 cm unter der Ebene. Mit den Stützpunkten liegt er dort 0,34 mm darunter. Die finale Down-Pose liegt in beiden Karten auf allen vier Rüstungen innerhalb von 10,5 mm zur Auflage.

## Clip-Inventar, Quellstand und Belege

120 UAL1-Clips und 134 UAL2-Clips je Rüstung gebunden und an drei Phasen abgespielt. In der Mitte wurden verformte Meshkoordinaten auf endliche Werte geprüft. Zusammen mit den drei Tripo-Gewehrclips sind das 1.028 Clip-Rig-Paare. Das zählt die Bibliotheksclips einschließlich der Quellen der 17 Katalogzuordnungen. Fahren, Springen, Interagieren und Nahkampf sind im taktischen Figurenresolver keine ausgewählten Laufzeitzustände. Für diesen Task wurden keine Aktionen dafür hinzugefügt. Die Ausrüstungsvorschau zeigt weiter ihre eigene A-Pose.

Lokale Belege im isolierten Worktree unter `output/rig-profile/` einschließlich `real_maps.gd`, `real-maps-final-console.log`, `transitions-console.log`, `transitions-fixed-console.log` und `transitions-ground-console.log`. Die reproduzierbaren Godot-Verifier liegen unter `scripts/tests/`. Der Kartenlauf prüft den realen Karten-/Command-/Visualpfad in einer kontrollierten Belegung. Er ersetzt weder eine vollständige Landung und Rückreise im Kampagnenmenü noch eine native Bildprüfung aller Rüstungen und Übergänge. Andere Ausrüstungsmodelle wurden im bestehenden Katalogtest stichprobenartig geprüft. Die Detailmatrix der Hände umfasst die Kompaktwaffe und das Standardgewehr.

Die native D3D12-Aufnahme auf Polisa verwendet die schwere Rüstung mit Standardgewehr im Standanschlag, Jog und Hockgang mit Anschlag. Aus der schrägen Aufsicht bleiben die Figur, das Gewehr und die Auflagebereiche sichtbar. Referenzen liegen in `output/rig-profile/native-roaming/Godot/app_userdata/Sternenbuergerchen/polisa_station_*_detail.png`. In den beiden Anschlägen ist die Stützhand am vorderen Gewehr erkennbar. Einzelbilder können kleine zeitliche Abweichungen nicht belegen. Die Fensterprüfung im selben Belegordner meldet den Rahmen vollständig links (x −2400 bis −784).

| GLB | SHA-256 |
| --- | --- |
| `soldat_suit_01.glb` | `63f988fdf7cd2a4e9d90ea2ab1c68792fa8ec218c9a01e4eb9f8f6dec925649d` |
| `soldat_light_01.glb` | `9c321fe2b85b11349cdb3cd81b389033183d920ce1e4e86a71762f462db0b132` |
| `soldat_medium_01.glb` | `3e3582b7e4c44a3d08680683df235fd7d1c05de686d1104ecb83b7993d23a8e7` |
| `soldat_heavy_01.glb` | `929f94a162c1a6094e2cc97345e79ef6b8933d908c0b9eeab99c4ba51379170f` |
| `UAL1.glb` | `d1cb4537efa4c06a953ca951e5935062f88c2580ac68e45045592d587bddb43d` |
| `UAL2.glb` | `ad3ae049c7d3d4846133b59dba6218fdabebe05d3aec646caef6665f6c540684` |
| `gewehr_zielen_motion.glb` | `d65fd3c662fb0653f4f4554ff294cbc6559608da8d50d4ad0c7fa5220c47b1` |
| `gewehr_feuern_motion.glb` | `fa78e5d796f5c6072efca93ae982d731a931f33dba3065f20641b1f66b0d6b82` |
| `gewehr_zielen_02_motion.glb` | `f1575faa3f95502952a9002d2346ebe43f0c5acdaea8e84dfa44eba42a360b07` |
