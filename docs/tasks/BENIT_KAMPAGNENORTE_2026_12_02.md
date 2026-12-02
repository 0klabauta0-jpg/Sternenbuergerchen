# Benit im Kampagnenbestand und Editorübernahme

## Ziel und Ursache
Editorvorkommen werden bei existierendem Ortsbestand ignoriert. Szenariovorkommen sollen im vorhandenen Supply-Ortsowner mit Entdeckung und Abbau dauerhaft funktionieren.

## Umfang / Nicht-Ziele
Editor-Szenariodefinitionen für bekannte und neue Orte kontrolliert in Supply registrieren, Standortwechsel und Save/Continue erhalten. Keine separate Bestandswahrheit, keine Änderung vorhandener Ortsdefinitionen, keine Figurenskalierung.

## Verträge
`docs/dev/location_resource_interaction_contract.md`, `docs/dev/map_editor_asset_workflow_contract.md`, `docs/tasks/BENIT_FIGUREN_2026_12_02.md`.

## Akzeptanz
Bestehende und neue Vorkommen erscheinen zusammen, Discovery und Entnahme laufen durch denselben Supply-Owner; doppelte Registrierung erhält Restbestand, Konflikte blockieren, Speichern/Laden erhält Zustand und alte Spielstände laden weiterhin. Editorpalette und alle Farbvarianten bleiben verfügbar. Neuer Stand wird für den Benutzereditor übernommen.

## Betroffene Dateien
LocationResourceRuntime, LocationRuntimeState, SingleplayerSupplyState, SingleplayerRuntimeAdapter, gezielte Tests, Dokumentation.

## Prüfung
Gezielte Persistenz-, Wiederbesuch-, Kollisions- und Altstandsprüfungen, bestehender Ortsressourcenverifier, Editor-E2-Verifier, Godot-Import und Zustandsprüfung vor Übernahme.

## Risiken
Editor-IDs kollidieren, Definitionen ändern sich nach Abbau, fremde parallele Änderungen, Speicherformat; fehlerhafte Definitionen vor Mutation ablehnen.

## Zwischenstand 02.12.2026
Die Editor-Sites werden vom MissionSetup beim produktiven Kampagnenadapter an den bestehenden Supply-Ortsowner übergeben; ihre Definitionen und Zustände sind optional rückwärtskompatibel im Checkpoint enthalten. Bereits abgebauter Bestand wird bei Wiederbesuch nicht aufgefüllt; entfernte Sites bleiben unsichtbar konserviert. Farb-/Ertragskonflikte, fehlerhafte Checkpoints und abweichende Definitionen werden vor Mutation abgelehnt. Validiert: `benit_kampagne_20261202_verifier` PASS; `benit_live_kampagne_20261202_verifier` 33/0 (einschl. produktivem Adapter und World-Use); `benit_checkpoint_20261202_verifier` 69/0; `location_resource_runtime_verifier` 21/0; `campaign_supply_progression_verifier` 0 Fehler; `campaign_additive_checkpoint_verifier` 18/0. Ein vollständiger manueller Kampagnendurchlauf steht aus.
