# V2-Checkpoint: begrenzte JSON-Tiefe

## Ziel und Ursache

Das typisierte Mehrschiff-V2-Envelope erreicht in einem echten Zwei-Schiff-Artefakt JSON-Tiefe 36. Der vorhandene Active-Store lehnt es vor der fachlichen Pruefung mit seiner bisherigen Tiefengrenze 32 ab. Der Store soll das versionierte Envelope begrenzt transportieren koennen; fachliche Autorisierung und Wiederherstellung bleiben Aufgabe der jeweiligen Besitzer.

## Umfang, Vertraeglichkeit und Nicht-Ziele

Nur das exakte dreiteilige Envelope mit Schema `campaign_active_checkpoint.v2`, bekannter Wire-Kodierung und Dictionary-Komponenten erhaelt eine Tiefengrenze von 48; fuer alle anderen Werte gilt weiter 32. Die Owner-Validierung wird weiterhin beim Speichern, nach JSON-Roundtrip und beim Laden verlangt. Die 8-MiB-Dateigrenze und die Grenze pro Container bleiben erhalten. Es wird kein V2-Speicherpfad aktiviert, keine Teamzuordnung getroffen und kein Restore publiziert.

Betroffen sind `scripts/meta/campaign_active_checkpoint_store.gd` und der unabhaengige `scripts/tests/review_active_store_v2_depth_verifier.gd`. Der bestehende Active-Store und sein Kampagnensperren- und Atomic-Writer-Vertrag bleiben zustaendig; die Grenze ist keine Freigabe fremder Inhalte.

## Akzeptanz und lokale Pruefung

- Schema und Kodierung muessen exakt erkannt sein; Abweichungen behalten die V1-Grenze. Uebermaessige Tiefe, Container und Datei werden abgewiesen.
- Der unabhaengige Grenzpruefer bestand 7/0, Exit 0 (`%TEMP%/sb_review_multi_store_depth_final.log`); unveraenderter V1-Store-Pruefer Exit 0 (`%TEMP%/sb_review_multi_store_v1_final.log`).
- Der separate Mehrschiffzweig prueft darueber hinaus ein echtes V2-Artefakt; sein isolierter Storelauf bestand 16/0 und eine erneute Lesepruefung im zweiten Prozess. Er benoetigt die dortigen vorbereitenden V2-Owner und ist kein produktiver Continue-Nachweis.

## Risiken und offene Punkte

Die V2-Erkennung prueft nur das feste aeussere Format, nicht die fachliche Gueltigkeit. Der verpflichtende Validator muss Inhalt und Besitzer pruefen. Fuer eine produktive Mehrschiffspeicherung fehlen insbesondere Team-/Sessionautoritaet, eine gemeinsame Sperre von finaler Heimatpruefung bis zum Commit und ein atomarer Welt-/Szenenrestore.

## Unabhängiger Integrationsnachlauf
Auf dem Freigabestand mit integriertem Store-Kandidaten in frischem Wegwerfprofil: `review_active_store_v2_depth_verifier` 7/0, `campaign_active_checkpoint_store_verifier` PASS; beide Prozesscode 0, keine ERROR-/WARNING-Zeilen. Die rein vorbereitende Formatgrenze schaltet keinen V2-Consumer oder Mehrschiff-Restore frei. Die echte V2-Artefaktprobe stammt weiterhin vom separaten Entwicklungszweig.
