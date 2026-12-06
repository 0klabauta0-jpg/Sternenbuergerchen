# Sternkarte: Schiffsmarke im Orbit/Anflug am wahren Ort, Buccaneer mit eigener Draufsicht (06.12.2026)

## Ziel / Problem
Playtest (Debug-Lauf, 1920×1080):
1. „Die Cutlass ist immer noch Offset oder die Entermesser.“ Im Anflug auf Aschental (Neralis, OM-1) stand die Schiffsmarke links oben unter der Systemliste statt an Neralis.
2. „Die Buccaneer ist immer noch so ein hässliches Dreieck-Icon.“ An der Heimatbasis zeigen Buccaneer 1/2 nur das Strichzeichen im Kreis; das Entermesser hat unterwegs eine Modell-Draufsicht.

## Ursache
1. `SingleplayerSpaceTravelState._position` liest immer `position_plane` des Flugzustands. Nach dem Wechsel in den lokalen Orbit-/Anflugraum (`simulation_root`, `coordinate_frame = "local"`) ist das eine lokale Raumkoordinate. `get_snapshot().position` meldete sie trotzdem als Systemkartenpunkt; die Sternkarte projizierte sie nahe dem Kartenursprung (links, unter der Systemliste oder außerhalb). Kein Kamerafehler: die Nachgleitregel aus 0257b87d6 greift nur im Warp-Sprung und bleibt unverändert.
2. Am Ort (`at_site`) zeichnete `star_map_canvas.gd` immer das Strichzeichen `schiff`; `SHIP_TOP_SPRITES` kannte nur `cutlass`, die Buccaneer fiel unterwegs auf das Entermesser-Bild zurück.
3. „Cutlass“ als Schildname kommt aus dem Spielstand: `display_name` wird beim Kauf übernommen. Seit 0257b87d6 steht in den Daten „Entermesser“. Neue Spielstände zeigen „Entermesser“; alte verfallen (Nutzerregel).

## Umfang
- `scripts/core/singleplayer_space_travel_state.gd`: neue `_map_position()`; im lokalen Flugrahmen meldet der Snapshot (`position`, `hex`) den Orbitmarker des aktuellen Orbits (wie `_arrive`), sonst unverändert. Zustandsbesitz unverändert beim Reise-Owner; nur die Meldung wird im richtigen Koordinatenraum ausgegeben. Interne Pose, Checkpoints und Kommandos unverändert.
- `scripts/ui/star_map_canvas.gd`: `SHIP_TOP_SPRITES` um `buccaneer` ergänzt; am Ort Draufsicht (Nase oben, max. 30 px) im bisherigen Kreis mit Ring statt Strichzeichen; Abfrage `ship_mark_symbol(craft_id)`.
- `art/starmap_ships_20261205/buccaneer_01_draufsicht.png` (68×64): Blender 5.1, `tools/render_starmap_ship_topview.py`, Quelle `Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/buccaneer_01.glb` (SHA-256 922bd0fa668a9012…), gleicher Aufruf wie das Entermesser (Kontrollrender reproduziert `cutlass_01_draufsicht.png` mit 49×64). Keine Tripo-Credits. Status: integrierte Variante. `.import` in eigenem Temp-Projekt erzeugt.

## Nicht-Ziele
- Kein deutscher Name für die Buccaneer (Nutzer wählt noch).
- Kein UI-Knopf-Icon der Buccaneer (Sitzung Befehlsleiste, Tripo-Probe; abgestimmt).
- Keine Änderung an Kamera-Nachgleiten, Spielstandmigration oder lokaler Orbitkarte.

## Contracts
`docs/dev/orbit_quantum_travel_contract.md` (ergänzt: Kartenposition im lokalen Raum), `docs/dev/graphics_reference_revision_contract.md`, `STILGUIDE.md`.

## Akzeptanz
- Im Orbit und im Anflug (lokaler Flugrahmen) meldet der Owner den Orbitmarker; die Marke sitzt dort (≤ 32 px), in der freien Kartenfläche, unter keinem Panel.
- Warp-Sprung-Fälle bleiben grün.
- An der Heimatbasis zeigen Buccaneer ihre eigene Draufsicht, das Entermesser seine.

## Lokale Prüfung
- `sternkarte_flieger_sichtbar_verifier` um Fall 4–6 erweitert: vorher 82/6 (Orbit/Anflug rot), nachher 94/0.
- Bildbelege 1920×1080 (forward_plus/Vulkan) vorher/nachher: Anflug Aschental und Heimatbasis, Notizordner `sternkarte_marke_buccaneer/`.
- Nachbarn siehe `docs/IMPLEMENTATION_STATUS.md`.

## Risiken / offen
- Andere Leser von `travel.position` (Kursvorschau in `star_map_screen.gd`) bekommen im lokalen Raum jetzt ebenfalls den Orbitmarker statt der lokalen Koordinate; das ist der richtige Systempunkt.
- Playtest in der exe steht aus (Anflug, Orbitkarte, Heimatbasis).
- Die gemeinsame Importablage enthält die Draufsicht-/Warp-Texturen nicht. Lokale Läufe legten die betroffenen `.import`-Dateien kurz beiseite, damit der vorhandene Rückfall im Code die PNGs direkt lädt; danach zurückgelegt.
