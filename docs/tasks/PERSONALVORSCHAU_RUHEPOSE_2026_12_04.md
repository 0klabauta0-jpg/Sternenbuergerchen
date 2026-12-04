# Ruhepose in der Detail- und Ausrüstungsvorschau

## Ziel und Ursache

Die gemeinsame 3D-Personalvorschau zeigt bislang beim Öffnen die technische A-Pose. Beim Begutachten soll die Figur entspannt stehen. Ausgerüstete Handwaffen werden mit dem vorhandenen Waffenmodell und dem kalibrierten Griff in einer entspannten Haltung gezeigt. Unbewaffnete Figuren verwenden die natürliche Standpose.

## Umfang und Zustandsbesitz

Die gemeinsame `PersonnelBodyPreview` von Basis und Einsatz liest die bestehende Ausrüstung und verwendet die vorhandenen importierten Animationen und Anker. Sie hält eine Pose als Standbild und rendert bei Bedarf. Explizite A-/Rest-Posen bleiben für Diagnose und bestehende Posetests erreichbar. Autoritative Ausrüstung und Einsatzanimationen bleiben in ihren bisherigen Zuständigkeiten.

## Abnahme und Dokumente

Vier Rüstungen, unbewaffnet, Pistole, Gewehr sowie Loadout- und Diagnosepose-Wechsel prüfen. Beinhaltung, Front, Griff, Bodenauflage und Kamerarahmen vergleichen. Laufzeitproben für Personalpanel, Rig, Griff und native Ansichten. [Gemeinsame Charakterkarte](../dev/homebase_direct_dropship_flow_contract.md), [Unit-Facing](../dev/unit_facing_visual_contract.md), [Quellrig und Posekalibrierung](FIGUREN_QUELLRIG_AUSRICHTUNG_2026_12_04.md). Relevante Risiken sind eine verlorene Socket-Aktualisierung beim Einfrieren sowie eine verdeckte Waffe bei schmaler Vorschau.

## Umsetzung und Belege

Die Standardpose ist ein eingefrorener Frame aus Quaternius `ual1/Idle` (CC0, mitgelieferte UAL1-Lizenz) bei einem Viertel der Cliplänge. Der vorhandene Animationsplayer liefert Körperhaltung und kalibrierte Fingertracks. In der Vorschau wird der Waffenanker einmal vor dem Standbild aktualisiert. Pistole und Standardgewehr werden gesenkt einhändig getragen. Bei besonders langen Waffen hebt die Vorschau den Unterarm, damit der Lauf über dem Boden bleibt. Der Werfer bleibt am Rücken. Die Bootsohlen sind je Rüstung am verformten Modell auf den gewählten Clipframe kalibriert. Die größte gemessene statische Sohlenfreiheit liegt bei 14,3 mm und der größte Sohlenwinkel bei 0,03°. Der Boden dient als Messreferenz für die transparente Vorschau.

- 276 Prüfungen für Standard- und Diagnosepose, Front, Software-Skinning und Bodenkontakt, einschließlich unveränderter Refreshs und Posewechsel am selben Actor.
- 440 Griff- und Übergangsprüfungen, einschließlich der echten Hand-/Socket-Ausrichtung im eingefrorenen Frame und der ursprünglichen Fingerrotation bei abgelegter Waffe.
- 666 Katalogprüfungen, darunter alle 24 Kombinationen aus vier Rüstungen und sechs Ausrüstungsmodellen im gemeinsamen Vorschau-Frame. Die Handmodelle zeigen nach unten und bleiben über dem Boden.
- 38 Headless-Prüfungen im tatsächlichen Charakter- und Ausrüstungspfad, einschließlich Waffenwechsel per Drop-Signal. 32 zusätzliche native Prüfungen bei 1440 × 960 auf dem linken Monitor mit Sichtbelegen für unbewaffnet, Pistole und Sanitätsgerät.

Belege und Kalibrierung liegen in `E:/sb-verification-20261204/personnel-preview-ruhepose`. Die Detailbilder stehen unter `native-details`, die Bootmessung in `fit_idle_feet.log`. Die Vorschau verwendet ein Standbild und benötigt keine laufende Animationsschleife. Die native Sichtstichprobe deckt keine Bildschirmansicht aller Spezialwaffen ab.
