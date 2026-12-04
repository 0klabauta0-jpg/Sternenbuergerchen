# GM01-Erster Feuerkontakt im Windows-Build

## Ziel und Ursache

Der Release-Test für First GO erreicht die Landung und führt GO aus. Sein Testaufbau verschiebt die Gegnerdarstellung, während die Gefechtssicht das unveränderte autoritative Hex liest. Damit verwerfen Reichweite und Sichtlinie das vermeintlich benachbarte Ziel.

## Umfang und Verträge

Testaufbau in scripts/tests/release_first_exchange_fixture.gd, Hex-Positionsänderung über scripts/core/simulation_root.gd und bestehender TASK_868-Verifier. Der Aufbau bleibt auf den ausdrücklichen Release-Test begrenzt. Waffenwerte, Sichtregeln, normale Gegnerplatzierung und Missionskarten bleiben unverändert. Maßgeblich sind docs/dev/mission_command_feedback_contract.md und docs/dev/gm01_frontier_map_contract.md.

## Abnahme und Prüfung

Die Landung und GO müssen passieren. Der Testaufbau benötigt ein gültiges Zielpaar im autoritativen Hexzustand. Ein normal aufgelöstes FireEvent muss CONTACT FIRE sichtbar speisen. TASK_868 und die exportierte Windows-EXE in einem isolierten Profil prüfen. Das sichtbare Fenster bleibt links.

## Risiken

Der Release-Test stellt einen Gegner gezielt in der Nähe auf und testet den Gefechtsweg. Er ersetzt keine Abnahme der natürlichen Begegnungen auf der Karte.
