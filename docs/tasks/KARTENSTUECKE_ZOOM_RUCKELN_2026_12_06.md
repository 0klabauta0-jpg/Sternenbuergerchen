# Ruckeln beim Zoomen und Scrollen: Kartenstück-Wechsel (06.12.2026)

Quelle: Entscheidung des Dirigenten (Sitzung local_eb793485, vom Nutzer übertragen), Schritt 1 nach den [HUD-Spitzen](HUD_SPITZEN_EINSATZ_2026_12_06.md). Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

Beim Zoomen und Scrollen im Einsatz gibt es einzelne Bilder von 60–165 ms. Der Aufbau neuer Kartenstücke soll so verteilt werden, dass kein Bild das Zeitbudget sprengt.

## Ursache (gemessen)

Messung mit `karten_zoom_flecken_probe` (`SB_ZOOM_TIMING=1`): echte Kampagne, Aschental, Vulkan 1920×1080, gleiche Zoomschritte. Es gibt neue Teilzeiten in der Ansicht.

- **Bau der Stücke:** Er ist billig. Acht Stücke aus dem Zwischenspeicher brauchen 3–4 ms zusammen, das Budget von 4 ms je Bild hält.
- **Veröffentlichung:** Teuer ist `_publish_regional_chunks`. Sie läuft beim Wechsel des Stückbestands und kostet 20–103 ms in einem Bild.
- **Woher der Aufruf kommt:**
  - Beim Herauszoomen kommt er aus `_process`, wenn die letzten Stücke fertig sind.
  - Beim Hineinzoomen und Scrollen kommt er direkt aus dem Kamera- und Eingabeweg (`_request_regional_chunks`, wenn kein Stück fehlt). Diese Zeit tauchte deshalb bisher in keiner Teilzeit der Ansicht auf.
- **Anteile der Veröffentlichung:**

  | Teil | ms |
  |---|---|
  | `_cache_fow_overlay_regional_chunks`: Nebel-Render-Caches aller sichtbaren Stücke neu zusammenführen | 13–50 |
  | Start von `_rebuild_fog_of_war_visuals(true)`: Slot-Zuordnung aller Felder, neues MultiMesh | 7–25 |
  | Bestand und Zählwerte, Behalten/Freigeben, Anzeigen | 1–7 |

- **Fazit:** Fast die ganze Spitze ist Nebel-Overlay-Arbeit, die bei jedem Stückwechsel für alle sichtbaren Felder neu gemacht wird.

## Zustandsbesitz

- Die Ansicht besitzt Kartenstücke und Nebel-Darstellung wie bisher. Gameplay-Nebel, Sichtberechnung und Streaming-Entscheidung bleiben unverändert.
- Der Missionscontroller wird nicht berührt.

## Abstimmung

- Die Sitzung „Nebel als Decal“ ersetzt das Nebel-Overlay. Bevor der Overlay-Weg hier geändert wird, ist geklärt, ob ihr Decal diese Arbeit ohnehin beseitigt.
- Ergebnis (Dirigent, nach 0eff5aa26): Das Decal entfernt im Modus „bekanntes Gelände“ den Neustart von `_rebuild_fog_of_war_visuals` beim Stückwechsel. Das Zusammenführen in `_cache_fow_overlay_regional_chunks` bleibt bei diesem Task.

## Umfang und Nicht-Ziele

- Umfang:
  - Im Decal-Modus (`_is_fow_known_decal_mode()`) führt `_publish_regional_chunks` den Nebel-Zwischenspeicher nicht mehr zusammen. Es merkt nur den Stückbestand vor (`_fow_overlay_regional_merge_pending`). Das Decal liest diesen Zwischenspeicher nicht.
  - `_ensure_fow_overlay_regional_merge()` holt das Zusammenführen nach, sobald der MultiMesh-Weg ihn braucht: Wechsel aus dem Decal-Modus in `_rebuild_fog_of_war_visuals`, ausstehender Vollaufbau, Schnappschuss-Änderungen, Sicherheitsdecke und Delta-Anwendung. Nachgeholt werden nur Stücke, die noch einen Render-Zwischenspeicher haben.
  - Ein neuer Zwischenspeicher (`_install_fow_overlay_render_cache`) und das Leeren (`_clear_fow_overlay_runtime_cache`) verwerfen die Vormerkung.
  - Auf dem MultiMesh-Weg (unerforscht/schwarz, Rechteckkarten) bleibt das sofortige Zusammenführen unverändert.
  - Messpunkte nur bei eingeschalteter Bildzeit-Diagnose: Teilzeiten der Stückverarbeitung und der Veröffentlichung (`rc_*`, `_rc_publish_parts`).
- Nicht-Ziele:
  - keine Änderung an Sichtberechnung, Streaming-Entscheidung oder Stückgröße
  - keine Änderung am Decal selbst (gehört der Decal-Sitzung)
  - keine Absenkung von Grafikeinstellungen, kein Eingriff in den Missionscontroller

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md`, `docs/dev/performance_warning_gate.md`, `AGENTS.md` Abschnitt 5, [Kartenansicht im Einsatz](KARTENANSICHT_EINSATZ_2026_12_06.md).

## Akzeptanzkriterien

- [x] Beim Zoomen und Scrollen kein Bild mehr über 50 ms aus der Veröffentlichung der Kartenstücke (gleiche Szene, gleiche Zoomschritte).
- [x] Frame-ms p50/p95/max vorher und nachher je Phase belegt.
- [x] Nebel-Darstellung bleibt richtig: kein Aufblitzen, keine Lücke (`karten_ansicht_einsatz_verifier`, Nebel-Verifier, Bildvergleich).

## Betroffene Dateien

- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/tests/karten_zoom_flecken_probe.gd` (Teilzeiten, Pipeline-Zähler)
- `scripts/tests/kartenstuecke_nebel_merge_verifier.gd` (neu)

## Lokale Prüfung

- `kartenstuecke_nebel_merge_verifier` 10/0 (neu; mit `SB_GELAENDE_LANDSCHAFT=0`, Regionalkarte mit 12 Stücken):
  - Decal-Modus merkt nur vor, der Zwischenspeicher bleibt unverändert.
  - Der Wechsel auf den MultiMesh-Weg holt nach; das Ergebnis entspricht genau den Feldern der veröffentlichten Stücke.
  - Auf dem MultiMesh-Weg wird sofort zusammengeführt.
  - Leeren und Neuaufbau lassen keine veraltete Vormerkung stehen.
- Nachbarn:
  - `nebel_decal_verifier` 36/0
  - `karten_ansicht_einsatz_verifier` 36/0
  - `review7_fow_view_verifier` 30/0 und `review7_fow_moving_view_verifier` 38/0, beide mit eigenem Profil
  - `hud_spitzen_einsatz_verifier` 8/0
- `gm01_frontier_hex_fow_verifier` 47/1: Der rote Fall „Actual Hex edges are visible by default“ ist mit der unveränderten Ansicht ebenso rot, also vorbestehend und ohne Bezug zum Nebel.

## Messung

Lauf `karten_zoom_flecken_probe` (`SB_ZOOM_TIMING=1`, Variante „ist“): Vulkan 1920×1080, echte Kampagne bis zur Landung an der Absturzstelle, Rasten nach der Zeit gezählt. „Vorher“ ist die Ansicht von `main` 0eff5aa26 mit Nebel-Decal, nur mit Messpunkten; „nachher“ hat das verschobene Zusammenführen. Beide Läufe nutzen denselben vollständigen Importcache (siehe Risiken).

Frame-ms p50 / p95 / max:

| Phase | vorher | nachher |
|---|---|---|
| Ruhe | 2,7 / 6,8 / 42 | 2,7 / 9,8 / 54 |
| Zoom heraus | 5,2 / 13,8 / **72** | 5,3 / 14,7 / **39** |
| nach heraus | 5,1 / 12,0 / 22 | 5,2 / 12,7 / 30 |
| Zoom hinein | 2,8 / 10,1 / **68** | 3,0 / 10,2 / **31** |
| nach hinein | 2,1 / 4,9 / 19 | 2,2 / 6,5 / 19 |
| Scrollen rechts | 2,1 / 5,6 / 19 | 2,2 / 6,7 / 44 |
| Scrollen links | 2,1 / 5,4 / 30 | 2,2 / 6,7 / 22 |
| Scrollen weit | 3,6 / 11,1 / 30 | 3,7 / 11,5 / 36 |

Bilder über 50 ms beim Zoomen und Scrollen:

- vorher 2: 72 und 68 ms. Beide sind Veröffentlichungen, davon 41–49 ms `fow_cache` (Zusammenführen).
- nachher 0.

Lesart:

- Das Decal hat den Neustart der Nebel-Darstellung schon entfernt (`fow_rebuild_start` vorher 0,06 ms). Das Zusammenführen war danach der einzige große Rest; er fällt im Modus „bekanntes Gelände“ jetzt ganz weg.
- p50 und p95 bleiben im Rahmen der Streuung.
- Die Maxima der Ruhe- und Scrollphasen ohne Veröffentlichung (44–54 ms) streuen von Lauf zu Lauf; die Spitzen-Aufzeichnung hat in diesen Phasen kein Bild über 50 ms aus Kartenstücken.
- Bildvergleich vorher/nachher bei gleichen Zoomständen: 0,00 % abweichende Pixel nach dem Beruhigen. Im Bild 0,1 s nach dem Zoomen weichen 0,11 % ab, weil die Animation zeitlich leicht verschoben ist.

## Risiken / offene Punkte

- Der gemeinsame Importcache (Junction auf `basis-karte-rechteck`) kennt die neuen Symbole von `main` noch nicht: `haltung_*`, `ui_icons_render/*`, `crew_o`, `knopf_gesperrt`.
  - Die Probe lief damit nicht bis zur Landung durch. Das HUD lädt die fehlenden Symbole hunderte Male vergeblich, und das Entladen überschritt 30 s.
  - Für die Messung lief deshalb ein eigener Cache: eine Kopie mit Nachimport, wie in AGENTS.md für schreibende Importläufe vorgesehen.
  - Andere Sitzungen mit derselben Junction treffen das gleiche Problem. Das gehört zum Task „Saubere Builds“.

- Beim Hineinzoomen gibt es weitere lange Bilder ohne Veröffentlichung, mit wenig Skriptzeit und ohne Pipeline-Kompilierung (60–165 ms in einem früheren Lauf, im letzten seltener). Ihre Ursache ist noch offen: Physik holt bis zu 8 Takte nach, dazu kommt Freigabe-Arbeit. In den Läufen vom Abschluss (eigener Importcache) trat kein solches Bild mehr auf. Ein Teil dieser Bilder kam wahrscheinlich von fehlgeschlagenen Ladeversuchen des HUD. Es bleibt beobachtet.
