# Rückweg in den laufenden Einsatz: Basisknopf und Sternkartenmarker (05.12.2026)

## Ziel und Problem

Fall 3 aus `docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md` ist offen: Die Einsatzleiste „Heimatbasis“ blendet den laufenden Einsatz aus, er läuft als dieselbe Instanz weiter. Weder Basis noch Sternkarte bieten einen als „Einsatz“ erkennbaren Weg zurück. Der einzige Weg ist „Ansehen: Aschental“ in der Sternkarte.

Produktentscheidung (Nutzer, 05.12.2026):

- **B, Basis:** Knopf „Zum Einsatz“ in der Basisleiste. Er erscheint nur, solange ein Einsatz läuft, und führt in genau diese laufende Einsatzinstanz zurück (keine neue Instanz, dieselbe Uhr).
- **C, Sternkarte:** An jedem Ort, an dem gerade eigene Kräfte sind oder ein Einsatz läuft, steht ein Marker. Er zeigt, wer dort ist. Laufender Einsatz ist als solcher erkennbar. Vom Ortspanel führt ein als „Einsatz“ erkennbarer Weg in dieselbe Instanz.

## Sinnhaftigkeit und Ursache

Der laufende Einsatz ist kein Menüzustand, sondern eine geladene Ortsinstanz im Ortsregister des Ablaufs. Ohne sichtbaren Rückweg muss der Spieler den Umweg über „Ansehen“ kennen oder glaubt, der Einsatz sei verloren. Der Marker macht zusätzlich sichtbar, wo eigene Trupps und Schiffe gerade stehen.

## Was das Datenmodell kennt

Geprüft am Code (Stand `origin/main` 7909656d7):

| Gruppierung | Gibt es? | Besitzer, der weiß, wo sie ist |
|---|---|---|
| Trupp (Fireteam) | ja | Je geladener Ortsinstanz der `TacticalController` mit `_get_displayable_fireteam_ids()` (dieselbe Auswahl wie die Truppkarten links im Einsatz: am Boden oder an Bord eines gelandeten Kampagnenschiffs). Namen aus `MissionSetup.selected_fireteam_definitions` über `_get_fireteam_display_label`. |
| Schiff | ja | `meta_layer_flow.gd`: `_craft_location_runtime` und `_aircraft_location_by_craft` (Schiff an einem geladenen Ort, Zustand `mission`). Name aus der Schiffsliste der Kampagne (`crafts`). |
| Rotte = Schiffsgruppe | ja | `SpaceWingState` am `SimulationRoot` (`get_space_wing_snapshot`). Im Spiel heißt sie „Schiffsgruppe“. Ein Schiff ohne eigene Gruppe steckt technisch in einer Einzelgruppe `solo:<schiff>`; die Wing-Anzeige zeigt dafür den Schiffsnamen. Die Mitgliedschaft bleibt nach der Landung erhalten. |
| Einsatzgruppe | **nein** | Es gibt keine solche Gruppenart im Code oder in den Verträgen. Der Marker erfindet keine. |
| Laufender Auftrag am Ort | ja | Ortsinstanz-Metadatum `singleplayer_mission_identity.job_id`; Titel aus `campaign.jobs`. |
| Transport unterwegs | teilweise | Fliegende Schiffe zeigt die Sternkarte schon als Schiffsmarke aus dem Reisestand (`space_travel.routes`). Welche Trupps an Bord sind, steht dort nicht; dafür gibt es in der Sternkarte keine Lesequelle. Offener Punkt, siehe unten. |

## Zustandsbesitz

- Den laufenden Einsatz besitzt weiter `meta_layer_flow.gd` mit `_active_mission` und `_location_registry` (Ortsregister). Daran ändert sich nichts.
- `meta_layer_flow.get_location_runtime_snapshot()` ist die vorhandene Leseprojektion der geladenen Orte. Sie bekommt drei abgeleitete Felder: `active` (diese Instanz ist der zuletzt geführte Einsatz), `job_id` und `fireteams` (gelesen vom Controller der Instanz). Kein neuer Speicherzustand, keine Kopie.
- Der Controller bekommt nur die Lesefunktion `get_location_presence_snapshot()`; sie nutzt dieselbe Truppauswahl wie die Truppkarten.
- Basisleiste und Sternkarte lesen diese Projektion über den vorhandenen Snapshot (`get_operations_snapshot().singleplayer.location_runtimes` bzw. Sternkarten-Snapshot) und senden nur den vorhandenen Befehl `focus_location`. Sie speichern keine Missions-, Einheiten- oder Transportwahrheit; sie halten nur Controls und eine Signatur gegen unnötigen Neuaufbau.

## Umfang und Nicht-Ziele

Umfang:

- Basisleiste: Eintrag „Zum Einsatz“ ganz oben, nur sichtbar, solange ein geladener Ort einen Einsatz oder eigene Kräfte hat. Ziel ist der zuletzt geführte Einsatz (`active`), sonst der erste Ort mit eigenen Kräften. Hinweis nennt den Ort.
- Sternkarte (`star_map_screen.gd`, gilt für die in die Basis eingebettete `RegionMap` und die eigenständige Sternkarte des Ablaufs, weil beide dieselbe Klasse nutzen): Ortsmarker mit Lagezeile und grünem Ring; im Ortspanel je Ort ein Block mit Kopfzeile, Trupps, Schiffen/Schiffsgruppen und Knopf „Zum Einsatz: <Ort>“.
- Prüfer `playtest_einsatz_rueckweg_verifier`: B und C werden echte Prüfungen, dazu die Prüfungen unten.

Nicht-Ziele:

- Keine neue Gruppenart („Einsatzgruppe“), keine Speicherung von Schiffsgruppen, kein Umbau der Meta-Navigation.
- Keine Anzeige der Besatzung fliegender Schiffe (keine Lesequelle in der Sternkarte).
- Kein Marker in der Orbitansicht (OM-Karte); keine Änderung an Reise-, Auftrags- oder Landelogik.
- `docs/IMPLEMENTATION_STATUS.md` wird hier nicht geändert.

## Relevante Verträge und Dokumente

- `docs/dev/starmap_smart_mobile_contract.md` (neuer Abschnitt „Eigene Kräfte und Rückweg in den Einsatz“)
- `docs/dev/homebase_operations_ux_contract.md` (neuer Abschnitt zur Basisleiste)
- `docs/dev/ui_native_design_contract.md` (native Controls, `TacticalUITheme`/`UiTokens`, Nachweis getrennt)
- `docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md` (Fall 3)

## Akzeptanzkriterien

1. Ohne laufenden Einsatz zeigt die Basisleiste keinen Eintrag „Zum Einsatz“.
2. Bei laufendem Einsatz steht „Zum Einsatz“ sichtbar und bedienbar in der Basisleiste; Hinweis enthält „Einsatz“ und den Ort. Ein Klick zeigt dieselbe Einsatzinstanz mit derselben Startzeit (`_active_mission_started_at_msec`); kein neuer Einsatz.
3. Die Sternkarte zeigt am Einsatzort einen Marker mit Lagezeile, z. B. „Einsatz läuft · 1 Trupp · 1 Schiff“. Nur Orte mit eigenen Kräften oder laufendem Einsatz tragen ihn.
4. Das Ortspanel nennt die Trupps (Name, Personenzahl) und Schiffe bzw. Schiffsgruppen am Ort, genau wie der Controller bzw. die Schiffsliste sie liefern.
5. „Zum Einsatz: <Ort>“ im Ortspanel zeigt dieselbe Einsatzinstanz mit derselben Uhr.
6. Ist niemand mehr am Ort und läuft dort kein Einsatz (Eintrag fehlt in `location_runtimes`), verschwinden Marker und Ortspanel-Block.
7. Aktualisierung über den vorhandenen Takt (Basis-Kopfzeile 0,5 s, Sternkarte bei Sichtbarkeit); Controls werden nur bei geänderter Signatur neu gebaut, keine SceneTree-Suche.
8. `playtest_einsatz_rueckweg_verifier` endet mit `offen=0`, Exit 0.

## Betroffene Dateien

- `scripts/meta/meta_layer_flow.gd` (`get_location_runtime_snapshot`: Felder `active`, `job_id`, `fireteams`)
- `scripts/tests/mission_tactical_sandbox_controller.gd` (Lesefunktion `get_location_presence_snapshot`)
- `scripts/meta/homebase_operations_presenter.gd` (Leisteneintrag „Zum Einsatz“)
- `scripts/ui/star_map_screen.gd` (Lageprojektion, Ortspanel-Block, Marker-Daten)
- `scripts/ui/star_map_canvas.gd` (Marker zeichnen)
- `scripts/tests/playtest_einsatz_rueckweg_verifier.gd`, `scripts/tests/homebase_shell_verifier.gd` (neuer Eintrag in der erwarteten Leiste)
- `docs/dev/starmap_smart_mobile_contract.md`, `docs/dev/homebase_operations_ux_contract.md`, diese Task-Datei

## Lokale Prüfung

Je Prüfer `<godot> --headless --path . -s res://scripts/tests/<name>.gd` mit `APPDATA`/`SB_REVIEW2_USER_DIR` auf einem neuen `sb_rueckweg_*`-Ordner unter `%TEMP%`.

- `playtest_einsatz_rueckweg_verifier` (Hauptprüfer)
- Nachbarn: `homebase_shell_verifier`, `homebase_menu_layout_verifier`, `star_map_o9_verifier`, `star_map_ui_verifier`, `review_v4_star_map_verifier`, `playtest_schiff_ohne_lz_lage_verifier`, HUD-Prüfer der Einsatzleiste
- Bildbeleg ohne `--headless` (Forward+, Vulkan, 1280×720): Basisleiste mit Knopf, Sternkarte mit Marker; Ablage `docs/qa/einsatz_rueckweg_20261205/`

## Risiken und offene Punkte

- Besatzung fliegender Schiffe zwischen Orten wird nicht gezeigt (keine Lesequelle in der Sternkarte).
- „Einsatz läuft“ gilt bei `job_id`; ein freier Ortsbesuch ohne Auftrag mit eigenen Kräften heißt „Ortsbesuch“. Der Basisknopf heißt in beiden Fällen „Zum Einsatz“.
- Mehrere gleichzeitig geladene Einsatzorte: Der Basisknopf führt zum zuletzt geführten; die übrigen sind über die Sternkarte erreichbar.
- Ein Ort, dessen Sternkartenmarker gesperrt ist (Sperrgrund), trägt keinen Marker; der Ortspanel-Block erscheint trotzdem.

## Ergebnis

Wird nach der Umsetzung ergänzt.
