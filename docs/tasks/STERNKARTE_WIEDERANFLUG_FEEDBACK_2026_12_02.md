# Sternkarte: Rueckmeldung beim Wiederanflug

## Ziel und Ursache
Nach einem abgebrochenen Anflug bleibt die Vorbereitungsprojektion auf `cancelled`. Die echte Sternkartenaktion kann waehrend eines laufenden Ausflugs einen erneuten Anflug ablehnen. Bisher loeschte jedes `refresh()` bei `cancelled` den gerade von `_send()` gesetzten Ablehnungsgrund, sodass die Bedienung keine Rueckmeldung erhielt und die Weiterleitung zur Orbitansicht faelschlich nach Erfolg aussah.

## Besitz und Umfang
Die Sternkarte zeigt ausschliesslich den vom vorhandenen Operationspfad gelieferten Fehler; Simulationszustand, Reise und Befehlsvertrag bleiben beim bisherigen Besitzer. Der `cancelled`-Zustand raeumt einen alten Fehler einmalig bei Zustandswechsel; erfolglose Aktionen behalten ihren konkreten Text ueber Refreshes, Erfolg loescht ihn. Auch beim ersten Refresh nach Ablehnung bleibt der Ablehnungsgrund erhalten.

## Akzeptanz und lokale Pruefung
Der Sternkartenknopf meldet die Ablehnung waehrend des Ausflugs, wiederholte Aktualisierung behaelt sie, eine spaetere erfolgreiche Aktion und ein neuer Abbruchzustand raeumen sie. Rot auf dem vorherigen Stand 1/2, gezielter Verifier nachher 4/0 ohne Enginefehler. Der echte native Orbit-/Abbruch-/Knopf-/Wiederanflugtest laeuft noch; sein Ergebnis und die bekannten UID-/Abbauwarnungen muessen gesondert beurteilt werden. Betroffen `scripts/ui/star_map_screen.gd` und der gezielte UI-Verifier; keine pauschale Spielabnahme aus dem Fixture.
