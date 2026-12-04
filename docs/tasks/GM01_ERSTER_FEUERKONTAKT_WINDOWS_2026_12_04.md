# GM01-Erster Feuerkontakt im Windows-Build

## Ziel und Ursache

Der Release-Test für First GO erreicht die Landung und führt GO aus. Sein Testaufbau verschiebt die Gegnerdarstellung, während die Gefechtssicht das unveränderte autoritative Hex liest. Damit verwerfen Reichweite und Sichtlinie das vermeintlich benachbarte Ziel.

## Umfang und Verträge

Testaufbau in scripts/tests/release_first_exchange_fixture.gd, Hex-Positionsänderung über scripts/core/simulation_root.gd und bestehender TASK_868-Verifier. Der Aufbau bleibt auf den ausdrücklichen Release-Test begrenzt. Waffenwerte, Sichtregeln, normale Gegnerplatzierung und Missionskarten bleiben unverändert. Maßgeblich sind docs/dev/mission_command_feedback_contract.md und docs/dev/gm01_frontier_map_contract.md.

## Abnahme und Prüfung

Die Landung und GO müssen passieren. Der Testaufbau benötigt ein gültiges Zielpaar im autoritativen Hexzustand. Ein normal aufgelöstes FireEvent muss CONTACT FIRE sichtbar speisen. TASK_868 und die exportierte Windows-EXE in einem isolierten Profil prüfen. Das sichtbare Fenster bleibt links.

## Risiken

Der Release-Test stellt einen Gegner gezielt in der Nähe auf und testet den Gefechtsweg. Er ersetzt keine Abnahme der natürlichen Begegnungen auf der Karte.

## Ergebnis am 04.12.2026

Der Test richtet das Ziel über den Hex-Owner auf einem freien Feld ein und prüft das Paar mit dem Gefechtsresolver. Er wartet danach auf den tatsächlich aufgelösten ersten Schuss der eigenen Gruppe. TASK_868 (50/50), TASK_832 (40/40), TASK_1084 (12/12) und TASK_1192 (10/10) bestanden.

Die exportierte Windows-EXE von 0df7b8b70 lief nur auf DISPLAY2 links. Nach regulärem Ausstieg aller drei Personen und GO prüfte der Resolver freie Sicht und 71,6 Welteinheiten Abstand. FT1 traf den Testgegner. Derselbe FireEvent speiste CONTACT FIRE in den Statusfeldern und den Feuerkontakt im Protokoll. Trace, Fensterbeleg und Bild liegen unter E:/sb-verification-20261204/gm01-first-fire/native/.
