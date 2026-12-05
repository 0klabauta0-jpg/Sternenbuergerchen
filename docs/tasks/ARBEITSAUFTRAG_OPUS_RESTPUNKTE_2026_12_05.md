# Arbeitsauftrag: Restpunkte und Codex-Befunde für einen Opus-Orchestrierer (2026-12-05)

Dieser Auftrag richtet sich an eine eigene Sitzung auf Opus (`claude-opus-5-5`). Er ersetzt keine Task-Datei: Jeder Punkt, der umgesetzt wird, bekommt vorher seine eigene Task-Datei nach `AGENTS.md` §4.

## 1. Ziel

Die offenen Punkte vom 05.12. und acht Fehler aus einem Codex-Review in kleinen, abnehmbaren Schritten beheben. Der Auftrag ist in Etappen geteilt. Nach jeder Etappe hält die Sitzung an und berichtet; die nächste Etappe beginnt erst nach Freigabe des Nutzers.

## 2. Ausgangslage

- `origin/main` steht auf `349dd06b3`. Das lokale `main` (`179260b92`) hat denselben Inhalt.
- Das Codex-Review prüfte den älteren Stand `27c3e6f74`. Seitdem kamen 81 Commits dazu. Zeilennummern aus dem Review können verschoben sein; die Nummern in diesem Auftrag gelten für `349dd06b3`.
- Vorbestehend rot und nicht Teil der Abnahme, solange Etappe D nicht läuft: `satellite_massif_verifier` 9/6, `massif_landing_probe` 38/3, `editor_e2_bestuecken_verifier` 82/2, `outpost_blocking_verifier` 107/23, `gebaeude_dach_verifier` 17/2, `orbit_om_map_verifier` 80/2.
- Eine andere Sitzung arbeitet auf `task/fuehrung-nachfolge-kampagne-20261205` (Worktree `.claude/worktrees/fuehrung-nachfolge-20261205`) an der Truppführer-Nachfolge und ändert den Gefechtstreiber. Diesen Zweig und Worktree nicht anfassen. Vor jedem Merge prüfen, ob er inzwischen auf `main` liegt.

## 3. Rahmen: Modelle

Der Orchestrierer läuft auf Opus und vergibt Arbeit an das kleinste Modell, das sie sicher erledigt.

| Arbeit | Modell |
|---|---|
| Suchen, Aufrufer finden, Prüfer starten und Ergebniszeile melden, fehlgeschlagene Prüfzeilen zusammenfassen | Haiku |
| Prüfer schreiben, eng beschriebene Behebung an einer bis drei Dateien, Task-Datei und Statuseintrag entwerfen | Sonnet |
| Speichern und Laden, Bewegungslaufzeit, Mehrspieler-Vertrag, alles mit unklarer Ursache | Opus |

- Mit dem kleineren Modell beginnen. Erst nach einem gescheiterten Versuch mit benanntem Grund eine Stufe höher gehen.
- Eine Änderung unter etwa 30 Zeilen in einer Datei macht der Orchestrierer selbst. Ein Agent kostet für so etwas mehr als die Änderung.
- Fable wird nicht verwendet.

## 4. Rahmen: Token sparen

- Die Pflichtdokumente aus `AGENTS.md` §2 liest der Orchestrierer einmal je Sitzung. Agenten bekommen einen Auszug von höchstens 15 Zeilen und den Pfad des einen Vertrags, den sie brauchen.
- Große Dateien nie ganz lesen: `scripts/tests/mission_tactical_sandbox_controller.gd` (über 35.000 Zeilen), `scripts/meta/meta_layer_flow.gd` (über 11.000 Zeilen). Dort nur suchen und Ausschnitte lesen.
- Der Nachweis ist der Prüfer: erst rot, dann ändern, dann grün. Eine zweite, unabhängige Prüfung durch einen Agenten gibt es nur bei A1 und A4 (Speichern und Laden) und in Etappe C (Mehrspieler). Dieser Agent läuft auf Sonnet und bekommt nur den Diff und die Task-Datei.
- Höchstens eine Nacharbeitsrunde je Punkt. Danach den Rest als offenen Punkt in die Task-Datei schreiben und weitergehen.
- Zusätzliche Arbeit, die unterwegs auffällt, wird gemeldet und nicht mit erledigt.
- Nach einer Änderung läuft der Prüfer zur Änderung plus höchstens drei Nachbarn, die denselben Zustandsbesitzer lesen. Einen Sammellauf gibt es einmal am Ende der Etappe.
- Lange Prüfer laufen im Hintergrund. Nicht abfragen, während sie laufen. Von der Ausgabe nur Exit-Code, Ergebniszeile und `FAIL`-, `SCRIPT ERROR`- und `Parse Error`-Zeilen lesen.
- Agentenberichte haben höchstens 15 Zeilen: geänderte Dateien, Prüferzahlen, offene Punkte.
- Keine HTML-Berichte und keine Bildbelege, außer ein Punkt verlangt sie ausdrücklich.
- Vor Beginn jeder Etappe nennt der Orchestrierer in zwei Sätzen Umfang und geschätzte Dauer. Dauert eine Etappe länger als etwa zwei Stunden, hält er an und berichtet.

## 5. Rahmen: Plattenplatz und Aufräumen

Die letzte Nacht hat mit neun Agent-Worktrees rund 36 GB belegt. Das soll sich nicht wiederholen.

- Freien Platz auf C: am Anfang und am Ende jeder Etappe messen und im Bericht nennen.
- Je Etappe genau ein Worktree mit einem Integrationszweig, zum Beispiel `integration/rest-a-20261205`. Die Punkte laufen darin nacheinander als Task-Zweige (`task/<name>`), die in den Integrationszweig gemergt werden.
- Agenten arbeiten in diesem einen Worktree, immer nur ein schreibender Agent zur selben Zeit. Keine eigenen Worktrees für Agenten (`isolation: "worktree"` nicht verwenden).
- Der Godot-Cache (`.godot`) wird in diesem Worktree einmal erzeugt und nach der Etappe mit dem Worktree entfernt. Kopien des Projekts nach `AGENTS.md` §3 ohne `.godot`, Overlay- und Snapshot-Ablagen anlegen.
- Jeder Prüflauf bekommt ein Wegwerfprofil (`APPDATA` und `SB_REVIEW2_USER_DIR` auf einen Ordner im Scratchpad). Nach dem Lauf wird der Ordner gelöscht. Löschbefehle nur mit ausgeschriebenem Pfad, nie mit einer ungeprüften Shell-Variablen.
- Von Protokollen bleibt je Etappe eine kleine Sammeldatei mit den Ergebniszeilen. Alles andere wird am Ende der Etappe gelöscht.
- Nach dem freigegebenen Push: Worktree austragen, gemergte Zweige löschen (nur wenn sie in `origin/main` enthalten sind), `git worktree prune`, freien Platz melden. Am Ende bleibt lokal nur `main`.
- Fremde Worktrees und fremde Prozesse nicht beenden und nicht löschen. Mit Pfad und Grund auflisten.

## 6. Rahmen: Git und Projektregeln

- Nie direkt auf `main` arbeiten. Commit und Push nur nach Freigabe des Nutzers, für jeden Push neu.
- Dateien einzeln mit Pfad zum Commit hinzufügen, kein `git add -A`. Im Hauptcheckout liegen viele ungetrackte `.import`-Dateien, die sonst mit eingecheckt werden.
- Commits enden mit `Co-Authored-By: Claude Opus <noreply@anthropic.com>`.
- `docs/IMPLEMENTATION_STATUS.md` ist kein gültiges UTF-8. Neue Einträge bytegenau per Skript hinter der Kopfzeile `# IMPLEMENTATION_STATUS` einfügen, nicht mit einem Textwerkzeug bearbeiten.
- UI hält keine Gameplay-Wahrheit. Jede Task-Datei nennt den Zustandsbesitzer.
- Alte Spielstände dürfen verfallen. Eine Migration für Formate ist nicht nötig; Test-Spielstände müssen laufen.
- Prüfer starten: `<godot> --headless --path . -s res://scripts/tests/<name>.gd` mit `C:\Users\bjoer\AppData\Local\Programs\Godot\Godot_v4.6.2-stable_win64_console.exe`. Bestanden heißt Exit 0, Ergebniszeile vorhanden, kein `SCRIPT ERROR` und kein `Parse Error`. Der Skill `sternenbuergerchen-godot` beschreibt die Abläufe.
- Sonderfälle: `campaign_active_mission_continue_verifier` braucht `POLISA_TEST_PROFILE=1`; `gelaende_ge2_landmarke_fenster_verifier` braucht `SB_GELAENDE_LANDSCHAFT=1`, `gelaende_ge4_geroell_cache_verifier` braucht `SB_GELAENDE_LANDSCHAFT=0`.

## 7. Etappe A: acht Fehler aus dem Codex-Review

Reihenfolge wie nummeriert. Alle acht Stellen sind am Stand `349dd06b3` gegengelesen. Die Belege von Codex liegen in `C:\Users\bjoer\AppData\Local\Temp\sb_bergbau_review_0a704b5d65b4426f853be802465f53a3` und `C:\Users\bjoer\AppData\Local\Temp\sb_nav_review_ba0c8467cb234b4fa098889e2025831e` (Prüfskripte und Protokolle, je unter 2 MB). Die Skripte dort können als Vorlage für die roten Prüfer dienen. Die Ordner gehören nicht dieser Sitzung und bleiben liegen.

### A1 Verkauf nach „Fortsetzen" wird als alter Verkauf quittiert

- **Stelle:** `scripts/meta/singleplayer_services_presenter.gd`, Zeilen 1251, 1266 und 1278. Die Belegnummer entsteht aus `get_instance_id()` und einem Klickzähler. Beide beginnen in jedem Programmlauf gleich.
- **Beleg:** `sale-2.log` zeigt nach dem Laden dieselbe Nummer `services-sell:62612571931:1`, die Antwort trägt `"replayed": true`, das Guthaben bleibt bei 534. Marktkauf und Tanken bauen ihre Nummer genauso.
- **Richtung:** Die Belegnummer muss über Programmläufe hinweg eindeutig sein. Bevorzugt vergibt der Besitzer der Versorgung die Nummer oder einen Sitzungsanteil, der mit dem Spielstand weiterzählt. Die Oberfläche darf eine Antwort mit `replayed` nicht als neuen Verkauf melden.
- **Abnahme:** Ein Prüfer verkauft, speichert, lädt in einem frischen Zustand und verkauft erneut: Das Guthaben steigt. Ein doppelter Klick im selben Lauf bucht weiter nur einmal. Dasselbe für Kauf und Tanken.
- **Modell:** Sonnet für Prüfer und Behebung, eine Gegenprüfung auf Sonnet.

### A2 Schiffskachel „Aufnehmen" verliert das angeklickte Schiff

- **Stelle:** `scripts/tests/mission_tactical_sandbox_controller.gd`, `get_selected_team_boarding_snapshot` ab Zeile 35411. Zeile 35413 liest das Schiff aus der Missionsidentität und nimmt kein angeklicktes Schiff entgegen. Kachel und Rechtsklick laut Review um Zeile 35147.
- **Beleg:** Nur am Code gelesen, kein Laufbeleg.
- **Richtung:** Die Schiffs-ID der Kachel und des Rechtsklicks bis in `request_selected_team_boarding` durchreichen. Der Zustand bleibt bei `_transport_state`.
- **Abnahme:** Zwei gelandete Schiffe am selben Ort. Ein Klick auf Schiff B schickt den Trupp zu B, und die Rückmeldung steht an B. Mit einem Schiff ändert sich nichts.
- **Modell:** Sonnet. Der Aufbau mit zwei Schiffen kann einen bestehenden Prüfer erweitern (`playtest_schiff_ohne_lz_lage_verifier` oder `pilot_stays_aboard_20261127_verifier` ansehen).

### A3 Ein Verwundeter, der zurückbleibt, sperrt das Aufsitzen der anderen

- **Stelle:** Dieselbe Datei. Zeile 35423 prüft die Höhenstufe für alle noch nicht eingestiegenen Truppmitglieder, bevor Zeile 35425 die Liegenden herausnimmt. Zeile 35444 wiederholt die Prüfung in der Ausführung mit dem ganzen Trupp.
- **Beleg:** Nur am Code gelesen.
- **Richtung:** Eine gemeinsame Hilfsfunktion liefert die Liste der tatsächlich Einsteigenden. Knopf-Freigabe und Ausführung verwenden beide diese Liste.
- **Abnahme:** Ein Liegender auf einem abgetrennten Plateau, zwei Einsatzfähige am Schiff: „Aufsitzen" ist frei und gelingt. Ohne Ausfall bleibt die Meldung zur Höhenstufe wie bisher.
- **Modell:** Sonnet. A2 und A3 berühren dieselbe Funktion und laufen nacheinander im selben Task-Zweig.

### A4 Umgeleiteter Bewegungsbefehl verliert beim Laden seinen Ankunftsnachweis

- **Stelle:** `scripts/core/hex_movement_command_runtime.gd`. `redirected_from` wird in Zeile 469 gesetzt und in Zeile 238 gelesen, fehlt aber im Export in Zeile 614.
- **Beleg:** `review_clean.log` zeigt die Ankunft vor dem Speichern als erledigt. Der vorhandene `hex_goal_unfit_occupant_verifier` (Zeile 152) prüft nur, ob sich das Laden vorbereiten lässt, nicht den Zustand nach dem Übernehmen.
- **Richtung:** Das Feld mit exportieren und beim Laden wiederherstellen. Prüfen, ob die Formatprüfung des Speicherstands das Feld annimmt.
- **Abnahme:** Den Prüfer um einen Schritt erweitern: laden, den geladenen Zustand wirklich übernehmen, dann mit dem ursprünglichen Ziel fragen. Das nächste Speichern meldet kein `mission_movement_pending`.
- **Modell:** Opus für die Behebung, eine Gegenprüfung auf Sonnet.
- **Grenze:** Der offene Punkt „Speichern während einer laufenden Bewegung ist gesperrt" (B1) gehört nicht dazu. Nur notieren, ob dieser Fehler einen Teil davon erklärt.

### A5 Umleitung versucht kein zweites Nachbarfeld

- **Stelle:** Dieselbe Datei, Zeilen 455 bis 477. Je Ring wird genau ein bestes Feld gewählt; scheitert der Weg dorthin, bleibt der Befehl bei `unreachable_target`.
- **Beleg:** `review_alternative_clean.log`: Die Automatik wählt (0,2) und bleibt stehen; der direkte Befehl auf (1,0) kommt an.
- **Richtung:** Nach einem Fehlschlag das Feld ausschließen und das nächstbeste wählen, mit fester Obergrenze. Kein neuer Versuch je Bild; die Zahl der Wegsuchen im Prüfer zählen (`AGENTS.md` §5).
- **Abnahme:** Der Engpass-Fall aus dem Beleg kommt an. Die Fälle K1 und K2 des vorhandenen Prüfers bleiben grün (kein Pendeln, kein Umleiten ins Leere).
- **Modell:** Opus. Nach A4 im selben Task-Zweig.

### A6 Die Pleiteprüfung rechnet die Restnachfrage des Händlers je Schiff neu

- **Stelle:** `scripts/meta/singleplayer_runtime_adapter.gd`, `_bankruptcy_sellable_proceeds`, Zeilen 2591 bis 2604. `get_sellable_proceeds` wird je Schiff aufgerufen.
- **Beleg:** `market.log`: Schätzung 68, gemeinsame Nachfrage 34, der zweite Verkauf wird mit `demand_full` abgelehnt.
- **Richtung:** Die Behälter je Ort sammeln und die Versorgung je Ort einmal fragen.
- **Abnahme:** Zwei Schiffe mit je einem Dünger bei Nachfrage 1 ergeben 34. Zwei Orte werden weiter getrennt gerechnet.
- **Modell:** Sonnet oder der Orchestrierer selbst.

### A7 „Abbauen / Bergen" wählt die Person mit vollem Rucksack

- **Stelle:** `scripts/core/location_resource_runtime.gd`, Zeilen 158 bis 160. `_use_guard` (ab Zeile 168) prüft Reichweite und Werkzeug, nicht den Platz im Rucksack.
- **Beleg:** `mining-clean.log`: Die zweite Person hätte Platz, gewählt wird die erste, nach vier Sekunden kommt „Rucksack voll", alle acht Benit bleiben liegen.
- **Richtung:** Die Platzprüfung des Weltbefehls wiederverwenden (laut Review vorhanden; erst suchen).
- **Abnahme:** Die Person mit Platz wird gewählt. Hat niemand Platz, kommt die Ablehnung sofort und nicht erst nach Ablauf der Arbeitszeit.
- **Modell:** Sonnet.

### A8 Die Missionsuhr in der Basis zeigt nach dem Fortsetzen `--:--`

- **Stelle:** `scripts/meta/meta_layer_flow.gd`, `_build_meta_mission_timer_text`, Zeilen 9303 bis 9308. Die Anzeige rechnet aus `_active_mission_started_at_msec`.
- **Beleg:** `timer-clean.log`: Die Simulation meldet 180 Sekunden, die Navigation zeigt `--:--`.
- **Offen vor der Behebung:** Zeile 11119 setzt den Startwert bei einem Ladeweg bereits. Zuerst klären, welcher Ladeweg ihn auslässt.
- **Richtung:** Eine Zeitquelle. Die Anzeige liest die Restzeit dort, wo der Kampfcontroller sie führt.
- **Abnahme:** Nach dem Fortsetzen zeigen Basisleiste und Kampfcontroller dieselbe Restzeit.
- **Modell:** Sonnet.

### Abschluss der Etappe A

Ein Sammellauf über die geänderten Prüfer und diese Nachbarn: `gefechts_save_feuerpause_verifier`, `gefechts_save_fortsetzen_verifier`, `mission_actor_checkpoint_verifier`, `stable_mission_lifecycle_checkpoint_verifier`, `hex_goal_unfit_occupant_verifier`, `side_jobs_campaign_flow_verifier`, `campaign_active_mission_continue_verifier`, `playtest_einsatz_rueckweg_verifier`, `pilot_stays_aboard_20261127_verifier`, `aschental_pumpstation_campaign_verifier`. Danach Statuseintrag, Bericht, Freigabe abwarten, pushen, aufräumen.

## 8. Etappe B: Folgepunkte vom 05.12.

| Nr. | Punkt | Vorgehen |
|---|---|---|
| B1 | Speichern ist während einer laufenden Bewegung gesperrt (im Prüfer etwa 36 s nach der Feuerpause). | Erst Ursache und Aufwand klären und dem Nutzer einen Vorschlag machen. Nicht ohne Freigabe umbauen. |
| B2 | Alarmierte Streifen sowie verzögerte und mehrfache Wellen sperren das Speichern. | Wie B1: Vorschlag, dann Freigabe. |
| B3 | Editor: Zugangsprüfung kennt keine Höhenstufen; falscher Alarm im kleinen geschlossenen Hof; Undo und Redo prüfen den Zugang nicht neu. | Je ein roter Prüfschritt in `editor_ed5_laeden_nacharbeit_verifier`, dann beheben. |
| B4 | Editor: `get_place_presentation()` kopiert je Mausbewegung die ganze Ortsdarstellung. | Vorher und nachher messen (`AGENTS.md` §5). |
| B5 | `gefechts_save_feuerpause_verifier` misst eine Zeitgrenze in Wanduhrzeit und kann unter Last rot werden. | Auf Simulationszeit umstellen. |
| B6 | Speichersperre: Das Durchreichen des Besitzers bis zum Speicherhinweis (`meta_layer_flow.gd`, Speicherweg) ist nur am Code gelesen. | Eine Prüfzeile in `campaign_save_blocked_text_verifier` oder einem Flow-Prüfer. |
| B7 | Speichersperre: Eine Altsperre ohne Besitzerdatei blockiert bis zu 300 s. | Nur beheben, wenn es ohne Risiko für laufende Schreibvorgänge geht; sonst begründet offen lassen. |
| B8 | Bildbelege für Läden und Feuerpause fehlen; keine Karte enthält einen Laden. | Nur auf Wunsch des Nutzers. |

## 9. Etappe C: drei offene Befunde aus dem Code-Review vom 04.12.

- **C1 Anflugwinkel im Mehrspieler** (`scripts/multiplayer/multiplayer_snapshot_contract.gd:336`): Ändert ein Mitspieler den Anflugwinkel bei laufender Absetzfolge, springt seine Anzeige zurück, und sein Befehl wird nie quittiert. Der Host legt die Wahl in `next_approach_angle` ab, der Snapshot-Vertrag reicht das Feld nicht durch, und `mission_network_command_receipts.gd:252` vergleicht weiter `approach_angle`.
- **C2 Host-Pause für späte Clients** (`scripts/core/world_pause_runtime.gd:71`): Ein Client, der während einer Host-Pause beitritt oder gerade die Szene wechselt, läuft unpausiert weiter. `_process` löscht die manuelle Pause auf jedem Rechner ohne Weltkontext, und der Host schickt den Zustand nur beim Verbinden und bei Änderung.
- **C3 Landschaftsschalter** (`scripts/ui/main_menu_screen.gd:929`): Das Hauptmenü kennt `terrain_landscape` nicht, speichert aber das ganze Einstellungs-Wörterbuch aus seinem Stand beim Szenenstart. Eine Änderung aus dem Esc-Menü geht dabei verloren.

Jeder Befund wird zuerst gegen den aktuellen Code geprüft. C1 und C2 laufen auf Opus mit einer Gegenprüfung, C3 auf Sonnet.

## 10. Etappe D: veraltete oder rote Prüfer

Für jeden Fall zuerst entscheiden, ob der Prüfer veraltet ist oder der Code falsch. Eine Erwartung wird nur angepasst, wenn die Task-Datei den Grund nennt. Haiku startet die Prüfer und fasst die fehlgeschlagenen Zeilen zusammen; Sonnet entscheidet und ändert.

- `orbit_om_map_verifier` 80/2: prüft eine Platzierung der Schiffsgruppen, die seit `70c4a2287` anders ist.
- `satellite_massif_verifier` 9/6: liest noch das alte Startfeld (7, 11).
- `massif_landing_probe` 38/3: Plateau-Fall (184, −2).
- `editor_e2_bestuecken_verifier` 82/2, `outpost_blocking_verifier` 107/23, `gebaeude_dach_verifier` 17/2: Ursache unbekannt.
- `side_job_report_b1_verifier`, `campaign_chapter_one_sortie_verifier`, `campaign_intro_loop_smoke`, `character_identity_consistency_verifier`: veraltete Prüfzeilen, Stand prüfen.
- `tools/orte_verschieben_a4.py:25` trägt noch `PAD = (7, 11)`.
- Wegpunkt 2 der Streife `wreck_looter_route` (Aschental) ist zu Fuß nicht erreichbar.

## 11. Etappe E und F: nur nach Auswahl des Nutzers

- **E, übrige Pakete aus `docs/reports/CODEREVIEW_2026_12_04.html`:** SP3–SP6, SP8, ST6; MC1–MC8, KE3–KE8; MP1–MP8, ST7, ST8; HB1–HB8; HU3–HU8; ST1–ST4; DO1, DO2. Der Orchestrierer legt dem Nutzer zuerst eine Liste mit je einer Zeile und einer Aufwandsschätzung vor und wartet auf die Auswahl.
- **F, ältere Themen:** Schiffsschaden dauerhaft speichern, Transport über einen Neustart, Kampagnen-Durchlauf im Windows-Paket, Leistungsmessungen, Blankenstein und Teamheimaten.

## 12. Entscheidungen, die beim Nutzer liegen

Diese Punkte werden nicht umgesetzt, sondern im Etappenbericht wieder vorgelegt:

- ~~Ein abgelehntes Speichern kann einen ungesehenen Gegner verraten.~~ Entschieden am 05.12.: wird hingenommen, keine Änderung (siehe Abschnitt 14).
- SP7: Rekruten mit Rolle Sanität oder Technik als Truppführer, doppelte Namen, die Story-Rekruten Robin Seidel und Mika Brandt.
- Lage der Kräfte-Plakette auf der Sternkarte.
- 54 Worktrees unter `C:\dev\SternenBuergerchen-worktrees` und der hängende Godot-Prozess 49564 (Konsolenhülle 33536, gestartet am 04.12.2026 um 10:25), der `polisar-klinik-ringsicht-20261204` hält. Der Orchestrierer darf dazu eine Liste mit Größe, Zweig und „in `origin/main` enthalten: ja/nein" erstellen. Gelöscht wird nur nach Freigabe.
- Der leere Restordner `.claude\worktrees\agent-a53187e656e2166f6` und der Ordner `C:\Users\bjoer\AppData\Local\Temp$D`.

## 13. Etappenbericht

Höchstens eine Bildschirmseite:

1. Was jetzt anders ist, je Punkt ein Satz.
2. Prüfer mit Zahlen, getrennt nach neu, Nachbarn und vorbestehend rot.
3. Was offen bleibt und was nur headless geprüft ist.
4. Freier Platz vorher und nachher, entfernte Worktrees und Zweige.
5. Eine Frage: pushen und die nächste Etappe beginnen?

## 14. Nachtrag vom 05.12. mittags: Ziel „korrekt spielbar", Reihenfolge und Unteraufgaben

Vorgabe des Nutzers: Das Spiel soll möglichst bald korrekt spielbar sein. Beim Speichern sind einfache Lösungen gewollt, keine weiteren Umbauten.

### Entscheidungen

- **Verratener Gegner:** Dass ein abgelehntes Speichern einen ungesehenen Gegner verrät, wird hingenommen. Keine Änderung. Im Vertrag `docs/dev/` zum Gefechtsspeichern als bewusste Grenze eintragen (ein Satz).
- **B1 und B2 (Speichersperre bei Bewegung, Alarm und Wellen):** Kein Umbau, die Sperren bleiben. Einfache Lösung: Der Speicherhinweis sagt, worauf der Spieler warten muss („Bewegung abwarten", „Gefecht läuft"), und ein Prüfer zeigt, dass Speichern nach dem Warten wieder geht und keine Sperre hängen bleibt. Hängt mit A4 zusammen.

### Reihenfolge

Etappe A läuft. Danach gilt diese Reihenfolge statt B, C, D, E in der alten Anordnung. Jeder Schritt ist eine Unteraufgabe für genau einen Agenten. Die Haltepunkte bleiben: nach jedem Block Bericht und Freigabe.

**Block 1: Spielbarkeit sichern**

| Nr. | Unteraufgabe | Modell | Fertig, wenn |
|---|---|---|---|
| S1 | Den Kampagnen-Durchlauf von Anfang bis zur ersten Heimkehr als Prüfer grün bekommen. `campaign_intro_loop_smoke` und `campaign_chapter_one_sortie_verifier` erst ansehen: veraltete Prüfzeilen anpassen (Grund in der Task-Datei), echte Fehler als eigene Unteraufgabe melden. | Haiku sichtet, Sonnet ändert | Durchlauf-Prüfer grün oder jeder rote Punkt mit Ursache benannt |
| S2 | Die roten Prüfer sichten: `outpost_blocking_verifier` 107/23, `gebaeude_dach_verifier` 17/2, `editor_e2_bestuecken_verifier` 82/2, `massif_landing_probe` 38/3, `satellite_massif_verifier` 9/6, `orbit_om_map_verifier` 80/2. Je Prüfer ein Satz: veraltet oder echter Fehler, und ob er das Spielen betrifft. | Haiku | Tabelle mit sechs Zeilen; keine Änderung |
| S3 | Die veralteten Fälle aus S2 anpassen, dazu `tools/orte_verschieben_a4.py:25` (`PAD = (7, 11)`). | Sonnet | betroffene Prüfer grün |
| S4 | Echte Fehler aus S1 und S2, die das Spielen betreffen, je einzeln beheben. | Sonnet, Opus nur bei Speichern oder Bewegung | je Fehler roter, dann grüner Prüfer |
| S5 | B1/B2 nach der einfachen Lösung oben. | Sonnet | Hinweistexte und Prüfer wie beschrieben |
| S6 | Wegpunkt 2 der Streife `wreck_looter_route` im Aschental erreichbar machen. | Sonnet | Streife läuft ihre Runde im Prüfer |
| S7 | Eine kurze Playtest-Liste für den Nutzer: 10 bis 15 Schritte, die er von Hand spielt (Start, Einsatz, Speichern in Feuerpause, Laden, Handel, Bergung, Aufsitzen, Heimkehr). Als Abschnitt in die Task-Datei von Block 1. | Orchestrierer selbst | Liste liegt vor |

**Block 2: Kleinkram mit Wirkung im Einzelspieler**

| Nr. | Unteraufgabe | Modell |
|---|---|---|
| K1 | C3 Landschaftsschalter wird vom Hauptmenü überschrieben. | Sonnet |
| K2 | B5 Feuerpausen-Prüfer auf Simulationszeit. | Sonnet |
| K3 | B6 Prüfzeile für den Sperrenbesitzer im Speicherhinweis. | Haiku |

**Block 3: Auswahl für später**

| Nr. | Unteraufgabe | Modell |
|---|---|---|
| L1 | Aus `docs/reports/CODEREVIEW_2026_12_04.html` die Pakete SP, MC, KE, HB, HU, ST, DO, MP als Liste: je Befund eine Zeile, betrifft das Spielen ja/nein, Aufwand klein/mittel/groß. Nach Spielbarkeit sortiert. Keine Änderung. | Sonnet |
| L2 | C1 und C2 (Mehrspieler), Editor-Punkte B3 und B4, B7 und die älteren Themen aus Etappe F bleiben liegen, bis der Nutzer aus L1 auswählt. | – |

Alle Rahmenregeln aus den Abschnitten 3 bis 6 gelten weiter: ein Worktree, ein schreibender Agent zur selben Zeit, Profile und Protokolle löschen, höchstens eine Nacharbeitsrunde, keine Zusatzarbeit ohne Meldung.
