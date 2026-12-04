# Drei offene Bedienfälle aus dem Kampagnen-Spieltest (04.12.2026)

## Ziel und Problem

Aus dem Kampagnen-Spieltest vom 01.12.2026 (Liste `docs/tasks/PLAYTEST_KAMPAGNE_2026_12_01.md` im Worktree `playtest-kampagne-20261201`, Vorrang 1) sind drei Bedienfälle offen:

1. **Schiffssprung beim Anflug:** Nach dem Laden der Einsatzkarte steht das eigene Schiff mitten auf der Karte. Beim Start des Landeanflugs verschwindet es und erscheint woanders.
2. **Befehl auf das Wrackfeld:** Ein Trupp hängt nach einem Bewegungsbefehl auf das Satelliten-/Wrackfeld fest.
3. **Rückweg in den laufenden Einsatz:** Aus Basis oder Sternkarte findet man nicht verlässlich zurück in den laufenden Einsatz.

## Ursache und Sinnhaftigkeit

Je Fall wird zuerst über den echten Kampagnenweg nachgestellt und gemessen, erst dann geändert. Ergebnisse stehen unten bei den Fällen.

## Umfang und Nicht-Ziele

- Umfang: je Fall ein Prüfer über den echten Spielweg (Basis → Orbit → Quantum → Anflug → `satellite_crash_site` → LZ → Absetzen) und, wo die Ursache eindeutig ist, eine kleine Korrektur an der zuständigen Stelle.
- Nicht-Ziele: keine Änderung an Karte, Anflugroute oder Landeplatzwahl; kein Umbau der Meta-Navigation; keine Änderung an Spielständen; keine Grafikfreigabe aus Headless-Läufen. Nicht angefasst werden `scripts/ui/mission_shell_hud.gd`, `scripts/meta/meta_layer_flow.gd` (paralleler Agent) und die Checkpoint-Dateien.

## Relevante Verträge und Dokumente

- `docs/dev/mission_interaction_point_contract.md` (Datenaufnahme, „Wrackfeld muss nicht betreten werden“)
- `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/ANKUNFT_MISSIONSAUFBAU_HAENGER_2026_11_30.md`, `docs/tasks/GM01_NEHMEN_WINDOWS_2026_12_04.md`
- `docs/dev/ui_native_design_contract.md` (Nachweis: Struktur und Bild getrennt)

## Zustandsbesitz

- **Fall 1:** Die Schiffslage besitzt der `TacticalController` mit `_cards` (Karte, Zustand, LZ) und `_drop_seq` (laufende Abwurffolge). `TerrainMap3DView` zeigt nur das Bild aus `dropship_visuals`. Die Korrektur bleibt in der Bildaufbereitung des Controllers. Der Besitz ändert sich nicht.
- **Fall 2:** Die Bewegung besitzt `SimulationRoot` mit dem Hex-Bewegungsowner. `FireteamMovementController` plant die Etappen. Hier wurde nichts geändert. Der Besitz bleibt gleich.
- **Fall 3:** Den laufenden Einsatz besitzt `meta_layer_flow.gd` mit `_active_mission` und dem Ortsregister. Basis und Sternkarte senden nur Befehle. Hier wurde nichts geändert. Ein künftiger Rückwegknopf darf nur `focus_location` des bestehenden Einsatzes auslösen und keinen neuen Einsatz starten.

## Gemeinsamer Prüfweg

`scripts/tests/playtest_bedienfaelle_landing_base.gd` nutzt den echten Kampagnenweg aus `pilot_stays_aboard_20261127_verifier.gd` mit einem Wegwerfprofil (`review2_isolated_user_guard`). Der LZ-Klick geht wie in `aschental_pumpstation_campaign_verifier.gd` neben das Standard-Landedeck (25,-22).

Grund: Der geerbte Klick auf `spawn_alpha` (7,11) scheitert seit der Aschental-Klippenrevision. Die Nachbarfelder liegen auf Höhe 2 und 3, deshalb meldet der Feldlandevertrag `footprint_blocked`. Derselbe Klick ist in `pilot_stays_aboard_20261127_verifier` vorbestehend rot (36/1).

## Fall 1: Schiff vor dem Anflug

Prüfer: `scripts/tests/playtest_schiff_anflug_sprung_probe.gd` (Schlusszeile `SCHIFF_ANFLUG_SPRUNG passed=N failed=M`).

Der Prüfer protokolliert je Bild Lage und Sichtbarkeit des Schiffs in der Hauptansicht. Er verweilt 180 Bilder auf der geladenen Karte, bevor die LZ gesetzt wird.

- **A:** Solange das Schiff vor dem Anflug sichtbar ist, liegt es nicht im Karteninneren. Als Rand gilt ein Band von 8 % des kleineren Kartenmaßes.
- **B:** Das Schiff springt nicht sichtbar. Zwischen zwei sichtbaren Bildern bewegt es sich höchstens 900 Welteinheiten, auch über kurzes Ausblenden hinweg. Zum Vergleich: Der Reiseflug schafft bei Tempo 4 bis zu 480 Einheiten je Bild.

Befund und Änderung: siehe Abschnitt Ergebnis.

## Fall 2: Befehl auf das Wrackfeld

Prüfer: `scripts/tests/playtest_wrackfeld_befehl_verifier.gd` (Schlusszeile `WRACKFELD_BEFEHL passed=N failed=M`).

Kartenauszug um den Datenmarker (-86,6): Südwestlich liegt ein Block aus 118 gesperrten Feldern mit `frontier_scene_solid`.

Ablauf und Prüfungen:

- **B:** Bewegungsbefehl vom Landedeck auf das Wrackfeld (-90,12), dann GO.
- **C:** Folgebefehl auf ein freies Nachbarfeld des Markers.
- **D:** Die Datenaufnahme ist danach bedienbar.
- **E/F:** Aus dem Nahbereich ein Bewegen- und ein Nehmen-Befehl auf das Wrackfeld (-88,7), jeweils mit Folgebefehl.

## Fall 3: Rückweg in den Einsatz

Prüfer: `scripts/tests/playtest_einsatz_rueckweg_verifier.gd` (Schlusszeile `EINSATZ_RUECKWEG passed=N failed=M`).

Ablauf:

1. Einsatzleiste „Heimatbasis“: Der Einsatz bleibt dieselbe Instanz und läuft weiter.
2. In der Basis: Gibt es einen sichtbaren, bedienbaren Knopf mit „Einsatz“ in Text oder Hinweis?
3. Basisleiste „Sternkarte“: dieselbe Frage dort.
4. Bestandsweg „Ansehen: <Ort>“: Führt er zur selben Instanz?

## Akzeptanzkriterien

- Fall 1: Vor dem Anflug steht kein sichtbares Schiff im Karteninneren. Beim Anflugstart springt das Schiff nicht sichtbar. Landung und Absetzen funktionieren weiter. Nachbarprüfer, die dieselbe Bildaufbereitung lesen, bleiben auf ihrem Ausgangswert.
- Fall 2: Ein Befehl auf das Hindernis macht den Trupp nicht dauerhaft bewegungsunfähig. Der Auftrag lässt sich vom erreichbaren Nachbarfeld bedienen.
- Fall 3: Aus Basis und Sternkarte führt ein sichtbarer, erkennbarer Weg in denselben laufenden Einsatz, ohne neuen Einsatz. Die Stelle dafür ist eine Produktentscheidung (siehe offene Punkte).

## Betroffene Dateien

- `scripts/tests/mission_tactical_sandbox_controller.gd`: Bildaufbereitung des Schiffs (Fall 1)
- `scripts/tests/playtest_bedienfaelle_landing_base.gd`, `playtest_schiff_anflug_sprung_probe.gd`, `playtest_wrackfeld_befehl_verifier.gd`, `playtest_einsatz_rueckweg_verifier.gd` (neu)
- diese Task-Datei

## Lokale Prüfung

Je Prüfer: `<godot> --headless --path . -s res://scripts/tests/<name>.gd`. Dabei zeigen `APPDATA` und `SB_REVIEW2_USER_DIR` auf einen neuen `sb_*`-Ordner unter `%TEMP%`. Ohne diese Umgebung bricht der Wächter ab.

## Risiken und offene Punkte

- Fall 1 ist nur strukturell geprüft (Payload der Hauptansicht). Ein Bildbeleg ohne `--headless` steht unten, falls vorhanden.
- Fall 3 braucht eine Produktentscheidung über die Stelle des Rückwegs (siehe Ergebnis).
- Der geerbte LZ-Klick auf `spawn_alpha` ist in mehreren Kampagnenprüfern vorbestehend rot. Das ist ein eigener Folgetask (Prüferziel oder Kartenpad).

## Ergebnis

(wird nach den Läufen ergänzt)
