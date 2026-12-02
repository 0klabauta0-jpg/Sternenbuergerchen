# Review R13 Folge: Fensterung der taktischen Ereignishistorie

## Ziel und Ursache
Das Panel kopiert bei neuer Revision oder wechselndem Kontaktkontext die gesamte Ereignisliste, obwohl nur ein Ausschnitt sichtbar ist. Bisherige Gruppierung, Filter, dynamische Kontaktfallbacks und die gesamte per Scrollrad erreichbare Historie muessen erhalten bleiben. Der ruhige Guard allein erfuellt die Fensterungsforderung nicht.

## Besitz und Umfang
Der Logbesitzer behaelt Ereignisse und Revision. Ein ableitbarer Darstellungsindex enthaelt nur die fuer Reihenfolge, Teamfilter und Gruppierung benoetigten Werte bzw. stabile IDs; er darf keine beschreibbaren Besitzer-Dictionaries ausgeben. Die vorhandene Kontaktgruppierung und Fallbacksemantik bleiben Referenz. Die Ansicht darf nur angeforderte sichtbare Inhalte tief kopieren und Controls fuer das sichtbare Fenster sowie einen kleinen Puffer halten. Scrollposition und Zeilenhoehen muessen der echten Control-Geometrie folgen; Zoom/Fenstergroesse, Textumbruch, Filter, Gruppen und Aenderungen invalidieren geeignete Teile. Keine Gameplay-Wahrheit in UI, keine Begrenzung auf die neuesten Treffer, keine feste Hoehe fuer mehrzeilige Texte.

## Grundlagen und Nichtziele
Arbeitsplan 02.12.2026 Paket 7/R13, `REVIEW_R13_EREIGNISLOG_2026_12_02.md`, `scripts/tactical/tactical_event_log.gd`, `scripts/ui/tactical_event_log_panel.gd`, Eventlog-/Kontakt- und HUD-Regressionen. Oeffentliche Debug-Snapshots bleiben kompatibel; keine Aenderung von Ereignisprioritaet, Gruppierungsintervall, Gameplay, Filtersemantik oder lokalisierter Ausgabe.

## Akzeptanz
Burst und gleiche Zeitstempel; alte Treffer bei Teamwechsel; Kontakte, die ueber einen Fenster- oder Gruppierungsrand reichen; zeitabhaengiger Fallback ohne neue Ownerrevision; Reset und Kuerzung; Scrollen bis zum Anfang und Ende bei verschieden hohen umgebrochenen Zeilen und Fensteraenderung; schnelle Updates ohne Sprung der relativen Scrollposition. Gemessen nachweisen, dass nur sichtbare Eintraege plus Puffer kopiert werden und stiller Zustand keine komplette Ereignisliste kopiert. Fremde Mutation darf Ownerinhalt nicht aendern. Bestehende Tests und echte Panel-/Kontaktszenarien im isolierten Profil; Enginefehler, Ressourcenlecks und Leistungsgrenzen offen ausweisen.

## Status und Risiken
Offen. Vor einer Umsetzung Referenzprojektion auf alle sichtbaren Gruppen und ihre zeitlichen/selektionsbezogenen Abhaengigkeiten zurueckfuehren. Ein `offset` auf Rohereignissen oder ein harter Eintrags-Cut vor der Gruppierung verliert passende alte Meldungen; eine abgeschaetzte feste Zeilenhoehe gefaehrdet Scrollposition und Lesbarkeit. Betroffene Dateien und Nachweise bei Implementierung nachtragen.

## Erster Baustein: Ownerindex (Fensterung weiterhin offen)
Der Eventlog-Besitzer stellt einen revisionsabhaengigen Index unveraenderlicher skalarer Gruppierungs-/Filterwerte und einen gezielten, kopierenden Abruf vollstaendiger Ereignisse nach IDs bereit. Gleichzeitige IDs behalten die bestehende Reihenfolge; Quellen bleiben gegen Mutation geschuetzt. Der Index invalidiert bei Hinzufuegen, Kuerzen und Reset. Dieser Baustein ersetzt den Panelpfad noch nicht: die Gruppierung, Kontaktfallbacks und die dynamische Geometrie muessen weiterhin verbunden werden, bevor nur sichtbare Ereignisse kopiert werden.

Besitzerprobe Rot 0/1, Gruen 5/0 ohne Enginefehler. Bestehende Daten-/Panelpruefungen 24/0 und 19/0, jeweils ObjectDB- und eine Ressourcenwarnung beim Prozessende; `review_r13_event_log_verifier` 11/0 ohne Fehlerzeilen. Kein Leistungsnachweis fuer das Fenster und keine vollstaendige R13-Abnahme.

Die Kontaktgruppierung kann nun auch auf dem skalaren Besitzerindex erfolgen, bevor ein sichtbarer Ausschnitt ausgewaehlt wird. Eine Vergleichsprobe mit echten Controllerfunktionen ergibt identische Beleg-IDs, Kontaktketten und Summen (Rot 0/1, Gruen 2/0, ohne Enginefehler). Auch dieser Baustein ist noch nicht mit dem Panel verbunden und stellt keine Fensterungsabnahme dar.
Ein begrenzter Gruppenfensterabruf materialisiert ausschliesslich angeforderte Vertreter und kopiert Gruppen-IDs getrennt; abweichende Ownerrevision wird abgewiesen. Ownerprobe Rot 5/1, Gruen 8/0 ohne Enginefehler. Der UI-Aufruf und die geometrische Fenstersteuerung fehlen weiterhin.
Die ergaenzte Gegenprobe vergleicht auch die vollstaendig und nur ueber einen Gruppierungsrand materialisierten Eintraege mit dem bisherigen Controllerergebnis: 4/0 ohne Enginefehler.
