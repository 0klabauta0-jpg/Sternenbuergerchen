# Review H2: Flugautomatik im sicheren Heimatcheckpoint

## Ziel und Ursache
Die je Schiff ueber die Sternkarte gewaehlte Automatik muss nach sicherem Speichern an der Heimatbasis und Fortsetzen erhalten bleiben. Der aktive Orbit-Checkpoint speichert bereits `_surface_orbit_auto_disabled`, der Heimcheckpoint exportiert dieses Feld nicht. `false` ist bei heutiger Handflug-Vorgabe eine ausdruecklich aktivierte Automatik.

## Umfang und Nichtziele
Optionales Feld fuer Heimcheckpoint, validiert gegen die vorhandenen Schiffs-IDs; alte Staende bleiben mit Handflug als Vorgabe ladbar. Die aktiven Missions- und Orbit-Checkpointvertraege bleiben erhalten. Freies Speichern waehrend eines realen Hin- und Rueckflugs ist eine separate Abnahme.

## Grundlagen
Arbeitsplan 02.12.2026 H2; `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/ORBIT_INTENT_CHECKPOINT_2026_11_12.md`, `docs/tasks/LOCAL_FLIGHT_FLEET_TRAVEL_CHECKPOINT_2026_11_12.md`.

## Akzeptanz
Zwei vorhandene Schiffe ueber echte Sternkartenbedienung auf unterschiedliche Modi setzen, Heimstand speichern, Anwendung neu starten, fortsetzen und Modi der naechsten Starts pruefen. Aktiver Einsatz als Gegenprobe; Altstand ohne Feld. Beide Boolwerte annehmen, unbekannte Schiffs-IDs und andere Werte abweisen. Dokumentiere Teil- und Prozessneustartbelege getrennt.

## Betroffene Besitzer und lokale Pruefung
`SingleplayerRuntimeAdapter` besitzt die Flugwahl; `campaign_checkpoint_store` validiert, `campaign_start_configuration` vermittelt Speicherstand. Verifier ueber echte Besitzer und Dateispeicher sowie bestehender `orbit_intent_checkpoint_verifier` im Wegwerfprofil.

## Risiken
Verlorene Schiffe duerfen keine verwaisten Eintraege im Heimstand erzwingen. Wiederherstellung darf aktiven Orbit-Checkpoint nicht ueberschreiben. Begehbarer Schiffs-/UI-Pfad und echter neuer Prozess sind getrennte Abnahmen.

## Kandidat und Nachweise 02.12.2026
- Basis `51295e95b`. Heimatcheckpoint traegt optional `orbit_auto_disabled`; Validierung akzeptiert beide Boolwerte und nur IDs der gespeicherten Flotte. Fehlendes Feld laedt als leere Wahl, damit gilt im heutigen Spiel Handflug. Beim Export werden Eintraege bereits entfernter Schiffe ausgelassen; der Live-Zustand bleibt unberuehrt. Der bestehende aktive Orbit-Checkpoint bleibt unveraendert und setzt seine eigene Projektion nach Heiminitialisierung.
- Wegwerfprofil, Godot 4.6.2 headless. Rotlauf mit echter Zwei-Schiff-Kampagnenfixture und Modusknopf: `H2_HOME phase=write passed=11 failed=2`; die fehlenden beiden gespeicherten Boolwerte waren die beiden erwarteten Fehler. Der Lauf enthielt zusaetzlich fehlende Asset-Importdateien und Abschlussreste; er ist nur Symptomnachweis.
- Nach Korrektur: `write` 14/0, `read` in neuem Godot-Prozess mit demselben Wegwerfprofil 8/0. Echter Sternkarten-Control-Knoten mit echten Modusknopfsignalen und echtem Runtime-Adapter; der Test waehlt die Schiffskennung im Snapshot-Provider, nicht ueber die Schiffsauswahl des laufenden Spiels. Er benutzt die vorhandene kuenstlich vorbereitete Zwei-Schiff-Kampagnenfixture, nicht einen eigenen kompletten Freispielverlauf. Originale, im Hauptarbeitsbaum unversioniert vorliegende Texturdateien wurden ohne Ueberschreiben fuer die isolierte Pruefumgebung kopiert; sie sind nicht Teil des Commits. Beide Laeufe meldeten UID-Fallbackwarnungen und beim Beenden ObjectDB-Reste sowie eine referenzierte Ressource; damit nach dem strengen Pruefgate kein fehlerfreier Gesamtlauf.
- `orbit_intent_checkpoint_verifier`: 39/0, Abschlussmarker vorhanden, ohne Fehler oder Leakwarnung. `orbit_auto_transit_ui_verifier`: bestanden, ohne Fehler oder Leakwarnung. Beide pruefen die vorhandenen Owner und UI; sie ersetzen keinen aktiven Einsatz-Continue.
- Noch offen fuer vollstaendige H2-Abnahme: echte Schiffsauswahl im laufenden Spiel und tatsaechlicher Start beider Schiffe nach Neustart; aktiv gespeicherter Einsatz mit Continue als Gegenprobe; Ursache der Abschlussreste im realen Heimatlauf. Separates freies Speichern waehrend eines realen Hin- und Rueckflugs wurde nicht bewertet. Kein Merge/Push.
