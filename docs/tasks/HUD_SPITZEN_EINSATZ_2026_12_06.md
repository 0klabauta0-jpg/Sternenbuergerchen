# HUD-Spitzen im Einsatz: Texte nur bei Änderung neu bauen (06.12.2026)

Quelle: Entscheidung des Dirigenten (Sitzung local_eb793485, vom Nutzer übertragen), Vorschlag b) aus der [Messung zur Einsatzkarte](KARTENANSICHT_EINSATZ_2026_12_06.md). Branch `claude/mystifying-khorana-9edb3d`.

## Ziel / Problem

Im Einsatz ruckelt das Spiel etwa einmal je Sekunde mit 80–110 ms, auch in Ruhe. Diese Spitzen sollen verschwinden.

Die Texte im HUD werden nur noch neu gebaut und gesetzt, wenn sich ihr Wert ändert. Dazu dienen ein Dirty-Flag oder der Vergleich mit dem letzten Wert. Der Baum wird nicht neu aufgebaut.

## Ursache

Die Spitzen entstehen nicht beim Setzen der Labels. Die Labels laufen schon über `_set_mission_label_text_delta` und werden nur bei geändertem Text gesetzt. Der Strategietext hat bereits eine Signatur.

Gemessen in der echten Kampagne (Aschental, nach der Landung, Nebel „bekanntes Gelände“):

- **Leichter Durchlauf** (alle 0,35 s): 16–36 ms. Er liegt im `_process` des Controllers.
- **Schwere Aufgaben** über `UpdateManager.refresh_hud`, je eine pro Bild: `primary_secondary` 28–60 ms, `craft` 0,1 ms, `world_status` **64–120 ms**, `cards` 1–3 ms.
- **Fast jede Spitze über 50 ms** fällt auf das Bild mit `world_status`. In diesen Bilden braucht der eigene `_process` des Controllers unter 1 ms.
- **Ursache innerhalb von `world_status`:** `_refresh_world_overlays` 60–111 ms. Davon entfallen 66–108 ms auf `sync_mission_drop_visual_state` → `TerrainMap3DView.set_mission_drop_visual_state`.
- **Warum dort jede Sekunde neu gebaut wird:** Bei aktivem Nebel gibt `_can_update_drop_visual_motion` für jedes Schiff `false` zurück, das kein eigenes Schiff im Flug ist. Das betrifft also auch das gelandete Landungsschiff. Darum lief jede Sekunde `_rebuild_drop_visuals()`: Schiffsmodelle, Landezonen-Marken und Schilder wurden verworfen und neu gebaut. Das geschah auch bei völlig unverändertem Auftrag.

## Zustandsbesitz

- Der Missionscontroller (`mission_tactical_sandbox_controller.gd`) bleibt in Zustand und Besitz unverändert. Er bekommt nur Messpunkte in `_refresh_world_overlays`, die bloß bei eingeschalteter Bildzeit-Diagnose laufen.
- Die 3D-Ansicht besitzt ihre Schiffsknoten wie bisher. Neu ist ein Vergleichsschlüssel (`_drop_visual_rebuild_key`). Er ist ein reiner Anzeige-Cache und keine zweite Wahrheit; Gameplay liest ihn nie.
- Die vorgemerkte größere Aufteilung des Controllers beginnt hier nicht; sie folgt erst nach bestätigter Spielbarkeit.

## Umfang und Nicht-Ziele

- Umfang: In `set_mission_drop_visual_state` wird der Schlüssel aus der statischen Signatur, der Lage jedes Schiffs, der Nebelzulassung (`_build_drop_fow_admission_signature`), dem Nebelmodus und dem Team gebildet.
  - Ist der Schlüssel unverändert und stehen die Knoten noch, wird nicht neu gebaut. Die Luftbewegung gilt dann als „gesehen“, damit `_air_motion_prune` nichts verwirft.
  - Ein Nebelwechsel baut wie bisher `set_fog_of_war_state` selbst neu. `render_map` setzt den Schlüssel zurück.
  - Dazu kommen die Zähler `drop_visual_payload_rebuild_count` und `drop_visual_rebuild_skip_count` in `get_render_snapshot()`.
- Nicht-Ziele:
  - keine Änderung an Stil, Theme oder Knotenstruktur; das gehört dem UI-Baukasten (Paket 3)
  - keine Aufteilung des Controllers
  - keine Änderung an Simulation, Befehlen oder Kampfregeln
  - keine Absenkung von Grafikeinstellungen

## Relevante Contracts / Dokumente

`docs/ARCHITECTURE.md` (UI liest, Simulation besitzt), `docs/dev/performance_warning_gate.md`, `AGENTS.md` Abschnitt 5 (Hotpath).

## Akzeptanzkriterien

- [x] In Ruhe keine Bildzeit-Spitzen über 50 ms mehr aus dem periodischen HUD (gleiche Szene wie die Messung).
- [x] Frame-ms p50/p95/max vorher und nachher in Ruhe und beim Zoomen belegt.
- [x] Ändert sich ein angezeigter Wert (Schiffslage, Zustand, Nebelzulassung), baut die Ansicht beim nächsten Auftrag neu.
- [ ] `mission_hud_o10_verifier`, Befehlsleisten-Prüfer und `karten_ansicht_einsatz_verifier` bleiben grün.

## Betroffene Dateien

- `scripts/terrain/terrain_map_3d_view.gd` (Neuaufbau nur bei Änderung)
- `scripts/tests/mission_tactical_sandbox_controller.gd` (nur Messpunkte)
- `scripts/tests/hud_spitzen_einsatz_verifier.gd` (neu)
- `scripts/tests/karten_zoom_flecken_probe.gd` (Spitzen-Profil mit Aufgaben je Bild; Zoomrasten zeitfest statt bildratenabhängig)

## Lokale Prüfung

(wird nach der Umsetzung ergänzt)

## Messung

Lauf `karten_zoom_flecken_probe`, gerendert mit Vulkan in 1920×1080, echte Kampagne bis zur Landung in Aschental. „Vorher“ ist die unveränderte Ansicht von `main` 3a49dedd3, „nachher“ die mit Fix.

**Spitzen-Profil** (`SB_ZOOM_BISECT=1 SB_ZOOM_HUDPROF=1`, 8 s Ruhe, Bilder über 50 ms):

| | Spitzen | max |
|---|---|---|
| vorher | 12 bzw. 27 (zwei Läufe) | 117 bzw. 191 ms |
| nachher | 1 (ohne HUD-Aufgabe im Bild) | 65 ms |

**Frame-ms p50 / p95 / max** (`SB_ZOOM_TIMING=1`, Variante „ist“, gleiche Zoomstufen in beiden Läufen):

| Phase | vorher | nachher |
|---|---|---|
| Ruhe | 3,3 / 8,0 / 71 | 3,5 / 13,1 / 47 |
| Zoom heraus | 13,5 / 42 / 92 | 17,8 / 47 / 91 |
| nach heraus | 12,6 / 51 / 122 | 15,7 / 35 / 150 |
| Zoom hinein | 6,4 / 26 / 138 | 8,3 / 31 / 165 |
| nach hinein | 2,6 / 10,7 / 83 | 2,7 / 10,6 / 33 |
| Scrollen rechts | 3,5 / 16,8 / 112 | 2,8 / 15,5 / 33 |
| Scrollen links | 3,0 / 22,6 / 135 | 3,3 / 19,7 / 63 |
| Scrollen weit | 10,0 / 39,6 / 97 | 10,1 / 37,0 / 61 |

Lesart:

- In allen Phasen ohne Kartenstück-Aufbau fällt das Maximum deutlich, von 71–135 ms auf 33–63 ms.
- Die Zoomphasen bestimmt weiter der Aufbau neuer Kartenstücke (50–100 ms je Bild, siehe Kartenansicht-Task). Dort liegen die Werte im Rahmen der Streuung.
- Die Ruhe-Phase dauert nur 2 s. Ob eine Sekundenspitze hineinfällt, ist Zufall; das 8-s-Profil oben ist der direkte Beleg.
- Im ersten Zeitlauf zoomten die Läufe verschieden weit, weil Rasten bei langsamen Bildern ausfielen. Die Probe zählt Rasten jetzt nach der Zeit, die Tabelle stammt aus dem zweiten Lauf.

## Risiken / offene Punkte

- Ein Vergleichsschlüssel, der eine Eingabe vergisst, ließe die Schiffsanzeige veralten. Der Schlüssel enthält deshalb alles, wovon `_rebuild_drop_visuals` abhängt: die vorhandene statische Signatur, die Lagen, die Nebelzulassung, den Nebelmodus und das Team. Der Verifier ändert Lage, Nebel und Karte gezielt.
- **Noch offen (eigener Schritt):**
  - Der leichte Durchlauf braucht 16–36 ms alle 0,35 s. Die größten Teile sind Truppen- und Phasenpanel mit 6–8 ms und das Bauen der Befehlstexte mit 7–9 ms.
  - Die Aufgabe `primary_secondary` braucht 28–60 ms einmal je Sekunde.
  - Beides liegt meist unter 50 ms, ist aber spürbar.
  - Abhilfe: Texte nur bei geänderten Eingaben bauen, über Signaturen wie beim Strategietext. Das berührt viele Bau-Funktionen im Controller. Deshalb erst nach diesem Schritt und abgestimmt mit der vorgemerkten Aufteilung.
- Die Fehler im Lauf zu `crew_m`/`crew_n` und `panzerplatte/knopf_gesperrt.svg` kommen aus dem gemeinsamen Importcache, nicht von dieser Änderung.
