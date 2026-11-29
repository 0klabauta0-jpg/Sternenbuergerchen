extends SceneTree
## Pruefer Paket F1 (28.11.2026): Testfigur-Kette Tripo-Figur -> Skelett -> UAL-Animationen -> Godot. Kopflos.
## Start: godot_console.exe --headless --path . -s scripts/tests/figur_retarget_verifier.gd
## Letzte Zeile: FIGUR_RETARGET_VERIFIER_PASS checks=N fail=0 (oder ..._FAIL).

const TOOLS := preload("res://scripts/tests/figur_retarget_tools.gd")

var _checks := 0
var _fails := 0


func _init() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("FIGUR_RETARGET_VERIFIER_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	_checks += 1
	if ok:
		print("ok   %s" % text)
	else:
		_fails += 1
		print("FAIL %s" % text)


func _run() -> void:
	# 1. Drei Dateien laden
	var soldat_ps := load(TOOLS.SOLDAT_PATH) as PackedScene
	var lib1 := load(TOOLS.UAL1_PATH) as AnimationLibrary
	var lib2 := load(TOOLS.UAL2_PATH) as AnimationLibrary
	_check(soldat_ps != null, "Soldat laedt als PackedScene")
	_check(lib1 != null, "UAL1 laedt als AnimationLibrary")
	_check(lib2 != null, "UAL2 laedt als AnimationLibrary")
	if soldat_ps == null or lib1 == null or lib2 == null:
		_finish()
		return

	var soldat: Node3D = soldat_ps.instantiate()
	var halter := Node3D.new()
	root.add_child(halter)
	halter.add_child(soldat)
	await process_frame
	var sk: Skeleton3D = TOOLS.first_skeleton(soldat)
	_check(sk != null, "Soldat hat ein Skeleton3D")
	if sk == null:
		_finish()
		return
	_check(String(sk.name) == "GeneralSkeleton", "Skelett heisst GeneralSkeleton (Name %s)" % sk.name)
	_check(sk.unique_name_in_owner, "Skelett ist eindeutiger Knoten (%GeneralSkeleton)")

	# 2. Profilknochen
	for b in TOOLS.PROFILE_CORE_BONES:
		_check(sk.find_bone(b) >= 0, "Soldat hat Profilknochen %s" % b)
	var profile := SkeletonProfileHumanoid.new()
	var mapped := 0
	for i in profile.bone_size:
		if sk.find_bone(profile.get_bone_name(i)) >= 0:
			mapped += 1
	_check(mapped >= 50, "Soldat: %d von %d Profilknochen vorhanden (>= 50)" % [mapped, profile.bone_size])

	# 3. Bibliotheken: Clips mit Spuren auf Profilknochen
	for entry in [["UAL1", lib1], ["UAL2", lib2]]:
		var lib: AnimationLibrary = entry[1]
		var clips := lib.get_animation_list()
		_check(clips.size() >= 100, "%s hat %d Clips (>= 100)" % [entry[0], clips.size()])
		var with_core := 0
		var orphan_tracks := 0
		var root_tracks := 0
		var total_tracks := 0
		for cn in clips:
			var a: Animation = lib.get_animation(cn)
			var has_core := false
			for t in a.get_track_count():
				total_tracks += 1
				var path := String(a.track_get_path(t))
				var bone := path.get_slice(":", 1) if path.contains(":") else ""
				if bone == "Root":
					root_tracks += 1
				elif bone == "" or sk.find_bone(bone) < 0:
					orphan_tracks += 1
				if TOOLS.PROFILE_CORE_BONES.has(bone):
					has_core = true
			if has_core:
				with_core += 1
		_check(with_core == clips.size(), "%s: %d von %d Clips haben Spuren auf Hips/Spine/Head/Haende/Fuesse" % [entry[0], with_core, clips.size()])
		_check(orphan_tracks == 0, "%s: %d von %d Spuren zeigen auf Knochen, die der Soldat nicht hat (ohne Root: %d)" % [entry[0], orphan_tracks, total_tracks, root_tracks])
		_check(String(lib.get_animation(clips[0]).track_get_path(0)).begins_with("%GeneralSkeleton:"), "%s: Spurpfade beginnen mit %%GeneralSkeleton:" % entry[0])

	# Zuordnungstabelle: jeder Spiel-Clip mit Gegenstueck zeigt auf einen echten Clip
	var missing_map := 0
	for game_clip in TOOLS.CLIP_MAP:
		var target: String = TOOLS.CLIP_MAP[game_clip]
		if target == "":
			continue
		var lib_ok: AnimationLibrary = lib1 if target.begins_with("ual1/") else lib2
		if not lib_ok.has_animation(target.get_slice("/", 1)):
			missing_map += 1
			print("  Clip fehlt: %s -> %s" % [game_clip, target])
	_check(missing_map == 0, "Zuordnung Spiel-Clip -> Bibliothek: %d fehlende Ziele" % missing_map)
	_check(TOOLS.CLIP_MAP.size() == 17, "Zuordnungstabelle hat 17 Spiel-Clips (%d)" % TOOLS.CLIP_MAP.size())

	# 4. Hoehe: Ruhemass, Skalierung auf 1,8 m, Nachmessung
	var b0 := TOOLS.world_bounds(soldat)
	var h_model := b0.size.y
	_check(h_model > 0.5 and h_model < 3.0, "Soldat Rohhoehe plausibel: %.3f (Modelleinheiten)" % h_model)
	_check(absf(b0.position.y) < 0.05 * h_model, "Fuesse stehen auf y=0 (Unterkante %.3f)" % b0.position.y)
	var s := TOOLS.TARGET_HEIGHT_UNITS / h_model
	halter.scale = Vector3.ONE * s
	await process_frame
	var b1 := TOOLS.world_bounds(soldat)
	var h_units := b1.size.y
	var h_m := h_units / TOOLS.UNITS_PER_METER
	print("HOEHE soldat units=%.4f m=%.3f scale=%.4f raw=%.4f" % [h_units, h_m, s, h_model])
	_check(h_m >= 1.7 and h_m <= 1.9, "Soldat nach Skalierung %.2f m (Bereich 1,7 bis 1,9)" % h_m)
	_check(absf(b0.size.x - 1.0 * h_model) < 0.3 * h_model, "T-Pose-Spannweite ~ Koerperhoehe (Rest-Fixer hat die Achsen geordnet)")

	# 5. Hand- und Kopfknochen nach den Namen, die das Spiel sucht
	var head_name: String = TOOLS.find_bone_by_names(sk, TOOLS.HEAD_BONE_NAMES)
	var hand_name: String = TOOLS.find_bone_by_names(sk, TOOLS.RIGHT_HAND_BONE_NAMES)
	_check(head_name != "", "Kopfknochen nach Spielnamen gefunden: %s" % head_name)
	_check(hand_name != "", "Handknochen nach Spielnamen gefunden: %s" % hand_name)
	var fwd := TOOLS.forward_xz(soldat)
	print("VORNE soldat forward_xz=(%.2f, %.2f)" % [fwd.x, fwd.z])
	_check(absf(fwd.z) > 0.8, "Soldat schaut entlang der Z-Achse (Zehen vor den Fuessen): %.2f" % fwd.z)

	# 6. Pose: Gehen und Hocken aufbringen, Haut darf nicht zerreissen
	var mi: MeshInstance3D = null
	for m in soldat.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).skin != null:
			mi = m
			break
	_check(mi != null, "Soldat hat ein gehautetes Netz")
	var pl := TOOLS.make_library_player(lib1, lib2)
	soldat.add_child(pl)
	pl.root_node = pl.get_path_to(soldat)
	await process_frame
	sk.reset_bone_poses()
	var rest_v := TOOLS.skin_vertices(mi, sk)
	for clip in ["ual1/Walk", "ual1/Crouch_Idle", "ual1/Pistol_Shoot", "ual2/Walk_Fwd"]:
		pl.play(clip)
		await process_frame
		var clip_len := pl.get_animation(clip).length
		pl.seek(clip_len * 0.5, true)
		await process_frame
		var st := TOOLS.stretch_stats(mi, rest_v, TOOLS.skin_vertices(mi, sk))
		print("STRETCH %s p50=%.2f p99=%.2f max=%.2f" % [clip, st["p50"], st["p99"], st["max"]])
		_check(st["p99"] < 2.0 and st["max"] < 8.0, "Haut zerreisst nicht bei %s (p99 %.2f, max %.2f)" % [clip, st["p99"], st["max"]])
		var pose_b := TOOLS.world_bounds(soldat)
		_check(pose_b.size.is_finite() and pose_b.size.y > 0.1, "Pose %s: Grenzen endlich" % clip)
	pl.play("ual1/Crouch_Idle")
	await process_frame
	pl.seek(0.5, true)
	await process_frame
	var crouch_h := TOOLS.world_bounds(soldat).size.y
	_check(crouch_h < 0.75 * h_units, "Hocken ist niedriger als Stehen (%.3f gegen %.3f)" % [crouch_h, h_units])

	# 7. Auf der Stelle: Gehen/Rennen ohne Hueftwanderung
	for clip in ["Walk", "Jog_Fwd", "Sprint", "Idle"]:
		var hm := TOOLS.hips_motion(lib1.get_animation(clip))
		_check(hm["found"] and hm["dxz"] < 0.15, "UAL1 %s laeuft auf der Stelle (dxz %.3f, Hueft-Hoehe %.2f)" % [clip, hm["dxz"], hm["y0"]])

	_finish()


func _finish() -> void:
	var verdict := "PASS" if _fails == 0 else "FAIL"
	print("FIGUR_RETARGET_VERIFIER_%s checks=%d fail=%d" % [verdict, _checks, _fails])
	quit(0 if _fails == 0 else 1)
