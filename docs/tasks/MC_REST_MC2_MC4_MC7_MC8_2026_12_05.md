# MC4 / TIMEOUT-Zeile / MC2 / MC7 / MC8 / Snapshot-Schluessel (2026-12-05)

Befunde aus [CODEREVIEW_2026_12_04.html](../reports/CODEREVIEW_2026_12_04.html); Vorgaenger [MC3_MC5_MC6_FOLGEFLUGWAHL_2026_12_05.md](MC3_MC5_MC6_FOLGEFLUGWAHL_2026_12_05.md).

## Ziel / Problem und Ursache
- MC4 (Mehrspieler): `apply_authoritative_dropship_command` waehlte zuerst das Zielschiff und stellte die vorherige Auswahl nicht wieder her. Ein bestaetigter Befehl eines Mitspielers fuer Schiff B schaltete die eigene Karte auf B.
- TIMEOUT-Zeile: Laeuft ein Truppbefehl beim Client ab (`... HOST TIMEOUT`), stand das nur im Truppfeedback. `_advance_network_dropship_pending` setzte `_last_command_text` nur fuer Schiffe (`expired`), nicht fuer `expired_fireteams`.
- MC2: Rohe Kartenliste (`_cards.cards`) ist seit R06 nicht mehr nachgefuehrt; Leser `meta_layer_flow.gd:4802` und `transport_checkpoint.gd:30` nehmen die rohe Liste.
- MC7: `clear_selection_after_retire` leerte nur `craft_id`, `state`, `has_lz`; Name, Titel, Pilot, Passagiere, Anforderung blieben und wurden exportiert.
- MC8: `reset()` der drei Owner hat im Spielcode keinen Aufrufer (nur Pruefer).
- Punkt 6: `multiplayer_snapshot_contract.gd` reichte nur `next_approach_angle` durch, nicht die MC5-Schluessel.

## Zustandsbesitz
Unveraendert. Die Auswahl bleibt Sache der Arbeitskopie (`MissionDropshipCardsState`), Quittungen/Ablaufzeiten beim Receipts-Owner (nicht geaendert, nur gelesen). Der Controller setzt nur seine Anzeigezeile.

## Umfang
- MC4: `apply_authoritative_dropship_command` ist jetzt ein duenner Mantel um `_apply_authoritative_dropship_command_to_selection` (bisheriger Koerper). Danach wird die vorherige Auswahl ueber `_select_mission_dropship_craft(previous, false, false)` zurueckgeladen, wenn sie vom Zielschiff abweicht. Die Wirkung liegt weiter auf der Karte des Zielschiffs (die Auswahl legt sie vor dem Wechsel ab).
- TIMEOUT: `_advance_network_dropship_pending` uebernimmt `fireteam_feedback().compact_line` in `_last_command_text`, wenn `expired_fireteams` nicht leer ist. Empfangsdatei unveraendert.
- MC7: `clear_selection_after_retire` leert zusaetzlich Quelle, Name, Titel, Textur, Pilotfelder, `requested`, `passenger_count`. (`reset_after_visit_retire` leert nur Zustand, LZ, Anforderung, Passagiere; Identitaet bleibt dort bewusst, das Schiff bleibt in der Liste.)
- MC8: Einzeiler-Kommentar ueber `reset()` in `mission_direct_unit_orders.gd`, `mission_transport_state.gd`, `mission_drop_sequence_state.gd`. Nichts geloescht.
- Punkt 6: `_normalize_mission_drop_cards` kopiert `next_has_lz_position`, `next_lz_position`, `next_drop_ship_staged` (nur wenn vorhanden, gueltig ueber die vorhandenen Kopierhilfen).

## MC2: keine Wirkung gefunden (nicht geaendert)
- `transport_checkpoint.gd:30` prueft die rohe Liste absichtlich; Z. 39 ersetzt sie danach durch die Projektion. Die R06-Pruefer (`mca_r2c`, `review_r06`) sichern genau, dass Export/Planungsabfrage die rohe Liste nicht veraendern und ein ungueltiger Pilot nicht durch Projektion verdeckt wird. Ein Getter auf die Projektion wuerde diese Zusicherungen brechen.
- Szenario "gewaehltes Schiff ohne rohe Karte": die Auswahl entsteht nur aus einer Karte der Liste, nach Ausmustern ist sie leer (MC7).
- `meta_layer_flow.gd:4802` (frischer Lagerbesuch) sperrt bei jedem Schiff ausser dem eigenen mit Zustand ungleich `ready`; die rohe Karte wird an den ~45 Ablagestellen (u. a. Parken, Folgenende) nachgefuehrt. Ein veralteter Wert fuehrt hoechstens zum vorsichtigen "nicht frisch". Kein konkreter Pfad mit falscher Entscheidung belegt; Konfidenz im Review niedrig. Ohne Laufzeitbeleg kein Umbau.

## Nicht-Ziele
Keine Aenderung an Empfangsdatei, `meta_layer_flow.gd`, `transport_checkpoint.gd`, anderen Mehrspieler-Dateien. Kein Loeschen der `reset()`-Methoden.

## Akzeptanz
- Befehl fuer Schiff 2 laesst die gewaehlte Karte Schiff 1, Planungs-LZ bleibt die von Schiff 1, Wirkung liegt auf Schiff 2.
- Abgelaufener Truppbefehl: Befehlszeile `MOVE ALPHA HOST TIMEOUT`.
- Nach Ausmustern keine Identitaet/Passagiere/Anforderung im Arbeitsstand.
- Vertrag reicht die drei `next_*`-Schluessel durch, ohne Folge fehlen sie.

## Betroffene Dateien
- `scripts/tests/mission_tactical_sandbox_controller.gd`
- `scripts/mission/mission_dropship_cards_state.gd`, `mission_direct_unit_orders.gd`, `mission_transport_state.gd`, `mission_drop_sequence_state.gd`
- `scripts/multiplayer/multiplayer_snapshot_contract.gd` (Sperre fuer diese eine Datei aufgehoben)
- `scripts/tests/mc_rest_mc2_mc4_mc7_mc8_verifier.gd` (neu)

## Lokale Pruefung
`mc_rest_mc2_mc4_mc7_mc8_verifier`: vorher rot 4/5 (MC4 zwei, TIMEOUT, MC7, Punkt 6), nachher 9/0. Nachbarn: `mc3_mc5_mc6` 12/0, `review_r06_checkpoint` 38/0, `mp_receipts_20261205` 19/0, `playtest_schiff_ohne_lz_lage` 8/0, `anflugwahl_continue_20261201` 58/0, `mca_g6_g11_owner_units` 59/0, `mca_r2a_transport_state_units` 41/0, `mca_r2b_drop_sequence_units` 28/0. `review_r02_map_selection` 17/6 (vorbestehend, unveraendert). `mca_r2c_dropship_cards` 55/3: drei Pruefungen beschreiben das alte Verhalten ("Auswahl wechselt auf Schiff 2", "Planungs-LZ folgt der Auswahl (Schiff 2)", "ausgewaehltes Schiff hat keinen LZ" nach einem Fremdbefehl) und sind an die neue Zusage anzupassen.

## Risiken / offene Punkte
- `mca_r2c_dropship_cards_verifier.gd`: drei Pruefzeilen beschrieben das alte MC4-Verhalten (Auswahl wechselt auf Schiff 2) und erwarten jetzt "Auswahl bleibt Schiff 1"; 55/3 -> 58/0 (vom Orchestrierer nachgezogen).
- `air_arrival_circle_verifier` 158/8, `air_defense_approach_landing_verifier` 14/12, `approach_profile_flow_verifier` 22/5 sind mit und ohne diese Aenderungen gleich rot (Gegenlauf mit HEAD-Fassung von Controller, Kartenzustand und Snapshot-Vertrag); Ursache dort ist die Landepruefung "Die gesamte Schiffsflaeche muss frei, eben und tragfaehig sein", vorbestehend.
- Ein Spieler, der selbst Schiff 2 auswaehlt und dann selbst Befehle gibt, ist unberuehrt (Auswahl bleibt dort, wo sie war). Wirkt ein Befehl bei laufender Folge, kostet der Rueckwechsel einen weiteren Ablagedurchlauf.
- Nur headless geprueft.
