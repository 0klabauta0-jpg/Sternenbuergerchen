# Usability Mission 1, Paket C: Texte, Hauptmenü, Einstellungen, Flugdeck (2026-12-05)

## Ziel / Problem

Umsetzung von C1–C7, D1–D3, B7, E6 und E7 aus `USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`. Spieler lasen Rohtexte, englische Entwicklertexte, Umschrift statt Umlaute, unfertige Menüeinträge und eine Flugdeck-Überschrift, die ihren Zeilen widersprach.

## Ursache

Tooltips und Auftragsdetails reichten Diagnosewerte durch; Hilfekatalog und Befehlsvertrag waren für Entwickler geschrieben. Der Ersatzbeitrag "Kontaktdruck" entstand auch ohne Gegnerkontakt. Die Menühilfe lag über den Einträgen. Der Ersetzen-Dialog nutzte die Standard-Fensterleiste. Die Flugdeck-Überschrift zählte einen nicht vollen Tank als "Nicht bereit".

## Umfang

| Nr. | Änderung | Datei |
|---|---|---|
| C1 | Auftragsdetails: "Teamzuordnung", "Spieler 1 (Host)", "Landepunkt Alpha"; "NÄCHSTER SCHRITT: … näher ran" | `mission_team_chip_presenter.gd`, `tactical_hud_language_presenter.gd` |
| C2 | Befehls-Tooltips und Sperrgründe deutsch; Haltungs-Tooltip zeilenweise | `mission_command_hierarchy_contract.gd`, `mission_a5_hud_layout.gd` |
| C3 | Hilfetexte der Einstellungen neu in Spielersprache | `data/contextual_help_catalog.json` |
| C4 | "Kontaktdruck"/"Kontakt" nur, wenn die Kampfzeile ein Kontaktpaar nennt | `tactical_hud_language_presenter.gd`, `tactical_event_projection.gd` |
| C6 | Zeitstempel in Ortszeit; "Hauptmenü" | `campaign_save_projection.gd`, `global_escape_menu.gd` |
| C7 | "Basisstand" heißt "Stand an der Basis"; "Gegen Computer (später)"; Mehrspieler-, Team- und Standardwerte-Texte ohne Entwicklersprache | `main_menu_screen.gd` (dazu je eine Textzeile in `meta_layer_flow.gd`, `campaign_start_configuration.gd`) |
| D1 | Beschreibung in festem Feld rechts neben dem Menü; Untermenüs verschieben das Menü nicht; "?" zeigt stehende Hilfe | `main_menu_screen.gd`, `contextual_help_popup.gd` |
| D2 | Titel und Folge im Feld, Fokus auf "Abbrechen" | `main_menu_screen.gd` |
| D3 | Jedes Aufklappfeld beschriftet; zweiter Vollbild-Schalter ausgeblendet; Fußknöpfe gleich; Tastenliste ausgeschrieben; Hilfetext 13 px | `main_menu_screen.gd`, `game_settings_contract.gd`, `contextual_help_popup.gd` |
| B7 | Überschrift "Bereit", wenn die Abfluglampe bereit ist | `ship_detail_panel.gd` |
| E6 | Flugdeck zeigt vor dem Abheben „Munition: n Fächer leer“; sperrt den Start nicht, die Überschrift bleibt bei der Abfluglampe | `singleplayer_runtime_adapter.gd` (ein Feld im Schnappschuss), `homebase_operations_presenter.gd`, `ship_detail_panel.gd` |
| C5 Chip | Kompakter Schiffschip der Basis zeigt „Dropship 1“ ungekürzt, den Typ als Tooltip | `ui_shell_side.gd` |
| C5 | Begriffe nach Entscheidung des Nutzers (05.12.): Trupp, Operatoren, Dropship · Entermesser, Credits, Halten, Nehmen, GO, NW/NE/SW/SE mit deutschem Tooltip | Vertrag `docs/dev/player_terminology_contract.md` mit Liste der noch offenen Dateien |
| E7 | Menütext folgt dem Pausenstand; Pause mit Bildrahmen und großem Band; Kartensteuerung über F1 und Knopf "Steuerung (F1)" | `global_escape_menu.gd`, `world_pause_indicator.gd`, `data/contextual_help_catalog.json` |

## Nicht-Ziele

Keine Schlüssel, IDs oder Signalnamen geändert. Keine Tastenumbelegung. Neu ist nur F1 für die Kartensteuerung (E7). `mission_tactical_sandbox_controller.gd` und die Dateien von Paket A bleiben unberührt.

## Zustandsbesitz

Unverändert. Alle Änderungen sind Anzeige. C4 filtert in der Lese-Projektion; der Erzeuger im Controller und das Protokoll selbst bleiben.

## Relevante Contracts / Dokumente

`docs/dev/ui_native_design_contract.md`, `docs/dev/contextual_help_popup_ux_contract.md`, `docs/dev/world_pause_contract.md`, `docs/dev/player_terminology_contract.md` (neu).

## Betroffene Dateien

Siehe Tabelle unter Umfang. Für C5 zusätzlich Credit-, HUD-, Flugdeck- und Editor-Texte; Prüfer, die alte Texte erwarteten, sind nachgezogen.

## Akzeptanzkriterien

`scripts/tests/usability_m1_paket_c_verifier.gd` grün (je Befund mindestens eine Prüfung), Bildbelege 1280×720 und 1920×1080.

## Lokale Prüfung

Godot 4.6.2, Wegwerfprofil je Lauf. Gemessen nach dem Rebase auf Paket A (`b793f7f4b`).

- Neu: `usability_m1_paket_c_verifier` 40/0; Fenster 1280×720 und 1920×1080 je 37/0 (vor dem Schiffschip-Zusatz).
- Rot-Nachweis: gegen den alten Produktivcode 10 bestanden / 24 durchgefallen; E6 gegen den Stand davor: `paket_c` 38/2, `ammo_meta_flow` 50/2. Die D1-Prüfungen "Untermenü verschiebt nicht" und "? zeigt stehende Hilfe" waren auch auf altem Code grün.
- Nachbarn grün: `ammo_meta_flow` 52/0, `ui_shell` 242/0, `flugdeck_o8` 143/0, `flugdeck_layout_v2` 145/0, `homebase_shell` 107/0, `smart_mobile_o6` 58/0, `standing_freight` 115/0, `standing_orders_board` 14/0, `standing_orders` 133/0, `mission_success_d3` 61/0, `side_jobs_board` 51/0, `side_jobs_campaign_flow` 98/0, `side_jobs_rules` 119/0, `campaign_debt` 84/0, `cash_calendar_o11` 202/0, `tanker_emergency_rules` 172/0, `tanker_emergency_flow` 114/0, `ammo_supply` 151/0, `commodity_market` 124/0, `usability_m1_paket_a` 54/0, `usability_m1_paket_d` 23/0, `usability_e346` 16/0, `world_pause` 36/0, `ui_motion` 65/0, `mission_hud_o10` 298/0, `task_1142` 78/0.
- Vorbestehend rot (gleich auf der Basis): `task_263` 2 Fehler, `task_267` 14057/7, `task_275` 149/1, `task_266` 545/4, `task_526` 40/1, `task_529` 38/4, `task_566` 29/4, `ui_native_r3` 6 Fehler, `campaign_bankruptcy_visit` 57/1; Zeitüberschreitung: `tanker_emergency_ui`, `review_completion_ux`, `astra_campaign_fixes`, `campaign_housing_legacy` (je 53 bestandene Prüfungen vorher und nachher).
- Offen: `campaign_craft_loss_crew` und `campaign_bankruptcy` — hängt bzw. Zeitüberschreitung, Ursache offen, Gegenmessung auf `origin/main` unvollständig. Stand nach 300 s: `craft_loss_crew` 113 bestandene Prüfungen (Basis 124), `bankruptcy` 80 (Basis 87, vor der Textkorrektur in diesem Prüfer gemessen).
- Bildbelege (Fenster, nicht im Repository): Hauptmenü mit Hilfefeld, Ersetzen-Dialog, Einstellungen, Pause, Kartensteuerung.

## Befund zu E7

„Einsätze laufen weiter“ stimmt: Esc pausiert nach `world_pause_contract.md` Regel 4 nicht. Falsch war der Satz bei aktiver P-Pause; er folgt jetzt dem Stand von `WorldPause`.

## Risiken / offene Punkte

- C5: Truppnamen bleiben die Kürzel FT1, FT2; Farben (Blau, Rot) sind im Code Kennfarben, keine führenden Namen. Nicht angeglichene Dateien stehen im Begriffsvertrag. Nach Paket A stehen noch „Cr“ in `singleplayer_supply_state.gd`, `singleplayer_services_presenter.gd` und `polisa_station_screen.gd`; `campaign_hint_arrows.json` sagt noch „Fireteam“ und „Ausführen“, der Knopf heißt jetzt „GO“.

- C2: Der Controller setzt eigene Tooltips zusammen (mit " | ", "Source:", "Requires selected local fireteam", "host controls mission commands", "zuegig" im Beschriftungstext, Feuerregeln in Umschrift). Diese Datei gehörte nicht zum Auftrag.
- C1: Der englische Ablehnungs-Tooltip im Mehrspieler (`authority_tooltip_text`) bleibt.
- C6: "bestaetigt", "Ausruestung angelegt" und Dezimalpunkte beim Tanken stehen auch nach Paket A noch in `singleplayer_supply_state.gd` und `singleplayer_services_presenter.gd`. `save_lock.gd` und `world_pause_runtime.gd` haben keine sichtbare Umschrift. Weitere Reste: `selected_fireteam_decision_presenter.gd` ("Zurueck", "Vorruecken"), `start_roster_generator.gd` ("Bestaetigung").
- D1: Dass das "?" tot wirkte, weil die Erklärung beim Verlassen des Knopfs verschwand, ist aus dem Code abgeleitet; im echten Fenster mit Maus zu bestätigen.
- D3: Die Tastenbelegung bleibt nur lesbar; Umbelegen ist eine neue Funktion.

## Nachtrag 05.12.2026: „ship“ auf der Sternkarte und englische Ladetipps

- Ursache „ship“: Ohne bekannten Anzeigenamen zeigten Schiffsschild, Flugzeile und `craft_title` die interne `craft_id`. Sichtbar wurde das in den Warp-Belegen, deren Probe das Schiff `ship` nennt und keine Namen setzt. Vorher „ship“; nachher Schild und Flugzeile „Dropship“, `craft_title` ohne Anzeigenamen „Dropship · Entermesser“ bzw. „Schiff“. Gesetzte Namen („Dropship 1 · Entermesser“) bleiben.
- Hilfekatalog: 101 Einträge (336 Zeilen und Titel) waren englisch, darunter die Ladetipps mit Status `ready`. Jetzt deutsch nach `player_terminology_contract.md` und den Namen im HUD; interne Klassen- und Tasknamen entfallen aus den Spielertexten. IDs und Schlüssel unverändert.
- Prüfung (headless): `textreste_paket_c_verifier` rot 40/5, grün 45/0. `task_265` 1300/2 (zwei Textanker auf Deutsch nachgezogen), `task_263` 4470/2, `task_266` 545/4, `task_267` 14057/7, `star_map_o9_verifier` 3 FAIL, `usability_m1_paket_c` 38/2; die roten Werte sind vorbestehend und vorher gleich.
- Offen: kein Bildbeleg; Zeilenumbruch der deutschen Texte im Hilfefeld und Ladebildschirm im Playtest ansehen. Dieselbe Rückfallstelle auf die Kennung steht noch in `orbit_area_canvas.gd` und `location_presence_projection.gd`; `mission_command_hierarchy_contract.gd` hat noch englische Knopfnamen.
