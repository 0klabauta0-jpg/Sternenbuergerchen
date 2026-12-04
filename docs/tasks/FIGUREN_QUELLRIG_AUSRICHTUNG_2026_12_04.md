# Blickrichtung und Kalibrierung der vier Quaternius-Rigs

## Ziel

Auf Aschental und Polisa zeigte die anatomische Beckenfront des Stands `f508c37d4` in 240 aufrechten Zuständen 76,7 bis 91,7 Grad neben der Befehlsrichtung. Alle vier GLB-Armatures waren im Raum ungedreht, obwohl die Anatomie der Rohmodelle +X vorwärts verwendet. Das Humanoid-Profil von Godot erwartet +Z. Ohne vorangestellte Quellrigkorrektur kann der Import Richtungen der Gliedmaßen verändern und die Figur bleibt seitlich zum Befehl.

Die vier GLB-Armatures mit −90° um die Hochachse normalisieren. Die Spielquelle der Bewegungsrichtung verbleibt bei SimulationRoot und die Rendering-Kalibrierung in den bestehenden visuellen Verträgen. Keine neuen Animationszustände, Waffen oder Simulationsregeln.

## Akzeptanz

Alle 254 Quaternius-Clips auf allen vier neu importierten Rigs binden. Blickrichtung und Bewegung auf Aschental und Polisa mit tatsächlichen Befehlen prüfen. Sohlen, statische Hocke, Flugphasen beim Joggen, Fallende, Griff, Waffenausrichtung und Clipübergänge für Anzug und alle drei Rüstungsstufen mit Gewehr, Kompaktwaffe und unbewaffnet nachvollziehen. Native Front- und Spielwinkel als Stichprobe. Die bisherigen metrischen Schwellen bleiben Vergleichsmaßstab.

## Dateien und Verträge

Vier GLB-Figuren und ihre Importrezepte, Profile für Fußkontakt, Waffen und Übergänge, vorhandene Renderer-Bausteine sowie zugehörige Verifier. [Quaternius-Erstprüfung](FIGUREN_QUATERNIUS_LAUFZEIT_2026_12_04.md), [Unit-Facing](../dev/unit_facing_visual_contract.md), [Grafikrevision](../dev/graphics_reference_revision_contract.md), [Stilguide](../../STILGUIDE.md).

## Lokale Prüfung

Godot 4.6.2 in einem isolierten Profil. Ausgangsbilder und Messungen liegen im Paketvergleich `E:/sb-verification-20261204/rig-build-f508c37d4`. Korrekturkandidat und Messbelege werden getrennt gehalten. Besonders zu prüfen sind bestehende Waffenkalibrierungen, die am seitlich ausgerichteten Rig erstellt wurden, sowie Hocke und Waffenlose A-Pose.

Die Viererrevision ändert ausschließlich die Rotation des glTF-Knotens `Armature`. Die Importrezepte verwenden weiterhin das bestehende Godot-Humanoid-Profil. Der Binärvergleich bestätigt identische Meshes, Skin-Gewichte und Texturen. Der Clip-Verifier misst zusätzlich die anatomische Becken- und Schulterfront des eingelesenen Rigs. Der Clipbestand umfasst 254 Quaternius-Katalogeinträge, davon 120 UAL1 und 134 UAL2, mit 253 unterschiedlichen Namen. Die vorhandenen drei Tripo-Einträge je Modell bleiben ebenfalls gebunden.

Die Sohlenhöhen stammen aus 96 Phasen je Quellclip. Die statische Hocke verwendet zwei erhaltene Beinlängen und am skinned Mesh gemessene Stützpunkte, während die bewegte Hocke weiterhin die Quaternius-Beintracks nutzt. Die Medium-Rüstung verwendet eine um 12° angepasste vordere Schuhstellung. Der Sohlen-Verifier prüft beide Hockstellungen mit und ohne hypothetischen Rucksack. Die Vorschau kalibriert die A-Pose direkt an der verformten Sohle. Für Pistole und Gewehr wurden die Stützhand und der Gewehrkolben am importierten Rig neu vermessen. Die bestehenden Waffensockets und lokalen Mündungspunkte bleiben die Messbasis.

| Prüfung | Umfang |
| --- | --- |
| Clipbindung | 1.028 Paare, einschließlich 1.016 Quaternius- und 12 Tripo-Paaren, mit Kontrollmessung der Quellrichtung je Rüstung. Separater Quellvergleich über 16.256 Phasen mit 829.056 lokalen Rotationen und 16.256 Hüftpositionen, ohne Abweichung im Prüfmaßstab |
| Aschental und Polisa | 264 Zustände mit 240 aufrechten Messungen, vier Rüstungen, Gewehr, Pistole und ohne Waffe. Spielbefehle für Stand, Bereitschaft, Zielanschlag, taktischen Gang, Laufen, Hocke und bewegte Hocke. Reguläre Schadensroute für Tod |
| Fußkontakt und Übergänge | Zwölf Laufzeitclips je Rüstung mit 59 bzw. 61 Phasen, davon zwei statische Hockvarianten inklusive Schwerpunkt, Schritthöhe und Fallende. Separater Griff-Verifier mit 424 Prüfungen, einschließlich der Übergänge |
| Waffen und Vorschau | 642 Katalogprüfungen, darunter 96 Rüstungs-/Waffen-/Haltungskombinationen. 84 Prüfungen für flache A-Pose-Sohlen, Anatomiefront und Vorschauzustand |
| Native Stichprobe | Mit schwerer Rüstung und Gewehr jeweils Aschental und Polisa. Sechs Bilder für Standanschlag, Laufen und schießende Bewegung in Hocke. Linker Fensterrahmen per Win32 geprüft |

Die anatomische Beckenfront liegt im Spielpfad maximal 13,33° neben der Befehlsrichtung über alle aufrechten Messpunkte. Beim Gehen beträgt die beobachtete Abweichung höchstens 1,51°, beim Laufen höchstens 0,06°. Im Zielanschlag beträgt der kleinste horizontale Mündungsrichtungs-Skalarwert 0,883. Gewehrstützhände lagen 0,037 m zur Laufachse und Kolben 0,098 bis 0,135 m an der Schulter. Die bisherigen metrischen Schwellen wurden beibehalten.

Belege und Kalibrierlauf stehen unter `E:/sb-verification-20261204/rig-aligned-final/REPRODUZIEREN.md`. Der native Lauf verwendet den frisch importierten Quellworktree. Die Stationsarchitektur verdeckt in Polisa stellenweise den Stiefelkontakt. Fuß- und Grifffreigabe beruhen dort zusätzlich auf der numerischen Laufzeitprüfung. Ein eigener exportierter Windows-Build und ein manueller kompletter Kampagnendurchlauf gehören zur anschließenden Integration.
