# A1: Handelsbeleg nach „Fortsetzen" (2026-12-05)

Teil von Etappe A aus [ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md).

## Ziel / Problem
Nach dem Laden eines Spielstands meldet das Versorgungsfenster einen Verkauf als „Waren verkauft", bucht aber nichts. Die Versorgung antwortet mit `"replayed": true`, weil die Belegnummer `services-sell:<Instanz>:<Zähler>` im neuen Programmlauf wieder genauso beginnt und der gespeicherte Beleg sie schon kennt. Marktkauf, Kauf, Tanken und Bodendienst bauen ihre Nummer genauso.

## Ursache
`scripts/meta/singleplayer_services_presenter.gd` setzt in `_submit_market`, `_submit_sell`, `_submit` und `_ground_request` nur `get_instance_id()` und `_sequence` zusammen. Beide sind in jedem Programmlauf gleich. Die Baumenü-Wege derselben Datei hängen bereits das Sitzungskennzeichen `_request_session` (Zeit plus Zufall je Lauf) an.

## Zustandsbesitz
Unverändert: `SingleplayerSupplyState` besitzt Guthaben, Lager und die Belegliste `_requests` (mit dem Spielstand gespeichert). Der Presenter erzeugt nur die Anfrage-Kennung und zeigt die Antwort. Er hält keinen Handelszustand.

## Umfang
- Die vier Wege hängen `_request_session` an ihre Nummer an (gleiches Muster wie `campaign-service`).
- Antwortet die Versorgung mit `replayed`, meldet das Fenster „Bereits gebucht" statt der Erfolgsmeldung des alten Belegs.

## Nicht-Ziele
Keine Nummernvergabe durch die Versorgung, keine Änderung an der Beleglogik oder am Speicherformat.

## Akzeptanz
- Verkauf, Speichern, Laden in frischem Zustand, erneuter Verkauf: Das Guthaben steigt.
- Dieselbe Nummer zweimal bucht nur einmal und wird nicht als neuer Verkauf gemeldet.
- Für Marktkauf, Kauf, Tanken und Bodendienst ergeben zwei Läufe mit gleichem Zähler verschiedene Nummern; ein zweiter Klick auf Tanken während einer offenen Anfrage sendet nichts.

## Betroffene Dateien
- `scripts/meta/singleplayer_services_presenter.gd`
- `scripts/tests/handelsbeleg_neustart_verifier.gd` (neu)

## Lokale Prüfung
`handelsbeleg_neustart_verifier` (vorher rot, nachher grün), Nachbarn `campaign_build_request_id_verifier`, `commodity_market_verifier`.

## Risiken / offene Punkte
- Das Sitzungskennzeichen ist Zeit in Millisekunden plus `randi()`. Eine Kollision bräuchte zwei Läufe in derselben Millisekunde mit gleicher Zufallszahl.
- Nur headless geprüft.
