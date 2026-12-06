# Weltraum P1: Asteroidenfeld mit Kollision (06.12.2026)

Grundlage: [Entwurf Weltraum-Einsätze](../dev/weltraum_einsaetze_entwurf.md), Abschnitte 1, 2 und 7 (Paket P1), vom Nutzer abgenommen.

## Ziel / Problem

Es gibt kein Asteroidenfeld, weder auf der Sternkarte noch im lokalen Orbit. Der Nutzer wünscht Asteroiden mit echter Kollision
(„dagegen fliegen und verkacken“) und ein Streufeld. P1 liefert einen frei anfliegbaren Ort „Trümmergürtel“ mit gesätem Feld,
Kollision, Streufeldschaden, Radardeckung, Kursvorschau und Darstellung auf der Orbitkarte. Aufträge, Gegner und Station folgen in P2–P6.

## Sinnhaftigkeit / Ursache

Alle späteren Weltraum-Einsätze (Wrackstation W1–W3, Piraten auf der Reise) spielen im oder am Feld. Das Feld muss zuerst als Ort,
Hindernis und Deckung funktionieren und messbar günstig gezeichnet werden.

## Umfang

- Felddaten `data/space/asteroid_fields.json` (Samen, Grenzen, Dichte, Gassen, Größenmischung, Streuzonen, Freiraum, Aufprall- und Streuwerte).
- `scripts/mission/asteroid_field_layout.gd`: gesäte Geometrie mit Cache nach Muster `orbit_approach_layout.build_cached`.
  Ergebnis: Zellenkarte Zelle → Brockengröße (`klein`/`mittel`/`gross`), Streufeldzellen, Zierbrocken für die Zeichnung (Zeilen sortiert).
- Neuer Himmelskörper `truemmerguertel` mit Orbit `truemmerguertel_orbit` in `star_system_v4.json` (Liste in `strategic_hex_grid.V4_EXTRA_ORBITS`).
  Freier Besuch: Quantumsprung hin, im lokalen Orbitbereich `orbit_approach:truemmerguertel` fliegen. Kein Bodenort, kein Auftrag.
- Kollision im Flugtakt `SimulationRoot._advance_space_flights`: Zellenprüfung der nächsten Lage, keine Physik-Shapes.
  Aufprall = Rumpfschaden nach Geschwindigkeit über `_commit_ship_impact` (neue Umweltart ohne Schützen), Stillstand, kurze Sperre.
  Volle Fahrt darf zerstören (Datenwert). Streufeld: Schaden je Sekunde oberhalb Schleichfahrt.
- Ziel in einem Brocken wird wie ein Ziel im Planetenbogen abgelehnt; ein Kurs **durch** Brocken ist erlaubt (Entscheidung des Spielers).
- Radar: Brockenzellen im Umkreis des Beobachters als `opaque_cells` in `get_space_radar_contacts` und im Spieler-Schusspfad.
- Kursvorschau in `orbit_area_canvas`: Linie rot und „Kollision!“, wenn sie einen Brocken schneidet (einmal beim Setzen geprüft).
- Darstellung: vorgerenderte, entsättigte Brocken-Sprites aus `Assets/curated/felsen_20261129`, nur sichtbarer Ausschnitt,
  Sichtliste per Dirty-Flag auf Kamera/Zoom, kein Rebuild je Bild. Streufeld als eigene Tönung mit Geröllpunkten.
- Leistungsmessung 0/500/2000 Brocken bei 1280×720 und 1920×1080.

## Nicht-Ziele

- Gegner, Begegnungsdaten, Gegner-KI-Ausweichen (P2), Piraten auf der Reise (P3), Wrackstation (P4), Aufträge (P5/P6).
- 3D-MultiMesh-Brocken im Begegnungsfenster (P2/P4).
- Verlust- und Ersatzweg für ein im Orbit zerstörtes Schiff (Meta-Schleife). P1 setzt nur Rumpf 0, hält das Schiff an und sperrt weitere Kurse.
- Kein Anfassen von `campaign_space_encounter.gd`, den Begegnungsfunktionen in `simulation_root.gd`, Bodenkarten, Landevertrag, Polisa-Laufzeit.

## Zustandsbesitz

- Feldgeometrie: reine Ortsgeometrie aus Daten + Samen, statisch gecacht in `asteroid_field_layout.gd` (wie `orbit_approach_layout`). Kein Spielstand.
- Rumpf: unverändert `space_combat_state` (`_ship_systems`), Buchung nur über `_commit_ship_impact`.
- Aufprallsperre (Stillstand bis Takt X) und Streufeld-Zeitkonto: `SimulationRoot` (autoritative Flugstelle), nicht gespeichert, weil Orbitflug kein Speicherpunkt ist.
- Orbitkarte: Leseschicht. Sie liest die statische Feldgeometrie (wie heute `body_cells`) und die Projektion; Kurswarnung ist reine Anzeige.
- Kein Zustand wird aus einem Controller herausgelöst; der Zustandsbesitz der bestehenden Owner bleibt unverändert.

## Relevante Contracts / Dokumente

- `docs/dev/weltraum_einsaetze_entwurf.md`
- `docs/dev/orbit_quantum_travel_contract.md`
- `docs/dev/performance_warning_gate.md`, Skill `godot-performance-workflows`
- `STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md` (Brocken-Sprites)

## Akzeptanzkriterien

1. Gleicher Samen → gleiches Feld (Zellenkarte, Zierbrocken); anderer Samen → anderes Feld.
2. Feld hält Gassen, Freiraum um den Stationsanker, Eintrittsband und Planetenbogen frei.
3. Schiff, das langsam in einen Brocken fliegt, verliert wenig Rumpf, steht danach still und kann kurz keinen Kurs setzen.
4. Schiff mit voller Fahrt verliert den ganzen Rumpf (Datenwert `full_speed_destroys`), weitere Kurse werden abgelehnt.
5. Im Streufeld oberhalb Schleichfahrt sinkt der Rumpf je Sekunde, bei Schleichfahrt nicht.
6. Ein Gegner hinter einem Brocken ist kein Radarkontakt; ohne Brocken in der Linie schon.
7. Kursvorschau meldet Kollision genau dann, wenn die Linie einen Brocken schneidet.
8. `buccaneer_rescue`-Begegnung unverändert (Nachbarprüfer grün wie vorher).
9. Trümmergürtel ist in `star_system_v4.json` ein gültiger Orbit, anfliegbar.
10. Orbitkarte zeichnet bei 2000 Brocken nur den sichtbaren Ausschnitt; Messwerte stehen unten.

## Betroffene Dateien

- neu: `data/space/asteroid_fields.json`, `scripts/mission/asteroid_field_layout.gd`, `scripts/tests/weltraum_p1_asteroidenfeld_verifier.gd`,
  `art/orbit_asteroids/*.png` (vorgerenderte Brocken), Render- und Messskripte unter `scripts/tests/`
- geändert: `scripts/core/simulation_root.gd` (Flugtakt, Bewegungsziel, Radar, Spieler-Schusspfad), `scripts/core/space_combat_state.gd`
  (Umwelt-Aufprall in `_commit_ship_impact`), `scripts/core/strategic_hex_grid.gd` (Orbitliste V4), `data/singleplayer/star_system_v4.json`,
  `scripts/ui/orbit_area_canvas.gd`, `docs/IMPLEMENTATION_STATUS.md`
- Sternkarte: `docs/design/blankenstein_product_geometry_input_2026_12_02.json` (neue Liste `asteroid_fields`, Feld auf Hex [165,40]),
  `scripts/mission/blankenstein_system_v4_catalog.gd` (Körper `asteroid_field` aus der Liste), `scripts/tests/review_v4_star_map_verifier.gd`
  (zehn statt neun Orbits)
- Rumpfmeldung unter dem Schiffsschild in `orbit_area_canvas.gd` („Aufprall! Rumpf −N“, „Streufeld …“, „Schiff zerstört“)

## Lokale Prüfung

- `weltraum_p1_asteroidenfeld_verifier` zuerst rot, dann grün.
- Nachbarn: `space_radar_owner_verifier`, `orbit_map_view_verifier`, `orbit_om_map_verifier`, `star_map_o9_verifier`,
  `rk_karten_darstellung_20261128_verifier`, Begegnungsprüfer `campaign_space_owner_bridge_verifier`, `astra_encounter_return_fixes_20261113`,
  Sternsystem-V4-Prüfer. Vorbestehend rot von neu trennen.
- Bilder ohne `--headless` 1280×720 und 1920×1080, Leistungsmessung 0/500/2000.

## Risiken / offene Punkte

- Neuer Orbit ändert den Fingerabdruck des V4-Systems: alte V4-Spielstände verfallen (gewollt, siehe Nutzerregel „alte Spielstände verwerfen“).
- Restfrage 3 aus dem Entwurf (Totalverlust bei voller Fahrt) ist offen; Startwert „zerstört“ steht als Datenwert und ist leicht änderbar.
- Ein im Orbit zerstörtes Schiff hat noch keinen Verlust-/Ersatzweg (eigener Task).
- Gegner-Schüsse der Notrufbegegnung lesen weiter nur den Planetenbogen (Begegnungsfunktion, P2).

## Ergebnis

- `weltraum_p1_asteroidenfeld_verifier` vorher 3/7 plus Skriptfehler, nachher 51/0.
- Nachbarn grün und gleich wie vorher: `review_v4_star_map` 77/0, `review_blankenstein_v4_catalog` 35/0, `orbit_map_view` 13/0,
  `orbit_om_map` 80/0, `star_map_o9` 223/0, `rk_karten_darstellung` 23/0, `root_local_orbit_receipts` 86/0, `flight_environment` 39/0,
  `karte_orbit_drill` 38/0, `campaign_orbit_roundtrip_real` 43/0, `air_hostile_aircraft` 195/0, `review_planet_orbit_hex` 14/0,
  `mp_orbit_layout_cache` 6/0, `review_r15` 8/0, `space_radar_owner`, `campaign_space_owner_bridge`, `campaign_space_encounter`,
  `astra_encounter_return_fixes`, `orbit_auto_transit_owner`, `orbit_surface_locations`.
- Nachbesserung Abnahme: Die Überschrift der Orbitkarte zeigte ohne Ortsdaten die rohe Kennung („truemmerguertel Orbit“). `get_orbit_caption()` nimmt jetzt den Anzeigenamen des Aufrufers, sonst den Feldnamen. Die Bildprobe übergibt den Namen wie die Sternkarte. Verifier mit alter Karte 42/1 und Abbruch, danach 53/0.
- Vorbestehend rot (gleich im Ausgangsstand): `orbit_quantum_flow` 25/5, `orbit_quantum_entry` 6/8.
- Leistung (Vulkan, Forward+, vsync aus, 150 Bilder):
  - Kamera steht: Bildzeit p50 rund 2 ms, unabhängig von 0, 500 oder 2000 Brocken.
  - Kamera pendelt (statische Ebene jedes Bild neu): schon ohne Brocken p50 44–62 ms. Diese Kosten liegen im bestehenden Neuzeichnen der Orbitkarte, nicht bei den Brocken.
  - 2000 Brocken kosten dabei etwa 2–8 ms mehr, bei GPU p50 bis 4,5 ms in der Gesamtansicht und unter 1,7 ms beim Zoom ×4 (783 sichtbar).
- Bilder vorher/nachher 1280×720 und 1920×1080 liegen im Notizordner der Sitzung (`weltraum_p1/`).
