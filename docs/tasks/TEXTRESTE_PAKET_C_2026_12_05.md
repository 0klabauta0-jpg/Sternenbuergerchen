# Textreste aus Paket C und Skirmish-Hochladen (2026-12-05)

## Ziel / Problem
Nach `USABILITY_M1_PAKET_C_2026_12_05.md` blieben sichtbare Texte, die dem Vertrag `docs/dev/player_terminology_contract.md` widersprechen. Außerdem erwartet `playtest_20261109_singleplayer_loop_smoke` (44/1) im Skirmish einen Heim-Upload, über den der Nutzer jetzt entschieden hat.

## Ursache
Die Dateien gehörten damals Paket A oder waren nicht im Auftrag. Im Skirmish gilt `_enforce_sequence` nicht (`singleplayer_campaign_state.gd`), der Auftrag schließt direkt ab; der Prüfer wartete auf `pending_upload`.

## Umfang
- `mission_context_cursor.gd`: „GO drücken (Taste G)“.
- „Cr“ → „Credits“ in `singleplayer_supply_state.gd`, `singleplayer_services_presenter.gd`, `polisa_station_screen.gd` (nur Anzeige); in den beiden Kern-/Dienstdateien zusätzlich die Umschrift „bestaetigt“.
- `data/campaign_hint_arrows.json`: „Ausführen“ als Knopfname → „GO“.
- `selected_fireteam_decision_presenter.gd`: Umlaute in allen Spielertexten (Eingabeschlüssel bleiben).
- `mission_team_chip_presenter.gd`: Ablehnungs-Tooltip im Mehrspieler deutsch, ohne interne Bezeichner. Die Diagnosefelder (`feedback_line`, `next_action_detail` usw.) bleiben unverändert.
- Nutzerentscheidung 05.12.: Im Skirmish entfällt das Hochladen. Eine Zeile in `campaign_introduction_contract.md`; Erwartung im Smoke angepasst, Kampagnen-Unterklasse erwartet weiter `pending_upload`.

## Nicht-Ziele
`mission_tactical_sandbox_controller.gd`, `fireteam_movement_controller.gd`, `maps/`, `scripts/terrain/*`, `homebase_screen.gd`. Keine Schlüssel, IDs oder Spielregeln.

## Zustandsbesitz
Unverändert; nur Anzeigetexte, Vertrag und Prüfererwartung.

## Relevante Contracts
`docs/dev/player_terminology_contract.md`, `docs/dev/campaign_introduction_contract.md`.

## Akzeptanzkriterien
`scripts/tests/textreste_paket_c_verifier.gd` vorher rot, nachher grün (unter 60 s). Betroffene kurze Nachbarprüfer nicht schlechter als vorher.

## Betroffene Dateien
Siehe Umfang, dazu die Prüfer, die alte Texte erwarten.

## Lokale Prüfung
Siehe Statuseintrag. Der Smoke-Durchlauf (mehrere Minuten, echtes 1x) läuft hier nicht (Nutzerregel).

## Risiken / offene Punkte
- Der Smoke ist hinter der geänderten Stelle im Skirmish noch nie gelaufen; offen für den Playtest.
- Die Auftragskarte in `mission_context_cursor.gd` nennt nach der Datenbergung auch außerhalb der Kampagne den Weg nach Polisa.
- „Cr“ bleibt im EVAC-Knopf (`mission_tactical_sandbox_controller.gd`, fremder Besitz).
