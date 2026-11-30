# RF-S2 · Pilotenentscheidung beim Einsatz-Continue erhalten (30.11.2026)

Teil der Reviewfixes: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` (Paket S2), Sammelbericht `docs/tasks/REVIEWFIXES_2026_11_30.md`. Branch `task/rf-s2-pilotenwahl-20261130`, Basis `5cf155cba` (main `cbc63dc49` + Doku).

## Ziel / Problem
Wer im gelandeten Einsatz „Pilot steigt mit aus“ wählt, speichert und über Continue fortsetzt, findet nach dem Szenenneuaufbau wieder die Vorgabe „Pilot bleibt an Bord“ vor. Die nächste Absetzung lässt den Piloten dann an Bord (`only_pilot_aboard`, wenn nur er übrig ist).

## Ursache
- `_pilot_stays_aboard_by_craft` (Missionscontroller, `scripts/tests/mission_tactical_sandbox_controller.gd`) ist die einzige Quelle für `_is_pilot_kept_aboard`, `_is_pilot_disembark_selected` und `request_campaign_pilot_disembark_toggle`. Es gibt am Reviewstand keinen Transport-Owner außerhalb des Controllers: alle Transportfelder liegen dort und werden über `transport_checkpoint.FIELDS` gesichert.
- `FIELDS` enthielt die aktuelle Besatzung (`_embarked_unit_ids`, `_deployed_unit_ids`, …), nicht diese Folgeregel. `validate_data` verlangte außerdem genau `FIELDS.size()` Felder, ein zusätzliches Feld hätte alte Stände abgelehnt.
- Die aktuelle Position des Piloten (embarked/deployed) und die Entscheidung über die nächste Absetzung sind zwei verschiedene Zustände und bleiben getrennt.

## Umfang
- `scripts/mission/transport_checkpoint.gd`: neues **optionales** Feld `_pilot_stays_aboard_by_craft` (`OPTIONAL_FIELDS`, Rückfallwert `{}` = Standard `PILOT_STAYS_ABOARD_DEFAULT` = Pilot bleibt an Bord).
  - Export: Entscheidungen je Schiff, auf Schiffe mit Karte und `bool`-Werte begrenzt.
  - Validierung: Feld darf fehlen (alter Stand), sonst `Dictionary`, Schlüssel = bekannte Schiffe (`craft_identities`), Werte `bool`; Feldanzahl exakt `FIELDS` + vorhandene optionale; fremde Zusatzfelder bleiben abgelehnt.
  - Wiederherstellung (`publish`): Feld aus dem Stand, fehlt es → Standard (leeres Dictionary).
  - Der Owner-Stempel (`owner_stamp`) bezieht das Feld mit ein (Änderung zwischen Vorbereiten und Veröffentlichen wird erkannt).
- Controller: **keine Änderung** (Feld, Toggle und Auswertung bleiben unverändert).

## Nicht-Ziele
- Kein neuer Owner / kein Umzug des Feldes aus dem Controller (Folgepunkt des Missionscontroller-Tasks `MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`).
- Keine Orbiterweiterung des aktiven Speicherns; die bestehenden Einschränkungen (nur stabiler, gelandeter Einsatz mit genau einem Besuchsschiff, `campaign_active_scene_preflight`) bleiben. Mehrere Schiffe sind daher nur auf der Checkpointebene des Besitzers prüfbar, nicht über den Menüpfad.
- Keine Schemaänderung (`mission_transport_checkpoint.v1` bleibt; das Feld ist additiv und optional).
- Keine Änderung der Flugbefehl-Quittung / Snapshot-Normalisierung (Paket N2).

## Relevante Contracts / Dokumente
- `docs/tasks/CAMPAIGN_ACTIVE_MISSION_SAVE_2026_11_12.md` (aktiver Einsatzspeicher), `docs/dev/campaign_introduction_contract.md`
- `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` Abschnitt 4 und S2

## Pflichttabelle Zustandsbesitz
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| S2 Pilotenwahl (SHA im Sammelbericht) | Entscheidung je Schiff über die nächste Absetzung („Pilot steigt mit aus“ / „bleibt an Bord“), getrennt von der aktuellen Position des Piloten (`_embarked_unit_ids`/`_deployed_unit_ids`) | Feld `_pilot_stays_aboard_by_craft`: Missionscontroller → **Missionscontroller** (unverändert); neu im Checkpointfeld `fields._pilot_stays_aboard_by_craft` des Transport-Checkpoints (`transport_checkpoint.gd`, optional, Rückfall `{}`) | **keiner** – das Feld bleibt zunächst im Controller, weil es am Reviewstand keinen Transport-Owner außerhalb des Controllers gibt; alle Transportfelder liegen dort. Folgepunkt: im Missionscontroller-Task mit den übrigen Transportfeldern in den Transport-Owner überführen. | Command `request_campaign_pilot_disembark_toggle` setzt, `_is_pilot_kept_aboard` / `_is_pilot_disembark_selected` lesen; Checkpoint exportiert/stellt wieder her | Speichern über Menü, neuer Szenenaufbau, Continue, nächste Absetzung (`pilot_choice_continue_20261130_verifier`); Besitzerebene (`transport_pilot_choice_20261130_verifier`) |

## Akzeptanzkriterien
1. „Pilot steigt mit aus“ gewählt → Menü-Speichern des stabilen gelandeten Einsatzes → frische Szene → Continue: Entscheidung gilt weiter, Pilot weiter an Bord (Position ≠ Entscheidung), Trupp draußen.
2. Zweiter vollständiger Speicher-/Ladezyklus trägt die Entscheidung weiter (erneuter Export).
3. Nächste Absetzung nimmt den Piloten mit (Absetzfolge enthält genau die gespeicherte Person) statt `only_pilot_aboard`.
4. Standardwert: ohne Entscheidung bleibt der Pilot an Bord (bestehender `pilot_aboard_save_20261128_verifier`).
5. Alter Stand ohne Feld lädt und setzt den Standard, auch wenn der Zielcontroller vorher eine Entscheidung hielt.
6. Zwei Schiffe auf Besitzerebene: unabhängige Entscheidungen je Schiff.
7. Kaputte Werte (falscher Typ, fremdes Schiff, kein `bool`, unbekanntes Zusatzfeld) werden abgelehnt.

## Betroffene Dateien
- `scripts/mission/transport_checkpoint.gd`
- neu: `scripts/tests/transport_pilot_choice_20261130_verifier.gd`, `scripts/tests/pilot_choice_continue_20261130_verifier.gd`
- neu: diese Datei

## Lokale Prüfung
Alle Läufe über das serialisierte Godot-Skript im isolierten Profil.
- `res://scripts/tests/transport_pilot_choice_20261130_verifier.gd` → `TRANSPORT_PILOT_CHOICE checks=N failures=M`
- `res://scripts/tests/pilot_choice_continue_20261130_verifier.gd` → `PILOT_CHOICE_CONTINUE passed=N failed=M`
- Regression: `pilot_aboard_save_20261128_verifier.gd` (`PILOT_ABOARD_SAVE`), `pilot_stays_aboard_20261127_verifier.gd` (`PILOT_STAYS_ABOARD`), `transport_checkpoint_verifier.gd` (`TRANSPORT_CHECKPOINT`), `review_completion_command_save_verifier.gd`.

Ergebnisse (vorher = Basis `5cf155cba` plus neue Verifier, nachher = mit Fix):

| Lauf | vorher (Basis + neue Verifier) | nachher (mit Fix) |
|---|---|---|
| `transport_pilot_choice_20261130_verifier` (Besitzerebene, 7 s) | `TRANSPORT_PILOT_CHOICE checks=24 failures=10` | `TRANSPORT_PILOT_CHOICE checks=24 failures=0` |
| `pilot_choice_continue_20261130_verifier` (Menü-Speichern, Szenenneuaufbau, Continue, 2 Zyklen, Absetzung; ca. 160-250 s) | `PILOT_CHOICE_CONTINUE passed=59 failed=5` (Entscheidung nach Zyklus 1/2 verloren, Absetzen `only_pilot_aboard`, Absetzfolge leer, Pilot steigt nicht aus) | `PILOT_CHOICE_CONTINUE passed=66 failed=0` |
| `transport_checkpoint_verifier` | nicht vorher gelaufen | `TRANSPORT_CHECKPOINT checks=66 failures=0` |
| `pilot_aboard_save_20261128_verifier` | nicht vorher gelaufen | `PILOT_ABOARD_SAVE passed=53 failed=0` |
| `pilot_stays_aboard_20261127_verifier` | nicht vorher gelaufen | `PILOT_STAYS_ABOARD passed=61 failed=0` |

Hinweise: Der „vorher“-Lauf des Menüverifiers war noch ohne den Schritt, der den Truppführer vom Ausstiegsfeld wegschickt (Befehl `move_to_position`), die fünf Fehlschläge betrafen genau die Entscheidung. `review_completion_command_save_verifier.gd` bricht ohne `SB_REVIEW2_USER_DIR` am Isolationswächter ab und wurde nicht bewertet; er nutzt `transport_checkpoint.gd` nur als Konstante. Die Worktree-Läufe melden Importfehler für SVG/Fonts (Worktree ohne vollständigen Import); sie betreffen die Szenen nicht. Grün bezieht sich auf den Arbeitszweig, nicht auf einen integrierten Kandidaten.

## Risiken / offene Punkte
- Das Feld bleibt im Missionscontroller (Folgepunkt Controller-Task). Der Checkpoint-Stand ist abwärtskompatibel (Feld optional); ein Stand **mit** Feld lässt sich von einem älteren Build nicht laden (Feldanzahl) – nach Projektregel verfallen alte Spielstände mit neuer Version.
- Der Pilot-Ausstieg nach dem Fortsetzen hängt wie vorher an freien Ausstiegsfeldern (`Ausstieg wartet auf freie Felder`); das ist vorhandenes Verhalten.
- Mehrere Schiffe sind über den Menüpfad nicht prüfbar (aktives Speichern erfasst genau ein Besuchsschiff); abgedeckt nur auf Besitzerebene.
