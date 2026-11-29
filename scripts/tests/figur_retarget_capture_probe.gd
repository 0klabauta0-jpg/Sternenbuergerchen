extends SceneTree
## Aufnahme-Probe Paket F1 (28.11.2026): Testfigur (Tripo-Soldat + Quaternius-Animationen) gegen die heutige
## Kenney-Kampffigur und den Tripo-Mechaniker, vor einem Tripo-Gebaeude, Kamera wie im Einsatz.
## Startet MIT Fenster (ohne --headless), beendet sich selbst; harte Obergrenze ueber einen Timer.
## Pflicht: Umgebungsvariable SB_CAPTURE_OUT = Ausgabeordner (PNG, tafel_posen.png, befunde.txt).
## Optional: SB_CAPTURE_SIZES="5.5,34" (Kameragroessen), SB_CAPTURE_DRY=1 (kopflos: nichts aufnehmen, Zeitmessung 1 s),
## SB_CAPTURE_TEST_HEIGHT=0.5235 (Zielhoehe von Testfigur und Mechaniker in Welteinheiten; die Kenney-Figur steht
## mit der Spielskalierung 0,22 und ist damit 0,83 Einheiten hoch).
## Start (Beispiel):
##   $env:SB_CAPTURE_OUT="$env:TEMP\sb_f1_bilder"; godot.exe --path . -s scripts/tests/figur_retarget_capture_probe.gd

const TOOLS := preload("res://scripts/tests/figur_retarget_tools.gd")
const ART := preload("res://scripts/terrain/frontier_art_profile.gd")
const STAGE_PATH := "res://scenes/tests/figur_retarget_probe.tscn"
const SIZE := Vector2i(1280, 720)
## Kamera wie scripts/terrain/terrain_map_3d_view.gd (_update_camera_transform): orthogonal, Gier 45, Neigung 40.
const CAM_YAW_DEG := 45.0
const CAM_PITCH_DEG := 40.0
const HARD_LIMIT_S := 300.0
const FRAMETIME_N := 40
const FRAMETIME_S := 10.0
const FRAMETIME_WARMUP_FRAMES := 45
const SPACING := 0.9  # Abstand der drei Figuren in Welteinheiten (entlang der Bild-Rechten)

## id, Beschriftung, Bibliotheks-Clip der Testfigur, Kenney-Clip, Mechaniker-Clip, Zeitpunkt im Clip (0..1)
const POSEN := [
	{"id": "stehen", "label": "Stehen", "ual": "ual1/Idle", "kenney": "idle", "mech": "idle", "t": 0.0},
	{"id": "gehen", "label": "Gehen", "ual": "ual1/Walk", "kenney": "walk", "mech": "walk", "t": 0.5},
	{"id": "rennen", "label": "Rennen", "ual": "ual1/Jog_Fwd", "kenney": "run", "mech": "walk", "t": 0.5},
	{"id": "hocken", "label": "Hocken", "ual": "ual1/Crouch_Idle", "kenney": "crouchIdle", "mech": "idle", "t": 0.0},
	{"id": "gewehr", "label": "Gewehr halten (Pistole)", "ual": "ual1/Pistol_Aim_Neutral", "kenney": "shoot", "mech": "idle", "t": 0.0},
	{"id": "schiessen", "label": "Schiessen (Pistole)", "ual": "ual1/Pistol_Shoot", "kenney": "shoot", "mech": "idle", "t": 0.5},
	{"id": "tod", "label": "Tod", "ual": "ual1/Death01", "kenney": "death", "mech": "idle", "t": 0.97},
	{"id": "sitzen", "label": "Sitzen", "ual": "ual1/Sitting_Idle", "kenney": "racingIdle", "mech": "idle", "t": 0.0},
]

var _out := ""
var _dry := false
var _lines: PackedStringArray = PackedStringArray()
var _vp: SubViewport
var _stage: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _prof
var _lib1: AnimationLibrary
var _lib2: AnimationLibrary
var _kenney_lib: AnimationLibrary
var _right := Vector3.ZERO
var _fit_cache := {}
var _target_h: float = TOOLS.TARGET_HEIGHT_UNITS


func _init() -> void:
	_out = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	_dry = OS.get_environment("SB_CAPTURE_DRY") == "1"
	var th := OS.get_environment("SB_CAPTURE_TEST_HEIGHT").strip_edges()
	if th.is_valid_float() and float(th) > 0.05:
		_target_h = float(th)
	if _out == "":
		print("CAPTURE_FAIL SB_CAPTURE_OUT ist nicht gesetzt (Pflicht)")
		quit(1)
		return
	create_timer(HARD_LIMIT_S).timeout.connect(func() -> void:
		_p("CAPTURE_TIMEOUT")
		_write_report()
		quit(2))
	call_deferred("_run")


func _p(line: String) -> void:
	print(line)
	_lines.append(line)


func _write_report() -> void:
	if _out == "":
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var f := FileAccess.open(_out.path_join("befunde.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()


# ------------------------------------------------------------------ Buehne

func _setup_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_stage = (load(STAGE_PATH) as PackedScene).instantiate()
	_vp.add_child(_stage)
	_cam = _stage.get_node("Kamera") as Camera3D
	_sun = _stage.get_node("Sonne") as DirectionalLight3D
	_env = (_stage.get_node("Umgebung") as WorldEnvironment).environment
	_prof = ART.new()
	# Wie das Spiel (terrain_map_3d_view.gd): Grundwerte, dann Kunstprofil, dann Einsatz-Stimmung.
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.12, 0.13, 0.12, 1.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.82, 0.86, 0.88, 1.0)
	_env.ambient_light_energy = 0.92
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 0.78
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 0.92
	_prof.apply_environment(_env)
	_prof.apply_mission_environment(_env, false, true)
	_sun.light_energy = 1.18
	_sun.light_color = Color.WHITE
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.42
	_sun.shadow_blur = 2.15
	_prof.apply_light(_sun)
	_prof.apply_mission_light(_sun)
	# Boden: einfarbig im Bodenton des Kunstprofils (der echte Bodenshader haengt an der Kartenansicht).
	var ground := _stage.get_node("Boden") as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _prof.surface_color("ground")
	mat.roughness = 1.0
	ground.set_surface_override_material(0, mat)
	var yaw := deg_to_rad(CAM_YAW_DEG)
	_right = Vector3(cos(yaw), 0.0, -sin(yaw))


func _apply_camera(size: float, focus: Vector3) -> void:
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = size
	var yaw := deg_to_rad(CAM_YAW_DEG)
	var pitch := deg_to_rad(CAM_PITCH_DEG)
	var horizontal_distance := maxf(size * 1.08, 10.0)
	var height := maxf(sin(pitch) * size * 1.18, 8.0)
	_cam.position = focus + Vector3(sin(yaw) * horizontal_distance, height, cos(yaw) * horizontal_distance)
	_cam.look_at(focus, Vector3.UP)
	_sun.directional_shadow_max_distance = ART.shadow_distance_for_size(size, 0.0)
	_env.ssao_enabled = ART.mission_ssao_wanted(size, false)


# ------------------------------------------------------------------ Figuren

func _best_animation(node: Node, preferred: String) -> Animation:
	for pl in node.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = pl
		for n in player.get_animation_list():
			var low := String(n).to_lower()
			if low == "reset" or low.contains("targeting pose"):
				continue
			if low.contains(preferred.to_lower()):
				return player.get_animation(n)
		for n in player.get_animation_list():
			var low2 := String(n).to_lower()
			if low2 != "reset" and not low2.contains("targeting pose"):
				return player.get_animation(n)
	return null


func _build_kenney_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for clip in TOOLS.KENNEY_CLIPS:
		var ps := load(TOOLS.KENNEY_ANIM_DIR + clip + ".fbx") as PackedScene
		if ps == null:
			_p("KENNEY_CLIP_FEHLT %s" % clip)
			continue
		var inst := ps.instantiate()
		var anim := _best_animation(inst, clip)
		if anim != null:
			var d := anim.duplicate(true) as Animation
			d.loop_mode = Animation.LOOP_NONE if clip == "death" else Animation.LOOP_LINEAR
			lib.add_animation(clip, d)
		inst.free()
	return lib


func _skin_kenney(model: Node) -> void:
	var tex := load(TOOLS.KENNEY_SKIN_PATH) as Texture2D
	if tex == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.9
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat


## Stellt eine Figur auf: Halter -> Modell. fixed_scale > 0: feste Skalierung, sonst Hoehe auf TARGET_HEIGHT_UNITS.
func _spawn_figure(path: String, parent: Node3D, offset_right: float, fixed_scale: float) -> Dictionary:
	var ps := load(path) as PackedScene
	if ps == null:
		_p("FIGUR_FEHLT %s" % path)
		return {}
	var model: Node3D = ps.instantiate()
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.add_child(model)
	if _fit_cache.has(path):
		# Gleiche Figur schon vermessen (Bildzeit-Messung mit 40 Stueck): Werte uebernehmen, nicht neu messen.
		var c: Dictionary = _fit_cache[path]
		holder.scale = Vector3.ONE * float(c["s"])
		holder.rotation.y = float(c["yaw"])
		holder.position = _right * offset_right
		holder.position.y = float(c["dy"])
		return {"holder": holder, "model": model, "scale": c["s"], "height": c["height"], "forward": c["fwd"]}
	var raw := TOOLS.world_bounds(model)
	var s := fixed_scale if fixed_scale > 0.0 else _target_h / maxf(raw.size.y, 0.0001)
	holder.scale = Vector3.ONE * s
	var fwd := TOOLS.forward_xz(model)
	var toward_camera := Vector3(sin(deg_to_rad(CAM_YAW_DEG)), 0.0, cos(deg_to_rad(CAM_YAW_DEG)))
	holder.rotation.y = atan2(toward_camera.x, toward_camera.z) - atan2(fwd.x, fwd.z)
	var fitted := TOOLS.world_bounds(model)
	holder.position = _right * offset_right
	holder.position.y = -fitted.position.y
	var final_b := TOOLS.world_bounds(model)
	_fit_cache[path] = {"s": s, "yaw": holder.rotation.y, "dy": holder.position.y, "height": final_b.size.y, "fwd": fwd}
	return {"holder": holder, "model": model, "scale": s, "height": final_b.size.y, "forward": fwd}


func _spawn_testfigur(parent: Node3D, offset_right: float) -> Dictionary:
	var fig := _spawn_figure(TOOLS.SOLDAT_PATH, parent, offset_right, 0.0)
	if fig.is_empty():
		return fig
	var pl := TOOLS.make_library_player(_lib1, _lib2)
	fig["model"].add_child(pl)
	pl.root_node = pl.get_path_to(fig["model"])
	fig["player"] = pl
	fig["idle"] = "ual1/Idle"
	return fig


func _spawn_kenney(parent: Node3D, offset_right: float) -> Dictionary:
	var fig := _spawn_figure(TOOLS.KENNEY_MODEL_PATH, parent, offset_right, TOOLS.KENNEY_GAME_SCALE)
	if fig.is_empty():
		return fig
	_skin_kenney(fig["model"])
	var pl := AnimationPlayer.new()
	pl.name = "UnitVisualAnimationPlayer"
	pl.add_animation_library("", _kenney_lib)
	fig["holder"].add_child(pl)
	pl.root_node = pl.get_path_to(fig["model"])
	fig["player"] = pl
	fig["idle"] = "idle"
	return fig


func _spawn_mechanic(parent: Node3D, offset_right: float) -> Dictionary:
	var fig := _spawn_figure(TOOLS.MECHANIC_PATH, parent, offset_right, 0.0)
	if fig.is_empty():
		return fig
	var players: Array = fig["model"].find_children("*", "AnimationPlayer", true, false)
	fig["player"] = players[0] if not players.is_empty() else null
	fig["idle"] = _find_clip_suffix(fig["player"], "idle")
	return fig


func _find_clip_suffix(pl: AnimationPlayer, suffix: String) -> String:
	if pl == null:
		return ""
	for n in pl.get_animation_list():
		if String(n).to_lower().ends_with(suffix):
			return String(n)
	return ""


func _set_pose(fig: Dictionary, clip: String, t_frac: float) -> String:
	var pl = fig.get("player")
	if pl == null:
		return ""
	var use := clip
	if use == "" or not pl.has_animation(use):
		use = String(fig.get("idle", ""))
	if use == "" or not pl.has_animation(use):
		return ""
	pl.play(use)
	pl.seek(t_frac * pl.get_animation(use).length, true)
	pl.pause()
	return use


# ------------------------------------------------------------------ Aufnahme

func _grab(file: String) -> Image:
	var frames := 2 if _dry else 10
	for i in frames:
		await process_frame
	if _dry:
		_p("CAPTURE_DRY %s (kopflos, keine Aufnahme)" % file)
		return null
	var img := _vp.get_texture().get_image()
	if img == null or img.is_empty():
		_p("CAPTURE_FAIL %s (leeres Bild; kopflos?)" % file)
		return null
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var err := img.save_png(_out.path_join(file))
	_p("CAPTURE %s err=%d size=%s" % [file, err, str(img.get_size())])
	return img


func _label_image(text: String, px: Vector2i) -> Image:
	var svp := SubViewport.new()
	svp.size = px
	svp.transparent_bg = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.65)
	bg.size = Vector2(px)
	svp.add_child(bg)
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", 20)
	lb.position = Vector2(8, 2)
	svp.add_child(lb)
	root.add_child(svp)
	for i in 4:
		await process_frame
	var img := svp.get_texture().get_image()
	svp.queue_free()
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
	return img


func _build_board(shots: Array) -> void:
	# shots: Array von {"label", "image"} (8 Stueck, Kameragroesse 5,5)
	var cols := 4
	var tw := 640
	var th := 360
	var rows := ceili(float(shots.size()) / float(cols))
	var board := Image.create(cols * tw, rows * th, false, Image.FORMAT_RGBA8)
	board.fill(Color(0.08, 0.08, 0.09, 1.0))
	for i in shots.size():
		var tile: Image = (shots[i]["image"] as Image).duplicate()
		tile.convert(Image.FORMAT_RGBA8)
		tile.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		var dest := Vector2i((i % cols) * tw, (i / cols) * th)
		board.blit_rect(tile, Rect2i(0, 0, tw, th), dest)
		var cap: Image = await _label_image("%d  %s" % [i + 1, shots[i]["label"]], Vector2i(tw, 30))
		if cap != null:
			board.blend_rect(cap, Rect2i(Vector2i.ZERO, cap.get_size()), dest)
	var err := board.save_png(_out.path_join("tafel_posen.png"))
	_p("CAPTURE tafel_posen.png err=%d size=%s (Reihenfolge links nach rechts, oben nach unten: Figuren Testfigur | Kenney | Mechaniker)" % [err, str(board.get_size())])


# ------------------------------------------------------------------ Messungen

func _report_figure(name: String, fig: Dictionary) -> void:
	if fig.is_empty():
		return
	var h_units: float = fig["height"]
	_p("HOEHE figur=%s units=%.4f m=%.3f scale=%.4f" % [name, h_units, h_units / TOOLS.UNITS_PER_METER, fig["scale"]])
	var fwd: Vector3 = fig["forward"]
	_p("VORNE figur=%s modell_vorne_xz=(%.2f, %.2f) (Zehen vor Fuessen, im Modellraum vor der Drehung zur Kamera)" % [name, fwd.x, fwd.z])
	var st := TOOLS.mesh_stats(fig["model"])
	_p("MESH figur=%s tris=%d verts=%d surfaces=%d bones=%d" % [name, st["tris"], st["verts"], st["surfaces"], st["bones"]])
	var sk := TOOLS.first_skeleton(fig["model"])
	var head := TOOLS.find_bone_by_names(sk, TOOLS.HEAD_BONE_NAMES)
	var hand := TOOLS.find_bone_by_names(sk, TOOLS.RIGHT_HAND_BONE_NAMES)
	var head_y := -1.0
	var hand_y := -1.0
	if head != "":
		head_y = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(head))).origin.y / maxf(h_units, 0.0001)
	if hand != "":
		hand_y = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(hand))).origin.y / maxf(h_units, 0.0001)
	_p("ATTACH figur=%s hand_r=%s head=%s hand_hoehe_anteil=%.2f kopf_hoehe_anteil=%.2f" % [name, hand if hand != "" else "KEIN_TREFFER", head if head != "" else "KEIN_TREFFER", hand_y, head_y])


func _report_clips() -> void:
	var l1 := _lib1.get_animation_list()
	var l2 := _lib2.get_animation_list()
	_p("CLIPS ual1 n=%d: %s" % [l1.size(), ", ".join(l1)])
	_p("CLIPS ual2 n=%d: %s" % [l2.size(), ", ".join(l2)])
	var kc := _kenney_lib.get_animation_list()
	_p("CLIPS kenney n=%d: %s" % [kc.size(), ", ".join(kc)])
	for pair in [["ual1", _lib1], ["ual2", _lib2]]:
		var lib: AnimationLibrary = pair[1]
		for cn in lib.get_animation_list():
			var a := lib.get_animation(cn)
			var hm := TOOLS.hips_motion(a)
			_p("ROOTMOTION lib=%s clip=%s dxz=%.3f span_xz=%.3f hips_y0=%.2f len=%.2f loop=%d" % [pair[0], cn, hm["dxz"], hm["span"], hm["y0"], a.length, a.loop_mode])


func _frametime(figur_name: String, spawner: Callable, walk_clip: String) -> void:
	var holder := Node3D.new()
	_stage.get_node("Figuren").add_child(holder)
	var cols := 8
	var rows := ceili(float(FRAMETIME_N) / float(cols))
	var forward := Vector3(-sin(deg_to_rad(CAM_YAW_DEG)), 0.0, -cos(deg_to_rad(CAM_YAW_DEG)))
	var spawned: Array = []
	for i in FRAMETIME_N:
		var c := i % cols
		var r := i / cols
		var fig: Dictionary = spawner.call(holder, (float(c) - float(cols - 1) * 0.5) * 0.75)
		if fig.is_empty():
			continue
		fig["holder"].position += forward * (float(r) - float(rows - 1) * 0.5) * 0.75
		var pl = fig.get("player")
		if pl != null and pl.has_animation(walk_clip):
			var anim: Animation = pl.get_animation(walk_clip)
			anim.loop_mode = Animation.LOOP_LINEAR
			pl.play(walk_clip)
			pl.seek(randf() * anim.length, true)
		spawned.append(fig)
	_apply_camera(10.0, Vector3.ZERO)
	var rid := _vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in FRAMETIME_WARMUP_FRAMES:
		await process_frame
	var duration := 1.0 if _dry else FRAMETIME_S
	var samples: Array = []
	var cpu := 0.0
	var gpu := 0.0
	var t_start := Time.get_ticks_usec()
	var t_prev := t_start
	while float(Time.get_ticks_usec() - t_start) / 1000000.0 < duration:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - t_prev) / 1000.0)
		t_prev = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	samples.sort()
	var n := samples.size()
	var mean := 0.0
	for v in samples:
		mean += v
	mean /= maxf(float(n), 1.0)
	var p95: float = samples[mini(int(n * 0.95), n - 1)] if n > 0 else 0.0
	_p("FRAMETIME figur=%s n=%d mean_ms=%.2f p95_ms=%.2f render_cpu_ms=%.2f render_gpu_ms=%.2f frames=%d%s" % [figur_name, spawned.size(), mean, p95, cpu / maxf(float(n), 1.0), gpu / maxf(float(n), 1.0), n, " (KOPFLOS, nicht aussagekraeftig)" if _dry else ""])
	for fig in spawned:
		(fig["holder"] as Node3D).queue_free()
	holder.queue_free()
	await process_frame


# ------------------------------------------------------------------ Ablauf

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_p("START probe=figur_retarget dry=%s out=%s zielhoehe_testfigur_und_mechaniker=%.4f (Kenney: feste Spielskalierung %.2f)" % [str(_dry), _out, _target_h, TOOLS.KENNEY_GAME_SCALE])
	_lib1 = load(TOOLS.UAL1_PATH) as AnimationLibrary
	_lib2 = load(TOOLS.UAL2_PATH) as AnimationLibrary
	if _lib1 == null or _lib2 == null:
		_p("CAPTURE_FAIL Bibliotheken laden nicht")
		_write_report()
		quit(1)
		return
	_kenney_lib = _build_kenney_library()
	_setup_stage()
	var figs: Node3D = _stage.get_node("Figuren")
	var gebaeude: Node3D = _stage.get_node("Gebaeude")
	# Testfigur in der Mitte, Kenney links, Mechaniker rechts (von der Kamera aus gesehen).
	var f_test := _spawn_testfigur(figs, 0.0)
	var f_kenney := _spawn_kenney(figs, -SPACING)
	var f_mech := _spawn_mechanic(figs, SPACING)
	# Tripo-Gebaeude als Massstab: hinter den Figuren, Tuer zur Kamera (Modell +Z), 0,2908 Einheiten je Meter.
	var b_ps := load(TOOLS.BUILDING_PATH) as PackedScene
	if b_ps != null:
		var b: Node3D = b_ps.instantiate()
		b.scale = Vector3.ONE * TOOLS.UNITS_PER_METER
		b.rotation.y = deg_to_rad(CAM_YAW_DEG)
		var back := Vector3(-sin(deg_to_rad(CAM_YAW_DEG)), 0.0, -cos(deg_to_rad(CAM_YAW_DEG)))
		b.position = back * 5.0
		gebaeude.add_child(b)
		var bb := TOOLS.world_bounds(b)
		b.position.y = -bb.position.y
		_p("GEBAEUDE %s hoehe_m=%.2f breite_m=%.2f" % [TOOLS.BUILDING_PATH.get_file(), bb.size.y / TOOLS.UNITS_PER_METER, maxf(bb.size.x, bb.size.z) / TOOLS.UNITS_PER_METER])
	else:
		_p("GEBAEUDE_FEHLT")
	_apply_camera(5.5, Vector3(0.0, 0.2, 0.0))
	await process_frame

	_report_figure("testfigur", f_test)
	_report_figure("kenney", f_kenney)
	_report_figure("mechaniker", f_mech)
	var mech_pl = f_mech.get("player")
	if mech_pl != null:
		_p("CLIPS mechaniker n=%d: %s" % [mech_pl.get_animation_list().size(), ", ".join(mech_pl.get_animation_list())])
	_report_clips()

	var sizes: Array = []
	for token in OS.get_environment("SB_CAPTURE_SIZES").split(",", false):
		if String(token).strip_edges().is_valid_float():
			sizes.append(float(String(token).strip_edges()))
	if sizes.is_empty():
		sizes = [5.5, 34.0]

	var board_shots: Array = []
	for i in POSEN.size():
		var pose: Dictionary = POSEN[i]
		var used_t := _set_pose(f_test, pose["ual"], pose["t"])
		var used_k := _set_pose(f_kenney, pose["kenney"], pose["t"])
		var used_m := _set_pose(f_mech, pose["mech"], pose["t"])
		_p("POSE %s testfigur=%s kenney=%s mechaniker=%s t=%.2f" % [pose["id"], used_t, used_k, used_m, pose["t"]])
		for s in sizes:
			_apply_camera(s, Vector3(0.0, 0.2, 0.0))
			var file := "%02d_%s_%s.png" % [i + 1, pose["id"], ("%.1f" % s).replace(".", "_")]
			var img: Image = await _grab(file)
			if img != null and absf(s - sizes[0]) < 0.001:
				board_shots.append({"label": pose["label"], "image": img})
	if board_shots.size() == POSEN.size():
		await _build_board(board_shots)
	else:
		_p("TAFEL_UEBERSPRUNGEN bilder=%d von %d" % [board_shots.size(), POSEN.size()])

	# Bildzeit: 40 Figuren mit Gehen-Clip, 10 s, Testfigur gegen Kenney.
	await _frametime("testfigur", Callable(self, "_spawn_testfigur"), "ual1/Walk")
	await _frametime("kenney", Callable(self, "_spawn_kenney"), "walk")

	_p("CAPTURE_DONE")
	_write_report()
	quit(0)
