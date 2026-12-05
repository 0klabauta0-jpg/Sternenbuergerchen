# Freibeuter fliegt von selbst an (05.12.2026)

## Ziel / Problem
Der feindliche Freibeuter (`pirate_buccaneer_1`, GM02, Start (126,−52) am Nordrand, 20 s nach dem ersten eigenen Start)
wartet heute an seinem Startpunkt. `_air_hostile_step` wählt nur ein Ziel innerhalb von `sensor_range` (12), sonst hält
er seine Lage. Fliegt der Spieler nicht nach Norden, begegnet er ihm nie. Nutzerentscheid: „Ja, anfliegen“.

## Ursache
Der Luftgegner hatte nur zwei Zustände: Kampf (Ziel in Sensorreichweite) und Lage halten. Ein Anflug fehlte.

## Zielverhalten (Vertrag)
1. **Anflug:** Ohne Ziel in Sensorreichweite fliegt der Gegner auf das nächste eigene Schiff in der Luft zu, egal wie
   weit. Sein Sollpunkt liegt wie im Kampf `standoff_hex` vor dem Schiff, auf seiner Seite. Er nutzt die vorhandene
   Lenkung und Fluggeschwindigkeit (Atmosphäre: 5,0 × 1,1 × 0,8 = 4,4 Ebeneneinheiten/s). Den Sollpunkt setzt er erst
   neu, wenn er sich um mehr als `approach_retarget_hex` verschoben hat.
2. **Kampf:** Kommt ein Schiff in `sensor_range`, übernimmt das bestehende Kampfverhalten unverändert (Ziel halten,
   Abstand `standoff_hex`, Feuertakt).
3. **Halten:** Ist kein eigenes Schiff in der Luft (gelandet, abgeschossen, Luftraum verlassen), fliegt er zur zuletzt
   bekannten Landezone (`landing_grid` der Sortie des nächsten Schiffs) und hält dort `hold_radius_hex` vor ihr. Er
   fliegt nicht weiter und nicht von der Karte (Sollpunkte prüft `set_air_hostile_control` gegen die Karte). Kennt er
   keine Landezone, hält er seine Lage wie bisher.
4. **Abdrehen unverändert:** Nach `withdraw_seconds` (10 s) ohne eigenes Schiff in der Luft dreht er ab wie bisher.
5. Balance-Werte stehen in `data/combat/air_roles.json` → `hostile_aircraft`: `approach_retarget_hex`,
   `hold_radius_hex`. Eine eigene Anfluggeschwindigkeit gibt es nicht. Die Lenkung (`SpaceGuidanceResolver`) hat kein
   Tempo-Feld, und der Auftrag lautet: vorhandene Fluggeschwindigkeit nutzen.
6. Die Flugphase (`phase`: `approach`, `hold`, `combat`) ist Laufzeit-Merkzettel im Missionskern. Sie wird nicht gespeichert.
   Speichern mit fliegendem Gegner ist ohnehin gesperrt (`air_hostile_present`, Fall 17).

## Umfang / Nicht-Ziele
- Nur der Luftgegner-Teil in `scripts/core/simulation_root.gd` (`_air_hostile_step`), die Luftrollen-Daten und der Prüfer.
- Kein Kreisflug mit Wegpunkten (einfaches Halten genügt), keine Änderung an Karte, Szenario, Controller oder Ansicht.

## Rechnung: Kontakt auf GM02
Landezone (16,104), Start (126,−52): 138,8 Ebeneneinheiten. Erfassung bei 12. Bei 4,4/s: (138,8 − 12) / 4,4 ≈ 29 s
Anflug, dazu 20 s Verzögerung. **Kontakt rund 49–50 s nach dem Start**, sofern der Spieler über der Landezone steht.
Fall 27 des Prüfers misst die Anfluggeschwindigkeit auf einer großen Prüfkarte und rechnet daraus hoch.

## Akzeptanzkriterien
- Fall 24: Ohne Kontakt setzt der Gegner eine Lenkung zum Schiff, kommt näher und schießt vor dem Kontakt nicht.
- Fall 25: Bei Kontakt wechselt die Phase auf Kampf. Ziel, Nase und Feuer laufen wie bisher.
- Fall 26: Nach der Landung hält er `hold_radius_hex` vor der Landezone und steht dort.
- Fall 27: Die gemessene Anfluggeschwindigkeit ergibt auf GM02 einen Kontakt unter 60 s nach dem Start.
- Alle bisherigen Fälle bleiben grün. Fall 17 prüft „ohne Lenkung“ jetzt vor dem ersten Verhaltenstakt (20,05 s),
  denn ab dem ersten Takt fliegt der Gegner immer an.

## Betroffene Dateien
`scripts/core/simulation_root.gd`, `data/combat/air_roles.json`, `scripts/tests/air_hostile_aircraft_verifier.gd`,
`docs/IMPLEMENTATION_STATUS.md`, diese Datei.

## Lokale Prüfung
`godot --headless --path . -s res://scripts/tests/air_hostile_aircraft_verifier.gd` (kurz, unter 60 s).

## Risiken / offen
- Kein Einsatzlauf auf GM02. Offen für den Playtest: der Anflug über 140 Felder Gelände, Kontaktzeit, und ob das
  Halten über der Landezone vor dem Abdrehen sichtbar genug ist.
- Liegt der Sollpunkt auf einem belegten Feld, wird er abgelehnt, und der Gegner versucht es im nächsten Takt erneut.
