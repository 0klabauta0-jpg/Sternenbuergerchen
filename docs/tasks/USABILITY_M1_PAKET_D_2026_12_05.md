# Usability Mission 1, Paket D: Einsatz-Lesbarkeit (2026-12-05)

Umsetzung aus [USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md](USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md), Befunde D4, D5, D6, D9 und die Porträts aus D8. D7 und die Sternkarten-Legende aus D8 gehören zu Paket A (Sternkarte) und sind hier nicht Umfang.

## Ziel / Problem
- D4: Figuren und Weltbeschriftung im Einsatz zu klein; fünf Mausradrasten änderten den Zoom angeblich nur um etwa 7 %.
- D5: Randzeiger nennt „FT1 · 6308 m" für wenige Schritte; Wert steigt beim Annähern an das Schiff. Kamera folgt dem Trupp nicht.
- D6: Ladebildschirm schwarz mit Fremdschrift, bleibt bei „0 %", Fenster reagiert 15–20 s nicht.
- D8 (Porträts): Anja Voss und Tomas Ibarra wirken in den Basislisten gleich.
- D9: Statuszeile „Anja Voss geht zum Datenterminal" bleibt stehen, obwohl „Besatzung am Datenterminal" gilt.
- Zusatz (Nutzerwunsch über die dirigierende Sitzung, 05.12.): Die Auftragskarte „Daten sichern" im Einsatz verdeckt die Sicht. „Das muss mindestens verschiebbar sein. Tendenziell würde ich das irgendwo nach rechts packen."

## Ursachen (aus Code ableitbar, gemessen)
- D4: Im Kampagneneinsatz „Satellitenbergung" startet die Kamera bei Größe 60 (Deckel `START_FIT_MAX_SIZE` des Start-Einpassens, Grenze 120), im Testeinsatz bei 22. Weltbeschriftung ist `Label3D` mit festem `pixel_size` und schrumpft linear mit der Kameragröße: eine 18er-Schrift misst bei 60 rechnerisch 4,8 px, bei 120 etwa 2,4 px; Figuren bei 120 etwa 11 px (passt zum Befund 10–12 px nach Herauszoomen). Das Mausrad zoomt in beiden Einsätzen je Raste um Faktor 1,2: fünf Rasten 60 → 24,1 (Kampagne) und 22 → 8,8 (Testeinsatz), also −60 %. Die gemeldeten 7 % sind nicht nachstellbar; `mission_map_camera_controller._unhandled_input` ignoriert das Rad, solange der Zeiger über einem Bedienfeld liegt (Hypothese).
- D5: `scripts/ui/mission_shell_hud.gd` (`_refresh_situation`) schrieb den Abstand in 2D-Weltpixeln (Isometrie, ein Hexfeld = 128 px) mit „m" dahinter. Bezugspunkt ist die Bildmitte; läuft der Trupp aus der stehenden Kamera heraus, wächst der Wert zu Recht, nur die Einheit war falsch. Gemessen: 2778 Weltpixel wurden als „2791 m" angezeigt, richtig sind etwa 35 m.
- D6: `scripts/ui/scene_loading_service.gd` baut das Ladebild mit fest kodiertem Schwarzblau `0.03,0.04,0.07` und Standardschrift. `ResourceLoader.load_threaded_get_status` meldet für `meta_layer_test.tscn` bis zum Ende des Ladens 0 (gemessen 7,7 s bei „0 %").
- D6 Einfrieren (nur gemessen, nicht umgebaut): Nach „Szene geladen" blockiert der Hauptfaden 5,6–7,0 s am Stück: etwa 2 s Instanzieren der Basis-Szene bis `Basis _ready Beginn`, dann 3,5–4,4 s `homebase_screen._ready` bis `Basis _ready Ende` (Zeilen `[ladezeit]`). Das ist das „reagiert nicht"; es liegt im synchronen Aufbau der Basis, nicht im Ladedienst.
- D8: Kein Zuordnungsfehler. Basisliste (`explorable_homebase` → `homebase_screen._get_profile_portrait_path` → `PortraitIdentityCatalog.resolve_path`) liefert für Anja `char_portrait_004` (Bogen `crew_a`) und für Tomas über seinen Altpfad `char_portrait_014` (Bogen `crew_d`). Bei 48 px wirken beide durch gleiche Uniform, Farbgebung und Ausschnitt sehr ähnlich (Bildbeleg). Ein neues Bild wurde nicht erzeugt.
- D9: Die stehende Zeile ist `_status` in `scripts/ui/polisa_station_screen.gd:399` (letzte Vorgangsmeldung, wird nicht geleert); `AdminTerminalStatus` darüber folgt dem Zustand richtig. Die Datei gehört Paket A.

## Umfang und Änderungen
- D5 `scripts/terrain/terrain_map_3d_view.gd`: neue Lesefunktion `world_distance_metres(a, b)` (Bodenabstand über die vorhandene Welt→3D-Abbildung geteilt durch `FIELD_ASSET_SCALE.UNITS_PER_METER`, denselben Feldmaßstab wie die Figuren).
- D5 `scripts/ui/mission_shell_hud.gd`: Randzeiger nennen Meter über diese Funktion; der Zielzeiger misst ab dem gewählten Trupp statt ab der Bildmitte. Ein Linksklick auf Randzeiger oder Schild holt die Kamera: Trupp über den vorhandenen Weg `_on_fireteam_group_pressed` (wie Klick auf die Truppkarte: auswählen und `focus_world_position`), Ziel über `focus_world_position`. Kein Dauerfolgen. Das Loslassen des Klicks geht nicht an die Karte.
- D6 `scripts/ui/scene_loading_service.gd`: Ladebild in Spielpalette (`UiTokens.INK`, `TEXT`, `TEXT_MUTED`, Balken `SURFACE_1`/`LINE`/`TEAL`, Titel Barlow Condensed, Text Barlow). Solange der Lader 0 meldet, rückt eine Zeitschätzung vor (Halbwert 4 s, höchstens 85 % von 90 %); der echte Wert gewinnt, sobald er größer ist. Vor dem blockierenden Wechsel wird ein Bild mit „– Spielwelt wird aufgebaut …" gezeichnet (Zwischenphase `build`, ein Bild).
- D4 `scripts/terrain/terrain_map_3d_view.gd`: Mindestschrift für Weltbeschriftung. Schilder aus `_add_label3d` merken ihre Grundgröße (nach dem Aufrufer, der teils ein eigenes `pixel_size` setzt) und wachsen ab Kameragröße 18 mit `camera_size / 18`; eine 18er-Schrift bleibt bei 1080 Zeilen um 16 px. Neu gesetzt nur, wenn sich die Kameragröße ändert (in `_update_camera_transform`, Vergleich mit dem zuletzt angewandten Faktor), nicht je Bild. Zoomgrenzen und Schritt unverändert.
- Zusatz `scripts/ui/mission_context_cursor.gd` (Karte `SatelliteDataFeedback`): Standardplatz rechts unter Dropship- und Einsatzzielkarte, aus deren Bildschirmrechtecken berechnet, unter der Kopfzeile. Neue Kopfleiste „⠿ Auftrag" (`ObjectiveDragHandle`, Mauszeiger „Verschieben") zum Ziehen. Die gezogene Position steht in der statischen Variable `objective_user_position` und gilt damit für die ganze Sitzung, auch im nächsten Einsatz; bei jedem Platzieren wird sie ins sichtbare Fenster und unter die Kopfzeile geklemmt. Kartentext unverändert (vereinheitlicht Paket A, B5).

## Zustandsbesitz
Unverändert. Alle Änderungen sind Anzeige oder vorhandene Auswahl-/Kamerabefehle. Die Meterumrechnung ist eine reine Lesefunktion der Darstellung; HUD, Ladedienst und Kamera speichern keinen Spielzustand.

## Nicht-Ziele
- Kein Umbau des Basisaufbaus gegen das Einfrieren (eigener Leistungs-Task).
- Kein automatisches Kamerafolgen, kein Randzeiger für das Auftragsziel der Kampagne (vorgemerkt).
- Keine Änderung an Sternkarte, Polisa-Bildschirm, Hinweisen, Hauptmenü, Truppchips, Befehlsvertrag, Schiffsdetail, Basis-Operationen.

## Relevante Contracts / Dokumente
- `docs/dev/ui_native_design_contract.md` (Palette R4, Nachweis, mindestens 13 px)
- `docs/dev/hex_tactical_runtime_contract.md` (Skala als Leseparameter des Darstellungsowners)
- `AGENTS.md` §5 (keine per-frame-Rebuilds; der Randzeiger rechnet im vorhandenen 0,1-s-Takt)

## Akzeptanzkriterien
- D5: Randzeiger nennt Meter im Feldmaßstab (Prüfer: 36 m statt 2791 m bei 2778 Weltpixeln); Klick auf den Zeiger bringt den Trupp ins Bild. — erledigt
- D6: Ladebild in Spielpalette und Spielschrift; vor dem Szenenwechsel mindestens drei verschiedene Fortschrittswerte unter 90 %. — erledigt; Einfrieren gemessen und benannt
- D8 Porträts: beide Personen haben in der Basisliste verschiedene Porträts. — belegt, keine Änderung nötig
- D4: Weltbeschriftung (18) bei Kameragröße 60 und bei der weitesten Stufe mindestens 13 px (Prüfer: 4,8 → 15,9 px); Mausrad zoomt deutlich, nächste Stufe zeigt Figuren groß. — erledigt
- Zusatz Auftragskarte: Standardplatz rechts ohne Überdeckung von HUD-Karten und Kopfzeile (1920×1080 und 1280×720), Ziehen an der Kopfleiste verschiebt, Position bleibt für die Sitzung, Position außerhalb wird ins Fenster geklemmt. — erledigt
- D9: an Paket A übergeben (`polisa_station_screen.gd:399`)

## Betroffene Dateien
- `scripts/terrain/terrain_map_3d_view.gd`
- `scripts/ui/mission_shell_hud.gd`
- `scripts/ui/scene_loading_service.gd`
- `scripts/ui/mission_context_cursor.gd`
- Bildbelege `docs/qa/usability_m1_paket_d_20261205/`
- neu: `scripts/tests/usability_m1_paket_d_verifier.gd`, `scripts/tests/usability_m1_ladebild_probe.gd`, `scripts/tests/usability_m1_einsatz_capture_probe.gd`

## Nachtrag E4-Rest (Bitte der dirigierenden Sitzung, nach Paket E)
Paket E blendet beim Stationsbesuch `polisa_visit` die Kampfknöpfe aus, die Tasten 2 (Halten), 3 (Flanke) und 4 (Nehmen) gaben aber weiter Befehle. `mission_tactical_sandbox_controller.gd` prüft jetzt in `_unhandled_input` mit `_is_station_blocked_order_key` dasselbe Szenarioflag (`mission_a5_hud_layout.PEACEFUL_STATION_SCENARIOS`, nur im Kampagnen-Einzelspiel) und verschluckt diese drei Tasten. Taste 1 (Bewegen) und die Schiffsleiste (eigene Tastenbelegung, vorher behandelt) bleiben. Zustandsbesitz unverändert: keine neue Wahrheit, nur eine Eingabesperre aus vorhandener Missionskennung.
Prüfer: `usability_m1_paket_d_verifier -- e4tasten` vorher 2/5 (Tasten 2, 3, 4 gaben DEFEND, FLANK, TAKE), nachher 5/5; `usability_e346_verifier` 16/0, `mission_hud_o10_verifier` grün.

## Lokale Prüfung
Importcache im Worktree vollständig erzeugt (`--import`, 0 Fehler); unversionierte Texturen (Figuren, Frachtcontainer, Requisiten), die auch im Hauptcheckout nur lokal liegen, für die Bildläufe lokal ergänzt und nicht eingecheckt.

| Prüfer | vorher | nachher |
|---|---|---|
| `usability_m1_paket_d_verifier` (neu; D5, D4, Auftragskarte) | D5 3/7, D4 2/4, Karte 4/10 | 23/23, sichtbar 1920×1080 |
| `usability_m1_ladebild_probe` (neu, sichtbar) | 2/5 | 5/5 |
| `usability_m1_einsatz_capture_probe` (neu, Kampagnenweg, Messung) | – | 35/0 kopflos; sichtbar läuft die Vorlage am Anflug in die Zeitgrenze |
| `mission_hud_o10_verifier` | 294/298 (2× Randpfeil-Abstand, 2× Funkknopf) | 298/298 |
| `scene_loading_service_20261127_verifier` | – | 25/25 |
| `scene_loading_busy_20261128_verifier` | 23/24 | 23/24 (vorbestehend: „Nach gescheitertem Fortsetzen ist das Hauptmenue die aktuelle Szene", gegen Ausgangsstand geprüft) |
| `review_loading_draw_wait_verifier` | – | Exit 0 |
| `campaign_first_sortie_player_path_probe` | – | 54/0 (vor D4/Karte), Abschlusslauf siehe Status |
| `satellite_carried_chip_sortie_verifier` | – | Kartenprüfungen grün; 6 Fehler beim Hochladen in der Heimatbasis (Hochladen seit 01.12. auf Polisa), nicht gegen Ausgangsstand gegengeprüft |

Die Funkknopf-Fehler in o10 kamen vom unvollständigen Importcache (SVG-Symbole), nicht vom Code.

Bildbelege ohne `--headless` unter `docs/qa/usability_m1_paket_d_20261205/`, alle auf weiße/pinke Flächen gesichtet:
- `d6_ladebild_vorher_1920x1080.png`, `d6_ladebild_nachher_1920x1080.png`
- `d5_randzeiger_meter_1920x1080.png` (BLUE · 36 m, GOLD · 36 m)
- `d4_beschriftung_kameragroesse60_1920x1080.png` (Kameragröße wie Kampagnenstart), `d4_einsatz_testkarte_start_1920x1080.png`
- `auftragskarte_rechts_1920x1080.png`, `auftragskarte_rechts_1280x720.png`
- `d8_basis_personenliste_1920x1080.png`, `d8_personenliste_ausschnitt.png`

Strukturell (Prüfer) statt im Bild: Klick auf den Randzeiger, Ziehen der Karte, Klemmen, Kampagnen-Kameragrößen (kopflos).

## Risiken / offene Punkte
- D4 Bildbeleg stammt aus dem Testeinsatz `mission_reactivity_test` bei Kameragröße 60; der sichtbare Kampagnenweg läuft in der Vorlage `campaign_five_actual_sorties_verifier` am Anflug in die Zeitgrenze (sichtbar langsamer als kopflos). Die Kampagnen-Kamerawerte sind kopflos gemessen.
- D4: Figuren bleiben beim Kampagnenstart (Größe 60) etwa 25 px hoch; ein engerer Start (`START_FIT_MAX_SIZE`) wäre eine Gestaltungsentscheidung mit Ladekosten und ist nicht Teil.
- D4: Die gemeldeten 7 % je fünf Rasten sind nicht nachgestellt; Hypothese Zeiger über Bedienfeld.
- D4: Skalierte Schilder können bei weitem Zoom einander überlappen; Labels außerhalb von `_add_label3d` (z. B. Polisa-Raumbeschriftung, eigene Label3D-Erzeuger) sind nicht erfasst.
- D5: Randzeiger für das Auftragsziel der Kampagne und dauerhaftes Kamerafolgen sind nicht umgesetzt (vorgemerkt, Paket F „Kamera zum Trupp"). Vorhandene Wege: Klick auf Randzeiger oder Truppkarte, Taste T („Ordnen", ordnet zusätzlich den Plan).
- D6: Das Einfrieren (5,6–7,0 s nach „Szene geladen": Instanzieren der Basis etwa 2 s, `homebase_screen._ready` 3,5–4,4 s) bleibt; die Anzeige zeigt in dieser Zeit „– Spielwelt wird aufgebaut …". Umbau als eigener Leistungs-Task.
- D6: Die Zeitschätzung ist eine Schätzung, kein gemessener Fortschritt.
- D7 und Sternkarten-Legende (D8) offen, gehören Paket A. D9 an Paket A übergeben (`polisa_station_screen.gd:399`); das Vorschaubild „Aschental" der Sternkarte (D9, zweiter Satz) ebenfalls Paket A.
- D8: Bei 48 px wirken beide Porträts ähnlich (gleiche Uniform und Farbwelt). Ob ein anderer Bildausschnitt oder ein anderes Katalogporträt gewünscht ist, entscheidet der Nutzer.
