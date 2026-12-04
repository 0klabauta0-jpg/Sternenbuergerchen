# Stützhand beim Abbiegen mit angelegter Waffe

## Problem

Auf dem kombinierten Stand `1f74e285c` erreicht der laufende Gewehrträger in Aschental bei Hex `(6,16)` einen 60°-Knick nach `(7,15)`. Der Körper dreht pro Bild begrenzt. Das Waffenmesh übernimmt sofort den neuen Pfadwinkel und dreht um den rechten Griff. Dadurch liegt die linke Stützhand über alle vier Rüstungen 0,137 bis 0,139 m neben der sichtbaren Laufachse. Der Gewehranschlag ohne Pfadknick liegt bei 0,037 m Abstand.

## Verhalten und Zustandsbesitz

Bei Hex-Bewegung ohne Schussereignis und ohne sichtbaren Kontakt richten die Tripo-Figuren ihre angelegte Waffe mit der dargestellten Körperdrehung aus. Dieselbe autoritative Bewegung bestimmt weiterhin die Drehung. Eigenständige Schuss- und Kontaktrichtungen behalten ihren Vorrang. AnimationPlayer und Katalog bleiben Besitzer der eingebackenen Posen. Der Renderer besitzt nur die geglättete Transformdarstellung.

## Umfang und Abnahme

`TerrainMap3DView` und [Unit-Facing-Vertrag](../dev/unit_facing_visual_contract.md), aufbauend auf [Quellrig und Pose Kalibrierung](FIGUREN_QUELLRIG_AUSRICHTUNG_2026_12_04.md). Keine Rig-, Terrain- oder Navigationsdaten. Den tatsächlichen Aschental-Knick mit allen vier Rüstungen und beiden Waffenfällen prüfen. Anatomie, beide Gewehrhände, Waffensocket, Schrittphase und Zielrichtung getrennt messen. 264 Fälle auf Aschental und Polisa sowie die vollständigen Clip-, Fuß-, Griff- und Zielrichtungsregressionen erneut ausführen. Eine native Nahaufnahme prüfen. Die getrennte Waffenachse bei echtem Ziel ist der wichtigste Regressionspfad.

## Lokale Ergebnisse

- 264/264 Zustände auf Aschental und Polisa, sieben gebündelte Prüfgruppen bestanden. Anatomie, Fußhöhe, Griff, Clipwahl und Mündungsrichtung wurden getrennt geprüft. Im laufenden Hex-Knick vergleichen wir die Mündung mit dem sichtbaren Körper. Der Körper muss zusätzlich dem autoritativen Segment folgen und nach der Drehung dort eintreffen.
- Im 60°-Knick `(6,16)` nach `(7,15)` lagen alle vier Gewehrstützhände bei 0,037 m Abstand zur sichtbaren Laufachse, 0,210 m vor der Schusshand. Der Grenzwert bleibt 0,08 m. Im selben `runShoot`-Segment folgt der Körper bei Frame 42 dem Pfad bis auf 1,62°. Die Mündung liegt dort bei 0,976 Richtungsdot zum Pfad.
- Separat eingespeister bestätigter Kontakt und separates aktuelles Schussereignis wurden auf dem laufenden Aschental-Pfad gewählt. Die horizontalen Mündungsdots zum jeweiligen Ziel lagen bei 0,963 und 0,956. Als echter Payload-Vorrang geprüft, mit reproduzierbar eingespeisten Zielkoordinaten.
- Native Vorher-/Nachher-Bilder mit schwerer Gewehrrüstung auf demselben Kartenschritt und demselben Clipframe. Beide Belegfenster per Win32 auf dem linken Monitor bestätigt. Der sichtbare Handschuh bleibt nach der Korrektur unter dem Vorderschaft.
- Der ältere `R4_FIRE_POSE_FEED`-Verifier hatte auf Ausgangsstand und Korrektur dieselben vier von 14 Fehlassertionen. Betroffen sind zwei Projektionswinkel in den ersten vier Frames und zwei Aktualisierungsassertionen zum Overlay. Die unmittelbare Zielprioritätsprüfung aus dieser Aufgabe besteht.

Die lokalen Prüfskripte, Logs und Sichtbelege liegen in `E:/sb-verification-20261204/aschental-rig-release`. Dateien `rig_corner_fixed.gd`, `rig_corner_targets.gd`, `rig_corner_settle.gd`, `rig-corner-fixed.log`, `rig-corner-targets.log`, `rig-corner-settle.log` und `corner-native-before`/`corner-native-after`.
