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

## Was jetzt im Spiel passiert

- Jede Kampf-Figur (Einsatz, Gefecht, Mehrspieler, Inventar-Vorschau), deren Kenney-Eintrag auf `Assets/used/npc/animated_characters/models/` zeigt, wird zum Tripo-Soldaten ihrer Rüstungsstufe (`suit`, `light`, `medium`, `heavy`). Einzige Andockstelle: `TerrainMap3DView._get_unit_visual_entry` → `scripts/terrain/personnel_model_catalog.gd` (`resolve_entry`). Heimatbasis-Personen und Polisar-Schaufiguren bleiben Kenney.
- Größe: echte 1,80 m = 0,5235 Einheiten (Ruhepose); im Stehen (Idle) 1,78–1,81 m.
- Rüstungswechsel = ganze Figur tauschen; `personnel_armor_visual.gd` wird für Tripo nicht aufgerufen (unverändert für Kenney/Heimatbasis). Im Einsatz behält die neue Figur Ort, Drehung, Nachlauf und Clip (S7).
- Animation: die 17 Spiel-Clips kommen aus der Quaternius-Bibliothek UAL1 (Tabelle in den Daten, `clips`), die 6 Kampf-Clips baut das Spiel wie bisher daraus. Kopfspuren-Bereinigung nur für Kenney (Hüft-Gier der Bibliotheks-Clips < 5°).
- Freund/Feind: `shaders/personnel_tripo_team.gdshader` – Teamfarbe auf Schulter-/Oberarm-Oberseite (Maske), Feind leicht orange getönt (0,30), Randlicht in Teamfarbe (0,30); die Teamscheibe bleibt.
- Waffen: echte Länge (Gewehr 0,85 m, kompakt 0,55, Sanitäter 0,35, schwer 1,05, Scharfschütze 1,2, Raketenwerfer 1,15 auf dem Rücken), Griffpunkt an der Handfläche.
- Kein Helm-Anbau mehr (die Tripo-Stufen tragen ihre Helme selbst), Kopfanker (`HeadSocket` am Knochen `Head`) bleibt für die Feuerlinie.

## Rückfall

1. `data/visual/personnel_tripo_soldiers.json`: `"tripo_soldiers_enabled": false` → heutiger Kenney-Weg (Einträge bleiben unverändert, alle Tripo-Zweige hängen an `model_family`/Eintragsschlüsseln, die dann fehlen).
2. Fehlt eine Bibliothek, ein Pflicht-Clip (`idle, walk, run, death, shoot, crouchIdle, crouchWalk`) oder jedes Modell: einmal je Sitzung `Tripo-Figuren aus: <Grund>` (Warnung), dann Kenney.
3. Fehlt nur eine Stufe: Ersatzstufe `medium`, sonst Kenney (Meta `unit_model_fallback_reason`).
4. Für Prüfer/Läufe: Umgebungsvariable `SB_FIGUREN_MODELL=kenney|tripo` (einmal je Sitzung gelesen) oder `PersonnelModelCatalog.override_enabled` (−1 Daten, 0 aus, 1 an).

Kenney-Modus für Prüfläufe über `nachlauf.ps1`: `$env:SB_FIGUREN_MODELL='kenney'` in **derselben** PowerShell-Zeile vor `Start-Process` setzen – `Start-Process` gibt die Umgebung an `nachlauf.ps1`, `cmd` und Godot weiter. Beleg: `personnel_model_catalog_verifier` schreibt als erste Zeile `FIGUREN_MODELL env=kenney` (Läufe gu3, gu6).

## Schritte und Abweichungen vom Plan

| Schritt | Commit | Inhalt | Abweichung (Grund) |
|---|---|---|---|
| S0 | 671eb5db5 | Ausgangszahlen (oben) | – |
| S1 | 3329b15a1 | vier GLBs + `.glb.import` (Retarget), `SB_PROBE_PATHS` in `figur_retarget_bones_probe.gd` | Knotenpfad gemessen: `PATH:Armature/Skeleton3D` (wie vermutet) |
| S2 | 997894920 | Daten, Katalog, Prüfer A/B/C/I, Masken-Erzeuger | Farbton-Fenster allein taugt nicht (Orange sitzt an Stiefeln/Knien) → erzeugte Masken je Stufe (`figur_soldat_mask_probe.gd`) |
| S3+S4 | ff3e00d55 | Einbau Modellwahl, Team-Material, Rüstungsweiche, Animation | Farbton-Fenster im Shader im sRGB-Raum (statt Schwellen in linear umzurechnen); `worn_armor_id` = getragene Stufe |
| S1-Nachtrag | bad8eff6d | `fix_silhouette` in den vier `.import`, Skalen neu, Masken neu, Prüfer B „Clips sitzen" | Ohne `fix_silhouette` liefen die Soldaten seitwärts mit erhobenen Armen (roh nach +X ausgerichtet, anders als die F1-Testfigur). Erst beim Ankermessen aufgefallen. |
| S5 | f608ea8db | Waffe in echter Länge, Anker, Aufnahme-Probe | Griffpunkt zur Laufzeit aus den Waffengrenzen (`grip_fraction`) → ein Anker je Stufe statt je Stufe × Waffe. Prüffenster Mündung 55–85 % (Plan 55–80; Pistolen-Zielhaltung liegt auf Schulterhöhe 79–82 %), Kopf 80–95 % (Plan 85–97; Knochen `Head` sitzt am Halsansatz, 84–86 %) |
| S7 | c3b867a04 | Übernahme beim Rüstungswechsel | nur mit eingeschalteten Tripo-Figuren (Kenney-Weg exakt) |
| S8 | 65426baf2 | Gewehr-Ersatz | Variante a (Pistol_Shoot) + b (Arm-Versätze je Stufe), weil die Pistolenhaltung `task_344` (Handabstand) rot machte |
| S9 | (dieser) | Doku, Abschlussläufe | – |

S6 (Aufnahme mit Fenster) bleibt der leitenden Sitzung (siehe unten).

## S9 – Abschlussläufe (HEAD 65426baf2)

gu5 = Tripo-Modus (Daten an, 20:40–20:48), gu6 = Kenney-Modus (`SB_FIGUREN_MODELL=kenney`, 20:48–20:56). Import: 0 Fehlerzeilen.

| Prüfer | S0 | gu5 Tripo | gu6 Kenney |
|---|---|---|---|
| personnel_model_catalog_verifier (neu) | – | 133/0 | 133/0 |
| figur_retarget_verifier | 45/0 | 45/0 | 45/0 |
| personnel_undersuit_switch_verifier | PASS | PASS | PASS |
| outpost_structure_models_verifier | 105/0 | 105/0 | 105/0 |
| review_completion_graphics_fixes | 519/0 | 519/0 | 519/0 |
| task_403_runtime_animation_combat_cases | 48/0 | 48/0 | 48/0 |
| task_344_ground_mission_default_enemy_visuals | 39/1 | 39/1 (gleiche alte Prüfung rot) | 39/1 |
| review7_animation_verifier | 17/0 | 17/0 | 17/0 |
| task_172 (Kenney-Vertrag) | 44/3 | 40/7 | 44/3 |
| task_174 (Kenney-Vertrag) | 85/0 | 76/9 | 85/0 |
| task_175 | 38/0 | 38/0 | 38/0 |
| task_171 | 24/2 | 24/2 | 24/2 |
| task_463 | 17/4 | 17/4 | 17/4 |
| runtime_hitches_r4 hostile model | PASS 23/0 | PASS | PASS |
| task_190 (Kenney-Vertrag) | 48/0 | 47/1 | 48/0 |
| campaign_first_sortie_player_path_probe | 56/0 | 56/0 | 56/0 |

Im Tripo-Modus neu rot sind nur Kenney-Vertragsprüfungen, die es für die Tripo-Figuren absichtlich nicht mehr gibt: Kenney-Helm angebaut und klein skaliert (task_172 ×4, task_174 ×6), Kenney-Waffenskalierung ≤ 0,015 und Waffe ≤ 0,05 vom Handanker (task_174 ×3; Tripo skaliert auf echte Länge und setzt den Griffpunkt auf die Handfläche), Raketenwerfer-Skalierung ≤ 0,03 (task_190 ×1; Tripo 1,15 m auf dem Rücken). Diese Prüfer laufen für den Rückfallweg im Kenney-Modus (gu6 = S0).

## S6-Aufnahme (leitende Sitzung, fa5b12e71) und Fixes

| Befund im Bild | Ursache | Fix (Commit) |
|---|---|---|
| Tod: alle 8 in T-Pose | nur Probe: ein Bild `_update_unit_visual_animation` (Start der 0,15-s-Überblendung), dann `seek` – der neue Clip blieb mit ~10 % Gewicht gegen die Ruhepose stehen. Kopflos unbemerkt, weil die ANKER-Messungen je eine frische Figur ohne Überblendung nutzen. Im Spiel läuft die Überblendung Bild für Bild durch (Tod: Hüfte 7 % der Standhöhe) | Probe stellt Posen über 8 × 0,05 s ein; Prüfer J (Bild für Bild wie im Spiel); `POSE_KENNZAHL`/`POSE_FEHLER` je Bild (08da9671c) |
| Hocken = Zielen | dieselbe Ursache (Hüfte 86 % statt 52 %) | wie oben |
| Zielen ohne Anschlag | dieselbe Ursache (Beine/Becken zu 90 % Ruhepose) | wie oben; Mündung dot 0,97–0,98 im Bildzeitpunkt |
| Lila Block bei Freunden | Gewehr = Kenney `blaster-a`, eine Pistole (Höhe/Länge 0,57), auf 0,85 m skaliert 0,48 m hoch. Lila = echte Kenney-Farbtafel | `loadout_models`: Gewehr = `blaster-f` (Querschnitt 0,29 m), Kompakt = `blaster-a` 0,45 m, schwer/Raketenwerfer 0,8 m; Prüfer D/K Querschnitt ≤ 0,35 m (05eebfaab) |
| Bildzeit 68,8 / 34,8 ms | Messung: 40 Test-Einheiten (Node2D mit `_process`/Schild) im Baum, zu kurzes Aufwärmen (Shader-Kompilierung) | Einheiten außerhalb des Baums, 120 Aufwärmbilder, `anim_cpu_ms`, `render_cpu_ms`/`render_gpu_ms` (08da9671c, 2a09f60a2). Kopflos: advance() für 40 Figuren Tripo 1,03 ms gegen Kenney 0,89 ms |

Hinweis zu den S9-Zahlen unten: seit Fix 2 ist die Kompakt-Waffe 0,45 m (Mündungshöhe 83–86 %, Prüffenster jetzt 55–90 %), Raketenwerfer 0,8 m.

Läufe nach den Fixes (HEAD 2a09f60a2): gu7 Tripo – Katalog 161/0, task_403 48/0, task_344 39/1 (alte Prüfung), review7 17/0, review_completion 519/0, undersuit PASS, Endprobe 56/0; task_175 36/2 – neue Kenney-Vertragsprüfungen „Default probe keeps standard rifle blaster" und „SMG weapon override selects blaster-a" (Tripo-Gewehr ist jetzt `blaster-f`). gu8 Kenney – Katalog 161/0, task_175 38/0, task_174 85/0, task_172 44/3, task_190 48/0, task_344 39/1, task_403 48/0 = wie S0.

## Kopflos gemessene Werte (figur_soldat_capture_probe, SB_CAPTURE_DRY=1)

| Größe | suit | light | medium | heavy |
|---|---|---|---|---|
| Ruhehöhe roh (mit fix_silhouette) | 0,9832 | 0,9964 | 1,0079 | 0,9831 |
| scale | 0,5324 | 0,5254 | 0,5194 | 0,5325 |
| ANKER rotation_degrees (Gewehr, RightHand) | [67.73, 84.28, −3.24] | gleich | gleich | gleich |
| ANKER offset (Handfläche im Knochenraum) | [−0.0039, 0.0258, −0.0020] | [−0.0008, 0.0310, 0.0023] | [−0.0017, 0.0286, 0.0027] | [0.0061, 0.0276, 0.0001] |
| ANKER_BACK (Raketenwerfer, UpperChest) | rot [69.22, 89.24, −130.96], off [−0.0301, −0.0116, −0.0382] | gleich | gleich | gleich |
| Mündung vor der Figur (dot) / Höhe | 0,976 / 80 % | 0,982 / 82 % | 0,980 / 79 % | 0,975 / 81 % |
| Kopfknochen Höhe | 84 % | 86 % | 85 % | 85 % |
| AIM_OFFSET LeftUpperArm | [−12.89, 0.66, 17.42] | [−11.98, 1.06, 14.68] | [−16.96, −3.13, 14.70] | [−11.83, −0.83, 16.10] |
| AIM_OFFSET LeftLowerArm | [−31.82, −5.41, −30.61] | [−20.16, −4.98, −19.60] | [−31.24, −3.92, −24.23] | [−28.39, −3.50, −17.03] |
| Maske (Anteil Texel) | 3,3 % | 5,0 % | 4,8 % | 4,1 % |

REFSPEED (Eigentempo, Standbein-Fuß, Welteinheiten/s): Gehen 0,265/0,277/0,234/0,244 (Kenney 0,220), Rennen 0,684/0,712/0,671/0,617 (Kenney 0,891), Hockgang 0,118/0,176/0,023/0,073 (Kenney 0,145; unruhig gemessen). Datenwerte = Kenney-Wert × (Tripo/Kenney): Gehen 1,74, Rennen 2,56, Hockgang 0,60 (Plan-Startwerte 0,95/2,15/0,57).

FRAMETIME kopflos nicht aussagekräftig (nur mit Fenster messen).

## Tripo-Waffen (Paket W, 28.11.)

Björn: „mach Tripo-Waffen als Nächstes". Sechs GLBs in `art/waffen_tripo_20261128/` (Importeinstellungen unverändert, `.import` nicht eingecheckt), nur im Tripo-Weg über `loadout_models` in `data/visual/personnel_tripo_soldiers.json`.

| Ausrüstung | Datei | Länge | Querschnitt | Mündung (roh) | grip_fraction |
|---|---|---|---|---|---|
| standard_rifle | waffe_gewehr_01 | 0,85 m | 0,30 m | −Z, [0, 0.1945, −0.5] | [0.5, 0.33, 0.73] |
| compact_blaster | waffe_kompakt_01 | 0,45 m | 0,15 m | −Z, [0, 0.2300, −0.5] | [0.5, 0.41, 0.74] |
| medictool_blaster | waffe_sani_01 | 0,35 m | 0,17 m | −Z, [0, 0.3370, −0.5] | [0.5, 0.41, 0.87] |
| heavy_blaster | waffe_schwer_01 | 1,05 m | 0,39 m | −Z, [0, 0.1949, −0.5] | [0.5, 0.31, 0.84] |
| sniper_rifle | waffe_sniper_01 | 1,20 m | 0,33 m | −Z, [0, 0.1718, −0.5] | [0.5, 0.37, 0.79] |
| rocket_launcher | waffe_rakete_01 (Rücken) | 1,15 m | 0,36 m | −Z, [0, 0.1574, −0.5] | Rücken-Mitte |

Mündungsrichtung aus der Geometrie (`scripts/tests/waffen_tripo_geometrie.gd`, Probe `waffen_tripo_geometrie_probe.gd`): Mündung = Ende mit kleinerem Querschnitt in den äußeren 6 % (bei allen sechs −Z, Querschnitt dort 0,05–0,17 gegen 0,16–0,37 hinten), Griff = Z-Mittel der untersten 12 % liegt bei allen auf +Z. Das Warnband-Gelb des Rohrs wird in der Textur kaum erkannt (1 Treffer), die Querschnitt-Regel entscheidet; im Bild prüfen. Griffpunkt: Höhe 60 % von Unterkante zur Laufachse, geschätzt – Sitz in der Hand nur per Bild.
Prüfer-Grenze Querschnitt 0,40 m statt 0,35 (echte Länge 1,05 m beim Schwerblaster, mit Tragegriff 0,39 m hoch).

Läufe (HEAD 8aefe45d8): gu9 Tripo – Katalog 204/0, task_403 48/0, task_344 39/1 (alte Prüfung), review7 17/0, review_completion 519/0, undersuit PASS, **Endprobe 56/0**; Kenney-Vertragsprüfer mit Kenney-Modellnamen absichtlich anders: task_175 35/3 (erwartet blaster-a/blaster-b), task_190 43/5 (sucht `BlasterVisual_sniper`/`BlasterVisual_rocketlauncherModern` und Kenney-Skala; der Tripo-Raketenwerfer sitzt laut Katalog-Prüfer K am BackSocket). gu10 Kenney – Katalog 204/0, task_175 38/0, task_190 48/0, task_174 85/0, task_172 44/3 = wie S0.

## Gewehr-Clip über Tripo (Paket G, 28.11.)

Zwei Tripo-Bewegungen (`art/figuren_soldat_20261128/animationen_tripo/gewehr_{zielen,feuern}_motion.glb`, nur Knotenbaum, 30 Knoten, T-Ruhepose, Blick +Z, Hüfte bei y = 0) als `AnimationLibrary` importiert: `nodes/import_as_skeleton_bones=true`, Pfad `PATH:Skeleton3D`, eigene BoneMap (Spine1/Spine2/Chest → Spine/Chest/UpperChest, Neck1 → Neck, Arm/ForeArm → UpperArm/LowerArm, Leg/Shin → UpperLeg/LowerLeg, ToeBase → Toes; keine Finger), Overwrite Axis, `normalize_position_tracks=false` (Hüft-Ruhe 0).

**Befund:** Retarget sauber, aber die Bewegung hält das Gewehr spiegelverkehrt. Roh: rechte Hand 0,55 m vor der Brust, linke 0,38 m. Auf dem Soldaten mit Waffe in der rechten Hand: Stützhand 0,25 m **hinter** der Schusshand, 0,12 m neben der Laufachse (`GEWEHR_BEFUND`). Einfaches Spiegeln der Clips (links/rechts tauschen, Quaternion an der YZ-Ebene spiegeln) trifft nicht (Fehler 0,18 Figurenhöhen, die Profilachsen sind links/rechts nicht spiegelgleich). Der Feuern-Clip lässt die rechte Hand mitten im Clip auf Brusthöhe zurückfallen.

**Stand:** Gewehr-Weiche im Katalog fertig (`rifle_loadouts` standard_rifle/heavy_blaster/sniper_rifle, `rifle_clips` → `shoot` = Zielen-Clip, S8-Arm-Versätze dabei aus), in den Daten **aus** (`rifle_clips_enabled: false`). Prüfer R erlaubt das Einschalten nur, wenn die Stützhand > 0,10 m vor der Schusshand und < 0,08 m an der Laufachse liegt. Bild `10_waffe_gewehr_tripoclip_*` zeigt den Clip zur Ansicht.

**Nachtrag (zwei rechtshändige Tripo-Zielbewegungen):** `gewehr_zielen_02_motion.glb` („Aiming a Long Rifle") besteht die Sperre: Stützhand 0,20 m vor der Schusshand, 0,079 m neben der Laufachse (Grenze 0,08 – knapp), Mündung vorn dot 0,98–0,99, Kolben 0,10 m an der rechten Schulter, Waffe aufrecht (dot 0,97), tiefster Fuß −0,015 m gegen Ruhe. **Weiche damit eingeschaltet** (`rifle_clips.shoot = tripo_gewehr_zielen_02/*`, `rifle_clips_enabled: true`) für standard_rifle, heavy_blaster, sniper_rifle; Prüfer R prüft zusätzlich Kolben (< 0,15 m) und Füße (< 0,05 m). `gewehr_zielen_03_motion.glb` fällt durch (Stützhand 0,27 m hinter der Schusshand, 0,29 m neben der Achse, Waffe gekippt dot 0,51) – nicht eingecheckt.

**Ausweg (leitende Sitzung, falls 02 im Bild nicht überzeugt):** Bewegung bei Tripo auf einen unserer gerigten Soldaten legen (rechtshändig: rechte Hand am Griff nahe Schulter, linke Hand vorn am Handschutz) und als FBX/GLB mit Skelett liefern; dann `rifle_clips` darauf zeigen, Halte-Pose (0,42) prüfen, Weiche einschalten.

## S6 – für die leitende Sitzung (mit Fenster)

Start (Wegwerf-Profil, Björns Spiel darf nicht laufen bzw. nicht stören):

```
$env:APPDATA="$env:TEMP\sb_gu_profil"
$env:SB_CAPTURE_OUT="$env:TEMP\sb_gu_bilder"
godot_console.exe --path C:\dev\SternenBuergerchen-worktrees\spielrunde-tanker-20261121 --windowed --resolution 1280x720 -s scripts/tests/figur_soldat_capture_probe.gd *> "$env:TEMP\sb_gu_bilder.log"
```

Optional `SB_CAPTURE_SIZES` (Standard `5.5,34`). Ausgabe: `NN_<pose>_<größe>.png` (Posen stehen, gehen, zielen, hocken, tod; von links suit F/E, light F/E, medium F/E, heavy F/E), `befunde.txt` mit allen Messzeilen, `STRIPE_BILD` (Teamfarb-Bildpunkte), `FRAMETIME figur=tripo_medium|kenney n=40`.

Nur per Bild zu bestätigen:
- Aussehen der vier Stufen, Haut an Hüfte/Knie (die Hüftgelenke der Tripo-Skelette liegen vor/hinter statt neben der Hüfte), Hocken (zerrt in F1).
- Waffe sitzt in der Hand (Griffpunkt `grip_fraction` geschätzt), Lage beim Gehen/Hocken, Stützhand-Haltung (S8), Rückenhalterung.
- Farbmaske: wirkt der Schulterfleck als Teamkennung, ist er bei Kameragröße 34 lesbar, stört das Randlicht?
- Lesbarkeit bei 34 gegen die Teamscheibe; ein Größenzuschlag ist nicht eingebaut (nur auf Björns Wort).
- Bildzeit 40 Figuren gegen Kenney.
