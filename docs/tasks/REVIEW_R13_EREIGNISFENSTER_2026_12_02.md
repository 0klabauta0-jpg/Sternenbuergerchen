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
