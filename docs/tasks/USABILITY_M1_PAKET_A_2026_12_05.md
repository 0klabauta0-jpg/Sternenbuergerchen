# Usability Mission 1: Paket A und B3–B6 (2026-12-05)

Umsetzung aus [USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md](USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md), Paket A (A1–A9) und B3–B6. Nachträglich freigegeben (Nutzer über den Dirigenten): B1/B2 (feste Ankerplätze der Hinweiskarte), D9 (Statuszeile der Polisa-Verwaltung) und die Begriffswahl „Dropship 1 · Entermesser“ / „Credits“.

## Ziel / Problem
Ein neuer Spieler bleibt in Mission 1 an Stellen hängen, an denen Hinweistext, Knopf und Ablauf nicht zusammenpassen: Tankschritt ohne erkennbares Ende, wachsende Statuszeile, Rückflug und Polisa-Sprung ohne passenden Hauptknopf, Polisa-Landung und Hochladen in einem Schritt, Mission 2 beginnt auf der Station mit einem Ziel in der Basis.

## Ursache (aus Code ableitbar)
- A1: `refuel_ship` endet mit `fuel_full`; der Text nennt weder das Ziel noch die Restmenge.
- A2: Sperrgrund (`TerminalLockNote`) und Meldezeile (`ServiceFeedback`) brechen um (`AUTOWRAP_WORD_SMART`) und verändern die Höhe von Fußzeile und Kopf. Bei vollem Tank lautet der Grund „Nur 0.0 Treibstoff bis zum vollen Tank möglich“.
- A4: Nach dem Abheben bleibt der Einsatzort gewählt; „Anflug starten“ bleibt der Hauptknopf. Ein ferner Ort hat einen gesperrten Marker, ein einfacher Klick darauf wirkt nicht (`star_map_canvas.gd`: erst der Doppelklick setzt den Kurs).
- A5: Die Ortsliste erlaubt die Wahl nur am Boden oder im eigenen Orbit; ferne Orte sind „Nur ansehen“.
- A6/A8: Nach `m1_polisa_approach` folgt nur `m1_upload` mit vier Handlungen in einem Erklärsatz.
- A7: Auswahlfeld beginnt immer mit „Serviceschiff auswählen“; Polisa nimmt den Rohnamen („Dropship 1“), die Basis `frontier_ship_visuals.get_ui_display_name` („Entermesser 1“).
- A9: `m2_accept` zeigt nach dem Hochladen sofort, alle Ziele liegen in der Basis.
- B3: Während des Anflugs („Ortskarte wird geladen“) gilt noch `m1_approach`; während der Landung noch `m1_land`, beide ohne sichtbares Ziel.
- B4: Der Ankunftssatz im Handflug nennt „Orbit ansehen“, auch wenn „An Mondbasis landen“ oder „Anflug starten“ bereitsteht.
- B5/B6: Hinweis und Auftragskarte nennen verschiedene Wege bzw. Wörter.

## Zustandsbesitz
Unverändert. Hinweise lesen weiter nur Schnappschüsse. Neue Einsatz-Fakten (`m_admin_open`, `m_terminal_walkable`, `m_terminal_ready`) werden in `campaign_tutorial_presenter` nur gelesen (Stationsseite, `get_polisa_administration_access`). Die Vorwahl eines einzelnen Schiffs und der vorgemerkte Heimkurs gehen über die bestehenden Befehle (`select_location_view_craft`, Kursvorschau der Sternkarte); kein neuer Zustand in UI-Skripten.

## Umfang
- `data/campaign_hint_arrows.json`: Texte A1, A5, B5, B6; neue Schritte Anflug-Warten (B3), Polisa-Landung (A6), Polisa-Schritte Absetzen/Verwaltung/Terminal/Hochladen (A8), Heimflug vor Mission 2 (A9).
- `scripts/meta/campaign_hint_arrows.gd`: Platzhalter `{fuel.missing}`, Feld `wait_text` (Text ohne sichtbares Ziel).
- `scripts/meta/campaign_tutorial_presenter.gd`: Fakten für die Polisa-Schritte.
- `scripts/meta/singleplayer_services_presenter.gd`: feste Statuszeilen, „Tank ist voll.“, Vorwahl bei genau einem Schiff.
- `scripts/core/singleplayer_supply_state.gd`: Umlaute in Meldungen (C6 für Tanken/Ausrüsten).
- `scripts/ui/star_map_screen.gd`: Heimkurs nach dem Abheben ohne offenen Auftrag, Ankunftssatz passend zum Knopf.
- `scripts/ui/star_map_navigation_tree.gd`: ferner Ort in der Liste setzt den Kurs.
- `scripts/ui/polisa_station_screen.gd`: einheitlicher Schiffsname, Vorwahl, kein Scheintank; D9 Statuszeile.
- `scripts/ui/campaign_hint_arrow.gd`: Ankermodus (`card_slots`, `info_rects`, `suppress_pointer`, `slot_layout`).
- `scripts/terrain/frontier_ship_visuals.gd` (zentrale Namensregel), `scripts/ui/location_presence_projection.gd` (gleiche Regel für Kartenschilder).

## Nicht-Ziele
- Volltanken-Knopf (Paket F), Änderungen am Missions-HUD und an `star_map_canvas.gd`.
- A3 und die ausbleibende „Landen“-Taste (A6, Landeprüfung) werden nur nachgestellt bzw. notiert.

## Relevante Contracts / Dokumente
- `docs/dev/campaign_introduction_contract.md`
- `docs/dev/ui_native_design_contract.md`
- [HINWEISKARTE_SCHRITTWECHSEL_2026_12_05.md](HINWEISKARTE_SCHRITTWECHSEL_2026_12_05.md)

## Akzeptanzkriterien
- Der Tankschritt nennt die Restmenge bis zum vollen Tank.
- Sperrgrund und Meldezeile im Versorgungsterminal brechen nicht um; bei vollem Tank steht „Tank ist voll.“
- Gibt es am Ort genau ein Schiff, ist es im Versorgungsterminal und in Polisa vorgewählt; beide zeigen denselben Namen.
- Nach dem Abheben von einem Ort ohne offenen Auftrag ist der Kurs zur Heimatbasis vorgemerkt und „Start“ ist der Hauptknopf.
- Ein ferner Ort in der Ortsliste setzt den Kurs in seinen Orbit.
- Polisa: Landen, Absetzen, Verwaltung, Terminal und Hochladen sind je ein Schritt; nach dem Hochladen kommt „Zurück zur Heimatbasis“ vor Mission 2.
- Während Anflug und Landung zeigt die Karte „Bitte warten“ statt eines erledigten Schritts.
- B1/B2: Die Karte steht auf einem von vier festen Plätzen (oben mittig, rechts oben, rechts unten, links unten), bleibt dort, solange der Platz frei ist, und meidet Knöpfe, Infofelder und Schilder. Der Pfeil zeigt allein auf das Ziel. Über Vollbildfenstern des Rahmens bleibt die Karte sichtbar; nur der Pfeil entfällt dort, wo er ins Fenster ragen würde.
- D9: Wechselt der Terminalzustand, wird die alte Vorgangsmeldung der Polisa-Station geleert.
- Schiffsname überall „Dropship N · Entermesser“; ausgeschrieben „Credits“.

## Betroffene Dateien
Siehe Umfang; Prüfer unter `scripts/tests/`.

## Lokale Prüfung
Siehe Abschnitt Ergebnis unten.

## Risiken / offene Punkte
- Textänderungen an Hinweisen können Prüfer brechen, die Texte wörtlich vergleichen.
- Die Polisa-Fakten hängen am Missionscontroller (`get_polisa_administration_access`); fehlt die Methode, bleiben die Schritte beim Zeigen auf „Verwaltung“.

## Ergebnis
Stand je Punkt:
| Punkt | Stand |
|---|---|
| A1 | erledigt: Text nennt Restmenge (`{fuel.missing}`) und das Ziel „voller Tank“ |
| A2 | erledigt: Sperrgrund und Meldezeile einzeilig (Kürzung mit Tooltip), „Tank ist voll.“ |
| A3 | offen: nicht nachgestellt; liegt im Missionscontroller (nicht Teil dieses Tasks) |
| A4 | erledigt: Heimkurs nach dem Abheben vorgemerkt, „Start“ ist Hauptknopf, Pfeil darauf. Offen: einfacher Klick auf das Namensschild (`star_map_canvas.gd`); Texte sagen jetzt „Doppelklick“ |
| A5 | erledigt: Ortsliste setzt Kurs zu fernen Orten |
| A6 | teilweise: Warte- und Landeschritt mit „Bitte warten“. Die gesperrte „Landen“-Taste hängt an der Landeprüfung (andere Sitzung) |
| A7 | erledigt: einziges Schiff vorgewählt, überall „Entermesser 1“, kein Scheintank in Polisa |
| A8 | erledigt: Landen, Absetzen, Verwaltung, Terminal, Hochladen je ein Schritt |
| A9 | erledigt: `m2_return_home` vor Mission 2; Hinweiskarte meidet die Knöpfe der Polisa-Station |
| B3 | erledigt: Warte-Schritte während Anflug und Landung |
| B4 | erledigt: Ankunftssatz nennt den bereitstehenden Knopf |
| B5/B6 | Hinweistexte angeglichen; Auftragskarte (`mission_context_cursor.gd`) sagt noch „GO drücken“/„hebt dann ab“ |
| C6 | Tanken/Ausrüsten mit Umlauten; `singleplayer_campaign_state.gd:467` noch „bestaetigt“ |
| B1/B2 | erledigt: Ankermodus der Hinweiskarte (siehe Akzeptanz) |
| D9 | erledigt: Statuszeile leert sich beim Wechsel des Terminalzustands |
| Begriffe | erledigt: „Dropship 1 · Entermesser“ zentral in `frontier_ship_visuals.get_ui_display_name` sowie in `craft_title` (Sternkarte, Kartenschilder); „Kredite“ → „Credits“ in Terminal und Sternkarte. Abgeschnitten: der kompakte Schiffschip der Basis bei offenem Smart Mobile („Dropship 1 · Entermess…“, nicht meine Datei) |

Prüfer (headless, Wegwerfprofil):
- neu `usability_m1_paket_a_verifier` 54/0 (vor der Änderung rot: 6/22 mit Skriptfehlern; die Prüfungen für B1/B2 und D9 brechen auf dem alten Stand mit fehlenden Funktionen ab)
- angepasst, weil sie Texte bzw. die alte Vorwahl prüften: `base_service_craft_select_verifier` 6/0, `campaign_hint_arrows_flow_verifier` 47/0, `polisa_verwaltung_verifier` 53/0, `guided_campaign_c_probe` (Bildlauf 1920×1080, Ergebnis siehe Status)
- wegen Ankermodus bzw. Namen angepasst: `campaign_hint_arrows_toggle_verifier` 57/0 (Karte und Pfeil einzeln geschützt), `ui_native_r4_cutlass_identity_verifier` 33/0, `star_map_o9_verifier` 222/0, `terminal_panel_verifier` 214/0 („Credits“)
- Nachbarn: `campaign_hint_arrow_component` 89/0, `homebase_shell_verifier` 107/0, `ui_shell_verifier` 242/0, `compact_singleplayer_panels` 9/0, `terminal_panel` 214/0, `starmap_course_preview` 85/0, `starmap_site_double_click` 50/0, `starmap_approach_feedback` 18/0, `star_map_ui` 146/0, `star_map_o9` 222/0, `star_map_campaign_locations_test` 146/0
- vorbestehend rot (auch auf HEAD): `orbit_quantum_selection_boundary_verifier` 0/4
- `campaign_intro_loop_smoke` 115/1, wie auf main (Landung außerhalb der Versorgungsfläche, siehe Status)
- einmal wackelig, im Wiederholungslauf grün: `campaign_hint_arrows_flow_verifier` „A1 Platz: Eckwinkel“

Bildbelege (1920×1080): Sternkarte nach dem Abheben mit Heimkurs und Pfeil auf „Start“; Polisa-Verwaltung mit Pfeil auf „Zum Datenterminal gehen“ und „Entermesser 1 · Tank 66 / 100“.
