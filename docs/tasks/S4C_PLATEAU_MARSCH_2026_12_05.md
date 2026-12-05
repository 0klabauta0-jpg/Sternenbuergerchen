# S4c: Marsch nach der Plateau-Landung – Randfeld hinter dem Rumpf (2026-12-05)

Teil von [BLOCK1_SPIELBARKEIT_2026_12_05.md](BLOCK1_SPIELBARKEIT_2026_12_05.md). Folgt dem offenen Punkt aus [S3B_VERALTETE_PRUEFER_TEIL2_2026_12_05.md](S3B_VERALTETE_PRUEFER_TEIL2_2026_12_05.md).

## Ziel / Problem
`massif_landing_probe` landet auf Aschental/Satellit (`maps/satellite_crash_site.json`) mitten auf einem Plateau (Landemitte `(222,5)`, Massiv 13, Stufe 7). Danach erhält der Trupp den Marschbefehl zum Randfeld `(229,-3)`. `execute_selected_fireteam_orders` gibt `true` zurück, der Truppführer bleibt aber auf dem Zugangsfeld `(214,13)` stehen. Prüferstand: 51/1. War das ein Bewegungsfehler, der Spieler trifft?

## Ursache
Es liegt an der Probe, das Spiel verhält sich richtig.
- Der Auftrag kommt an. Laut `HexMovementCommandRuntime` (`get_hex_movement_readout`) hat er den Status `blocked/unreachable_target`, das Ziel ist `(229,-4)`, und es wurde eine Wegsuche gestartet.
- Ohne Sperren findet die Wegsuche einen Weg vom Zugang zum Ziel (17 bis 18 Schritte, nativ und GDScript).
- Die Laufzeit sperrt beim Planen die Rumpfmaske des gelandeten Schiffs (`_get_hex_respawn_ship_mask`, `hex_movement_command_runtime.gd:283-316`, 247 Felder, bis 11 Felder um die Landemitte). Mit dieser Maske zerfällt das Plateau in mehrere Teile. Der Zugang erreicht 577 Felder mit 84 Randfeldern, das Ziel `(229,-4)` liegt im abgetrennten Teil.
- Die Probe wählte das Randfeld schon vor der Landung, nur nach dem Abstand zur Landemitte, und kannte den Rumpf nicht.
Der Trupp kommt also vom Schiff weg, nur nicht durch den Rumpf hindurch.

## Zustandsbesitz
Bleibt unverändert. Die Probe liest die Rumpfmaske und die Personenfelder nur aus `SimulationRoot`.

## Umfang
In `massif_landing_probe` wird das Randfeld erst nach der Landung gewählt. Es muss vom Zugang aus zu Fuß erreichbar sein. Dabei gelten die Rumpfmaske und die Felder der übrigen Personen als gesperrt. Außerdem braucht das Randfeld Sicht auf ein Bodenfeld unten (`_reachable_edge`). Die Diagnose bei einer Zeitüberschreitung gibt jetzt auch den Auftragsstatus aus.

## Nicht-Ziele
Keine Änderung an Spielcode, Rumpfmaske, Landeprüfung oder Wegsuche.

## Akzeptanz
- Die Probe findet ein Randfeld, das vom Zugang um den Rumpf herum erreichbar ist.
- Der Truppführer kommt dort an, und die restlichen Schritte (Sicht, Meldungen, Rückweg, Einsteigen) sind grün.

## Betroffene Dateien
- `scripts/tests/massif_landing_probe.gd`

## Lokale Prüfung
`massif_landing_probe`: vorher 51/1 (Exit 1), nachher 69/0 (Exit 0). Ein Lauf dauert etwa 140 s. Das Randfeld ist jetzt `(228,24)`, das Ziel unten `(228,33)`.

## Risiken / offene Punkte
- Der Befehl wird angenommen (`true`), obwohl das Ziel hinter dem Rumpf nicht erreichbar ist. Der Spieler bekommt dafür nur die allgemeine Rückmeldung der Laufzeit. Ob die Bedienung bei `unreachable_target` deutlich genug ist, wurde hier nicht geprüft.
- Die Landeprüfung (`_validate_campaign_field_lz`) lässt Landungen zu, bei denen der Rumpf das Plateau teilt. Das ist spielbar, weil vom Zugang aus 84 Randfelder erreichbar sind. Trotzdem kann ein Spieler einen Teil des Plateaus nicht erreichen, ohne neu zu landen.
- Nur headless geprüft.
