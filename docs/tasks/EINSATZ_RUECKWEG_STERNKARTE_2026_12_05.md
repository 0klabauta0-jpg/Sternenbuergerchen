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
6. Ist niemand mehr am Ort und läuft dort kein Auftrag, verschwinden Marker, Plakette, Ortspanel-Block und Basisknopf. Der Eintrag in `location_runtimes` bleibt dabei bestehen (Ortsinstanzen werden im Einzelspieler erst beim nächsten Auftrag am selben Ort ersetzt, nie ausgetragen); entscheidend sind Auftragsstatus und Kräfte am Ort, nicht das Vorhandensein des Eintrags. Geprüft am echten Fall „Heimkehr nach Erfolg“ (Nacharbeit, Kriterium 9).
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
- Erste Fassung (überholt durch die Nacharbeit): „Einsatz läuft“ galt schon bei gesetzter `job_id`. Das blieb nach Abbruch oder Erfolg stehen, weil die Ortsidentität nie geleert wird.
- Mehrere gleichzeitige Lagen: siehe Nacharbeit, Kriterium 11.
- Ein Ort, dessen Sternkartenmarker gesperrt ist (Sperrgrund), trägt keinen Marker; der Ortspanel-Block erscheint trotzdem.

## Nacharbeit nach unabhängiger Prüfung (05.12.2026)

Befund (vom Prüfer in einem eigenen Lauf rot gesehen): Nach `abandon_job` (Auftrag `failed`) stand weiter „Einsatz läuft · 1 Trupp · 1 Schiff“, der Basisknopf blieb sichtbar mit „Zurück zum laufenden Einsatz“. Ursache: Die Projektion wertete nur `job_id` aus dem Ortsmetadatum `singleplayer_mission_identity`; das wird beim Auftragsende nie geleert, und `_release_active_mission` trägt die Ortsinstanz nicht aus. Nach Erfolg und Heimkehr wäre „Zum Einsatz“ dauerhaft geblieben; ein Druck darauf hätte über `focus_location` den erledigten Ort wieder zum aktiven gemacht.

Zustandsbesitz bleibt unverändert: Auftragsstatus bei der Kampagne (`campaign.jobs`), Orte und Schiffe beim Ablauf, Trupps beim Controller. Die Projektion liest den Status aus demselben Snapshot; sie speichert nichts.

**Regel „laufend“:** `campaign.jobs[job_id].status == "active"`. Das ist dasselbe Statuskriterium, mit dem `meta_layer_flow._campaign_location_visit_idle` einen Ort als erledigt erkennt („Auftrag nicht mehr active“). Dessen Zusatzsperre für ein noch nicht zugestelltes Einsatzergebnis (`pending`) betrifft nur die Freigabe der Instanz, nicht die Anzeige, und steht nicht im Snapshot; sie wird nicht übernommen.

Weitere Akzeptanzkriterien:

9. **Echte Fälle:** (a) Landung, Basis, `abandon_job` → Auftrag `failed`; solange Trupp und Schiff noch am Ort sind, heißt die Lage „Kräfte vor Ort · …“, nirgends „Einsatz läuft“; Basisknopf heißt „Zum Ort“, Ortspanel-Knopf „Zum Ort: <Ort>“, beide führen in dieselbe Instanz. (b) Auftrag erfüllt (Daten gesichert, zurück am Schiff), Heimflug und Landung in der Basis → kein Marker, keine Plakette, kein Block, kein Basisknopf, obwohl der Ort in `location_runtimes` steht.
10. „Einsatz läuft“ und „Zum Einsatz“ nur bei laufendem Auftrag. Ort mit eigenen Kräften ohne laufenden Auftrag (Besuch, Handelsposten, beendeter Auftrag): Plakette „Kräfte vor Ort · …“, Knopf „Zum Ort: <Ort>“, Hinweis passend.
11. Mehrere Lagen: Ziel des Basisknopfs ist ein laufender Auftrag vor bloßer Anwesenheit (darunter der zuletzt geführte zuerst). Bei mehr als einer Lage führt der Basisknopf in die Sternkarte (dort hat jeder Ort seinen eigenen Knopf); die Leiste zeigt die Zahl der Lagen als Abzeichen, der Hinweis nennt alle Orte. Begründung, im sichtbaren Lauf gemessen (Aufnahmeprobe, Ausgabe `LEISTE_NAME`): Der Name hat in der ausgeklappten Leiste 142 px. „Zum Einsatz: Aschental“ braucht 132 px, „Zum Ort: Handelsposten“ 136 px; das passt knapp. „Zum Einsatz: Rebellenlager“ braucht 153 px, „Zum Ort: Shady Research Lab“ 166 px, „Zum Einsatz: Shady Research Lab“ 190 px; das wird abgeschnitten (`clip_text`). Ein Knopf, der je nach Länge des Ortsnamens mal in den Einsatz und mal in die Sternkarte führt, wäre schwer vorherzusehen. Deshalb führt er bei mehreren Lagen immer in die Sternkarte. (Eine erste Fassung dieses Kriteriums schätzte, schon „Zum Einsatz: Aschental“ passe nicht; die Messung widerlegt das.)
12. Der Basisknopf hebt sich ab: eigenes Zeichen (`ziel`, nicht das Flugdeck-Zeichen `mission`) und bei laufendem Auftrag ein grüner Punkt „läuft“ im Grün der Plakette (`UiTokens.GREEN`), ohne globale Stile zu ändern.
13. Plakette auf der Karte: Sie gehört zur Schildanordnung (`placed`/`_stack_rects`), kein anderes Schild liegt darunter; Breite höchstens 280 px. Bis zu drei Trupps stehen mit Namen darin („● Einsatz läuft · FT1, FT2 · 1 Schiff“), darüber oder wenn die Breite nicht reicht die Anzahl; Schiffe und Schiffsgruppen als Anzahl.
14. Liegen zwei Orte mit Lage auf derselben Weltkarte, trägt ihr gemeinsamer Marker beide (Zähler über beide Orte, Hinweis je Ort), nicht nur den ersten.
15. Die Kopfzeile des Blocks im Ortspanel bricht nicht mitten in einer Angabe um („1 Trupp“, „1 Schiff“ bleiben zusammen).
16. Kosten von `get_location_runtime_snapshot` bei 1, 5 und 10 geladenen Orten gemessen und hier eingetragen.

Prüfung: (a) steht im neuen `playtest_einsatz_rueckweg_abbruch_verifier` (erbt den Hauptprüfer), weil ein Auftrag in einem Kampagnenlauf nicht zugleich abgebrochen und erfüllt werden kann; (b), 11 bis 15 und die Messung stehen im Hauptprüfer. Mehrere Lagen (11, 14) lassen sich ohne zweiten echten Einsatz nicht herstellen; sie werden mit einem nachgebauten Snapshot geprüft und als solche gekennzeichnet.

## Ergebnis

### Erste Fassung (05.12.2026)

Jeder Lauf headless in eigenem Wegwerfprofil; „vorher“ mit dem Code aus Commit `f5c47ccbc`, „nachher“ mit Commit `3ba973656`.

Zur Vorher-Zahl des Hauptprüfers: Zwei Zahlen sind gemeldet worden, beide gemessen, aber an verschiedenen Prüferfassungen. Die alte Fassung des Prüfers (vor `f5c47ccbc`, B und C nur als offene Punkte) ergab laut Auftrag `passed=47 failed=0 offen=2`, Exit 3. Die in `f5c47ccbc` neu geschriebene Fassung ergab gegen den alten Code `passed=47 failed=12 offen=0`, Exit 1. Die Tabelle nennt die zweite, weil sie zum Nachherwert derselben Fassung gehört.

| Verifier | Vorher | Nachher |
|---|---|---|
| `playtest_einsatz_rueckweg_verifier` | `passed=47 failed=12 offen=0`, Exit 1 (rot: 0, B, C) | `passed=66 failed=0 offen=0`, Exit 0 |
| `homebase_shell_verifier` | 106/0, Exit 0 | 107/0, Exit 0 (neue Prüfung: Eintrag oben, ohne Einsatz unsichtbar) |
| `star_map_o9_verifier` | 222/0 | 222/0 |
| `star_map_ui_verifier` | 146/0 | 146/0 |
| `review_v4_star_map_verifier` | 77/0 | 77/0 |
| `playtest_schiff_ohne_lz_lage_verifier` | 8/0 | 8/0 |
| `mission_hud_o10_verifier` | 298 Prüfungen, 0 Fehler | 298 Prüfungen, 0 Fehler |
| `review_r13_event_log_verifier` | 43/0 | 43/0 |
| `homebase_menu_layout_verifier` | vorbestehend kaputt (FAIL „Datenterminal“, SCRIPT ERROR Zeile 290, hängt) | unverändert gleich |

### Nacharbeit (05.12.2026)

Rot gegen den Code aus `3ba973656` (Wegwerfprofile `sb_rueckweg_22/23`), grün gegen `e0aa26dcd` (`sb_rueckweg_24/25`):

| Verifier | Vorher (rot) | Nachher |
|---|---|---|
| `playtest_einsatz_rueckweg_verifier` | `passed=90 failed=10 offen=0`, Exit 1; dazu ein `SCRIPT ERROR` (`bool(null)` im Prüfer, weil `_return_to_map` noch fehlte; danach im Prüfer behoben, vor dem Commit `8819b7fd9`, dieser bereinigte Stand lief nicht mehr rot) | `passed=104 failed=0 offen=0`, Exit 0 |
| `playtest_einsatz_rueckweg_abbruch_verifier` (neu) | `passed=47 failed=8 offen=0`, Exit 1: nach `abandon_job` weiter „Einsatz läuft · 1 Trupp · 1 Schiff“, Knopf „Zum Einsatz“, Hinweis „Zurück zum laufenden Einsatz: Aschental“ | `passed=55 failed=0 offen=0`, Exit 0 |
| `homebase_shell_verifier` | 107/0 | 107/0, Exit 0 |
| `star_map_o9_verifier` | 222/0 | 222/0, Exit 0 |
| `star_map_ui_verifier` | 146/0 | 146/0, Exit 0 |
| `review_v4_star_map_verifier` | 77/0 | 77/0, Exit 0 |
| `playtest_schiff_ohne_lz_lage_verifier` | 8/0 | 8/0, Exit 0 |
| `mission_hud_o10_verifier` | 298 Prüfungen, 0 Fehler | 298 Prüfungen, 0 Fehler, Exit 0 |
| `review_r13_event_log_verifier` | 43/0 | 43/0, Exit 0 |
| `homebase_menu_layout_verifier` | vorbestehend kaputt | erste 14 Logzeilen gleich, hängt wie vorher (Timeout) |

Rot gesehene echte Fälle: Abbruch (siehe oben) und „Heimkehr nach Erfolg“: Auftrag `pending_upload`, Schiff in der Basis gelandet, trotzdem Lage `satellite_crash`, Basisknopf „Zurück zum laufenden Einsatz: Aschental“. Nachher in beiden Fällen keine falsche Lage. Der Ortseintrag in `location_runtimes` bleibt nach der Heimkehr tatsächlich bestehen (`RUECKWEG_G ortseintrag_bleibt=true`).

Die Heimkehr läuft wie in den grünen Bedienfall-Prüfern: Landung über `playtest_bedienfaelle_landing_base` (Landeplatz neben dem Standarddeck statt des seit der Klippenrevision blockierten Kartenklicks), dann `_move_and_use` für `satellite_data` und `ship_return`, Heimflug über `space_start_quantum` und `space_land_homebase` aus `campaign_chapter_one_sortie_verifier._wait_homebase`.

**Messung (Kriterium 16)**, headless, je 200 Aufrufe bzw. 40 kalte Aufrufe; die echte Einsatzinstanz wird dafür synchron unter Zusatzkennungen im Ortsregister eingetragen und vor dem nächsten Bild wieder ausgetragen:

| geladene Orte | vor der Nacharbeit (jeder Aufruf fragt jeden Controller) | kalt (Cache leer, höchstens einmal je 0,5 s und Ort) | im Takt (Cache warm) |
|---|---|---|---|
| 1 | 0,097 ms | 0,108 ms | 0,009 ms |
| 5 | 0,516 ms | 0,575 ms | 0,031 ms |
| 10 | 1,027 ms | 1,313 ms | 0,061 ms |

Die Controller-Abfrage allein kostet rund 0,09–0,10 ms je Ort. Weil das bei 10 Orten über einer Millisekunde liegt und die Sternkarte mit 10 Hz fragt, liest `get_location_runtime_snapshot` die Trupps je Ort jetzt höchstens alle 500 ms neu (`_location_presence_cache`, Schlüssel Ort und Instanz; Einträge verschwinden mit dem Ort). Das ist ein abgeleiteter Anzeigecache, kein neuer Zustandsbesitzer; die Wahrheit bleibt der Controller. Folge: Die Truppanzeige kann bis zu 0,5 s nachlaufen. Eine vorhandene Revisionsnummer für Truppänderungen gibt es im Controller nicht; die Signaturen der Truppkarten sind selbst teurer als die Abfrage.

### Bildbeleg (Nacharbeit)

Sichtbar, Forward+/Vulkan, 1280×720, Probe `scripts/tests/einsatz_rueckweg_capture.gd` (Exit 0, 48/0). Die Bilder ersetzen die der ersten Fassung.

- `docs/qa/einsatz_rueckweg_20261205/01_basisleiste_zum_einsatz_1280x720.png`: Basisansicht nach „Basis“ aus der Einsatzleiste. Oberster Leisteneintrag „Zum Einsatz“ mit Fadenkreuz-Zeichen (`ziel`, Flugdeck behält sein eigenes Zeichen) und einem kleinen grünen Punkt rechts im Eintrag. Rechts oben „Entermesser 1 · Im Einsatz“.
- `docs/qa/einsatz_rueckweg_20261205/02_sternkarte_marker_1280x720.png`: Sternkarte in der Basis. Am Aschental-Marker der grüne Ring; die Plakette „● Einsatz läuft · FT1 · 1 Schiff“ steht über dem Neralis-Sechseck (unter dem Ortsschild war der Platz durch die Schiffsmarke „Entermesser 1“ belegt) und überdeckt kein Schild. Rechts im Ortspanel der grün umrandete Block: Titel „Aschental“, darunter grün „Einsatz läuft · 1 Trupp · 1 Schiff“ in einer Zeile, „Auftrag: Satellitendaten bergen“, „Trupps: FT1 (2)“, „Schiffe: Entermesser 1“ und der Knopf „Zum Einsatz: Aschental“; darunter weiter „Ansehen: Aschental“.

Nur kopflos geprüft, nicht im Bild: Abbruch („Kräfte vor Ort“, „Zum Ort“), Heimkehr nach Erfolg, mehrere Lagen (nachgebaut), Plakette mit Truppnamen bei mehreren Trupps.

Beobachtungen im Bild, nicht Teil dieses Tasks: Der Tutorialhinweis „Mission 1 · Schritt 13/24“ verdeckt in beiden Aufnahmen die Mitte oben; die Kopfzeile nennt „0 Schiffe, 1 unterwegs“, obwohl das Schiff am Einsatzort gelandet ist.

Offen bleibt: Besatzung fliegender Schiffe (siehe Risiken), eine echte Einsatzgruppe (gibt es im Datenmodell nicht), Heimkehr nach einem Abbruch (nur Abbruch mit Kräften am Ort ist echt geprüft), ein zweiter echter gleichzeitiger Einsatz (Mehrfachlage nur nachgebaut) und eine sichtbare Prüfung der eigenständigen Sternkarte außerhalb der Basis (nur über denselben `StarMapScreen` abgedeckt).
