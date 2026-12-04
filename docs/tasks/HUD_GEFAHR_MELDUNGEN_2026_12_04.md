# HUD: Gefahr-Meldungen bleiben, Meldungen gehen nicht verloren (HU1, HU2)

Anlass: [Code-Review vom 04.12.2026](../reports/CODEREVIEW_2026_12_04.html), Befunde HU1 und HU2. Zweig `task/hud-gefahr-meldungen-20261204`.

## Ziel / Problem

**HU1 – Gefahr-Meldung wird verdrängt.** `MissionShellHud.show_toast` wirft bei vollem Stapel (`TOAST_MAX = 3`) immer die älteste Karte weg, egal welche Stufe. Der Kommentar an den Konstanten verspricht, dass Gefahr bis zur Bestätigung bleibt. Spielpfad: Ein Trupp meldet einen Mann am Boden (Gefahr), danach kommen drei Kontakt- oder Befehlsmeldungen; die rote Karte verschwindet, ohne dass jemand „Verstanden" gedrückt hat.

**HU2 – Meldungen gehen verloren.** `_refresh_toasts` liest je Revisionssprung nur die 8 neuesten Protokolleinträge. Bei ausgeblendeter Taktik-Oberfläche läuft die Abfrage gar nicht (früher Rücksprung in `_refresh`). Spielpfad: Oberfläche 20 s ausgeblendet, 12 Ereignisse, das zweite ist kritisch; beim Einblenden werden nur die 8 neuesten geprüft, die Gefahr-Meldung erscheint nie. Zusätzlich wächst `_seen_events` über den ganzen Einsatz.

## Ursache

- HU1: Verdrängung ohne Blick auf die Stufe (`while _toasts.get_child_count() >= TOAST_MAX: … get_child(0)`).
- HU2: festes `{"limit": 8}` statt Lesen ab der zuletzt gesehenen Revision; `_seen_events` wird nie gekürzt.

Beide Befunde sind am Stand `ca18b0c5b` bestätigt.

## Zustandsbesitz

Das Ereignisprotokoll (`TacticalEventLog`) bleibt die Wahrheit über Ereignisse; das HUD liest es nur und schreibt nichts hinein. Das HUD hält nur Anzeigezustand: welche Karten stehen, welche Gefahr-Meldungen noch auf einen freien Platz warten, welche Ereignis-IDs schon angezeigt wurden und welche Revision zuletzt gelesen wurde. Der Fix löst keinen Zustand aus dem Controller heraus; der Controller bekommt nur eine lesende Durchreiche auf vorhandene Abfragen des Protokolls.

## Umfang

- HU1: Beim Verdrängen zuerst schließende Karten, dann die älteste Info, dann die älteste Wichtig-Karte entfernen. Gefahr-Karten gehen nur über „Verstanden", Klick auf die Karte oder ihren eigenen Zeitablauf (`TOAST_DANGER_SECONDS = 30`).
- HU2: Das HUD liest über die neue Controller-Abfrage `get_tactical_event_log_entries_since(previous_revision)` nur die seit der zuletzt gelesenen Revision neuen Einträge. Sie nutzt die vorhandenen Abfragen des Protokolls `get_projection_id_delta` und `get_entries_by_ids`; ist der Verlauf (64 Revisionen) überschritten, liefert das Protokoll alle aktuellen IDs (`reset`), und das HUD filtert über `_seen_events`.
- `_seen_events` wird begrenzt (siehe Entscheidungen).

### Entscheidung Überlauf (HU1)

- Sichtbar bleiben höchstens `TOAST_MAX = 3` Karten; das Layout (Stapel rechts unter der Schiffskarte) bleibt unverändert, der Stapel wächst nicht über Kopfzeile oder Leiste.
- Stehen schon drei Gefahr-Karten, wartet jede weitere Gefahr-Meldung in einer Warteschlange und erscheint, sobald eine Gefahr-Karte bestätigt oder abgelaufen ist. Die jüngste sichtbare Gefahr-Karte trägt im Titel den Zähler „Gefahr · +N weitere". Die Warteschlange ist auf `TOAST_DANGER_PENDING_MAX = 20` begrenzt; darüber fällt die älteste wartende weg (sie steht weiter im Protokoll).
- Neue Info- oder Wichtig-Meldungen werden nicht eingeblendet, solange der Stapel nur aus Gefahr-Karten besteht (sie stehen im Protokoll). `show_toast` gibt dann `null` zurück, ebenso für eine wartende Gefahr-Meldung.

### Entscheidung Nachholen (HU2)

- Nach einem Revisionssprung, auch nach ausgeblendeter Oberfläche, werden alle neuen Gefahr-Meldungen nachgeholt (mit Warteschlange wie oben).
- Von den übrigen neuen Meldungen (Info, Wichtig) werden höchstens die `TOAST_MAX` neuesten eingeblendet; ältere bleiben nur im Protokoll. So poppen nach einer langen Pause keine Dutzende alter Info-Karten auf.
- Reihenfolge der Einblendung: zeitlich (`created_msec`, dann `event_id`, wie das Protokoll sortiert).
- Der erste Lesevorgang eines Einsatzes markiert den vorhandenen Bestand nur als gesehen (wie bisher).
- `_seen_events` enthält nur IDs, die noch im Protokoll stehen: vom Protokoll gekürzte IDs werden entfernt, bei `reset` wird auf die gelieferten IDs gekürzt. Zusätzlich harte Obergrenze `SEEN_EVENTS_MAX = 256` (älteste zuerst).

## Nacharbeit nach Prüfung

Eine unabhängige Prüfung bestätigte beide Fixes und fand drei Verhaltenspunkte. Sie sind am Code bestätigt und so entschieden:

**Reihenfolge der wartenden Gefahr-Meldungen.** Bisher rückten wartende Gefahr-Meldungen in Ankunftsreihenfolge nach. Bei drei unbestätigten Karten und 20 wartenden (etwa wiederholte `cannot_execute`/`friendly_fire`) erschien ein neues „Mann am Boden" erst nach rund 200 s. Neue Regel:
- Wird ein Platz frei (Bestätigung oder abgelaufene Laufzeit), rückt die jüngste wartende Gefahr-Meldung zuerst nach.
- Gleicher Text wartet nur einmal; kommt er erneut, rückt der vorhandene Eintrag an die jüngste Stelle.
- Steht derselbe Text schon als sichtbare, nicht schließende Gefahr-Karte, entsteht weder eine zweite Karte noch ein Warteeintrag; die Laufzeit der vorhandenen Karte beginnt neu.
- Bei Überlauf der Warteliste (`TOAST_DANGER_PENDING_MAX = 20`) fällt weiterhin die älteste wartende weg.
- Der Zähler „+N weitere" zählt die wartenden Einträge nach dieser Zusammenfassung.

Begründung: Für die Führung zählt die jüngste Lage zuerst. Ältere Gefahr-Meldungen stehen weiterhin vollständig im Protokoll.

**Stufe vor Alter.** Eine Meldung verdrängt nur Karten gleicher oder niedrigerer Stufe; schließende Karten gehen weiterhin zuerst. Eine Info verdrängt also nur Infos. Eine Wichtig-Meldung verdrängt Info, dann Wichtig. Eine Gefahr-Meldung verdrängt Info, dann Wichtig, nie Gefahr. Findet eine Info- oder Wichtig-Meldung kein Opfer, entfällt die Einblendung (`null`); sie steht im Protokoll. Beim Nachholen werden zuerst die ältesten Infos übersprungen, erst dann die ältesten Wichtig-Meldungen; unter den verbleibenden bleibt die zeitliche Reihenfolge.

**Was „keine Gefahr-Meldung geht verloren" genau heißt.** Jede neue Gefahr-Meldung, die das HUD liest, wird sichtbar oder kommt auf die Warteliste. Ausnahmen sind:
- die Kappung der Warteliste bei 20 Einträgen (die älteste wartende entfällt);
- die Zusammenfassung gleicher Texte zu einem Eintrag oder einer Karte.

Im Protokoll bleibt jede Meldung, bis das Protokoll selbst kürzt.

**Bekannte Unschärfe.** Wird ein Eintrag zwischen zwei Lesevorgängen aus dem Protokoll gekürzt und mit derselben stabilen Kennung neu aufgenommen, erscheint er nicht erneut. Das Delta führt die Kennung dann nur als Änderung, nicht als entfernt, sodass sie in `_seen_events` stehen bleibt.

## Nicht-Ziele

Andere HUD-Befunde der Review (Kontexthilfe, Auswahlwinkel, Scroll-Anker, Klickton, Einzug). Kein Umbau des Protokolls oder des Protokoll-Panels, keine Änderung an Stufen, Farben, Größen oder Lage der Karten.

## Relevante Dokumente

- `AGENTS.md`, `docs/CODEX_RULES.md`, `docs/ARCHITECTURE.md`
- `docs/dev/ui_native_design_contract.md` (Abschnitt Nachweis)
- `scripts/tactical/tactical_event_log.gd` (Revision, Delta-Verlauf, Kürzung auf 100)

## Akzeptanzkriterien

1. Eine Gefahr-Karte überlebt drei und mehr nachfolgende Info-/Wichtig-Meldungen und schließt per „Verstanden".
2. Verdrängung: Info vor Wichtig; Gefahr wird nie verdrängt.
3. Mehr als drei Gefahr-Meldungen: höchstens drei sichtbar, Zähler „+N weitere", nach Bestätigung rückt die nächste nach.
4. Mehr als 8 Ereignisse in einem Revisionssprung mit kritischem Ereignis an früher Stelle: Gefahr-Karte erscheint.
5. Dasselbe nach ausgeblendeter Oberfläche (keine Abfrage während der Pause).
6. Nach einer Pause mit vielen Info-Meldungen erscheinen höchstens `TOAST_MAX` davon.
7. `_seen_events` bleibt begrenzt (nicht größer als der Protokollbestand).
8. Kein Ereignis wird doppelt gezeigt, auch nicht nach `reset` des Verlaufs.
9. Stilles HUD kopiert nichts (keine Abfrage ohne Revisionswechsel).
10. Nacharbeit: Die jüngste wartende Gefahr rückt zuerst nach, nach Bestätigung und nach abgelaufener Laufzeit. Gleicher Text wartet nur einmal, und eine sichtbare gleiche Gefahr-Karte beginnt ihre Laufzeit neu. Die Warteliste ist auf 20 gekappt, und der Zähler stimmt nach dem Nachrücken.
11. Nacharbeit: `[Gefahr, Gefahr, Wichtig]` + Info → Info entfällt, Wichtig bleibt. Beim Nachholen entfallen zuerst Infos. Bei mehr als drei Gefahr-Meldungen in einem Sprung sind drei sichtbar, der Rest wartet, und der Zähler stimmt.

## Betroffene Dateien

- `scripts/ui/mission_shell_hud.gd` – Verdrängung, Warteschlange, Lesen ab Revision, Begrenzung.
- `scripts/tests/mission_tactical_sandbox_controller.gd` – lesende Durchreiche `get_tactical_event_log_entries_since`.
- `scripts/tests/review_r13_event_log_verifier.gd` – erweitert um die Fälle oben.

## Lokale Prüfung

- `review_r13_event_log_verifier` (erweitert): erst rot, dann grün.
- Nachbarn: `mission_hud_o10_verifier` (HUD-Rahmen), `review_r13_index_delta_verifier`, `review_r13_panel_revision_probe`, `review_r13_window_panel_verifier` (Protokoll-Panel), Schiffsband-Verifier.
- Bildbeleg 1280×720 mit Gefahr-Karte und drei weiteren Meldungen, sofern vertretbar.

## Risiken / offene Punkte

- Drei Gefahr-Karten plus Zähler sind im Bild nur so hoch wie bisher drei Karten; der Platz unter der Schiffskarte bei 1280×720 ist nur im Bild geprüft, wenn der Bildbeleg vorliegt.
- Ist `max_entries` des Protokolls größer als `SEEN_EVENTS_MAX`, kann nach einem `reset` ein sehr altes Ereignis erneut erscheinen (Standard 100, daher praktisch ausgeschlossen).
