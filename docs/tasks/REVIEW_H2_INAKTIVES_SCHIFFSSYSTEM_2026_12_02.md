# Aktiven Einsatzstand mit gelandetem Schiff laden

## Ziel und Ursache
Ein aktiver Einsatz mit gelandetem Schiff muss den Systemzustand des weiterhin existierenden inaktiven Flugbesitzers vorbereiten und sicher wiederherstellen. Der Navigationscheckpoint rekonstruiert diesen Besitzer als inaktiv und ungeindext; die Systemvalidierung akzeptiert bisher ausschliesslich einen aktiven Registry-Eintrag. Der aktive Continue scheitert deshalb vor H2 mit `invalid_systems_checkpoint`.

## Umfang und Nichtziele
Die bestehende Systemcheckpoint-Vorbereitung und Frischevalidierung um den inaktiven Besitzer erweitern. Keine Aktivierung des Schiffes, keine Aenderung von Flug-, Kampf- oder Speicherdatenformat.

## Grundlagen
`docs/ARCHITECTURE.md`, `docs/tasks/ORBIT_INTENT_CHECKPOINT_2026_11_12.md`, `docs/tasks/REVIEW_H2_HEIMAUTOMATIK_2026_12_02.md`.

## Akzeptanz
Aktive und inaktive Flugbesitzer koennen ihre unveraenderten Systeme vorbereiten und committen. Fehlender oder falsch zugeordneter Besitzer, zwei gleichzeitige Eintraege und Besitzerwechsel nach Vorbereitung bleiben abgelehnt. Kein System- oder Navigationszustand wird bei Vorbereitung mutiert. Echter aktiver Einsatzstand speichern und fortsetzen, anschliessend H2-Modus pruefen.

## Betroffene Dateien und lokale Pruefung
`scripts/core/space_combat_state.gd`; `scripts/tests/review_h2_inactive_systems_verifier.gd`, bestehender `space_systems_checkpoint_verifier` und `space_navigation_checkpoint_verifier`, `review_h2_active_continue_verifier`. Isoliertes Wegwerfprofil.

## Risiken
Identitaet und Zugehoerigkeit muessen genau und unmittelbar vor Commit gegen die gespeicherte Registry-/Inaktiv-Position validiert werden. Ein Unit-Test ersetzt keinen echten Continue.

## Befund auf Basis 51295e95b
Reale Satellitenlandung mit automatischem Anflug: `H2_ACTIVE_CONTINUE passed=39 failed=1`, Preflight `invalid_systems_checkpoint` vor dem Dateispeichern. Das gleiche Fehlerbild wurde zuvor mit H2-Kandidat gesehen. Systeme decodieren roh und nach JSON erfolgreich. Der Unitfall zeigt `H2_INACTIVE_SYSTEMS checks=5 failures=1`: inaktiver Owner wird trotz vorhandener Identitaet abgewiesen. Der Spiellauf enthielt gesonderte Import-/Hinweispfeilfehler und Ressourcenrest.

## Korrektur und Pruefung
Die Systemvorbereitung akzeptiert genau einen Actor, entweder registriert oder inaktiv, und prueft seine Schiffskennung. Die Frischevalidierung prueft dieselbe Identitaet und denselben aktiven/inaktiven Status unmittelbar vor dem Commit; doppelte, fehlende oder ausgetauschte Besitzer bleiben gesperrt.

`review_h2_inactive_systems_verifier`: 12/0, darunter fremde Kennung, fehlender Besitzer, gleichzeitiger aktiver/inaktiver Eintrag, Besitzerwechsel, keine Mutation vor Commit und keine Reaktivierung. `space_systems_checkpoint_verifier` und `space_navigation_checkpoint_verifier` (20 Checks) liefen jeweils ohne Fehler und Leak-Warnung.

Im realen H2-Einsatzlauf nach der Korrektur erreichte die bisher fehlgeschlagene Detached-Preflight den Erfolg, der Einsatzstand wurde gespeichert und im selben Prozess wiederhergestellt: 71/0 Assertions. Ein eigener Folgeprozess lud den Stand erneut: 4/0 Assertions. Dieser Lauf und seine Folge enthielten jedoch 89/7 Engine-Fehler, 8/2 Scriptfehler und Ressourcenreste, vorwiegend zu fehlenden unversionierten Requisiten-Texturen bzw. bekannten negativen Hinweispfeil-Rechtecken. Daher ist das ein funktionaler Teilnachweis und kein fehlerfreies offizielles Gate; die Fehler sind nicht durch diesen Fix abgestellt.

## Zugehoerigkeit nachgeschaerft
Drei neue Negativfaelle belegten zunaechst, dass fehlende, entfernte oder veraenderte Combat-Metadaten vom ersten Kandidaten nicht erkannt wurden (12/3). Die Vorbereitung verlangt jetzt eine zugehoerige Metadatenstruktur und merkt sich deren Inhalt; vor Commit muss sie unveraendert sein. `review_h2_inactive_systems_verifier` danach 15/0, die Systems- und Navigations-Nachbarpruefer bleiben ohne Fehler und Leak-Warnung gruen. Der zuvor real geschriebene aktive Einsatzstand wurde mit der erweiterten Pruefung in einem neuen Prozess erneut fortgesetzt (4/0); Import-Scriptfehler und Ressourcenrest bleiben.
