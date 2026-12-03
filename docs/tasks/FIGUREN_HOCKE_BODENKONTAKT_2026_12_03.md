# Bodenkontakt der Einsatzfiguren beim Hocken

## Ziel und Umfang

Die statische Hocke mit und ohne Anschlag soll die Schuhe wie Stehen und Gehen am Boden halten. An der bestehenden visuellen Höhenkurve ansetzen. Skelett, Clip-Winkel, Bewegungslogik, Geschwindigkeit sowie die mögliche Flugphase beim Rennen bleiben eigene Zuständigkeiten.

## Akzeptanz und Prüfung

Der vorhandene `personnel_sole_contact_verifier.gd` misst den tatsächlich verformten Skin aller vier Rüstungen zur selben Terrainhöhe. Die Hocke und der bestehende daraus abgeleitete Anschlag sollen bei stehender Figur ebenfalls innerhalb 2 cm bleiben. Vorher und nachher dieselbe native Darstellung neben der Bodenebene zeigen. Grundlage sind `docs/dev/unit_facing_visual_contract.md`, `docs/dev/graphics_reference_revision_contract.md` und `docs/tasks/PUMPSTATION_ASCHENTAL_KARTENSTAND_2026_12_03.md`.

## Ursache und Änderung

Die Animationserstellung setzt `field_sole_contact_track_m` aus dem Figurenkatalog auf den visuellen Modellursprung. Bisher waren nur `idle` und `walk` kalibriert. Die statische Hocke nutzte den allgemeinen Anker. In `data/visual/personnel_tripo_soldiers.json` ergänzt jetzt jede der vier Rüstungen zwölf aus dem verformten Modell ermittelte Höhenwerte für `crouchIdle`. `crouchShoot` übernimmt diese Kurve über seine bestehende Ableitung aus `crouchIdle`. Die Änderung beschränkt sich auf die visuelle Modellhöhe.

## Lokale Prüfung

`scripts/tests/personnel_sole_contact_verifier.gd` prüft vier Rüstungen in fünf Clips mit je 19 gleichmäßig verteilten Phasen. Der Rotlauf mit der alten Höhenkurve meldete acht Fehler, alle in den beiden Hockclips. Leichte Rüstung schwebte bis 4,59 cm, schwere Rüstung steckte bis 4,93 cm im Boden. Mit den neuen Profilen meldeten Headless und Windows D3D12 Forward+ jeweils 20 geprüfte Kombinationen und null Fehler. In beiden Hockclips beträgt die größte gemessene absolute Abweichung 0,67 mm. Der größte Abstand aller Gehproben beträgt weiterhin 1,33 cm.

Der Figurenkatalog bestand 209 Prüfungen. Die Prüfung der Kampfanimationen bestand 48 Prüfungen.

Die Option `--capture` rendert die vier Spielproxies bei derselben Zeitposition auf einer ebenen Testfläche. Für die Aufnahmen wählt die Spielroutine die tatsächlichen Hockclips mit gesenkter bzw. angelegter Waffe. Logs und Vorher-/Nachher-Bilder liegen lokal in `E:/sb-verification-20261203/sb_figur_hockkontakt_20261203/`. Die Messung erfasst den tiefsten Punkt des verformten Modells. Beidseitiger Sohlenkontakt, die stark gebeugte Fußstellung, Hocken in Bewegung und Hanglagen sind separat zu prüfen.

## Nachprüfung der stark gebeugten Fußstellung

Die tiefe, versetzte Hocke stammt aus dem Quaternius-Clip `Crouch_Idle_Loop` in `art/figuren_test_20261128/animationen/UAL1.glb`. Bei 42 % der Clipdauer bilden die Knie in den Rohdaten Innenwinkel von 86,9° links und 47,6° rechts. Der Winkel vom rechten Knöchel zum Zehengelenk liegt bei −86,3° zur Horizontalen, im Stehen bei −30,7°. Die Retargeting-Fassung zeigt in allen vier Rüstungen praktisch dieselbe Änderung um −55,6°. Der linke Knochen liegt im Spiel horizontal, die ausgewählten verformten Sohlenflächen neigen sich trotzdem um 22,6–35,3°. Die hintere Zehenstütze stammt somit aus dem Quellclip. Die sichtbare Sohlenstellung und Auflage ergeben sich zusätzlich aus Figurengeometrie und Skin-Gewichten.

Die Diagnose rekonstruiert aus den importierten Gewichten die tatsächlichen Sohlenflächen. Die Dreiecke stammen für alle Varianten aus derselben Auswahl der nach unten gerichteten Flächen unterhalb des Knöchels in der Bindepose. Beide Spielclips verwenden dieselbe Beinstellung. Bei 42 % der Clipdauer liegt die höher stehende Sohle in der bestehenden Fassung je nach Rüstung 3,8–8,8 cm über der tieferen. Die Kniedrehung blieb in beiden Versuchen erhalten. Gemessen wurde die Höhe der Kniegelenke zum Boden, die Auflage des Knies erfordert zusätzlich die sichtbare Oberfläche.

| Versuch am Spielmodell | Vorderer Sohlenwinkel | Größter Abstand der höher stehenden Sohle | Hinterer Knöchel-Innenwinkel |
| --- | ---: | ---: | ---: |
| Bestehender Clip | 22,6–35,3° | 8,8 cm | 77,2–81,8° |
| Nur vorderen Fuß flach gedreht | 0,02–0,40° | 8,8 cm | 77,2–81,8° |
| Beide Füße flach gedreht | 0,02–0,40° | 14,6 cm | 32,5–41,4° |

UAL1 enthält als stationären Hock-Loop nur `Crouch_Idle`. `Crouch_Enter`, `Crouch_Exit`, `Crouch_Fwd`, `Fixing_Kneeling` und `PickUp_Kneeling` wurden zusätzlich mit 19 Phasen pro Rüstung vermessen. Keine Stichprobe erfüllte zugleich die Diagnosegrenzen für Sohlenabstand (höchstens 2 cm), vordere Sohlenneigung (höchstens 10°) und gebeugtes Vorderknie (Innenwinkel höchstens 120°). UAL2 enthält keine ausdrücklich als Hocke oder Kniestellung benannte Animation. Die drei Tripo-Gewehrclips sind stehende Animationen.

Der nächste Kandidat braucht eine für diese Beinproportionen ausgelegte Hockanimation oder eine Korrektur der Kette aus Hüfte, Knie und Fuß. Dazu eine stabile vordere Sohlenauflage und hintere Zehenstütze am verformten Mesh vorgeben, die Knieform und Rüstungsüberlappung nativ prüfen und beide statischen Hockclips über den gesamten Zyklus absichern. Erst danach die bestehende Höhenkorrektur neu einmessen und Stehen, Gehen und die bewegte Hocke auf Regression prüfen. Die Diagnose änderte ausschließlich diese Dokumentation.

Die lokalen Belege liegen unter `E:/sb-verification-20261203/sb_figur_hockfuss_20261203/`. `diagnose.log` enthält die Roh- und Spielknochenwerte, `library.log` das Clipinventar und `alternatives.log` die Phasenprüfung. `compare_native_original.log`, `compare_native_left_level.log` und `compare_native_both_level.log` nennen die Messwerte und jeweils zwei D3D12-Aufnahmen. Die mitgelieferten lokalen GDScript-Proben laufen über `godot_console --path . --script <Pfad>` aus dem Projekt. Für `compare.gd` die Variante `--original`, `--left_level` oder `--both_level` nach `--` wählen. Native Aufnahmen verwenden zusätzlich `--rendering-method forward_plus --rendering-driver d3d12` und nach `--` die Option `--capture` mit isoliertem Profil.
