# A8: Missionsuhr der Basisleiste nach dem Fortsetzen (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
Nach „Fortsetzen" eines Spielstands mit laufendem Einsatz zeigt die Missionsuhr in der Basis `--:--`, obwohl der Kampfcontroller eine Restzeit führt (Codex-Beleg: Simulation 180 s, Navigation `--:--`).

## Ursache (vor der Behebung geklärt)
`_enter_location_context` (Zeile 11119) setzt den Startwert über `_location_timer_view_projection`. Gibt es einen `CombatLoopDriver`, liest die Projektion dessen Feld `mission_timer_started_at_msec`. Beim Laden stellt der Treiber seine Laufzeit aber über `restore_checkpoint_elapsed_time` her: Das setzt nur den internen `_mission_started_at_msec` plus einen Versatz, nicht das Feld. Es bleibt 0, und `_build_meta_mission_timer_text` gibt `--:--` aus. Lücke ist also nicht ein fehlender Ladeweg, sondern eine zweite Zeitquelle: Basisleiste und Kampftreiber rechnen getrennt (Weltuhr gegen Simulationsuhr).

## Zustandsbesitz
`CombatLoopDriver` besitzt die Missionszeit (`get_remaining_time_limit_seconds`). `MetaLayerFlow` hält nur einen Anzeigewert für Einsätze ohne Treiber.

## Umfang
`_build_meta_mission_timer_text` liest die Restzeit beim Kampftreiber des aktiven Einsatzes, wenn es ihn gibt, und formatiert sie wie der Kampfcontroller. Ohne Treiber bleibt die bisherige Rechnung.

## Nicht-Ziele
Keine Änderung am Kampftreiber, am Speicherformat oder an den Zeitgrenzen.

## Akzeptanz
Nach dem Fortsetzen zeigen Basisleiste und Kampfcontroller dieselbe Restzeit.

## Betroffene Dateien
- `scripts/meta/meta_layer_flow.gd`
- `scripts/tests/basis_missionsuhr_fortsetzen_verifier.gd` (neu)

## Lokale Prüfung
`basis_missionsuhr_fortsetzen_verifier` (vorher rot, nachher grün), Nachbarn `campaign_active_mission_continue_verifier` (`POLISA_TEST_PROFILE=1`), `gefechts_save_fortsetzen_verifier`.

## Risiken / offene Punkte
- Andere Leser von `mission_timer_started_at_msec` (Projektion für Ortslisten) bleiben nach dem Laden bei 0. Nur gemeldet, nicht mit erledigt.
- Nur headless geprüft.
