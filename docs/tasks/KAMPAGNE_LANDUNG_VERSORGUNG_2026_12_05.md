# Kampagne: Versorgung nach Landung und Landeprüfung beim Klick (2026-12-05)

## Ziel / Problem
1. `campaign_intro_loop_smoke` 115/1: Am Handelsposten bleiben Kaufen und Tanken nach der Landung gesperrt
   („Versorgung erst nach Landung am passenden Versorgungsort“).
2. A6/L3: Der Kampagnenklick soll dieselbe Rumpfprüfung wie der Anflug nutzen und den Grund beim Klick deutsch melden.

## Ursache
1. **Echter Spielfehler, Datenabweichung seit `4bd6527d1`** (Standard-Landedecks auf Spielmaß): Die Landedecks
   `trade_pad_01`/`trade_pad_02` in `maps/trade_outpost.json` (`place_presentation.pads`) wurden auf (-13.5, 4.33) und
   (22.5, 38.97), Größe 13 × 16, verschoben. Die gleichnamigen Versorgungsflächen (`place_presentation.ground_services`)
   blieben auf den alten Deckrechtecken (12.5, 9.53) und (20.0, 11.2), Größe 5.5 × 4.2. Vorher waren beide Angaben gleich.
   Kein Deck überlappt seither eine Versorgungsfläche; wer auf einem Deck landet, bekommt keinen Dienst.
2. **Im aktuellen Code bereits umgesetzt.** `_validate_campaign_field_lz` (Missionscontroller) ruft seit `749411f45`
   (03.12.) im Feldmaßstab `_validate_ground_ship_pose` mit Ausstiegsprüfung auf; `_place_lz_from_screen_position` zeigt
   die Meldung beim Klick. Der Restbefund liegt nur im gesperrten Controller (siehe offene Punkte).

## Zustandsbesitz
Unverändert. `ground_service_access.gd` bleibt eine Lesehilfe; sie liest die Fläche jetzt am Landedeck gleicher ID
(eine Quelle) statt an einem zweiten Rechteck. Keine Kartendaten geändert.

## Umfang
- `scripts/mission/ground_service_access.gd`: neue `service_bounds(map, service)`; Deck gleicher ID gewinnt, sonst eigenes Rechteck.
- `scripts/tests/ground_service_deck_area_verifier.gd`: neuer kurzer Prüfer (vorher 3/4, nachher 7/0).
- `scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd`: `_service_landing` nutzt `service_bounds` (Prüfer zielt auf dieselbe Fläche wie das Spiel).

## Nicht-Ziele
Keine Kartenänderung, kein Eingriff in `mission_tactical_sandbox_controller.gd`, kein L2.

## Akzeptanz
- Landung auf `trade_pad_01`/`02` gibt Kaufen, Tanken, Fracht, Reparatur frei; abseits und ohne Berechtigung nicht.
- `campaign_intro_loop_smoke` ohne die Versorgungszeile rot.

## Prüfung
Siehe Statuseintrag in `docs/IMPLEMENTATION_STATUS.md`.

## Offene Punkte / Risiken
- A6 Rest, nur im Controller lösbar: `preview_station_craft_admission` (Polisa-Klick, um Zeile 36488) prüft mit
  `FIELD_LANDING.validate` nur 7 Zellen. A6 trat auf Polisa auf. Ob dort der Rumpf je scheitert (authored Station-Decks),
  ist nicht nachgestellt. Zweite mögliche Lücke: `_validate_ground_ship_pose` liest den Anflugwinkel der Karte; der Klick
  setzt danach `_get_approach_angle_name()`. Weicht der Winkel ab, prüft der Klick einen anders gedrehten Rumpf.
- `landscape_kulisse.gd` schützt weiter 3 × 3 um die alte Servicemitte (nur Dekoration, Kartenbereich, nicht geändert).
