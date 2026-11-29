extends SceneTree
## Aufnahmeprobe Figur-Vorschau (Trupp & Ausruestung, Fach Lager & Ausruestung): rendert PersonnelBodyPreview
## fuer vier Ruestungen x (Pistole, Gewehr, ohne Waffe) und legt PNG + tafel.png ab. Nur Darstellung.
## Start mit Fenster, Wegwerf-APPDATA:
##   godot.exe --path . --windowed --resolution 1280x720 -s scripts/tests/personnel_body_preview_pose_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner (Vorgabe C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/figur_nachher).
const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const DEFAULT_OUT := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/figur_nachher"
const ARMORS := ["suit", "light", "medium", "heavy"]
const WEAPONS := [["pistol", "none"], ["rifle", "none"], ["none", "none"]]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("SB_UI_OUT")
	if out.is_empty():
		out = DEFAULT_OUT
	DirAccess.make_dir_recursive_absolute(out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var images: Array[Image] = []
	var bad := 0
	var sweep := OS.get_environment("SB_POSE_T")
	if not sweep.is_empty():
		# Zeitpunkt-Reihe im Idle-Clip (z. B. "0,0.2,0.4,0.6,0.8"), Ruestung medium, Pistole.
		var parts := sweep.split(",")
		var strip := Image.create(320 * parts.size(), 480, false, Image.FORMAT_RGBA8)
		strip.fill(Color(0.12, 0.2, 0.25, 1.0))
		for i in parts.size():
			var actor: Node2D = TEST_UNIT.new()
			actor.unit_id = "pose_sweep"
			actor.team_id = "team_alpha"
			actor.armor_id = "medium"
			actor.weapon_1_id = "pistol"
			actor.weapon_2_id = "none"
			var preview: Control = PREVIEW.new()
			preview.size = Vector2(320, 480)
			preview.set("idle_pose_t", float(parts[i]))
			holder.add_child(preview)
			preview.update_actor(actor, {"armor": "medium", "weapon_1": "pistol", "weapon_2": "none"}, {})
			for k in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = (preview.get("_view") as SubViewport).get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			strip.blend_rect(img, Rect2i(0, 0, 320, 480), Vector2i(i * 320, 0))
			preview.queue_free()
			actor.free()
		strip.save_png(out + "/sweep.png")
		print("POSE_SWEEP done ", sweep)
		quit(0)
		return
	for weapon_set: Array in WEAPONS:
		for armor: String in ARMORS:
			var actor: Node2D = TEST_UNIT.new()
			actor.unit_id = "pose_probe_%s_%s" % [armor, weapon_set[0]]
			actor.display_name = "Probe"
			actor.team_id = "team_alpha"
			actor.armor_id = armor
			actor.weapon_1_id = weapon_set[0]
			actor.weapon_2_id = weapon_set[1]
			var preview: Control = PREVIEW.new()
			preview.size = Vector2(320, 480)
			holder.add_child(preview)
			preview.update_actor(actor, {"armor": armor, "weapon_1": weapon_set[0], "weapon_2": weapon_set[1]}, {})
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var view: SubViewport = preview.get("_view")
			var image: Image = view.get_texture().get_image()
			var file := "%s/figur_%s_%s.png" % [out, armor, weapon_set[0]]
			image.save_png(file)
			images.append(image)
			var model: Node3D = preview.get("_model")
			var disc := model != null and model.find_children("*", "MeshInstance3D", true, false).any(func(n: Node) -> bool: return n is MeshInstance3D and n.mesh is CylinderMesh and n.visible)
			var ap: AnimationPlayer = model.find_child("UnitVisualAnimationPlayer", true, false) as AnimationPlayer if model != null else null
			print("POSE armor=%s weapon=%s model=%s team_disc_visible=%s anim=%s meta=%s pos=%.2f/%.2f file=%s" % [armor, weapon_set[0], str(model != null), str(disc), ap.current_animation if ap != null else "-", str(model.get_meta("unit_visual_animation_name", "?")), ap.current_animation_position if ap != null else -1.0, ap.current_animation_length if ap != null else -1.0, file])
			if model == null:
				bad += 1
			preview.queue_free()
			actor.free()
	var sheet := Image.create(320 * ARMORS.size(), 480 * WEAPONS.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.2, 0.25, 1.0))
	for i in images.size():
		var img := images[i]
		img.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(img, Rect2i(0, 0, 320, 480), Vector2i((i % ARMORS.size()) * 320, (i / ARMORS.size()) * 480))
	sheet.save_png(out + "/tafel.png")
	print("POSE_PROBE done bad=%d out=%s" % [bad, out])
	quit(1 if bad > 0 else 0)
