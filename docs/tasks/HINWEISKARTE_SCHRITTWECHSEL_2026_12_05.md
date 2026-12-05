# Hinweiskarte verdeckt beim Schrittwechsel kurz einen Knopf (2026-12-05)

Teil des Pakets „Sammellauf-Rote“ (Abschnitt 14 des [Arbeitsauftrags](ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md)).

## Ziel / Problem
`guided_campaign_c_probe` meldete 44/1: Die Hinweiskarte verdeckte in den Schritten `m1_lift` (Pfeil über dem Knopf „drop“) und `m2_accept` (Karte über Knöpfen des Personalfensters) einen sichtbaren Knopf.

## Ursache
`campaign_tutorial_presenter._refresh_arrow_avoid` rechnet die Ausweichflächen höchstens alle 0,5 s. Beim Wechsel zu einem neuen Schritt erscheinen Knöpfe sofort, die Ausweichflächen sind dann bis zu 0,5 s alt, und Karte oder Pfeil liegen kurz auf einem Knopf. Die Probe misst genau im ersten Bild eines Schritts.

## Zustandsbesitz
Unverändert; nur Darstellung. Der Hinweisfortschritt bleibt bei den bisherigen Besitzern.

## Umfang
Wechselt der aktive Hinweis, rechnet `_apply_hint_arrows` die Ausweichflächen sofort neu und legt Karte und Pfeil noch einmal aus. Die Drossel gilt sonst weiter. In der Probe eine Zeile: `Rect2.abs()` vor `intersects`, damit kleine Knöpfe keine „Rect2 size is negative“-Meldungen erzeugen.

## Nicht-Ziele
Keine neue Platzierungslogik in `campaign_hint_arrow.gd`.

## Akzeptanz
`guided_campaign_c_probe` grün, keine „Rect2 size is negative“-Zeilen; Nachbarn unverändert.

## Betroffene Dateien
- `scripts/meta/campaign_tutorial_presenter.gd`
- `scripts/tests/guided_campaign_c_probe.gd`

## Lokale Prüfung
`guided_campaign_c_probe` 44/1 → 45/0, viermal grün (davon drei Läufe einer Sichtung); `m1_lift` war schon im ersten Lauf behoben. `campaign_hint_arrows_flow_verifier` 48/0, `review_hb_homebase_20261205_verifier` 11/0.

## Risiken / offene Punkte
- `m2_accept` war nach der Änderung nicht mehr nachzustellen. Dass dieselbe Zeitursache dahintersteckt, ist wahrscheinlich, aber nicht gegengeprüft.
- Nur headless geprüft.
