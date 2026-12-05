# Block 1: Spielbarkeit sichern (2026-12-05)

Teil von Abschnitt 14 aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md). Diese Datei sammelt den Block; Änderungen am Code haben je eine eigene Task-Datei (S5, S6 und die Behebungen aus S4).

## Ziel / Problem
Das Spiel soll bald korrekt spielbar sein. Dafür muss der Kampagnen-Durchlauf bis zur ersten Heimkehr als Prüfer grün werden, und die bekannten roten Prüfer müssen als veraltet oder als echter Fehler eingeordnet sein. Beim Speichern gibt es nur einfache Lösungen, keine Umbauten.

## Zustandsbesitz
Unverändert. Block 1 passt Prüfer, Kartendaten und Hinweistexte an. Gameplay-Wahrheit bleibt bei den bisherigen Besitzern; jede Behebung aus S4 nennt ihren Besitzer in ihrer eigenen Task-Datei.

## Umfang
| Nr. | Unteraufgabe | Modell | Ergebnis |
|---|---|---|---|
| S1 | Kampagnen-Durchlauf sichten: `campaign_intro_loop_smoke`, `campaign_chapter_one_sortie_verifier` | Haiku sichtet, Sonnet ändert | veraltet: Upload gewollt nur an der Polisa-Verwaltung (`ae5f84214`); Prüfer angepasst, Lauf im Sammellauf ([S1](S1_DURCHLAUF_UPLOAD_POLISA_2026_12_05.md)) |
| S2 | Sechs rote Prüfer einordnen | Haiku | alle sechs veraltet; offene Fragen siehe unten |
| S3 | Veraltete Fälle aus S1/S2 anpassen, dazu `tools/orte_verschieben_a4.py:25` | Sonnet | `outpost_blocking` 107/23 → 130/0, `gebaeude_dach` 17/2 → 19/0, `orbit_om_map` 80/2 → 80/0, `editor_e2_bestuecken` 82/2 → 84/0, `satellite_massif` 9/6 → 15/0, `massif_landing_probe` 38/3 → 69/0 (mit S4c); `PAD = (25, -22)` ([S3a](S3A_VERALTETE_PRUEFER_TEIL1_2026_12_05.md), [S3b](S3B_VERALTETE_PRUEFER_TEIL2_2026_12_05.md)) |
| S4 | Echte Fehler, die das Spielen betreffen, einzeln beheben | Sonnet, Opus bei Speichern oder Bewegung | S4a: endgültig gescheiterter Bewegungsbefehl sperrt Speichern nicht mehr ([S4a](S4A_HAENGENDER_BEFEHL_SPEICHERN_2026_12_05.md)); S4b: Außenposten-Taschen geprüft, kein Kartenfehler; S4c: Plateau-Marsch war ein Probenfehler (Rumpfmaske teilt das Plateau zu Recht), `massif_landing_probe` → 69/0 ([S4c](S4C_PLATEAU_MARSCH_2026_12_05.md)) |
| S5 | Speicherhinweis sagt, worauf man warten muss; Sperre löst sich nach dem Warten | Sonnet | erledigt, `speicherhinweis_warten_verifier` 22/0 ([S5](S5_SPEICHERHINWEIS_WARTEN_2026_12_05.md)) |
| S6 | Wegpunkt 2 der Streife `wreck_looter_route` erreichbar | Sonnet | erledigt, `wreck_crater_salvage_verifier` 41/1 → 42/0 ([S6](S6_STREIFE_WRACKFELD_WEGPUNKT_2026_12_05.md)) |
| S7 | Playtest-Liste für den Nutzer | Orchestrierer | siehe unten |

Entscheidung des Nutzers am 05.12.: Ein abgelehntes Speichern darf einen ungesehenen Gegner verraten. Das steht jetzt als bewusste Grenze in `docs/dev/campaign_introduction_contract.md` (Abschnitt Feuerpause).

## Nicht-Ziele
Kein Umbau der Speichersperren (B1, B2), keine Editorpunkte (B3, B4), kein Mehrspieler, keine langen Prüfer je Änderung. Der lange Sammellauf kommt einmal am Ende nach dem Zusammenführen.

## Akzeptanz
- Durchlauf-Prüfer grün oder jeder rote Punkt mit Ursache benannt.
- Tabelle zu den sechs roten Prüfern; die veralteten angepasst und grün.
- Jeder behobene echte Fehler mit rotem, dann grünem kurzem Prüfer.
- Speicherhinweise nennen das Warten; ein kurzer Prüfer zeigt, dass eine Bewegungssperre sich löst.
- Die Streife `wreck_looter_route` läuft ihre Runde im Prüfer.

## S7: Playtest-Liste (von Hand, etwa 30 bis 45 Minuten)

Vorher: alte Spielstände dürfen verfallen. Mit einer neuen Kampagne beginnen.

1. **Start:** Hauptmenü → neue Kampagne. Die Heimatbasis lädt, die Basisleiste zeigt Guthaben und Schiff.
2. **Trupp:** In der Basis Personal und Trupp ansehen, Ausrüstung prüfen (Bergungswerkzeug im Rucksack einer Person für Schritt 9).
3. **Auftrag:** Einen Auftrag annehmen, abheben, über Sternkarte und Orbit zum Zielort fliegen und landen.
4. **Absetzen:** Den Trupp absetzen. Bewegung, Deckung und Feuer auf einen Gegner ausprobieren.
5. **Speichern in Bewegung:** Während der Trupp läuft, speichern. Erwartet: Ablehnung mit Hinweis, auf das Ende der Bewegung zu warten. Nach der Ankunft erneut speichern: Es klappt.
6. **Speichern in Feuerpause:** Nach einem Gefecht etwa 10 Sekunden ohne Schuss und ohne Sichtkontakt warten und speichern. Erwartet: Speichern klappt.
7. **Laden:** Ins Hauptmenü, „Fortsetzen". Erwartet: gleiche Lage, Missionsuhr in Einsatz und Basisleiste gleich (nicht `--:--`), kein doppelter Funkspruch.
8. **Liegender:** Lässt sich eine Person verwunden, mit den anderen zum Schiff gehen und „Aufsitzen" drücken. Erwartet: Die Einsatzfähigen steigen ein, auch wenn die verwundete Person auf einer anderen Höhe liegt.
9. **Bergung:** An einem Vorkommen „Abbauen / Bergen" mit vollem Rucksack einer Person starten. Erwartet: Eine Person mit Platz wird gewählt; hat niemand Platz, kommt die Ablehnung sofort.
10. **Aufsitzen am angeklickten Schiff:** Wenn zwei Schiffe gelandet sind: auf der Schiffskachel des zweiten Schiffs „Aufnehmen" drücken. Erwartet: Der Trupp geht zu diesem Schiff.
11. **Heimkehr:** Aufsitzen, abheben, zur Basis zurück und landen. Erwartet: Ergebnis und Belohnung erscheinen, Fracht liegt im Schiff.
12. **Handel:** Am Handelsort eine Ware verkaufen, speichern, das Spiel ganz beenden, neu starten, „Fortsetzen", wieder verkaufen. Erwartet: Das Guthaben steigt beide Male.
13. **Tanken und Kaufen:** Tanken und einen Gegenstand kaufen. Erwartet: Guthaben sinkt einmal, auch bei Doppelklick.
14. **Notizen:** Alles, was hängt, falsch angezeigt wird oder unklar ist, mit Schrittnummer notieren.

## Betroffene Dateien
Stehen in den Task-Dateien der Unteraufgaben. Diese Datei selbst und `docs/dev/campaign_introduction_contract.md` (Satz zur bewussten Grenze).

## Lokale Prüfung
Nur kurze Prüfer (unter etwa 2 Minuten). Der lange Sammellauf folgt am Ende.

## Risiken / offene Punkte
- **Fragen an den Nutzer:** Sind nach dem Aschental-Umbau 4 statt 8 Landemassive gewollt (`satellite_massif_verifier` verlangt jetzt mindestens 4)? Der Gebäudekatalog `data/frontier_building_visual_catalog.json` hat noch das alte Außenpostenmaß (6,98 statt 27,9 Einheiten), Editor und Spiel passen dort nicht zusammen.
- Die beiden Durchlauf-Prüfer aus S1 laufen erst im Sammellauf am Ende. Fünf weitere Prüfer nutzen noch den alten Heim-Upload und sind vermutlich rot: `campaign_five_actual_sorties_verifier`, `campaign_two_moon_roundtrips_real_verifier`, `campaign_completion_and_exit_save_verifier`, `side_job_report_b1_verifier`, `mission_success_d3_verifier`.
- Die Streife `wreck_looter_route` hat zwischen Hochebene und Tiefland eine lange Etappe (etwa 54 Schritte); eine kurze Runde bräuchte eine Route auf einer Höhenstufe.
- Templanon: Ob die Aufzug-Oberstation im Plateau-Teil vor dem Gebäude ankommt, ist im Spiel noch zu sichten.
- Gesperrte Ausweichzellen (`redirect_excluded`) werden nicht gespeichert; nach dem Laden sperrt ein gescheiterter umgeleiteter Auftrag das Speichern kurz, bis er wieder ruht.
- Ein Marschbefehl auf ein Ziel hinter dem gelandeten Rumpf wird angenommen und endet still bei `unreachable_target`; ob der Spieler eine deutliche Meldung sieht, ist nicht geprüft. Die Landeprüfung erlaubt Landungen, bei denen der Rumpf ein Plateau teilt.
- Alles nur headless geprüft.
