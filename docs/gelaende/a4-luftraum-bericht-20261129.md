# A4 Luftraum und Hänger (29.11.2026)

Zweig `task/gelaende-a4-luftraum-20261129` (auf A4-Stand bb03c22cb), Baum spielrunde-tanker, nicht gepusht. Bearbeiter Luftraum (Sonnet). Kürzel lr3–lr6 (lr1 und lr2 waren aus einem älteren Lauf schon benutzt, siehe Protokoll).

## Ergebnis zuerst
- **Befund 1 (Luftraum): alter Fehler, aber erst durch den Umzug des Satelliten spürbar. Repariert, klein (eine Datei).** Der lokale Luftraum über einer Bodenkarte (`atmosphere:<Ort>`) kannte nur Offsetzellen 0..511 × 0..255. Die regionalen Karten (512×256) liegen aber um den Ursprung herum: Offset x −170..341, y −108..147. **61 % aller Felder der Satelliten-Karte lagen außerhalb des Luftraums.** Start von Hand, Kreisen, CAS, Angriffsbefehl und Ankunft im Kreisen wurden dort abgelehnt. Jetzt gilt für `atmosphere:` eine weite äußere Schranke; die echte Kartengrenze setzt weiter das Gelände (`map_edge`). Neue Probe `luftraum_satellit_probe` 50/0 (vorher 30/10).
- **Befund 2 (Hänger `campaign_casualty_player_boarding_verifier`): kein Hänger und kein Fehler des A4-Standes.** Der Prüfer ist von Natur aus sehr langsam (er wartet in Echtzeit bis zu 420 s, bis der Liegende „kritisch“ wird; ganzer Lauf rund 20 Minuten). Das einzige Rot, „TIMEOUT … actual mission instance exists“, kommt **auch auf main** (f45da88c9) vor und hängt an der Auslastung des Rechners (Kartenvorbereitung hat ein festes Zeitlimit von 180 s). Siehe unten.

## Befund 1 im Einzelnen

### Alt oder neu?
- **Alt.** `scripts/core/space_area_grid.gd`, `scripts/mission/orbit_approach_layout.gd` und `scripts/tactical/space_navigation_resolver.gd` sind auf main (f45da88c9, davor cf70c47fe) und im A4-Stand Zeichen für Zeichen gleich (`git diff origin/main HEAD` leer). Die Kartendatei hat auf main dieselbe Ausdehnung: gleiche Zahlen (Offset x −170..341, y −108..147, 50 616 von 131 072 Feldern im Luftraum). Das 512×256-Rechteck ab Offset 0 stammt aus den Bahn-Anflugkarten (`orbit_approach_layout.gd` `MAP_SIZE`); `contains` wendet es auch auf `atmosphere:`-Gebiete an (Zeile 32 vor der Reparatur).
- **Neu wirksam durch Schritt 3b.** Auf main liegt der Einsatzpunkt/Satellit bei Zelle (18, 38), Offset (37, 38): im Luftraum. Nach 3b liegt er bei Zelle (-86, 6), Offset (-83, 6): außerhalb. Das Wrack (111, −40) hat Offset (91, −40): außerhalb (Zeile negativ). Das Landepad (7, 11) / Offset (12, 11) und `trade_service` (38, −8) / Offset (34, −8): Pad innen, Handelsdienst außerhalb (Zeile negativ). Gegnerlager `spawn_bravo` liegt jetzt bei (−62, −18): außerhalb.

### Welche Karten sind betroffen? (Anteil der Felder außerhalb des alten Luftraums)
| Karte | Offset x | Offset y | außerhalb |
|---|---|---|---|
| satellite_crash_site | −170..341 | −108..147 | 61 % |
| trade_outpost | −170..341 | −108..147 | 61 % |
| fortified_outpost | −170..341 | −108..147 | 61 % |
| windbruch_outpost | −200..311 | −90..165 | 60 % |
| homebase_frontier_exploration | −45..98 | −30..67 | 40 % |
| schaukasten_gelaende | −125..185 | −183..174 | 68 % (Schaukasten, kein Einsatzort) |
| Ground_Mission02_128x128, station_outpost_192x192 | ab 0 | ab 0 | 0 % |

Die Zahlen kommen aus `luftraum_satellit_probe` Teil 1 (alle Felder der Karte durch `space_area_grid.contains` gejagt).

### Was ging wo nicht? (Probe Teil 2, vor der Reparatur)
Fünf Orte, je Start von Hand, Angriffsbefehl im Schweben (Luftschlag), CAS-Kreisen mit Feuer, Ankunft im Kreisen. Aufbau wie `air_cas_role_verifier` (Attrappen-Mission), um den Zellenversatz des Ortes verschoben (neuer Parameter `shift` in `_build`).
- Kontrolle (10,10) und Pad (7,11): alles ging.
- Plateau Nr. 19 (−32,22), Satellit (−86,6), Wrack (111,−40): **Start von Hand** `occupied_or_invalid_footprint`, **CAS-Kreisen** `circle_off_map`, **Ankunft im Kreisen** `occupied_or_invalid_footprint` (der Controller meldet dann „Kreisen nicht möglich … das Schiff landet“). Der Angriffsbefehl im Schweben wurde dort gar nicht erst erreicht (kein Start).
- Nach der Reparatur: alle fünf Orte gleich, 50/0.

### Ursache und Reparatur
- Ursache: `scripts/core/space_area_grid.gd` `contains`, lokaler Zweig: `ORBIT.contains_local_cell(GRID.to_offset(cell))` = `Rect2i(0,0,512,256)`. Für `atmosphere:`-Gebiete ist das falsch.
- Reparatur (nur diese Datei): neue Konstanten `ATMOSPHERE_PREFIX` und `ATMOSPHERE_BOUNDS := Rect2i(-1024,-1024,3072,2048)`; für Kennungen `atmosphere:*` gilt diese Schranke. Die Bahn-Anflugkarte (`orbit_approach:*`), die Station und das strategische Raster bleiben wie sie waren (Probe prüft das).
- Warum das sicher ist: In der Luft bleibt die echte Kartengrenze erhalten. Beim Einsetzen prüft `_begin_air_sortie` jede Rumpfzelle gegen das Gelände (`map_edge`), und bei jeder Bewegung in `simulation_root.gd` (~Zeile 2322) `_air_support_cells_on_map` (jede überstrichene Zelle muss ein Kartenfeld sein). Die Schranke ist nur ein äußerer Rahmen, damit keine absurden Zellen durchrutschen.
- Kosten, falls falsch: wäre ein Flug ohne Gelände-Prüfung möglich (Feind-Flugzeug anderer Art), könnte er weiter hinaus als bisher; die Schranke fängt ab ±1024 ab. Speicherformat, Mehrspieler-Befehle und Natives sind nicht berührt (keine neue Form der Daten, nur mehr gültige Zellen).
- Nicht angefasst: `root_receipt_checkpoint.gd` (prüft `ORBIT.contains_local_cell` nur für Raumkampf-Befehle der Bahn-Karten).

## Befund 2 im Einzelnen
- Prüfer: `scripts/tests/campaign_casualty_player_boarding_verifier.gd` (erbt von `playtest_l03_right_click_boarding_verifier`). Sie öffnet vier echte Einsätze nacheinander (Satellitenbergung auf der Satelliten-Karte), PB0–PB5, PB6, PB7, PB8. In **PB4** wartet er bis zu 420 s Echtzeit, bis der Liegende „kritisch“ ist (Verbluten in Stufen bis 390 s). Das Protokoll zeigt dann minutenlang `L03DIAG PB4 phase=start t=…` – das ist das Warten, kein Hänger.
- Lauf auf main (Baum tutorial, losgelöst auf f45da88c9, Kürzel lr5, Zeitlimit 2700 s): **189 bestanden, 2 rot** nach 1258 s. Die beiden Rot-Zeilen: „TIMEOUT satellite_recovery actual mission instance exists“ (der **erste** Einsatz kam nie zustande, deshalb fielen PB0–PB5 aus) und die Folgezeile „PB Aufbau: gelandeter Kampagneneinsatz steht“. Die Einsätze 2–4 (PB6–PB8) liefen grün.
- Auf dem A4-Stand (Baum tanker): zwei Anfangsläufe (lr2 mit ~8 Minuten, auf der Kartenseite wie lr3 auf main identisch weit gekommen: Landung in ~2 Minuten, PB0–PB4 grün, dann Warten in PB4; beide von mir bei 477 s/462 s abgebrochen, um den Baum für die Prüfläufe freizugeben) und ein voller Lauf lr6: **247 bestanden, 0 rot** in 1070 s. Der A4-Stand besteht den Prüfer also vollständig; die Zahl der Prüfungen ist höher als auf main (247 gegen 189), weil dort der erste Einsatz ausfiel.
- **Gleiche Meldung „actual mission instance exists“ also auch auf main.** Die A4-4-Meldung „hing 14 min vor der Landung“ ist damit nicht durch die Gelände-Commits erklärt. Plausible Ursache (belegt am Schwesterprüfer): Die Kartenvorbereitung beim Anflug (`meta_layer_flow.gd` `_finish_space_approach`, `TERRAIN_PREPARATION_TIMEOUT_MSEC` = 180 000 ms, wortgleich auf main) bricht mit `preparation_timeout` ab, wenn der Rechner ausgelastet ist. Im Lauf lr4 der Erstsortie-Probe sah ich genau das: `preparation_timeout`, 1357 von 2161 Stücken in 180 s, bei gleichzeitigen Läufen anderer Bäume. Derselbe Prüfer lief danach allein-ish grün (lr6: Erstsortie 56/0, air_arrival_circle 166/0; lr4 hatte 96/1 und 28/1 jeweils mit TIMEOUT in der Warteschleife).
- Nicht belegt: ob die Landschaft (Ladezeit etwa doppelt, siehe Protokoll 16:12) das Limit schneller reißt als auf main. Das ist Sache des Ladezeit-Bearbeiters; eine Bisektion über die Gelände-Commits war nicht nötig, weil der Fehler auch auf main auftritt.
- Empfehlung: Prüfer nie parallel zu anderen schweren Läufen starten; für diesen Prüfer Zeitlimit mindestens 2700 s.

## Prüfer
Import 0 Fehlerzeilen (Wegwerf-APPDATA). Nach der Reparatur (Baum tanker):
- luftraum_satellit_probe 50/0 (neu; vorher 30/10), air_cas_role_verifier 144/0, air_role_circle_verifier 172/0, air_defense_massif_route_verifier 76/0, air_sortie_checkpoint_verifier 249/0, air_shootdown_verifier 209/0.
- air_arrival_circle_verifier 166/0 (lr6; im ersten Lauf lr4 96/1 durch TIMEOUT „short real quantum reaches destination orbit“ bei Last, wiederholt grün).
- campaign_first_sortie_player_path_probe 56/0 (lr6; im ersten Lauf lr4 28/1: `preparation_timeout`, bei Last, wiederholt grün).
- campaign_casualty_player_boarding_verifier **247/0** (lr6, 1070 s, A4-Stand mit Reparatur, alle vier Einsätze grün). Auf main im Vergleich 189/2 (lr5, 1258 s, erster Einsatz mit TIMEOUT).

## Geänderte Dateien
- `scripts/core/space_area_grid.gd` (Reparatur)
- `scripts/tests/luftraum_satellit_probe.gd` (neu)
- `scripts/tests/air_cas_role_verifier.gd` (`_build` bekommt `shift`, Vorgabe 0, übrige Fälle unverändert)
- diese Datei
