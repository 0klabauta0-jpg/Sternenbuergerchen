# Entwurf: Weltraum-Einsätze mit Asteroidenfeld und Wrackstation

Stand 06.12.2026, Grundlage main `0257b87d6`. **Nur Entwurf, kein Code.** Umsetzung erst nach Abnahme durch den Nutzer.

Wunsch des Nutzers (gekürzt): „2, 3 Sachen im Weltraum, so mit Kämpfen“, Asteroidenfelder, eine kleinere, kaputte Station
„so ähnlich wie Polisar, nur eben große Map“, drinnen Leute bekämpfen und looten, gegnerische Buccaneer in drei Stufen.

Namen im Spiel: Buccaneer heißt **Sturmvogel**, Cutlass heißt **Pallasch** (Umbenennung läuft in einer anderen Sitzung;
die interne Modellkennung `buccaneer`/`cutlass` bleibt). Bildskizze: `side-session-notes/…/weltraum_einsaetze/wrackstation_skizze.jpg`
(Bildmontage aus Polisa-Vergleichsbild und Felsen-Vorschauen, kein Spielbild).

Abgestimmt mit:
- **Lern-Missionen** (`docs/dev/lern_missionen_entwurf.md`, Zweig `task/lern-missionen-entwurf`): Ihre vier Lernaufträge liegen vor Mission 4. W2 hängt hinter `lesson_salvage`, siehe Abschnitt 5.
- **Bunker** (`docs/dev/bunker_entwurf.md`): gemeinsame Stufenform `stufe` / `besatzung` / `reward` / `flieger` bzw. `abwehr`, siehe Abschnitt 4.

---

## 1. Bestand

### 1.1 Spielbar heute

| Baustein | Was es tut | Wo |
|---|---|---|
| Raumbegegnung „Notruf im Planetenorbit“ | Einziger Raumkampf im Spiel. Startet nur bei angenommenem Auftrag `buccaneer_rescue` und Ankunft in `distress_orbit`. Ein feindlicher Pallasch und ein neutraler Sturmvogel stehen auf einem Hexring 3–8 vor dem Spielerschiff. | `scripts/core/campaign_space_encounter.gd`, `simulation_root.gd:10836–11117` (`advance_campaign_space_entry`, `admit_campaign_space_contacts`, `request_campaign_space_engage`, `advance_campaign_space_fire`, `commit_campaign_space_return`), Takt aus `singleplayer_runtime_adapter.gd:2004–2014` |
| Datenbasierter Raumschaden | Waffen, Schild und Energie je Schiffsmodell, Treffer über Resolver, Buchung in `space_combat_state`. Repeater S1–S5: Reichweite 8–12 Hex, Schaden 2–8. | `data/space/ship_components.json`, `scripts/mission/space_component_catalog.gd`, `scripts/tactical/space_weapon_resolver.gd` |
| Begegnungsfenster | Panel 460×340 mit kleiner 3D-Ansicht und drei Knöpfen: Angreifen, Bergen, Abbrechen. | `scripts/meta/campaign_space_encounter_presenter.gd`, eingebunden in `meta_layer_flow.gd:342–348` |
| Raumradar | 12 Hex Reichweite, **undurchsichtige Zellen blockieren die Sicht** (heute nur der Planetenbogen). | `simulation_root.gd:1738–1768` (`get_space_radar_contacts`), `scripts/tactical/space_targeting_resolver.gd` |
| Lokale Orbitkarte | 512×256 Hex je Himmelskörper, 1 Hex = 16 m, Schiffe fliegen per Rechtsklick frei, Radarkontakte rot. 2D-Zeichnung, keine 3D-Szene. | `scripts/ui/orbit_area_canvas.gd`, `scripts/mission/orbit_approach_layout.gd`, `scripts/core/space_area_grid.gd` |
| Polisa im Raum | Eigener Orbitbereich mit Stationsblock und Andocktor. | `scripts/core/space_area_grid.gd:14–30`, `scripts/mission/polisa_station_dock_layout.gd` |
| Polisa als Ortskarte | `maps/polisa_station.json`, `hex_axial_v1` 512×256, aber nur 6228 Felder belegt (3415 begehbar). Aus Layout-JSON erzeugt (`tools/build_polisa_station.py` → `art/polisar_r09_20261114/build_candidate.py`). Landung auf Decks, Aussteigen, Verwaltung, Klinik, Läden. | `scenes/terrain/polisa_station_tripo_clinic_visual.tscn`, `scripts/terrain/polisa_station_visual.gd`, `scripts/mission/polisa_station_craft_runtime.gd`, `scripts/ui/polisa_station_screen.gd` |
| Polisa-Bauteile | Baugruppe aus 172 Knoten wiederholter Tripo-GLBs: Deck, Geländer, Gang, Kreuzung, Achse, Sattel, Ringglied, Tankglied, Pads. | `Assets/curated/polisar_r09_20261114/`, `Assets/curated/polisa_raeume_20261201/`, `Assets/curated/polisa_bausteine_20261201/` |
| Fremdes Shuttle an Polisa | Lebenszyklus eines Besuchershuttles, fest an `location_id == "polisa"`. | `scripts/mission/polisa_shuttle_station_lifecycle.gd:17–70` |
| Friedlicher Stationsbesuch | `polisa_visit` ohne Gegner; Kampfbefehle ausgeblendet über eine **ID-Liste**, nicht über ein Flag. | `data/mission_scenarios/polisa_visit.json`, `scripts/ui/mission_a5_hud_layout.gd:23` (`PEACEFUL_STATION_SCENARIOS`) |
| Besuch mit Gegnern und Beute | Freies Lager Windbruch: 4 Gegnergruppen, Patrouillen, Beutekiste mit Zufallsfund. Vorbild für die Wrackstation. | `data/mission_scenarios/windbruch_free_camp.json`, `data/singleplayer/open_garrisons.json` |
| Beute und Bergung | Interaktionspunkte mit `grants_items` oder `grants_pool`, Buchung in die Schiffsfracht (je Stück ein Beleg, Überschuss bleibt liegen), Abschussprämie. | `mission_scenario_data.gd:513–531`, `singleplayer_runtime_adapter.gd:1467, 1487, 1565, 1674–1690`, Beispiel `wreck_crater_salvage.json` |
| Aufträge | Hauptaufträge `data/singleplayer/jobs.json`, Nebenaufträge `side_jobs.json` mit `prerequisite_job_ids`, `repeatable`, Abklingzeit und `reward {credits, blueprint_id, items, recruits, reputation}`. | |
| MultiMesh und Verschleiß-Shader | MultiMesh in Boden-Batches und Ausstattung (z. B. `polisa_station_dead_space_filler.gd:164–180`). Shader für Staub (`frontier_model_dust.gdshader`) und Gebäudeverschleiß (`frontier_building_wear.gdshader`: Ausbleichen, Wasserspuren, Kantenabrieb). | |
| Felsen-Assets | 3 Brocken (klein/mittel/groß), Brockenfeld, Felsmassiv, Felstürme u. a. Heute nur auf Bodenkarten. Dazu Kenney `meteor*.glb`/`rock*.glb` und `Assets/curated/wrack_20261129/cutless_wrack_01.glb`. | `Assets/curated/felsen_20261129/`, `Assets/kenney_space-kit/` |

### 1.2 `buccaneer_rescue` im Einzelnen (Mission 5)

- Auftrag `jobs.json:71–86`: Ort `distress_orbit`, Vorgänger `outpost_chip_recovery`, Schritte `enemy_cutlass_destroyed` und `rescue_buccaneer`, 300 Credits. Schaltet `wreck_crater_salvage` frei.
- Szenario `data/mission_scenarios/buccaneer_rescue.json` mit Block `space_encounter`, aber `enemy_groups: []`.
- Gegner und Werte sind **fest verdrahtet**: Rollen `player`/`hostile`/`neutral` in `campaign_space_encounter.gd`, Ersatzwerte Rumpf 240/180/150, Kontakte in `simulation_root.gd:11019`. Anzeigenamen dort schon „Pallasch“/„Sturmvogel“.
- Folge: Pilot mit Sturmvogel tritt bei (Team 3→4, zweites Schiff), Pad 2 als Ausbaugrund.

### 1.3 Nur angelegt, geplant oder nicht erreichbar

- **Feindliche Flieger über Bodenkarten** (`configure_enemy_aircraft`, `simulation_root.gd:9670–9950`, Rolle `hostile_aircraft` in `data/combat/air_roles.json`): nur in `ground_mission02_128x128.json`, das nur der Gefecht-Modus lädt, konfiguriert werden sie aber nur in der Kampagne. Praktisch nirgends aktiv.
- **Wing-Befehle** `move/patrol/secure/protect/attack_target/attack_area/withdraw` (`space_combat_command_contract.gd:68`): Vertrag da, genutzt wird nur `attack_target`.
- **`encounter_slots`** in `star_system.json:180` / `star_system_v4.json:466`: laut `orbit_quantum_travel_contract.md:72–75` nur Zukunftsmarken; Raumkämpfe brauchen einen eigenen Vertrag.
- **`asteroid_belt`**: nur reservierte ID in `scripts/core/orbit_location_priority.gd:8`, kein Ort.
- **`cutlass_boarding`**: nur ID in `singleplayer_campaign_state.gd:17`, keine Daten. Entern gibt es nicht; Raumschiffe haben keine Besatzung, nur Rumpf, Schild, Waffen.
- **Editor-Polisa-Bausteine** (`scenes/terrain/editor_polisa/*.tscn`, Katalog `frontier_building_visual_catalog.json:144–257`): begehbar mit Wandmodus, aber von keiner Karte genutzt.
- **Asteroiden**: Es gibt kein Asteroidenfeld, weder im Orbit noch auf der Sternkarte. Einziges Asteroidenbild: Ladebild `bg_asteroid_flight.png`.
- **Gegner in Innenräumen**: keine Daten; alle Gegner starten an Außenmarkern. `spawn_position` auf einer begehbaren Innenzelle ist technisch möglich, aber ungeprüft.
- `Assets/Trip/` (u. a. `cutless_wrack/`, `orbit_hintergrund/`) ist nicht in Git.

### 1.4 Hürden für eine zweite Station

- 81 feste Prüfungen `== "polisa"` in 15 Skripten.
- Landevertrag (`field_landing_contract.gd:21–28`) liest immer die Polisa-Pads (`polisa_station_craft_runtime.gd:3–6`).
- Friedlich-Liste hängt an der ID `polisa_visit`.
- Neue Karte muss in `scripts/mission/productive_ground_maps.gd` eingetragen werden.

---

## 2. Asteroidenfelder

### 2.1 Spielrolle

Ein Asteroidenfeld ist ein **Ort im lokalen Orbitbereich**, kein eigenes Kampfsystem. Es wirkt in drei Weisen, alle über bestehende Owner:

| Rolle | Regel | Owner |
|---|---|---|
| Hindernis | Große Brocken belegen Hexzellen. Schiffe fliegen nicht hindurch; der Wegpunkt endet davor. | Geometrie wie `orbit_approach_layout.body_cells`, Prüfung in `space_area_grid.contains` |
| Deckung | Belegte Zellen kommen in `opaque_cells` des Radars. Ein Schiff hinter einem Brocken ist nicht erfasst und kann nicht beschossen werden. Das funktioniert heute schon für den Planetenbogen. | `get_space_radar_contacts`, `space_targeting_resolver` |
| Navigation | Dichte Felder mit Lücken. Durch eine Gasse kommt man nah an die Station heran, ohne vorher von allen Gegnern gesehen zu werden. Optional „Streufeld“: kleine Brocken, die nicht blockieren, aber Schaden pro Sekunde machen, wenn man mit hoher Geschwindigkeit durchfliegt (erst Paket 4, falls gewünscht). | Datenfeld je Zelle, Schaden über bestehenden `_commit_ship_impact` |

Für den Spieler sichtbar: Das Feld steht auf der Sternkarte als Ortsmarke „Trümmergürtel“ (Arbeitsname). Im lokalen Orbitbereich
zeichnet `orbit_area_canvas` die Brocken; das Radar zeigt Kontakte erst, wenn sie aus der Deckung kommen. Im Begegnungsfenster
erscheinen die nächsten Brocken in der kleinen 3D-Ansicht.

### 2.2 Daten

Ein Feld wird **gesät erzeugt** und gespeichert als Ortsgeometrie, nicht als Spielstand:

```json
"asteroid_fields": {
  "truemmerguertel_a": {
    "area_id": "orbit_approach:truemmerguertel",
    "seed": 4711,
    "bounds_offset": [96, 40, 320, 176],
    "density": 0.18,
    "lanes": [[[100,120],[260,110]]],
    "size_mix": {"klein": 0.6, "mittel": 0.3, "gross": 0.1},
    "station_clearance_hex": 10
  }
}
```

Erzeugung einmal beim Bau der Bereichsgeometrie (wie `orbit_approach_layout.build_cached`), Ergebnis gecacht:
Liste der blockierenden Zellen und Liste der Zierbrocken mit Position, Drehung, Größe. Gleicher Samen → gleiches Feld, auch im Mehrspieler.

### 2.3 Darstellung und Leistung

- **Lokale Orbitkarte (2D):** Brocken als vorgerenderte Sprites aus den Felsen-GLBs (3–5 Varianten, entsättigt, Mondgestein-Ton).
  Zeichnen nur im sichtbaren Ausschnitt, Liste nach Zeilen sortiert und einmal pro Kamerawechsel gefiltert (kein Vollrebuild je Bild).
  Ziel: bei 2000 Brocken im Feld höchstens wenige hundert Zeichenaufrufe pro Bild; Dirty-Flag auf Kamera und Zoom.
- **3D (Begegnungsfenster, Wrackstation-Kulisse):** je Brockenvariante **ein `MultiMeshInstance3D`**, keine Einzelknoten.
  Felsen-GLBs vorher auf ein Mesh mit einem Material reduzieren (Tripo-Modelle haben oft mehrere Flächen; das prüft Paket 1).
  Schatten aus, Sichtweite über `visibility_range_end` je MultiMesh begrenzen.
- **Kollision nur im Nahbereich:** Raumkampf ist datenbasiert auf Hexzellen; es gibt **keine Physik-Kollision** für Brocken.
  Auf der Wrackstationskarte sind Brocken reine Kulisse außerhalb der begehbaren Felder, also ebenfalls ohne Kollision.
  Falls später echte Nähe-Abfragen nötig werden (Streufeld), nur für Zellen im Umkreis von ~12 Hex um jedes Schiff, über ein
  Zellen-Dictionary, nicht über Physik-Shapes.
- **Messung vor Abnahme (Paket 1):** Bildzeit der Orbitkarte mit 0 / 500 / 2000 Brocken bei 1280×720 und 1920×1080, gleiche Kamera,
  Vergleich mit `compare_timings.py` aus `godot-performance-workflows`. Kein Leistungsurteil ohne diese Zahlen.

---

## 3. Wrackstation

### 3.1 Bild

Eine ehemalige Handelsstation desselben Baukastens wie Polisa, kleiner (etwa ein Drittel), aufgegeben und geplündert. Ein Ring
ist gebrochen, ein Deck hängt schräg, Lichter flackern rot und orange, überall Ruß und Rost. Rund um die Station liegt das
Asteroidenfeld. Die Karte ist groß (gleiches 512×256-Raster wie Polisa), die Station belegt nur die Mitte; außen ist All mit Brocken.

Skizze: `wrackstation_skizze.jpg` im Notizordner (rechte Hälfte = Polisa-Bild mit grobem Verfallsfilter, nur Stimmungsbild).

### 3.2 Wie die Station entsteht

**Empfehlung: Umbau aus den Polisa-Bauteilen plus Verfallsüberzug.** Kein neues Modellset.

| Teil | Woher | Wiederverwendung |
|---|---|---|
| Kartenlayout | Neues Layout-JSON im Format von `art/polisar_r09_20261114/layout_*.json`, gebaut mit demselben Werkzeug `build_candidate.py` | Werkzeug 100 %, Layout neu (klein) |
| Decks, Gänge, Kreuzungen, Achsen, Geländer, Pads | Polisa-Tripo-GLBs | 100 %, nur weniger Stück (~50–60 statt 172) |
| Räume innen (Kampf, Beute) | `polisa_raeume_20261201` (Verwaltung, Krankenstation, Gang) und Editor-Bausteine `editor_polisa` (haben schon Wandmodus) | ~80 %; Läden ohne Ware |
| Kaputte Teile | Geländerlücken, fehlende Deckplatten (Felder gesperrt), ein abgebrochenes Ringsegment (gedrehtes Ringglied ohne Anschluss), `cutless_wrack_01.glb` als angedocktes Wrack | Assets vorhanden; Bruchkanten optional als 2–3 neue Tripo-Teile (Paket 3, nur wenn das Bild es braucht) |
| Verfall | **Ein neuer Überzug-Shader** „Wrack“ nach Muster von `frontier_building_wear.gdshader`: Rostflecken (Rauschen + Kantenmaske), Ruß von unten, Risse als Detailtextur, Farbsättigung runter. Material-Override über dieselbe Präfix-Färbung wie `polisa_station_visual.gd:149–171`. | Shadermuster vorhanden, Shader neu |
| Flackerlicht | Wenige `OmniLight3D` (≤ 6) mit getaktetem Flackern über einen gemeinsamen Takt, nicht je Licht `_process` | neu, klein |
| Trümmer | Bestehende Dead-Space-Füllung (`polisa_station_dead_space_filler.gd`, MultiMesh) mit Schrott- statt Technikteilen | Muster 100 % |
| Asteroiden | MultiMesh aus Abschnitt 2.3, außerhalb der begehbaren Felder | |

Grobe Wiederverwendung: **etwa 75–80 %** vorhanden, neu sind Layout, Verfallsshader, Lichtflackern, Szenario und Daten.

### 3.3 Ablauf am Ort

1. **Anflug im Orbitbereich** der Wrackstation (Asteroidenfeld + Station als Block mit Andocktor, wie Polisa in `space_area_grid`).
   Draußen kreisen feindliche Flieger (Stufe). Raumkampf wie heute über `SimulationRoot`; Andocken erst, wenn keine feindlichen Flieger
   mehr im Radarbereich des Tors sind (oder sie fliehen).
2. **Andocken = Landung auf einem Deck** der Wrackstation. Der Landevertrag liest künftig die Pads aus dem Layout des **Ortes**, nicht fest Polisa.
3. **Innen:** Trupp steigt aus, Gegner (Besatzung der Stufe) halten zwei bis drei Räume. Normaler taktischer Einsatz (Bewegen, Nehmen, Verteidigen, Flankieren). Gegner starten an Innenmarkern.
4. **Beute:** 2–4 Interaktionspunkte („Spind aufbrechen“, „Frachtraum durchsuchen“, „Datenkern bergen“) mit `grants_items` bzw. `grants_pool`. Buchung in die Schiffsfracht über den vorhandenen Weg; was nicht passt, bleibt liegen.
5. **Rückkehr zum Schiff**, Abheben, Auswertung. Abschussprämie und Auftragsbelohnung über bestehende Wege.

### 3.4 Was dafür am Bestand geändert werden muss (Umsetzung, nicht jetzt)

- Landevertrag und Craft-Runtime lesen Pads aus dem Ortslayout (`location_id` → Layoutpfad), Polisa bleibt Standard.
- Die Friedlich-Liste in `mission_a5_hud_layout.gd` wird zum Szenariofeld (`peaceful_station: true`), damit eine Station mit Kampf normale Befehle hat.
- Die `== "polisa"`-Prüfungen werden **nicht** alle angefasst; nur die im Lande- und Ladeweg. Shuttle-Lebenszyklus, Verwaltung, Klinik bleiben Polisa-only.
- Raumbegegnung von festen drei Rollen auf eine **Liste aus den Auftragsdaten** umstellen (Abschnitt 4).
- Zustandsbesitz: unverändert. Begegnung gehört `campaign_space_encounter` an `SimulationRoot`, Auftragsstufe dem Auftragsstatus in `singleplayer_campaign_state.gd`, Bodenkampf dem Einsatz-`SimulationRoot`. UI liest nur.

---

## 4. Gegnerstufen (Datenvorschlag)

Gemeinsame Form mit Bunker- und Lern-Missionen-Entwurf: `stufe` als String-ID, Belohnung in der vorhandenen `reward`-Form aus
`side_jobs.json`, damit der bestehende Belohnungsweg bucht. `flieger` (Raum) und `abwehr` (Boden-Flak, Bunker) sind optionale Geschwister.

```json
"space_tiers": {
  "leicht": {
    "stufe": "leicht",
    "flieger": [{"typ": "buccaneer", "anzahl": 1}],
    "besatzung": {"anzahl": 2, "garnison": "pirat_wrack_klein"},
    "empfohlen": {"schiffe": 1, "leute": 2},
    "reward": {"credits": 150, "items": [{"item_id": "salvage", "quantity": 4}], "recruits": 0, "reputation": {"verwaltung": 3}}
  },
  "mittel": {
    "stufe": "mittel",
    "flieger": [{"typ": "buccaneer", "anzahl": 2}, {"typ": "cutlass", "anzahl": 1}],
    "besatzung": {"anzahl": 4, "garnison": "pirat_wrack_mittel"},
    "empfohlen": {"schiffe": 2, "leute": 4},
    "reward": {"credits": 350, "items": [{"item_id": "salvage", "quantity": 8}, {"item_id": "ammo_rocket", "quantity": 2}], "recruits": 0, "reputation": {"verwaltung": 6}}
  },
  "schwer": {
    "stufe": "schwer",
    "flieger": [{"typ": "buccaneer", "anzahl": 6}],
    "besatzung": {"anzahl": 8, "garnison": "pirat_wrack_gross"},
    "empfohlen": {"schiffe": 2, "leute": 4},
    "reward": {"credits": 800, "items": [{"item_id": "salvage", "quantity": 12}, {"item_id": "rocket_launcher", "quantity": 1}], "recruits": 0, "reputation": {"verwaltung": 10, "templer": 3}}
  }
}
```

Kennungen `salvage`, `ammo_rocket`, `rocket_launcher` gibt es schon. Zahlen sind Startannahmen, keine geprüfte Balance.

**Anbindung an Auftrag und Belohnung:**
- Jeder W-Auftrag in `side_jobs.json` trägt `stufe` fest. Nur der wiederholbare W3 lässt die Stufe beim Annehmen wählen; die Wahl wird im Auftragsstatus festgeschrieben (`singleplayer_campaign_state.gd`, Formatänderung, alte Stände verfallen ohnehin).
- `flieger` erzeugt die Raumkontakte der Begegnung (statt fest `hostile_cutlass`). Feindliche Flieger fliegen im Verband (Wing), ein Sturmvogel = ein Kontakt. Sechs Sturmvögel sind sechs Radarkontakte, die einzeln aus der Deckung kommen.
- `besatzung` wählt eine Garnisonsvorlage (`enemy_groups` wie in `windbruch_free_camp.json`) für die Innenkarte.
- `reward` wird nur bei bestätigtem Abschluss gebucht (alle `required_step_ids`), zusätzlich gibt es die Beute vor Ort und Abschussprämien. Belohnung wächst mit der Stufe, damit sich „schwer“ für Ausbau lohnt.
- **Schwer ist für zwei Schiffe gedacht.** Mit nur einem Schiff zeigt die Auftragskarte „Empfohlen: 2 Schiffe, 4 Leute“, sperrt aber nicht.

**Offene Namensfrage:** Der feindliche Pallasch ist dasselbe Modell `cutlass` wie das eigene Dropship (Anzeigename heute „Entermesser“). Vorschlag: feindliche Schiffe bekommen eine Piratenlackierung (Materialvariante), damit man sie im Bild unterscheidet.

---

## 5. Drei Aufträge

Reihenfolge in der Kampagne (abgestimmt mit Lern-Missionen):

```
M1 Satellit → M2 Außenposten → [L1 Handel, L2 Templer] → M3 C-Benit → [L3 Mining, L4 Bergung]
→ M4 befestigter Außenposten → M5 Raumrettung (Sturmvogel + Pad 2) → Wrack am Krater
→ W1 „Funkstille im Trümmergürtel“ (leicht)
→ W2 „Die Station, die keiner mehr will“ (mittel)
→ W3 „Piratennest“ (schwer, wiederholbar)
```

Alle drei sind Nebenaufträge in `side_jobs.json` mit Auftraggeber Verwaltung (Polisa). Sie greifen das Spielziel
**Wachstum + lebende Welt** auf: Jeder Auftrag macht die Basis größer und verändert den Ort sichtbar.

### W1 „Funkstille im Trümmergürtel“ – leicht

- **Ort:** neues Asteroidenfeld „Trümmergürtel“ im Orbitbereich eines Planeten (Ortsmarke auf der Sternkarte). Noch ohne Station.
- **Vorgänger:** `buccaneer_rescue`.
- **Ablauf:** Ein Frachter der Verwaltung meldet sich nicht mehr. Einfliegen ins Feld, Spur aufnehmen (Interaktionspunkt im Orbit: Wrackboje scannen), ein Sturmvogel mit 2 Leuten lauert hinter Brocken. Ihn abschießen oder abdrängen. Rückkehr.
  Die 2 Leute sind hier die **Besatzung des Sturmvogels**: Wird er nur kampfunfähig geschossen statt zerstört, gibt es eine Zusatzbelohnung (Gefangene an die Verwaltung). Kein Entern nötig; Bedingung über Rumpfstand.
- **Lernziel:** Asteroiden als Deckung, Radar, Kampf gegen einen Gegner, ohne Bodenteil.
- **Beute:** Bergungsgut aus dem Frachterwrack (`salvage` ×4), 150 Credits.
- **Lebende Welt:** Danach erscheint die Wrackstation als neue Ortsmarke im Feld („Funkspur führt zu einer verlassenen Station“).

### W2 „Die Station, die keiner mehr will“ – mittel

- **Ort:** Wrackstation im Trümmergürtel.
- **Vorgänger:** `side_space_w1` und `buccaneer_rescue`. Das Bergungswerkzeug steht in der Beschreibung als Empfehlung; `lesson_salvage` ist **kein** Pflichtvorgänger, weil die Lernaufträge freiwillig sind (Hinweis der Lern-Missionen-Sitzung).
- **Ablauf:** 2 Sturmvögel und 1 Pallasch bewachen die Station. Raumkampf im Feld, dann Andocken. Innen halten 4 Piraten den Frachtraum und die alte Verwaltung. Räumen, Datenkern der Station bergen, Frachtraum durchsuchen, zurück zum Schiff.
- **Beute:** `salvage` ×8, Raketen ×2, Zufallsfund aus dem Frachtraum, 350 Credits. Datenkern geht an die Verwaltung.
- **Lebende Welt:** Die Verwaltung schickt danach ein eigenes Bergungsshuttle (Besuchershuttle an der Wrackstation, Lebenszyklus-Muster von Polisa). Die Station wird bei Folgebesuchen langsam heller (ein Deck repariert). Die Piraten verschwinden nicht spurlos: Ihre Funksprüche führen zu W3.

### W3 „Piratennest“ – schwer, wiederholbar

- **Ort:** Wrackstation, die die Piraten zurückerobert haben (gleiche Karte, mehr Gegner, Barrikaden aus Frachtkisten).
- **Vorgänger:** W2.
- **Ablauf:** 6 Sturmvögel in zwei Verbänden, 8 Leute innen in drei Räumen. Empfohlen zwei Schiffe: eines bindet die Jäger im Feld, das andere dockt an. Räumen, Waffenlager sprengen oder bergen (Wahl), zurück.
- **Beute:** `salvage` ×12, Raketenwerfer, Zufallspool, 800 Credits, Ruf Verwaltung und Templer.
- **Wiederholbar** mit Abklingzeit (3 Landungen) und **Stufenwahl beim Annehmen** (leicht/mittel/schwer). Jede Wiederholung würfelt die Innenbesetzung neu aus der Garnisonsvorlage.
- **Lebende Welt:** Nach dem ersten Sieg baut die Verwaltung an der Wrackstation einen kleinen Außenposten (neues Angebot: Bergungsgut verkaufen). Bleibt W3 lange liegen (z. B. 6 Landungen), greifen Piraten Frachter auf der Sternkarte an (nur Meldung, später ein eigener Auftrag).

---

## 6. Aufwand und Pakete

Jedes Paket ist für sich spielbar und abnehmbar. Reihenfolge = Empfehlung.

| Paket | Inhalt | Danach spielbar | Grobe Größe |
|---|---|---|---|
| **P1 Asteroidenfeld im Orbit** | Feld-Daten und gesäte Geometrie, blockierende Zellen in Flug und Radar, Darstellung in `orbit_area_canvas`, Felsen-Sprites, Leistungsmessung 0/500/2000 Brocken. Neue Ortsmarke „Trümmergürtel“ ohne Auftrag (freier Besuch). | Hinfliegen, durchs Feld steuern, Deckung im Radar sehen. | mittel |
| **P2 Raumbegegnung aus Daten + W1** | Begegnung liest `flieger` aus der Stufe statt fester drei Rollen, mehrere Feindkontakte, Verbandsbefehle. `buccaneer_rescue` bleibt unverändert spielbar (Regressionsprüfer). Auftrag W1 mit Stufe leicht. | W1 komplett. | mittel bis groß (Kern-Umbau in `SimulationRoot`) |
| **P3 Wrackstation als Karte** | Layout-JSON mit Polisa-Bauteilen, Karte bauen, Verfallsshader, Flackerlicht, Trümmer, Asteroiden-MultiMesh als Kulisse. Landevertrag liest Ortslayout. Friedlich-Flag statt ID-Liste. Freier Besuch ohne Gegner. | Hinfliegen, andocken, durch die kaputte Station laufen. | groß (meiste Zeit Grafik) |
| **P4 Innenkampf und Beute + W2** | Innenmarker, Garnisonsvorlagen, Beutepunkte, Orbitbereich der Station mit Andocktor und Wachen, Auftrag W2. | W2 komplett. | mittel |
| **P5 W3 und lebende Welt** | Wiederholbarer W3 mit Stufenwahl, Folgen in der Welt (Bergungsshuttle, Außenposten, Piratenmeldungen), optional Streufeld-Schaden. | W3 und Weltveränderungen. | mittel |

Jedes Paket bekommt eine eigene Task-Datei unter `docs/tasks/`, Verifier zuerst rot, dann grün, und Bildbelege 1280×720 und 1920×1080
für P1, P3 und P4. Bei P1 und P3 ist die Leistungsmessung Teil der Abnahme.

## 7. Fragen an den Nutzer

1. Passt „Umbau aus Polisa-Bauteilen + Verfallsüberzug“ statt eines neuen Modellsets?
2. Sollen die Weltraum-Einsätze **nach** Mission 5 kommen (dann hat man zwei Schiffe), wie hier vorgeschlagen?
3. Bei „leicht“: Sind die 2 Leute die Besatzung des einen Sturmvogels (kein Bodenteil, wie in W1), oder sollen sie in einer Station stehen?
4. Feindliche Pallasch: eigene Piratenlackierung, damit sie sich vom eigenen Entermesser/Pallasch unterscheiden?
5. Streufeld mit Schaden beim schnellen Durchflug: gewünscht oder weglassen?
