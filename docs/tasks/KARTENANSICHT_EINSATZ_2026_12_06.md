# Kartenansicht im Einsatz: Zoomflecken, Schatten, Zoomgrenze, Minimap, Zielfeld, Bildrate (06.12.2026)

Quelle: Befunde aus der exe auf `main` 53acf8ac7 (Dirigent, Sitzung local_eb793485). Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

1. Beim Zoomen erscheinen dunkle Flecken, die nach etwa einer Sekunde verschwinden und wiederkommen. Die Struktur soll stehen bleiben; nichts darf sichtbar neu aufgebaut werden. Nachtrag des Nutzers: Der Karte fehlen Schatten für die Tiefe, zugleich dürfen Scrollen und Zoomen nicht ruckeln. Zu prüfen und zu messen: Kaskadenschatten mit fester Distanz, Schatten nur im sichtbaren Bereich, vorberechnete Schatten bzw. Lightmap, Culling außerhalb des Bildes. Erst Ursache und Vorschlag mit Frame-Zeiten an den Dirigenten, dann Umbau.
2. Gibt es eine Grenze beim Herauszoomen? Eine sinnvolle Grenze setzen.
3. ~~Kartenumrandung~~ entfällt hier. Laut Dirigent meinte der Nutzer Rahmen um die UI-Karten (Fireteam-Karten, Knöpfe, Band unten); das übernimmt der UI-Baukasten. Eine bereits gebaute Randlinie um die Spielkarte wurde wieder entfernt.
4. Unten rechts eine Minimap mit eigenen Leuten, bekannten Zielen und dem Kameraausschnitt. Ein Klick fährt die Kamera dorthin.
5. Das Zielfeld beim Steuern soll gekippt sein wie die Hexfelder der Karte.
6. Eine abschaltbare Anzeige für Bildrate und Spieldaten, standardmäßig aus.

## Ursache / Sinnhaftigkeit

1. **Nebel-Overlay „bekanntes Gelände“.** Zoomen oder Schwenken veröffentlicht neue Kartenstücke (`_publish_regional_chunks`). Dabei warf `_rebuild_fog_of_war_visuals()` das fertige Abdunkel-Overlay weg und baute ein neues MultiMesh verborgen auf, je Bild 512 Felder (`FOW_OVERLAY_FULL_REBUILD_BATCH_SIZE`). Aschental hat 32928 Felder, das ergibt 64 Bilder, bei 60 fps also etwa 1,1 s ohne Abdunklung; danach blendet das Overlay wieder ein. Das passiert treiberunabhängig: Vulkan und D3D12 messen dasselbe, SSAO, Schatten und Wolken sind unbeteiligt (Zeitreihe aus `karten_zoom_flecken_probe`).
2. Eine Grenze gibt es schon: `get_camera_zoom_limit()` liefert im Einsatz mit Nebel `CAMERA_MAX_SIZE` = 120, ohne Nebel die Kartengröße bis höchstens 520 (`REGIONAL_OVERVIEW_MAX_SIZE`). Gemessen auf Aschental mit Nebel: 120.
3. Entfällt (siehe oben).
4. –6. Es gab noch keine Minimap, kein gekipptes Zielfeld (flache 40-px-Marke) und keine Bildrate-Anzeige.

## Umfang

- **1** `terrain_map_3d_view.gd`: Beim Kartenstück-Wechsel (`_rebuild_fog_of_war_visuals(true)`) bleibt das fertige Overlay sichtbar, bis das neue fertig ist. Danach wird es freigegeben. Bei Modus-, Team- oder Kartenwechsel und bei abgeschaltetem Nebel wird es sofort verworfen. Neu: `get_fow_overlay_rebuild_snapshot()`. Gameplay-Nebelzustand unverändert.
- **2** Keine Änderung am Wert. Die vorhandene Grenze ist im Verifier abgesichert und wird in der Bildrate-Anzeige mit ausgegeben („Zoom 34 / 120“).
- **4** neu `scripts/ui/mission_minimap.gd`, eingebaut in `mission_shell_hud.gd`. Das Kartenbild wird einmal je Karte stufenweise gebaut (2,5 ms je Bild). Punkte und Ausschnitt werden alle 0,25 s gelesen und nur bei Änderung neu gezeichnet. Klick oder Ziehen ruft `focus_world_position`, nur die Kamera bewegt sich, es gibt keinen Befehl. Die Minimap liest aus der Ansicht über `get_minimap_frame`, `get_minimap_markers` und `get_camera_minimap_footprint`.
- **5** `hex_cell_screen_corners()` in Ansicht und Primary-View-Bridge. Das HUD zeichnet das Zielfeld aus den sechs projizierten Feldecken. Auf Rechteckkarten bleibt die flache Marke. Das Ankunftsschild sitzt 8 px rechts der rechten Feldecke.
- **6** neu `scripts/ui/performance_overlay.gd` im Autoload `GlobalEscapeMenu`. Einstellung `show_performance_overlay` (Vorgabe aus) als Häkchen „Bildrate und Spieldaten zeigen (F3)“ in den Anzeige-Einstellungen. F3 schaltet für die Sitzung um, ohne zu speichern. Die Anzeige aktualisiert alle 0,5 s.

## Nicht-Ziele

- keine pauschale Absenkung von Grafikeinstellungen
- kein Umbau des Nebel-Gameplays, der Sichtberechnung oder des Kartenstück-Streamings
- keine Minimap in Heimatbasis oder Orbit
- keine Änderung des Zoomwerts ohne Entscheidung (siehe offene Punkte)

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md` (UI liest, Simulation besitzt), `docs/dev/performance_warning_gate.md`, `docs/dev/ui_native_design_contract.md`, `docs/tasks/USABILITY_M1_PAKET_D_2026_12_05.md` (Randzeiger, Zoom).

## Akzeptanzkriterien

- [x] Beim Zoomen verschwindet das Abdunkel-Overlay nicht mehr für die Dauer des Neuaufbaus. Das alte bleibt sichtbar, bis das neue fertig ist.
- [x] Herauszoomen endet an einer endlichen Grenze (im Einsatz mit Nebel: 120).
- [ ] Schatten geben der Karte Tiefe; Scrollen und Zoomen bleiben ruckelfrei. Messung und Vorschlag sind dem Dirigenten gemeldet (siehe Messung); der Umbau wartet auf Freigabe.
- [x] Die Minimap zeigt Karte, eigene Leute, Ziele und Kameraausschnitt; ein Klick fährt die Kamera; ohne Änderung wird nichts neu gezeichnet.
- [x] Das Zielfeld ist ein gekipptes Sechseck um die Feldmitte.
- [x] Die Bildrate-Anzeige ist standardmäßig aus, lässt sich in den Einstellungen und mit F3 schalten.

## Betroffene Dateien

- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/mission/mission_primary_view_bridge.gd`
- `scripts/ui/mission_shell_hud.gd`
- `scripts/ui/mission_minimap.gd` (neu)
- `scripts/ui/performance_overlay.gd` (neu)
- `scripts/ui/game_settings_contract.gd`, `scripts/ui/global_escape_menu.gd`
- `scripts/tests/karten_ansicht_einsatz_verifier.gd` (neu), `scripts/tests/karten_zoom_flecken_probe.gd` (neu, Bildlauf)
- `scripts/tests/mission_hud_o10_verifier.gd`: der Schildabstand misst jetzt an der gekippten Feldecke

## Lokale Prüfung

- `karten_ansicht_einsatz_verifier` 25/0 (ohne die entfallenen Randlinien-Prüfungen), kopflos, echte Ansicht mit Hexkarte.
- `mission_hud_o10_verifier` 300/0. Vorher schlug „Ankunftsschild direkt rechts an der Zielmarke“ wegen der neuen Feldbreite fehl; die Prüfung ist angepasst.
- `review7_fow_view_verifier`, `review7_fow_moving_view_verifier`, `einstellungen_st3_st6_20261205_verifier` 10/0 und `usability_m1_paket_d_verifier` 28/0 sind grün.
- `gm01_frontier_hex_fow_verifier` 51/1 schon vorher rot: „Actual Hex edges are visible by default“, auf dem Ausgangsstand gleich.
- Editorstart kopflos ohne Skriptfehler; `.uid` der neuen Skripte erzeugt.
- Bildlauf `karten_zoom_flecken_probe` (Vulkan, 1920×1080, ohne `--headless`), vorher/nachher, im Notizordner des Dirigenten unter `kartenansicht_einsatz/`.

## Messung Schatten und Ruckeln (06.12.2026)

Grundlage ist der Lauf `karten_zoom_flecken_probe` in drei Modi: `SB_ZOOM_TIMING=1` (Varianten ist/aus/fest1/fest4), `SB_ZOOM_BISECT=1` und `SB_ZOOM_NEBEL=1`. Gerendert mit Vulkan in 1920×1080 nach echter Landung in Aschental. Die vollständige Auswertung steht im Notizordner des Dirigenten (`KARTENANSICHT_EINSATZ_MESSUNG_2026_12_06.md`).

- **Zoom heraus, Frame-Zeit p50/p95/max:** vorher 36/93/181 ms, nachher 21/72/144 ms.
- **GPU der Kartenansicht:** immer 2–10 ms. Schatten kosten etwa 0,2–2 ms.
- **Spitzen von 80–110 ms:** etwa einmal je Sekunde, auch in Ruhe. Sie stammen aus dem periodischen HUD-Neuaufbau im `TacticalController` und in `UpdateManager.refresh_hud`. Mit abgeschaltetem Controller: 0 Spitzen. `_update_ui` allein braucht 12–29 ms.
- **Stückaufbau beim Herauszoomen:** 50–100 ms je Bild.
- **Nebel an Felsen:** Felsfüße ragen über die Nebelfläche, das Feldrelief bleibt innerhalb von ±1 Stufe.
  - Profil ±2: ohne Wirkung.
  - Lift 0,40: Fleck weg.
  - Decal von oben: gleichmäßig.

Umbau erst nach Freigabe durch Dirigent und Nutzer:
- Lift-Konstante
- HUD-Spitzen (eigener Task, Missionscontroller)
- Schatten mit Tiefe (eigener Task)
- Nebel als Decal (eigener Task)

## Risiken / offene Punkte

- **Zoomgrenze**: Die Grenze 120 ist beibehalten. Ob sie im Einsatz weiter heraus soll (Kartenübersicht bis 520 wie ohne Nebel), muss der Dirigent oder der Nutzer entscheiden. Weiter heraus kostet mehr sichtbare Kartenstücke.
- **Nebel beim Zoomen**: Für die Dauer des Neuaufbaus (etwa 1 s) gilt kurz das alte Overlay. Neu aufgedeckte Felder erscheinen deshalb erst danach heller. Am Gameplay-Nebel ändert sich nichts.
- **Importcache**: Im Worktree fehlten 208 `.import`-Dateien in Git; sie wurden nur lokal und ungetrackt kopiert. Das betrifft das Repository allgemein und ist ein eigener Punkt.
- Treibervergleich D3D12 und Vulkan nur für die Zoomflecken gemessen, nicht für Minimap und Anzeige.
