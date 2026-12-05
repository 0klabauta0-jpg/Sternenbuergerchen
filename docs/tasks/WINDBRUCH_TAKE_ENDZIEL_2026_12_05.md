# Windbruch: unerreichbares Nehmen-Endziel (2026-12-05)

Herkunft: [Spielfehler im Einsatz](SPIELFEHLER_EINSATZ_2026_12_05.md), Befund 3 (Windbruch) und offener Punkt „Windbruch (Folgekarte)“.

## Ziel / Problem
Im Windbruch-Einsatz meldet die Hex-Bewegung das Endziel des Nehmen-Befehls (TAKE) des Truppführers, Feld (29,33), als `unreachable_target`. Der Trupp bleibt rund 400 Einheiten vor den Wachen stehen, niemand schießt, `campaign_five_actual_sorties_verifier` läuft ins Zeitlimit (252/1).

## Ursache
`_repair_unreachable_take_goal` in `scripts/tactical/fireteam_movement_controller.gd` brach ab, sobald der Etappenanker auf dem Endziel lag. Nur Zwischenziele bekamen einen Ausweichplatz, und dieser lag höchstens vier Schritte vom Mitglied entfernt. Das ist ein Logikfehler, kein Kartenfehler: Jeder Spieler mit TAKE auf ein solches Feld bliebe genauso stehen.

## Zustandsbesitz
Unverändert. Ausführungszustand und Zielslots bleiben im MovementController (`_execution_by_fireteam`), Bewegung und Ankunft bei der Hex-Laufzeit in `SimulationRoot`. Kein Zustand wird herausgelöst.

## Umfang
- `_repair_unreachable_take_goal`: Beim Endziel wird dieselbe Suche genutzt, aber bis 24 Schritte weit (höchstens 1801 Felder) statt vier, und das eigene Feld zählt mit. Ergebnis ist das erreichbare Feld am nächsten am alten Ziel. Die Ankunft dort schließt den Befehl über den bestehenden Abschlussweg ab.
- Vertrag: Abschnitt „Unerreichbares Nehmen-Endziel“ in `docs/dev/fireteam_behavior_modes_contract.md`.
- Neue Prüfer `scripts/tests/take_unerreichbares_endziel_verifier.gd` (kleines Testgelände) und `scripts/tests/windbruch_take_endziel_erreichbar_verifier.gd` (echte Windbruch-Karte, ohne Einsatzsimulation).
- `review_completion_hex_use_verifier`: Erwartung „Endziel wird nicht repariert“ durch „Endziel wird auf das nächste erreichbare Feld repariert“ ersetzt (Vertrag oben).

## Nicht-Ziele
Kartendaten, Karten-Loader, `mission_tactical_sandbox_controller.gd`, Meldungen im HUD, Zwischenziel-Suche (bleibt bei vier Schritten).

## Akzeptanz
- Unerreichbares Endziel: Ausweichplatz ist erreichbar und liegt so nah wie möglich am alten Ziel, auch mehr als vier Schritte entfernt.
- Der Trupp läuft wirklich dorthin (Hex-Bewegung, kein Teleport) und der Befehl schließt ab.
- Zwischenziele verhalten sich wie vorher.

## Betroffene Dateien
- `scripts/tactical/fireteam_movement_controller.gd`
- `scripts/tests/take_unerreichbares_endziel_verifier.gd` (neu)
- `scripts/tests/windbruch_take_endziel_erreichbar_verifier.gd` (neu)
- `scripts/tests/review_completion_hex_use_verifier.gd`
- `docs/dev/fireteam_behavior_modes_contract.md`

## Lokale Prüfung
Auf Wunsch des Nutzers nur kurze Prüfer, keine Einsatzsimulation. Jeder Lauf headless in einem Wegwerfprofil.

## Ergebnis
- `take_unerreichbares_endziel_verifier` vorher 3/4, nachher 7/0. Ausweichplatz (6,0) liegt sechs Schritte entfernt, der Trupp erläuft ihn, Nehmen schließt ab.
- `windbruch_take_endziel_erreichbar_verifier` vorher 6/1, nachher 12/0. Echte Karte, Truppführer am Sammelpunkt (23,43) wie in `campaign_five_actual_sorties`. Prüft: (1) Endziel wird als `unreachable_target` erkannt, (2) Ausweichplatz (27,30) ist laut Wegsuche erreichbar und wird wirklich erlaufen, Nehmen schließt ab, (3) höchstens 3 Felder vom alten Ziel (genau 3), (4) Wache 501 Einheiten entfernt, innerhalb des Gefechtsbereichs 640 aus `campaign_five_actual_sorties`. Die Suche dauert 11 bis 14 ms (Grenze 100 ms). Ohne Schrittgrenze waren es 3,7 s, deshalb die Grenze von 24 Schritten.
- Befund: Auf der nackten Karte ist (29,33) vom Sammelpunkt aus erreichbar, der Truppführer kommt dort an. Die Unerreichbarkeit im Einsatz kommt aus dem Laufzeitzustand des Einsatzes (Terrain-Revision 133212, Hindernisse oder Belegung), nicht aus dem Gelände. Der Kartenprüfer nimmt deshalb das begehbare, aber abgeschnittene Feld (29,27), das (29,33) am nächsten liegt.
- `review_completion_hex_use_verifier` 66/0 vorher und nachher. Die Erwartung „Endziel wird nicht repariert“ ist durch „Endziel wird auf das nächste erreichbare Feld (2,0) repariert“ ersetzt, Vertrag siehe oben.
- Vorbestehend rot, auf dem alten Stand gleich: `mission_take_order_completes_when_clear_verifier` 27/3 (`instantiate` auf null, Modelle fehlen im gelesenen Importcache), `task_404_fireteam_movement_posture_bridge` 13/9 (Haltung beim Vorrücken).
- Weitere Nachbarn grün (nur nachher): `take_occupied_target_verifier` 111/0, `task_443_fireteam_take_behavior_control` 31/0, `hex_movement_verifier` 47/0, `task_460_fireteam_movement_avoidance_stability` 21/0.
- In jeder Ausgabe stehen `ERROR: No loader found` für die Barlow-Schriften aus dem Autoload `GlobalEscapeMenu`. Das ist ein Artefakt des gelesenen Importcaches.

## Offen für den Playtest des Nutzers
- `windbruch_einsatz_kampf_probe` (rund 6 min) und `campaign_five_actual_sorties_verifier` (zuletzt 252/1, über 10 min) sind auf Wunsch des Nutzers nicht gelaufen. Ob der Trupp im echten Windbruch-Einsatz jetzt bis zu den Wachen kommt und schießt, ist nur über die Bewegungslogik belegt, nicht im Einsatz.

## Risiken / offene Punkte
- Die Suche beim Endziel läuft höchstens 24 Schritte weit und einmal je Bewegungsbefehl, Feld und Kartenrevision. Liegt das nächste erreichbare Feld weiter weg, bleibt der Trupp auf dem besten Feld innerhalb dieser Grenze.
- Die Ursache der Unerreichbarkeit im echten Einsatz ist nicht nachgestellt (siehe Befund). Meldet die Wegsuche dort auch den Ausweichplatz als unerreichbar, wird bei jedem neuen Bewegungsbefehl erneut gesucht (je rund 14 ms). Das zeigt erst der Playtest.
- Belegte Felder sperren die Suche. Steht ein Trupp in einem engen Gang hinter Kameraden, kann der Ausweichplatz näher am Trupp liegen als nötig.
