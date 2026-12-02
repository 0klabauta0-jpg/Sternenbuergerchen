# Review Paket 2: strategischen Wiederanflug nach Abbruch sichern

## Ziel und Ursache
Ein echter Anflug kann in der strategischen Raumansicht nach Abbruch nicht erneut begonnen werden: Der naechste Start wird mit `request_id_conflict` abgewiesen. Der Abbruch nutzt dort den generischen Orbitcommand und erzeugt keinen lokalen `local-cancel`-Beleg, den die bisherige Wiederanflugtransaktion voraussetzt. Gleichzeitig bleibt die Transfersequenz unveraendert. Ein neuer Abflug darf den bereits bestaetigten Hinflug und seine Kraftstoffbuchung nicht erneut buchen.

## Besitz und Umfang
`SimulationRoot` bleibt einzige transaktionale Autoritaet fuer Abflug-/Reise-/Versorgungsbelege; der Runtimeadapter bindet den bestehenden Ownervertrag, die UI reicht nur Commands weiter. Strategischen Abbruch und Wiederanflug nur mit einem nachweislich passenden, aktuellen autoritativen Abbruch-/Abflugbeleg zulassen. Keine generelle Lockerung von Receipt-Identitaet, Epochengrenzen oder Replaypruefungen; keinen Kraftstoff oder Auftrag doppelt buchen.

## Grundlagen und Akzeptanz
Arbeitsplan Paket 2c, `docs/tasks/ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`, Orbit-/Fuel-/Receipt-Contracts, `scripts/core/simulation_root.gd`, `scripts/meta/singleplayer_runtime_adapter.gd`, `scripts/meta/meta_layer_flow.gd`. Echter Start, Anflug, Abbruch, erneuter Anflug mit verschiedenen Request-IDs, erfolgreicher Abschluss und unveraenderter Treibstoff/Belege; Wiederholung derselben Anfrage idempotent. Veraltete, fremde, konkurrierende und manipulierte Belege bleiben abgewiesen, lokale Raum- und Stationspfade unveraendert. Wegwerfprofil und bestehende Receipt-/Anflugregressionen, einschliesslich Logfehler und Speichergrenzen.

## Betroffene Dateien und Risiko
SimulationRoot und vorhandener Adapter-/Reisebesitzer, gezielter Verifier und passende Verträge/Tests nach Befund. Offener Rotfall auf Integrationsbasis: `review_p2_arrival_measure --modus=wiederanflug` meldet erfolgreichen Abbruch, danach zweimal `request_id_conflict`; Trace zeigt strategischen Frame, keinen lokalen Abbruchbeleg und unveraenderten Transferzaehler. Die Erneuerung einer Token-ID ohne Transaktionsbeweis ist kein sicherer Fix.

## Umsetzung und bisherige Pruefung
Der strategische Abbruch wird durch SimulationRoot als bestaetigter Reisebeleg verarbeitet. Der Folgeanflug setzt denselben bezahlten Abflug und einen passenden aktuellen Abbruchbeleg voraus; Checkpoint-Rekonstruktion prueft beide zusammen. Kein neuer Kraftstoffverbrauch. Lokale Rueckkehrpfade bleiben im bestehenden Vertrag.

Ein echter Kampagnenlauf zeigte vor der Aenderung 6/1 (`request_id_conflict`), danach inklusive Ankunft, Replay, falscher Identitaet, konkurrierender und manipulierter Belege sowie JSON-Wiederherstellung in frischen Ownern 26/0. Beim Prozessende wurde eine ObjectDB-Leckwarnung ausgegeben. `root_local_orbit_receipts_verifier` 86/0 und `root_receipt_prebinding_verifier` 29/0 ohne Enginefehler. `orbit_quantum_safety_verifier` 19/9 sowohl auf Kandidat als auch auf der unveraenderten Basis; keine Freigabe dieses bestehenden Pfades. Die Speicherung waehrend eines aktiven Anflugs ist durch den bestehenden Checkpointvertrag weiterhin ausgeschlossen und ist ein offener eigener Auftrag. Die Prebinding-Vorbereitung und -Validierung sowie die Zurueckweisung eines Checkpoints ohne passenden Abbruchbeleg sind in den 26 Pruefungen enthalten. Eine weitere bestehende Checkpointregression folgt.
