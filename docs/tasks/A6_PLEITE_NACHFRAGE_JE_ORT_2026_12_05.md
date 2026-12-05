# A6: Pleiteprüfung rechnet die Händlernachfrage je Ort (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
Die Pleiteprüfung schätzt den Erlös aus verkaufbarer Fracht zu hoch, wenn mehrere Schiffe am selben Ort stehen. Codex-Beleg: Schätzung 68, der Händler nimmt aber nur 34 ab, der zweite Verkauf scheitert mit `demand_full`. Die Kampagne kann dadurch eine Pleite übersehen.

## Ursache
`SingleplayerRuntimeAdapter._bankruptcy_sellable_proceeds` ruft `SingleplayerSupplyState.get_sellable_proceeds` je Schiff auf. Die Versorgung zieht die Restnachfrage (`buy_limit`) nur innerhalb eines Aufrufs ab, also für jedes Schiff neu.

## Zustandsbesitz
Unverändert: `SingleplayerSupplyState` besitzt Lager, Markt und Restnachfrage; der Adapter liest nur. Kein neuer Zustand.

## Umfang
Der Adapter sammelt die Behälter je Ort und fragt die Versorgung je Ort einmal. Ein gemeinsamer Frachtaufzug zählt weiterhin einmal.

## Nicht-Ziele
Keine Änderung an `get_sellable_proceeds`, an Preisen oder an der Pleiteregel.

## Akzeptanz
Zwei Schiffe mit je einem Dünger bei Nachfrage 1 am selben Ort ergeben 34; ein drittes Schiff an einem anderen Ort wird getrennt gerechnet (68).

## Betroffene Dateien
- `scripts/meta/singleplayer_runtime_adapter.gd`
- `scripts/tests/pleite_nachfrage_je_ort_verifier.gd` (neu)

## Lokale Prüfung
`pleite_nachfrage_je_ort_verifier` (vorher rot, nachher grün), Nachbarn `campaign_bankruptcy_verifier`, `campaign_bankruptcy_flow_verifier`.

## Risiken / offene Punkte
Nur headless geprüft.
