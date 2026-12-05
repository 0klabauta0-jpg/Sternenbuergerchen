# A7: „Abbauen / Bergen" wählt eine Person mit Platz im Rucksack (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
Startet man die Bergung ohne ausgewählte Person, nimmt der Runtime die erste Person mit Werkzeug in Reichweite, auch wenn ihr Rucksack voll ist. Nach der Arbeitszeit (vier Sekunden) kommt „Rucksack voll", alles bleibt liegen, obwohl eine zweite Person Platz gehabt hätte.

## Ursache
`LocationResourceRuntime._use_guard` prüft Vorkommen, Reichweite und Werkzeug, aber nicht den Platz. Die Platzprüfung gibt es schon: `SingleplayerSupplyState.preview_resource_collection` (über den Adapter), die auch die Anzeige (`_candidate`) verwendet.

## Zustandsbesitz
Unverändert: `SingleplayerSupplyState` besitzt Rucksäcke und Vorkommen, `LocationResourceRuntime` nur die laufende Arbeit (`_active`). Der Runtime fragt die Versorgung, er speichert keinen Platz.

## Umfang
`_use_guard` fragt zusätzlich `preview_resource_collection` des Adapters. Damit wählt die automatische Auswahl die Person mit Platz, und ein Start ohne Platz wird sofort abgelehnt.

## Nicht-Ziele
Kein Umladen, keine Teilentnahme, keine Änderung an der Weltinteraktion.

## Akzeptanz
- Die Person mit Platz wird gewählt.
- Hat niemand Platz, kommt die Ablehnung sofort und nicht erst nach Ablauf der Arbeitszeit.

## Betroffene Dateien
- `scripts/core/location_resource_runtime.gd`
- `scripts/tests/location_resource_runtime_verifier.gd` (erweitert)

## Lokale Prüfung
`location_resource_runtime_verifier` (vorher rot, nachher grün), Nachbarn `review_resource_conflict_verifier`, `review_resource_snapshot_verifier`, `benit_live_kampagne_20261202_verifier`.

## Risiken / offene Punkte
- `_use_guard` läuft auch während der Arbeit je Bild. Die zusätzliche Abfrage liest nur ein Wörterbuch; wird der Rucksack während der Arbeit voll, bricht die Bergung jetzt früher ab statt nach Ablauf.
- Nur headless geprüft.
