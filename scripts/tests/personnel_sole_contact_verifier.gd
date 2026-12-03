extends SceneTree
## Verify real skinned soles while standing, walking and walking with the weapon aimed.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")
const SKIN = preload("res://scripts/tests/homepod_massprobe/massprobe_figur.gd")
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")


func _initialize() -> void:
	call_deferred("_probe")


func _probe() -> void:
	var view := VIEW.new()
	var failed := 0
	for armor: String in ["suit", "light", "medium", "heavy"]:
		var actor := UNIT.new()
		actor.unit_id = armor
		actor.team_id = "team_alpha"
		actor.armor_id = armor
		actor.weapon_1_id = "rifle"
		var proxy := view.call("_create_unit_proxy", actor) as Node3D
		root.add_child(proxy)
		proxy.position.y = VIEW.UNIT_SURFACE_LIFT
		var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
		for clip: String in ["idle", "walk", "walkShoot"]:
			player.play(clip, 0.0)
			player.advance(0.0)
			var largest_gap := 0.0
			for i in 19:
				player.seek(player.current_animation_length * float(i) / 19.0, true)
				var sole_height := (SKIN.posed_bounds(proxy).position.y + proxy.position.y) / SCALE.UNITS_PER_METER
				largest_gap = maxf(largest_gap, absf(sole_height))
			if largest_gap > 0.02:
				failed += 1
			print("SOLE ", armor, " ", clip, " max_abs_m=", largest_gap)
		proxy.free()
		actor.free()
	view.free()
	print("PERSONNEL_SOLE_CONTACT failed=", failed)
	quit(0 if failed == 0 else 1)
