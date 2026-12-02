# Review R06: Schiffskarten ohne schreibende Lesezugriffe

## Ziel und Ursache
`get_planning_state` schreibt beim Lesen Fortschritt und Schiffskarten zurueck. Dadurch haengt der Transportcheckpoint von vorherigen Anzeigeabfragen ab. Bei laufendem Flug zeigt die Karte den Flugwinkel; die Auswahl fuer den naechsten Flug muss getrennt erhalten bleiben.

## Umfang und Nichtziele
G6/G7-Owner und Absetzfolge beibehalten; Planung und Export rein aus deren aktuellem Zustand projizieren. Kein Controller-Grossumbau und keine Aenderung der Flugregeln. Altstaende bleiben lesbar.

## Grundlagen
Arbeitsplan vom 02.12.2026 Paket 5; `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md`, `docs/tasks/MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md`, `docs/ARCHITECTURE.md`.

## Akzeptanz
Zwei Schiffe, aktueller und naechster Flugwinkel verschieden: null, eine und zwei Planungsabfragen aendern Livezustand und Transportexport nicht. Export, vorbereiten, veroeffentlichen und erneuter Export bleiben gleich. Ungueltiger Pilot wird beim Export abgelehnt, ohne den Livezustand zu aendern. Bestehende Continue- und Transportpruefungen erhalten.

## Betroffene Dateien und lokale Pruefung
`scripts/tests/mission_tactical_sandbox_controller.gd`, `scripts/mission/transport_checkpoint.gd`, `scripts/tests/mca_r2c_dropship_cards_verifier.gd`. Serienpruefung mit isoliertem Profil; `transport_checkpoint_verifier` und `anflugwahl_continue_20261201_verifier` als Nachbarn.

## Risiken
Laufende Transportablaeufe sind nach bestehendem Vertrag nicht speicherbar. Ein Altstand ohne neues Feld muss auf den Kartenwert zurueckfallen. Die Anzeige darf Flug- und Folgeflugwinkel nicht verwechseln.

## Stand und Nachweise 02.12.2026
- Basis `51295e95b`. Planung und Checkpoint lesen nun dieselbe Kartenprojektion; die reine Planung schreibt nicht zurueck. Der Fortschritt wird beim Absetzschritt fortgeschrieben. Ein optionaler Kartenwert `next_approach_angle` bewahrt den Folgeflugwinkel je Schiff, waehrend `approach_angle` den aktuellen Flug zeigt. Altstaende verwenden den bisherigen Kartenwinkel. Der Checkpointkandidat erkennt eine geaenderte Flugwahl; ungueltige Pilotenidentitaet wird vor Projektion abgelehnt.
- Rotlauf: vier neue Assertions schlagen auf dem Basisstand fehl: Export nach Lesen unterschiedlich, Kartenmutation, Folgeflugwinkel nach Schiffswechsel und nach Continue verloren. Derselbe Test nach Aenderung: 55/0 Assertions. Der Lauf ist wegen fehlender Soldatenmodelltexturen und ObjectDB-/Ressourcenresten kein fehlerfreier Gesamtbeleg.
- `transport_checkpoint_verifier`: 66/0, Prozess 0, keine Enginefehler im Protokoll.
- `anflugwahl_continue_20261201_verifier`: 56/0 Assertions, Prozess 0; echter Satellitenanflug, Menuespeicherung und Wiederherstellung. Anzeige NW und folgende Wahl SE blieben getrennt, der naechste Absetzstart verwendete SE. Aber: 40 negative Rechtecke im bereits bekannten Hinweispfeil; fehlende exportierte Texturen u. a. am Frachtcontainer und Soldatenmodell; je drei Skriptfehler in `place_reference_dressing.gd:80` (fehlgeschlagenes Modell laden, null.instantiate) und `terrain_map_3d_view.gd:19234` (Zugriff auf `root` nach Abbruch), sowie ObjectDB-/Ressourcenreste. Ein direkter Zusammenhang zur Schiffsaenderung ist im Stack nicht erkennbar, ein sauberer Vorhervergleich auf diesem frischen Cache steht aus. Daher keine fehlerfreie Gesamtfreigabe.
- Protokolle im temporaeren Profil `sb_r06_cards_green`, `sb_r06_transport_green`, `sb_r06_continue_green2` unter `%TEMP%` (jeweils `engine.log`). Weitere betroffene Verifier und ein sauberer Szenenlauf bleiben offen.
- **Nicht erfuellt:** Der Arbeitsplan verlangt Export/Neuladen bei aktivem Anflug. Der bestehende Vertrag `transport_checkpoint.gd::pack_sequence` lehnt `inbound`, `landed`, `unloading` und `outbound` als `transport_transition_pending` ab. Der neue Test prueft waehrend eines aktiven Anflugs nur zwei nebenwirkungsfreie HUD-Abfragen und die unveraenderte Sperre; Export/Neuladen wurde fuer den stabilen Zustand `complete` getestet. Eine Erweiterung auf echte Flugcheckpoint-Speicherung ist hier nicht umgesetzt. Paket 5 ist deshalb nicht vollstaendig abgenommen.

## Nachlauf mit importierten Assets
Auf unveraendertem Commit e4d6837dd und isoliertem Profil erreicht MCA_R2C 58/0, Prozesscode 0, ohne Enginefehler und ohne Ressourcen-/ObjectDB-Warnung. Eine Warnung zu bewusst verwendeten alten Planungsdaten bleibt. Der aktive Flug wird bei diesem Test weiterhin nicht exportiert; die oben beschriebene Erweiterung und deren echte Fortsetzungsabnahme bleiben offen.
