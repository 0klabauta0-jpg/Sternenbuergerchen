# UI-Baukasten: einheitliche Fensterrahmen und Bedienelemente (06.12.2026)

## Ziel / Problem
Der Nutzer wünscht einen eigenen UI-Baukasten im Sinne des Kenney-UI-Packs (`Assets/kenney_ui-pack/`), aber im eigenen Stil: „Fensterrahmen … für einheitlichen Guss, der nicht nach KI-Slop aussieht … schicker … Sci-Fi, Star-Citizen-like“.
Heute bauen die Fenster ihre Rahmen verstreut aus `StyleBoxFlat` (27 Dateien unter `scripts/ui/`, rund 150 Aufrufe von `StyleBoxFlat.new`, `build_flat_stylebox`, `new_box`), mit gerundeten Ecken und uneinheitlichen Zuständen.

## Sinnhaftigkeit / Ursache
Es gibt Farben (`UiTokens`) und Stilhelfer (`TacticalUITheme`, `UiShellStyle`), aber keine gemeinsamen Rahmenformen. Jedes Fenster entscheidet Linie, Ecke und Zustände selbst.

## Umfang
1. Stilvorschlag mit drei Mustertafeln (2D-Entwurf), Nutzerwahl. Ablage: Notizordner des Dirigenten, `ui_baukasten/`.
2. Nach der Wahl: 9-Slice-Rahmen als SVG mit `.import` unter `Assets/curated/ui_baukasten/`, Theme als `.tres`, geliefert über `TacticalUITheme.get_theme()`.
   Bauteile: Fensterrahmen, Kopfzeile, Knopf (normal, überfahren, gedrückt, aktiv, gesperrt, Fokus), Icon-Knopf, Reiter, Eingabefeld, Auswahlliste, Fortschrittsbalken, Tooltip, Trennlinie.
3. Pilot: genau ein Fenster (Werkstatt in der Heimatbasis), Vorher/Nachher bei 1920×1080.
4. Verifier: Theme lädt, alle Bauteile vorhanden, Pilotgrößen bleiben gleich.

## Nicht-Ziele
- Keine weiteren Fenster vor Freigabe durch Nutzer und Dirigent (parallel arbeiten Sitzungen an Heimatbasis-UI, Leute & Material, Befehlsleiste).
- Keine zweite Theme-Architektur, keine Änderung an Zustandsbesitz, Commands oder Layout-Rects.
- Tripo nur für Zierteile und nur nach Credit-Freigabe; Flächenrahmen werden gezeichnet.

## Relevante Dokumente
`STILGUIDE.md` (Palette), `docs/dev/graphics_reference_revision_contract.md` (Bildstatus), `docs/dev/ui_native_design_contract.md` (`TacticalUITheme` als einzige Theme-Quelle, Fokus/Auswahl/Hover getrennt), `scripts/ui/ui_tokens.gd`, `scripts/ui/tactical_ui_theme.gd`, `scripts/ui/shell/ui_terminal_panel.gd`.

## Akzeptanzkriterien
- Nutzer hat eine Tafel gewählt: **A · Panzerplatte** (06.12.2026, nach zweiter Runde mit Rahmenband, Lämpchen und Einsatz-HUD-Ausschnitt).
- Theme lädt ohne Fehler; jedes Bauteil hat seine StyleBoxen für alle genannten Zustände.
- Pilotfenster sieht im nativen Bild wie die gewählte Tafel aus; Mindestgrößen und Rects der Pilotcontrols sind vorher/nachher gleich.
- Fokus, Auswahl, Hover und gesperrt bleiben unterscheidbar.
- Assets mit `.import` in git.

## Umsetzung (Panzerplatte)
- Formen: 24 SVGs unter `Assets/curated/ui_kit/panzerplatte/` mit `.import`, erzeugt von `quelle/make_svgs.py`. Fensterrahmen 160×160 mit Kopfband 54 px, Seiten 10 px, unten 12 px, Eckplatten mit Schrauben, Ockermarke im linken Seitenband (frei von der Titelschrift), Lüftungsschlitze; 9-Slice-Randfelder 34/60/34/34. Leuchten ohne SVG-Filter (halbtransparente Fläche dahinter).
- Theme: `UiKit.build_theme()` (`scripts/ui/kit/ui_kit.gd`) ist die Quelle, `scripts/tools/build_ui_kit_theme.gd` speichert `panzerplatte_theme.tres`. Zugriff über `TacticalUITheme.get_kit_theme()`.
- Bestandsfenster setzen Overrides, die ein Theme nicht überschreibt. `UiKit.apply(root, an)` tauscht sie einmalig gegen die Kit-Fassungen, merkt sich die Originale und übernimmt deren Innenabstände; `apply(root, false)` stellt sie wieder her. Rollen aus Meta (`window`, `title`, `screen`) oder Knotentyp und Originalstil (Karte gewählt/wählbar/gesperrt aus der Randbreite, Hauptaktion aus der Ockerfläche).
- Lämpchen: eigene `Panel`-Knoten mit Variation `KitLampGruen/Ocker/Cyan/Aus` in einer Fassung `KitLampSlot`; `UiKit.set_lamp()` schaltet. Im Pilot reine Anzeige (Gerät an, Bereitschaft, aus), kein Spielzustand.
- Pilot (auf main seit eb33b6688), Paket 1 erweitert: `UiShellDrawer.KIT_WINDOW_IDS`; beim Öffnen `_apply_kit()`, beim Zurückgeben des Inhalts wird abgelegt. Der Presenter ruft nach einem Kartenstilwechsel `UiKit.refresh_if_active(_cards)` (eine Zeile).
- Zustandsbesitz unverändert: Kit liest nur vorhandene Stile, keine Commands, keine Rects, keine Sichtbarkeit.

## Ausbau in Paketen (Nutzer 06.12.: „durchgängig … Sternkarte, überall“)
Jedes Paket wird vor Beginn auf main neu aufgesetzt, liefert Vorher/Nachher-Bilder, hält Größen und Lagen gleich und wird einzeln pushbereit gemeldet.
1. **Basis-Streifenfenster:** Werkstatt, Bauen, RRR-Service, Flugdeck, Datenterminal, Aufbau & Einkauf (`KIT_WINDOW_IDS`). Nachtrag: Leute & Material (`people`) nach Abschluss der Personalfenster-Arbeit; Hinweiskarte am Pfeil und Rucksack-Ziehfläche unverändert (`hint_card_at_arrow_verifier`, `personnel_badges_storage_bar_verifier`).
2. **Sternkarte und Polisa:** Sternkarten-Streifen (Hilfe, Treibstoff) und ihre Tafeln, Polisa-Screens, Dialoge.
   - **2a Sternkarte (erledigt):** Systembaum, Zielfeld und Schiffsspalte als durchscheinende Spaltenplatte (`KitColumn`, `spalte.svg`; Sterne und Bahnen bleiben sichtbar, Vorgabe O9 Korrektur 4). Gewählte Baumzeile mit Ockerkante und Marke im linken Band (`KitRowSelected`, `zeile_gewaehlt.svg`), damit das Augen-Zeichen rechts frei bleibt. Kartenknöpfe und „Gesamtansicht“ als Metallknopf, Filter-Chips als Umschaltplatte (`KitToggleButton`, aus gedämpft, an hell). Streifen Hilfe und Treibstoff (`help`, `fuel`) als Kitfenster mit Lämpchen. Die Karte selbst, die Leiste links und die Hinweiskarte bleiben unverändert. Später gebaute Knoten (Ortsknöpfe, Schiffskarten, umgehängte Schiffsliste) kleidet die Sternkarte über `SceneTree.node_added` gesammelt einmal pro Frame nach, nicht durch Abfragen. `KIT_ENABLED` in `star_map_screen.gd` schaltet das Kit für die Sternkarte ab.
   - **Nachkleiden neu gebauter Knoten (Vorgabe Dirigent 06.12.):** Was ein Fensterbesitzer nach dem Öffnen neu baut, erscheint sofort in der Panzerplatte, nicht erst beim nächsten Öffnen. `UiKit.watch(root)` hört auf `SceneTree.node_added` und kleidet root bei neuen Knoten darunter einmal gesammelt (deferred) nach. Ein Abfragen pro Frame gibt es nicht. Theme-Vererbung allein reicht nicht, weil die Besitzer eigene Stil-Overrides setzen. Gilt für alle Kit-Streifenfenster (`UiShellDrawer._apply_kit`) und die Sternkarte. Prüfer `ui_kit_nachbau_verifier` (15/0): Leute & Material öffnen, der Besitzer baut Personenzeilen neu, danach tragen alle neuen Knöpfe das Kit. Dazu kommen ein Nachbau in der Werkstatt und die Gegenprobe ohne Kit. Ohne `watch` werden 5 Prüfungen rot.
   - **Kosten des Nachkleidens (Vorgabe Dirigent 06.12.):** `SceneTree.node_added` feuert spielweit. Deshalb hängt nur ein einziger statischer Verteiler (`UiKit._on_node_added`) daran, und zwar nur, solange ein Kit-Root beobachtet wird. Ein Streifenfenster beobachtet nur, solange es offen und sichtbar ist (Schließen, Verbergen und Austritt aus dem Baum trennen). Die Sternkarte beobachtet nur, solange sie sichtbar ist. Mit dem letzten Root wird der Verteiler getrennt. Erste Prüfung O(1): Nicht-Controls (Kartenstücke, Figuren, Effekte) fallen sofort heraus. Nur Controls laufen gegen die kleine Root-Menge (höchstens etwa 6). Messung mit `ui_kit_watch_kosten_probe` (kopflos, `mission_reactivity_test.tscn` mit 1835 Knoten, Ladezeit = Einhängen + 30 Frames):

     | Lauf | Verteiler | Aufrufe | davon Controls | Nachkleidungen | Zeit im Verteiler | Ladezeit |
     |---|---|---|---|---|---|---|
     | ohne Kitfenster (1) | aus | 0 | 0 | 0 | 0 µs | 4884 ms |
     | Werkstatt offen (schlechtester Fall) | an | 1937 | 636 | 0 | 3138 µs | 4505 ms |
     | ohne Kitfenster (2) | aus | 0 | 0 | 0 | 0 µs | 4141 ms |

     Im normalen Spiel ist beim Einsatzstart kein Kitfenster sichtbar, also kostet es nichts. Im schlechtesten Fall sind es 3,1 ms für 1937 Aufrufe, rund 1,6 µs je Aufruf. Das ist weniger als 0,1 % der Ladezeit und liegt unter dem Rauschen zwischen den Läufen (4,1–4,9 s). `ui_kit_nachbau_verifier` prüft zusätzlich: Fenster zu bzw. verborgen heißt Verteiler getrennt, wieder offen heißt wieder verbunden.
   - **2b Polisa und Dialoge (erledigt):** ohne Einstellungsfenster (übernimmt die Sitzung „Tastenbelegung“).
     - Polisa-Station: Menü und Laden sind deckende Tafeln (neue Rolle `plate`, `tafel.svg` mit Stahlkante und Schrauben). Die Tafel ist deckend, weil hinter der Station die 3D-Szene läuft. Knöpfe tragen Metallplatten, Produktkarten den Kitrahmen. Nachkleiden (`UiKit.watch`) nur, solange die Station sichtbar ist. Seitenwechsel bauen die Karten neu, und sie erscheinen sofort im Kit.
     - Dialoge: alle fünf Rückfragen und Hinweise des Hauptmenüs (Beenden, Kampagne ersetzen, Stand an der Basis, Startfehler, Skirmish-Startbudget). Dialoge sind `Window`, keine `Control`; darum `UiKit.apply_dialog`. Es kleidet Inhaltsfläche und eingebetteten Rahmen als Tafel (Innenabstände vom Original), färbt den Titel in Titelfarbe, macht OK zum Hauptknopf und Abbrechen sowie Zusatzknöpfe zu Metallplatten. Die interne Knopfleiste wird einzeln gekleidet, eigener Inhalt über `apply`. `_set_box`, `_set_color` und `_unskin` nehmen dafür Control oder Window (untypisiert). Die Missions-PopupPanels gehören zu Paket 3.
     - Größen: Bei allen 61 sichtbaren Controls der Station und bei allen Dialogen sind Fenster- und Knopfgrößen mit und ohne Kit gleich.
     - Prüfer: `ui_kit_polisa_verifier` 13/0 und `ui_kit_dialoge_verifier` 46/0 (beide neu). Bildbelege kommen aus `ui_kit_polisa_capture_probe` und `ui_kit_dialoge_capture_probe` (1920×1080).
     - Nebenbefund (vorbestehend, auch ohne Kit): Der Skirmish-Startbudget-Dialog wird 2861 px hoch (kopflos 3186 px). Die umbrechende Beschreibung im Fenster kennt beim ersten Layout noch keine Breite. **Behoben** (eigener Commit): Die Beschreibung hat eine feste Umbruchbreite von 580 px. Das Fenster öffnet mit 740 × 500 wie angefordert, der Knopf „Zurück“ ist erreichbar. Prüfer `skirmish_points_dialog_hoehe_verifier` 6/0 (ohne Fix 5/1). `campaign_replace_render_verifier` scheitert mit und ohne Dialog-Kit an seiner 20-s-Frist für den ersten Kampagnenstart, denn die Basis ist erst nach 20,5–23,8 s bereit.
2c. **Icons Sternkarten-Leiste und Kopfzeile (Übergabe der Befehlsleiste, 06.12.):** Voraussetzung ist der Merge von `claude/befehlsleiste-icons` (`ui_icons_render`, `CommandIconSet.get_icon`). Leiste (`ui_shell_rail.gd`, gemeinsam für Sternkarte und Heimatbasis): Sie bleibt beim Strich, solange `karte`, `reichweite` und `auge` fehlen, denn eine gemischte Leiste wirkt uneinheitlich. `add_entry(..., full_color)` wird schon vorbereitet (aktiv `WHITE`, sonst Alpha 0,72 statt modulate-Färbung). Kopfzeile (`ui_shell_header.gd`): Die 20-px-Zeichen werden farbig (`kasse` → `credits`, `termine` → `kommendes`, Spritanzeige → `sprit`). Die 16-px-Münze bleibt Strich (Regel: ab 20 px lesbar). Übergabenotiz `ui_baukasten/UEBERGABE_ICONS_LEISTE_KOPFZEILE.md` im Dirigenten-Notizordner. **Erledigt:** Kopfzeile farbig (Termine-Knopf und Fensterköpfe Kasse und Kommendes, Größen unverändert). Die Spritanzeige bleibt vorerst ohne Zeichen; ein `sprit`-Icon würde die Kopfzeile verbreitern. `full_color` in der Leiste ist vorbereitet, aber noch nicht genutzt. Prüfer `ui_kopfzeile_farbicons_verifier` 10/0, Bildbeleg `ui_kopfzeile_farbicons_capture_probe`.
3. **Einsatz-HUD:** Truppkarten, Befehlskacheln, Knopfreihen Haltung/Feuer, Band unten. Entwurf geparkt auf dem lokalen Zweig `wip/ui-kit-hud-entwurf`: Die HUD-Stilquelle fragt `UiKitHud` (kein nachträglicher Tausch, weil die HUD-Stile Dirty-Metas prüfen). Offen dort: gewählte Knöpfe im Zustand pressed brauchen die Ockerplatte, die Bandkante muss kräftiger werden. Vor Paket 3 auf die Befehlsleisten-Änderungen in `mission_a5_hud_layout.gd` aufsetzen; Icon-Form „Silhouette“ (Nutzerwahl) mit der Befehlsleiste abstimmen.
   - **3a erledigt (Theme und Rahmen):** Der Entwurf ist auf main gebracht und ohne Konflikt eingespielt. Die HUD-Stilquelle fragt `UiKitHud` an drei Stellen: `_style_parameter_button`, `_style_tile` und `_style_team_card` in `mission_a5_hud_layout.gd`. Dazu kommt eine Zeile in `_apply_native_a5_fireteam_card` (Controller). Die Aktualisierungspfade (`world_status`, `primary_secondary`, Signaturen) bleiben unberührt; daran arbeitet die Einsatzkarte-Sitzung.
     - Gewählte Haltung, Feuerart und Kachel sind Umschaltknöpfe im Zustand pressed. Sie zeigen jetzt auch dort die Ockerkante (`knopf_gewaehlt.svg`, Linie 2 px) statt der dunklen Druckplatte.
     - Das Band unten hat eine kräftigere Metallkante: 10 statt 7 px, helleres Fasenlicht, größere Schrauben.
     - Alle Truppkarten tragen den Metallrand, auch die große Karte des gewählten Trupps. Die Auswahl zeigen allein die Amber-Eckwinkel, denn laut O10 Runde 5 gibt es an der Truppkarte nur eine Amber-Ebene je Bedeutung. Die gewählte Kartenfassung des Entwurfs mit Ockerlinie ist darum entfallen.
     - Lagen und Größen sind gleich. Bei `AllFireteamsButton` kippt die Mindestgröße (28×24 ↔ 40×32) schon beim Cache-Rücksetzen ohne Kit, die Lage bleibt dabei gleich. Der Prüfer weist das gesondert aus.
     - Stilobjekte sind zwischengespeichert. Drei weitere `_update_ui` behalten dieselben Boxen, es gibt also keinen Neubau pro Refresh.
     - Prüfer: `ui_kit_hud_verifier` 11/0 (mit `UI_KIT_HUD=0` 4/7). Bildbeleg: `ui_kit_hud_capture_probe` (1920×1080).
     - Nachbarprüfer kitfähig gemacht, ohne ihre Aussage zu ändern. `mission_hud_o10_verifier` erwartet „kein Amber-Rand“ jetzt auch als neutrale Kitplatte. `reference_polish_r3_20261106_command_style_owner_verifier` liest Stile als StyleBox statt StyleBoxFlat; vorher warf das 180 Skriptfehler bei trotzdem grünem Ergebnis.
   - **3b erledigt:** Folgende Knöpfe sind jetzt im Kit: „Plan“, die Symbolknöpfe der großen Truppkarte (Kamera zum Trupp, Details, Funk), „Alle Trupps“ und „Aufsitzen“. Ihre Stile setzen die Besitzer nur einmal; `UiKitHud.dress_button` steht darum direkt nach der jeweiligen Stilfunktion im Layoutlauf.
     - Die Funktion merkt sich die Originalstile und erkennt, wenn ein Besitzer neu stylt. Overrides setzt sie nur bei Änderung. Ohne Kit stellt sie die Originale wieder her.
     - „Plan“ ist ein Umschalter: aus als Metallplatte, an mit Ockerkante wie die gewählte Haltung.
     - „Alle Trupps“ wird im Lauf von `MissionShellHud` gekleidet, weil das der letzte Besitzer ist. Dessen Prüfung „kein Amber-Rand“ nimmt die neutrale Kitplatte als Rahmenstil an.
     - Nebenbefund (vorbestehend, auch ohne Kit): Controller (`style_tactical_button`) und `MissionShellHud` stylen „Alle Trupps“ in jedem `_update_ui` abwechselnd mit verschiedenen Innenabständen. Daher kippt die Mindestgröße zwischen 28×24 und 40×32, und es entstehen neue Stilobjekte je Lauf. Ohne Kit tun das auch die Haltungs- und Feuerknöpfe; mit Kit sind diese durch den Zwischenspeicher stabil. Die Bereinigung gehört zur Aktualisierungslogik, nicht zu diesem Paket.
   - **3c erledigt:** Die Symbolknöpfe auf den Minikarten der übrigen Trupps (Kamera zum Trupp, Funk) sind im Kit. Gekleidet wird in `MissionShellHud._refresh_funk_switches`, nach dem letzten Stilbesitzer des Funk-Knopfs; der Controller bleibt unberührt.
     - Prüfer: `ui_kit_hud_verifier` 15/0 (mit `UI_KIT_HUD=0` 5/10). `funk_schalter_20261128_verifier` 200/0; dessen Prüfung „Klickfläche = ganzer sichtbarer Knopf“ nimmt die deckende Kitplatte ohne Randerweiterung an.
     - Prüfer: `ui_kit_hud_verifier` 14/0 (mit `UI_KIT_HUD=0` 5/9). `mission_hud_o10_verifier` ist für „Alle“ kitfähig gemacht und hat die gleiche Aussage.

## Betroffene Dateien
`Assets/curated/ui_kit/panzerplatte/*` (SVG, `.import`, Theme, Quelle), `scripts/ui/kit/ui_kit.gd`, `scripts/tools/build_ui_kit_theme.gd`, `scripts/ui/tactical_ui_theme.gd` (Zugriff), `scripts/ui/shell/ui_shell_drawer.gd` (Pilothaken), `scripts/meta/singleplayer_services_presenter.gd` (eine Zeile), `scripts/tests/ui_kit_panzerplatte_verifier.gd`, `scripts/tests/ui_kit_vorher_nachher_capture_probe.gd` (Bildbeleg). Paket 2a: `scripts/ui/star_map_screen.gd` (Kitwurzeln, Nachkleiden), `scripts/ui/space_wing_panel.gd` (eine Zeile: Reiter nach dem Loslassen nachkleiden), `scripts/tests/ui_kit_sternkarte_verifier.gd`, `scripts/tests/ui_kit_sternkarte_capture_probe.gd` (Bildbeleg). Paket 2b: `scripts/ui/polisa_station_screen.gd` (Kitwurzeln Menü und Laden), `scripts/ui/main_menu_screen.gd` (`_kit_dialog`), `Assets/curated/ui_kit/panzerplatte/tafel.svg`, `scripts/tests/ui_kit_polisa_verifier.gd`, `scripts/tests/ui_kit_dialoge_verifier.gd`, `scripts/tests/ui_kit_polisa_capture_probe.gd` und `scripts/tests/ui_kit_dialoge_capture_probe.gd` (Bildbelege). Paket 3a: `scripts/ui/kit/ui_kit_hud.gd`, `scripts/ui/mission_a5_hud_layout.gd` (drei Stilstellen), `scripts/tests/mission_tactical_sandbox_controller.gd` (eine Zeile), `Assets/curated/ui_kit/panzerplatte/{band,hud_karte,knopf_gewaehlt}.svg`, `scripts/tests/ui_kit_hud_verifier.gd`, `scripts/tests/ui_kit_hud_capture_probe.gd`. Paket 3b: `scripts/ui/kit/ui_kit_hud.gd` (`dress_button`, Art `toggle`), `scripts/ui/mission_a5_hud_layout.gd` (Symbolknöpfe, Aufsitzen, Plan), `scripts/ui/mission_shell_hud.gd` („Alle Trupps“; 3c: Kamera- und Funkknöpfe der Minikarten), `scripts/tests/funk_schalter_20261128_verifier.gd` (Klickflächenprüfung kitfähig).

## Nebenbefund
`Assets/curated/ui_icons/*.svg` lagen ohne `.import` in git. **Erledigt** außerhalb dieses Tasks: Stand 06.12. sind alle 75 SVG mit `.import` erfasst.

## Stand bei Abschluss (06.12.2026)
Erledigt: Pilot Werkstatt, Paket 1 (Fenster der Basis), 2a (Sternkarte), Nachkleiden mit Kostenmessung, 2c (farbige Icons in der Kopfzeile), 2b (Polisa, Hauptmenü-Dialoge, Fix der Höhe des Skirmish-Dialogs), 3a/3b/3c (Einsatz-HUD).

Offen:
- **Leiste (Sternkarte und Basis):** Sie bleibt beim Strich, bis die Icons `karte`, `reichweite` und `auge` im Icon-Satz sind. `add_entry(..., full_color)` ist vorbereitet; danach die Einträge umstellen und ein Bild machen.
- **Einstellungsfenster:** Es liegt bei der Sitzung „Tastenbelegung“ und ist noch nicht im Kit.
- **Spritanzeige:** Sie bleibt Text, ohne Icon (Entscheidung des Dirigenten).
- **Einsatz-HUD:** Der Detail-Popup der Truppkarte (`A5TeamDetailsPopup`, PopupPanel) und die übrigen Missions-Popups sind noch nicht im Kit.
- **„Alle Trupps“:** Controller und `MissionShellHud` stylen den Knopf in jedem `_update_ui` abwechselnd (Mindestgröße 28×24 ↔ 40×32). Der Befund ist an die Einsatzkarte-Sitzung übergeben, denn er gehört zur Aktualisierungslogik.
- **Vorbestehend rote Prüfer, mit und ohne Kit gleich:**
  - `ui_a5_native_hud` und `ui_a5_reference_groups` (alte Layoutverträge)
  - `task_180_mission_drop_light_fixed_hud_layout` 77/21
  - `compact_team_actual_boarding` 91/6
  - `task_257_button_reachability_and_interaction` 334/19
  - `campaign_casualty_player_boarding` (Zeitüberschreitung)
  - `campaign_replace_render_verifier` (20-s-Frist beim ersten Kampagnenstart)

## Lokale Prüfung
Verifier headless; Vorher/Nachher-Bild nicht headless bei 1920×1080.

## Risiken / offene Punkte
- 9-Slice mit Eckschnitt: Schnittgröße muss im Randfeld liegen, sonst verzerrt der Schnitt bei kleinen Knöpfen.
- Variante B (Glas) braucht für Unschärfe einen Shader-Durchgang pro Fenster.
- Bis alle Fenster umgestellt sind, stehen alter und neuer Stil nebeneinander.
- Abstimmung mit der Sitzung „Befehlsleiste“ (Notiz `ABSTIMMUNG_BEFEHLSLEISTE.md` im Dirigenten-Notizordner): Befehlskacheln 64 px (52 in der kleinen Stufe) mit Icon 18–19 px, Knopfreihen 28 px mit Icon 12 px, Anflugkarte 30×26. Icons bleiben Strich-SVG 24×24 aus `UiShellIcons` (Strich 1,6, weiß, per `modulate` gefärbt) und passen damit zum Kit. Deren `_style_tile` und `_style_parameter_button` wandern erst mit der Freigabe des Einsatz-HUDs in den Baukasten; bis dahin unverändert.
