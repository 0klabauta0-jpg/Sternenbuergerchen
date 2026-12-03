# Griffhaltung in der Figuren-Vorschau

## Ziel und Umfang

Beim Anzeigen der ausgerüsteten Pistole oder des Standardgewehrs soll die rechte Hand in der statischen Tripo-A-Pose sichtbar am Griff liegen. Die bisherige A-Pose stellt die Finger in Bindepose. Am Griffpunkt sitzt bereits der richtige Handanker. Neue Winkel dürfen sich ausschließlich auf die Vorschauhand und auf diese beiden nachgemessenen Waffenmodelle beziehen. Die Vorschau ohne Waffe dient als Vergleich; Einsatzanimationen, importierte Rigdateien und der Ausrüstungszustand gehören zum bestehenden Spielpfad.

Grundlagen sind der [Vertrag zur Figurendarstellung](../dev/unit_facing_visual_contract.md), der [Grafikreferenz- und Revisionsvertrag](../dev/graphics_reference_revision_contract.md), der [Stilguide](../../STILGUIDE.md) und die [Prüfung der Vorschau-A-Pose](FIGUREN_VORSCHAU_FUSSPOSE_2026_12_03.md).

## Akzeptanz

Die echten importierten Modelle in vier Rüstungsstufen mit Pistole und Gewehr in der nativen Vorschau jeweils frontal und am Griff vergleichen. Mündung, Waffenlage zum Unterarm sowie der Abstand des Meshgriffs zur Handmitte werden vermessen. Die in der Aufnahme sichtbare Fingerschließung wird an den importierten Fingerketten geprüft. Eine Vorschau ohne Waffe oder mit einem anderen Waffenmodell benutzt ihre bestehende Pose. UAL1 besitzt eine statische Fingerhaltung im Clip `Pistol_Idle`, die als Quelle für die separate Handpose geprüft wird.

## Messung und Ergebnis

Godot 4.6.2 stellt beide Waffen in der echten `PersonnelBodyPreview` in allen vier Tripo-Rüstungen dar. Im fertigen Vorschaubild folgt `RightHandSocket` dem Handknochen. Die Mündung liegt an der schmalen Seite des importierten Laufes bei −Z. Meshmündung und Marker weichen höchstens 0,10 mm voneinander ab. Der Abstand des aus dem Mesh geschätzten Griffpunkts zur aus Hand- und Mittelfingerknochen berechneten Handmitte beträgt 0,39–1,80 mm. Der Lauf bildet mit dem gestreckten Unterarm in allen acht Kombinationen einen Winkel von 22,27°. Die nach unten gerichtete Waffe folgt der Armstellung der A-Pose.

Die Griffschließung fehlt im Vorschaubild. Die Finger zeigen entlang des Gehäuses. Die Mittelfingerkette biegt sich nur um 3,5–7,6° gegenüber der Richtung ab den Mittelhandknochen. Der statische Aufbau setzt das Skelett in die Bindepose zurück und richtet die Gliedmaßen, ohne eine Griffpose auf die Finger zu übertragen.

Eine Übernahme der UAL1-Fingerwinkel erzeugt in Nahaufnahme stark gefaltete und auseinandergezogene Handschuhflächen. Bei 30 % der Quelldrehung für Mittel-, Ring- und kleinen Finger wachsen in der leichten Rüstung 16 von 256 gemessenen Kanten auf mehr als das 1,5-Fache. Eine Kante wächst von 16,4 auf 51,9 mm. Sie verbindet einen zu 87,5 % an `RightMiddleDistal` gewichteten Vertex mit einem zu 78,8 % an `RightIndexDistal` gewichteten Vertex. In der schweren Rüstung wächst eine vergleichbare Kante von 10,7 auf 38,1 mm. In der Kantenprüfung zählt eine Kante, sobald mindestens ein Endpunkt zu über 40 % von einem der drei bewegten Finger beeinflusst ist. Bezugszustand ist die importierte Hand in der unveränderten Vorschau.

Eine gemeinsame Beugung der vier Finger mit derselben Mittelfingerkurve und 45 % Einfluss hält die gemessenen Kanten im Bereich 0,59–1,47 ihrer ursprünglichen Länge. Die Nahaufnahmen zeigen dabei eine geschlossene Hand, deren Fingerspitzen vor dem Griff bleiben. Die beiden Versuche wurden ausschließlich in den Diagnoseproben angewendet.

Für eine belastbare Griffpose zuerst die verbundenen Fingerflächen und die Gewichte zwischen Zeige- und Mittelfinger pro Rüstung korrigieren oder eine passende Handschuhgeometrie verwenden. Den resultierenden Griff gegen die beiden importierten Waffengeometrien prüfen. Die Hand soll das Griffstück umfassen, ohne sichtbare Spalten in der Haut oder Durchdringung des Gehäuses. Die bestehenden Hand- und Mündungsanker liefern den Vergleich für je vier Rüstungen, zwei Waffen und die unbewaffnete A-Pose.

Die lokalen Belege liegen unter `E:/sb-verification-20261203/sb_figur_waffenvorschau_20261203/`. `before_preview/tafel.png` zeigt die echte Vorschau mit allen Rüstungen. Die D3D12-Makros liegen in `DetailAppData/Godot/app_userdata/Sternenbuergerchen/`. `grip_detail.png` zeigt die vorhandene Pose, `grip_detail_closed_0.30.png` die animierten drei Finger und `grip_detail_closed_0.45.png` die vier gemeinsam gebeugten Finger. `weapon_diagnose_native.log`, `weight_edges_0.30.log` und `weapon_coupled.log` enthalten die jeweiligen Messwerte. Die lokalen GDScript-Proben verwenden Godot mit isoliertem Profil.
