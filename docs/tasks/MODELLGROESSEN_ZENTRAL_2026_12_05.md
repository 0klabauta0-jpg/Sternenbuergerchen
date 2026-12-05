# Modellgrößen zentral und alte Figuren ersetzen (05.12.2026)

## Ziel / Problem

Nutzerbefund: Modellgrößen werden an vielen Stellen einzeln gesetzt (Importfaktoren, Kataloge, Szenen, Kartendaten,
Code). Nach der Hochskalierung der Kartenvorlagen blieben die Flachplateaus im Hintergrund der Heimatbasis winzig.
In einem Test waren noch alte Figurenmodelle zu sehen. Wunsch: Jedes Modell bekommt seine Weltgröße **einmal**
(bevorzugt in Modell/Import, sonst an genau einer zentralen Stelle), Platzierungen verwenden Größe 1.

Der Umbau aller Größen ist größer als ein Tag. Geliefert werden deshalb Bestandsaufnahme, Vertrag, Plateaus, alte
Figuren und Prüfer. Der übrige Umzug steht unten als Plan.

## Bestandsaufnahme

### Wo Größen gesetzt werden

| Ort | Befund |
|---|---|
| Import (`*.import`) | 1475 Modell-Importdateien, alle `root_scale = 1.0`; keine Größen in `_subresources`. Nichts zu zentralisieren. |
| Zentrale Konstanten | `scripts/terrain/field_asset_scale.gd`: 0,2908 (Altmaß) × 4,00 = 1,1632 WE/m Einsatz, 0,3383 WE/m Heimatbasis. Wird nicht überall benutzt. |
| Figurenkatalog | `data/visual/personnel_tripo_soldiers.json`: `scale` je Rüstung (0,519–0,533 im Altmaß), Code × 4,0 (`terrain_map_3d_view.gd` ~19313) bzw. × upm/0,2908 (`personnel_figure_builder.gd`). |
| Gebäudekataloge | `structure_model_overrides.json` (Homepod 4,5, Lager 0,338, Tank 2,0612, Aufzug 0,2538), `outpost_structure_models.json` (0,2908, 0,2181, 3,872), `frontier_building_visual_catalog.json` (`field_metres`). |
| Schiffe | `frontier_ship_visual_catalog.json` `scale` 0,22 (Altmaß), Feldprojektion × 0,88 im Landungscode. |
| Requisiten | `terrain_3d_asset_mapping.json`: ~230 `scale`-Werte (1, 0,9, 0,2908, 0,25, 3,4 …) × Feld-`object_scale` der Karte (0,25–2,5 geklemmt). |
| Kartendaten | `place_presentation` je Einsatzkarte mit `scale`/`model_scale` je Platzierung (1,1632; 13,6 Homepod; 7,0858 Tank; 0,88; 1,62848). Heimatbasis: `homebase_exploration.assets` (0,55/0,35, danach von `structure_model_overrides` übermalt), `avatar_visual` 0,35, Feld-`object_scale` 1,10–1,89 an 101 Felsfeldern. |
| Szenen | 495 Modellinstanzen in `scenes/` (ohne Tests), 470 davon skaliert, alle in Editorvorschau (`editor_e4`, Altmaß 0,2908) und Polisa-Baukästen (nicht-uniforme Deckanpassung). Außerhalb davon keine. |
| Code | `landscape_kulisse.gd` (Zufall 1,6–3,7, eigene UPM), `frontier_gm01_layout.gd` (13,6, UPM), `frontier_art_geology.gd` (Faktor 3), `frontier_model_dust.gd` (Literale 0,3383/0,2908), `frontier_place_props.gd` (Einpassen auf 0,68 Feld). |

### Alte Figuren

Aktueller Satz: Tripo-Soldaten `art/figuren_soldat_20261128/soldat_{suit,light,medium,heavy}_01.glb` mit
Quaternius-Animationen. Einsatz, Vorschau, Personal der Heimatbasis und die aktuelle Polisa-Klinik nutzen ihn über
`personnel_model_catalog.gd` bzw. `personnel_figure_builder.gd`. Alte Modelle kamen auf drei Wegen ins Bild:

1. **Kommandant der Heimatbasis ohne Personal-Laufzeit** (`explorable_homebase.gd`): lud `avatar_visual` der
   Karte = `citizens_pass02/operator.glb` (Comicfigur). Nachgemessen: 1,84 m, Quelle Kartendaten.
2. **Polisa-Stationsszene ohne Feldlayout** (`polisa_station_visual.gd`, `scenes/terrain/polisa_station_visual.tscn`):
   `preload` des Operators für die Rüstungsvitrine.
3. **Stiller Rückfall auf Kenney** (`personnel_model_catalog.gd`): Scheitert die Prüfung des Tripo-Satzes (etwa in
   einem frischen Worktree ohne Import, wenn eine Animationsbibliothek nicht lädt), wurden alle Einheiten mit
   `push_warning` zu Kenney-Figuren. Wahrscheinlichster Weg für das Testbild mit alten Figuren.

Übrig und dokumentiert: 2D-Notfallkarten `astronautA/B` und Kapsel im Renderer für Einheiten ganz ohne Modelleintrag;
`npc_unit_visual_mapping.json` führt weiter `characterMedium.fbx` als Basiseintrag, den der Katalog ersetzt.

### Warum die Plateaus winzig waren

Die 101 Felsfelder `spacekit_rock_large_a` der Heimatbasis (88 in `campaign_intro_base.json`) werden an
Referenzorten von `frontier_place_props.gd` als Tafelberg aus `frontier_art_geology.gd` gebaut und dann **fest auf
0,68 Feldbreiten eingepasst**. Mit Proportion 1,2 × 1,1 entstand außerdem eine Felsnadel statt eines Plateaus.
Bei 0,3383 WE/m sind 0,68 WE gut 2 m, nachgemessen 2,0 m. Die Karte wurde aus einer 24 × 20-Vorlage axial auf
96 × 98 Felder hochskaliert. Die Felsen behielten „ein Feld“ als Größe und schrumpften im Bild auf Punkte. Der
gespeicherte Feldfaktor `object_scale` (1,10–1,89) wurde auf diesem Weg gar nicht angewandt.

## Umsetzung

- **Vertrag** [`docs/dev/model_scale_contract.md`](../dev/model_scale_contract.md): Einheit, Referenzgrößen, Rangfolge
  (Modell → ein Katalogeintrag), erlaubte Variation, Verbote, Ausnahmeliste.
- **Plateau zentral**: `terrain_3d_asset_mapping.json` → `spacekit_rock_large_a.reference_mesa`
  (18 m Grundfläche, 7 m Höhe, ±20 % je Feld deterministisch). `frontier_place_props.gd` baut daraus die Plateauform
  und rechnet mit dem Meterfaktor des Rahmens (`HOME_UNITS_PER_METER` in der Heimatbasis, sonst `UNITS_PER_METER`).
  `frontier_art_geology.build_tile_rock` nimmt die Proportionen als Parameter (Standard unverändert).
  `mesa_footprint_radius()` liefert dem Kartenbesitzer den Sperrradius.
- **Kommandant**: baut die aktuelle Tripo-Figur (mittlere Rüstung) über den Figurenbaustein; `avatar_visual` nur noch
  als Rückfall mit Warnung.
- **Polisa-Vitrine**: immer Tripo-Figur, Meterfaktor nach Rahmen; `preload` des Operators entfernt.
- **Kein stiller Rückfall**: `personnel_model_catalog.gd` meldet die gescheiterte Tripo-Prüfung als `push_error`.
- Zustandsbesitz unverändert: nur Darstellung. Navigation, Kartendaten, Spielstände und Kollisionen bleiben gleich.

## Offen für die Karten-Sitzung (Kartendaten, nicht hier geändert)

- `spacekit_rock_large_a.object_scale` in `homebase_frontier_exploration.json` und `campaign_intro_base.json` auf 1
  (wird für Plateaus nicht mehr gelesen; Größe steht im Katalog).
- Sperrfelder: Die Feinnavigation `base_interior_navigation.json` ist an allen Felsfeldern begehbar, schon vor diesem
  Task. Mit 18 m großen Plateaus (6–7,3 Felder Durchmesser in der Heimatbasis) die überdeckten Felder sperren
  (Radius `mesa_footprint_radius`) oder die Plateaufelder aus dem begehbaren Bereich legen. Die Plateaus bei (11, −7)
  und (15, −8) liegen in `campaign_intro_base` auf Deckungsformationen und zeigen dort die Formation.
- `avatar_visual` (`operator.glb`) in `homebase_frontier_exploration.json`, `campaign_intro_base.json`,
  `base_interior_navigation.json` ist nur noch Rückfall; beim Umspeichern entfernen oder belassen.
- `homebase_exploration.assets[].scale` (0,55/0,35) wird von `structure_model_overrides.json` übermalt (doppelte Größe).

## Restplan (eigener Folgeauftrag)

1. `place_presentation`-Skalen der Einsatzkarten (1,1632, 13,6, 7,0858, 1,62848) in den Gebäude-/Requisitenkatalog
   ziehen. Karten speichern danach 1, ein Lader liest alte Werte als Altbestand.
2. Kataloge vom Altmaß 0,2908 auf Meter umstellen (Figuren, Schiffe, Außenposten), Faktor 4,0 und die 0,88-Projektion
   an genau eine Stelle.
3. Literale in `frontier_model_dust.gd`, `personnel_model_catalog.gd`, `terrain_map_3d_view.gd`, `landscape_kulisse.gd`
   auf `field_asset_scale.gd` umstellen; Prüfer-Baseline senken.
4. Editorvorschauen `scenes/terrain/editor_e4/*` aus dem Katalog erzeugen statt Faktoren in der Szene.
5. 2D-Notfallkarten/Kapsel durch eine Fehlermarke ersetzen.

### Restplan Teil 1 (05.12.2026, erledigt: Schritte 2, 4, 5-Baustein)

Parallel gehörten `scripts/terrain/terrain_map_3d_view.gd`, `maps/*`, `homebase_screen.gd`, Ladebildschirm,
`mission_tactical_sandbox_controller.gd` und der Gefecht-Bildschirm anderen Sitzungen; sie sind unverändert.
Zustandsbesitz unverändert: nur Darstellungskataloge und ihre Leser, keine Navigation, Karten oder Spielstände.

- **Schritt 2, Kataloge in Metern.** Figuren (`personnel_tripo_soldiers.json`), Schiffe (`frontier_ship_visual_catalog.json`)
  und Außenposten (`outpost_structure_models.json`) tragen `metres_per_unit` statt `scale` im Altmaß
  (Figuren 1,786–1,831; Cutlass/Buccaneer 0,7565; Außenposten-Gebäude 1,0, Frachtaufzug 0,75, Wohn-Pod Relaisstation
  13,315). Die Umrechnung steht nur in `field_asset_scale.gd`: `world_scale(m, upm)` und `legacy_scale(m)`.
  Leser: `personnel_figure_builder.gd` (Meter × Rahmen), `frontier_ship_visuals.physical_ground_scale` (Feldfaktor
  0,88 = 0,7565 × 1,1632), `outpost_structure_models.world_scale` (Zeichnen und `outpost_structure_blocking.gd`).
  Übergang für die gesperrte Einsatzansicht: `personnel_model_catalog.resolve_entry` und `frontier_ship_visuals.get_ship`
  liefern zusätzlich `scale` im Altmaß, `terrain_map_3d_view.gd` multipliziert weiter selbst mit `FACTOR`.
  Ein `scale` aus `place_presentation.outpost_field_sites` der Karte gilt als Altbestand und gewinnt (Schritt 1).
  Ohne Kartenwert setzt `entries_for_map` wie bisher das Altmaß (`legacy_scale`), sonst änderten sich Sperrhüllen und
  Checkpoint-Fingerabdrücke der Vorgängerrevisionen (`field_outpost_sites_verifier`, gefunden beim Nachbarlauf).
- **Schritt 3 (Teil):** `frontier_model_dust.gd` und `personnel_model_catalog.gd` ohne Maßstabsliterale; die Staub-
  Meterfaktoren sind aus dem Datenblock `structure_model_overrides.json` entfernt und kommen aus `field_asset_scale.gd`.
  `landscape_kulisse.gd` nutzte schon `field_asset_scale.gd` (kein Literal). Prüfer-Baseline: nur noch
  `terrain_map_3d_view.gd` 2.
- **Schritt 4, Editorvorschauen.** `scenes/terrain/editor_e4/*.tscn` (7 Gebäude) tragen nur noch `catalog_id`; das
  Modell baut `scripts/terrain/editor_e4_catalog_model.gd` aus `editor_e4_modelle.json` (Modell, Drehung) und der
  Größenquelle des Spiels (Außenposten: `metres_per_unit` im Altmaß; Lager/Tank: `structure_model_overrides.scale` × K,
  K = Wohn-Pod Einsatz / Wohn-Pod Heimatbasis). Das Registerfeld `massstab_einheiten_je_modellmeter` entfällt.
  Editor-E4-Ausnahme aus dem Vertrag und dem Prüfer gestrichen.
- **Schritt 5, Baustein.** `scripts/terrain/model_error_marker.gd`: orangefarbener Warnpfeiler 1,8 m mit „Modell fehlt“,
  Meta `unit_body_visual_kind = model_error_marker`. Das Ersetzen der 2D-Karten `astronautA/B` und der Kapsel sitzt
  vollständig in `terrain_map_3d_view.gd` (Zeilen um 197, 277, 16739) und ist deshalb Teil 2.

### Restplan Teil 2 (Plan; umgesetzt siehe unten)

1. Schritt 1 wie oben (`place_presentation` in `maps/*`). Dabei klären: GM02 setzt den Wohn-Pod der Relaisstation auf
   13,6 Einheiten (11,69 m je Modelleinheit), der Katalog führt das alte Maß 3,872 Altmaß = 15,488 Einheiten
   (13,315 m je Modelleinheit). Heute gewinnt die Karte; vor dem Entfernen des Kartenwerts den Katalog angleichen,
   sonst wächst der Pod sichtbar um 14 %. Ebenso Editor-Vorschau `basis_home_pod_4k_01` (3,872).
2. Schritt 3 in `terrain_map_3d_view.gd`: `metres_per_unit` direkt lesen statt `scale × FACTOR` (Figuren ~19340,
   Schiff-Rückfall `scale` 0,22 ~15450, Literal 1,1632 ~5010); danach die Übergangsfelder `scale` in
   `resolve_entry`/`get_ship` und `FIELD_SCALE_FACTOR` entfernen.
3. Schritt 5 einhängen: 2D-Notfallkarten und Kapsel in `terrain_map_3d_view.gd` durch `model_error_marker.gd`
   ersetzen, `OLD_FIGURE_FALLBACK_BASELINE` im Prüfer auf 0.
4. ✔ Erledigt 05.12.2026 (siehe „Fußstaub umgestellt“). Einsatz-Staub (`frontier_model_dust.gd`) rechnet die Fußhöhe noch mit dem Altmaß 0,2908, die Außenposten stehen per
   Karte bei 1,1632: der Fußstaub ist dort ein Viertel so hoch wie gemeint. Umstellen ist sichtbar, deshalb eigene
   Entscheidung (Bildvergleich).
5. Außenposten ohne Kartenwert (Vorgängerrevisionen für alte Checkpoints) stehen im Altmaß 0,2908; mit Schritt 1
   entscheiden, ob diese Revisionen ihren eigenen Wert mitbringen und der Rückfall auf Meter umgestellt wird.
6. Der Editorfaktor K (0,8604) weicht vom physikalischen Verhältnis 0,2908/0,3383 (0,8596) um 0,1 % ab; mit Schritt 1
   auf ein Maß bringen.

#### Prüfung Teil 1

- `model_scale_contract_verifier` 73/0 (vorher 37/0): neu Kataloge in Metern, Staub-Faktoren, Vorher-Werte eingefroren
  (Figuren-Einsatzfaktor 2,0776–2,1300, Schiffe Feld 0,8800 / Heimatbasis 0,2559, Rumpf 12,10 m, Außenposten 1,1632 /
  0,8724 / 15,488, sieben Editor-E4-Basen mit Abweichung ≤ 0,00003), Fehlermarke 1,80 m, Literal-Baseline nur noch
  `terrain_map_3d_view.gd`. Messung: Figur 1,78 m in beiden Rahmen, Plateau 18,0 × 7,0 m (Variation 1,09–1,20).
- Nachbarn: `base_figures_d5_verifier` 54/0, `personnel_model_catalog_verifier` 666/0, `frontier_main_ship_adoption_verifier`
  86/0, `frontier_model_dust_verifier` 46/0, `editor_e4_modelle_verifier` 276/0, `outpost_blocking_verifier` 130/0,
  `field_outpost_sites_verifier` 18/0. `outpost_structure_models_verifier` 49/16 vorbestehend, dieselben 16 Fehlzeilen
  vor und nach der Änderung (Prüfer erwartet das Altmaß, die Karten setzen 1,1632).
- Bildbeleg 1920 × 1080 (Forward+, nicht kopflos, `model_scale_capture_probe.gd`), Ordner
  [`modellgroessen_zentral_2026_12_05/teil1/`](modellgroessen_zentral_2026_12_05/teil1): `basis_nah_vorher/nachher.png`,
  `einsatz_tuer_dropship_vorher/nachher.png`. Pixelvergleich: 51 bzw. 39 Pixel weichen um mehr als 24 Stufen ab
  (Idle-Animation); keine weißen oder pinken Fehlflächen. Selbst angesehen, keine Abnahme durch Björn.

### Restplan Teil 2 (05.12.2026, umgesetzt)

Zustandsbesitz: nur Darstellung und ihre Kataloge. Spielwirksam bleiben Sperrhüllen (Außenposten, Gebäude-Innenraum);
sie behalten ihre Werte (gleiche Weltfaktoren aus dem Katalog). `mission_tactical_sandbox_controller.gd` unverändert.

1. **Wohn-Pod und Faktor K (Punkte 1, 6).** `outpost_structure_models.json#relay_ridge.metres_per_unit` 13,315 → 11,6919
   (= sichtbares Kartenmaß 13,6 / 1,1632), der Pod wächst also nicht. `scale_from_home_pod` entfällt.
   `editor_e4_catalog_model.home_to_editor_factor()` = `LEGACY_UNITS_PER_METER / HOME_UNITS_PER_METER` (0,85959 statt
   0,86044 aus dem Pod). Editor-Vorschau Wohn-Pod 3,872 → 3,4 (wie im Spiel, −12 % in der Vorschau), Tank 1,77352 →
   1,77179 und Lager −0,1 % (unsichtbar). Gebäudekatalog-Hüllen (`frontier_building_visual_catalog.json`) mit demselben
   Verhältnis nachgezogen; der Editor-Prüfer rechnet die Hülle je Eintrag als Vorschaufaktor / Heimatbasis-Faktor.
   Seine Testkarte `maps/editor_e4_testkarte.json` erzeugt er neu (kleinere Pod-Hülle sperrt dort zwei Felder weniger).
2. **Kartenskalen in den Katalog (Schritt 1, Punkt 5).** Neuer Leser `scripts/terrain/place_model_scale.gd`, Katalog
   `data/visual/place_model_metres.json` (Wohn-Pod geschlossen 11,6919, Tank 6,0916, Satellit 1,4, Solarfragment 0,9;
   Schiffe aus dem Schiffskatalog; sonst 1,0). Platzierung mit `"field_metres": true`: Weltfaktor = Faktor ×
   `metres_per_unit` × `UNITS_PER_METER`, Faktor 1 entfällt („Karte speichert 1“). Ohne `field_metres` ist ein Wert
   Altbestand und gilt unverändert; ein wörtliches `scale: 1` wäre zweideutig (alte Karten meinen damit das Rohmodell),
   deshalb entfällt das Feld statt 1 zu speichern. Leser: `place_reference_dressing.gd` (Requisiten und Gebäude),
   `gebaeude_innenraum.gd` (Innenraum-Sperren). Werkzeug `tools/place_scales_to_catalog.py` (idempotent, schreibt nur
   den Teilbaum `place_presentation`, Rest bytegleich); die Generatoren `build_windbruch_outpost.py`,
   `dress_satellite_crash_site.py`, `dress_trade_outpost.py` rufen es als letzten Schritt, GM02 über
   `build_ground_mission02.py --place-scales`. Umgeschrieben: GM02 69 Requisiten + 4 Außenposten-Skalen, Händlerposten
   71 + 4 Gebäude + 2, Windbruch 142 + 2, Absturzstelle 104 + 1. Bewusst Altbestand (sichtbar abweichend, Entscheidung
   offen): Freihafen-Bausatz `fh_*` (1,0), `station_outpost_*` (Szenen 0,85), `fortified_outpost` (Gebäude ein Viertel
   bis ein Drittel des Einsatzmaßes). `aschental_reference.scale` ist ein Umrechnungswert der Referenzlandschaft, kein
   Modellmaß; unverändert.
   **Punkt 5:** Außenposten ohne Kartenwert stehen jetzt im Katalogmaß in Metern (vorher Altmaß). Die
   Vorgängerrevisionen alter Checkpoints bringen ihren Wert selbst mit: `field_scale_checkpoint_map._restore` setzt die
   Marke `outpost_legacy_scale`, `entries_for_map` zeigt dort das Altmaß. Einfachste korrekte Lösung: eine Zeile statt
   eines Umbaus der Checkpoint-Historie; ohne Marke wären die Fingerabdrücke der Revisionen falsch
   (`field_outpost_sites_verifier` rot, gemessen). Alte Spielstände dürfen verfallen; diese Revisionen bleiben trotzdem
   rekonstruierbar, weil ihr Prüfer grün bleiben soll.
3. **Einsatzansicht liest Meter (Schritt 3).** `terrain_map_3d_view.gd`: Figuren `world_scale(metres_per_unit)`,
   Waffenlänge mit `UNITS_PER_METER` aus dem Katalog, Schiff außerhalb der Feldlandung
   `physical_ground_scale(…, LEGACY_UNITS_PER_METER)` (0,22 wie vorher), Literal 1,1632 → `UNITS_PER_METER`, 0,2908 →
   `LEGACY_UNITS_PER_METER`. Übergangsfelder entfernt: `scale` in `personnel_model_catalog.resolve_entry` (gelöscht,
   auch ein `scale` des Basiseintrags) und `frontier_ship_visuals.get_ship`, Konstante `FIELD_SCALE_FACTOR`.
   Literal-Baseline 0.
4. **Fehlermarke (Schritt 5).** Einheiten ohne ladbares Modell zeigen `model_error_marker.gd` (Meta
   `unit_body_visual_kind = model_error_marker`, `unit_visual_error`). Notfallkarten `astronautA/B`, Kapsel und das
   Laden eines Ersatzmodells nach Namen sind entfernt. `OLD_FIGURE_FALLBACK_BASELINE` leer.
5. **Fußstaub (Punkt 4) nicht umgestellt.** Bildpaar gleiche Kamera (GM02 Relaisstation nah): `gm02_staub_heute.png`
   (Altmaß 0,2908 je Meter) und `gm02_staub_umgestellt.png` (1,1632 je Meter, nur in der Probe gesetzt). Empfehlung:
   umstellen – erst dann reicht der Staub wie in der Heimatbasis 0,6 m hoch; heute ist er ein Viertel davon.

#### Prüfung Teil 2

Kurze Prüfer je Schritt rot → grün (Läufe unter 60 s):
`model_scale_contract_verifier` 89/0 (vorher 73/0), `field_outpost_sites_verifier` 18/0,
`editor_e4_modelle_verifier` 276/0, `base_figures_d5_verifier` 54/0, `personnel_model_catalog_verifier` 666/0,
`frontier_main_ship_adoption_verifier` 86/0. `task_171_npc_model_replacement_verifier` 24/2 vorbestehend
(Datenprüfungen in `npc_unit_visual_mapping.json`, unabhängig). `outpost_structure_models_verifier` läuft über 100 s
und wurde nicht ausgeführt (vorbestehend 49/16); seine Erwartung des Pod-Faktors liest jetzt `metres_per_unit`.
Nicht geprüft (Playtest): Einsätze GM02, Händlerposten, Windbruch, Absturzstelle im echten Spielablauf; Editor mit
neuer Pod-Vorschau.

Bildbeleg 1920 × 1080 (Forward+, nicht kopflos, `scripts/tests/model_scale_teil2_capture_probe.gd`), Ordner
`side-session-notes/…/modellgroessen_teil2/`: `gm02_kern_vorher/nachher.png`, `basis_nah_vorher/nachher.png`,
`gm02_staub_heute.png`, `gm02_staub_umgestellt.png`. Vorher/nachher sichtbar gleich (Masse identisch: Relaisstation
13,6, Ausstattung 73 Stück Summe 105,7841); Pixelabweichung nur durch Animation (GM02 104 px am Freibeuter, Heimatbasis
520 px Leerlauf). Keine weißen oder pinken Böden.

## Relevante Verträge / Dokumente

`STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/hex_grid_v1_contract.md`,
`docs/tasks/HEX_MASSSTAB_3D_WELT_2026_12_02.md`, `docs/tasks/KARTEN_ASSET_MASSSTAB_2026_12_03.md`,
`docs/tasks/KARTEN_GRUNDFLAECHE_ISO_2026_12_05.md`, neu `docs/dev/model_scale_contract.md`.

## Akzeptanzkriterien

- Plateaus der Heimatbasis sind herausgezoomt als Tafelberge lesbar (18 m ± 20 %, 7 m hoch).
- Kommandant und Polisa-Vitrine zeigen den aktuellen Tripo-Satz; keine Quelle lädt alte Figuren im regulären Weg.
- Der Prüfer misst Figur (1,70–1,90 m) und Plateau in Metern und wird bei neuen Einzelfaktoren rot.

## Betroffene Dateien

`data/terrain_3d_asset_mapping.json`, `scripts/terrain/frontier_place_props.gd`, `scripts/terrain/frontier_art_geology.gd`,
`scripts/terrain/terrain_map_3d_view.gd` (ein Aufruf), `scripts/meta/explorable_homebase.gd`,
`scripts/terrain/polisa_station_visual.gd`, `scripts/terrain/personnel_model_catalog.gd`,
neu `scripts/tests/model_scale_contract_verifier.gd`, `scripts/tests/model_scale_capture_probe.gd`,
`docs/dev/model_scale_contract.md`.

## Lokale Prüfung

- `model_scale_contract_verifier` 37/0 (Import, Szenen, Code-Literale, Figurenweg, Figurenhöhe 1,78 m in beiden
  Rahmen, Plateau 18 × 7 m in beiden Rahmen, Fuß auf Boden, Heimatbasis 6,6–7,3 Felder statt 0,68).
- `base_figures_d5_verifier` 54/0, `personnel_model_catalog_verifier` 666/0, `karten_grundflaeche_verifier` 18/0,
  `base_personnel_visual_clearance_verifier` ok (64 Proben).
- `polisa_tripo_lobby_verifier` 13/9, vorbestehend: auf dem Ausgangsstand ebenfalls 9 rote Prüfungen (Layoutanker,
  Türwege), unabhängig von Figuren.
- Polisa-Altszene geladen: drei Vitrinenfiguren aus `art/figuren_soldat_20261128/`, keine Fehler.

## Bildbelege (1920 × 1080, Forward+, nicht kopflos)

`scripts/tests/model_scale_capture_probe.gd`, Ordner [`modellgroessen_zentral_2026_12_05/`](modellgroessen_zentral_2026_12_05):

| Bild | Vorher | Nachher |
|---|---|---|
| Heimatbasis Standardkamera (22) | `basis_nah_vorher.png` | `basis_nah_nachher.png`: Plateau nördlich der Basis |
| Kommandant nah (7) | Comic-Operator 1,84 m | Tripo-Soldat 1,78 m |
| Heimatbasis weit (120) | Felsen als Punkte (2,0 m) | Tafelberge an allen Randgruppen (17,3 m gemessen) |
| Aschental-Tür mit zwei Figuren und Cutlass | Figuren 1,80/1,78 m, Cutlass 12,1 m | unverändert (Einsatzweg war schon zentral) |

Die Bilder sind eine Sichtprobe, keine Abnahme durch Björn. Nicht geprüft: Kampagnen-Heimatbasis mit
Personal-Laufzeit im echten Spielstart; Begehbarkeit an den vergrößerten Plateaus (siehe Karten-Sitzung).

## Risiken / offene Punkte

- Sichtbares Plateau größer als seine Sperrzelle, bis die Karten-Sitzung die Felder sperrt (vorher schon Felsen ohne
  Sperre in der Feinnavigation).
- `push_error` beim gescheiterten Tripo-Satz macht Läufe in Worktrees ohne Import rot. Gewollt: alte Figuren fallen auf.
- Restplan oben. `mission_tactical_sandbox_controller.gd` (andere Sitzung) und Kampagnen-/Sternkarten-Code wurden
  nicht angefasst; dort keine Modellskalen-Fundstellen im Inventar.

### Fußstaub umgestellt (05.12.2026, Punkt 4)

Entscheidung des Nutzers: „Ja, umstellen“, 0,6 m wie in der Heimatbasis. `frontier_model_dust.MISSION_UNITS_PER_METER`
kommt jetzt aus `field_asset_scale.UNITS_PER_METER` (vorher Altmaß, Staub 0,15 m statt 0,6 m). Gilt für alle
Staubmaterialien im Einsatz (Außenposten, Gebäude, Requisiten, Felsen, Geröll mit eigener Höhe 0,10 m); auch die
Staubflecken werden damit vierfach grob wie in Metern gemeint. Heimatbasis unverändert (gemessen: 121 Staubflächen,
alle 0,3383). Zustandsbesitz unverändert, reine Darstellung. Der Shader-Vorgabewert trägt kein Maßstabsliteral mehr.

Prüfer: `model_scale_contract_verifier` rot 89/2, danach 91/0 (neu: Faktor und Fußhöhe 0,60 m für `outpost` und
`props`); `frontier_model_dust_verifier` 46/0 (vorher 46/0; die Figurenprobe rechnet jetzt mit dem Feldfaktor);
`n3_einsatzkarten_modelle_verifier` vorbestehend rot 23/22, mit und ohne Änderung dieselben Fehlzeilen.

Bildbeleg 1920 × 1080 (Forward+, GM02 nah, gleiche Kamera, ohne Eingriff am Material):
`side-session-notes/…/modellgroessen_teil2/gm02_staub_im_spiel.png`, Ausschnitte
`gm02_staub_ausschnitte_heute_probe_spiel.png`. **Abweichung zum Entscheidungsbild:** `gm02_staub_umgestellt.png`
zeigte den Effekt zu schwach. Die Sonde `model_scale_teil2_capture_probe.gd` erfasste nur den einseitigen Shader
(6 von 251 Staubmaterialien auf GM02), nicht die doppelseitige Variante. Im Spiel sind Kisten, Fässer und Sockel
unten deutlich stärker bestaubt als auf jenem Bild. Maßgeblich ist das Paar `gm02_staub_heute.png` /
`gm02_staub_im_spiel.png`. Entscheidung des Nutzers (über den Dirigenten): so pushen, wie es
im Spiel aussieht. Kein Einsatzlauf; Playtest offen.
