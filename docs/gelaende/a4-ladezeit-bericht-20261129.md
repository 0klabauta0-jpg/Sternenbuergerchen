# A4: Ladezeit der Landschaft (Bericht, 29.11.2026)

Zweig `task/gelaende-a4-ladezeit-20261129` (Baum spielrunde-basis-main, auf bb03c22cb), Commits 8cb165f2c (Code) und 2f1d32e02 (Pruefer/Proben), nicht gepusht. Controller, Karten, eingefrorene Daten, Speicherformat nicht angefasst; kein natives C++.

## Ergebnis
Satelliten-Karte, Fenster 1280x720, vsync aus, Aufnahmeprobe `gelaende_a4_capture_probe.gd`. Bjoerns Spiel lief nicht.

| | vorher an (bb03c22cb, 2 Laeufe) | nachher an (2 Laeufe) | nachher aus (Hexmodus) | nachher an, `SB_GELAENDE_FAEDEN=0` |
|---|---|---|---|---|
| configure_from_map | 10,2 / 9,8 s | 9,2 / 9,1 s | 5,9 s | 13,0 s |
| Einschwingen Zoom 34 | 5,5 / 5,8 s | 1,6 / 1,7 s | 1,5 s | 6,9 s |
| Bildzeit beim Einschwingen Zoom 34 (p95 / max) | nicht gemessen (Probe hatte das noch nicht; ohne Faeden gleicher Last 85-116 / 107-505 ms) | 30 / 44-47 ms | 19 / 43 ms | 85 / 107 ms |
| Einschwingen Zoom 120 | 4,7 / 5,0 s (ein Bild) | 0,43 / 0,47 s (ein Bild 0,58-0,62 s) | 1,4 s | 6,5 s |
| Bildzeit danach Zoom 34 (Mittel / p95) | 4,5 / 5,2 und 4,9 / 7,4 ms | 4,9 / 6,3 und 4,7 / 6,2 ms | 3,1 / 3,7 ms | 4,1 / 5,3 ms |
| Bildzeit danach Zoom 120 (Mittel / p95) | 4,2 / 4,7 und 4,7 / 8,2 ms | 4,2 / 5,4 und 4,0 / 4,2 ms | 4,0 / 4,2 ms | 4,2 / 5,9 ms |
| Karte laden (Parsen, unveraendert) | 3,7 / 3,7 s | 4,8 / 4,9 s | 4,7 s | 5,1 s |

Last: vorher (16:28) lief ein fremder kopfloser Godot-Pruefer; nachher (18:14) kein anderer Godot-Prozess, aber der Rechner war insgesamt langsamer (das unveraenderte Karte-Laden dauerte 4,8 statt 3,7 s, also rund 1,3-fach). Schalter aus vorher 4,8 s / 1,1 s / 1,3 s, nachher 5,9 s / 1,5 s / 1,4 s – im Verhaeltnis zum Karte-Laden gleich; im Ablauf "aus" ist ausser Zaehlern nichts geaendert.

Ziel (1,5-fach "ohne Landschaft"): Zoom 34 (1,7 gegen 1,5 s) und Zoom 120 (0,45 gegen 1,4 s) erreicht. configure 9,1 s im selben Lauf gegen 5,9 s aus = 1,55-fach, die Vorgabe "<= ~8 s" ist bei dieser Last knapp nicht erreicht (auf die Last von vorher umgerechnet etwa 7 s, das ist geschaetzt, nicht gemessen). Die p95-Bildzeit beim Einschwingen ist von rund 85-116 ms auf 30 ms gesunken, aber noch hoeher als im Hexmodus (19 ms).

## Wo die Zeit hinging (Profil, `get_load_profile()` der Ansicht, Lauf vorher lz2)
- configure 9,9 s = Vorspann 2,2 s (auch ohne Landschaft) + Landschaft einrichten 2,3 s (Hoehenfeld backen 1,5 s, davon massif_layout 0,33 s; Kulisse-Plan 0,16 s) + 182 Anfangsstuecke 4,7 s (Netz 2,6 s, Hex-Teile 1,3 s, Geroell 0,7 s).
- Einschwingen Zoom 34: 110 neue Stuecke, je Bild eins (Netz 13-33 ms), dazu Kulisse: 90 Modelle mindestens eins je Bild (das erste 0,35 s durch Laden der GLB) und Ringbloecke (Kulisse je Bild zusammen 3,9 s, davon Modelle 1,0 s, Rest Ring – Lauf lz12, schon mit Netzen im Faden).
- Zoom 120: Uebersicht der ganzen Karte 4,6 s in einem Bild.
- Hex-Saeulen/Klippen werden mit Landschaft schon nicht gebaut (Doppelarbeit nicht gefunden); `terrain_connectivity`/`massif_layout.for_registry` laufen nicht in configure_from_map.

## Was geaendert ist
1. Netz-Arrays der Ladestuecke im WorkerThreadPool (Anfangsausschnitt, Nachladen naechste zuerst, Stufenwechsel nah/standard); ArrayMesh/Knoten nur im Hauptfaden. Region-Zwischenspeicher mit Mutex, REGION_CACHE 160 -> 384. Wichtig: niedrige Prioritaet (rund 5 Faeden). Mit allen 16 Faeden wurde jeder Netzbau rund 13-mal langsamer und der Hauptfaden mit (gemessen), Gewinn fast null.
2. Uebersicht je Block im Pool; nach dem Einschwingen im Hintergrund vorgerechnet (nur ohne Nebel des Krieges, sonst gibt es keine Uebersicht).
3. Ringbloecke im Pool (Rechnung aus `build_block` herausgeloest), Kulisse-Modelle per `ResourceLoader.load_threaded_request`, Dreieckszahl aus den Laengen statt `surface_get_arrays`.
4. Kulissenmodell wartet ein Bild, wenn dasselbe Bild schon ein Ladestueck gebaut hat (gegen Ruckler).
5. Feldmitten-Hoehe zwischengespeichert (`cell_top_height`, gleicher Wert wie vorher), Kantenschleife beim Backen ohne Listen je Feld.
6. Kartenvorbereitung (Anflug): Regionen der naechsten 64 Stuecke im Hintergrund.
7. `SB_GELAENDE_FAEDEN=0` = alles im Hauptfaden (Vergleich/Notfall).

Nicht in Faeden: Geroellpunkte. Im Faden gerechnet wich die Steingroesse in Einzelfaellen in der letzten Binaerstelle (double) ab, Ursache nicht gefunden (Rundungsart der Faeden geprueft: gleich). Deshalb bleiben Geroell und Feldmitten-Hoehen im Hauptfaden; die Netz-Arrays (float32) waren in allen Pruefungen bitgleich.

## Kartenvorbereitung (Nachfrage Luftraum-Pruefung; Limit `TERRAIN_PREPARATION_TIMEOUT_MSEC = 180000` nicht geaendert)
Neue Probe `gelaende_ladezeit_vorbereitung_probe.gd` (kopflos, wie meta_layer_flow: `configure_terrain_resource_prefill`, 2161 Stuecke):

| | Zeit bis fertig | davon configure | Bilder | je Stueck |
|---|---|---|---|---|
| Schalter aus (lz23) | 39,1 s | 7,7 s | 1744 | 14,5 ms |
| an, vor Regionen im Hintergrund (lz24) | 39,5 s | 11,6 s | 2160 | 12,9 ms |
| an, Faeden aus (= Ablauf wie vorher, lz26) | 42,5 s | 10,4 s | 2159 | 14,8 ms |
| an, nachher (lz25) | 28,7 s | 8,9 s | 1458 | 9,1 ms |

Mit Landschaft ist die Vorbereitung jetzt rund ein Drittel schneller als vorher und schneller als ohne Landschaft; der Abstand zum 180-s-Limit waechst entsprechend (kopflos rund 6-fach Luft; im Spiel kommen die Bildzeiten des laufenden Spiels dazu, je Bild hoechstens 2 Stuecke). In einem Lauf der Erstsortie mit Landschaft vor Schritt 6 und bevor der Ring in der Vorbereitung abgeschaltet war (lz22) hing die Probe bei 2125/2161 Stuecken an ihrer eigenen Bildgrenze (pf=9000, 28/1); nach Schritt 6 lief sie 56/0 (lz28).

## Pruefer (Endstand, Import 0 Fehlerzeilen)
lz27: `landscape_mesh_determinism_verifier` 16/0 (neu), `landscape_kulisse_verifier` 48/0, `landscape_surface_placement_verifier` 27/0, `satellite_massif_verifier` 15/0, `massif_rules_verifier` 73/0, `schaukasten_hoehe_verifier` 39/0, `landscape_height_verifier` 22/0, `campaign_first_sortie_player_path_probe` Schalter aus 56/0; lz28: Erstsortie Schalter an 56/0.

`landscape_mesh_determinism_verifier`: Pruefsummen von 409 Detailnetzen (Stufe 4 und 8), 241 Uebersichtsstuecken und dem Geroell von 241 Stuecken gleich wie auf bb03c22cb (Werte im Pruefer); dieselben Netze aus Faeden gleich; Uebersichtsbloecke aus Faeden = seriell zusammengesetzt; Ringbloecke aus Faeden = seriell; im Spielweg (Anfang, Zoom 34, Zoom 12) alle 241 gebauten Netze und 196 Geroellsaetze gleich der seriellen Rechnung, Vorrechnung 290-mal benutzt.

## Offen
- configure mit Landschaft rund 3 s ueber "aus": Hoehenfeld backen 2,0 s (Kacheln 0,4, massif_layout 0,6, Rand/Schuttfuss 0,3, Kanten 0,6-0,7), Hex-Teile und Geroell der 182 Anfangsstuecke im Hauptfaden (zusammen rund 1,7 s). Naechster Schritt waere das Backen im Faden parallel zum Vorspann oder die Kantenrechnung weiter beschleunigen.
- Zoom 120 hat beim ersten Herauszoomen noch ein langes Bild (0,6 s), wenn die Hintergrundrechnung noch nicht fertig ist (in der Probe 0,5 s Warten).
- Ursache der Abweichung im Faden beim Geroell nicht gefunden.
- Kürzel lz1-lz29 verbraucht (lz7, lz8, lz10 fuer eine voruebergehende Gleitkomma-Probe, wieder geloescht).
