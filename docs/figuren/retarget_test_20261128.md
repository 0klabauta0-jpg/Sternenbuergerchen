# Testfigur: Tripo-Soldat mit freien Animationen (Paket F1, 28.11.2026)

Frage: Trägt die Kette „Tripo-Figur → Skelett → freie Animationen (Quaternius) → Godot"? Am Spiel wird nichts umgestellt; alles hier ist Probe.

## Kurzergebnis (kopflos ermittelt, Bildbefunde stehen noch aus)

- Die Zuordnung hat auf Anhieb sauber funktioniert: Der Soldat bekommt das Humanoid-Profil (52 von 56 Profilknochen), beide Bibliotheken laufen auf ihm. Kein Knochen verdreht, die Haut zerreißt in keiner geprüften Pose.
- 254 Clips frei nutzbar (UAL1: 120, UAL2: 134), alle auf der Stelle (kein Wurzelversatz bei den Schleifenclips).
- Kopf- und Handknochen heißen nach dem Import `Head` und `RightHand`, genau wie die Namen, nach denen das Spiel seine Anker sucht.
- Offen: das Aussehen in den Bildern (Haut an Knien und Hüfte, Lesbarkeit bei Kameragröße 34), die Bildzeit mit 40 Figuren, und der fehlende Gewehr-Clip (nur Pistole).
- Vorläufige Einschätzung: **trägt, mit kleiner Nacharbeit** (siehe unten).

## Bildbefunde (Aufnahme mit Fenster, leitende Sitzung, 28.11. 18:42)

Bilder: `C:\dev\SternenBuergerchen-builds\grafik-2026-11-28\f1\` (16 Einzelbilder, `tafel_posen.png`) und `..\f1_posen_nah.png` (Ausschnitte 2×).

- Posen: Stehen, Gehen, Rennen, Hocken und Tod sind auf der Testfigur klar erkennbar und richtig ausgerichtet; bei 2× Ausschnitt kein Reißen an Knie, Hüfte, Schulter. „Gewehr halten"/„Schießen" sind Pistolen-Clips und wirken mit hängenden Armen kaum als Zielen – ein Gewehr-Clip fehlt wirklich. „Sitzen" sieht ohne Sitzmöbel wie Stehen aus.
- Größe: Testfigur und Mechaniker 1,80 m (0,5235 Einheiten). Die heutige Kenney-Kampffigur steht im Spiel bei 0,828 Einheiten = 2,85 m und ist damit gut eineinhalbmal so groß wie ein 1,8-m-Mensch neben einem Tripo-Gebäude.
- Lesbarkeit: Bei Kameragröße 34 sind alle drei Figuren nur wenige Bildpunkte hoch; die Testfigur ist dort kaum noch von Boden zu trennen (gedeckte Farben). Für das Spiel braucht es mehr Kontrast (Freund/Feind-Farbe, Helm) oder einen Lesbarkeitszuschlag in der Größe.
- Farbe: Der Soldat wirkt im Spiellicht bräunlich-grau statt „off-white/gunmetal" wie im Prompt.
- Bildzeit (40 Figuren, Gehen, 10 s, mit Fenster): Testfigur 2,46 ms Mittel / 4,44 ms p95, Kenney 1,70 / 2,45 → rund 0,8 ms mehr für 40 Figuren (5500 gegen 1604 Dreiecke).
- Urteil: **trägt mit Nacharbeit** – Gewehr-Clips beschaffen oder bauen, Waffen-Offsets neu einstellen, Größe/Lesbarkeit festlegen, Clip-Namen umsetzen.

## Dateien

| Datei | Zweck |
|---|---|
| `art/figuren_test_20261128/soldat_test_01.glb` (+ `.import`) | Tripo-Soldat, T-Pose, Mixamo-artiges Skelett (55 Knochen) |
| `art/figuren_test_20261128/animationen/UAL1.glb`, `UAL2.glb` (+ `.import`) | Quaternius Universal Animation Library 1 und 2 (ohne Wurzelbewegung), CC0 |
| `art/figuren_test_20261128/bonemap_tripo_soldat.tres`, `bonemap_quaternius_ual.tres` | die zwei Zuordnungen als eigene Ressourcen (zum Nachsehen/Laden im Editor); die `.import`-Dateien tragen dieselbe Zuordnung inline |
| `scenes/tests/figur_retarget_probe.tscn` | Bühne der Aufnahme-Probe (nur Test, in keinem Menü) |
| `scripts/tests/figur_retarget_capture_probe.gd` | Aufnahme-Probe (mit Fenster) |
| `scripts/tests/figur_retarget_verifier.gd` | kopfloser Prüfer, 45 Prüfungen |
| `scripts/tests/figur_retarget_tools.gd` | gemeinsame Hilfen (Vermessung, Haut, Zuordnungstabelle) |
| `scripts/tests/figur_retarget_bones_probe.gd`, `..._bonemap_probe.gd`, `..._pose_probe.gd` | kopflose Mess-Skripte (Knochenlisten, Zuordnungen erzeugen, Posenvergleich) |

Nur die drei `.import`-Dateien dieser Modelle sind ausnahmsweise eingecheckt (Björn, 28.11.), weil die Zuordnung darin steht. Beim Import entsteht neben dem Soldaten die Textur `soldat_test_01_sci-fi_frontier_soldier_basecolor.jpg` (aus dem GLB herausgezogen, wird nicht eingecheckt, entsteht beim Import neu).

## Import-Schlüssel (Godot 4.6.2)

Soldat (`importer="scene"`) und UAL1/UAL2 (`importer="animation_library"`, `type="AnimationLibrary"`, ergibt eine `.res`, die `load()` direkt als `AnimationLibrary` liefert). Alle drei, unter `_subresources` → `nodes` → `PATH:<Pfad zum Skeleton3D>`:

| Schlüssel | Wert |
|---|---|
| `retarget/bone_map` | inline `BoneMap` mit inline `SkeletonProfileHumanoid` (die `.import`-Datei erlaubt keinen Verweis auf eine `.tres`) |
| `retarget/bone_renamer/rename_bones` | `true` |
| `retarget/bone_renamer/unique_node/make_unique` | `true` (Skelett wird `%GeneralSkeleton`) |
| `retarget/bone_renamer/unique_node/skeleton_name` | `"GeneralSkeleton"` |
| `retarget/rest_fixer/retarget_method` | `1` = Overwrite Axis (0 = None, 2 = Use Retarget Modifier) |
| `retarget/rest_fixer/normalize_position_tracks` | `true` |
| `retarget/rest_fixer/reset_all_bone_poses_after_import` | `true` |
| `retarget/remove_tracks/unmapped_bones` | `true` |

Pfade: Soldat `PATH:Node/node_0/Armature/Skeleton3D` (die Tripo-Knoten heißen so), UAL `PATH:Armature/Skeleton3D`. Nicht gebraucht: `fix_silhouette` (die Posen stimmen ohne). Schleifen-Kennzeichen kommen aus den GLBs selbst (99 von 254 Clips Schleife).

Wirkung: Die Spuren der Bibliotheken heißen `%GeneralSkeleton:Hips` usw.; der Soldat hat nach dem Import dieselben Knochennamen. Ein `AnimationPlayer` mit `root_node` auf die Soldat-Wurzel spielt die Clips ab (so baut das Spiel seine Figuren schon heute). Der Rest-Fixer dreht die Rohachsen des Soldaten: Roh lag die Armspanne auf Z, nach dem Import auf X, die Figur schaut nach +Z (Zehen vor den Fersen).

## Knochenzuordnung

Von Hand zugeordnet wurde alles (kopflos gibt es keine Auto-Zuordnung des Editors); die Namen folgen eindeutigen Mustern und wurden am Rohlisting der GLBs (`SB_PROBE_RAW=1`) geprüft.

**Soldat (Mixamo-Namen mit `mixamorig_`, 55 Knochen, 52 zugeordnet):**
Hips, Spine/Spine1/Spine2 → Spine/Chest/UpperChest, Neck, Head, Schultern, `Arm`/`ForeArm`/`Hand` → UpperArm/LowerArm/Hand, `UpLeg`/`Leg`/`Foot`/`ToeBase` → UpperLeg/LowerLeg/Foot/Toes, Finger `Thumb1-3` → Metacarpal/Proximal/Distal, `Index/Middle/Ring/Pinky 1-3` → Proximal/Intermediate/Distal (Pinky = Little).
- Rot (nicht zuordenbar, 3): `mixamorig_LeftHandIndex4` (nur links gibt es einen vierten Zeigefingerknochen, Tripo-Asymmetrie), `mixamorig_LeftToe_End`, `mixamorig_RightToe_End` (Endknochen ohne Profilgegenstück). Bleiben im Skelett, bekommen keine Animation.
- Profilknochen ohne Gegenstück im Soldaten: `Root` (hat keinen Wurzelknochen), `LeftEye`, `RightEye`, `Jaw`.

**Quaternius UAL (65 Knochen, 53 zugeordnet):**
root → Root, pelvis → Hips, spine_01/02/03 → Spine/Chest/UpperChest, neck_01 → Neck, Head, clavicle → Shoulder, upperarm/lowerarm/hand, thigh/calf/foot/ball → UpperLeg/LowerLeg/Foot/Toes, Finger `thumb_01-03` → Metacarpal/Proximal/Distal, `index/middle/ring/pinky_01-03` → … .
- Rot (12): die zehn Fingerspitzen-Endknochen `*_04_leaf_l/r` und `ball_leaf_l/r`.
- Profilknochen ohne Gegenstück: `LeftEye`, `RightEye`, `Jaw`.

## Befunde (kopflos)

| Befund | Wert |
|---|---|
| Clip-Anzahl | UAL1 120, UAL2 134 (gesamt 254), je Clip 52 Spuren (51 Drehungen + Hüftposition) |
| Spuren auf Knochen, die der Soldat nicht hat | 0 von 6240 (UAL1) und 0 von 6968 (UAL2) |
| Soldat Rohhöhe | 0,992 Modelleinheiten; Skalierung 0,5279 ergibt 0,5235 Einheiten = 1,800 m (0,2908 Einheiten je Meter, geprüft in `data/visual/outpost_structure_models.json`) |
| Soldat Netz | 3624 Ecken, 5500 Dreiecke, 1 Material, 55 Knochen |
| Kenney-Figur (heute im Spiel) | 1029 Ecken, 1604 Dreiecke, 58 Knochen (davon viele Steuerknochen); bei der Spielskalierung 0,22 ist sie **0,83 Einheiten hoch** (Rohhöhe 3,76), das entspricht 2,85 m nach dem Gebäudemaßstab. Kopfknochen bei 72 %, Handknochen bei 60 % der Höhe (Comic-Proportion) |
| Tripo-Mechaniker | 4513 Ecken, 2912 Dreiecke, 4 Materialien, 45 Knochen, nur 2 Clips (`idle`, `walk`); Proportion wie Kenney (Kopf 72 %, Hand 60 %); auf 0,5235 gesetzt (Faktor 0,2941) |
| Wurzelbewegung | Alle 99 Schleifenclips laufen auf der Stelle (Hüftversatz Anfang gegen Ende höchstens 0,05, Hüftausschlag höchstens 0,24 – gemessen in Bibliothekseinheiten, Figur 1,83 m; Gehen/Rennen/Sprint: Versatz 0,000, Ausschlag 0,04–0,08). 26 Einmalclips wandern mehr als 0,15, erwartungsgemäß Übergänge und Stürze (z. B. `Death01` 0,50, `Death02` 1,06, `Sitting_Enter` 0,27, `Crouch_Enter` 0,21). Alle Zeilen: `ROOTMOTION ...` in `befunde.txt` der Aufnahme-Probe |
| Anker | `ATTACH hand_r=RightHand head=Head` (Testfigur, Kenney, Mechaniker alle Treffer in den Namenslisten des Spiels). Testfigur: Hand bei 76 %, Kopf bei 88 % der Höhe |
| Haut in Pose | Kantenstreckung gegenüber der Ruheform, Gehen: p99 1,29, max 1,97; Hocken: p99 1,56, **max 5,42** (9 von 11 000 Kanten über 2,5); Pistole schießen: p99 1,39, max 2,98. Kein Zerreißen, aber Stellen mit Zerrung bei tiefem Hocken (Knie/Hüfte) – im Bild prüfen |
| Hocken | Höhe 52 % des Stehens (0,272 gegen 0,523 Einheiten) |
| Blickrichtung | Soldat nach Import: +Z. Der Spielwert `rotation_degrees_y: 270` in `data/npc_unit_visual_mapping.json` gilt für Kenney; die Testfigur schaut ebenfalls in +Z, braucht also denselben Wert |

## Tabelle: Spiel-Clip → Bibliotheks-Clip (17 Kenney-Clips)

Clip-IDs mit Bibliothek (`ual1/` = UAL1, `ual2/` = UAL2). Schleife = so aus der Bibliothek importiert.

| Spiel-Clip | Bibliotheks-Clip | Schleife | Alternativen / Bemerkung |
|---|---|---|---|
| `idle` | `ual1/Idle` | ja | `Idle_LookAround`, `Idle_Tired`, `Idle_Talking`, ual2 `Idle_FoldArms` |
| `walk` | `ual1/Walk` | ja | `Walk_Formal`; ual2 `Walk_Fwd` (gleiche Messwerte wie `Walk`), `Walk_Fwd_L/R`, `Walk_L/R`, `Walk_Bwd` |
| `run` | `ual1/Jog_Fwd` | ja | `Sprint` (schneller), `Jog_Fwd_L/R`, `Jog_Left/Right`, `Jog_Bwd` |
| `crouch` | `ual1/Crouch_Enter` | nein | Übergang in die Hocke (Hüftversatz 0,21); als Haltepose besser `Crouch_Idle` im Endzustand |
| `crouchIdle` | `ual1/Crouch_Idle` | ja | |
| `crouchWalk` | `ual1/Crouch_Fwd` | ja | `Crouch_Fwd_L/R`, `Crouch_Left/Right`, `Crouch_Bwd` |
| `shoot` | `ual1/Pistol_Shoot` | nein | **nur Pistole**; ein Gewehr-Clip fehlt in beiden Bibliotheken (`Pistol_Idle`, `Pistol_Aim_Neutral/Up/Down`, `Pistol_Reload` vorhanden) |
| `death` | `ual1/Death01` | nein | `Death02` (fällt 1,06 weit); Tod läuft einmal und bleibt stehen, wie im Spiel |
| `attack` | `ual1/Punch_Jab` | nein | ual2 `Melee_Combo`, `Melee_Hook`, `Sword_*` |
| `punch` | `ual1/Punch_Cross` | nein | `Punch_Jab` |
| `kick` | `ual1/Kick` | nein | ual2 `Melee_Knee` |
| `jump` | `ual1/Jump` | ja | `Jump_Start`, `Jump_Land`; ual2 `DoubleJump` |
| `interactStanding` | `ual1/Interact` | nein | `PickUp_Table`, `Push` |
| `interactGround` | `ual1/PickUp_Kneeling` | nein | `Fixing_Kneeling` |
| `racingIdle` | `ual1/Driving` | ja | sitzende Fahrhaltung |
| `racingLeft` | — | — | kein Gegenstück (Lenkausschlag nach links); nur im Showcase benutzt, `Driving` als Ersatz |
| `racingRight` | — | — | wie `racingLeft` |

Abgeleitete Kampfclips des Spiels (`standShoot`, `walkShoot`, `runShoot`, `crouchShoot`, …): das Spiel mischt einen Grundclip mit dem Oberkörper von `shoot` (Knochen nach Namensteilen `spine, chest, neck, head, shoulder, arm, hand, thumb, index, middle, ring, pinky`). Mit den neuen Knochennamen passen alle Teile außer den Kleinfingern (`Little…` enthält „pinky" nicht) – kleine Anpassung der Namensliste nötig. Der Kopfsteuerknochen `HipsCtrl` gibt es beim Soldaten nicht, `Hips` schon.

## Prüfer

`scripts/tests/figur_retarget_verifier.gd` (kopflos): 45 Prüfungen, Ergebnis `FIGUR_RETARGET_VERIFIER_PASS checks=45 fail=0`. Prüft: drei Dateien laden, Skelett `GeneralSkeleton`, Profilknochen Hips/Spine/Head/LeftHand/RightHand/LeftFoot/RightFoot, ≥ 50 Profilknochen, beide Bibliotheken ≥ 100 Clips mit Spuren auf den Kernknochen und keine Spur auf einen fehlenden Knochen, Zuordnungstabelle zeigt auf echte Clips, Höhe nach Skalierung 1,7–1,9 m, Fußsohle auf y=0, Blick nach +Z, Anker nach Spielnamen, Haut-Streckung bei Gehen/Hocken/Schießen, Hocken niedriger als Stehen, Schleifenclips ohne Hüftwanderung.

## Aufnahme-Probe

Start (mit Fenster, Wegwerf-Profil):

```
$env:APPDATA="$env:TEMP\sb_f1_profil"
$env:SB_CAPTURE_OUT="$env:TEMP\sb_f1_bilder"
godot_console.exe --path C:\dev\SternenBuergerchen-worktrees\spielrunde-tanker-20261121 --windowed --resolution 1280x720 -s scripts/tests/figur_retarget_capture_probe.gd *> "$env:TEMP\sb_f1_bilder.log"
```

Umgebungsvariablen: `SB_CAPTURE_OUT` (Pflicht), `SB_CAPTURE_SIZES` (Standard `5.5,34`; z. B. `2,5.5,34` für Nahaufnahmen), `SB_CAPTURE_TEST_HEIGHT` (Standard 0,5235; `0.8148` stellt die Testfigur auf die heutige Kenney-Höhe), `SB_CAPTURE_DRY=1` (kopflos, ohne Bilder). Laufzeit etwa eine Minute; harte Obergrenze 300 s.
Ausgabe: je Pose und Größe ein PNG 1280×720 (`NN_<pose>_<größe>.png`), `tafel_posen.png` (alle 8 Posen bei der ersten Größe, 4×2), `befunde.txt` (alle `CLIPS`, `HOEHE`, `MESH`, `ATTACH`, `VORNE`, `ROOTMOTION`, `FRAMETIME`, `POSE`-Zeilen).

Bühne: Kamera wie `terrain_map_3d_view.gd` (orthogonal, Gier 45°, Neigung 40° mit demselben Abstandsrechenweg), Licht und Umgebung aus dem Kunstprofil des Spiels samt Einsatz-Stimmung; Boden einfarbig im Bodenton (der echte Bodenshader gehört zur Kartenansicht). Von der Kamera aus gesehen: Kenney links, Testfigur Mitte, Mechaniker rechts, dahinter Müllers Farm als Maßstab (Modell 0,2908 Einheiten je Meter). Die Posen: Stehen, Gehen, Rennen, Hocken, Gewehr halten (Pistole), Schießen (Pistole), Tod, Sitzen; Gehen/Rennen/Schießen in der Mitte des Clips.

Die Zeitmessung (`FRAMETIME figur=… n=40 mean_ms=… p95_ms=…`) stellt 40 Figuren mit Gehen-Clip bei Kameragröße 10 auf, 10 s nach 45 Aufwärmbildern, Vsync aus; zusätzlich `render_cpu_ms`/`render_gpu_ms`. Die kopflosen Zahlen (alle 6,9 ms) sind nicht aussagekräftig.

## Bildbefunde (von der leitenden Sitzung nach den Aufnahmen auszufüllen)

| Pose | Testfigur 5,5 | Testfigur 34 | Haut/Verdrehung | gegen Kenney | gegen Mechaniker |
|---|---|---|---|---|---|
| Stehen | | | | | |
| Gehen | | | | | |
| Rennen | | | | | |
| Hocken | | | | | |
| Gewehr halten | | | | | |
| Schießen | | | | | |
| Tod | | | | | |
| Sitzen | | | | | |

- Blickrichtung/Seitenverkehrung (links/rechts vertauscht?): 
- Maßstab gegen Gebäude (Tür 2,1 m): 
- Lesbarkeit bei 34 (Silhouette, Farbe, Team-Erkennung): 
- Schatten/Beleuchtung gegenüber Kenney: 

Bildzeit (aus `befunde.txt` der Aufnahme mit Fenster):

| Figur | n | mean_ms | p95_ms | render_cpu_ms | render_gpu_ms |
|---|---|---|---|---|---|
| Testfigur | 40 | | | | |
| Kenney | 40 | | | | |

## Einschätzung (vorläufig, nur aus den kopflosen Messungen)

**Trägt, mit kleiner Nacharbeit.**

Dafür: Die Zuordnung ist sauber, beide Bibliotheken laufen ohne eine einzige Spur ins Leere, alle Schleifenclips laufen auf der Stelle, Anker finden sich unter den Namen des Spiels, die Haut zerreißt nicht, und das Netz ist mit 5500 Dreiecken gut dreimal so groß wie Kenneys (1604).

Nacharbeit / Risiken:
1. **Kein Gewehr-Clip**: Quaternius UAL1/2 kennen nur Pistole, Bogen, Schwert, Zauber. Für „Gewehr halten/schießen" entweder Pistolen-Clips als Ersatz (und Oberkörper-Mischung wie heute) oder ein weiteres freies Paket mit Gewehr-Clips (selbst gleich zuordnen) oder eigene Clips.
2. **Hocken zerrt** (Kanten bis Faktor 5): Tripo-Gewichte an Knie/Hüfte; im Bild prüfen, bei Bedarf Gewichte in Blender glätten.
3. **Blaster und Helm**: Die Offsets in `data/npc_unit_visual_mapping.json` (`rotation_degrees [90,90,180]`, `scale 0.014` …) sind auf Kenneys Knochenachsen und Zentimetermaßstab geeicht; der Rest-Fixer legt die Achsen nach dem Humanoid-Profil neu. Die Handanker brauchen neue Werte (ein Durchgang mit Bild).
4. **Größe**: Kenney steht im Spiel bei 0,83 Einheiten, ein 1,8-m-Soldat bei 0,52. Gleicher Maßstab wie die Gebäude heißt ein deutlich kleineres Männchen (bei Kameragröße 34 etwa 11 statt 17 Bildpunkte). Lesbarkeit entscheiden die Bilder.
5. **Einbau**: Das Spiel lädt Clips einzeln aus `.fbx` mit Namen wie `idle`, `walk`. Mit den Bibliotheken braucht es eine Namensumsetzung (Tabelle oben) beim Aufbau der Bibliothek; die Spurpfade `%GeneralSkeleton:…` setzen voraus, dass der `AnimationPlayer` mit `root_node` auf die Wurzel der Figurenszene zeigt (wie heute).
6. Die 21-MB-Bibliotheken liegen jetzt im Repo; im Spiel würde man nur die benutzten Clips in eine kleine eigene Bibliothek kopieren.

Ausweichwege, falls die Bilder enttäuschen: (a) Figur in Blender an das Quaternius-Skelett binden und die Gewichte dort glätten, (b) Tripo-eigene Bewegungen.
