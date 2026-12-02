# V1-Restore: letzte Versionspruefung unter Kampagnensperre

## Ziel und Ursache

Ein aktiver V1-Checkpoint wird am Continue-Eingang unter Kampagnensperre gelesen. Anschliessend kann der verdeckte Szenenaufbau mehrere Frames warten; vor der bisherigen synchronen World-/Scene-Publikation wird die Dateiversion nicht nochmals unter derselben Kampagnensperre geprueft. In dieser Luecke kann ein zweiter kooperierender Schreiber Heimat, aktiven Stand oder den vorgemerkten Totalverluststand aendern.

## Umfang und Nicht-Ziele

Der Ein-Schiff-Commit erwirbt erst nach der asynchronen Szenenvorbereitung die bestehende verifizierte Kampagnenlease fuer Heimat, Active und Pending. Unter ihr werden die am Eintritt beobachteten Versionen, der aktive Inhalt und der aktuelle Besitzer erneut verglichen; die Lease bleibt bis zum Ende des bestehenden synchronen Commitaufrufs gehalten. Aktive Fremdsperren werden nicht entfernt. Keine Team-/Mehrschifffreigabe, keine Dateiformataenderung und keine pauschale Freigabe weiterer Flugphasen.

## Akzeptanz und Risiken

Gezielte pruefbare Gegenlaeufe muessen belegte Sperre sowie veraenderte Heimat-, Active-, Pending- und In-Memory-Daten vor jeglicher Publikation ablehnen; ein zweiter Prozess darf waehrend gehaltener Lease nicht schreiben. Der echte V1-Save-/Neustart-/Landungsweg und bestehende Ownerpruefer bleiben erhalten. Die bisherige Finalisierung kann nach teilweiser Publikation fehlschlagen: Ein Lock allein beseitigt dieses separate Rollbackproblem nicht. H1-Teamautoritaet, V2-Mehrschiff-World-/Scene-Commit, Sessionrechte und Ruecknahme bei Teilpublikation bleiben gesperrt.

Betroffen: `scripts/mission/campaign_active_world_transaction.gd`, bei Bedarf dessen V1-Aufrufvertrag und isolierte Verifier. Tests und vollstaendige Logs folgen nach Rot-/Gruenlauf.

## Ergebnis

Frischer Import auf `b6e39ccf5` Exit 0 mit UID-Fallbacks und Reporttexturwarnung (`%TEMP%/sb_review_restore_commit_import.log`). Der Rotpruefer meldete den fehlenden Restore-Guard (`%TEMP%/sb_review_restore_guard_red.log`). Der Gegenlauf bestand 17/0, Exit 0, ohne Enginefehler (`%TEMP%/sb_review_restore_guard_green4.log`): Heimat-, Active-, Pending- und vormerkte In-Memory-Aenderungen, ein aus anderen Daten vorbereiteter Kandidat, ungeloeste Dateisperre sowie fremde/freigegebene Lease werden vor dem Commit abgewiesen. Ein realer zweiter Heimatstore-Prozess wird waehrend des tatsaechlichen Commit-Validierungsaufrufs blockiert; nach abgelehntem Commit ist die Lease wieder erwerbbar. Die Datenbindung ist ein Integritaetsvergleich innerhalb des bestehenden veraenderlichen V1-Kandidaten, keine isolierte Sicherheitsgrenze gegen beliebig manipulierende Skripte.

Ein bereits im getrennten Prozess erzeugter echter V1-Anflugstand wurde im neuen Prozess mit gesperrtem Commit fortgesetzt und bis zur einmaligen Landung geprueft: 21/0, Exit 0, zwei UID-Fallbacks, keine Enginefehler/Objektreste (`%TEMP%/sb_review_restore_commit_live_lock_final.log`). Ein Beobachter startete direkt beim synchronen Sichtbarwerden der wiederhergestellten Szene einen zweiten Heimatstore-Prozess, der `checkpoint_write_locked` erhielt; damit war die Lease bis zu diesem realen Publikationspunkt gehalten. Quelle war das Wegwerfprofil `%TEMP%/sb_v1_capture_real2_profile`, kein Nutzerprofil. Dieser Lauf belegt ausschliesslich den bestehenden V1-Ein-Schiff-Pfad; ob eine spaete Finalisierung nach Teilpublikation ruecknehmbar ist, bleibt offen.

## Unabhängiger Integrationsnachlauf
Auf dem aktuellen Freigabestand: Guardprüfung 17/0 in eigenem Temp-Profil, echter Anflug-Save 39/0 und daran anschließender Neustart-/Landungsweg mit konkurrierendem Heimat-Schreiber am Sichtbarwerden 21/0 in einem zweiten frischen Profil; alle Exit 0, je echte Spielszenenprobe zwei bekannte UID-Fallbackwarnungen, keine Enginefehler/Objektreste. Ein erster Versuch hatte irrtümlich das Profil der Guardprobe mit absichtlich ungültigen Dateien wiederverwendet und war mit `invalid_checkpoint_json` gescheitert; der hier genannte Wiederholungslauf nutzte ein neues Profil. Die dokumentierte Reentranz-/Teilpublikationsgrenze bleibt offen; der gezielte Gegenfall reproduziert auch vor diesem Lock-Schnitt.
