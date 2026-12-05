# K3 (B6): Speichersperre nennt den Besitzer im Hinweis (2026-12-05)

## Ziel / Problem
Ist der Spielstand von einem anderen Prozess gesperrt, soll der Speicherhinweis den Besitzer der Sperre nennen: „zweite laufende Spielinstanz" oder, nach einem Speicherfehler im eigenen Lauf, der Rat zum Neustart. Commit `e7fa81d29` hat das für die Kampagnensperre eingeführt. Offen ist, ob der Besitzer den Weg bis zum Hinweis vollständig erreicht und ob das prüfbar abgesichert ist.

## Ursache / Stand
- `scripts/core/save_lock.gd` ermittelt den Besitzer (`holder`: `own`, `other_instance`, `recent_unknown`, `gone`).
- `scripts/meta/campaign_checkpoint_lock.gd` Z. 88 gibt bei belegter Sperre `reason: checkpoint_write_locked` mit `holder` zurück.
- `scripts/meta/campaign_start_configuration.gd` (`save_checkpoint_guarded`, `save_active_checkpoint`) reicht dieses Ergebnis unverändert durch.
- `scripts/meta/meta_layer_flow.gd` (`request_campaign_save`, Z. ~10441-10442) setzt bei `checkpoint_write_locked` das `detail` aus `result["holder"]`.
- `scripts/meta/campaign_save_projection.gd` (`blocked_text`) übersetzt `detail` in den Satz; unbekannte oder leere Werte ergeben den allgemeinen Satz.
- Lücke (nur am Code gelesen, nicht behoben): Einzelne Rückgaben ohne `holder` entstehen über `ATOMIC.is_write_locked` und den Ausstieg „ausstehender Totalverlust" in `scripts/meta/campaign_checkpoint_store.gd` (u. a. Z. 28, 81, 564, 584, 608) und `scripts/meta/campaign_active_checkpoint_store.gd` (Z. 47, 60, 118, 171). Dort kommt der Besitzer nicht an; der allgemeine Satz erscheint.

## Zustandsbesitz
Unverändert. Die Sperrdatei bzw. der Speicherdienst (`save_lock.gd`, `campaign_checkpoint_lock.gd`) besitzt die Sperre und ihren Besitzer. `campaign_save_projection.gd` und `meta_layer_flow.gd` übersetzen nur in Text und speichern keinen Sperrzustand.

## Umfang
- Prüfer `scripts/tests/campaign_save_blocked_text_verifier.gd`: ein Quelltext-Pin, der die Weitergabe `detail = holder` in `meta_layer_flow.gd` absichert.
- Diese Task-Datei.

## Nicht-Ziele
- Kein Spielcode ändern (auch nicht die Lücke oben).
- Kein voller Spielstart, kein Speichertest mit echter Sperre.
- Keine neuen Satztexte.

## Relevante Contracts / Dokumente
- `AGENTS.md` (Zustandsbesitz, Task-Hygiene).
- `docs/tasks/SPERREN_VERWAIST_UEBERNEHMEN_2026_12_05.md` (Ursprungsaufgabe des Besitzer-Hinweises).

## Akzeptanzkriterien
1. `campaign_save_blocked_text_verifier` läuft mit Exit 0, Ergebnis `passed=76 failed=0` (vorher 75/0), ohne SCRIPT ERROR oder Parse Error.
2. Der Grund `checkpoint_write_locked` mit Besitzer `other_instance` ergibt einen Satz, der die zweite Instanz nennt; mit `own` einen Neustart-Rat.
3. Der Quelltext-Pin prüft, dass `meta_layer_flow.gd` den `holder` als `detail` weiterreicht.

## Betroffene Dateien
- `scripts/tests/campaign_save_blocked_text_verifier.gd` (eine Prüfzeile mit Quelltext-Pin)
- `docs/tasks/K3_SPERRENBESITZER_HINWEIS_2026_12_05.md` (neu)

## Lokale Prüfung
- `bash /c/Users/bjoer/AppData/Local/Temp/claude/s/722413279653/scratchpad/run.sh campaign_save_blocked_text_verifier` (Wegwerfprofil, headless).

## Risiken / offene Punkte
- Der Quelltext-Pin prüft nur den Text, nicht das Verhalten. Er schlägt an, wenn die Zeile umformuliert wird, auch wenn die Logik gleich bleibt.
- Die Lücke bei den `ATOMIC.is_write_locked`-Rückgaben ohne `holder` ist ein eigener Folgetask: Besitzer dort ebenfalls aus der Sperre lesen oder den Satz bewusst allgemein lassen.
- Der echte Weg (zweite Instanz hält die Sperre, Speichern im Spiel) ist nicht manuell geprüft.
