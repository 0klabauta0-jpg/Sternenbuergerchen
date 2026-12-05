# Paket F: Volltanken (05.12.2026)

## Ziel / Problem
Tanken bis zum vollen Tank kostet bisher mehrere Klicks: Der Tankknopf kauft eine eingestellte Menge (Standard 10), der Hinweisschritt `refuel_ship` (auch `m2_refuel`, `m3_refuel`) endet aber erst bei vollem Tank (`done_when: fuel_full`). Befund A1 aus `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`, Paket F („Volltanken“).

## Vertrag (Zielverhalten)
- Im Versorgungsfenster (Basis, Händlerposten, Absturzstelle) und im Polisa-Stationsfenster gibt es den Knopf **„Volltanken“**.
- Ein Klick kauft genau den fehlenden Treibstoff bis zum vollen Tank. Credits sinken um den üblichen Preis (`ceil(Menge × Preis je Einheit)`).
- Reichen die Credits nicht, kauft der Klick so viele ganze Einheiten, wie die Credits bezahlen, und meldet das („Credits reichen nur für …“).
- Der Knopf ist gesperrt bei vollem Tank („Tank ist voll.“) und ohne Credits für eine Einheit („Keine Credits“). Sonst nennt der Tooltip Menge und Preis vorab, z. B. „40 Treibstoff für 80 Credits“.
- Die Hinweisschritte `refuel_ship`, `m2_refuel`, `m3_refuel` zeigen auf „Volltanken“ und enden wie bisher bei vollem Tank.

## Zustandsbesitz
- Wahrheit bleibt in `SingleplayerSupplyState`: Der vorhandene Befehl `refuel` bekommt die Nutzlast `fill: true`. Der Zustand berechnet Menge und Preis selbst (`full_refuel_quote`, statisch, einzige Preisstelle neben `_refuel`), bucht über denselben Kaufpfad und gibt einen Beleg mit `request_id` wie jeder Kauf.
- Fenster (`singleplayer_services_presenter.gd`, `polisa_station_screen.gd`) senden nur den Befehl und zeigen die Vorschau aus derselben statischen Funktion an. Kein Zustand im Fenster.
- Der Befehlsweg ist unverändert (`request_operation("refuel", …)` → Adapter → Versorgung); keine neue Operation, keine neue Freigabeliste. Mehrspieler hat keinen eigenen Versorgungsweg.

## Nicht-Ziele
- Kein Umbau des Mengen-Tankknopfs (bleibt für Teilmengen).
- Keine Änderung an `done_when` (Schritt endet weiter bei vollem Tank).
- Keine Kampagnenläufe.

## Betroffene Dateien
- `scripts/core/singleplayer_supply_state.gd`
- `scripts/meta/singleplayer_services_presenter.gd`
- `scripts/ui/polisa_station_screen.gd`
- `data/campaign_hint_arrows.json` (nur `refuel_ship`, `m2_refuel`, `m3_refuel`)
- `scripts/tests/paket_f_volltanken_verifier.gd` (neu)

## Akzeptanz / lokale Prüfung
- `paket_f_volltanken_verifier`: füllt genau bis voll, Credits sinken um den Preis; Begrenzung bei wenig Credits mit Meldung; gesperrt bei vollem Tank und ohne Credits; Tooltip nennt Menge und Preis; Hinweisschritt zeigt auf „Volltanken“ und endet danach.
- Bestehend grün: `playtest_20261109_trade_refuel_verifier`, `usability_m1_paket_a_verifier`, `terminal_panel_verifier`, `homebase_refuel_terminal_verifier`.

## Risiken / offen
- Hinweis im echten Kampagnenablauf (Pfeil auf „Volltanken“) nur strukturell geprüft; offen für den Playtest.
- Begriff: Das Fenster sagt „Treibstoff“, daher auch der Tooltip (nicht „Sprit“).
