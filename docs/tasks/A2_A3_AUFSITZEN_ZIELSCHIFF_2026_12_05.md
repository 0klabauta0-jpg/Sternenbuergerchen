# A2/A3: „Aufnehmen“ geht zum angeklickten Schiff, Liegende sperren das Aufsitzen nicht (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
- A2: Die Kachel „Aufnehmen“ (und der Rechtsklick auf ein gelandetes Schiff) verliert das angeklickte Schiff. Bei zwei gelandeten Schiffen am selben Ort geht der Trupp zum Schiff des Einsatzes, die Rückmeldung steht am angeklickten.
- A3: Ein Verwundeter, der auf einem abgetrennten Plateau zurückbleibt, sperrt das Aufsitzen der Einsatzfähigen (Meldung zur Höhenstufe).

## Ursache
- A2: `get_selected_team_boarding_snapshot()` liest das Schiff immer aus `singleplayer_mission_identity.craft_id` und nimmt kein Schiff entgegen. `_ship_request_board`, `_try_board_by_right_click_on_ship` und `_ship_boarding_snapshot_for` kannten das Schiff, gaben es aber nicht weiter.
- A3: Die Höhenprüfung lief über alle noch nicht eingestiegenen Truppmitglieder, bevor `_campaign_boarding_casualties` die Liegenden herausnahm; `request_selected_team_boarding` wiederholte sie mit dem ganzen Trupp.

## Zustandsbesitz
Unverändert: Der Transportzustand bleibt bei `_transport_state` (`begin_team_boarding`, `get_team_boarding`). Der Controller sendet die Anforderung nur; es kommt kein neuer Zustand hinzu. Das Schiff reist als Parameter, nicht als Feld.

## Umfang
- `get_selected_team_boarding_snapshot(craft_id := "")` und `request_selected_team_boarding(craft_id := "")`: leer = bisheriges Verhalten (HUD-Knopf ohne Argument). Mit Schiff zählen nur Truppmitglieder dieses Schiffs (`_campaign_craft_crew_ids`), sonst „Trupp gehört nicht zu diesem Schiff“.
- `_ship_request_board`, `_try_board_by_right_click_on_ship`, `_ship_board_team_id`, `_ship_boarding_snapshot_for`, `_ship_band_state` geben das Schiff mit.
- Neue Hilfsfunktion `_campaign_boarding_members(craft, team, scoped)` liefert die tatsächlich Einsteigenden (nicht eingestiegen, ohne Liegende bei aktiven Ausfallregeln). Freigabe und Ausführung prüfen die Höhenstufe beide nur für diese Liste.

## Nicht-Ziele
Kein Tragen von Liegenden, keine Änderung an `request_campaign_crew_boarding`, kein Umbau der Mehrschiff-Zuordnung.

## Akzeptanz
- Zwei gelandete Schiffe: Klick auf Schiff B schickt den Trupp zu B, die Rückmeldung steht an B. Mit einem Schiff ändert sich nichts.
- Liegender auf abgetrenntem Plateau, zwei Einsatzfähige am Schiff: „Aufsitzen“ ist frei und gelingt. Ohne Ausfall (oder bei Einsatzfähigem auf dem Plateau) bleibt die Höhenmeldung.

## Betroffene Dateien
- `scripts/tests/mission_tactical_sandbox_controller.gd`
- `scripts/tests/aufsitzen_zielschiff_verifier.gd` (neu)

## Lokale Prüfung
`aufsitzen_zielschiff_verifier` (vorher rot, nachher 14/14), Nachbarn `pilot_stays_aboard_20261127_verifier`, `playtest_schiff_ohne_lz_lage_verifier`, `playtest_einsatz_rueckweg_verifier`, `campaign_casualty_player_boarding_verifier`.

## Risiken / offene Punkte
- Der Prüfer nutzt einen Fixture-Controller (Ortsfragen gestellt: gelandet, Zugang, Höhenstufe); die Entscheidung und der Transportzustand laufen im echten Code. Ein echter Lauf mit zwei Schiffen und Plateau steht aus.
- Nachgelagert: `_advance_selected_team_boarding` ruft `request_campaign_crew_boarding(craft, team)` mit dem gespeicherten Schiff; sie filtert Besatzung nach Schiff und Trupp. Nur lesend geprüft, nicht mit zwei echten Schiffen gelaufen.
- Bei mehreren Trupps wählt `_ship_board_team_id(craft_id)` jetzt den ersten Trupp, der an diesem Schiff aufsitzen kann.
