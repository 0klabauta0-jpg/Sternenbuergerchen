# ED5 Option 3, Einsatz-Teil: Innenraum-Datensätze für die fünf Polisa-Läden (05.12.2026)

Status: **umgesetzt, kopflos geprüft**. Branch `task/ed5-laeden-innenraum-20261205` (Basis `origin/main` `7909656d7`).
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

**Kleinste Erweiterung (datengetrieben, keine Ladensonderlogik):**
- optional `door_width_local_m`: Wandfelder auf der Türseite, deren Lage entlang der Wand innerhalb der Öffnung liegt (halbe
  Breite minus `wall_inset`, damit das Sechseck die Wandstücke daneben nicht schneidet), werden Türfelder.
- optional `blockers_local_m`: Liste von Rechtecken `[x_min, x_max, z_min, z_max]` im Modellrahmen. Innenfelder, deren
  Sechseck ein solches Rechteck überlappt, werden gesperrt wie Wandfelder (Weg und Sicht), wie in der Spielkarte Polisa.
- Innenfelder, die von der Tür aus nicht mehr erreichbar sind (Nische zwischen Einbau und Wand), werden ebenfalls gesperrt
  (wie `shop_pockets` in der Polisa-Karte), damit keine unerreichbaren begehbaren Felder entstehen.
Ohne diese Felder verhält sich ein Datensatz wie bisher (Lager & Werkstatt, Home-Pod unverändert).

**Theke halbhoch?** Die Theke ist 0,9 Einheiten hoch (Figur etwa 0,52). Sie ist also nicht halbhoch; die Polisa-Karte sperrt
sie für Weg und Sicht. Diese Regel wird übernommen. Eine Sperre nur für Bewegung (Sicht frei) bräuchte ein weiteres Feld je
Einbau (`blocks_los: false`) und wird hier nicht gebaut.

## Zustandsbesitz
- Kartendaten (`TerrainMapData`, `place_presentation.props` mit Pfad, Mitte, Maßstab, Drehung): unverändert Eigentum der Karte.
- Kachelwerte im Einsatz: `TerrainRegistry`, gesetzt beim Laden über `outpost_structure_blocking.gd::apply_to_registry` →
  `gebaeude_innenraum.gd::apply_to_registry` (nur Laufzeit, die Karte bleibt). Kein neuer Besitzer, keine zweite Wahrheit.
- Maße: Datensatz in `gebaeude_innenraum.json`, abgeleitet aus dem Modell (siehe Durchführung).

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
- Für jeden der fünf Läden, gesetzt über den Gebäudeplan auf einer ebenen Probekarte, bei 0°, 90°, 15° und 225° sowie Maßstab
  1,0 und 0,5: Wandfelder sperren Weg und Sicht; Türfelder und Innenfelder sind begehbar und sichtfrei; ein Weg von außen
  führt durch die Tür ins Innere (GDScript und, falls geladen, native Wegsuche); kein Weg und keine Sichtlinie von der Seite
  durch die Wand; die Öffnung ist mehr als ein Feld breit (bei Maßstab 1,0).
- Einbauten sperren ihre Felder; alle verbleibenden Innenfelder sind von der Tür aus erreichbar; mindestens die Hälfte der
  Innenfläche bleibt begehbar.
- Lager & Werkstatt und Home-Pod auf den Einsatzkarten unverändert (bestehende Prüfungen grün, gleiche Zahlen).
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

## Durchführung (05.12.2026)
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

## Risiken / offene Punkte
- **Geschlossener Laden ist durchlässig.** Findet `apply_to_registry` vor der Tür keinen freien Boden, liegt der Laden
  nicht auf einer Stufe (Rampe, Höhenstufe unter Wand/Tür) oder führt die Tür nur in eine Nische, setzt es nichts
  (`closed`). Andere Innenräume bleiben dann über die Karte gesperrt; ein Laden sperrt auf der Karte nichts und wäre dann ganz
  offen. Der Editor lehnt das Setzen eines begehbaren Bausteins auf unebenem Grund heute nicht ab. Vorschlag: Editor prüft
  beim Setzen dieselben Bedingungen oder `closed` sperrt bei Einträgen mit Einbauten die Wandfelder trotzdem.
- **Theke sperrt auch die Sicht** (Polisa-Regel). Eine halbhohe Sperre bräuchte ein eigenes Feld je Einbau.
- **Fenster.** Die Seiten- und Vorderwände haben Glas; sie sperren die Sicht wie in der Polisa-Karte.
- **Kleiner Maßstab.** Bei 0,5 nehmen Einbauten relativ mehr Felder (jedes berührte Sechseck); Fracht bei 135° behält
  15 von 57 Innenfeldern. Prüfschwelle dort ein Viertel statt die Hälfte.
- **Platzierte Objekte im Laden:** Diese Prüfung setzt die Kachelwerte nur im Registry. Ein Objekt, das der Editor auf ein
  Feld unter Wand oder Einbau setzt, steht im Einsatz auf einem gesperrten Feld. Ob der Editor-Zweig (Option 2) das beim
  Setzen verhindern soll, ist mit ihm abzustimmen.
- **Nur kopflos geprüft**, kein Bildbeleg (Laden im Einsatz mit Figuren an Wand und Tür). Native Wegsuche wird für die Läden
  nicht eigens geprüft (GDScript-Wegsuche und dieselben Registry-Werte; die native Suche ist für die Einsatzkarten-Gebäude
  im selben Verifier grün).
- Dach-Prüfer: Stünde ein Laden auf einer Einsatzkarte, würde `gebaeude_dach_verifier` „Gebaeude mit Dach-Knoten“ gegen alle
  Innenraum-Einträge zählen; Läden haben kein Dach. Heute ohne Wirkung (keine Karte mit Laden).
