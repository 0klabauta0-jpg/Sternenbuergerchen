# A4 Schritt 0 „Klären und messen“ – Bericht (29.11.2026)

Nur gelesen und gemessen. Kein Spielcode geändert, keine Karte geschrieben. Neu: `scripts/tests/massiv_vorpruefung_probe.gd` (Messprobe, kein Prüfer). Lauf `v0p1`, Stand main `cdbca1c22`, 42 s, 0 Skriptfehler, Import vorher 0 Fehlerzeilen. Messzeilen der Probe beginnen mit `VP|`.

## Ergebnis zuerst
1. **Umsetzen gibt es nicht.** Ein gelandetes Schiff kann starten, fliegen und wieder landen, aber nur auf dem Feld, von dem es gestartet ist. Neue Landezone nach dem Start ist nicht vorgesehen.
2. **Mindestgröße einer Landefläche: Landemitte mit Ring ≥ 7** (sicher für jede Form, beide Schiffe, jede Blickrichtung). Ring ≥ 8 legt den ganzen Rumpf auf die Oberseite (ohne Randfeld). Der vorläufige Wert „≥ 50 Felder mit Ring ≥ 8“ ist deutlich mehr als nötig (siehe B).
3. **Gegner mit unerreichbarem Ziel hängen nicht und laufen nicht im Kreis.** Sie suchen einmal die ganze Landmasse ab (≈ 37 s Spielzeit stehend), danach „blockiert“, ohne Bewegung. Rechenzeit gering (nativ ≈ 60 ms insgesamt).
4. **Landeprüfung fragt nirgends nach Erreichbarkeit zu Fuß.** Landen auf Inseln ist heute schon erlaubt und möglich.

## a) Umsetzen: Zustände, Übergänge, was fehlt

Zustände einer Schiffskarte (Controller `scripts/tests/mission_tactical_sandbox_controller.gd`):
- `waiting` (Karte, noch kein Anflug). Nur hier darf eine Landezone gesetzt werden: `_can_request_mission_dropship_card_lz` `:15005-15011`; `_place_lz_from_screen_position` `:3792`, Prüfung `_validate_campaign_field_lz` `:40373` → `FIELD_LANDING.validate`.
- Anflug `inbound` → `landed` → `unloading` → `complete` (Konstanten `:424-428`, `_update_primary_drop_sequence` `:38350`). `complete` + Schiffsposition = LZ-Position bedeutet „geparkt“ (`_is_parked_campaign_dropship` `:14967-14976`). Absetzen: `request_campaign_crew_deployment` `:14909`; Einsteigen: `request_campaign_crew_boarding` `:14759`.
- Kreisen (Ankunft in der Luft statt Landung, `ARRIVAL_CIRCLE`): Schiff bleibt über der LZ, Trupp an Bord, Karte springt auf `complete` (`:38360-38375`, `_begin_circling_arrival` `:39071` → `request_air_support_arrival`).
- Abflug `outbound` (`_begin_drop_sequence_outbound` `:38862`, `_apply_selected_mission_dropship_return` `:15586`) → Karte `to_fob`/`to_homebase` (`_get_mission_drop_return_state` `:12783`) = Schiff verlässt die Karte, Einsatzende. Nichts im Code setzt eine Karte danach wieder auf `waiting` (Suche nach `= "waiting"`: nur Startwerte, `multiplayer_dropship_bootstrap.gd:83`, `homebase_screen.gd:8045`).

Es gibt aber einen Lufteinsatz mit Schiffsbefehlen „Start / Fliegen / Landen / Kreisen“ (`_on_air_support_card_action` `:14134`, Tasten `:13986`):
- `request_air_support_takeoff` (`scripts/core/simulation_root.gd:8304`) → `_begin_air_sortie` (`:8337`): geparktes Schiff mit Pilot an Bord hebt ab. Der Trupp darf an Bord bleiben (Kommentar `:14531-14533`: Einsatz darf Bodentrupp zurücklassen, Pilot muss `dropship_embarked` sein, `_resolve_air_support_pilot` `:8288`).
- Beim Start wird die Landestelle **einmal festgeschrieben**: `landing_position` und `landing_grid` im Sortie-Eintrag (`:8383`). Danach nur noch gelesen: `request_air_support_landing` `:8388` landet nur, wenn das Schiff dort steht (`not_at_landing_site`); „Landen“ aus der Luft fliegt zur alten Stelle zurück (`_air_begin_return` `:8838`, Ziel `:8841`; Rückkehrschleife `:9285-9292`). `_end_air_sortie` `:8421` stellt die Pose von vor dem Start wieder her (`previous_pose`).
- Folge: Schiff + Trupp können in die Luft und umherfliegen, landen aber nur wieder am Abflugfeld.

Was fehlt genau (nur festgestellt, nicht gebaut):
1. Befehl/Knopf „neue Landezone“ für ein Schiff in der Luft (heute nur im Zustand `waiting`, `:15005`).
2. Prüfung der neuen Stelle mit denselben Regeln wie beim Anflug (`_prepare_ground_ship_landing` `:40304`, `_check_ground_ship_landing_site` `:40326`, Rumpfraster, Belegung durch andere Schiffe).
3. Sortie-Eintrag neu setzen (`landing_position`, `landing_grid`, `previous_pose`), Rückkehr-/Landelogik darauf umstellen (`simulation_root.gd` `:8841`, `:9285-9292`, `:10361`; Speicherformat der Sortie `AIR_SORTIE_ENTRY_KEYS` `:10089` betroffen, also Absprache nötig).
4. Controller-Seite: `_drop_sequence_lz_position`, Schiffsposition und gebundenes Rumpfprofil (`_field_landing_by_craft`) auf die neue Stelle, sonst gilt das Schiff nicht als „geparkt“ (`:14967`) und Aus-/Einsteigen findet den Zugang nicht (`get_campaign_ground_ship_access` `:39714`).
5. Oberfläche: Karte, Anzeige der neuen LZ, Flugabwehr-Anflug für den Flug dorthin (heute freier Flug ohne Anflugplan).

Schritt 4b im Plan („Umsetzen nur falls fehlt“) ist damit nötig.

## b) Rumpfraster und Mindestgröße einer Landefläche

Gemessen mit dem echten `HexGroundShipFootprint.cells_for_body` (`scripts/mission/hex_ground_ship_footprint.gd:12`), Katalogwerte `data/frontier_ship_visual_catalog.json` (Cutlass 12,08 × 16,0, Buccaneer 11,76 × 11,0, Maßstab 0,22, Zellgröße 1), Blickrichtung alle 5° (72 Werte). Landeschiffe: nur `cutlass` und `buccaneer` (`polisa_ground_body_profile.gd:read_bound`: `model_id not in ["cutlass","buccaneer"]` wird abgelehnt). Weitere Landeschiffe gibt es nicht.

| | Rumpffelder | Abstand Mitte → äußerstes Rumpffeld |
|---|---|---|
| Cutlass | 17 (0°/180°), 23 (90°/270°), 35 (diagonal 45°/135°/225°/315°) | 2 bis 3 |
| Buccaneer | 17 (0°/90°/180°/270°), 23 (diagonal) | 2 bis 3 |

Die 7 LZ-Felder (Mitte + 6 Nachbarn, `field_landing_contract.gd:7-24`) liegen immer innerhalb des Rumpfs (Vereinigung = Rumpf, 17 bis 35 Felder). Tragfähigkeit des Rumpfs: `validate_cells` `:41-49` (alle begehbar, gleiche Stufe, ohne Objekt, ohne Rampe). Platz zum Aussteigen: `_exit_anchor` (`hex_ground_deployment_adapter.gd:96`, 256 Schritte) plus Gruppensuche (`hex_ground_admission.gd:5`, 64 Schritte): mindestens 8 freie begehbare Felder außerhalb des Rumpfs.

Gemessen an einem Sechseck-Plateau (Ring d = Abstand zum nächsten Feld außerhalb; Ring 1–3 gesperrt, Ring 4 Randfeld begehbar, Ring ≥ 5 Oberseite, alles Stufe 16), Landemitte gültig für **alle** Blickrichtungen (alle 15°):

| Plateau (Sechseck-Radius) | Felder gesamt | Felder Ring ≥ 8 | gültige Landemitten Cutlass / Buccaneer | davon mit ≥ 8 freien Feldern zum Aussteigen |
|---|---|---|---|---|
| 5 | 91 | 0 | 0 / 0 | 0 / 0 |
| 6 | 127 | 0 | 1 / 1 | 0 / 0 |
| 7 | 169 | 1 | 7 / 9 | 6 / 8 |
| 8 | 217 | 7 | 19 / 23 | 18 / 22 |
| 9 | 271 | 19 | 37 / 43 | 36 / 42 |
| 10 | 331 | 37 | 61 / 69 | 60 / 68 |
| 11 | 397 | 61 | 91 / 101 | 90 / 100 |

Kleinster Ring der gültigen Landemitten: Cutlass 7, Buccaneer 6 (beste Form Sechseck). Das passt zur Rechnung: größter Rumpfabstand 3, Rumpffelder müssen begehbar sein (Ring ≥ 4) → Mitte Ring ≥ 3 + 4 = 7. Das gilt für **jede** Plateauform (Ring ändert sich pro Feld höchstens um 1). Ring ≥ 8 = Rumpf liegt ganz auf der Oberseite (Ring ≥ 5), das sichtsperrende Randfeld (Deckung 25) liegt dann nie unter dem Schiff.

**Mindestgröße (Zahl):**
- Eine Landefläche braucht mindestens **ein Feld mit Ring ≥ 7** (sicher für alle Formen), also ein Plateau von mindestens Sechseck-Radius 7 = **169 Felder** (Radius 6 = 127 Felder reicht nur ohne Platz zum Aussteigen).
- Für „Rumpf ganz auf der Oberseite“ (Ring ≥ 8): mindestens 1 Feld Ring ≥ 8 = Radius 7 (169 Felder), bequem 7 Felder bei Radius 8 (217).
- Gegen den vorläufigen Wert „≥ 50 Felder mit Ring ≥ 8“: das verlangt Radius ≥ 11, also ≥ 397 Felder als Sechseck, und gibt dann 91 (Cutlass) bis 101 (Buccaneer) mögliche Landemitten. Das ist rund das 2,3-Fache des Nötigen und eine reine Wahlfreiheits-Forderung, technisch nicht erzwungen. Vorschlag: Mindest = „≥ 1 Feld Ring ≥ 7 mit 8 freien Feldern zum Aussteigen“ (technisch), Wunsch = „≥ 19 Felder Ring ≥ 8“ (Radius 9, 271 Felder, 36 bis 42 Landemitten). Entscheidung bleibt bei der leitenden Sitzung. Der Wert hängt an den heutigen Katalogmaßen und am Maßstab 0,22.

## c) Gegner mit unerreichbarem Ziel

Code:
- Gegner bekommen ihre Bewegung als Befehle `move_to_position` (`scripts/tactical/enemy_behavior_orchestrator.gd:12-118`, Aufruf `scripts/tests/mission_combat_loop_driver.gd:6447-6489`, Entscheidungsschritt alle `COMBAT_DECISION_INTERVAL_TICKS` = 3, `combat_cadence.gd:12`). Der Treiber prüft die Erreichbarkeit nicht (kein `unreachable`/`blocked` im Gegner-Zweig; nur für Patrouillen `:6558`).
- Die Bewegungslaufzeit (`scripts/core/hex_movement_command_runtime.gd`) behält den Auftrag, solange Ziel/Quelle/Token gleich sind (`fingerprint` `:63`), startet die Suche also nicht jedes Mal neu. Je Auftrag und Tick höchstens 24 Expansionen (`:367`), insgesamt ≤ 96 und ≤ 4 Suchen je Tick (`:9-10`).
- Ist das Ziel auf einer Insel, durchsucht die Regionalsuche die **ganze** Landmasse des Starts, weil sie kein Komponenten-Vorabprüfen hat (`terrain_pathfinder.gd:167-227`, nativ `native_regional.cpp:130-160`). Dann: `search.path.back() != navigation_goal` → Status `blocked`, Grund `unreachable_target` (`:374-378`). Der Gegner bewegt sich nicht. Der Auftrag wird erst wieder aufgenommen, wenn sich Gelände-Revision oder die Menge der stehenden Einheiten (`blocker_signature` `:308`, `:344-352`) ändert; dann beginnt die ganze Suche von vorn. Ändert sich das Ziel (anderes Feld), entsteht ein neuer Auftrag (`:67-73`) und die Suche beginnt ebenfalls neu.
- Die alte Pfadsuche außerhalb der Hex-Laufzeit liefert dagegen den Weg zum nächsten erreichbaren Feld (`simulation_root.gd:6883`, Status `regional_nearest_reachable`); nur zur Kenntnis.

Messung (Satelliten-Karte, 131 072 Felder, heutiger main-Stand): 154 begehbare Zusammenhangsgebiete. Hauptland 53 757 Felder; 76 785 begehbare Felder in 153 Inseln ohne Weg (größte: 10 290 Felder auf Stufe 0, dann 3 022 / 2 422 / 2 051 …). Suche vom nächsten Hauptlandfeld zum Inselziel:

| Suche | Expansionen | Dauer ohne Scheiben | im Spiel bei 24/Tick |
|---|---|---|---|
| unerreichbar, nativ (3 Inseln) | je 53 757 (= das ganze Hauptland) | 60–66 ms | 2 240 Ticks (bei Godot-Standard 60 Ticks/s ≈ 37 s) |
| unerreichbar, GDScript-Rückfall | 53 757 | 5 394 ms | 2 240 Ticks (≈ 2,4 ms je Tick) |
| zum Vergleich erreichbares Ziel, nativ | 549–3 014 | 1–3 ms | 23–126 Ticks (< 2,1 s) |

Antwort: Sie hängen nicht und laufen nicht im Kreis. Sie stehen etwa 37 s still (Suche läuft in Scheiben), dann bleiben sie „blockiert“. Rechenzeit nativ je Suche ≈ 60 ms über 2 240 Ticks (≈ 27 µs je Tick), harmlos. Mit GDScript-Rückfall (z. B. Stufe > 16 oder fehlende DLL) 90-fach teurer, aber ebenfalls in Scheiben und ohne Absturz. Offene Risiken, **nicht gemessen** (kein ganzer Einsatz gelaufen): viele Gegner mit wechselnden Zielen starten die Suche je Zielwechsel neu und belegen bis zu 4 Such-Plätze je Tick; Gegner mit Ziel auf einer Insel bleiben etwa 37 s stehen, bevor die Laufzeit sie als blockiert führt. Entwurf-Punkt 7 („keine Gegner oben in A4“) bleibt damit unkritisch. Nützlich wäre später eine billige Vorabprüfung „gleiche Zusammenhangskomponente?“ im Treiber (die Komponenten kennt `native_navigation.gd:216-226` schon).

## d) Prüft das Landezonen-Setzen die Erreichbarkeit zu Fuß?

Nein. `FIELD_LANDING.validate` (`field_landing_contract.gd:7-25`) prüft nur: Feld vorhanden, 7 Felder begehbar, gleiche Stufe, kein Objekt, keine Rampe, Abstand zu anderen Schiffen. Der Meldetext nennt zwar „erreichbaren Ausstieg“ (`:20`), im Code steht dazu nichts. `validate_cells` (`:41-49`) und `_check_ground_ship_landing_site` (Controller `:40326-40345`) prüfen Rumpf, Belegung und Claims, ebenfalls nicht die Erreichbarkeit. Ausstieg: `_exit_anchor` sucht nur ein freies Nachbarfeld (`:96-112`), `HexGroundAdmission.plan_group` füllt freie Felder (`:5`).

Messung: nach `FIELD_LANDING.validate` sind **46 546** Landemitten im Hauptland gültig und **52 826** auf Inseln ohne Weg. Ganzer Rumpf (Blick 0°) auf Insel: von 298 geprüften Inselmitten tragen 150 (beide Schiffe). Landen auf einem Massiv ohne Aufgang ist also schon heute erlaubt, das Verbot wäre eine neue Regel. Die Abholung (Einsteigen) hängt am Trupp am Boden desselben Gebiets (`_campaign_unit_near_boarding_ship` `:14752`, Radius 128 Weltpunkte, keine Höhenprüfung, `:388`).

## Lauf
- Import (Wegwerf-APPDATA): 0 Zeilen `SCRIPT ERROR`/`Parse Error`.
- `v0p1`: `massiv_vorpruefung_probe`, 42 s (Teil B 14 s, Teil C/D 26 s), Ausgabe `%TEMP%\sb_nachlauf_v0p1\massiv_vorpruefung_probe.out`.
- Schon verbraucht: Kürzel v0p1.
