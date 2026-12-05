# Usability Mission 1, Paket E: Rückmeldung und Rahmen (2026-12-05)

Umsetzung von Paket E aus [USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md](USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md) nach den Entscheidungen des Nutzers vom 05.12.2026. E7 gehört zu Paket C, E5 wird hier nur als Ideenliste geplant.

## Ziel / Problem
Am Ende von Mission 1 fehlt eine Auswertung. Das Wachstum der eigenen Leute ist deshalb nicht spürbar. Beim Kampagnenstart fehlt ein Einstieg in Rolle und Welt. Die Einsatzzeit ist unerklärt und läuft auch auf der friedlichen Station. Dort zeigt der Einsatz-HUD Kampfelemente. Die Munition wird nie erklärt. Der Hinweis „Munition knapp“ liegt über dem Landeknopf der Sternkarte.

## Ursache (aus Code ableitbar)
- **E1:** Den Auswertungsbildschirm gibt es noch (`scripts/meta/debrief_screen.gd`, Szene `scenes/meta/debrief_test_screen.tscn`). `_on_mission_combat_resolved` übersprang ihn seit `7011ce4b2` (Quantenflug), sobald das Schiff nach dem Einsatz im Orbit war (`_has_space_route_in_progress`). Der Kampagneneinsatz endet immer mit einem Aufstieg in den Orbit, deshalb kam direkt die Sternkarte. Endet der Einsatz im Hintergrund, stellte `_run_location_callback` danach die vorige Ansicht wieder her.
- **E3:** Die Einsatzzeit ist das Zeitlimit des Szenarios (`time_limit_seconds`). Sie läuft ab der Landung. Ihr Ablauf ist eine Niederlage (`mission_combat_resolution_resolver.gd`, `time_limit`). `polisa_visit` hatte 1200 s, obwohl die freien Besuche seit W3 kein Limit haben.
- **E4:** Der Einsatz-HUD (`mission_a5_hud_layout.gd`) kannte für `polisa_visit` keinen eigenen Text. Deshalb galt der allgemeine Text „Einsatzziel sichern“, und Feuerregel und Befehlskacheln wurden immer gezeigt.
- **E6:** Die Abflugzeile (`_report_launch_save`) erscheint beim Abheben als Toast unten mittig. Wenige Sekunden später kommt die Sternkarte mit „An Mondbasis landen“ an derselben Stelle.

## Umfang
- **E1:** Die Auswertung kommt auch, wenn das Schiff nach dem Einsatz im Orbit ist. Ihr Knopf heißt dann „Weiter zur Sternkarte“ und führt dorthin. Endet ein Einsatz im Hintergrund, während Sternkarte oder Basis offen sind, bleibt die Auswertung sichtbar. Eine andere laufende Einsatzansicht wird dabei nicht unterbrochen. Neu sind eine Belohnungszeile und eine Erfahrungszeile je Person (siehe unten).
- **E2:** Bei einer neuen Kampagne erscheinen vier Einführungskarten mit „Weiter“, „Überspringen“ und auf der letzten Karte „Los geht's“: Du bist Commander, Eure Heimatbasis, Deine Leute (Namen und Porträts aus dem Kader), Euer erster Auftrag. Die Karten stehen in einem eigenen Skript (`scripts/ui/campaign_intro_cards.gd`). Die Bilder sind vorhandene Hauptmenübilder und die Porträts aus dem Kader.
- **E3:** Die Auftragsdetails im Smart Mobile nennen unter „EINSATZZEIT“ die Zeit aus dem Szenario: ab der Landung N Minuten; die Zeit steht bei Pause still; ihr Ablauf lässt den Einsatz scheitern. In der Einsatzkopfzeile steht „Einsatzzeit“ nur mit einem echten Limit, dazu ein Kurztext als Tooltip. Der Polisa-Besuch hat wie die anderen freien Besuche kein Zeitlimit mehr und zeigt deshalb keine Einsatzzeit.
- **E4:** Bei `polisa_visit` zeigt der Einsatz-HUD „STATIONSBESUCH“ und „Verwaltung aufsuchen“, danach „Verwaltung erledigt · zurück zum Schiff“. Die Brotkrume lautet „Einsatz › Stationsbesuch“. Feuerregel, Halten, Flanke, Nehmen, Ziel und Leeren sind ausgeblendet; Bewegen, Ausführen und Löschen bleiben.
- **E6:** Beim ersten Auftrag (Satellitenbergung) erklären die Auftragsdetails unter „MUNITION“ Magazine und Fächer. Die Abflugzeile mit Speicher- und Munitionshinweis steht oben unter der Kopfzeile statt über den Landeknöpfen. Mit Munitionshinweis bleibt sie 9 s sichtbar. Der Wortlaut „Munition knapp: n Fach leer.“ bleibt.

## Nicht-Ziele
- E5 (Übergänge) wird nicht gebaut, siehe Ideenliste.
- Keine neue Spielwahrheit: Auswertung, Karten und HUD lesen nur.
- Kein Umbau der Auswertung; ihr Aufbau (O11) bleibt.
- Keine Änderung an Dateien anderer Sitzungen (Liste im Auftrag). Was dort nötig wäre, steht unter „Offen“.

## Zustandsbesitz
Unverändert. Die neue Ergebniszeile `job_reward` schreibt der Laufzeit-Adapter beim Buchen des Einsatzergebnisses in das Ergebnis. Bei sofort gebuchter Belohnung ist es der gebuchte Betrag (`credits_added`). Wartet der Auftrag auf das Hochladen (`pending_upload`), ist es der Betrag aus den Auftragsdaten mit dem Vermerk. Die Auswertung zeigt nur diese Zeile und die schon vorhandenen Felder (`progression_unit_updates`, `progression_award_summary`, `casualties`, `loot_items`). Die Einführungskarten bekommen Namen und Porträts vom Ablauf aus `_all_team_units` und speichern nichts. Der HUD blendet nur aus; Befehle und Feuerregeln besitzt weiterhin der Controller. Das entfernte Zeitlimit des Polisa-Besuchs ist eine Datenänderung im Szenario und im Missionskatalog des Adapters. Sie folgt dem Vorbild W3 (freie Besuche ohne Limit).

## Was die Auswertung zeigt (E1) und was fehlt
| Inhalt | Stand | Quelle |
|---|---|---|
| Dauer | gezeigt | `duration_seconds` |
| Erfahrung je Operator | gezeigt, nur bei bestätigter Vergabe („+30 Erfahrung · 2 Fähigkeiten verbessert“) | `progression_unit_updates`, `progression_award_summary` |
| Was passiert ist | knapp: Ergebnis, Ziel gesichert/nicht gesichert, Gefechtskennzahlen (Schüsse, Treffer …), Personenmeldungen | vorhandene Felder |
| Belohnung Credits/Bauplan | gezeigt: „Belohnung nach dem Hochladen in der Verwaltung von Polisa: 150 Credits · Bauplan Leichte Rüstung“ bzw. „Belohnung erhalten: …“ | neu `job_reward` |
| Beute | gezeigt (vorhanden) | `loot_items` |
| Tote, Verletzte | gezeigt (vorhanden) | `casualties`, `team_states` |

**Offen (E1):** Einen erzählten Verlauf („erst X, dann Y“) gibt die Runtime nicht her; dafür gibt es nur Kennzahlen und Schrittmerker. Die Zeile „Was passiert ist“ bleibt deshalb knapp. Die Belohnung von Nebenaufträgen zeigt weiter die bestehende Nebenauftragsmeldung.

## Relevante Contracts / Dokumente
`AGENTS.md`, `docs/CODEX_RULES.md`, `docs/dev/ui_native_design_contract.md`, `docs/dev/campaign_introduction_contract.md`, `docs/dev/campaign_save_feedback_contract.md`, `docs/dev/world_pause_contract.md`, `STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`.

## Akzeptanzkriterien
- Echter Kampagnenweg bis zur Landung im Aschental, Ergebnis über den Kampftreiber: Danach ist die Auswertung sichtbar, ihr Knopf heißt „Weiter zur Sternkarte“ und führt zur Sternkarte.
- Ein Mission-1-Ergebnis zeigt Dauer, Erfahrung je Person und die Belohnung; ohne Angabe erscheint keine erfundene Belohnung.
- Eine neue Kampagne zeigt vier Einführungskarten mit Namen und Porträts aus dem Kader; „Überspringen“ und „Los geht's“ schließen sie.
- Auftragsdetails nennen Einsatzzeit und Munition; der Polisa-Besuch hat kein Zeitlimit.
- Stationsbesuch: „Stationsbesuch“ statt „Einsatzziel sichern“, ohne Feuerregel und Kampfbefehle; Kampfeinsätze unverändert.
- Die Abflugzeile steht oben, andere Speicherzeilen unten.

## Betroffene Dateien
- `scripts/meta/meta_layer_flow.gd` (Auswertung im Orbitfall, Weiter zur Sternkarte, Einführung anstoßen, Abflugzeile oben)
- `scripts/meta/debrief_screen.gd` (Weiter-Ziel, Belohnungszeile, Erfahrung je Person)
- `scripts/meta/singleplayer_runtime_adapter.gd` (`job_reward`, Polisa ohne Zeitlimit im Katalog)
- `scripts/ui/campaign_intro_cards.gd` (neu)
- `scripts/ui/mission_a5_hud_layout.gd`, `scripts/ui/mission_shell_hud.gd`, `scripts/ui/shell/ui_shell_header.gd`
- `scripts/ui/campaign_save_toast.gd`, `scripts/meta/singleplayer_job_board_presenter.gd`
- `data/mission_scenarios/polisa_visit.json`
- Prüfer: `scripts/tests/usability_e1_campaign_debrief_verifier.gd`, `usability_e12_screens_probe.gd`, `usability_e346_verifier.gd`

## Lokale Prüfung
Die Ergebnisse stehen im Abschnitt „Prüfstand“ am Ende.

## Risiken / offene Punkte
- **E1:** Die Auswertung erscheint, sobald der Einsatz aufgelöst ist. Ob sie die Abhebeanimation am Einsatzort verdeckt, ist im Spielfenster noch nicht gesehen.
- **E2:** Headless-Prüfläufe sehen die Einführung nur mit dem Meta `campaign_intro_force`. Sichtbare Prüfläufe, die eine neue Kampagne starten und klicken, sehen sie zuerst; Esc überspringt sie. Die Einführung kommt nur bei „Neue Kampagne“, nicht beim Fortsetzen.
- **E3:** Die Erklärung steht in den Auftragsdetails vor der Annahme, nicht als Meldung nach der Annahme. Die Rückmeldung „Auftrag angenommen“ liegt im Kampagnenstand und bleibt unverändert. Die kleine Zeitanzeige in der Basisleiste (`MissionTimerLabel`, ohne Wort „Einsatzzeit“) bleibt unverändert.
- **E4:** Ausgeblendet ist nur die Darstellung. Die Tasten 2/3/4 geben auf der Station weiter Befehle (Controller-Datei gehört einer anderen Sitzung). Die Protokollzeile „Kontaktdruck“ (C4) gehört Paket C.
- **E6, offen:** „Früher“ im Sinne von *vor* dem Abheben braucht das Flugdeck: eine Bereitschaftszeile „Munition: n Fächer leer“ in `ship_detail_panel.gd` / `homebase_operations_presenter.gd`. Beide Dateien gehören anderen Sitzungen. Vorschlag an die dirigierende Sitzung: Die Zeile liest `departure_ammo_notice(craft_id)` des Adapters (vorhanden, verändert nichts) und erscheint gelb, nicht sperrend.
- Vorbestehend, nicht von diesem Paket: `SCRIPT ERROR` in `scripts/terrain/place_reference_dressing.gd:88` (instantiate auf null) und fehlende Texturen `art/figuren_soldat_20261128/soldat_suit_01_*` in Kampagnenläufen.

## E5: Ideenliste Übergänge (nicht gebaut)
Bildsprache nach `STILGUIDE.md`: gemalte Frontier, Knochenweiß `#DBCAAA`, Petrol `#365C62`, Graphit `#293539`, Signalocker `#E9A43C` sparsam, Auswahlcyan `#55DBDC` nur für dünne Linien. Jeder Übergang ist höchstens 1,5–2,5 s lang, lässt sich mit Klick oder Esc überspringen und entfällt bei „reduzierte Bewegung“ (`UiMotion`). Die Wahrheit bleibt beim Reisezustand; der Übergang zeigt nur.

| Übergang | Idee | Material | Aufwand |
|---|---|---|---|
| Abheben an der Basis → Sternkarte | Das vorhandene 3D-Abheben (D2) läuft weiter, die Kamera folgt dem Schiff kurz nach oben, Überblendung auf die Sternkarte (Petrol-Verlauf). | Vorhanden: 3D-Basis, Entermesser-Modell (`cutlass`), `_show_star_map_after_liftoff` | klein |
| Quantensprung | Ein kurzer Streifentunnel über der Sternkarte: dünne Cyanlinien, die zum Ziel ziehen, Ankunftsblitz in Knochenweiß. | Shader oder Tween in Godot, kein neues Bild | klein bis mittel |
| Anflug und Landung am Einsatzort | Statt schwarzem Ladebild ein gemaltes Standbild je Ort mit Schiffssilhouette im Sinkflug und sichtbarem Fortschritt (verbindet sich mit D6). | 2D: [Absturzregion mit Lager und Landepad](../art/frontier_20261202/karte.png) als Vorbild für Aschental; je Ort ein Bild | mittel (Bilder) |
| Abheben am Einsatzort → Orbit | Die Auswertung blendet erst nach der Abhebeanimation auf; davor ein kurzer Steigflug mit Staubwolke. | Vorhanden: Abhebeanimation im Einsatz | klein |
| Rückkehr und Landung an der Mondbasis | Rückwärts zum Abheben: Das Schiff sinkt auf das Pad, Landestützen, kurzes Arbeitslicht an der Schleuse. | Vorhanden: 3D-Basis und Pad | klein bis mittel |
| Andocken an Polisa | Ein gemaltes Hangar-Standbild mit Schiff an der Klammer, danach die Stationskarte. | 2D-Vorbild [Polisar-Hangar](../art/frontier_20261202/dock-alt.png) (Hinweise aus dem Stilguide: weniger Facetten, Arbeitslicht an Schleuse und Steg) | mittel |

**Tripo-Kandidaten (nur Vorschlag, keine Aufträge gestartet, kosten Credits):**
1. Polisa-Station von außen für den Anflug: große Knochenweiß-Ringe, Petrol-Dockflächen, Graphit-Fugen, Arbeitslicht an den Schleusen. Ausgangsbild zuerst als neutrale Einzelansicht. Danach Tripo-Text aus dem Stilguide („Retexture the existing [asset] …“).
2. Landeplattform mit Andockklammern für Basis und Polisa als Requisit für Lande- und Andockübergang.
3. Quantentriebwerks-Gondel des Entermessers als Nahdetail für den Sprungbeginn. Laut Stilguide brauchen zylindrische Gondeln eine runde Außenkontur.

Reihenfolge: zuerst die kleinen Übergänge mit vorhandenem Material (Abheben, Sprung, Landung), dann die Standbilder, Tripo erst nach Sichtung der 2D-Vorlagen durch den Nutzer.

## Prüfstand
Neue Prüfer, jeweils erst rot, dann grün:
- `usability_e1_campaign_debrief_verifier` (echter Kampagnenweg): rot 38/4 (Ansicht `star_map`), grün 42/0.
- `usability_e12_screens_probe`: headless 13/0, mit Bildern 16/0 je Auflösung. Vor der Anbindung fehlten Einführung, Belohnungszeile und Erfahrungszeile.
- `usability_e346_verifier`: rot (Parse-Fehler, Funktionen fehlten), grün 16/0.

Nachbarn: `ui_native_r3_debrief_verifier` 336/8. Die 8 roten Prüfungen „ReturnToFOBButton remains reachable“ sind vorbestehend (auf HEAD gleich 336/8). `mission_success_d3_verifier` 61/0, `ammo_meta_flow_verifier` 51/0, `mission_hud_o10_verifier` 298/0, `playtest_20261110_mission_readout_verifier` bestanden, `ui_shell_verifier` 242/0, `smart_mobile_job_cards_verifier` 61/0. `campaign_casualty_departure_verifier` B 56/0, L 44/0. `campaign_save_first_part_verifier` 245/3; die 3 Fehler (P Aussteigen, H W1 Wortlaut des Sperrgrunds) sind vorbestehend (auf HEAD gleich 245/3). `review_completion_job_briefing_verifier` verweigert ohne Projektkopie (Schutz, nicht gelaufen). Die Speicherprüfer liefen mit einem Wegwerfprofil `%TEMP%/sb_*`.

Bildbelege (ohne `--headless`, Vulkan): [Ordner](../qa/usability_m1_paket_e_20261205/) mit `e1_auswertung` und `e2_karte1` bis `e2_karte4`, je 1920×1080 und 1280×720. Die Auswertung ist mit einem Mission-1-Ergebnis aus Prüfdaten aufgenommen, nicht aus einem echten Spieldurchlauf. Der echte Weg ist strukturell durch `usability_e1_campaign_debrief_verifier` belegt. E3, E4 und E6 sind nur strukturell geprüft; im Spielfenster wurden sie nicht gesehen.
