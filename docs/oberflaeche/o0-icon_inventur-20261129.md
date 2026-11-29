# O0 Icon-Inventur (Stand main 03aff7237, nur gelesen)

Kurz: Die Zeichen kommen aus drei Wegen. (1) Strichzeichen als SVG-Text im GDScript, zur Laufzeit gerastert (kein .import). (2) Zugeschnittene Bild-Atlanten (AtlasTexture auf PNG). (3) Schriftzeichen in Knopf- und Label-Texten (▸ ▾ ✓ ✕ × usw.). Kenney-Pakete liefern fast nur Schiffs-/Plattform-Bilder und Modelle; nur ein Zeichen daraus ist im Spiel sichtbar (target_marker.png im Einsatz-HUD).

## 1. Quellen im Code

| Quelle (scripts/...) | Wie gezeichnet | Zeichen | Namen | Aufrufer (Datei:Zeile) |
|---|---|---|---|---|
| ui/homebase_navigation_icons.gd (52 Z.) | 8 als SVG-Text im Skript (Linien 24x24, Strich #f4f2e9, Akzent #edbb6c, `Image.load_svg_from_string(..., 2.0)` -> ImageTexture, Cache). 5 als AtlasTexture-Ausschnitt aus `res://art/homebase_ui_study_20261112/icon_study.png`. `jobs` = Alias auf menu_equipment `satellite_chip`. | 14 Namen | SVG: build, workshop, inventory, data, service, nav_collapse, nav_expand, details. Atlas: base, personnel, squad, mission, map. Alias: jobs | meta/homebase_operations_presenter.gd:1844 (`_nav_style`), :1932, :1952 (Einklapp-Knopf); Schlüssel aus :294, :319 (jobs/base/personnel/squad/mission/map), :358 (service), :364 (details), :419 (build/workshop/inventory/data); ui/editor_tool_icons.gd:5 (nav_collapse/expand) |
| ui/native_ui_icons.gd (49 Z., class_name NativeUIIcons) | 6 als AtlasTexture-Ausschnitt aus PNGs in `Assets/curated/ui_native_r1/`; 10 als SVG-Text (`ORDER_GLYPHS`, 48x48, Strich #eee3c4, 3 px) | 16 | PNG: move, defend, take, flank, dropship, loadout. SVG: order_target, order_clear, order_delete, order_sort, order_go, nav_home, nav_person, nav_team, nav_planet, nav_mobile | ui/mission_a5_hud_layout.gd:7, :315 (ICON_IDS für Move/Take/Hold/Flank/Target/Clear/Delete/Sort/Go-Knöpfe), :988; meta/explorable_homebase.gd:37, :280 (move, dropship, loadout, order_delete); meta/meta_ui_skin.gd:5, :265 (Überschrift-Icon). nav_home/person/team/planet/mobile: **kein Aufrufer** außerhalb der Datei gefunden (tot) |
| ui/menu_equipment_icons.gd (17 Z.) | AtlasTexture-Zelle aus einem Bogen `Assets/curated/ui/menu_equipment_20261110/icons_01.png` (3 Spalten x 2 Zeilen, Zellgröße aus Bildmaß/Teiler) | 7 Namen auf 6 Zellen | armor_light, rifle, pistol, medictool, mining_tool, satellite_chip (= outpost_chip) | meta/character_sheet_view.gd:251; meta/singleplayer_job_board_presenter.gd:6, :323; meta/singleplayer_services_presenter.gd:7, :236; ui/components/personnel_inventory_panel.gd:7, :443; ui/polisa_station_screen.gd:3, :178; ui/homebase_navigation_icons.gd:7 |
| ui/editor_tool_icons.gd (55 Z.) | SVG-Text im Skript (24x24, wie homebase_navigation_icons), `apply_icon()` setzt `icon_max_width=24` | 13 + 2 geliehene | setzen, auswaehlen, drehen, loeschen, boden, hoehe, bauteile, karte, marker, auftrag, pruefen, rueckgaengig, wiederholen (+ nav_collapse/nav_expand aus homebase_navigation_icons) | editor/map_editor.gd:15, :1656 (Werkzeugknöpfe), :2931 (Undo), :2947 (Redo); ui/components/editor_side_rail.gd:12 |
| terrain/unit_feedback_icons.gd (55 Z.) | SVG-Text, Kreisplakette 64x64 mit Strichzeichen, für Welt-Marker über Figuren (nicht Oberfläche) | 9 | wounded, down, bleedout, respawn, shot, contact, move, defend, take (Zuordnung aus Badge-Text DOWN/BLEEDOUT/RESPAWN/HP/CONTACT/MOVE/DEF/TAKE) | terrain/terrain_map_3d_view.gd:14089-14091; terrain/weapon_fire_feedback_pulse.gd:3, :61 |
| ui/components/ui_tooltip_icon_helper.gd (34 Z., class_name UITooltipIconHelper) | Kenney-PNG per Pfad laden | 8 | check, cross, circle, star, arrow_e, panel, button, cursor_select (kenney_ui-pack, kenney_ui-pack-space-expansion, kenney_cursor-pixel-pack) | **nur** tests/task_164_ui_theme_component_verifier.gd:10; kein Spielcode ruft es auf (tot im Spiel) |
| Einzeldateien | `Assets/curated/smart_mobile_icons/inspect.svg`, `orbit_map.svg` (22x22, eigene Geometrie 13.11., SOURCES.md) | 2 | inspect, orbit_map | ui/star_map_navigation_tree.gd:4-5 (preload als Texture2D, importiert) |
| Einzeldatei | `Assets/curated/kenney/tactical_icons/target_marker.png` (Ordner hat 5 PNG: dice_sword_attack, move_prompt, pointer_triangle, sword_attack, target_marker) | 1 benutzt | target_marker | ui/mission_a5_hud_layout.gd:9, :988 |
| Gegenstandsbilder | `icon_cargo_crate.png` u. a. unter Assets (Protokoll L2558); `personnel_inventory_panel.gd:438` wählt Kisten-Symbol für cargo_crate, c_benit_crate, food, medical_supplies, bandage, luxury_goods, stim, heilkraeuter, duenger, aufputschmittel | - | - | ui/components/personnel_inventory_panel.gd:438 |

Bei den SVG-Quellen gilt: Farbe und Strichstärke stehen im Text (Strich #f4f2e9 bzw. #eee3c4, Akzent #edbb6c), d. h. eine Änderung der Palette braucht Änderung an 3 Stellen (homebase_navigation_icons, editor_tool_icons, native_ui_icons) plus unit_feedback_icons (#fff5d6).

## 2. Kenney-Assets (git ls-tree 03aff7237, Pfade mit "kenney")

| Ordner | Dateien | Benutzt im Spielcode |
|---|---|---|
| Assets/kenney_input-prompts_1.4.1 | 8078 (Keyboard & Mouse: Default/Double/Vector je 486) | nein (nur Verfügbarkeitsprüfer task_195) |
| Assets/kenney_space-kit | 2773 (OBJ 459, FBX/DAE je 306, Isometric) | ja: Schiffs-/Plattformbilder `Isometric/craft_*`, `platform_*`, `weapon_*` (weapon_data.gd, fob_screen.gd, homebase_screen.gd:36, drop_light_layout_contract.gd, aircraft_manager.gd, meta_layer_flow.gd, singleplayer_services_presenter.gd:232) |
| Assets/kenney_ui-pack | 2627 (Farben Blue/Green/Grey/Red/Yellow je 328) | nur über ui_tooltip_icon_helper (tot) |
| Assets/kenney_ui-pack-space-expansion | 2231 | nur über ui_tooltip_icon_helper (tot) |
| Assets/kenney_cursor-pixel-pack | 450 | nur über ui_tooltip_icon_helper (tot) |
| Assets/kenney_isometric-city / -landscape | 289 / 264 | nicht in scripts/ui, scripts/meta geprüft |
| Assets/curated/kenney | 15 tactical_icons + factory 124, space_station 280, modular_space 44, isometric_space_interior 68, monster_builder 28, particles 37, ranks 22 | tactical_icons: 1 Zeichen (target_marker); ranks und andere: Gelände/Figuren, nicht als Zeichen geprüft |
| addons/godot_open_rts_reference | 706 (assets/ui 400, models 306) | Referenz-Addon, nicht als Spielzeichen geprüft |

Fazit: Ein kenney-ui-pack-Knopfsatz steht bereit (2627 + 2231 Dateien), wird aber nirgends als Bedienelement geladen. Die Bedienzeichen sind also durchgehend Eigenzeichnungen (SVG im Code) plus KI-Illustrationen (Atlanten).

## 3. Schriftzeichen als Icon in scripts/ui und scripts/meta

Gesucht nach ← bis ⇿, Mathe-/Technik-/Geometrieblöcken, ×, •, ·, …, Emoji. NICHT gefunden (0 Treffer): ▶ ◀ ▲ ▼ ☰ ⚙ und Emoji. Der Mittelpunkt "·" (275 Treffer) und "…" (14) sind Texttrenner, nicht aufgeführt; Pfeil "→" in Fließtext (Hilfe, Tutorial) nur zur Hälfte aufgeführt, weil er dort kein Zeichen ist. Häufigkeit gesamt: · 275, → 20, × 19, … 14, ▸ 10, ▾ 9, ✓ 5, ✕ 3, ◆ 3, ★ 2, ◇ 2, • 2, ○ ➜ ⌂ ◈ ● ⋯ je 1.

Als echtes Bedien-/Statuszeichen benutzt (Knopf-, Label- oder Plakettentext):

| Datei:Zeile | Zeichen | Zweck |
|---|---|---|
| meta/homebase_operations_presenter.gd:429 | × | Schließen-Knopf Seitenfenster (`CloseBaseFlyout`) |
| meta/homebase_operations_presenter.gd:632, :643 | ▸ ▾ | Aufklapper "Ausrüstung ziehen" |
| meta/homebase_operations_presenter.gd:1126 | ✓ | Knopf: Person im Feuertrupp (sonst "+") |
| meta/homebase_operations_presenter.gd:1239, :1328 | ★ | Sternenlabel (Größe 13, Gold) |
| meta/homebase_operations_presenter.gd:1876, :1978 | ▾ ▸ | Aufklapper in Navigation (Unterpunkte Basis, Flugdeck) |
| meta/character_sheet_view.gd:358, :370 | ▾ ▸ | Aufklapp-Überschriften im Charakterblatt |
| meta/singleplayer_job_board_presenter.gd:353 | ▾ ▸ | Markierung gewählter Auftrag / geöffnet |
| meta/singleplayer_job_board_presenter.gd:383 | • | Aufzählung Einsatzziele |
| meta/debrief_screen.gd:799 | ✓ × — ? | Ergebnis-Zeichen im Debrief |
| ui/components/ship_detail_panel.gd:422 | ✕ | Schließen-Knopf Schiffsdetail |
| ui/emergency_tanker_panel.gd:185 | ✓ ✕ | erreichbar / nicht erreichbar |
| ui/mission_a5_dropship_presenter.gd:121 | ⋯ | Knopf "Details" |
| ui/mission_a5_dropship_presenter.gd:366, :371, :372 | ○ ➜ ● | Statuspunkte Landeablauf (Farbe per THEME) |
| ui/space_wing_panel.gd:67, :103, :112, :313, :358 | ▾ ▸ ◆ ◇ • | Aufklapper, Auswahl (◆/◇), Anführer (◆) vs. Mitglied (•) |
| ui/star_map_canvas.gd:959 | ◆ ◈ ⌂ | Ortsknopf: gewählt / Wrack / Heimat |
| ui/star_map_canvas.gd:1039 | ◇ | Knopf für Ort ohne Oberfläche |
| ui/star_map_screen.gd:630 | ✓ ✕ | Bedingung erfüllt / nicht erfüllt |
| ui/mission_context_cursor.gd:106 | ✓ | "✓ Daten gesichert" |

Als Pfeil in Beschriftung/Fließtext (kein eigenes Zeichen, aber an Schrift gebunden): meta/campaign_tutorial_presenter.gd:11, :16, :19, :297; meta/homebase_operations_presenter.gd:2078; meta/singleplayer_services_presenter.gd:181, :182 (Knopftext "Frachtaufzug → Schiff"); ui/components/personnel_inventory_panel.gd:92 ("Verschieben →"); ui/mission_context_cursor.gd:59, :60, :106; ui/polisa_station_screen.gd:386; ui/star_map_screen.gd:593, :597, :602, :603.

Als "×" für Mengen ("2× Rakete"), also kein Icon: character_sheet_formatter.gd:398, character_sheet_view.gd:253, singleplayer_job_board_presenter.gd:458/467/488/498, singleplayer_runtime_adapter.gd:1536, singleplayer_services_presenter.gd:206/213/368/554/557, personnel_inventory_panel.gd:200/204/399, ship_detail_panel.gd:219, emergency_tanker_panel.gd:169.

Vollständige Rohliste mit allen 291 Trefferzeilen (einschließlich ·): `scratchpad\o0\glyph_raw.txt` (Datei:Zeile:Text).

Hinweis zur Schrift: Ob die Projekt-Schrift alle diese Glyphen hat, wurde nicht geprüft (Godot fällt sonst auf Systemschrift zurück; EXE kann auf anderem PC anders aussehen). Das ist ein Argument, ▸ ▾ ✕ ✓ ◆ durch SVG-Zeichen aus dem Code zu ersetzen.
