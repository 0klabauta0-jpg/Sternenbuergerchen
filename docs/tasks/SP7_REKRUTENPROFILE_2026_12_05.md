# SP7: Rekruten aus Nebenaufträgen als eigene Personen

## Ziel / Problem
Jeder Rekrut aus einer Nebenauftrags-Belohnung (bisher nur `side_templer_volunteer`, wiederholbar) war eine Kopie der Truppführerin Anja Voss: Rolle „Fireteam Leader“, alle Fähigkeitswerte, Persönlichkeit (`profi`) und sogar das Portrait. Überschrieben wurden nur Kennung, Name, Trupp und Ausrüstung. Zwei Rekruten erschienen deshalb als gleiche „Fireteam Leader“ mit denselben Werten; Funksprüche und Persönlichkeitseffekte waren für alle gleich, und der Spielstand speicherte diese Kopie.

Ziel (Entscheidung des Nutzers, Option 2): Ein Rekrut ist eine eigene Person mit passender Bodenrolle, eigenen Werten auf Rekrutenniveau, eigener Persönlichkeit und eigenem Portrait. Zwei Rekruten unterscheiden sich erkennbar.

## Ursache
`SingleplayerRuntimeAdapter._admit_side_recruit` baute das Profil mit `campaign_start_configuration.gd` → `_initial_roster()[0].duplicate(true)` und überschrieb danach nur `unit_id`, `display_name`, `fireteam_id` und Ausrüstung. Der Entwurf `docs/dev/side_jobs_n1_design.md` sah dagegen „ein Profil wie beim Polisa-Anwerben“ vor.

## Vorhandene Bausteine (genutzt)
- `skirmish_start_configuration.gd` → `build_points_person(person, seed_id, used_portraits)`: der Profilweg des Polisa-Anwerbens (`polisa_recruit_offers.gd`), des Skirmish-Kaufs und des Polisa-Shuttles. Er erzeugt über den Startkader-Generator (`start_roster_generator.gd`) Name, Rufzeichen, Portrait und eine Persönlichkeit aus einem eigenen Zufallsstrang mit festem Startwert, und setzt Rolle (`role_name`, `role_id`, `roster_role_category`) und Werte nach Erfahrungsstufe (`skirmish_points_catalog.gd`: `junior` 0,40, `trained` 0,55, `veteran` 0,72).
- `singleplayer_supply_state.gd` → `side_recruit_name(job, nummer, index)`: der Name, den die Auswertung schon vor der Heimlandung meldet („X trifft bei der Heimlandung ein“). Er bleibt der Name der Person.
- `campaign_start_configuration.gd` → `campaign_run_id`: die gespeicherte Kampagnenkennung (64 Hex-Zeichen; neue Kampagnen mit frischem Zufall, Altstände mit abgeleiteter Kennung).
- Kein zweiter Personengenerator: `personnel_event_resolver.build_recruit_candidate` gehört zum alten Roster-/Ereignisweg ohne Kampagnenbezug und wird nicht verwendet.

## Umfang
- Neue reine Funktion `polisa_recruit_offers.gd` → `build_campaign_recruit(seed, unit_id, display_name, occupied_portraits, fixed_role = "")`:
  - Schlüssel = `<campaign_run_id>:<unit_id>`; daraus per SHA-256 Rolle (aus `operator`, `medic`, `engineer`), Erfahrungsstufe (`junior` oder `trained` = Rekrutenniveau) und der Startwert des Generators.
  - Profil über `build_points_person` mit dem Namen aus dem Auftrag; das Portrait wird zu diesem Namen und ohne bereits belegte Portraits des Kaders gewählt.
  - Die acht Fähigkeitswerte streuen je Person um den Wert der Stufe (±0,06, auf 0,01 gerundet), ebenfalls aus dem Schlüssel abgeleitet; die Kompatibilitätsfelder `skill_<id>` und `<id>` folgen.
  - Legt der Auftrag Rolle oder Name fest, gelten sie (`fixed_role`, `display_name`). Kein Nebenauftrag legt heute eine Rolle fest; `side_jobs.json` bleibt unverändert.
- `build_points_person` erhält einen optionalen Parameter `display_name`; bisherige Aufrufer bleiben unverändert.
- `_admit_side_recruit` baut das Profil einmal beim Anwerben über `build_campaign_recruit` (Seed: `campaign_run_id`, belegte Portraits: aktueller Kader) und behält die bisherige Ausrüstung (leichte Rüstung, Pistole, keine Zweitwaffe) und den leeren Trupp.

## Zustandsbesitz
Unverändert: Der Kader liegt in der Meta-Szene (`meta_layer_flow._all_team_units`, Aufnahme nur über `register_campaign_recruit`), die Ausrüstung im `PersonnelLoadoutState` am `SimulationRoot`, Inventar und Fach bei `SingleplayerSupplyState`. Das Profil wird beim Anwerben einmal berechnet und als fertige Person in den Kader übernommen; der Spielstand (`roster`) speichert diese Person. Beim Laden wird nichts neu berechnet oder umgeschrieben. Kein UI-Skript berechnet oder hält Rekrutendaten.

## Nicht-Ziele
- Keine Migration: bereits gespeicherte Kopien bleiben, wie sie sind (Projektentscheidung: alte Stände verfallen).
- Keine neue Datenfelder in `side_jobs.json`, keine Änderung an Kennungen, Namen, Meldungen, Deckungsregel des Speicherpunkts (`_side_recruit_backed`) oder an der Ausrüstung der Rekruten.
- Keine Änderung am Polisa-Anwerben, an der Skirmish-Rekrutierung oder an den Testvorlagen.
- Die Story-Rekruten Robin Seidel und Mika Brandt (`campaign_recruit` im Adapter) nutzen dasselbe Kopiermuster; Bewertung siehe „Weitere Fundstellen“.

## Relevante Contracts / Dokumente
- `docs/dev/side_jobs_n1_design.md` (Abschnitt Belohnungen, neu: „Rekrutenprofil (SP7)“)
- `docs/dev/character_roster_generation_contract.md` (Namen-/Portraitzuordnung, reproduzierbarer Seed)
- `docs/reports/CODEREVIEW_2026_12_04.html` (Befund SP7)

## Akzeptanzkriterien
1. Zwei Abschlüsse von `side_templer_volunteer` über den echten Kampagnenweg und die Heimlandung ergeben zwei Rekruten, deren Rolle nicht „Fireteam Leader“ ist und deren Rolle, Fähigkeitswerte und Portrait nicht die der Truppführerin sind.
2. Die beiden Rekruten unterscheiden sich voneinander (Werte, Portrait; bei festem Seed auch Persönlichkeit).
3. Gleicher Seed und gleiche Kennung ergeben dieselbe Person; das Profil im Kader ist genau das Ergebnis von `build_campaign_recruit` zum Zeitpunkt der Aufnahme. Ein anderer Seed ergibt eine andere Person.
4. Speichern und Laden lassen beide Profile unverändert.
5. Jeder Rekrut hat alle Felder der Startperson (Kader- und Einsatzwege), gültige Persönlichkeit, alle acht Fähigkeitswerte als Zahl in 0..1 und einen Ausrüstungseintrag.

## Betroffene Dateien
- `scripts/meta/polisa_recruit_offers.gd`
- `scripts/meta/skirmish_start_configuration.gd`
- `scripts/meta/singleplayer_runtime_adapter.gd`
- `scripts/tests/side_jobs_campaign_flow_verifier.gd` (erweitert)
- `docs/dev/side_jobs_n1_design.md`

## Lokale Prüfung
- `side_jobs_campaign_flow_verifier` (erweitert, vorher rot, nachher grün)
- Nachbarn: `campaign_casualty_roster_verifier`, `base_personnel_runtime_verifier`, `side_jobs_rewards_verifier`, `side_jobs_nachtrag_verifier`, `side_jobs_board_verifier`, `side_jobs_rules_verifier`, `side_job_report_b1_verifier`, Polisa-Angebote und Skirmish-Punkte (gemeinsamer Profilweg), Kampagnenstart.

## Weitere Fundstellen des Kopiermusters
Suche nach `_initial_roster()` und `[0]/[1].duplicate(true)` in `scripts/`:
- `singleplayer_runtime_adapter.gd`, Operation `campaign_recruit` (Story-Rekruten): `_initial_roster()[1 if pilot else 0].duplicate(true)`. Robin Seidel (`campaign_outpost_recruit`) ist eine Kopie der Truppführerin (Rolle „Fireteam Leader“, Werte, Persönlichkeit `profi`, Portrait `char_portrait_004`), Mika Brandt (`campaign_rescue_pilot`) eine Kopie des Startpiloten (Werte inklusive `dropship_piloting` 0,7, Persönlichkeit `spassvogel`, Portrait). **Nicht geändert**, nur berichtet: Es sind feste Story-Personen; ein neues Profil verschiebt Spielwerte, die andere Regeln lesen (Pilotenfähigkeit beim Flug, `campaign_casualty_rules.gd` zählt jeden `operator` mit Führung > 0 als möglichen Truppführer), und rund 20 Prüfer verwenden diese Kennungen. Braucht eine eigene Entscheidung (Rolle und Stufe je Story-Person).
- Testvorlagen, nicht Spielcode, unverändert: `benit_checkpoint_20261202_verifier.gd`, `campaign_craft_loss_fixture.gd`, `campaign_craft_loss_save_verifier.gd`, `campaign_five_missions_chain_test.gd` (lesen `_initial_roster()` als Startkader) und `campaign_craft_loss_crew_verifier.gd` (baut Robin Seidel wie der Adapter nach).
- Kein Fehler: `campaign_start_configuration.gd` (`presets[0]` ist der Aufbau der Startperson selbst) und `skirmish_start_configuration.gd` (`generated.units[0]` ist eine frisch erzeugte Person).

## Ergebnis (05.12.2026, nur headless geprüft)
Beispiel mit festem Seed des Prüfers (`5e7a0c11…d6e7`):
- `side_templer_volunteer_1_1`: Nora Henning, Combat Medic (Sanität), Persönlichkeit `vorsichtig`, Portrait `char_portrait_012`, Werte 0,54–0,61, Führung 0,35.
- `side_templer_volunteer_2_1`: Bruno Keller, Combat Medic (Sanität), Persönlichkeit `profi`, Portrait `char_portrait_025`, Werte 0,53–0,59, Führung 0,36.
- Vorher: beide „Fireteam Leader“, Persönlichkeit `profi`, Portrait `char_portrait_004` (das der Truppführerin), Werte der Truppführerin.

Prüfer (vorher = Code von `origin/main`, nachher = dieser Zweig):
- `side_jobs_campaign_flow_verifier`: auf `main` 13/29 (Vorbedingung veraltet: Hochladen geht seit 01.12. nur in Polisa). Nach Reparatur der Vorbedingung und neuen SP7-Fällen mit altem Adapter 79/11 (alle elf SP7-Fälle rot), nachher 90/0.
- `campaign_casualty_roster_verifier` 330/0 → 330/0 (je vier absichtliche `ERROR:`-Negativproben).
- `base_personnel_runtime_verifier` 75 PASS/0 FAIL → 75/0.
- `side_jobs_rewards_verifier` 99/0 → 99/0, `side_jobs_nachtrag_verifier` 46/0 → 46/0, `campaign_recruit_checkpoint_verifier` 98/0 → 98/0.
- Nur nachher gelaufen, grün: `side_jobs_rules_verifier` 119/0, `side_jobs_board_verifier` 51/0, `campaign_start_integration_test` 38/0, `polisa_recruit_offer_verifier` 1 PASS, `funk_persoenlichkeit_20261128_verifier` 121/0.
- Vorbestehend rot, unverändert: `side_job_report_b1_verifier` 1/4 (dieselbe veraltete Hochlade-Vorbedingung), `campaign_intro_loop_smoke` 35/1 (Landezonenklick der Satellitenkarte).

## Risiken / offene Punkte
- Rekruten mit Rolle Sanität bekommen wie bisher kein Sanitätswerkzeug (Ausrüstung absichtlich unverändert); beim Polisa-Anwerben erhält eine Sanitäterin es. Entscheidung offen.
- Ein Rekrut als Schütze (`operator`) hat Führung um 0,3 und zählt damit in `campaign_casualty_rules.gd` wie bisher die Kopie als möglicher Truppführer; Sanität und Technik zählen nicht mehr.
- Die Persönlichkeit kann zufällig der der Truppführerin gleichen (fünf Typen); der Prüfer belegt die Herkunft über die Reproduzierbarkeit, nicht über Ungleichheit.
- `side_job_report_b1_verifier` braucht dieselbe Reparatur der Vorbedingung wie der Ablaufprüfer (eigener kleiner Auftrag).
- Die Namen aus `SIDE_RECRUIT_NAMES` stehen nicht in den autorisierten Vornamengruppen des Generators; nach dem Roster-Vertrag gelten sie als „unbestimmt“. Das Portrait kann deshalb zu einem Namen gehören, der eine andere Darstellung nahelegt.
- Die Kennung der Kampagne ist bei einer neuen Kampagne zufällig; reproduzierbar ist ein Rekrut je Spielstand, nicht über verschiedene Kampagnen.
- Belegte Portraits fließen ein: Ein Rekrut hängt auch davon ab, welche Portraits der Kader beim Anwerben trägt (gehört zum Spielstand, daher reproduzierbar).
