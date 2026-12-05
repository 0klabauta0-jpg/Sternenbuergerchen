# SP4: Löschen der alten Malus-Datei beim Heimspeichern wiederholen (2026-12-05)

Aus dem Code-Review vom 04.12. (Speicherpunkt SP4). Spielerziel: Das Heimspeichern sperrt nicht dauerhaft; die Sperre löst sich selbst.

## Ziel / Problem
Scheitert beim Start einer neuen Kampagne einmal das Löschen der alten Malus-Zusatzdatei, setzt `_apply_pending_total_loss_penalty` (`meta_layer_flow.gd`) den Merker `_pending_new_campaign_clear_failed`. Das Löschen läuft über `clear_pending_total_loss` mit der beobachteten Version. Mögliche Gründe für das Scheitern: Schreibsperre, Datei geändert, Entfernen fehlgeschlagen. Der Merker wurde nie zurückgesetzt. `_commit_home_checkpoint_locked` lieferte deshalb bei jedem Heimspeichern dieser Sitzung `pending_changed`.

## Ursache
Es gab keinen zweiten Versuch. Der Merker sperrte die ganze Sitzung, auch wenn die Ursache (zum Beispiel eine kurz gehaltene Sperre) längst weg war.

## Zustandsbesitz
Unverändert. Den Merker besitzt `MetaLayerFlow`, die Zusatzdatei `campaign_checkpoint_store.gd` (`clear_pending_total_loss`). `CampaignStartConfiguration.save_home_checkpoint` versucht nur das Löschen erneut und setzt bei Erfolg den Merker zurück.

## Umfang
`_retry_new_campaign_pending_clear` läuft in `save_home_checkpoint` vor `capture_home_checkpoint`, nur wenn der Merker gesetzt ist. Als Erfolg zählen:
- Die Datei fehlt schon (`file_version == "missing"`). Die beim Start beobachtete Version passt dann nicht mehr, deshalb wird das gesondert behandelt.
- Die Datei ist der in dieser Sitzung selbst gestagete Malus (`_pending_total_loss_staged_sha256`). Sie bleibt dann erhalten.
- Das Löschen gegen den aktuellen Dateistand (`clear_pending_total_loss(path, "", current)`) gelingt. Eine alte Datei gilt für die neue Kampagne nie, wie es der Ladeweg für veraltete Dateien auch macht. Vor dem ersten Speichern der neuen Kampagne kann sie noch zum alten Basisstand passen und wird trotzdem gelöscht.

Bleibt die Schreibsperre gehalten oder ist die Datei unlesbar, bleibt der Merker stehen. Die Prüfung in `_commit_home_checkpoint_locked` liefert dann weiter `pending_changed`, und das nächste Speichern versucht es erneut.

## Nicht-Ziele
- Keine Änderung am Startweg in `meta_layer_flow.gd`.
- Keine Änderung an `campaign_save_projection.gd`.
- Keine Änderung an V4.

## Akzeptanz
- Merker gesetzt, alte Datei liegt vor: Das Speichern gelingt, die Datei ist weg, der Merker ist zurückgesetzt, und es gibt keinen Malus aus der alten Datei.
- Merker gesetzt, Datei fehlt schon: Das Speichern gelingt.
- Schreibsperre gehalten: Das Speichern bleibt gesperrt. Nach der Freigabe gelingt es.
- Ein eigener, in dieser Sitzung gestageter Malus bleibt unverändert erhalten.

## Betroffene Dateien
- `scripts/meta/campaign_start_configuration.gd` (Zeilen 413–414, 429–445)
- `scripts/tests/sp4_new_campaign_pending_clear_retry_verifier.gd` (neu)

## Lokale Prüfung
- `sp4_new_campaign_pending_clear_retry_verifier`: vorher 5/5 (rot, `pending_changed`), nachher 16/0. Laufzeit etwa 40 s.
- Nachbarn: `review_pending_loss_schema_verifier` vorher PASS, nachher PASS. `campaign_total_loss_penalty_verifier` mit `T5B_ONLY=P4,P9,P7,P8` nachher 49/0 in 5,5 min; die Einzelzählung ist vorher und nachher gleich: P4 16, P9 10, P7 5, P8 6, keine FAIL.

## Risiken / offene Punkte
- Der Prüfer setzt den Merker von Hand. Ein echtes Scheitern beim Start ist nicht nachgestellt.
- Eine Zusatzdatei, die zwischen Start und Speichern ein fremder Prozess neu schreibt, wird gelöscht, wenn sie nicht der eigene gestagete Malus ist. Das ist für eine neue Kampagne gewollt.
- Die unlesbare Datei bleibt ein Dauerfall bis zum Neustart (selten, nicht umgebaut).
