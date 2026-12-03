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
