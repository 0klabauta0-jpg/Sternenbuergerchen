# Landen-Knopf: Rumpfprüfung beim Landezonen-Klick (L3) und Wartezeit auf Polisa (A6), 2026-12-05

## Ziel / Problem
- **L3** (`docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md`): Der Klick auf eine Landezone prüft in der Kampagne nur sieben
  Zellen (`FIELD_LANDING.validate`). Der Anflug prüft danach den ganzen Rumpf (`_prepare_ground_ship_landing` →
  `_validate_ground_ship_pose`). Der Spieler kann eine Zone setzen, deren Anflug später scheitert.
- **A6** (`docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`): Auf Polisa erschien nach dem Klick auf den
  Landeplatz 26 s lang kein „Landen“-Knopf.

## Ursache
- `_validate_campaign_field_lz` prüft den Rumpf nur, wenn `_requires_hex_deployment_owner()` **und**
  `FIELD_LANDING.uses_field_body_scale(map)` wahr sind (Commit 749411f45).
- `uses_field_body_scale` verlangt `field_asset_scale_revision > 0` oder `authored_landing_decks`. `maps/polisa_station.json`
  hat beides nicht (die Decks kommen aus dem Stationslayout über `authored_decks`). Auf Polisa ist die Bedingung also falsch,
  der Klick prüft nur sieben Zellen.
- `_prepare_ground_ship_landing` prüft den Rumpf dagegen immer, sobald der Hex-Bodenbesitzer verlangt ist oder der Ort
  `polisa` heißt; `field_scale` steuert dort nur die Ausstiegsprüfung. Klick und Anflug laufen dadurch auseinander.

## Umfang
- `_validate_campaign_field_lz` prüft den Rumpf unter derselben Bedingung wie `_prepare_ground_ship_landing`, an derselben
  Stelle (Deckmitte, sonst Feldmitte). Ausstieg nur im Feldmaßstab, wie beim Anflug.
- Ablehnungen ohne eigenen Text bekommen den Text aus `SHIP_LAND_REASON_TEXTS`.
- `hex_clock_unsynced` (Bodenuhr mitten im Takt) lehnt den Klick nicht ab; das Absetzen prüft ohnehin erneut.
- A6: kurzer Prüfer misst die Wartezeit bis zum Zustand `waiting` auf der echten Polisa-Route und zeigt, ob „Landen“ nach
  einem gültigen Klick sofort bereitsteht.

## Nicht-Ziele
- Keine Änderung an Kartendaten, `field_asset_scale.gd`, `frontier_model_dust.gd`, Hinweiskarte oder Star-Map.
- Kein Umbau der Anflugzeit oder des Kartenzustands.

## Relevante Dokumente
- `docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md` (L3), `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md` (A6),
  `docs/tasks/SPIELFEHLER_EINSATZ_2026_12_05.md`.

## Akzeptanzkriterien
1. Ein Klick auf Polisa auf eine Stelle, die die sieben Zellen besteht, deren Rumpf aber nicht passt, wird sofort abgelehnt.
   Die Karte hat danach keine Landezone, die HUD-Meldung nennt den Grund.
2. Ein Klick auf das Landedeck wird angenommen und „Landen“ (`_can_request_mission_dropship_card_drop`) ist sofort frei.
3. A6: Ursache benannt oder ehrlich als offen vermerkt.

## Betroffene Dateien
- `scripts/tests/mission_tactical_sandbox_controller.gd` (nur `_validate_campaign_field_lz`)
- `scripts/tests/polisa_landen_knopf_l3_a6_verifier.gd` (neu)

## Lokale Prüfung
- `polisa_landen_knopf_l3_a6_verifier` (Wegwerfprofil über `POLISA_TEST_PROFILE`), rot vor dem Fix, grün danach.
- `approach_profile_flow_verifier` und `einsatz_ausfuehren_rechtsklick_verifier` nur, wenn betroffen.

## Risiken / offene Punkte
- Auf anderen Hex-Karten ohne Feldmaßstab prüft der Klick jetzt ebenfalls den Rumpf. Das entspricht dem Anflug, kann aber
  Stellen ablehnen, die bisher (fälschlich) angenommen wurden.
- Ergebnis A6 und Prüferzahlen: siehe Abschnitt „Ergebnis“.

## Ergebnis (2026-12-05)
- **L3 behoben.** `_validate_campaign_field_lz` prüft den Rumpf jetzt unter derselben Bedingung wie der Anflug. Auf Polisa
  wird die Stelle (-9,-51) neben `polisa_pad_01`, die die sieben Zellen besteht, deren Rumpf aber nicht passt, sofort
  abgelehnt: keine Landezone, HUD „Hier passt das Schiff nicht hin“. Auf Karten im Feldmaßstab (GM02, Aschental) bleibt das
  Verhalten gleich, die Prüfstelle (Deckmitte) ist dort identisch mit der bisherigen.
- **A6 nicht nachgestellt, offen für den Playtest.** Auf der echten Route erreicht die Karte `waiting` 0,9 s nach dem Laden der
  Station; nach dem Deck-Klick ist „Landen“ sofort frei. Ein Linksklick auf das Deck setzt aber nur dann eine Landezone, wenn
  vorher „Landezone wählen“ gedrückt wurde (`_is_lz_placement_armed`); sonst wählt er nur das Feld. Da der Hinweis laut A6
  direkt zu „Verwaltung öffnen“ springt, ist die wahrscheinlichste Ursache der fehlende Hinweisschritt (A6-Vorschlag: eigener
  Hinweisschritt für Zone und „Landen“), nicht die Landeprüfung. Das liegt außerhalb dieses Tasks (Hinweisdaten).

| Prüfer | vor Fix | nach Fix | Dauer |
|---|---|---|---|
| `polisa_landen_knopf_l3_a6_verifier` (neu) | 11/2 | 13/0 | 49 s |
| `einsatz_ausfuehren_rechtsklick_verifier` | – | 43/0 | 104 s |
| `approach_profile_flow_verifier` | – | 40/0 | 131 s |

Die Läufe nutzten einen fremden Importcache (Junction); dessen fehlende neuere Assets erzeugen Ladefehler ohne Bezug zur
Landeprüfung.
