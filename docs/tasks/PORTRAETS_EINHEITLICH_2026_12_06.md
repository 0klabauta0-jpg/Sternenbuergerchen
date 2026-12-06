# Porträts aus einem Guss (06.12.2026)

## Ziel / Problem
Björn sieht im Spiel noch Profilbilder, die nicht zum aktuellen Stil passen. Alles soll aus einem Guss sein: alte Bilder raus, dafür einige neue Porträts im Stil von Anja Voss (aktuelles Bild in „Leute und Material“), mit etwas Varianz bei Uniform und Hintergrund. Dazu Playtest-Befund 3 vom 06.12.: Anja Voss näher an der rothaarigen Frau aus dem Startbild, mit erfundenem Gamer-Rufnamen; Pilot Tomas Ibarra als schmaler, weißer, eher unscheinbarer „Murdock“-Typ, erkennbar kein Krieger.

## Ursache (Bestandsaufnahme)
| Satz | Ort | Stil | Verwendung | Entscheidung |
|---|---|---|---|---|
| A: 11 Bögen `crew_a`–`crew_k` (2×2, 1254²) | `Assets/curated/portraits/frontier_20261105/sheets/` | **neuer Stil**: gemalt, warmes Licht, creme/petrol Arbeitsanzug, dunkler Petrol-Hintergrund. Werkzeug: Codex `built-in image_gen` (`art/portraits_20261105/manifest.json`) | 42 Katalog-IDs `char_portrait_001`–`042` + Reserven `043/044` über `data/portrait_identity_catalog.json`; Anja = `004`, Tomas = `014` | bleibt |
| B: Bogen `crew_l_drawn_20261111.png` | ebenda, IDs `045`–`048` | abweichend: Comic-Strich, kräftige Konturen, andere Uniform | `skirmish_start_configuration.gd::build_points_person` **bevorzugt 045–048** → Rekruten-Angebote, Kampagnenrekruten, Punkte-Personen; `data/personnel_appearance_palette.json` | raus |
| C: 99 PNG `Assets/Char/` (Pixel/KI-Mischstile, April/Mai 2026) | `Assets/Char/` | alt, uneinheitlich | nur noch als `legacy_paths`-Alias im Katalog (auf A umgeleitet), `scripts/npc/unit_roster_presets.gd` (11 Pfade, werden umgeleitet), `data/export_runtime_package_contract.json`, 3 Verifier | raus, nach Umstellung der Verweise |

Alle Anzeigen (Leute & Material, Charakterblatt, Kompaktkarte, Heimat/FOB, Intro-Karten, Werkstatt/Shop, Rekrutierung) laden über `portrait_identity_catalog.gd`; `polisa_recruitment_view.gd` lädt den bereits aufgelösten Pfad direkt.

## Umfang
1. Stilregeln für Porträts festhalten (fest: Ausschnitt, Licht, Malstil, Palette; variabel: Uniformfarbe/Abzeichen nach Rolle, Hintergrund).
2. Neue Bögen mit dem bisherigen Werkzeug (Codex image_gen) erzeugen: zuerst Probe mit Anja Voss und Pilot, nach Freigabe weitere.
3. Katalog, Paletten und Verweise auf neue IDs umstellen; `045`–`048` und `Assets/Char` aus der Verwendung nehmen, danach löschen.
4. Verifier: keine Referenz auf entfernte Dateien, alle Katalogpfade ladbar, Rekruten-Angebote ohne doppelte Porträts.
5. Drei Gamer-Rufnamen für Anja vorschlagen; Björn wählt.

## Stilregeln für Porträts (gelten für alle neuen Bögen)
- **Fest:** 2×2-Bogen mit 1254² Pixeln, je Quadrant 627², Kopf und Schultern mittig, der Kopf füllt etwa 45 % der Kachelhöhe. Warmes, weiches Führungslicht von links oben. Gemalter Illustrationsstil wie `crew_a`: weder Fotorealismus noch Pixelgrafik, Anime oder Comic-Konturen. Palette laut STILGUIDE: Knochenweiß, Petrol, Graphit, kleine Signalocker-Akzente. Kein Text, keine Buchstaben, keine Waffen, keine Hände.
- **Variabel nach Rolle:**
  - Truppführung: zwei Ockerwinkel am Kragen
  - Sanitäter: weiße Schulterplatte und rostroter Kragenstreifen
  - Technik: Graphitweste mit ockerfarbenen Schlaufen
  - Pilot: grau-petrolfarbene Fliegerjacke, Headset und kleines Flügelzeichen
  - Späher: olivgraue Haube
  - Schütze: Petrol-Schulterband mit Ockerstreifen
  - Schwere Unterstützung: Graphit-Polsterkragen
- **Hintergründe:** dunkles Petrol, warmes Hangar-Amber, kühles Blaugrau, Rostsand, Graugrün; jeweils schlicht und weichgezeichnet.
- **Werkzeug:** der Bildgenerator von Codex, wie beim Satz vom 05.11. Prompts, Originalpfade und SHA-256 stehen in `art/portraits_20261206/`; das Einbauskript `build_portraits_20261206.py` kopiert die Bögen bytegleich.

## Umsetzung (Stand)
| ID | Bogen | Person / Rolle | Kandidat |
|---|---|---|---|
| 049 | crew_m o.l. | Anja Voss | nein (Startfigur) |
| 050 | crew_m o.r. | Tomas Ibarra, Pilot | nein (Startfigur) |
| 051/052 | crew_m unten | Sanitäter, Technikerin | ja |
| 053–056 | crew_n | Schütze, Späherin, Schwerer Schütze, Pilotin | ja |
| 057–060 | crew_o | Sanitäterin, Techniker, Schützin, Späher | ja |

- Rekruten wählen zuerst aus 051–060 (`skirmish_start_configuration.gd`). Der Startpunkt richtet sich nach der Personenkennung, damit Angebote nicht immer mit demselben Gesicht beginnen. Bisher kamen an dieser Stelle die gezeichneten Porträts 045–048.
- Stammfiguren in `unit_roster_presets.gd` haben feste IDs statt Altpfaden. Vier Altpfade lieferten ein Gesicht vom falschen Geschlecht, Milo Saren hatte sogar Anjas altes Bild 004; diese vier und Darius Holt (bisher ohne Umleitung, also Altbild) bekommen neue Porträts.
- Entfernt: `Assets/Char/` (99 PNG und `.import`), `crew_l_drawn_20261111.png` samt AtlasTextures 045–048, Katalog- und Paletteneinträge, alle `legacy_paths` und die Ausschlussliste in `data/export_runtime_package_contract.json`.

## Nicht-Ziele
- Kein Umbau von Panels oder Ladecode (Panel gehört der Sitzung „Leute & Material“).
- Keine Neuerzeugung der 42 Bestandsporträts.

## Relevante Dokumente
`STILGUIDE.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/assets/portrait_identity_inventory.md`, `docs/tasks/PLAYTEST_2026_11_05_portrait_refresh.md`, `docs/tasks/TASK_233_portrait_identity_catalog_and_roster_presentation.md`.

## Akzeptanzkriterien
- Im Spiel erscheinen nur Porträts im Stil A (alt + neu).
- Anja und Pilot zeigen die freigegebenen neuen Porträts.
- Keine Datei in `Assets/Char/` und kein `crew_l_drawn` wird mehr referenziert; Verifier grün.
- Vorher/Nachher-Bilder von „Leute und Material“ und Rekrutierung.

## Lokale Prüfung
Neuer Verifier `scripts/tests/portrait_unified_style_verifier.gd` plus bestehende Porträt-Verifier (Katalog, Roster, Rekrutierung).

## Ergebnis der Prüfung
- Grün: `portrait_unified_style_verifier` 17/0, `review_completion_graphics_fixes` 501/0 (Erwartung 46 → 54 Einträge), `personnel_preview_start_figures_verifier` 14/0, `polisa_recruit_offer_verifier`, `polisa_recruit_view_verifier`, `polisa_recruit_integration_verifier` und `polisa_recruit_controller_verifier`.
- Vorbestehend rot, auf `main` identisch nachgeprüft:
  - `character_identity_consistency_verifier` 149/3: die Profilsignatur der eingefrorenen Seeds weicht ab, die Porträtprüfungen darin sind grün.
  - `side_jobs_campaign_flow_verifier` 64/1 (`checkpoint_changed`).
- Bildbeleg 1280×720 mit `scripts/tests/portrait_unified_capture_probe.gd` (Vorher/Nachher von „Leute und Material“ für Anja und Tomas sowie der Rekrutierung mit zwei Angebotsrunden).
  - Vorher zeigten 6 von 8 Angeboten die gezeichneten Porträts 045–048, nachher kommen 7 von 8 aus 051–060.
  - Die Unterschiede bei Symbolen und Schrift im Nachher-Bild entstehen durch den vollständigen eigenen Import; der geliehene Cache hatte keine SVGs. Sie gehören nicht zu dieser Änderung.

## Risiken / offene Punkte
- Anjas Gamer-Rufname: Björn hat „RotWolf“ gewählt (vorgeschlagen waren „Rotfuchs“, „Respawn“, „Kupferkatze“). Er ersetzt das Rufzeichen `ROOK` im Preset und gilt auch in der neuen Kampagne; der Verifier prüft ihn.
- Bildgenerierung läuft über Codex/ChatGPT-Kontingent; Ergebnis nicht deterministisch, ggf. Wiederholung.
- Bestehende Spielstände mit alten Pfaden: laut Projektregel werden alte Stände verworfen.
