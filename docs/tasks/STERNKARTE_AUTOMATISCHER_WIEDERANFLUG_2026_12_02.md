# Wiederanflug nach automatischem Ausflug zum Orbit

## Ziel und Ursache
Nach Abbruch eines laufenden Anflugs gelangt das Schiff auf seinem automatischen Ausflug in das aeussere Orbitband. Der echte Sternkartenknopf meldet bei `outbound/flying` korrekt den Richtungskonflikt; bei `outbound/arrived` liefert derselbe Knopf jedoch `not_at_approach_gate`, obwohl Automatik gewaehlt ist. Der Owner startet keinen neuen automatischen Einflug. Das wurde mit realem Schiff `dropship_1` und Ziel `satellite_crash` nativ reproduziert.

## Besitz und Umfang
Der bestehende Singleplayer-Runtimeadapter darf nur bei aktiver Automatik, erreichtem Ausflug, zum Schiff und Ziel passendem bestaetigtem Abbruchbeleg und gueltiger Wiederanflugvorschau den vorhandenen simulationsautorisierten Orbittransit inbound starten und den Anflug dafuer vormerken. SimulationRoot und dessen Navigations-, Radar-, Kollisions- und Pilotpruefungen bleiben die Wahrheit. Der Beleg wird nicht verbraucht oder ersetzt, Treibstoff wird bei Transitbeginn nicht erneut gebucht. Am Tor gelten die bisherigen verbindlichen Wiederanflugpruefungen. Handflug, laufender Ausflug, fremde/ungueltige Belege, anderes Ziel und konkurrierende Vorsätze bleiben geschuetzt.

## Akzeptanz und Risiken
Rot/Gruen fuer den Ownerzweig einschliesslich Beleg-, Ziel-, Handflug-, konkurrierender Auftrag- und Simulationsfehlerfaelle; reale Sternkartenaktion nach Abbruch am abgeschlossenen Ausflug mit erneutem Vorbereiter und Missions-Handoff, unveraenderter Treibstoff und keine Abhaengigkeit von UI-Wahrheit. Bestehende Orbit- und Wiederanflugregressionen nachlaufen lassen. Lange native Laufzeit und bisherige UID-/ObjectDB-/Ressourcenwarnungen separat berichten; bei Simulation- oder Receiptfehler nicht still zum bezahlten Neuanflug ausweichen.

## Kandidat und aktueller Pruefstand
Der neue begrenzte Adapterpfad prueft den durch SimulationRoot bestaetigten Abbruchbeleg und die Wiederanflugvorschau einschliesslich Schiff/Ziel, bevor er den vorhandenen simulationsautorisierten Transit inbound aufruft. Erst bei erfolgreichem Transitstart merkt er die Originalanfrage vor; es gibt keine Treibstoffbuchung beim Start des Einflugs. Einzelpruefer Rot 0/1 vor Schnitt, danach 6/0 ohne Enginefehler fuer fehlenden/fremden Beleg, ungueltige Vorschau, anderes Schiff/Ziel, Simulationsablehnung und Erfolg. Der echte native Knopf-/Abbruch-/Wiederanflugtest samt Treibstoffgleichheit laeuft; Ergebnis, weitere Orbitregressionen und Ownerreview stehen aus. Keine Abnahme behauptet.
