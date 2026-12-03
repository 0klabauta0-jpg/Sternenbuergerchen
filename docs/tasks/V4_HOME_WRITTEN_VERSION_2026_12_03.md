# V4-Heimstand: Versionsbindung beim Speichern

## Ziel und Ursache
Ein V4-Schreiber darf keinen zwischenzeitlich von einem anderen Prozess publizierten Heimstand überschreiben. Bisher liest er die Dateiversion nach Freigabe der Schreibsperre erneut und könnte damit die Version eines fremden Schreibers als eigene übernehmen.

## Umfang und Nichtziele
Die tatsächlich geschriebenen Bytes werden noch unter der bestehenden Sperre versioniert und ihr Fingerabdruck an den Startowner zurückgegeben. Keine Änderung des Formats, der Verlust-/Active-Verträge oder der Bedienung. Kein Schema-3-Writer.

## Verträge und Akzeptanz
Bestehende Kampagnen-Slot-, Atomic-Writer- und Home/Active/Loss-Sperrverträge bleiben maßgeblich. Bei zwei echten Schreibern muss A nach zwischenzeitlichem Save von B mit `checkpoint_changed` abgewiesen werden; B und Introduction bleiben unverändert. V2 und alte V4-Stände bleiben lesbar.

## Dateien und Prüfung
`campaign_checkpoint_store.gd`, `campaign_start_configuration.gd` und isolierter Zwei-Prozess-Verifier. Test mit kopiertem realem V4-Heimstand, V2-/V4-Guard-Gegenprüfungen und Diff-Check. Keine echten Nutzerstände ändern.

## Risiken
Der Schutz arbeitet mit bestehendem dateibasiertem Lease-/Versionsvertrag; er verspricht keine allgemeine ABA-Atomarität bei nicht kooperierenden Dateischreibern. Schiffs-Rumpfpersistenz und deren Schema-3-Active-/Loss-Grenzen sind ein separater, nicht freigegebener Task.

## Prüfergebnisse
Stand 9cf7b560: zwei Prozesse auf einem isoliert kopierten, natürlich erspielten V4-Heimstand; A pausiert ausschließlich an der Übergabe seiner Speicherversion, B setzt normal fort, betankt und speichert. Vor der Korrektur überschrieb A den B-Stand im Rotlauf (4/2); wegen fehlender generierter Figurentexturen enthält dieser Rotlauf Ressourcenfehler und ist kein sauberer visueller Lauf. Nach bereinigtem Import V4-Gegenlauf 8/0, V2-Home-Guard 13/0 und V4-Owner-Guard 29/0 ohne ERROR-/SCRIPT-ERROR-Zeilen. Der Verifier prüft zusätzlich Child-Fehler und alle drei Introduction-Dateiversionen. Die Metadatenübergabe wird für das Interleave gezielt im Test angesetzt; Spielpositionen, HP und Fortschritt werden nicht manipuliert.
