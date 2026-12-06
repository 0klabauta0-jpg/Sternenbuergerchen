# Notruf-Ort erst nach Annahme des Auftrags sichtbar (06.12.2026)

## Ziel / Problem
Nutzerwunsch: „Die Karte Notruf sollte man nicht sehen können, es sei denn, man nimmt den Notruf an.“
Bisher stand die Karte „Fernwacht“ mit dem Ort „Notruf“ (`distress_orbit`) von Kampagnenbeginn an im Systembaum der
Sternkarte und als Kartenschild auf der Sternkarte; sie war als Ziel wählbar.

## Ursache
`SingleplayerCampaignState.validate_location_visit` gab `distress_orbit` seit der Freigabe vom 25.11.2026 ohne Auftrag frei
(„Umsehen auf der Orbit-Karte, keine Begegnung“). Zusätzlich listete der Systembaum (`star_map_navigation_tree.gd`) jeden Ort,
auch gesperrte, nur grau.

## Umfang
- Kampagnenstand: neue Liste `HIDDEN_UNTIL_ACCEPTED_LOCATION_IDS = ["distress_orbit"]`. Für diese Orte meldet
  `validate_location_visit` ohne angenommenen Auftrag (`accepted`/`active`/`pending_upload`, wie `has_open_job_at`)
  `{ok:false, hidden:true, reason:"job_not_accepted"}`. Die Freigabe vom 25.11. für den Notruf entfällt.
- Anzeige liest nur dieses Merkmal aus `campaign.location_availability` (Adapter-Schnappschuss):
  - Systembaum: verborgene Orte (und damit die Karte „Fernwacht“) werden nicht angelegt.
  - Sternkarte: verborgene Orte sind keine Ziele (`_destination_ids`), also kein Kartenschild, kein Anflug-Knopf;
    die Treibstoffangabe beim Kurs nennt keinen verborgenen Ort.
- Zielwahl im Spiel läuft weiter über `_campaign_operation_gate` → `validate_location_visit` und wird damit abgelehnt.

Zustandsbesitz unverändert: die Wahrheit bleibt der Auftragsstatus im Kampagnenstand; die UI speichert nichts.

## Nicht-Ziele
- Freies Spiel (ohne Kampagnenreihenfolge) bleibt unverändert; dort gilt der Notruf-Ort weiter als anfliegbar.
- Auftragstafel: der Notruf-Auftrag selbst bleibt sichtbar und annehmbar, sobald sein Vorgänger fertig ist.
- Keine Änderung an Begegnung, Rückweg (`encounter_return`) oder Spielständen.
- Nach Abschluss (`completed`) oder Scheitern (`failed`) ist der Ort wieder verborgen; eine erneute Annahme zeigt ihn wieder.

## Relevante Dokumente
`docs/dev/orbit_quantum_travel_contract.md` (Notrufeinsatz), `docs/dev/starmap_smart_mobile_contract.md`,
`docs/dev/campaign_introduction_contract.md` (Mission 5 beginnt beim Anflug auf `distress_orbit`).

## Akzeptanz
- Kampagnenbeginn und „Auftrag 5 annehmbar, nicht angenommen“: kein Baumeintrag Fernwacht/Notruf, kein Kartenschild, kein Ziel,
  Ortsprüfung `hidden`.
- Nach Annahme: Baumeintrag, Kartenschild und Zielwahl vorhanden.
- Benachbarte Sternkarten- und Auftrags-Verifier ohne neue Fehler.

## Betroffene Dateien
- `scripts/core/singleplayer_campaign_state.gd`
- `scripts/ui/star_map_navigation_tree.gd`, `scripts/ui/star_map_screen.gd`
- neu `scripts/tests/notruf_ort_sichtbarkeit_verifier.gd`
- angepasst (alte Freigabe 25.11. festgeschrieben): `small_outposts_locations_verifier`, `campaign_additive_jobs_verifier`,
  `singleplayer_job_board_locked_job_verifier`, `orbit_map_view_verifier`
- Bilder `docs/qa/notruf_sichtbarkeit_20261206/` (vorher_/nachher_ × beginn, angeboten, angenommen; 1920×1080)

## Lokale Prüfung
`notruf_ort_sichtbarkeit_verifier` kopflos (Struktur) und mit Fenster `--resolution 1920x1080` (Bilder, Umgebungsvariable
`NOTRUF_BILD_TAG=vorher|nachher`). Ergebnisse im Statuseintrag.

## Risiken / offene Punkte
- Ein Spielstand, der gerade frei (ohne Auftrag) am Notruf-Ort im Orbit steht, findet den Ort nicht mehr in der Liste; laut
  Regel „alte Spielstände verwerfen“ nicht weiter behandelt.
- Drei Sternkarten-Verifier (`starmap_smart_mobile_verifier`, `star_map_ui_verifier`, `astra_encounter_return_fixes_20261113`)
  verlangen eine isolierte Projektkopie (`SB_REVIEW2_USER_DIR`) und liefen hier nicht.
