# Griffhaltung in Figuren-Vorschau und Einsatz

## Ziel und Umfang

Beim Anzeigen der ausgerüsteten Pistole oder des Standardgewehrs soll die rechte Hand in der statischen Tripo-A-Pose und in den bewaffneten Einsatzposen das Griffstück umfassen. Die bisherige A-Pose stellt die Finger in Bindepose. Der richtige Handknochen ist bereits mit dem Waffenanker verbunden. Die Korrektur betrifft die Darstellung dieser beiden nachgemessenen Modelle. Die Vorschau ohne Waffe, die übrigen Ausrüstungen und die Gameplay- und Schussrichtung dienen als Vergleich.

Grundlagen sind der [Vertrag zur Figurendarstellung](../dev/unit_facing_visual_contract.md), der [Grafikreferenz- und Revisionsvertrag](../dev/graphics_reference_revision_contract.md), der [Stilguide](../../STILGUIDE.md) und die [Prüfung der Vorschau-A-Pose](FIGUREN_VORSCHAU_FUSSPOSE_2026_12_03.md).

## Akzeptanz

Die echten importierten Modelle in vier Rüstungsstufen mit Pistole und Gewehr in der nativen Vorschau jeweils frontal und am Griff vergleichen. Den Griff am tatsächlichen Griffstück und die Verformung der verknüpften Fingerflächen messen. Im Einsatz Leerlauf, Gang, Hocke und Anschlag vergleichen. Mündung, Handanker und unbewaffnete Vorschau sind Teil der Regression.

## Vorherige Diagnose

Godot 4.6.2 stellt beide Waffen in der echten `PersonnelBodyPreview` in allen vier Tripo-Rüstungen dar. Im fertigen Vorschaubild folgt `RightHandSocket` dem Handknochen. Die Mündung liegt an der schmalen Seite des importierten Laufes bei −Z. Meshmündung und Marker weichen höchstens 0,10 mm voneinander ab. Der Abstand des aus dem Mesh geschätzten Griffpunkts zur aus Hand- und Mittelfingerknochen berechneten Handmitte beträgt 0,39–1,80 mm. Der Lauf bildet mit dem gestreckten Unterarm in allen acht Kombinationen einen Winkel von 22,27°. Die nach unten gerichtete Waffe folgt der Armstellung der A-Pose.

Die Griffschließung fehlt im Vorschaubild. Die Finger zeigen entlang des Gehäuses. Die Mittelfingerkette biegt sich nur um 3,5–7,6° gegenüber der Richtung ab den Mittelhandknochen. Der statische Aufbau setzt das Skelett in die Bindepose zurück und richtet die Gliedmaßen, ohne eine Griffpose auf die Finger zu übertragen.

Eine Übernahme der UAL1-Fingerwinkel erzeugt in Nahaufnahme stark gefaltete und auseinandergezogene Handschuhflächen. Bei 30 % der Quelldrehung für Mittel-, Ring- und kleinen Finger wachsen in der leichten Rüstung 16 von 256 gemessenen Kanten auf mehr als das 1,5-Fache. Eine Kante wächst von 16,4 auf 51,9 mm. Sie verbindet einen zu 87,5 % an `RightMiddleDistal` gewichteten Vertex mit einem zu 78,8 % an `RightIndexDistal` gewichteten Vertex. In der schweren Rüstung wächst eine vergleichbare Kante von 10,7 auf 38,1 mm. In der Kantenprüfung zählt eine Kante, sobald mindestens ein Endpunkt zu über 40 % von einem der drei bewegten Finger beeinflusst ist. Bezugszustand ist die importierte Hand in der unveränderten Vorschau.

Eine gemeinsame Beugung der vier Finger mit derselben Mittelfingerkurve und 45 % Einfluss hält die gemessenen Kanten im Bereich 0,59–1,47 ihrer ursprünglichen Länge. Die Nahaufnahmen zeigen dabei eine geschlossene Hand, deren Fingerspitzen vor dem Griff bleiben. Die beiden Versuche wurden ausschließlich in den Diagnoseproben angewendet.

Für eine belastbare Griffpose zuerst die verbundenen Fingerflächen und die Gewichte zwischen Zeige- und Mittelfinger pro Rüstung korrigieren oder eine passende Handschuhgeometrie verwenden. Den resultierenden Griff gegen die beiden importierten Waffengeometrien prüfen. Die Hand soll das Griffstück umfassen, ohne sichtbare Spalten in der Haut oder Durchdringung des Gehäuses. Die bestehenden Hand- und Mündungsanker liefern den Vergleich für je vier Rüstungen, zwei Waffen und die unbewaffnete A-Pose.

Die lokalen Belege liegen unter `E:/sb-verification-20261203/sb_figur_waffenvorschau_20261203/`. `before_preview/tafel.png` zeigt die echte Vorschau mit allen Rüstungen. Die D3D12-Makros liegen in `DetailAppData/Godot/app_userdata/Sternenbuergerchen/`. `grip_detail.png` zeigt die vorhandene Pose, `grip_detail_closed_0.30.png` die animierten drei Finger und `grip_detail_closed_0.45.png` die vier gemeinsam gebeugten Finger. `weapon_diagnose_native.log`, `weight_edges_0.30.log` und `weapon_coupled.log` enthalten die jeweiligen Messwerte. Die lokalen GDScript-Proben verwenden Godot mit isoliertem Profil.

## Kalibrierung der beiden Griffstücke

Die seitlichen Ansichten der Waffenmeshes zeigen den alten Punkt an der Hinterkante des Griffstücks. Die neue Messung verwendet die Griffstücke selbst. Eine gemeinsame Beugung um die Achse durch die Fingerknöchel hält die verbundenen Handschuhflächen zusammen. Die rechte Hand wird zur Griffachse gedreht. Die Gegenrotation am Waffenanker erhält die ursprüngliche Ausrichtung der Waffe im Anschlag. Meshes, Skin-Gewichte und GLB-Importe bilden die Ausgangsgeometrie.

Die acht Profile in `data/visual/personnel_weapon_grip.json` enthalten die gemessene Drehung für das Handgelenk und die Finger sowie den modell- und waffenspezifischen Sitz. Der bestehende Visualpfad bäckt die Rotation in seine eigenen Clipkopien ein, bevor er die regulären Anschlagclips daraus erzeugt. Die statische Vorschau liest dasselbe Profil nach der A-Pose. Bei Bereitschaftspitch und visueller Zielkorrektur drehen Waffe und Mündungsmarker um das Griffstück. Die Darstellung liest weiterhin den regulären Waffen- und Facing-Zustand der Figur.

Die Abstandsmessung verwendet die verformten Fingerflächen und die tatsächlichen Griffdreiecke. Jede der acht Kombinationen erreicht in Vorschau und geprüften Einsatzposen mit mindestens zwei Grifffingern höchstens 10 mm Abstand. Der allgemeine Katalogtest verwendet diese Prüfung für die beiden kalibrierten Modelle. Der Gewehrkolben liegt in den gemessenen Anschlägen innerhalb der bestehenden Toleranz von 15 cm zum Schultergelenk. In Nahaufnahmen bleiben einzelne kantige Übergänge am Handschuh und lokale Überdeckungen mit dem Waffengehäuse sichtbar.

Der D3D12-Test auf einem ebenen Einsatzhex sendet normale Haltebefehle durch SimulationRoot. Der Renderer verwendet für das Gewehr und die Kompaktwaffe den tatsächlichen Anschlag im Stehen und in der Hocke. Weitere Lauf- und Bereitschaftsposen prüft `scripts/tests/personnel_weapon_grip_verifier.gd`.

Die lokalen Messproben, Bilder, Winkelversuche und SHA-256-Werte der sechs Quellmeshes liegen unter `E:/sb-verification-20261203/sb_waffengriff_neu_20261203/`. `world_weapon_command.log` protokolliert den Befehlslauf. Die numerische Probe verwendet dieselbe Godot-4.6.2-Version wie die D3D12-Aufnahmen.
