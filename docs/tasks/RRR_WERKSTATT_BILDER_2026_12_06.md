# RRR-Service umschalten, Flackern, Werkstatt-Bilder (06.12.2026)

## Ziel / Problem
Playtest der exe (Stand `0c4a4030f`), Heimatbasis-Seitenleiste:
1. Ein Klick auf „RRR-Service“ öffnet das Fenster, ein zweiter Klick schließt es nicht.
2. Dabei flackert etwas („Das Flackern nervt wirklich.“).
3. In der Werkstatt fehlen Bilder der Gegenstände (Mittlere Rüstung, Leichtrüstung, Sturmgewehr …). Vorbild sind die Lager-Symbole (Pistole, Sanitätsgerät, Magazine).

## Ursache
1. **Umschalten.** `_on_rail_entry` im `homebase_operations_presenter.gd` öffnete nur. `_sync_shell_window` ruft `UiShellDrawer.open` bei gleicher Kennung bewusst nicht erneut auf (das wäre das Umschalten). Darum blieb ein zweiter Klick wirkungslos. Betroffen waren **alle** Fenster-Einträge: RRR-Service, Werkstatt, Bauen, Leute & Material, Flugdeck, Smart Mobile. Nur „Aufbau & Einkauf“ (Skirmish) schaltete schon selbst.
2. **Flackern, gemessen.** Bei jedem offenen Fenster sprang der Kampagnenhinweis alle 50 ms zwischen zwei Zuständen hin und her:
   - Takt A: Ziel (z. B. Leisteneintrag „Smart Mobile“) liegt außerhalb des Fensters → `set_hint_highlight` setzt den **Eckwinkel** an den Leisteneintrag, der Pfeil wird unterdrückt (`suppress_pointer`).
   - Takt B: `campaign_hint_arrows.refresh` ruft `show_at`. Weil der Pfeil unterdrückt ist, meldet `is_showing()` falsch. Der Hinweis fiel deshalb auf „nur Karte“ (`show_card`) zurück und verlor sein Ziel. Ohne Ziel nahm `_keep_arrow_off_shell_window` den Eckwinkel weg (`queue_free`) und hob die Unterdrückung auf.
   - Takt A folgte wieder. Sichtbar wurde das als **Eckwinkel am Leisteneintrag, der an- und ausgeht**. Der Hinweis wechselte dabei zwischen Pfeil- und Kartenzustand, und je Takt entstand ein neuer Eckwinkel-Knoten (gemessen 16 Rückwechsel in 0,8 s, in der Probe rund 600 neue Knoten in 0,6 s nach dem Öffnen).
   - Nicht die Ursache: Die Fensterinhalte werden nicht neu aufgebaut (0 neue Knoten im Fenster). Im 0,25-s-Takt schalten einige Werkstattknöpfe ihre Sichtbarkeit zweimal im selben Frame. Das ist nicht sichtbar und bleibt unverändert.
3. **Werkstatt-Bilder.** Die Karten zeigen seit O12 („Terminal bleibt einfarbig“) nur ein Strichzeichen. Für die Gegenstände gab es keine Renderbilder.

## Umfang
- Umschalten einheitlich an der zuständigen Stelle (`_on_rail_entry`). Ein zweiter Klick auf den Eintrag des offenen Fensters schließt es auf demselben Weg wie „Schließen“ oder Esc (`UiShellDrawer.close` → `_on_shell_drawer_closed`).
- Hinweis: Ein bewusst unterdrückter Pfeil behält sein Ziel (`campaign_hint_arrows.gd`). Der Zustandsbesitz bleibt unverändert, der Fix ändert nur eine Fallunterscheidung.
- Werkstatt: Renderbild je Gegenstand aus dem 3D-Modell. Die Ablage folgt dem Lager-Vorbild (PNG 256 × 256, durchsichtiger Grund, neben dem Modell). Ohne Modell bleibt das Strichzeichen als ausdrücklicher Platzhalter.

## Nicht-Ziele
- Keine neuen Tripo-Modelle (kostenpflichtig, nur nach Rückfrage).
- Die Lager-Symbole und `personnel_inventory_panel.gd` bleiben unverändert (Sitzung „Leute und Material“).
- Die Abschnitte Bauen, Datenterminal und Schiff behalten ihre Strichzeichen.

## Zuordnung der Werkstatt-Bilder

| Eintrag | Bild | Quelle |
|---|---|---|
| Sturmgewehr (`assault_rifle`) | `art/waffen_tripo_20261128/icon_waffe_gewehr.png` | Render aus `waffe_gewehr_01.glb` |
| Leichte Rüstung (`light_armor`) | `art/figuren_soldat_20261128/icon_ruestung_light.png` | Brustbild aus `soldat_light_01.glb` |
| Mittlere Rüstung (`medium_armor`, Entwicklung `research_medium`) | `…/icon_ruestung_medium.png` | Brustbild aus `soldat_medium_01.glb` |
| Schwere Rüstung (`heavy_armor`, Entwicklung `research_heavy`) | `…/icon_ruestung_heavy.png` | Brustbild aus `soldat_heavy_01.glb` |
| Magazine (`ammo_light`, `ammo_rifle`, `ammo_rail`, `ammo_rocket`) | `Assets/curated/versorgung_kit_20261124/icon_magazine.png` | dasselbe Symbol wie im Lager |
| Hand-Mining-Tool (`mining_tool`), Bergungswerkzeug (`salvage_tool`) | `art/waffen_tripo_20261128/icon_waffe_kompakt.png` | **vorläufig:** Render aus `waffe_kompakt_01.glb`, der Pistole der Figuren (`personnel_weapon_grip.gd`) |

**Pistolenbild nur vorläufig (Nutzerwunsch 06.12.2026: „erstmal so eine Kenney-Pistole nehmen. Oder was haben wir als Pistole bis jetzt?“).** Hand-Mining-Tool und Bergungswerkzeug haben noch kein eigenes Modell. Bis dahin zeigen sie das Pistolenbild statt des Strichzeichens. Mit eigenen Werkzeugmodellen wird das Bild ersetzt. Die Alternative `Assets/kenney_space-kit/Models/GLTF format/weapon_gun.glb` wurde mitgerendert. Sie ist eindeutiger als Pistole erkennbar, aber kantig-orange im Kenney-Stil und passt damit nicht zu den Tripo-Bildern.

**Ohne 3D-Modell, Platzhalter (Strichzeichen):** Rucksack aus Bergungsgut (`backpack_recycling`). Entwicklungen ohne eigenen Gegenstand: Werkstatt ausbauen (`workshop_research`), Bergungswerkzeug entwickeln (`research_industry`), Bergungsgut verarbeiten (`research_recycling`). Für das Hand-Mining-Tool gibt es im Lager eine gemalte Illustration (`menu_equipment_20261110/icons_01.png`), aber kein Modell.

Render: `tools/werkstatt_symbole_rendern_blender.py` (Blender 5.1, EEVEE, orthografisch, Azimut 28–32°, Elevation 12–18°, drei Sonnenlichter, Standard-Ansicht). Die Figuren stehen in Ruheposition (T-Pose); die 2-m-Hilfskugel `Icosphere` aus dem Tripo-Export ist ausgeblendet. Der Bildstatus ist „native Renderprobe aus dem integrierten Modell“, eine gestalterische Abnahme durch den Nutzer steht aus.

SHA-256 der Quellen und Bilder:
- `waffe_gewehr_01.glb` 2372a17c3be29ee1ba51f61a1944c7cf3ca6f0d9354bac2aa26cb0a357bc42e6 → `icon_waffe_gewehr.png` 1c53c156035b4faef48dc16a8b3c6bcf881fe194d8503d9d64e90c6730175802
- `waffe_kompakt_01.glb` 88b208a306ce2e05cbb74072f949e176e4c16566ec28443ea0899dff24002c66 → `icon_waffe_kompakt.png` f0dfcb3a33cd25d3df536f18fffa93f44ed82162d95944133b4dd5e500a917d1
- `soldat_light_01.glb` dbdbff18da18a70980ac13c3c9dd551c435f5f1bd84141b54d49e0eae4974c56 → `icon_ruestung_light.png` 4b06b2e72bde511a6634155ba83a2f4f166e04be555b2ff8cc54ce889bf931b2
- `soldat_medium_01.glb` ef1ebfc6f1b3a5bc22b0fecaecf5a9eef0fc6b32e3accca3e8c0432ea8f98278 → `icon_ruestung_medium.png` dd046e1c359f1bee8dc069392db76a63d2b89eafcf0fae020d2275798d60221e
- `soldat_heavy_01.glb` d1d0deabc73ae9f14a6dd4ce3c2beec017311c6f17271b2a64e07104b413655e → `icon_ruestung_heavy.png` 86953679a7528caa38e6557f135c6b6ecbcda590e12bbcbd1967a7e04c49f4b4

## Relevante Dokumente
`STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/ui_native_design_contract.md`; Hinweislogik aus Usability M1 (B2/B3), Terminal-Regel O12.

## Akzeptanzkriterien
- Erster Klick auf einen Fenster-Eintrag der Leiste öffnet sein Fenster, ein zweiter schließt es. Ein Klick auf einen anderen Eintrag wechselt das Fenster.
- Bei offenem Fenster blinkt nichts. Der Eckwinkel des Hinweises steht ruhig, und der Hinweis springt nicht zwischen Pfeil und Karte.
- Jeder Werkstatt-Eintrag hat ein gültiges Renderbild (ungetönt, durchsichtiger Grund, ohne pinke oder weiße Flächen) oder steht ausdrücklich auf der Platzhalterliste.

## Betroffene Dateien
- `scripts/meta/homebase_operations_presenter.gd` (`_on_rail_entry`, neu `_rail_window_id`)
- `scripts/meta/campaign_hint_arrows.gd` (Ziel bei unterdrücktem Pfeil behalten)
- `scripts/meta/singleplayer_services_presenter.gd` (`WORKSHOP_RENDERS`, `WORKSHOP_RENDER_PLACEHOLDERS`, `workshop_icon_path`)
- neue Bilder samt `.import` unter `art/waffen_tripo_20261128/` und `art/figuren_soldat_20261128/`, `tools/werkstatt_symbole_rendern_blender.py`
- Prüfer: neu `homebase_rail_toggle_verifier.gd`, `werkstatt_bilder_verifier.gd`, Bildprobe `werkstatt_bilder_capture_probe.gd`; angepasst `terminal_panel_verifier.gd` (Werkstatt-Bildregel)

## Lokale Prüfung
Siehe Abschnitt in `docs/IMPLEMENTATION_STATUS.md` („RRR-Service umschalten, Flackern, Werkstatt-Bilder“).

## Risiken / offene Punkte
- Die neue Bildregel ersetzt für die Werkstatt die O12-Regel „Terminal einfarbig“. Ob die farbigen Renders im grünen Terminal gefallen, entscheidet der Nutzer am Vorher-Nachher-Bild.
- Leichte und mittlere Rüstung ähneln sich bei 80 px. Die Figuren stehen in T-Pose, Unterarme laufen aus dem Bild.
- Die Platzhalter und das vorläufige Pistolenbild der Werkzeuge bleiben, bis es Modelle gibt (Tripo nur nach Rückfrage). `waffe_kompakt` hat einen Schaft und kann bei kleiner Größe dem Sturmgewehr ähneln.
- Der Hinweis-Fix betrifft auch die blinkenden Eckwinkel neben anderen Fenstern, z. B. „Leute und Material“. Die parallele Sitzung zu den Auswahlecken sollte das gegenprüfen.
