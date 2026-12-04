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

## Fußstellung in der statischen Hocke

Die Bewegung aus `Crouch_Idle` hat ein hinteres Stützbein mit angehobener Ferse. In den Tripo-Modellen hebt zusätzlich die vordere Sohle sichtbar ab. Das Abflachen des vorderen Fußgelenks allein lässt je nach Rüstung den anderen Stiefel bis zu 8,8 cm über der Fläche. Die Reparatur soll den vorderen Fuß flach aufsetzen und die hintere Zehenstütze mit gebeugtem Knie erhalten. Dafür wird jede Beinkette bis zum Fuß neu eingerichtet. Hüfte, Oberkörper und die übrigen Posen verbleiben im autoritativen Quellclip. Die Korrektur betrifft die Darstellung der statischen Tripo-Hocke mit und ohne Anschlag und hat keinen Einfluss auf Spielzustand und Bewegung.

Die sechs Beinrotationen pro Rüstung wurden an zwölf Phasen des Quellclips ermittelt. Die Kalibrierung ebnet den vorderen Schuh anhand der geskinnten Sohle. Für beide Beine richtet sie Oberschenkel und Schienbein auf ein Sprunggelenk-Ziel an der jeweiligen Auflage aus. Die anatomische Knierichtung, das hintere Fußgelenkmuster und die bestehenden Modellhöhen bilden dabei die Ausgangslage. Der Figurenbaustein übernimmt die vorbereiteten lokalen Rotationen beim Aufbau des Clips. Die Anschlagsvariante übernimmt dieselben Beine durch Ableitung vom Quellclip. Zur Laufzeit spielt der reguläre AnimationPlayer die Clips ab.

Godot 4.6.2 misst 19 Phasen pro Kombination. Ohne die Beinrotationen scheitern alle acht Hockkombinationen. Die Fehler erreichen 35,40° vordere Sohlenneigung und 9,60 cm Abstand an der Auflage. Mit den Beinrotationen passieren alle acht die Prüfung. Die größte vordere Neigung beträgt 0,076°. Vorderer Stiefel und hintere Zehen bleiben innerhalb 0,70 mm zum ebenen Boden. Die kleinste gemessene hintere Fersenhöhe zur Zehenstütze beträgt 5,6 cm und der tiefste Kniegelenkpunkt bleibt 24,7 cm über der Ebene. Die größte Rotationsänderung über die Schleifennaht liegt bei 0,069°. Der Player springt regulär vom Zyklusende an den Anfang. Die Stand- und Gehwerte bleiben identisch. Die sechs Beinrotationen der bewegten Hocke stimmen für jede Rüstung in allen 19 Stichproben mit `Crouch_Fwd` überein.

Native Prüfung in D3D12 Forward+ auf einer ebenen Hex-Testkarte mit dem echten `TerrainMap3DView`, den vier Spielmodellen sowie den regulären Bewegungs- und Waffenhaltungen der Testpersonen. Der Testlauf zeigt Stehen, statische Hocke, Hocke mit Anschlag und Hockgang vor und nach der Korrektur. Die Figuren werden für die Standbilder jeweils bei 42 % der Clipdauer angehalten. Die Bewegungsprobe verwendet die laufenden Clips. Die Sichtprüfung zeigt die flache Vorderauflage und hintere Zehenstütze. Stehen und Hockgang liefern dieselben Messwerte in beiden Fassungen. Die Testkarte hat keine Hanglage und der Lauf ist eine isolierte Szenenprüfung.

Eine zweite native Probe erteilt einer regulären Einheit in schwerer Rüstung `hold_position` in Hockhaltung und danach `move_to_position` im Hockgang über `SimulationRoot`. Der Weltspielpfad zeigt zuerst `crouchIdle` und beim tatsächlichen Bewegen `crouchWalk`. Die Einheit erreicht nach 17 Simulationsticks das Nachbarhex (5, 6).

Belege liegen unter `E:/sb-verification-20261203/sb_figur_hockpose_20261203/`. `red_contact.log`, `contact.log` und `contact_native.log` enthalten die Phasenprüfung. `world_before.log` und `world_after.log` führen die Screenshots und die Messwerte auf der Hex-Testkarte auf. `world_command.log` enthält den nativen Befehlslauf. Figurenkatalog, Kampfanimationsfälle, Vorschau-Sohlen und laufende Animationsdarstellung bestanden separat 209, 48, 84 und 17 Prüfungen. Die lokale Bake-Probe ist `bake.gd`. Bei einem Tausch von Modelldatei oder Hockclip sind die Rüstungsdaten neu einzumessen.

## Standfestigkeit und Blickrichtung

Die vorherige Seitenaufnahme macht Blick und Tiefenstaffelung schwer erkennbar. Ein neuer Vergleich zeigt die gleiche Hocke frontal, schräg von vorn und von der Seite über den nativen Weltpfad. Die Hocke soll ihren Körperschwerpunkt zwischen der vorderen Sohle und der hinteren Zehenstütze halten. Die vordere Auflage bleibt flach. Die Hintergrundprüfung verwendet eine aus den tatsächlichen Sohlenflächen gewonnene Stützfläche und eine grobe Schätzung des Körperschwerpunkts aus Segmenten. Blickrichtung, Anschlag und bodenbezogene Schleifenprüfung bleiben Teil der Abnahme.

Vor der Anpassung lag die geschätzte Schwerpunktprojektion in der statischen Hocke bis 12,1 cm außerhalb der Stützfläche. Pro Rüstung liegt die Hüfte jetzt 8,3–18,0 cm weiter vorn, 3,1–8,0 cm weiter zur hinteren Stütze und 4,5–5,7 cm höher. Für Anzug und leichte Rüstung verbessern geringe Änderungen der Fußausrichtung die Auflagefläche. Die Beine wurden für die neue Hüftlage wieder an zwölf Phasen aufgelöst. Die Dauer und die Hüftbewegung des Quellclips sowie Kopf- und Waffenrichtung bleiben erhalten. Die Fußstellungen in der bewegten Hocke stammen weiterhin aus `Crouch_Fwd`.

Die Balanceprüfung schneidet die verformten Sohlendreiecke bei einer Bodentoleranz von 12 mm ab und projiziert deren konvexe Hülle auf die Ebene. Sie schätzt den Schwerpunkt mit 49 % Rumpf einschließlich Becken, 9 % Kopf, 32 % Beinen und 10 % Armen. Die Zusatzprobe setzt 12 % Gesamtmasse als gedachte Rückenlast hinter den Brustkorb. Der auf die Ebene projizierte Schwerpunkt liegt in allen 19 Phasen und acht Clip-/Rüstungskombinationen mindestens 4,50 mm innerhalb der Stützfläche. Mit der angenommenen Rückenlast sinkt der kleinste Abstand auf 1,05 mm. Diese Werte zeigen die Richtung und den relativen Gewinn der Korrektur. Das Skelettmodell enthält keine gemessenen Massen für die Ausrüstung und die Schätzung gilt für ebenen Boden.

Der größte Abstand von vorderer Auflage und hinterer Zehenpartie zur Höhe des ebenen Bodens beträgt 0,52 mm. Die vordere Sohlenneigung bleibt unter 0,08°. Die tiefste hintere Ferse liegt rund 6,1 cm über der Zehenpartie, das tiefste Kniegelenk mindestens 12,8 cm über der Ebene. Beide Hockclips durchlaufen den Schleifenübergang in allen Rüstungen. Der unveränderte Hockgang entspricht in allen Stichproben den sechs Quellrotationen. Die Werte für Stehen und Gehen sind mit der Vorversion identisch.

Im nativen D3D12-Weltlauf hielt eine schwere Einheit auf Hex (6, 6) nach dem regulären Simulationsbefehl. Die Frontkamera ist auf die tatsächliche Figurrichtung ausgerichtet. Die Schrägansicht liegt bei 38°, die Seitenansicht bei 90°. Im Anschlag misst die horizontale Waffenachse bei gleichem Körperwinkel vor und nach dem Abgleich 0,978–0,979 Richtungsdot. Belege liegen unter `E:/sb-verification-20261203/sb_figur_hockbalance_20261203/`. `red_balance.log`, `green_balance.log` und `native_balance.log` zeigen die numerische Prüfung. `face_before.log` und `face_after.log` führen die Bilder und Richtungswerte auf. `bake_balance.gd` dokumentiert die Ermittlung der Kalibrierungsdaten.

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
