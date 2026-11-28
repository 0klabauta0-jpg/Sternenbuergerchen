# Umstellung der Kampf-Figuren auf Tripo-Soldaten (28.11.2026)

Plan: `C:\dev\SternenBuergerchen-worktrees\spielrunde-ausfall-20261115\.superpowers\sdd\nacharbeit-20261116\plan-figuren-umstellung-20261128.md` (Entwurf Opus). Zweig `task/grafik-figuren-umstellung-20261128`, Baum `spielrunde-tanker-20261121`.

Björns Vorgaben: ganze Figur je Rüstungsstufe tauschen, echte 1,8 m (0,5235 Einheiten), Waffen-/Kopf-Anker neu, Freund/Feind über Team-Shader (Schulterstreifen, Feind-Tönung, Randlicht, Teamscheibe bleibt), kein Ragdoll. Rückfall: `tripo_soldiers_enabled: false` in `data/visual/personnel_tripo_soldiers.json` stellt den heutigen Kenney-Weg her.

## S0 – Ausgangszahlen (HEAD c548ab8e9, Lauf gu1, 28.11. 19:49–19:56)

Alle Prüfer kopflos über `nachlauf.ps1` (Kürzel gu1). Rot schon vor der Umstellung (nicht durch dieses Paket):

| Prüfer | Ergebnis S0 | rot vorher |
|---|---|---|
| figur_retarget_verifier | 45/0 | |
| personnel_undersuit_switch_verifier | 16 PASS, `PERSONNEL_UNDERSUIT_SWITCH_PASS` | |
| outpost_structure_models_verifier | 105/0 | |
| review_completion_graphics_fixes | 519/0 | |
| task_403_runtime_animation_combat_cases | 48/0 | |
| task_344_ground_mission_default_enemy_visuals | 39/1 | „Attacker proxy faces the fire target" |
| review7_animation_verifier | 17/0 | |
| task_172_npc_animation_scale_helmet_enemy_verifier | 44/3 | „team_bravo visual entry uses reduced scale", „Animated unit model roots use reduced scale", „Moved friendly proxy switches to walk animation" |
| task_174_character_helmet_blaster_attachment_verifier | 85/0 | |
| task_175_npc_loadout_attachment_verifier | 38/0 | |
| task_171_npc_model_replacement_verifier | 24/2 | „Import subset maps exactly two character models", „Import subset tracks idle/walk animation probes only" |
| task_463_fireteam_auto_defend_guard_enemy_model_visibility | 17/4 | „Aged soft-reached movement can still complete", „Aged completion clears active execution", „Aged final waypoint enters auto_defend", „Default DEF 360 holds current positions instead of crossing units" |
| runtime_hitches_r4_20261107_hostile_model_verifier | 23/0, `R4_HOSTILE_MODEL_PASS` | |
| task_190_weapon_visual_loadout_expansion_and_scale | 48/0 | |
| campaign_first_sortie_player_path_probe (Pflicht-Endprobe) | 56/0 (275 s) | |

Kopfloser Import: 0 Zeilen `SCRIPT ERROR`/`Parse Error`/`SHADER ERROR`.
