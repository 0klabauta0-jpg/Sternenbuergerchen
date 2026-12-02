# Totalverlust-Zusatzstand: unbekannte Schemata ablehnen

## Ziel und Ursache
Der bisherige Totalverlustleser akzeptiert beliebige zusätzliche `schema`-Werte und behandelt damit auch ausdrücklich unbekannte Folgeformate als historischen Beleg. Ein künftiger versionierter V4-Beleg darf nicht still als V1 interpretiert werden.

## Umfang und Vertrag
Beim öffentlichen und bereits gesperrten internen Schreibpfad sowie beim Laden nur historische Belege ohne Schema oder explizit `campaign_pending_loss.v1` akzeptieren; unbekannte oder nichttextuelle Werte ablehnen. Format, SHA-Bindung an den Heimatstand, Locking, Malusbesitz und vorhandene alte Dateien bleiben unverändert. Kein V4-Beleg wird hier eingeführt oder freigeschaltet.

## Prüfung und offene Punkte
Rot: unbekanntes Schema wurde lesend und schreibend akzeptiert. Grün: historisches schemaloses und explizites V1, unbekannte/nichttextuelle Werte und der interne Schreibpfad geprüft; keine ERROR-/WARNING-Zeilen. Bestehende Prüfungen `review_campaign_checkpoint_lock_verifier` und `review_pending_checkpoint_guard_verifier` mit echtem Altfixture bestanden. Ältere ausgelieferte Programme ohne diese Schutzprüfung verstehen ein zukünftiges V4-Pending-Schema weiterhin nicht sicher; ein abgesicherter V4-/Team-Verlustowner muss dieses Problem bei Freigabe und Pfadtrennung berücksichtigen.

Unabhängiger Integrationsnachlauf im Wegwerfprofil: Schema-, Kampagnenlock- und Pending-Guardprüfer PASS, jeweils Exit 0 ohne ERROR-/WARNING-Zeilen. Der erste Pending-Guard-Aufruf brach erwartungsgemäß mit `checkpoint_missing` ab, weil sein erforderliches Heimatfixture noch fehlte; nach Einspielen des versionierten historischen Fixtures in ein neues Testprofil bestand er. Keine produktiven Spielstände verwendet.
