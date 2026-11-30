# RF P3 · Ersten Wechsel auf die Geländeübersicht ohne blockierendes Warten (30.11.2026)

Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md`, Paket P3. Zweig `task/rf-p1-p3-gelaende-20261130` (auf P1, gleiche Datei, sequenziell). Bearbeiter: Subagent (Opus).

## Ziel / Problem
Beim ersten Herauszoomen auf die Übersicht (Kamera ≥ `REGIONAL_OVERVIEW_MIN_SIZE` 84, ohne Kriegsnebel) ruft `_set_regional_overview(true)` → `_build_landscape_overview` auf und wartet mit `overview_wait` auf die gesamte Pool-Rechnung der Übersicht (157 Blocknetze der Satellitenkarte) und baut danach alle Netze im selben Bild. Läuft die Hintergrundrechnung (`_landscape_start_overview_job`, nach dem Einschwingen gestartet) noch, entsteht ein einzelnes langes Bild.

## Ursache
`_build_landscape_overview` ist synchron: `overview_wait` (blockierend) + `overview_finish` (alle `ArrayMesh` + Knoten in einem Bild).

## Umsetzung
- `_set_regional_overview(true)` mit Landschaft: solange die Übersicht nicht vollständig übernommen ist (`_landscape_overview_built`), wird nur `_landscape_overview_pump()` aufgerufen und `true` zurückgegeben – der bisherige gültige Ausschnitt bleibt sichtbar, es werden keine Ladestücke für den großen Zoom angefordert.
- `_landscape_overview_pump()` (auch je Bild aus `_process`, nur solange die Übersicht gewünscht ist): startet die Rechnung, falls keine läuft; fragt `overview_ready` ab (kein Warten); übernimmt dann je Bild höchstens `OVERVIEW_ADOPT_BUDGET_USEC` (4 ms) Netze in einen **verborgenen** Übersichtsknoten (gleiche Reihenfolge, Namen und Daten wie bisher `overview_finish`). Erst wenn alle Netze da sind, schaltet `_set_regional_overview` um.
- Zurückzoomen während der Übernahme: Übersicht nicht mehr gewünscht → Übernahme pausiert, Rechnung läuft weiter, Teilknoten bleibt verborgen; beim nächsten Herauszoomen geht es dort weiter.
- Kartenwechsel: `render_map` setzt Knoten und `_landscape_overview_built` zurück, der alte Job wird wie bisher über `_landscape_discard_all_prep` verworfen (stale, abgeholt).
- Kriegsnebel: `_regional_overview_requested()` ist mit Nebel immer falsch – keine Übernahme, kein Umschalten; ein schon fertiger Knoten bleibt verborgen.

## Umfang / Nicht-Ziele
- Geändert: `scripts/terrain/terrain_map_3d_view.gd` (Übersichtspfad). Hexmodus-Übersicht ohne Landschaft unverändert.
- Nicht: Inhalt der Übersicht (Netzdaten), Hintergrundstart, Ladestücke, Kulisse.

## Contracts / Dokumente
`docs/gelaende/a4-ladezeit-bericht-20261129.md` (historischer Messpunkt erstes Herauszoomen 0,58–0,62 s im Fenster), `docs/ARCHITECTURE.md` (Dirty/Budget statt Komplettaufbau je Bild).

## Akzeptanz
1. Erster Übergang: kein Einzelbild mit Warten auf die Gesamtrechnung; Übernahme ≤ ~4 ms je Bild plus ein Netz.
2. Während die Übersicht rechnet, bleibt der gültige Ausschnitt sichtbar.
3. Rasches Heraus-/Zurückzoomen, Kartenwechsel bei laufendem Job: korrekte, vollständige Übersicht, gleiche Prüfsumme.
4. Kriegsnebel aktiv: Übersicht nie sichtbar.
5. Prüfsumme der Übersichtsnetze gleich wie vorher; `landscape_mesh_determinism_verifier` grün.

## Betroffene Dateien
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/tests/rf_p3_uebersicht_zoom_probe.gd` (Probe/Prüfer, im Messcommit von P1 angelegt)

## Pflichtnachweis Zustandsbesitz
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| P3 (Commit siehe unten) | Herauszoomen in der Missionsansicht → Übersichtsnetze der Landschaft (reine Darstellung) | `TerrainMap3DView` → unverändert `TerrainMap3DView` | keiner – der Fix betrifft Geländeansicht/Anflugvorbereitung | Kamera-/Zoomeingaben wie bisher | `rf_p3_uebersicht_zoom_probe` (erster Übergang, rasch, Kartenwechsel, Nebel, Prüfsumme) |

## Lokale Prüfung und Ergebnisse (eigene Messungen 30.11.2026)
**Szenario:** `rf_p3_uebersicht_zoom_probe.gd`, kopflos (`--headless`), Satellitenkarte, `SB_GELAENDE_LANDSCHAFT=1`, Fäden an, Live-Ansicht `configure_from_map`, Kriegsnebel aus, Fokus am Landepad (wie A4-Probe). Zoom 34 einschwingen lassen, dann sofort Zoom 120 („erster Übergang, kalt“ – die Hintergrundrechnung der Übersicht lief in allen Wiederholungen noch). 3 Wiederholungen je Lauf mit jeweils neuer Ansicht; danach 120 Bilder eingeschwungen bei Zoom 120. Bildzeit = Abstand zweier `process_frame` (kopflos Grundtakt ~6,9 ms, keine GPU-Zeit). Rechnerlast: wie P1, parallel laufende Godot-Prozesse anderer Pakete (8–10 laut `tasklist`). Historischer A4-Wert (Fenster, 1280×720, andere Last): erstes Herauszoomen 0,58–0,62 s – nicht direkt vergleichbar mit den kopflosen Zahlen unten.

| Messgröße | Vorher (P1-Messcommit `9565dfa4d`, importiert, 15:57) | Nachher (P3, 18:56) |
|---|---|---|
| Erster Übergang: längstes Bild | Median 1 313 ms (1 310 / 1 313 / 1 330), davon `overview_wait` 1 288–1 310 ms | Median 6,9 ms (6,9 / 6,9 / 7,7) |
| Erster Übergang: bis Übersicht sichtbar | 1 Bild (1,31–1,33 s) | 1,25–1,32 s über 181–191 Bilder, Ausschnitt bleibt sichtbar |
| Übernahme der Netze | im selben Bild | 5 Bilder, max. 4,2 ms je Bild (zusammen 19,3–19,6 ms) |
| Eingeschwungen Zoom 120, p95 | 6,91 ms (alle 3) | 6,91 / 7,29 / 6,91 ms |
| Rasch heraus/zurück (6 Wechsel) | längstes Bild 1 297 ms | 6,9 ms |
| Prüfsumme Übersichtsnetze (157 Netze) | `724bba9a912e0bfc` | `724bba9a912e0bfc` (gleich) |

**Prüfungen (Probe zugleich Prüfer, `RF_P3_ZOOM_RESULT passed=12 failed=0`, vorher wie nachher 12/0):** Übersicht wird sichtbar; Prüfsumme in allen Wiederholungen gleich; nach raschem Heraus-/Zurückzoomen keine Übersicht beim Zurückzoomen und danach vollständige, gleiche Übersicht; Kartenwechsel (`configure_from_map` mit neu geladener Karte) bei laufender Rechnung → neue Übersicht vollständig und gleich; Kriegsnebel aktiv (`unexplored_blackout`) → Übersicht nie sichtbar (240 Bilder), auch nicht eine schon fertige nach erneutem Herauszoomen. `landscape_mesh_determinism_verifier`: 16/0 (18:57).

## Risiken / offene Punkte
- Bis die Rechnung fertig ist (kalt ~1,3 s), zeigt Zoom 120 nur den bisher geladenen Ausschnitt (Rand leer bzw. Kulisse). Das ist die geforderte Variante „gültigen Ausschnitt weiter anzeigen“; ein Ladehinweis wird nicht eingeblendet.
- Mit `SB_GELAENDE_FAEDEN=0` rechnet `overview_begin` weiterhin synchron (Notfallmodus, wie vorher); nur die Übernahme ist budgetiert.
- Nur kopflos gemessen; die Netzerzeugung mit echtem Renderer (GPU-Upload) kann je Netz teurer sein – das Budget greift nach jedem Netz, ein Netz ist der kleinste Schritt.
- Aufnahmeproben `gelaende_l0_measure_probe`/`gelaende_l1_capture_probe` lesen die Sichtbarkeit der Übersicht sofort nach dem Zoom; sie brauchen jetzt einige Bilder Wartezeit (nicht geändert, keine Prüfer).
