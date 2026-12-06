# Weltraum P2: Raumbegegnung aus Daten und Piratenlackierung

Stand 06.12.2026, Grundlage main `b4a917bb3` (P1 Trümmergürtel). Entwurf: [Weltraum-Einsätze](../dev/weltraum_einsaetze_entwurf.md), Abschnitte 1.2, 4 und 7.

## Ziel / Problem

Die einzige Raumbegegnung (Mission 5 `buccaneer_rescue`) kennt genau drei feste Rollen: Spieler, `hostile_cutlass`, `neutral_buccaneer`.
Gegner und Werte stehen im Code von `campaign_space_encounter.gd` und `simulation_root.gd`. Die Gegner fliegen nicht, ihr Feuer
prüft nur den Planetenbogen und keine Brocken. Für die Wrackstation-Aufträge (P5/P6) und die Reisepiraten (P3) braucht die Begegnung
eine Gegnerliste je Stufe aus Daten, mehrere Feindkontakte im Verband und eine Gegner-KI, die im Trümmergürtel nicht an Brocken stirbt.
Feindliche Sturmvögel und Pallasche sollen als Piraten erkennbar sein.

## Ursache

Die erste Begegnung war bewusst klein gebaut (Notruf mit einem Gegner). Rollen und IDs wurden fest verdrahtet, ein Datenweg fehlte.

## Umfang

1. **Stufendaten** `data/space/space_tiers.json` mit `stufe`, `flieger` [{typ, anzahl}], optional `neutral` [{typ, anzahl}],
   `besatzung`, `empfohlen`, `reward` (Form aus `side_jobs.json`) und `steps`. Stufen: `leicht`, `mittel`, `schwer` (Entwurf Abschnitt 4)
   und `notruf` (Mission 5). Prüfung beim Laden in `scripts/mission/space_tier_catalog.gd`; ungültige Stufen werden abgelehnt.
2. **Begegnungs-Owner** `campaign_space_encounter.gd`: Kontaktliste statt drei Rollen. Start mit Stufe (Standard `notruf`).
   Alte Schlüssel `cutlass_hull`, `buccaneer_hull`, `player_hull`, `enemy`, `neutral` bleiben als abgeleitete Werte im Snapshot.
3. **SimulationRoot**: `admit_campaign_space_contacts`, `bind_campaign_space_combat`, `request_campaign_space_engage`,
   `advance_campaign_space_fire`, `_advance_campaign_hostile_fire`, `commit_campaign_space_return` lesen die Kontaktliste.
   Feindliche Flieger bilden einen Verband (Wing) des Akteurs `pirates`; Befehle laufen als `order_issue` über
   `space_combat_command_contract.gd` (`attack_target` bei Sicht, `move` zur letzten bekannten Lage sonst).
4. **Gegner-KI**: Kursplanung auf der Brockenkarte aus P1 (begrenzte Hex-Suche um Brocken), Ziel in Waffenreichweite mit Nase zum
   Spieler. Streufeld wird nur gemieden, wenn der Verband nicht verfolgt. Feindfeuer und Zielerfassung beachten Brocken als Deckung.
5. **Testbegegnung** im Trümmergürtel für `leicht`/`mittel`/`schwer` über einen Prüf- und Bildlauf (nur Raumteil), kein neuer Auftrag.
6. **Piratenlackierung**: `scripts/mission/ship_livery_catalog.gd` und Shader `pirate_livery.gdshader`. Material-Override aus
   `faction_id: "pirates"` für Sturmvogel und Pallasch: Graphit, Rostrot, übermalte Kennung, Warnstreifen am Bug. Kein zweites Modell.
   Dieselbe Markenfarbe in Orbitkarte und Sternkarte. Eigene Schiffe unverändert.
7. **Begegnungsfenster** `campaign_space_encounter_presenter.gd`: Liste mit Name, Lage und Rumpf je Kontakt, nur Leseschicht.

## Nicht-Ziele

- Keine Aufträge W1–W3, keine Besatzung/Innenkampf (P5), keine Reisepiraten (P3), keine Wrackstation (P4).
- Keine Änderung an `field_landing_contract.gd`, `polisa_station_craft_runtime.gd`, `mission_a5_hud_layout.gd`,
  `productive_ground_maps.gd`, `maps/`, Wrackstation-Art, `singleplayer_space_travel_state.gd`.
- Keine Balance-Abnahme der Stufenzahlen (Startannahmen aus dem Entwurf).
- Keine Tripo-Modelle; die Lackierung ist reines Material.

## Zustandsbesitz

- Kontaktliste, Stufe und Phase: `campaign_space_encounter` (am `SimulationRoot` gebunden). Unverändert der Owner, nur Form neu.
- Stufendaten: Datei + statischer Katalog (nur lesen, normalisieren, prüfen). Keine Laufzeitwahrheit.
- Verband der Piraten: `space_wing_state` am `SimulationRoot`, Akteur `pirates`. Neu ist nur eine owner-interne Anlage eines
  KI-Verbands (`ensure_ai_wing`/`retire_ai_wing`), Befehle weiter über den Vertrag.
- Kurs der Piraten: Flugsteuerung in `space_combat_state` mit Flag `encounter_hostile_move`; Plan und Takt im `SimulationRoot`.
- Rumpf, Schild, Treffer: unverändert `space_combat_state`.
- Lackierung und Markenfarbe: reine Darstellung aus `faction_id` der Metadaten; UI speichert nichts.
- Belohnung von Mission 5: bleibt bei `jobs.json` und dem Auftragsweg. Die Stufe `notruf` spiegelt sie nur (Prüfer vergleicht).

## Relevante Dokumente

- `docs/dev/weltraum_einsaetze_entwurf.md`, `docs/dev/orbit_quantum_travel_contract.md`, `docs/dev/campaign_introduction_contract.md` (Mission 5)
- `docs/tasks/WELTRAUM_P1_ASTEROIDENFELD_2026_12_06.md`, `STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`

## Akzeptanzkriterien

- Stufendaten laden und prüfen; kaputte Einträge (Typ unbekannt, Anzahl 0, mehr als 6 Flieger je Verband) werden abgelehnt.
- Begegnung mit `leicht`/`mittel`/`schwer` erzeugt 1/3/6 feindliche Kontakte aus den Daten, alle in einem Piratenverband.
- `buccaneer_rescue`: gleiche Kontakt-IDs, Startzellen, Schritte, Ergebnis und Belohnung wie vor dem Umbau.
- Gegner fliegen im Trümmergürtel um Brocken herum, ohne aufzuprallen; ohne Verfolgung meiden sie das Streufeld.
- Ein Spieler hinter einem Brocken wird nicht beschossen.
- Piraten-Sturmvogel und -Pallasch tragen die Lackierung; eigene Schiffe nicht. Markenfarbe gleich in Orbit- und Sternkarte.
- Begegnungsfenster listet jeden Kontakt mit Rumpf.

## Betroffene Dateien

- neu: `data/space/space_tiers.json`, `scripts/mission/space_tier_catalog.gd`, `scripts/mission/ship_livery_catalog.gd`,
  `shaders/pirate_livery.gdshader`, `scripts/tests/weltraum_p2_raumkampf_daten_verifier.gd`, Bildprobe `scripts/tests/weltraum_p2_lackierung_bild_probe.gd`
- geändert: `scripts/core/campaign_space_encounter.gd`, `scripts/core/simulation_root.gd`, `scripts/core/space_wing_state.gd`,
  `scripts/meta/campaign_space_encounter_presenter.gd`, `scripts/ui/orbit_area_canvas.gd`, `scripts/ui/orbit_ship_sprites.gd`,
  `scripts/ui/star_map_canvas.gd`, `docs/IMPLEMENTATION_STATUS.md`
- neu (KI): `scripts/tactical/space_encounter_ai_resolver.gd`

## Lokale Prüfung

- `weltraum_p2_raumkampf_daten_verifier` zuerst rot, dann grün.
- Nachbarn: `campaign_space_encounter_verifier`, `campaign_space_owner_bridge_verifier`, `astra_encounter_return_fixes_20261113`,
  `entermesser_anzeigename_verifier`, `space_radar_owner_verifier`, `space_targeting_weapon_verifier`, `space_wing_checkpoint_verifier`,
  `weltraum_p1_asteroidenfeld_verifier`, Mission-5-Prüfer.
- Bilder ohne `--headless` 1280×720 und 1920×1080: Begegnungsfenster und Orbitkarte vorher/nachher.

## Risiken / offene Punkte

- `simulation_root.gd` ist groß; Änderungen bleiben in den Begegnungsfunktionen und einem neuen KI-Abschnitt.
- Die Kursplanung ist eine begrenzte Suche je Pirat alle 0,5 s; bei sechs Piraten im dichten Feld ist das zu messen.
- Sternkarte zeigt heute keine fremden Schiffe; die Farbe liegt zentral bereit und wird mit P3 sichtbar, falls es keinen Zeichenweg gibt.

## Ergebnis (2026-12-06)

- `weltraum_p2_raumkampf_daten_verifier` vorher rot (4/4, Abbruch: `start_encounter` ohne Stufe), nachher 80/0.
- Nachbarn wie im Ausgangsstand, Zahlen in `docs/IMPLEMENTATION_STATUS.md`.
- Gefundene und behobene Stolperstellen:
  - Die lokale Bewegungsfreigabe in `commit_space_fleet_motion` kannte das Flag `encounter_hostile_move` nicht.
  - `collect_contacts` liefert eine Kennungsliste, kein Dictionary.
  - Lackmaterialien, die nur am Knoten hingen, wurden im Dummy-Renderer vor der Render-Instanz frei. Sie liegen jetzt in einem geteilten Zwischenspeicher.
- Feindfeuer prüft zuerst die Waffenbereitschaft und die Radarreichweite. Erst dann berechnet es Sicht und Deckung. Das senkt die Kosten bei 6 Piraten von 1,1 auf 0,1 ms je Takt, ohne die Ergebnisse von Mission 5 zu ändern.

