# O0 Prüfer-Inventur Oberfläche (Stand main 03aff7237, gelesen am 29.11.2026)

Quellen: git ls-tree 03aff7237 scripts/tests (799 Dateien auf _verifier/_test/_smoke/_probe), 283 Zeilen aus 274 Ergebnisordnern %TEMP%\sb_nachlauf_*\summary.txt (ältester Ordner ef1 vom 25.11.; früher gibt es keine summary.txt), Protokoll progress.md (Zeilennummer = L...).

Ergebnis: **122** Oberflächen-Prüfer (Plan erwartete ~96; Auswahl nach Namensregeln, 60 weitere Treffer der Stichwortsuche sind keine Oberfläche, siehe unten). Davon grün (letzter Lauf) 34, rot 11+2, unbekannt 77.

Wichtige Warnung: Die Zeile FAIL= in summary.txt zählt nicht immer die Fehler des Prüfers. ui_a5_native_hud_verifier meldet '356 checks, 22 failures' und steht trotzdem mit FAIL=0 da; ebenso ui_native_r3_mission_readout_verifier (4 failures). Diese zwei sind unten als ROT geführt. Sieben Prüfer haben keine Schlusszeile; 'grün' heißt dort nur: keine FAIL-Zeile.

Spalte 'Pixel': ja = viele Größen/Positionen/Farben/Schriftgrößen (>=8 Treffer von Vector2/Rect2/size/position/Color/font_size/get_pixel); teils = 1-7 Treffer; nein = 0 (Zählung per git grep, Treffer-Zahl in Klammern; grobe Schätzung, keine Einzelprüfung).

| Datei (scripts/tests/) | zuletzt | Quelle | Pixel | Bildschirm |
|---|---|---|---|---|
| button_click_coverage_verifier.gd | grün | summary gl28 2026-11-29 | ja (21) | Allgemein (Buttons, Theme, Layout) |
| button_hit_area_verifier.gd | grün | summary gl28 2026-11-29 | ja (37) | Allgemein (Buttons, Theme, Layout) |
| compact_singleplayer_panels_verifier.gd | unbekannt (Protokoll-Erwähnung) | L275: ER 0, abgebrochen 0, kein SCRIPT ERROR/Parse Error. Besser: compact_singleplayer_panels_verifier 9/0 (vorher 7/1), playtest_20261109_aborted_vis | ja (8) | Allgemein (Buttons, Theme, Layout) |
| reference_polish_r3_20261106_theme_idempotency_verifier.gd | unbekannt | keine Spur | ja (8) | Allgemein (Buttons, Theme, Layout) |
| task_164_ui_theme_component_verifier.gd | unbekannt | keine Spur | teils (1) | Allgemein (Buttons, Theme, Layout) |
| task_177_drop_light_fixed_ui_layout_contract_verifier.gd | unbekannt | keine Spur | teils (5) | Allgemein (Buttons, Theme, Layout) |
| task_178_fob_drop_light_fixed_fullhd_layout_verifier.gd | unbekannt | keine Spur | teils (7) | Allgemein (Buttons, Theme, Layout) |
| task_257_button_reachability_and_interaction_verifier.gd | rot (FAIL=20, SF=0) | summary eo11 2026-11-28; Verlauf 11-28:20/0 11-28:22/0 11-28:20/0 11-28:20/0 | ja (14) | Allgemein (Buttons, Theme, Layout) |
| task_261_cross_screen_state_loss_playability_smoke.gd | rot (FAIL=4, SF=0) | summary eo11 2026-11-28; Verlauf 11-28:4/0 11-28:4/0 11-28:4/0 | ja (13) | Allgemein (Buttons, Theme, Layout) |
| task_267_contextual_help_coverage_layout_verifier.gd | rot (FAIL=8, SF=0) | summary eo11 2026-11-28; Verlauf 11-28:9/0 11-28:8/0 11-28:8/0 | ja (24) | Allgemein (Buttons, Theme, Layout) |
| ui_native_design_system_verifier.gd | unbekannt | keine Spur | nein (0) | Allgemein (Buttons, Theme, Layout) |
| ui_native_r2_lobby_actions_verifier.gd | unbekannt | keine Spur | ja (9) | Allgemein (Buttons, Theme, Layout) |
| ui_native_r2_preparation_verifier.gd | unbekannt | keine Spur | ja (23) | Allgemein (Buttons, Theme, Layout) |
| ui_native_r3_preparation_verifier.gd | unbekannt | keine Spur | ja (25) | Allgemein (Buttons, Theme, Layout) |
| ui_native_r4_cutlass_identity_verifier.gd | unbekannt | keine Spur | teils (5) | Allgemein (Buttons, Theme, Layout) |
| campaign_casualty_debrief_retry_test.gd | grün | summary rl2 2026-11-28 | teils (2) | Debrief |
| review8_ux_debrief_abort_verifier.gd | unbekannt | keine Spur | teils (6) | Debrief |
| task_639_frontier_probe_meta_debrief_route_smoke.gd | unbekannt | keine Spur | teils (1) | Debrief |
| task_744_station_scenario_meta_debrief_route_smoke.gd | unbekannt | keine Spur | teils (1) | Debrief |
| ui_native_r2_debrief_shell_verifier.gd | rot (FAIL=2, SF=0) | summary hm3 2026-11-27; Verlauf 11-27:2/0 11-27:2/0 11-27:2/0 | ja (11) | Debrief |
| ui_native_r3_debrief_verifier.gd | rot (FAIL=8, SF=0) | summary fk15 2026-11-28; Verlauf 11-28:8/0 | ja (26) | Debrief |
| editor_building_controls_verifier.gd | grün | summary eo11 2026-11-28 | ja (26) | Editor-UI |
| editor_e3_ui_layout_verifier.gd | grün | summary ex1 2026-11-29 | ja (85) | Editor-UI |
| map_editor_hex_palette_verifier.gd | grün | summary nm1 2026-11-29 | ja (22) | Editor-UI |
| map_editor_metadata_saveas_verifier.gd | rot (FAIL=1, SF=0) | summary eo11 2026-11-28; Verlauf 11-28:1/0 11-28:1/0 11-28:1/0 11-28:1/0 | nein (0) | Editor-UI |
| map_editor_rgb_preview_verifier.gd | grün | summary eo11 2026-11-28 | teils (1) | Editor-UI |
| task_163_map_editor_module_split_verifier.gd | unbekannt | keine Spur | ja (19) | Editor-UI |
| continue_20261105_command_hud_batch_verifier.gd | grün | summary fk20 2026-11-28 | ja (9) | Einsatz-HUD |
| cpu_hud_r5_20261108_identity_verifier.gd | unbekannt | keine Spur | nein (0) | Einsatz-HUD |
| cpu_hud_r5_20261108_scenario_parse_verifier.gd | unbekannt | keine Spur | nein (0) | Einsatz-HUD |
| cpu_hud_r5_20261108_status_verifier.gd | unbekannt | keine Spur | teils (3) | Einsatz-HUD |
| cpu_hud_r6_20261108_use_state_verifier.gd | unbekannt | keine Spur | teils (3) | Einsatz-HUD |
| cpu_hud_r7_20261108_los_verifier.gd | unbekannt | keine Spur | ja (8) | Einsatz-HUD |
| cpu_hud_r8_20261108_waypoint_verifier.gd | unbekannt | keine Spur | ja (8) | Einsatz-HUD |
| ftl_bubble_hud_anchor_20261128_verifier.gd | grün | summary fk23 2026-11-28 | ja (23) | Einsatz-HUD |
| give_up_button_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2583: m_expired`, `_on_give_up_button_pressed` 8144–8183), neuer `give_up_button_verifier` 24/0; Pflichtläufe unverändert (task_180 schon vorher 85/1 | teils (2) | Einsatz-HUD |
| hud_architecture_20261106_active_order_readout_verifier.gd | unbekannt | keine Spur | teils (1) | Einsatz-HUD |
| hud_architecture_20261106_door_runtime_authority_verifier.gd | unbekannt | keine Spur | teils (7) | Einsatz-HUD |
| hud_architecture_20261106_hidden_cards_verifier.gd | unbekannt | keine Spur | nein (0) | Einsatz-HUD |
| hud_architecture_20261106_homebase_flightdeck_verifier.gd | unbekannt (Protokoll-Erwähnung) | L3096:  Paket rot seit dem Umbau der Leiste, nicht gegengeprüft); `hud_architecture_20261106_homebase_flightdeck_verifier` mit Skriptfehler am Test-St | teils (1) | Einsatz-HUD |
| hud_architecture_20261106_live_projection_verifier.gd | unbekannt | keine Spur | teils (1) | Einsatz-HUD |
| hud_architecture_20261106_native_style_verifier.gd | unbekannt | keine Spur | teils (3) | Einsatz-HUD |
| hud_architecture_20261106_read_scope_verifier.gd | unbekannt | keine Spur | nein (0) | Einsatz-HUD |
| hud_architecture_20261106_style_verifier.gd | grün | summary fk20 2026-11-28 | ja (12) | Einsatz-HUD |
| playtest_20261105_mission_hud_groups_verifier.gd | grün | summary fk20 2026-11-28 | ja (17) | Einsatz-HUD |
| playtest_20261105_multiplayer_hud_lifecycle_verifier.gd | unbekannt | keine Spur | teils (1) | Einsatz-HUD |
| reference_polish_r3_20261106_command_style_owner_verifier.gd | unbekannt | keine Spur | ja (10) | Einsatz-HUD |
| reference_polish_r3_20261106_mission_ui_verifier.gd | grün | summary fk20 2026-11-28 | teils (7) | Einsatz-HUD |
| reference_polish_r3_20261106_native_labels_verifier.gd | unbekannt | keine Spur | teils (2) | Einsatz-HUD |
| review_20261102_p2_dropship_hud_verifier.gd | grün | summary ea2 2026-11-27 | teils (3) | Einsatz-HUD |
| runtime_hitches_r4_20261107_periodic_hud_queue_verifier.gd | unbekannt | keine Spur | teils (6) | Einsatz-HUD |
| task_180_mission_drop_light_fixed_hud_layout_verifier.gd | unbekannt | keine Spur | ja (27) | Einsatz-HUD |
| task_547_multi_fireteam_combat_hud_consistency_smoke.gd | unbekannt | keine Spur | ja (9) | Einsatz-HUD |
| ui_a5_native_hud_verifier.gd | rot (22 bzw. 4 failures, vorbestehend, Protokoll L3213/L3266) | summary fk22 2026-11-28 (FAIL=0 irreführend) | ja (29) | Einsatz-HUD |
| ui_a5_reference_groups_verifier.gd | unklar (summary FAIL=0 ohne Schlusszeile; Protokoll L3166: 108/4 rot am 25.11.) | summary ea2 2026-11-27 | ja (31) | Einsatz-HUD |
| ui_mission_r2_verifier.gd | grün | summary fk20 2026-11-28 | ja (15) | Einsatz-HUD |
| ui_native_r3_mission_readout_verifier.gd | rot (22 bzw. 4 failures, vorbestehend, Protokoll L3213/L3266) | summary ea3 2026-11-27 (FAIL=0 irreführend) | ja (23) | Einsatz-HUD |
| base_capacity_layout_test.gd | unbekannt | keine Spur | teils (5) | Flugdeck / Basis-Bildschirm |
| base_management_access_verifier.gd | unbekannt (Protokoll-Erwähnung) | L630: ` auf `pistol` zurück), `campaign_start_integration_test`, `base_management_access_verifier`, `campaign_five_actual_sorties_verifier` (zieht jet | teils (4) | Flugdeck / Basis-Bildschirm |
| base_management_visuals_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2837: 15, `playtest_20261105_homebase_operations_verifier` 60/3, `base_management_visuals_verifier` (FAIL=28), `playtest_20261109_navigation_verifier | ja (12) | Flugdeck / Basis-Bildschirm |
| base_personnel_visual_clearance_verifier.gd | unbekannt | keine Spur | teils (7) | Flugdeck / Basis-Bildschirm |
| base_personnel_world_ui_test.gd | unbekannt | keine Spur | teils (3) | Flugdeck / Basis-Bildschirm |
| base_service_craft_select_verifier.gd | unbekannt (Protokoll-Erwähnung) | L846:  1 zurück: `34d4c47c1` (Schiffswahl im Tankfenster + neuer `base_service_craft_select_verifier` 6/0, vorher rot 2/4), `d9bac6dab` (`JobCard_<id> | teils (1) | Flugdeck / Basis-Bildschirm |
| flugdeck_layout_v2_verifier.gd | grün | summary rs1 2026-11-28 | ja (37) | Flugdeck / Basis-Bildschirm |
| flugdeck_layout_verifier.gd | rot (FAIL=1, SF=0) | summary pl5 2026-11-25; Verlauf 11-25:1/0 | ja (19) | Flugdeck / Basis-Bildschirm |
| hex_base_boarding_verifier.gd | grün | summary fd2 2026-11-27 | teils (7) | Flugdeck / Basis-Bildschirm |
| homebase_command_dock_verifier.gd | unbekannt | keine Spur | teils (4) | Flugdeck / Basis-Bildschirm |
| homebase_full_dock_verifier.gd | unbekannt | keine Spur | teils (5) | Flugdeck / Basis-Bildschirm |
| homebase_menu_layout_verifier.gd | grün | summary rg4 2026-11-28 | ja (34) | Flugdeck / Basis-Bildschirm |
| homebase_pads_testmaps_verifier.gd | rot (FAIL=1, SF=0) | summary sc2 2026-11-29; Verlauf 11-28:0/0 11-29:1/0 11-29:1/0 11-29:1/0 | ja (11) | Flugdeck / Basis-Bildschirm |
| homebase_refuel_terminal_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2818: edien-Umsetzer `a55a104dd94a82495` (eigener Commit, Prüfer `homebase_refuel_terminal_verifier`). Anmeldung: zwei Basis-Karten geändert. | teils (2) | Flugdeck / Basis-Bildschirm |
| homebase_rock_rules_verifier.gd | unbekannt | keine Spur | teils (5) | Flugdeck / Basis-Bildschirm |
| homebase_visual_coherence_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2837: ion_verifier` (2), `campaign_replace_render_verifier` 0/3, `homebase_visual_coherence_verifier` (2) → Altlasten, nicht vom Umbau. **Rückflug-Kn | teils (5) | Flugdeck / Basis-Bildschirm |
| playtest_20261105_explorable_homebase_verifier.gd | unbekannt | keine Spur | teils (6) | Flugdeck / Basis-Bildschirm |
| playtest_20261105_homebase_operations_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2837: -Umbau rot sind `playtest_20261109_layout_verifier` 39/15, `playtest_20261105_homebase_operations_verifier` 60/3, `base_management_visuals_veri | ja (13) | Flugdeck / Basis-Bildschirm |
| playtest_20261109_base_interior_pad_verifier.gd | unbekannt | keine Spur | ja (12) | Flugdeck / Basis-Bildschirm |
| playtest_20261109_layout_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2837: hbbase` (Hauptstand): schon ohne den Bedien-Umbau rot sind `playtest_20261109_layout_verifier` 39/15, `playtest_20261105_homebase_operations_ve | teils (6) | Flugdeck / Basis-Bildschirm |
| playtest_20261109_services_ui_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2301: usgangswert-Lauf `bas`** (Stand `95518ffbc`, ohne Handel): `playtest_20261109_services_ui_verifier` 13/13 (FAIL=14), `base_management_visuals_v | teils (4) | Flugdeck / Basis-Bildschirm |
| playtest_20261110_native_base_probe.gd | unbekannt | keine Spur | teils (1) | Flugdeck / Basis-Bildschirm |
| playtest_20261110_native_layout_probe.gd | unbekannt | keine Spur | teils (2) | Flugdeck / Basis-Bildschirm |
| playtest_20261110_operations_layout_verifier.gd | unbekannt | keine Spur | teils (2) | Flugdeck / Basis-Bildschirm |
| playtest_20261110_service_layout_verifier.gd | grün | summary nm5 2026-11-29 | teils (4) | Flugdeck / Basis-Bildschirm |
| polisa_shuttle_base_projection_verifier.gd | unbekannt | keine Spur | teils (1) | Flugdeck / Basis-Bildschirm |
| reference_polish_r3_20261106_homebase_verifier.gd | rot (FAIL=103, SF=27) | summary pl5 2026-11-25; Verlauf 11-25:103/27 | ja (41) | Flugdeck / Basis-Bildschirm |
| review_completion_station_layout_verifier.gd | unbekannt | keine Spur | ja (15) | Flugdeck / Basis-Bildschirm |
| tanker_emergency_ui_verifier.gd | unbekannt (Protokoll-Erwähnung) | L1522: r_emergency_rules_verifier, tanker_emergency_flow_verifier, tanker_emergency_ui_verifier, campaign_debt_verifier, review_completion_rng_verifie | teils (2) | Flugdeck / Basis-Bildschirm |
| task_179_homebase_drop_light_fixed_fullhd_layout_verifier.gd | unbekannt | keine Spur | ja (13) | Flugdeck / Basis-Bildschirm |
| task_538_homebase_to_mission_launch_handoff_smoke.gd | unbekannt | keine Spur | teils (1) | Flugdeck / Basis-Bildschirm |
| campaign_menu_start_test.gd | grün | summary rg5 2026-11-28 | nein (0) | Hauptmenü / Menü / Speichern |
| campaign_save_menu_routing_verifier.gd | unbekannt (Protokoll-Erwähnung) | L1521: xit_save_verifier, campaign_hex_autosave_interval_verifier, campaign_save_menu_routing_verifier, main_legacy_checkpoint_verifier, campaign_loca | nein (0) | Hauptmenü / Menü / Speichern |
| playtest_20261105_menu_restore_verifier.gd | unbekannt | keine Spur | nein (0) | Hauptmenü / Menü / Speichern |
| task_195_ui_input_cursor_asset_availability_verifier.gd | unbekannt | keine Spur | nein (0) | Hauptmenü / Menü / Speichern |
| task_199_main_menu_shell_background_image_verifier.gd | grün | summary eo11 2026-11-28 | teils (2) | Hauptmenü / Menü / Speichern |
| task_245_background_image_catalog_and_screen_usage_verifier.gd | unbekannt | keine Spur | teils (2) | Hauptmenü / Menü / Speichern |
| ui_native_shell_layout_verifier.gd | rot (FAIL=3, SF=0) | summary hm3 2026-11-27; Verlauf 11-27:6/0 11-27:3/0 11-27:4/0 11-27:3/0 | ja (24) | Hauptmenü / Menü / Speichern |
| ui_r2_roster_save_workflow_verifier.gd | unbekannt | keine Spur | teils (3) | Hauptmenü / Menü / Speichern |
| ammo_equip_verifier.gd | unbekannt (Protokoll-Erwähnung) | L1845: ansfer_contract.gd`, `personnel_inventory_panel.gd`, neuer `ammo_equip_verifier` 63/0, `ammo_rules_verifier` jetzt 84/0 - eine Erwartung aus M1 | teils (3) | Lager / Ausrüstung |
| automatic_cargo_ui_verifier.gd | unbekannt | keine Spur | teils (1) | Lager / Ausrüstung |
| campaign_modular_storage_verifier.gd | unbekannt | keine Spur | teils (1) | Lager / Ausrüstung |
| campaign_storage_real_scene_verifier.gd | unbekannt | keine Spur | teils (1) | Lager / Ausrüstung |
| character_navigation_equipment_verifier.gd | unbekannt (Protokoll-Erwähnung) | L809: r_test` 31/0 (vorher 31/7), `task_264` 50/0 (vorher 43/1), `character_navigation_equipment_verifier` 40/0. | ja (10) | Lager / Ausrüstung |
| homebase_equipment_width_20261125_verifier.gd | grün | summary r7a 2026-11-25 | ja (23) | Lager / Ausrüstung |
| inventory_item_icon_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2558: `, `cargo_crate`/`c_benit_crate` → `icon_cargo_crate.png`. `inventory_item_icon_verifier` rot 8/17 → grün 25/0; Pflichtläufe vorher = nachher.  | nein (0) | Lager / Ausrüstung |
| menu_equipment_icons_verifier.gd | unbekannt | keine Spur | teils (1) | Lager / Ausrüstung |
| polisa_player_ship_recruit_board_verifier.gd | unbekannt | keine Spur | teils (1) | Polisa-Anwerbung (UI) |
| polisa_recruit_ui_wiring_verifier.gd | unbekannt | keine Spur | nein (0) | Polisa-Anwerbung (UI) |
| polisa_recruit_view_verifier.gd | unbekannt | keine Spur | nein (0) | Polisa-Anwerbung (UI) |
| review_completion_job_briefing_verifier.gd | grün | summary nj3 2026-11-28 | teils (4) | Smart Mobile / Aufträge |
| smart_mobile_job_cards_verifier.gd | grün | summary nj7 2026-11-28 | ja (21) | Smart Mobile / Aufträge |
| orbit_auto_transit_ui_verifier.gd | grün | summary rk2 2026-11-28 | teils (2) | Sternkarte |
| orbit_map_view_verifier.gd | grün | summary rk2 2026-11-28 | teils (1) | Sternkarte |
| orbit_om_map_verifier.gd | grün | summary rs1 2026-11-28 | ja (35) | Sternkarte |
| polisa_globe_map_verifier.gd | unbekannt | keine Spur | teils (2) | Sternkarte |
| star_map_camera_verifier.gd | grün | summary rk2 2026-11-28 | ja (30) | Sternkarte |
| star_map_campaign_locations_test.gd | unbekannt | keine Spur | nein (0) | Sternkarte |
| star_map_ui_verifier.gd | unbekannt | keine Spur | nein (0) | Sternkarte |
| starmap_approach_feedback_verifier.gd | grün | summary rk2 2026-11-28 | ja (14) | Sternkarte |
| starmap_background_verifier.gd | grün | summary r6b 2026-11-25 | teils (4) | Sternkarte |
| starmap_course_preview_verifier.gd | grün | summary rs1 2026-11-28 | ja (28) | Sternkarte |
| starmap_home_marker_verifier.gd | unbekannt (Protokoll-Erwähnung) | L2797: it eigenem Marker, Auftragsmarker daneben sichtbar (Prüfer `starmap_home_marker_verifier`). Plan Ausrüstungsfenster: Planer (Sonnet) `a6eea74a6 | teils (6) | Sternkarte |
| starmap_site_double_click_verifier.gd | grün | summary rk2 2026-11-28 | ja (13) | Sternkarte |
| starmap_smart_mobile_verifier.gd | rot (FAIL=4, SF=0) | summary rk2 2026-11-28; Verlauf 11-27:0/0 11-27:0/0 11-28:4/0 11-28:4/0 | ja (30) | Sternkarte |

## Nie zu startende Dateien in scripts/tests (laut Regeldatei, alle im Stand 03aff7237 vorhanden)

- tactical_map_frame_budget_harness.gd
- air_support_laser_verifier.gd
- base_personnel_runtime_verifier.gd (steht in der Tabelle oben, Bildschirm Basis)
- test_weapon_data.gd
- task_260_loadout_selection_decorative_weapons_weight_playability.gd
- task_473_fireteam_combat_feedback_runtime_overhaul.gd
- task_474_fireteam_down_vfx_performance_stabilization.gd
- task_804_station_reentry_firefight_release_candidate_visible_ship_smoke.gd
- campaign_five_actual_sorties_verifier.gd (nur auf Björns Wort)

Spielcode, kein Prüfer (nie starten): mission_tactical_sandbox_controller.gd, mission_combat_loop_driver.gd, mission_test_setup.gd, enemy_wave_controller.gd.

## Vorschlag zum Stilllegen (dauerhaft rot)

Grenze der Aussage: Das Protokoll beginnt am 15./16.11.; summary.txt-Verläufe gibt es erst ab 25.11. 'Seit vor dem 15.11.' ist daher für keinen Prüfer belegt; belegt ist 'rot und als vorbestehend/Altlast notiert, nie wieder grün in den Läufen'. Wirklich aus dem Spiel herausgefallene Ursache steht je Zeile.

| Prüfer | Beleg | Begründung |
|---|---|---|
| reference_polish_r3_20261106_homebase_verifier.gd | pl5 25.11.: FAIL=103, Skriptfehler=27; L3136 "alter Prüfer des Layouts vom 6.11., nicht gegen altes main gegengeprüft" | Prüft das Basis-Layout vom 6.11.; das Flugdeck/die Basis wurde seitdem mehrfach umgebaut. Vor Stilllegen einmal gegen 3405215fb-Stand gegenprüfen (noch nicht belegt). |
| hud_architecture_20261106_homebase_flightdeck_verifier.gd | L3096: Skriptfehler am Test-Stub, "vermutlich alt", nicht angefasst; kein summary-Lauf | Prüft die Leiste vor dem Umbau (Navigationsreihenfolge). Rot nicht per Lauf belegt, nur vermutet. |
| flugdeck_layout_verifier.gd | pl5 25.11. FAIL=1; L3136 "34/1 (bekannt)" | Vorgänger von flugdeck_layout_v2_verifier (der grün 146/0 ist). Doppelt, Stilllegen unkritisch. |
| playtest_20261109_layout_verifier.gd | L2833: 39/15 schon ohne Umbau rot ("Altlasten") | Layout der Basis vom 9.11., überholt. |
| playtest_20261105_homebase_operations_verifier.gd | L2837: 60/3 ohne Umbau rot | Basis vom 5.11., überholt. |
| playtest_20261109_services_ui_verifier.gd | L2301: 13/13 schon vor dem Handel rot | Dienste-Fenster vom 9.11., überholt (Ersatz: playtest_20261110_service_layout_verifier, grün). |
| base_management_visuals_verifier.gd | L2301 FAIL=34, L2837 FAIL=28, vorbestehend | Alte Basis-Optik, mehrfach als Altlast notiert. |
| homebase_visual_coherence_verifier.gd | L2837: Altlast (2 FAIL) | Alte Basis-Optik. |
| task_267_contextual_help_coverage_layout_verifier.gd | L1018 "vorbestehend rot 13988/8"; summary 28.11. FAIL=8-9, nie grün | Hilfe-Layout; seit dem Rücknahme-Stand gleich rot. |
| task_261_cross_screen_state_loss_playability_smoke.gd | L338 "rot wie auf 3405215fb 64/3"; summary 28.11. FAIL=4 (3 Läufe) | Dauerhaft rot; L124 Vermutung: sucht Texte, die sich geändert haben. |
| ui_native_r2_debrief_shell_verifier.gd | L338/L3221 "45/2 vorbestehend"; summary 27.11. FAIL=2 (3 Läufe) | Debrief-Schale, seit mindestens dem 20.11. rot. |
| ui_native_r3_debrief_verifier.gd | L239 (~18.11.) 336/8 ("ReturnToFOBButton remains reachable"); summary 28.11. FAIL=8 | Dauerhaft rot mit derselben Fehlerzahl; Ursache Knopf-Erreichbarkeit im Debrief, kein Alt-Test-Problem verifiziert. |
| ui_a5_native_hud_verifier.gd | L3266: 22 Fehler, 52x52 gegen 64x64 Aktionsknöpfe bei 1920x1080; auf main ohne P5 genauso | Legt Pixelmaße fest, die der Spielstand nicht mehr hat. Beim Neuaufbau durch die Oberflächenarbeit ohnehin ersetzen. |
| ui_native_r3_mission_readout_verifier.gd | L3213: 4 Fehler vorbestehend | Lesetafel im Einsatz; vor Stilllegen Ursache prüfen. |
| ui_a5_reference_groups_verifier.gd | L3166: 108/4 (4 vorbestehend rot); summary ea2 FAIL=0 ohne Schlusszeile | Plan nennt ihn als Beispiel; Belege widersprechen sich. NICHT stilllegen, bevor ein Lauf die Schlusszeile zeigt. |

Nicht aufgenommen, obwohl rot: task_257_button_reachability (NEU rot seit 27.11.: 'Hauptknöpfe nicht erreichbar', L3221 - echter Fehler, nicht stilllegen), ui_native_shell_layout_verifier (NEU rot seit Umbau, Team-Bibliothek überlappt bei 1280x720), homebase_pads_testmaps_verifier (rot 29.11., 1 FAIL), map_editor_metadata_saveas (1 FAIL, 28.11.), starmap_smart_mobile_verifier (FAIL=4 seit 28.11., vorher grün). Diese sind frische Regressionen.

## Reference_polish_r3_* und hud_architecture_* ohne Spur
Außer den im Plan genannten Beispielen haben 17 Prüfer dieser Familien keinen Lauf in den Ordnern seit 25.11. und keine Protokollzeile: Status 'unbekannt'. Sie sind nicht stillzulegen, ohne sie einmal zu starten (nur außerhalb Verbotsliste).

## Treffer der Suche, die keine Oberfläche sind (60, nicht in der Tabelle)

ammo_start_verifier, base_original_rooms_restore_test, base_personnel_expansion_test, base_personnel_runtime_verifier, base_real_personnel_geometry_verifier, campaign_base_map_test, campaign_build_request_id_verifier, campaign_modular_ui_verifier, campaign_recruit_checkpoint_verifier, campaign_recruit_transport_verifier, campaign_respawn_pickup_recruit_verifier, campaign_start_equipment_verifier, campaign_start_integration_test, editor_building_authoring_verifier, editor_building_compiler_verifier, editor_building_generator_verifier, figur_retarget_bonemap_probe, frontier_building_migration_verifier, frontier_main_startup_verifier, frontier_runtime_map_slice_verifier, frontier_start_graphics_verifier, gm01_frontier_briefing_cache_verifier, gm01_frontier_hex_minimap_verifier, gm01_frontier_map_edge_verifier, gm01_frontier_rebuild_verifier, gm01_stable_astar_frontier_verifier, hex_base_personnel_owner_verifier, map_save_metadata_roundtrip_verifier, modular_base_geometry_verifier, modular_base_real_bed_verifier, modular_base_room_visual_verifier, paket01_requisiten_20261128_verifier, personnel_undersuit_switch_verifier, playtest_flight_polish_verifier, polisa_recruit_adapter_verifier, polisa_recruit_controller_verifier, polisa_recruit_integration_verifier, polisa_recruit_market_verifier, polisa_recruit_offer_verifier, polisa_recruit_reservation_verifier, reference_polish_r3_20261106_camera_verifier, reference_polish_r3_20261106_controller_ownership_verifier, reference_polish_r3_20261106_fog_single_slice_verifier, reference_polish_r3_20261106_strategic_loop_verifier, reference_polish_r3_20261106_world_dressing_verifier, reference_polish_r3_20261106_world_gpu_verifier, review7_lobby_map_consent_verifier, review7_session_map_start_consent_verifier, review_completion_base_clearance_verifier, review_completion_building_material_verifier, review_completion_map_preparation_verifier, review_completion_station_building_verifier, review_cycles_20261103_heatmap_lifecycle_verifier, runtime_hitches_r4_20261107_pose_stability_verifier, shared_team_multimap_enet_verifier, skirmish_map_start_test, skirmish_prepared_starts_test, stable_mission_lifecycle_checkpoint_verifier, task_192_mission_map_npc_behavior_playability_smoke, task_244_combat_movement_ui_sfx_integration_verifier
