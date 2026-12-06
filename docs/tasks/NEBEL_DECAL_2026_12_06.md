# Nebel „bekanntes Gelände“ als Projektion von oben (06.12.2026)

Quelle: Messung der Einsatzkarte (`KARTENANSICHT_EINSATZ_MESSUNG_2026_12_06.md` im Notizordner des Dirigenten, Abschnitt 4 und Vorschlag 5). Der Nutzer hat Variante d gewählt (Decal), nicht den Lift 0,40. Branch `claude/nebel-decal-89508c`, aufgesetzt auf `claude/mystifying-khorana-9edb3d` (Task `KARTENANSICHT_EINSATZ_2026_12_06.md`).

## Ziel / Problem

Im Modus `known_terrain` dunkelt der Nebel auf der 3D-Einsatzkarte das bekannte, aber gerade nicht gesehene Gelände ab. Bisher geschah das mit einer MultiMesh-Haut aus Sechseckplatten:

- Felsmodelle ragen durch die Platten und erscheinen als helle Flecken.
- Bei jedem Zoom- oder Schwenkschritt mit neuer Kartenstückmenge wird die Haut in 512er-Schüben neu gebaut. Bei Aschental (32928 Felder) dauert das etwa 64 Bilder, also rund 1 s.

## Ursache

- Die Platten liegen auf der Landschaftshöhe der Feldmitte (`_get_fow_surface_overlay_transform(…, exact=true)`, `_landscape_fow_profile`). Modelle über der Landschaft liegen darüber.
- `_publish_regional_chunks` → `_rebuild_fog_of_war_visuals(true)` baut die Haut für die neue Stückmenge neu, weil sie nur die geladenen Stücke abdeckt.

## Umfang

- Neu `scripts/terrain/fow_known_terrain_decal.gd`: ein Decal über die ganze Karte. Sichtmaske `FORMAT_LA8` mit genau einem Texel je Hexfeld in axialen Koordinaten.
  - Das Decal hat eine schräge Basis: Texelspalte = q-Achse, Texelzeile = r-Achse. Jede Texelmitte liegt auf ihrer Feldmitte.
  - Die lineare Filterung ergibt an der Sichtgrenze eine weiche Kante von etwa einer Feldbreite.
  - Keine Ausblendung nach Höhe oder Neigung. Felswände und Felsmodelle werden mit abgedunkelt.
  - Der senkrechte Bereich reicht von unter der tiefsten Standhöhe bis über die höchste Objekt- und Felsspitze, mit Zuschlag. Fliegendes bleibt außerhalb.
- `terrain_map_3d_view.gd`:
  - Im Modus `known_terrain` auf Hexkarten nimmt `_rebuild_fog_of_war_visuals` den neuen Weg `_rebuild_fow_known_terrain_decal`. Es entsteht kein MultiMesh, keine Platte und kein stufenweiser Aufbau. Der alte Weg ist für diesen Fall abgeschaltet.
  - Die Maske wird nur gebaut, wenn sich der Kartenschlüssel ändert (Karte, axiale Grenzen, Feldzahl). Zoom und Schwenk finden denselben Schlüssel.
  - Bei einer Sichtänderung wird nur ein Dirty-Flag gesetzt. `_flush_fow_known_decal_mask` in `_process` schreibt höchstens einmal je Bild nur die geänderten Felder und lädt die kleine Textur einmal hoch.
  - Neu `get_fow_known_decal_snapshot()`. Der Eintrag `fow_known_decal` steht im Debug-Snapshot. `get_fow_overlay_rebuild_snapshot` meldet das Decal.
  - Der Zähler „transparente Overlays“ rechnet das Decal nicht als Platten.
- `karten_ansicht_einsatz_verifier.gd`: Punkt 1 (altes Overlay bis zum Neuaufbau halten) prüft jetzt den verbleibenden MultiMesh-Weg im Modus `unexplored_blackout`.
- `karten_zoom_flecken_probe.gd`: erweitert um Bildvergleich, Zoom-Zeitmessung und Zoom-Bildfolge für den Decal-Weg.

## Nicht-Ziele

- Gameplay-Sicht (`fog_of_war_system.gd`) bleibt unverändert, ebenso die Sichtberechnung und das Kartenstück-Streaming.
- Keine Änderung an Schatten oder an den HUD-Spitzen.
- Der Modus `unexplored_blackout` bleibt beim MultiMesh. Ein Decal kann dort nichts verdecken, was Modelle verraten würde, und die schwarze Schutzfläche gehört zu diesem Weg.
- Quadratkarten bleiben beim MultiMesh. Die Altprüfer laufen auf Quadratkarten.

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md` (Darstellung liest, Simulation besitzt), `docs/dev/performance_warning_gate.md`, `docs/tasks/KARTENANSICHT_EINSATZ_2026_12_06.md`, `STILGUIDE.md`.

## Akzeptanzkriterien

1. Vorher- und Nachher-Bild in 1920×1080 an einer Felsstelle in Aschental, mit gleicher Kamera.
2. Beim Zoomen heraus und hinein verschwindet der Nebel nicht sichtbar. Belegt durch eine Bildfolge und die Helligkeit der Bildmitte je Bild.
3. Frame-ms p50/p95 beim Zoomen gemessen, nicht schlechter als heute.
4. Prüfer für Maske und Abdeckung: `nebel_decal_verifier`.
5. Bestehende FoW-Prüfer grün: `review7_fow_view_verifier`, `review7_fow_moving_view_verifier`, `task_224_fog_of_war_tile_visibility_height_cover_runtime`.

## Betroffene Dateien

- `scripts/terrain/fow_known_terrain_decal.gd` (neu)
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/tests/nebel_decal_verifier.gd` (neu)
- `scripts/tests/karten_ansicht_einsatz_verifier.gd`
- `scripts/tests/gm01_frontier_hex_fow_verifier.gd`: Erwartung im Modus `known_terrain` auf das Decal umgestellt
- `scripts/tests/karten_zoom_flecken_probe.gd`
- `docs/IMPLEMENTATION_STATUS.md`

## Lokale Prüfung

Siehe Nachtrag in `docs/IMPLEMENTATION_STATUS.md` (Zahlen, Bilder, Messwerte).

## Risiken / offene Punkte

- Das Decal wirkt auf alles im Kasten, auch auf Einheiten, Markierungen und Landeschiffe am Boden in bekanntem, aber nicht sichtbarem Gelände. Eigene Einheiten stehen in der Regel in sichtbarem Gelände. Falls Markierungen stören, über `cull_mask` ausnehmen.
- Das Decal verändert die Albedo vor der Beleuchtung. Das alte Overlay lag unbeleuchtet darüber. Die Helligkeit ist ähnlich (Bildvergleich), aber nicht identisch.
- Decals gibt es nur in Forward+ und Mobile. Der Kompatibilitätsrenderer zeigt keine Abdunklung. Das Projekt nutzt Forward+.
