# Truppführung und Nachfolge im Kampagneneinsatz

## Ziel / Problem

Bei der Arbeit „Speichern in Feuerpausen“ (`GEFECHTS_SAVE_FEUERPAUSE_2026_12_05.md`) zeigte der Vollvergleich des Kampfgedächtnisses: Im laufenden Kampagneneinsatz war die Führungsliste des Gefechtstreibers (`_fireteam_acting_leads`) leer. Nach dem Fortsetzen aus dem Spielstand stand dort `ft1`. Mit leerer Liste gibt es im Kampagneneinsatz keinen Führungsbonus. Fällt der Truppführer aus, übernimmt niemand: kein „ACTING LEAD“, später kein „LEAD BACK“.

Ziel: Jeder Trupp mit einem Truppführer in der Crew steht nach dem Absetzen in der Führungsliste. Der Führungsbonus liegt an, und nach dem Ausfall des Führers übernimmt ein Vertreter.

## Ursache

`MissionCombatLoopDriver._init_fireteam_leadership()` läuft genau einmal, in `_ready`. Die Funktion liest die eigenen Einheiten über `_get_units(friendly_unit_paths)`. Diese Abfrage liefert nur Einheiten, die im `UnitRegistry` stehen.

Im frischen Kampagneneinsatz gilt `defer_friendly_runtime_activation = true`: Die Crew sitzt beim Aufbau im Landungsschiff und wird erst beim Ausladen registriert, also lange nach dem `_ready` des Treibers. Deshalb findet `_init_fireteam_leadership` keine Einheit, und Mitglieder-, Original- und Vertretungsliste bleiben leer. Später wird die Führung nie mehr erhoben, denn `_update_fireteam_leadership` läuft nur über die schon bekannten Trupps.

Beim Fortsetzen (`campaign_active_scene_preflight`, `defer_friendly_runtime_activation = false`) ist die Crew beim `_ready` schon registriert, deshalb ist dort `ft1` vorhanden. Im Gefecht außerhalb der Kampagne (Skirmish, Testaufbau ohne Landungsschiff) gilt dasselbe.

## Umfang

- Der Gefechtstreiber nimmt Einheiten, die nach `_ready` registriert werden, in die Führungslisten auf. Ausgelöst wird das im Takt, wenn sich die Zahl der eigenen Einheiten aus dem schon vorhandenen Takt-Cache (`_hotpath_friendly_units`) ändert. Bereits geführte Trupps und eine laufende Vertretung bleiben dabei unberührt.
- Neuer Prüfer `scripts/tests/fuehrung_nachfolge_kampagne_verifier.gd` mit einem echten Kampagneneinsatz.

## Nicht-Ziele

- Keine Änderung an der Nachfolgeregel (`_find_best_successor`), an Bonushöhe oder Texten.
- Keine Funkmeldung neu einführen. Der Führungswechsel erscheint wie bisher nur in der Ereigniszeile des Treibers („<id> ACTING LEAD“ / „<id> LEAD BACK“). Über der Einheit erscheint er nicht, weil `TestUnit.WORLD_EVENT_LABEL_ALLOWLIST` diese Texte nicht führt. Das bleibt unverändert.
- Keine Migration alter Spielstände: Wer einen Stand aus der Zeit vor der Behebung lädt, behält die dort gespeicherte (leere) Führung. Der Nutzer verwirft alte Stände bei neuen Versionen.
- Kein Register-Signal und keine Änderung an `UnitRegistry` oder `MissionTestSetup`.

## Zustandsbesitz

Die Führung gehört weiter allein dem Gefechtstreiber (`_fireteam_original_leads`, `_fireteam_acting_leads`, `_fireteam_members`). Die Behebung verschiebt keinen Zustand. Sie ändert nur, wann der Treiber die Führung aus den registrierten Einheiten erhebt. Oberfläche, Aufbau (`MissionTestSetup`) und Register schreiben nichts in diese Listen.

## Relevante Dokumente

- `docs/tasks/GEFECHTS_SAVE_FEUERPAUSE_2026_12_05.md` (Block `combat_memory`, `outcome.acting_leads`)
- `docs/ARCHITECTURE.md` (Registries als Lookup, Treiber als Laufzeitbesitzer)

## Akzeptanzkriterien

1. Echter Kampagneneinsatz (neue Kampagne, Abflug, Landung): Jeder Trupp mit einem Führer-Kennzeichen in der Crew hat nach dem Absetzen einen Eintrag in Original- und Vertretungsliste, und dieser Eintrag ist der gekennzeichnete Führer.
2. Die übrigen Mitglieder tragen den Führungsbonus (Führungswert des Führers × `LEADERSHIP_BONUS_FACTOR`).
3. Nach dem Ausfall des Führers (Schaden über die Effektwarteschlange der Simulation) übernimmt ein kampffähiges Mitglied. Es steht in der Vertretungsliste, der Ereignistext lautet „ACTING LEAD“, und der Bonus geht vom Vertreter aus.
4. Speichern in einer Feuerpause und Fortsetzen ergeben weiter denselben Stand (`gefechts_save_feuerpause_verifier` mindestens 121/0).
5. Nachbarprüfer bleiben grün: `gefechts_save_fortsetzen_verifier` (75/0), `campaign_casualty_roster_verifier` (330/0), `mission_actor_checkpoint_verifier` (17/0), `stable_mission_lifecycle_checkpoint_verifier` (33/0), `funk_persoenlichkeit_20261128_verifier` (121/0).

## Betroffene Dateien

- `scripts/tests/mission_combat_loop_driver.gd`
- `scripts/tests/fuehrung_nachfolge_kampagne_verifier.gd` (neu)
- `docs/tasks/FUEHRUNG_NACHFOLGE_KAMPAGNE_2026_12_05.md`
- `docs/IMPLEMENTATION_STATUS.md`

## Lokale Prüfung

Git Bash, Konsolenversion, eigenes Wegwerfprofil je Lauf (`APPDATA` unter `%TEMP%/sb_*`, `SB_REVIEW2_USER_DIR`, bei Kampagnenprüfern `POLISA_TEST_PROFILE=1`):

```
/c/Users/bjoer/AppData/Local/Programs/Godot/Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://scripts/tests/fuehrung_nachfolge_kampagne_verifier.gd
```

## Risiken / offene Punkte

- Auslöser ist die Zahl der eigenen Einheiten. Ein Tausch der Kennung bei gleicher Zahl löst keine neue Erhebung aus. Im heutigen Spiel kommt das im laufenden Einsatz nicht vor: Neue Crew kommt über Nachschub dazu, und dabei wächst die Zahl.
- „LEAD BACK“ (Rückkehr des Führers nach Behandlung) ist nur über die unveränderte Regel abgedeckt, nicht über einen eigenen Kampagnenlauf.
- Alles ist nur headless geprüft. Bild und Ereignistext im sichtbaren Spiel sind nicht belegt.
- Prüfumgebung (unabhängig von dieser Behebung): Die Tripo-Texturen (`*_Color_*`, `*_ORM_*`, `*_NormalGL_*`) von `frachtcontainer_20261128` und `paket01_requisiten_20261128` sind nicht eingecheckt. In einem frischen Worktree fehlen sie, und die Kartendekoration meldet `SCRIPT ERROR` in `place_reference_dressing.gd:88`. Für die Läufe wurden sie unversioniert aus dem Hauptcheckout kopiert und importiert.

## Ergebnis

Rot vor der Behebung (`fuehrung_nachfolge_kampagne_verifier`, 05.12.): 44/5. Original-, Vertretungs- und Mitgliederliste waren nach dem Absetzen leer, `campaign_pilot` hatte keinen Bonus, und nach dem Ausfall des Führers (`down`) übernahm niemand.

Grün nach der Behebung, jeder Lauf mit Exit 0 und ohne `SCRIPT ERROR` oder `Parse Error`:

| Prüfer | Ergebnis | Dauer |
|---|---|---|
| `fuehrung_nachfolge_kampagne_verifier` | 53/0 | 96 s |
| `gefechts_save_feuerpause_verifier` (mit Pflichtbelegung `acting_leads`) | 123/0 | 687 s |
| `gefechts_save_fortsetzen_verifier` | 75/0 | 404 s |
| `campaign_casualty_roster_verifier` | 330/0 | 604 s |
| `mission_actor_checkpoint_verifier` | 17/0 | 4 s |
| `stable_mission_lifecycle_checkpoint_verifier` | 33/0 | 4 s |
| `funk_persoenlichkeit_20261128_verifier` | 121/0 | 16 s |

Im grünen Lauf übernimmt `campaign_pilot`, die Ereigniszeile meldet „campaign_pilot ACTING LEAD“, und die Originalliste behält `campaign_leader`. Im Feuerpausen-Prüfer ist die Truppvertretung in beiden Pausen belegt und nach dem Fortsetzen gleich. Die zwei neuen Pflichtprüfungen dort wurden gegen den alten Treiber nicht eigens laufen gelassen. Laut Befund der Feuerpausen-Arbeit war die Liste dort aber leer.

Ein erster Durchgang von Ausfall- und Feuerpausen-Prüfer brach ohne Ergebniszeile und ohne Absturzhinweis ab (nach 144 s bzw. 5 s). Einzeln neu gestartet liefen beide vollständig grün durch.
