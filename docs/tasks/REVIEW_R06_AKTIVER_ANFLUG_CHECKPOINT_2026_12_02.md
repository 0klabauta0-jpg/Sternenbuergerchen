# R06 Folgeaufgabe: Checkpoint waehrend aktivem Anflug

## Ziel und Ursache
Paket 5 verlangt Speichern und Wiederherstellen bei laufendem Anflug. Der derzeitige Transportcheckpoint akzeptiert nur leere und abgeschlossene Absetzfolgen. Ein nebenwirkungsfreier Kartenexport allein erfuellt die Anforderung daher nicht.

## Umfang und Nichtziele
Zunaechst ausschliesslich einen echten `inbound`-Zustand mit stabiler Tickgrenze absichern. `landed`, `unloading` und `outbound` bleiben gesperrt, bis ihre eigene Transaktions- und Doppelbuchungspruefung vorliegt. Vorhandene Stopps fuer wartende Boarding-/Deploy-Effekte und Hex-Admission bleiben bestehen. Keine pauschale Aufweichung der Transportvalidierung.

## Besitzer und Grundlagen
`SimulationRoot` (Hex-/Actor-Zustand), `MissionDropSequenceState`, Transportcheckpoint, Kampagnen-Reise- und Ressourcenbesitzer und globale Restore-Transaktion. Siehe `docs/tasks/REVIEW_R06_SCHIFFSKARTEN_2026_12_02.md`, `scripts/mission/transport_checkpoint.gd`, `campaign_active_mission_capture.gd` und `campaign_active_world_transaction.gd`.

## Umsetzungskandidat und Akzeptanz
Versionierte Erweiterung fuer Identitaet, Sequenzphase, Flugposition, Timer, Flug- und Folgeflugwinkel, Besatzungsbindung und -praesenz. Nur ohne offene Reservierungen/Effekte speichern, veraltete Kandidaten ablehnen, bestehende Actors beim Laden neu binden. Fortsetzung darf keine Start-/Treibstoffbuchung oder Absetzung wiederholen. Keine inkonsistente Landung oder doppelte Personenzuordnung. Altstaende bleiben lesbar.

Reproduktion zuerst ueber echte Kampagne: zwei Schiffe, aktiver Anflug, null/eine/zwei HUD-Abfragen; Speichern, Anwendung beenden, neu starten, Continue und erneuter Export; Flugposition, beide Winkel, Anwesenheit, LZ, Crew und gebuchte Ressourcen vergleichen. Fortschritt bis zur genau einmaligen Landung/Absetzung beobachten. Ungueltige Identitaeten, offene Effekte und Hex-Admission abweisen ohne den Livezustand zu aendern.

## Dateien und lokale Pruefung
Betroffene Besitzer und Verifier nach Vorherprobe konkretisieren. Wegwerfprofil, serielle Godot-Laufe und volle Engineprotokolle. Bestehende Transport- und Continue-Pruefer als Regression.

## Risiken und Status
Nur Untersuchung/Umsetzungsrichtung; noch keine Implementierung und kein End-to-End-Nachweis. Speichern anderer Uebergangsphasen bleibt ausgeschlossen. Paket 5 bleibt bis zur Abnahme unvollstaendig.
