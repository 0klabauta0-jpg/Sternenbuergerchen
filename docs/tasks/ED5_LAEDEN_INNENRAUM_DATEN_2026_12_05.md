# ED5 Option 3, Einsatz-Teil: Innenraum-Datensätze für die fünf Polisa-Läden (05.12.2026)

Status: **umgesetzt mit Nacharbeit nach Prüfbefund, kopflos geprüft**. Branch `task/ed5-laeden-innenraum-20261205` (Basis `origin/main` `7909656d7`).
Entscheidung Björn zu ED5: „ED5 Option 3“ (`docs/tasks/EDITOR_REVIEW_BEFUNDE_2026_12_04.md`, Abschnitt „ED5: Beleg und
Optionen“). Der Editor-Teil (begehbare Bausteine geben ihre Felder frei) läuft parallel in einem eigenen Zweig; dieser Task
fasst `building_layout_authoring.gd`, `map_editor.gd`, `editor_polisa_bausteine_verifier.gd` und
`map_editor_asset_workflow_contract.md` nicht an.

## Ziel / Problem
Ein begehbarer Laden (`polisa_laden_infanterie`, `_ruestung`, `_technik`, `_versorgung`, `_fracht`) sperrt im Einsatz keine
Kachel. Wegfindung und Sicht laufen durch Wände und Theke. Ziel: Die Wände der Läden sperren im Einsatz Weg und Sicht, der
Eingang bleibt begehbar, Innenfelder bleiben begehbar (Kisten usw. können dort stehen).

## Ursache
`data/visual/gebaeude_innenraum.json` hat keinen Eintrag für die Ladenszenen (`res://scenes/terrain/editor_polisa/polisa_laden_*.tscn`).
`scripts/terrain/gebaeude_innenraum.gd` wirkt nur für Modelle mit Datensatz; die Läden setzen als begehbare Bausteine
(Katalogfeld `begehbar`) auch im Editor keine Kachelsperre.

## Bestand und Lücke im Datenformat
Ein Datensatz beschreibt heute ein Rechteck (`footprint_local_m`), einen Wandgürtel (`wall_inset`/`wall_outset`, global) und
eine Tür als **Linie** durch `door_local_m` in Richtung `door_normal_local`. Die Wandfelder sperren Weg und Sicht, Innen- und
Türfelder sind frei. Das reicht für die Läden nicht ganz:
1. **Türbreite.** Die Läden haben eine 4 Einheiten breite Öffnung (Layout `door_width` 4,0). Die Türlinie öffnet nur einen
   Feldstreifen; das Bild zeigt eine Öffnung von etwa vier Feldern.
2. **Einbauten.** Theke, Warenregale, Ständer, Rüstungsvitrinen und Frachtpaletten stehen im Raum. Das Format kennt keine
   Sperre im Inneren. In der Spielkarte Polisa (`art/polisar_r09_20261114/build_candidate.py`) sperren Wände **und** Möbel
   Weg und Sicht (jedes Feld, dessen Sechseck einen Körper überlappt: `walkable=false`, `blocks_los=true`).

**Kleinste Erweiterung (datengetrieben, keine Ladensonderlogik), Stand nach der Nacharbeit: „Wandmodus“**, nur für Einträge
mit `wall_thickness_local_m`:
- `wall_thickness_local_m`: Wände sind Bänder dieser Dicke um die Kante von `footprint_local_m` (Modellrahmen).
- `door_width_local_m`: Lücke im Band auf der Türseite, mittig um `door_local_m`.
- `blockers_local_m`: Einbauten als Rechtecke `[x_min, x_max, z_min, z_max]` im Modellrahmen.
- Regel (b) aus dem Prüfbefund: Jedes Feld, dessen Sechseck ein Band oder einen Einbau überlappt, wird Wand (Weg und Sicht
  gesperrt), wie in der Spielkarte Polisa. Danach werden Innen- und Türfelder ohne Weg von draußen (Start: Türfelder mit Mitte
  vor der Wandmitte) gesperrt, wie `shop_pockets` in der Polisa-Karte.
- Begründung für (b) statt (a): Zwei Nachbarfelder auf beiden Seiten eines 0,5 dicken Bands können es nicht beide verfehlen
  (das Band kreuzt die Verbindungslinie ihrer Mitten), unabhängig von Drehung und Rundung. Regel (a) hätte weiter an der
  Mitten-Einteilung gehangen. Dieselbe Überlappungsregel gilt schon für die Einbauten.
- Der Wandmodus **öffnet nichts** und kennt kein `closed`: Er setzt nur Wandfelder auf gesperrt. Innen-, Tür- und Zugangsfelder
  behalten die Kartenwerte.
Ohne `wall_thickness_local_m` läuft ein Eintrag durch den unveränderten Codepfad von `origin/main` (Lager & Werkstatt,
Home-Pod bytegleich, siehe Prüfung).

**Theke halbhoch?** Die Theke ist 0,9 Einheiten hoch (Figur etwa 0,52). Sie ist also nicht halbhoch; die Polisa-Karte sperrt
sie für Weg und Sicht. Diese Regel wird übernommen. Eine Sperre nur für Bewegung (Sicht frei) bräuchte ein weiteres Feld je
Einbau (`blocks_los: false`) und wird hier nicht gebaut.

## Zustandsbesitz
- Kartendaten (`TerrainMapData`, `place_presentation.props` mit Pfad, Mitte, Maßstab, Drehung): unverändert Eigentum der Karte.
- Kachelwerte im Einsatz: `TerrainRegistry`, gesetzt beim Laden über `outpost_structure_blocking.gd::apply_to_registry` →
  `gebaeude_innenraum.gd::apply_to_registry` (nur Laufzeit, die Karte bleibt). Kein neuer Besitzer, keine zweite Wahrheit.
- Maße: Datensatz in `gebaeude_innenraum.json`, abgeleitet aus dem Modell (siehe Durchführung).
- **Was das Registry bei Läden überschreibt (Wandmodus):** nur Wand- und Einbaufelder (und Innen-/Türfelder ohne Weg von
  draußen): `walkable=false`, `blocks_los=true`, `object_height` mindestens 3. `cover_value`, `object_type_id` und alle anderen
  Werte bleiben. **Nicht überschrieben:** Innen-, Tür- und Zugangsfelder. Kisten, Requisiten und Kartensperren dort bleiben,
  wie die Karte sie setzt (gesperrt, sichtblockierend, Deckung). Der Laden öffnet keine Kachel.
- Bei Einträgen ohne Wandmodus (Lager & Werkstatt, Home-Pod) unverändert: Innen-, Tür- und Zugangsfelder werden geöffnet,
  bei `closed` bleibt alles wie auf der Karte.

## Umfang
- Fünf Datensätze in `data/visual/gebaeude_innenraum.json`.
- Erweiterung `gebaeude_innenraum.gd::cells` um `door_width_local_m`, `blockers_local_m` und gesperrte Nischen.
- Verifier `gebaeude_innenraum_verifier.gd` um einen Ladenteil erweitern (Probekarte mit den fünf Läden, mehrere Drehungen und
  Maßstäbe, echter Weg über `building_layout_authoring.plan("place")`, Registry, Wegsuche, Sicht).
- Vertrag: `docs/dev/editor_building_authoring_contract.md` Abschnitt begehbare Bausteine um die Einsatzwirkung ergänzen.

## Nicht-Ziele
- Keine Änderung am Karteneditor (paralleler Zweig).
- Kein Dach-Ausblenden (die Läden haben kein Dach), keine Absenkung (`floor_local_m` bleibt 0).
- Keine Sperre nur für Bewegung (halbhohe Einbauten), keine Fenster-Durchsicht.
- Kein Umbau der Spielkarte Polisa.

## Relevante Contracts / Dokumente
- `docs/dev/editor_building_authoring_contract.md` (begehbare Bausteine)
- `docs/tasks/EDITOR_REVIEW_BEFUNDE_2026_12_04.md` (ED5), `docs/tasks/EDITOR_POLISA_BAUSTEINE_2026_12_01.md` (S5)
- `scripts/terrain/gebaeude_innenraum.gd` (Kopfkommentar N3), `art/polisa_bausteine_20261201/manifest.json`,
  `art/polisar_r09_20261114/layout.json`, `art/polisar_r09_20261114/build_candidate.py` (Sperrregel der Polisa-Karte)

## Akzeptanzkriterien
- Für jeden der fünf Läden, gesetzt über den Gebäudeplan auf einer ebenen Probekarte, bei allen 24 Drehungen (15°) mit Maßstab
  1,0 und bei 30/60/120/150° mit 0,5, 0,75, 1,024, 1,5 und 2,5 (Nacharbeit):
  - Orakel 1: kein Paar begehbarer Nachbarfelder über die Wandlinie außerhalb der Türlücke;
  - Orakel 2: eine Flutung von hinten bei gesperrter Türzone erreicht kein Innenfeld;
  - keine Sichtlinie von hinten, links oder rechts durch die Wand;
  - Weg von vorn durch die Tür ins Innere, sobald die Öffnung mindestens zwei Felder breit ist;
  - mindestens die Hälfte (Maßstab ≥ 1) bzw. ein Viertel des Innenraums begehbar, keine Nischen.
- Gegen das Modell (Höhenraster der Szene, Körper ab 0,3; bei 1,0 alle 30°, sonst jede Stellung):
  - Orakel 3: Jedes Feld, dessen Sechseck um 0,15 verkleinert einen Körper enthält, ist für Weg und Sicht gesperrt.
  - Orakel 4: Kein gesperrtes Feld ohne Körper im um 0,25 vergrößerten Sechseck grenzt an begehbaren Raum.
  - Die Orakel nutzen nicht die Einteilung von `gebaeude_innenraum.gd`. Die Mutationen „Einbau-Rechtecke 0,5 kleiner je Seite“
    und „1,0 größer“ machen sie rot.
- Kisten im Laden, an der Wand und vor der Tür bleiben gesperrt, sichtblockierend, Deckung 2 (`e2_kiste`).
- Mit Rampe unter einem Innenfeld oder zugestelltem Eingang meldet der Bericht kein `closed`. Die Wand sperrt trotzdem
  (Orakel 1 und 2, Sicht).
- Lager & Werkstatt und Home-Pod auf den Einsatzkarten unverändert: Die Registry ist Feld für Feld bytegleich zu `origin/main`,
  und alte Einträge liefern in vielen Stellungen dieselben Felder (Vergleichsprobe).
- Keine Einsatzkarte enthält heute einen Laden; Prüfung nennt das ausdrücklich.

## Betroffene Dateien
- `data/visual/gebaeude_innenraum.json`
- `scripts/terrain/gebaeude_innenraum.gd`
- `scripts/tests/gebaeude_innenraum_verifier.gd`
- `docs/dev/editor_building_authoring_contract.md`
- diese Task-Datei

## Lokale Prüfung
Erst rot (erweiterter Verifier am unveränderten Code/Daten), dann Daten/Code, dann grün. Nachbarn vorher/nachher:
`gebaeude_innenraum_verifier`, `gebaeude_dach_verifier`, `outpost_blocking_verifier`, `field_fixtures_verifier`,
`editor_polisa_bausteine_verifier`. Jeder Lauf mit eigenem `APPDATA` unter `%TEMP%\sb_innen_<nr>`.

## Durchführung, erste Fassung (05.12.2026, durch die Nacharbeit unten ersetzt, wo sie abweicht)
**Maßquellen.** Die Ladenszenen `scenes/terrain/editor_polisa/polisa_laden_*.tscn` wurden kopflos geladen und alle Dreiecke
in ein Höhenraster (0,1 Einheiten) übertragen (Wegwerfskript im Scratch, dieselbe Rasterung steckt jetzt im Verifier):
- Hülle aller fünf Modelle −8,3..8,3 (x, z), y −0,48..3,32 (Versorgung 2,22, Fracht 2,35). Wände auf allen vier Seiten
  über 0,5 hoch; auf der Türseite eine Lücke von etwa −1,9..1,9 (Türpfosten innen bei ±1,98). Das passt zu
  `layout.json` (Raum 16 × 16, Wände 0,5 dick auf der Kante, `door_width` 4,0) und zum Export (`export_laeden.py`:
  um die Raummitte zentriert, Godot z = Layout z). Daraus `footprint_local_m` [−8, 8, −8, 8], Tür bei ±8 auf der
  Türseite (`tuer_seite`: Infanterie/Rüstung/Technik `front` → +z, Versorgung `right` → +x, Fracht `left` → −x),
  `door_width_local_m` 4,0.
- Einbauten (Körper über 0,3 im Raum, ohne den Schilderbalken ab 2,7) als Rechtecke, auf 0,1 gerundet:
  Infanterie zwei Warenregale [−6,7..−2,6 / 2,5..6,7; z −6,4..−4,8], Ständer [x −7,4..−6,1; z −2,7..1,4],
  Theke [−6,6..−1,9; 3,9..5,3]. Technik gespiegelt. Rüstung drei Vitrinen als eine Reihe [−7,5..7,5; −7,1..−4,1],
  Theke [−6,9..−3,5; 4,1..5,5]. Versorgung Regale [−7,5..−3,4; −7,5..−6,0] und [−7,5..−3,4; −0,9..0,7], Ständer
  [−1,3..2,8; −7,5..−6,4], Theke [0,3..5,1; 3,5..4,9]. Fracht Paletten [−3,0..2,1; −6,9..−2,8] und [1,6..6,6; −0,4..3,7],
  Theke [−5,1..−1,1; 3,5..4,9]. Die Werte decken sich mit den `furniture`-Rechtecken in `layout.json` (± Rand der Modelle).
- `wall_inset`/`wall_outset` bleiben global 0,5: Innenfelder haben ihre Mitte mindestens 0,5 vor der Wandmitte (Wandfläche
  bei 7,75), Wandgürtel 7,5..8,5.

**Code.** `gebaeude_innenraum.gd::cells` liest optional `door_width_local_m` (Wandfelder in der Öffnung → Türfelder) und
ruft `_block_fittings`: Innenfelder, deren Sechseck ein Rechteck aus `blockers_local_m` überlappt (Fläche > 1e-6, im
Modellrahmen, also für jede Drehung und jeden Maßstab), werden Wand; danach werden Innenfelder ohne Weg zu einer Tür
Wand. Lädt nur beim Anwenden (Einsatzstart), kein Hotpath. Einträge ohne die neuen Felder laufen wie vorher.

**Daten.** Fünf Einträge in `data/visual/gebaeude_innenraum.json` (`model` = Szenenpfad wie in `place_presentation.props`),
ohne `roof_node` (die Läden haben kein Dach) und ohne `floor_local_m` (Deckplatte oben bei 0,02/0,032, Absenkung entfällt).

**Vertrag.** `editor_building_authoring_contract.md`: neuer Absatz zur Einsatzwirkung der Läden (eigener Absatz, damit der
parallele Editor-Zweig den Satz zum Bepinseln ändern kann, ohne Konflikt).

**Prüfung** (Godot 4.6.2 kopflos, `APPDATA` je Lauf unter `%TEMP%\sb_innen_<nr>`):
- `gebaeude_innenraum_verifier`: vor dem Task 195/0 (nur Einsatzkarten). Erweitert, am alten Code und alten Daten rot
  `passed=330 failed=270` (alle 270 Fehler bei den Läden: fehlender Datensatz, Sicht und Weg von hinten/links/rechts
  durch die Wand, offene Wandlinie, begehbare Felder auf Wand/Einbau; die 195 Kartenprüfungen grün), nach der Änderung `GEBAEUDE_INNENRAUM passed=600 failed=0` (Exit 0, keine Skriptfehler); davon 405
  Ladenprüfungen. Bestehende 195 Prüfungen der Einsatzkarten unverändert grün.
- Ergebnisse bei Maßstab 1,0: Türöffnung 3–5 Felder begehbar, Innenraum 160–210 von 247–261 Feldern begehbar, keine
  Nischen, kein Weg und keine Sicht von hinten oder von der Seite durch die Wand, kein begehbares Feld auf einem Körper
  des Modells. Maßstab 0,5: Öffnung 1–3 Felder, Innenraum 15–41 von 57–59 Feldern.
- Nachbarn vorher → nachher: `gebaeude_dach_verifier` 17/2 → 17/2, `outpost_blocking_verifier` 107/23 → 107/23 (jeweils
  dieselben FAIL-Zeilen, vorbestehend: Dach/Boden satellite_crash_site, Hüllen Müllers Farm/Shady Lab/Templanon),
  `field_fixtures_verifier` 129/0 → 129/0, `editor_polisa_bausteine_verifier` 99/0 → 99/0.
- Karten: keine Datei unter `maps/` enthält einen Polisa-Laden (Verifier-INFO „Karten mit Polisa-Laeden: 0“). Es gibt also
  keine Einheiten, Gegner oder Auftragsziele, die jetzt in gesperrten Feldern stehen.

## Nacharbeit nach Prüfbefund (05.12.2026)
Befunde der Prüfung (Probe `probe.gd`, gegen den Code geprüft und bestätigt):
1. Wandlücken: Das Wandband war genau ein Feld breit, bei Drehungen ≡ 0/30 mod 60 entschied die Rundung über eine Lücke.
2. Kisten verloren im Laden, an der Wand und vor der Tür ihre Sperre (Innen-, Tür- und Zugangsfelder wurden geöffnet).
3. `closed` (Rampe unter einem Innenfeld, zugestellter Eingang) ließ den Laden ganz offen.
4. Das Orakel der ersten Fassung leitete aus derselben Einteilung ab und blieb bei falschen Maßen grün.

**Code** (`gebaeude_innenraum.gd`): Der Wandmodus wird nur für Einträge mit `wall_thickness_local_m` genutzt (siehe „Bestand und
Lücke“). `cells()` verzweigt dafür in `_cells_walls()`; `apply_to_registry()` setzt dann nur Wandfelder. Der alte Codepfad ist
gegenüber `origin/main` unverändert. Die Zwischenstände `door_width`/`_block_fittings` der ersten Fassung sind entfernt.

**Daten** neu gemessen am Höhenraster der Szenen (Körper ab 0,3, Wegwerfskripte im Scratch):
- Türlücke Infanterie: Mitte 0,14, Breite 3,68. Ein 1,0 hohes Teil am linken Pfosten ragt bis −1,70, rechts liegt der Pfosten
  bei 1,98. Technik gespiegelt: Mitte −0,14, Breite 3,68. Rüstung, Versorgung und Fracht: Mitte 0, Breite 3,96.
- Ständer Infanterie [−6,9..−6,5; −2,5..1,3], Technik [6,5..6,9; −2,5..1,3]. Der 0,16 hohe Sockel daneben ist kein Körper.
- Versorgung Ständer [−1,1..2,7; −7,2..−6,8], Fracht Palette [−3,1..2,0; −6,9..−2,8].
- Übrige Einbauten wie gemessen, `wall_thickness_local_m` 0,5.

**Verifier** `gebaeude_innenraum_verifier.gd`:
- Stellungen und Orakel 1–4 wie in den Akzeptanzkriterien, dazu Szenarien `kisten`, `rampe`, `vor_tuer_zu` bei 0° und 60°.
- Laufzeit von über 30 min auf etwa 1,5 min: `BLOCKING.cell_size()` liest bei jedem Aufruf die Zuordnungsdatei. Der Wert
  wird jetzt einmal je Lauf gelesen.
- Toleranzen: Orakel 3 nutzt 0,15 (Raster 0,1 plus Rand der Dreiecks-Hüllquader). Orakel 4 nutzt 0,25: Das Wandband ist ein
  Rechteck ab 7,75, die Pfostenkante im Modell ist abgestuft (Leiste ab 7,8, Rahmen ab 7,9).

**Prüfung Nacharbeit** (Godot 4.6.2 kopflos, je Lauf eigenes `APPDATA` `%TEMP%\sb_innen_<nr>`):
- `gebaeude_innenraum_verifier`, Stand `HEAD` `675e5bcad` (erste Fassung) mit neuem Verifier rot: `passed=2403 failed=332`,
  Exit 1.
  - 144 Felder auf einem Modellkörper begehbar;
  - 46 gesperrte Felder ohne Körper am Raum;
  - 34 Kisten verlieren ihre Sperre;
  - `vor_tuer_zu` 10 × 6 und `rampe` 8 × 6 Fehler (Bericht `closed`, Weg, Flutung und Sicht durch die Wand).
  - Paare über die Wandlinie meldete Orakel 1 an diesem Stand bei keiner der geprüften Stellungen.
  - Die 195 Kartenprüfungen sind grün.
- Nach der Nacharbeit: `GEBAEUDE_INNENRAUM passed=2715 failed=0`, Exit 0, keine Skriptfehler.
- Mutationen der Einbau-Rechtecke: 0,5 kleiner je Seite ergibt `passed=2565 failed=150` (Orakel 3); 1,0 größer ergibt
  `passed=2519 failed=196` (Orakel 4: 150, Innenanteil: 46).
- Vergleich alt gegen neu (`vergleich_alt_neu.gd` im Scratch, alte Datei `origin/main` `7909656d7`): Exit 0. Registry nach `apply_to_registry` mit vollem `to_dict` je Feld:
  - satellite_crash_site, windbruch_outpost, trade_outpost und fortified_outpost je 131072 Felder, 0 abweichend;
  - Ground_Mission02 16384 Felder, 0 abweichend.
  - Alte Einträge (Lager & Werkstatt, Home-Pod) in 288 Stellungen (24 Drehungen × 0,5/0,75/1,0/1,024/2,0/8,0): `cells()`
    0 abweichend.
- Nachbarn nach der Nacharbeit:
  - `gebaeude_dach_verifier` 17/2, Exit 1;
  - `outpost_blocking_verifier` 107/23, Exit 1;
  - in beiden dieselben FAIL-Zeilen wie vor dem Task (vorbestehend);
  - `field_fixtures_verifier` 129/0, Exit 0;
  - `editor_polisa_bausteine_verifier` 99/0, Exit 0;
  - keine Skriptfehler.

## Risiken / offene Punkte
**offen:**
- **Editor zeigt mehr freie Innenfelder als der Einsatz.** Der Editor-Zweig (`inner_hull`/`owns_reserved_grid`) zeigt 13–87
  Felder als freien Innenraum, die im Einsatz gesperrt sind, z. B. Fracht 0° × 1,0: 87. Der Editor sollte
  `blockers_local_m` lesen; der Koordinator zieht das nach dem Merge nach.
- **Maßstab 0,25 ist praktisch unbrauchbar** (Öffnung unter einem Feld). Bei 0,5 ist die Öffnung 1,84–1,98 Felder breit:
  - je nach Drehung zu (0,5 bei 60°/120° vorn, bei 30°/150° an der Seite);
  - der Raum ist dann ganz gesperrt (Innen- und Türfelder ohne Weg von draußen);
  - sonst sind 14–32 von 59 Innenfeldern begehbar.
  - Erst ab etwa 0,55 ist die Öffnung zwei Felder breit.
- **Native Wegsuche wird für die Läden nicht geprüft** (nur GDScript-Wegsuche auf denselben Registry-Werten). Kosten der
  Einteilung einmal beim Laden: etwa 7 ms je Laden bei 1,0 und 40 ms bei 2,5 (Messung der Prüfung).
- **Lager & Werkstatt (latent):** Der alte Wandgürtel-Pfad hat dieselbe Rundungsschwäche (Band ein Feld breit, Mitten-Regel).
  Er bleibt bewusst unverändert, damit die Einsatzkarten bytegleich bleiben. Eine Umstellung auf den Wandmodus wäre ein
  eigener Task mit Kartenvergleich.
- **Theke sperrt auch die Sicht** (Polisa-Regel). Eine halbhohe Sperre bräuchte ein eigenes Feld je Einbau.
- **Fenster.** Die Seiten- und Vorderwände haben Glas; sie sperren die Sicht wie in der Polisa-Karte.
- **Platzierte Objekte unter Wand oder Einbau** stehen im Einsatz auf einem gesperrten Feld. Ob der Editor-Zweig das beim
  Setzen verhindert, ist mit ihm abzustimmen.
- **Nur kopflos geprüft**, kein Bildbeleg (Laden im Einsatz mit Figuren an Wand und Tür).
- Der Vergleich alter Einträge meldet bei 0,5/0,75 `Rect2 size is negative` aus dem alten Pfad: Der Innenrand ist dort
  kleiner als der Wandabstand. Das steht so auch auf `origin/main`, alt und neu sind gleich, keine Einsatzkarte ist
  betroffen.
- Dach-Prüfer: Stünde ein Laden auf einer Einsatzkarte, würde `gebaeude_dach_verifier` „Gebaeude mit Dach-Knoten“ gegen alle
  Innenraum-Einträge zählen; Läden haben kein Dach. Heute ohne Wirkung (keine Karte mit Laden).
