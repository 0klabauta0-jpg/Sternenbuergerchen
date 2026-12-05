# Spielfehler im Einsatz: Ausführen grau, Halten an ship_return, Windbruch-Zeitlimit (2026-12-05)

Herkunft: [Dirigenten-Übergabe](DIRIGENT_UEBERGABE_2026_12_05.md), Abschnitt 3; [Usability-Durchgang M1](USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md) (A3); [Sammellauf rote Prüfer](SAMMELLAUF_ROTE_PRUEFER_2026_12_05.md), Nacharbeit Runde 2 (a) und (c).

## Ziel / Problem
1. **A3:** Nach einem zweiten Rechtsklick im Einsatz ist „Ausführen (G)“ grau, die Taste G wirkt nicht, es gibt keine Meldung.
2. **`playtest_20261109_singleplayer_loop_smoke` 43/1:** Das Halten an `ship_return` startet nicht.
3. **`campaign_five_actual_sorties_verifier` 252/1:** Zeitlimit „actual combat defeats outpost guards“ im Windbruch-Einsatz.

## Sinnhaftigkeit / Ursache
- **A3:** Nachgestellt im echten Kampagnenauftrag 1. Der zweite Rechtsklick traf das gelandete Schiff. Ein Rechtsklick aufs Schiff ist der bestehende Befehl „Aufsitzen“ (`_try_board_by_right_click_on_ship`, A2/A3 Aufsitzen). Steht der Trupp schon am Zugang, sitzt er sofort auf und ist nicht mehr am Boden (`_is_fireteam_runtime_active` = falsch). „Ausführen“ ist dann zu Recht gesperrt. Die Rückmeldungen „Aufsitzen: FT1“ und „FT1 an Bord“ kannte die HUD-Übersetzung (`mission_a5_hud_layout._player_command_feedback`) nicht. Sie zeigte eine leere Zeile, danach überschrieb eine Phasenmeldung („P0 PRE COMPLETE“) den Text. Weitere Rechtsklicks setzten still Wegpunkte („WAYPOINT SET“, ebenfalls leer im HUD). Der Tooltip von „Ausführen“ sagte „erst Fireteam wählen und Order planen“.
- **ship_return (Skirmish):** `_hex_interaction_stop_state` verlangte für `ship_return` immer den Kampagnen-Rückkehrkontext (`_campaign_return_context`). Ohne Kampagne ist der leer. „Im Radius“ blieb deshalb immer falsch und das Halten startete nie, obwohl der Trupp am Zugang stand und die Interaktion „usable“ meldete. `_campaign_return_crew_near` regelt denselben Fall schon so: „Non-campaign uses keep their existing interaction contract“. Spielfehler im Skirmish mit gelandetem Schiff, kein Prüferproblem.
- **Windbruch:** Nachgestellt mit `windbruch_einsatz_kampf_probe` (Speicherpunkt nach drei Aufträgen, dann derselbe Ablauf wie `campaign_five_actual_sorties`, rund 6 min), zweimal rot. Landung auf der Deckmitte (-1658,2845). Der Trupp erreicht das Kampfgebiet. Der TAKE-Befehl des Truppführers endet mit `unreachable_target` am Endziel, Feld (29,33). Er steht rund 400 Einheiten vor den Wachen, die Wachen stehen still, alle haben 100 HP, niemand schießt. Die Wachen selbst sind von seinem Standort aus erreichbar (`plan_hex_ground_actor_approach` ok bei Radius 96 und 128). `_repair_unreachable_take_goal` (`scripts/tactical/fireteam_movement_controller.gd`) sucht nur für Zwischenziele einen Ausweichplatz. Beim Endziel gibt es keinen, der Auftrag ruht dann still. Das ist ein Spielfehler in der Bewegungslogik, kein Kartenproblem und keine reine Prüfererwartung: Ein Spieler mit TAKE auf diesen Punkt bliebe genauso stehen.

## Zustandsbesitz
Plan, Wegpunkte und Ausführung gehören dem Missionscontroller (`_plans`, `_exec`), Bewegung der Hex-Laufzeit in `SimulationRoot`. Die Änderungen lösen keinen Zustand heraus; wo eine Meldung ergänzt wird, liest sie den bestehenden Zustand.

## Umfang
- `scripts/tests/mission_tactical_sandbox_controller.gd` (nur diese Sitzung bis zum Push).
- Je Befund ein kurzer Prüfer unter `scripts/tests/`.
- Prüfererwartungen werden nur geändert, wenn ein Vertrag unter `docs/dev/` das trägt.

## Nicht-Ziele
Kartendaten, Karten-Loader/-Generator, `explorable_homebase.gd`, GLB/Importe, Prop-/Asset-Kataloge, Kampagnen- und Sternkarten-Code. Ist ein Befund nur dort lösbar, wird er an den Dirigenten gemeldet.

## Relevante Dokumente
- `docs/dev/ui_native_design_contract.md` (Meldungen, deutsche Texte)
- passende Missions-/Interaktionsverträge unter `docs/dev/`

## Akzeptanz
- A3: Entweder bleibt „Ausführen“ nach dem zweiten Rechtsklick nutzbar, oder der Spieler bekommt eine klare deutsche Meldung, warum nicht. Ein abgelehnter Wegpunkt lässt den letzten gültigen Plan bestehen.
- ship_return: Das Halten startet, sobald der Trupp am Schiffszugang steht, oder die Prüferursache ist belegt und behoben.
- Windbruch: Spielfehler oder Prüferproblem ist belegt; ein Spielfehler ist behoben, ein Prüferproblem nur mit Vertragsgrundlage angepasst.

## Betroffene Dateien
- `scripts/tests/mission_tactical_sandbox_controller.gd`: `_selected_fireteams_not_on_ground_feedback`, `_native_command_feedback` (neu), Rückmeldung in `_try_open_waypoint_menu_at_position` und `request_immediate_move_from_screen`, Tooltip von „Ausführen“, `ship_return`-Bedingung in `_hex_interaction_stop_state` nur in der Kampagne.
- `scripts/ui/mission_a5_hud_layout.gd`: `_player_command_feedback` kennt „Aufsitzen: …“ und „… an Bord“.
- Neu: `scripts/tests/einsatz_ausfuehren_rechtsklick_verifier.gd`, `scripts/tests/ship_return_halten_ohne_kampagne_verifier.gd`, `scripts/tests/windbruch_einsatz_kampf_probe.gd` (Nachstellung, bleibt rot bis zur Folgekarte).

## Lokale Prüfung
Je Befund ein kurzer Prüfer, vorher rot, nachher grün. Lange Läufe (über etwa 10 Minuten) nur nach Ankündigung beim Dirigenten, kein Nachlauf über 30 Minuten.

## Ergebnis
- A3: Der Rechtsklick aufs Schiff bleibt „Aufsitzen“. Das HUD meldet jetzt „Trupp geht zum Schiff und steigt ein“, „Trupp ist an Bord · Aussteigen mit „Absetzen““ und, solange der Trupp nicht am Boden ist und keine andere Meldung ansteht, „Trupp muss zuerst aussteigen“. Das gilt auch nach weiteren Rechtsklicks und nach G. Der Tooltip von „Ausführen“ nennt den Ausweg „Absetzen“. Wegpunkte dürfen weiter vorgeplant werden, wie bisher beim Absetzen. `einsatz_ausfuehren_rechtsklick_verifier` vorher 40/3, nachher 43/0.
- ship_return: `ship_return_halten_ohne_kampagne_verifier` vorher 4/1, nachher 5/0. `playtest_20261109_singleplayer_loop_smoke` vorher 43/1, nachher 44/1: Das Halten an `ship_return` läuft durch, neuer letzter Fehler siehe offene Punkte.
- Windbruch: Ursache eingegrenzt, nicht behoben (siehe oben und offene Punkte). Keine Prüfererwartung geändert.
- Nachbarn: `aufsitzen_zielschiff_verifier` 14/0, `playtest_20261110_plan_mode_verifier` failed=0, `playtest_20261105_mission_hud_groups_verifier` 231/0, `mission_a5_dichte_verifier` 185/0. Vorbestehend rot und auf dem alten Stand gleich: `ui_native_r3_mission_readout_verifier` 116 Prüfungen/6 Fehler, `ui_a5_native_hud_verifier` 356/24 (Kachelmaße 52 gegen 64). `review_completion_hex_use_verifier` verlangt einen eigenen Benutzerordner (`SB_REVIEW2_USER_DIR`) und lief nicht.
- Nur headless geprüft, kein Bildbeleg.

## Risiken / offene Punkte
- **Windbruch (Folgekarte):** Was TAKE tun soll, wenn das Endziel unerreichbar ist, entscheidet die Bewegungslogik in `fireteam_movement_controller.gd`, zum Beispiel ein Ausweichplatz am Endziel oder eine Meldung an den Spieler. Das ist kein kleiner Fix im Controller. `campaign_five_actual_sorties_verifier` bleibt bei 252/1.
- **Skirmish-Upload:** `playtest_20261109_singleplayer_loop_smoke` erwartet nach `ship_return` den Status `pending_upload`. Im Skirmish gilt `_enforce_sequence` nicht (`singleplayer_campaign_state.gd:513`), der Auftrag schließt direkt ab („completed“). `campaign_introduction_contract.md` (Z. 14–17) sagt nur, dass Skirmish „ohne diese Kampagnenreihenfolge“ läuft. Ob der Heim-Upload im Skirmish entfällt, steht dort nicht ausdrücklich. Die Erwartung bleibt deshalb unverändert, die Entscheidung liegt beim Nutzer oder Dirigenten.
- **A6-Rest (Zusatzpunkt):** nicht umgesetzt. `preview_station_craft_admission` prüft nur `FIELD_LANDING.validate`. Polisa-Pads haben aber eigene Ausstiegsanker (`_hex_ship_unload_anchor`, Laufsteg), `_field_landing_has_exit` nutzt den gewöhnlichen Ausstiegsversatz. Eine gemeinsame Funktion braucht zuerst einen roten Polisa-Nachweis, sonst kann sie gültige Pads abweisen. Für (b) setzt `_validate_ground_ship_pose` den Winkel aus `craft.approach_angle` mit dem Rückfall `_get_approach_angle_name()`; ob das beim Polisa-Klick auseinanderläuft, ist nicht nachgestellt.
- Der Rechtsklick aufs Schiff sitzt ohne Rückfrage auf. Das ist die bestehende Regel und bleibt so.
