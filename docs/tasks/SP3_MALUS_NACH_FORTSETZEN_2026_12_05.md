# SP3: Malus nach „Fortsetzen“ mit Einsatzstand wird nachgeholt (2026-12-05)

Aus dem Code-Review vom 04.12. (Speicherpunkt SP3). Spielerziel: Das Heimspeichern sperrt nicht dauerhaft; die Sperre löst sich selbst.

## Ziel / Problem
Totalverlust, das Spiel wird in der Nachbesprechung geschlossen. Neben dem Basisstand liegt die Malus-Zusatzdatei (`PENDING_TOTAL_LOSS_PATH`, passt zum Basisstand), und der Einsatz-Autosave (`campaign_active`) liegt noch da. „Fortsetzen“ stellt den Einsatzstand wieder her; `_apply_pending_total_loss_penalty` kehrt wegen `active_restore_in_progress` sofort zurück. Nach der Heimkehr verlangte `_commit_home_checkpoint_locked` den in dieser Sitzung leeren `_pending_total_loss_staged_sha256` und lehnte jedes Heimspeichern mit `pending_total_loss_unapplied` ab. Der Fortschritt ging verloren.

## Ursache (am Code geprüft)
- Der Einsatzstand wird beim Totalverlust nicht zurückgezogen: `_on_mission_combat_resolved` staget den Malus (`_stage_total_loss_penalty`, setzt `_pending_total_loss_staged_sha256` nur in dieser Sitzung) und gibt den Einsatz frei. Archiviert wird der Einsatzstand erst beim Debrief-Knopf über `continue_home` (`_prepare_checkpoint_entry_locked`). Schließt das Spiel vorher, bleibt er liegen, und `continue` stellt ihn her.
- `_apply_pending_total_loss_penalty` überspringt bei `active_restore_in_progress` (gewollt, der Einsatz läuft). Danach holte niemand den Malus nach. Endet der fortgesetzte Einsatz erneut mit Totalverlust, findet `_stage_total_loss_penalty` die passende Datei und setzt den Merker. Bei Sieg oder Rückzug blieb das Heimspeichern dauerhaft gesperrt.
- Der Vertrag nannte den Fall schon als ungeprüft (`campaign_casualty_retreat_contract.md`: „`continue` mit gültiger Einsatzdatei plus Zusatzdatei“).

## Zustandsbesitz
Unverändert. Den Malus wendet weiter `MetaLayerFlow._apply_pending_total_loss_penalty` an (Guthaben über den Adapter, Verwundung und Moral im Kader). Die Zusatzdatei gehört `campaign_checkpoint_store.gd`. `CampaignStartConfiguration` entscheidet nur, wann dieser Aufruf nachgeholt wird. Dafür trägt sie einen Merker `_deferred_total_loss_applied` bis zum gelungenen Speichern. Es gibt keinen zweiten Malus-Zustand.

## Umfang
`campaign_start_configuration.gd`, `save_home_checkpoint` (V1-Pfad, vor `capture_home_checkpoint`): `_apply_deferred_total_loss_penalty` ruft den bisherigen Besitzer auf, wenn alle diese Bedingungen gelten:
- Die Sitzung kam über einen Einsatzstand (`active_pending` gesetzt).
- Die Wiederherstellung ist fertig.
- Es liegt kein ungespeicherter Malus vor.
- Die Zusatzdatei passt zum Basisstand.
- Die Datei wurde in dieser Sitzung nicht gestaget.

Der Guard davor stellt sicher: zu Hause, kein Einsatz, am Boden. Nach dem gelungenen Speichern löscht `_finish_deferred_total_loss_penalty` die Zusatzdatei (mit der angewendeten Prüfsumme) und setzt `_total_loss_penalty_unsaved` zurück. Das gleicht dem bestehenden Weg in `_ready`.

Warum beim ersten Heimspeichern und nicht am Ende der Wiederherstellung: Mitten im Einsatz würden Kader-Einheiten verwundet, die gerade im Einsatz stehen. Außerdem bliebe die Zusatzdatei bis zur Heimkehr liegen. Ein neuerer Einsatz-Autosave mit schon abgezogenem Malus plus passender Zusatzdatei könnte dann doppelt zählen.

## Nicht-Ziele
- Kein Umbau des Einsatz- oder Basis-Speicherwegs.
- Keine Änderung an `campaign_save_projection.gd`.
- V4 (Blankenstein) bleibt unberührt.

## Akzeptanz
- Das erste Heimspeichern nach der Heimkehr gelingt. Der Malus wird genau einmal angewendet (2000 → 1500, Anführer verwundet) und mit dem Basisstand gespeichert. Die Zusatzdatei ist danach weg.
- Ein zweites Speichern und ein Neuladen ziehen nichts mehr ab.
- Einmaligkeit: Bricht das Spiel zwischen Anwenden und Speichern ab, ist nichts gespeichert, und der Malus wird beim nächsten Mal wieder genau einmal nachgeholt. Bricht es zwischen Speichern und Löschen ab, ist die Zusatzdatei veraltet und wird beim nächsten Laden ohne Wirkung gelöscht (bestehender Weg).

## Betroffene Dateien
- `scripts/meta/campaign_start_configuration.gd` (Zeilen 20–21, 415–416, 426, 447–470)
- `scripts/tests/sp3_total_loss_after_active_continue_verifier.gd` (neu)

## Lokale Prüfung
- `sp3_total_loss_after_active_continue_verifier`: vorher 10/6 (rot, `pending_total_loss_unapplied`), nachher 16/0. Laufzeit etwa 100 s.
- Nachbarn: `review_pending_loss_schema_verifier` vorher PASS, nachher PASS. `campaign_total_loss_penalty_verifier` mit `T5B_ONLY=P4,P9,P7,P8` nachher 49/0 in 5,5 min; die Einzelzählung ist vorher und nachher gleich: P4 16, P9 10, P7 5, P8 6, keine FAIL. Der volle Lauf dauert über 15 Minuten. Der Ausgangslauf brach im Zeitlimit ab (216 PASS, 0 FAIL bis dahin) und wurde nicht wiederholt.

## Risiken / offene Punkte
- Der Prüfer baut den Zustand nach: Er setzt `active_pending` und leert den Stage-Merker. Er fährt keinen echten Einsatz mit Autosave, Fortsetzen und Heimkehr (zu lang). Der echte Ablauf ist nur am Code geprüft.
- Der nachgeholte Malus erscheint ohne eigene Meldung (nur `print`). Der Spieler sieht beim Heimspeichern Gebühr und Verwundung ohne Debrief-Zeile.
- V4: Dort sperrt `get_save_projection` bei vorhandener Verlustdatei ebenfalls (`pending_total_loss_unapplied`). Der Fall bleibt offen.
- Offen wie bisher: Ein Speichern zwischen Totalverlust und Debrief-Knopf in derselben Sitzung (Stage-Merker gesetzt) lässt den Malus verfallen. Das ist nicht Teil von SP3.
