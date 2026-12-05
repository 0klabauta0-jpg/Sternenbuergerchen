# SP5: Dauerhafte Ablehnungsgründe beim Speichern mit Handlung (2026-12-05)

Teil von Paket SP aus Abschnitt 14 des [Arbeitsauftrags](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md); Befund SP5 aus `docs/reports/CODEREVIEW_2026_12_04.html`.

## Ziel / Problem
Wird das Speichern aus einem dauerhaften Grund abgelehnt, liest der Spieler „Dieser Zustand kann momentan nicht sicher gespeichert werden.“ Er wartet dann auf einen Moment, der nie kommt.

## Ursache
Von den sieben im Review genannten Gründen hatten vier inzwischen eigene Sätze (`pending_total_loss_unapplied`, `pending_changed`, `checkpoint_changed`, `active_checkpoint_changed`). Für `previous_checkpoint_invalid`, `pending_invalid` und `checkpoint_replace_failed` fiel `CampaignSaveProjection.blocked_text` auf den allgemeinen Satz zurück.

## Zustandsbesitz
Unverändert. `campaign_save_projection.gd` übersetzt nur Gründe in Anzeigetext; die Gründe kommen aus den Checkpoint-Speichern.

## Umfang
Drei Sätze im Textverzeichnis, je mit einer Handlung: beschädigter Stand → ohne Speichern weiterspielen oder neue Kampagne; unlesbarer Verluststand → neu starten und „Fortsetzen“ (das Fortsetzen räumt eine unlesbare Zusatzdatei weg); Ersetzen gescheitert → vermutlich hält ein anderes Programm die Datei offen, gleich noch einmal speichern.

## Nicht-Ziele
Keine Änderung an den Speichersperren selbst (dafür SP3, SP4), keine neuen Gründe.

## Akzeptanz
Die drei Gründe liefern einen eigenen Satz mit Handlung, höchstens 160 Zeichen.

## Betroffene Dateien
- `scripts/meta/campaign_save_projection.gd`
- `scripts/tests/campaign_save_blocked_text_verifier.gd`

## Lokale Prüfung
`campaign_save_blocked_text_verifier` 76/3 → 79/0; `speicherhinweis_warten_verifier` 22/0.

## Risiken / offene Punkte
- Ob „Fortsetzen“ eine unlesbare Zusatzdatei immer wegräumt, hängt am Fall: Eine Datei ohne lesbare Prüfsumme bleibt erhalten (`meta_layer_flow.gd`, Notrettung). Dann hilft der Satz nicht ganz.
- Nur headless geprüft.
