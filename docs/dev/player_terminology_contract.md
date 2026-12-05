# Spielerbegriffe — Vertrag (05.12.2026)

Entscheidung des Nutzers zu Befund C5 aus `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`. Gilt für alle sichtbaren Texte. IDs, Schlüssel, Knoten- und Signalnamen bleiben, wie sie sind (`fireteam_id`, `TakeButton` usw.).

| Sache | Gilt | Nicht mehr |
|---|---|---|
| Gruppe | **Trupp**. Kurzbezeichnung im Einsatz: `FT1`, `FT2` | Fireteam |
| Mitglieder | **Operatoren** (Einzahl: Operator) | Operators |
| Schiff, das Leute absetzt | **Dropship** (Rolle) | Truppschiff, Landungsschiff |
| Schiffsklasse | **Entermesser** (Typ, wie Cutlass). Anzeige: `Dropship 1 · Entermesser`. Eigene Namen: `Entermesser · <Name>`. Besitzer des Anzeigenamens ist `FrontierShipVisuals.get_ui_display_name` (Umstellung in Paket A); keine eigenen Ersetzungen anderswo | `Entermesser 1` als Name |
| Geld | **Credits**, ausgeschrieben | Cr, Kredite |
| Befehl 2 | **Halten** | Verteidigen, Defend |
| Befehl 4 | **Nehmen** | Einnehmen, Take |
| Plan auslösen | **GO** (Taste G) | „Ausführen“ als Knopfname |
| Anflugrichtung | **NW, NE, SW, SE**; im Tooltip das deutsche Wort (Nordwesten, Nordosten, Südwesten, Südosten) | NO, SO |

„Kredit“, „Kreditrahmen“ und „auf Kredit“ meinen Schulden und bleiben.

Truppfarben (Blau, Rot, …) sind Kennfarben, keine Truppnamen.

## Noch nicht angeglichen (Stand 05.12.2026)

Bei der nächsten Änderung an diesen Dateien mitziehen (Stand nach Paket A): „Cr“ in `singleplayer_supply_state.gd`, `singleplayer_services_presenter.gd` und `polisa_station_screen.gd`; „Fireteam“ und „Ausführen“ als Knopfname in `campaign_hint_arrows.json`; zusammengesetzte HUD-Texte in `mission_tactical_sandbox_controller.gd`; die englischen Altansichten in `homebase_screen.gd` und `fob_screen.gd`, die englischen Einträge in `data/contextual_help_catalog.json` und die Namen der Übungsszenarien.

Im kompakten Schiffschip (`ui_shell_side.gd`) steht bei „Dropship N · Typ“ nur „Dropship N“, der volle Name im Tooltip.
