extends SceneTree
## Pruefer Figuren-Umstellung (28.11.2026): Tripo-Soldaten je Ruestungsstufe als Kampf-Figuren.
## Kopflos, < 180 s. Schlusszeile: PERSONNEL_MODEL_CATALOG_PASS checks=N fail=0 (sonst ..._FAIL).
## Laeuft in beiden Modi (SB_FIGUREN_MODELL=kenney|tripo): die Tripo-Abschnitte setzen override_enabled = 1,
## der Rueckfall-Abschnitt 0; am Ende wieder -1. Die erste Zeile nennt den Modus der Umgebung.
## Abschnitte: A Daten, B Import je Stufe, C Clips, D Proxy je Stufe und Team, E Zielhaltung, G Rueckfall,
## H Vorschau, I Farbmaske je Stufe.

const CAT := preload("res://scripts/terrain/personnel_model_catalog.gd")
const TOOLS := preload("res://scripts/tests/figur_retarget_tools.gd")
const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const FIELD_UNITS_PER_METER := 0.2908 * CAT.FIELD_SCALE_FACTOR
const TARGET_HEIGHT := 0.5235
const FIELD_TARGET_HEIGHT := TARGET_HEIGHT * CAT.FIELD_SCALE_FACTOR
const HEIGHT_TOLERANCE := 0.008
## Hoehe/Breite einer Waffe hoechstens so viel (Meter); blaster-a als 0,85-m-Gewehr hatte 0,48 (S6: "Kiste").
## 0,40 statt 0,35: der Tripo-Schwerblaster ist in echter Laenge 1,05 m mit Tragegriff 0,39 m hoch (Bjoern: echte
## Laengen); die Kiste (0,48) faellt weiter durch.
const MAX_WEAPON_CROSS_M := 0.40
const WEAPON_GEO := preload("res://scripts/tests/waffen_tripo_geometrie.gd")
const GRIP_GEOMETRY := preload("res://scripts/tests/personnel_weapon_grip_geometry.gd")
const WEAPON_LOADOUTS := {
	"pistol": "compact_blaster",
	"rifle": "standard_rifle",
	"medictool": "medictool_blaster",
	"rail_gun": "heavy_blaster",
	"sniper": "sniper_rifle",
	"rocket_launcher": "rocket_launcher",
}
const WEAPON_POSTURES := [
	["idle", false, "lowered", "idle"],
	["walk", true, "ready", "tactical"],
	["standShoot", false, "aimed", "idle"],
	["crouchShoot", false, "aimed", "crouch"],
]
const CORE_BONES: PackedStringArray = ["Hips", "Spine", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
const STRIPE_BONES: PackedStringArray = ["LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm", "UpperChest", "Chest"]

var _checks := 0
var _fails := 0
var _data: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print(("PASS " if ok else "FAIL ") + label)


func _run() -> void:
	var started := Time.get_ticks_msec()
	print("FIGUREN_MODELL env=%s daten_an=%s" % [CAT.environment_mode() if not CAT.environment_mode().is_empty() else "-", str(bool(CAT.load_config().get("tripo_soldiers_enabled", false)))])
	CAT.reset_cache()
	CAT.override_enabled = 1
	_data = CAT.load_config()
	_section_a()
	for armor_id in CAT.ARMOR_IDS:
		_section_b(armor_id)
	_section_c()
	for armor_id in CAT.ARMOR_IDS:
		_section_i(armor_id)
	await _run_view_sections()
	CAT.override_enabled = -1
	CAT.reset_cache()
	var seconds := float(Time.get_ticks_msec() - started) / 1000.0
	print("DAUER_S %.1f" % seconds)
	if _fails == 0:
		print("PERSONNEL_MODEL_CATALOG_PASS checks=%d fail=0" % _checks)
		quit(0)
	else:
		print("PERSONNEL_MODEL_CATALOG_FAIL checks=%d fail=%d" % [_checks, _fails])
		quit(1)


func _run_view_sections() -> void:
	var view: Node = VIEW.new()
	for armor_id in CAT.ARMOR_IDS:
		for friendly in [true, false]:
			_section_d(view, armor_id, friendly)
	for armor_id in CAT.ARMOR_IDS:
		_section_e(view, armor_id)
	for armor_id in CAT.ARMOR_IDS:
		_section_j(view, armor_id)
	for armor_id in CAT.ARMOR_IDS:
		for weapon_id: String in WEAPON_LOADOUTS:
			_section_k(view, armor_id, weapon_id)
	_section_w()
	for armor_id in CAT.ARMOR_IDS:
		_section_r(view, armor_id)
	await _section_f()
	_section_g(view)
	await _section_h()
	view.free()
	await process_frame


func _make_actor(unit_id: String, armor_id: String, friendly: bool) -> Node2D:
	var actor: Node2D = TEST_UNIT.new()
	actor.unit_id = unit_id
	actor.display_name = unit_id
	actor.team_id = "team_alpha" if friendly else "team_bravo"
	actor.armor_id = armor_id
	actor.weapon_1_id = "rifle"
	actor.weapon_2_id = "rifle"
	return actor


func _count_named(node: Node, prefixes: PackedStringArray) -> int:
	var count := 0
	for child in node.find_children("*", "", true, false):
		for prefix in prefixes:
			if String(child.name).begins_with(prefix):
				count += 1
				break
	return count


func _team_material_of(proxy: Node) -> ShaderMaterial:
	for node in proxy.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).has_meta("team_friendly"):
			return mi.material_override as ShaderMaterial
	return null


# ------------------------------------------------------------------ D Proxy je Stufe und Team

func _section_d(view: Node, armor_id: String, friendly: bool) -> void:
	var tag := "%s/%s" % [armor_id, "freund" if friendly else "feind"]
	var actor := _make_actor("pmc_d_%s_%s" % [armor_id, "f" if friendly else "e"], armor_id, friendly)
	root.add_child(actor)
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	root.add_child(proxy)
	_check(String(proxy.get_meta("unit_model_family", "")) == CAT.FAMILY and String(proxy.get_meta("unit_model_armor_id", "")) == armor_id \
		and bool(proxy.get_meta("uses_animated_character_model", false)), "D %s Tripo-Figur der eigenen Stufe" % tag)
	_check(int(proxy.get_meta("unit_animation_raw_imported_count", 0)) >= 17 and int(proxy.get_meta("unit_animation_combat_case_imported_count", 0)) == 6 \
		and bool(proxy.get_meta("unit_death_clip_available", false)) and bool(proxy.get_meta("unit_animation_player_available", false)) \
		and not bool(proxy.get_meta("unit_animation_error", false)), "D %s 17 Roh-Clips, 6 Kampf-Clips, Tod-Clip (roh=%d kampf=%d)" % [tag, int(proxy.get_meta("unit_animation_raw_imported_count", 0)), int(proxy.get_meta("unit_animation_combat_case_imported_count", 0))])
	_check(_count_named(proxy, ["MissingAsset_", "ArmorVisual_", "HelmetVisual_"]) == 0 and not bool(proxy.get_meta("unit_visual_error", false)), "D %s keine Fehlmarke, keine Kenney-Ruestungsteile, kein Kenney-Helm" % tag)
	var hand: Node = null
	for node in proxy.find_children("RightHandSocket", "", true, false):
		hand = node
	_check(hand is BoneAttachment3D and String((hand as BoneAttachment3D).bone_name) == "RightHand" and bool(proxy.get_meta("unit_blaster_attachment_available", false)), "D %s Waffe am Knochen RightHand" % tag)
	var material := _team_material_of(proxy)
	var color: Color = material.get_shader_parameter("team_color") if material != null else Color.BLACK
	var expected := Color.html(String(Dictionary(_data.get("team_material", {})).get("friendly_color" if friendly else "enemy_color", "")))
	_check(material != null and bool(material.get_meta("team_friendly")) == friendly and color.is_equal_approx(expected) and bool(material.get_shader_parameter("use_mask_texture")), "D %s Team-Material mit Maske und Teamfarbe %s" % [tag, expected.to_html(false)])
	_check(String(proxy.get_meta("worn_armor_id", "")) == armor_id and bool(proxy.get_meta("armor_model_swap", false)), "D %s Ruestung = Modelltausch (worn_armor_id %s)" % [tag, armor_id])
	var weapon: Node3D = view.call("_find_unit_blaster_visual_node", proxy)
	var wanted_m: float = float(weapon.get_meta("unit_weapon_length_m", -1.0)) if weapon != null else -1.0
	var measured_m: float = _weapon_world_length(weapon) / FIELD_UNITS_PER_METER if weapon != null else -1.0
	_check(wanted_m > 0.0 and absf(measured_m - wanted_m) <= wanted_m * 0.15, "D %s Waffe in echter Laenge %.2f m (gemessen %.2f m, +-15 %%)" % [tag, wanted_m, measured_m])
	var cross_m: float = _weapon_cross_section(weapon) / FIELD_UNITS_PER_METER if weapon != null else 99.0
	_check(cross_m <= MAX_WEAPON_CROSS_M, "D %s Waffe schlank, keine Kiste: Querschnitt %.2f m <= %.2f m (%s)" % [tag, cross_m, MAX_WEAPON_CROSS_M, String(weapon.name) if weapon != null else "-"])
	_tripo_weapon_checks("D " + tag, view, proxy, weapon)
	proxy.free()
	actor.free()


## Tripo-Waffe: eigenes Modell mit eigenem Material (keine Kenney-Farbtafel, kein Team-Shader) und Griffpunkt in der
## Hand (Abstand Griffpunkt - Handflaechenmitte, ueber die Knochenpose gerechnet). Rueckenwaffe: nur Modell/Material.
func _tripo_weapon_checks(tag: String, view: Node, proxy: Node3D, weapon: Node3D) -> void:
	var own_material := weapon != null
	if weapon != null:
		for node in weapon.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.material_override != null or mi.get_active_material(0) == null or (mi.get_active_material(0) as BaseMaterial3D) == null \
					or (mi.get_active_material(0) as BaseMaterial3D).albedo_texture == null:
				own_material = false
	_check(weapon != null and String(weapon.name).begins_with("BlasterVisual_waffe_") and own_material, "%s Tripo-Waffe mit eigenem PBR-Material (%s)" % [tag, String(weapon.name) if weapon != null else "-"])
	if weapon == null or String(weapon.get_meta("attachment_socket", "")) != "RightHandSocket":
		return
	var sk: Skeleton3D = proxy.find_children("*", "Skeleton3D", true, false)[0]
	if String(weapon.name) in ["BlasterVisual_waffe_gewehr_01", "BlasterVisual_waffe_kompakt_01"]:
		var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
		player.advance(0.0)
		sk.force_update_all_bone_transforms()
		var skin: MeshInstance3D = proxy.find_children("*", "MeshInstance3D", true, false).filter(
			func(part: MeshInstance3D) -> bool: return part.skin != null).front()
		var mesh := view.call("_find_unit_weapon_primary_mesh", weapon) as MeshInstance3D
		var distances := GRIP_GEOMETRY.distances_mm(sk, skin, weapon, mesh)
		var contacts := distances.values().filter(func(gap: float) -> bool: return gap < 10.0)
		_check(contacts.size() >= 2, "%s mindestens zwei sichtbare Grifffinger in Reichweite des Griffstücks (%s mm)" % [tag, distances])
		return
	sk.force_update_all_bone_transforms()
	var socket := weapon.get_parent() as BoneAttachment3D
	var weapon_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name)) * weapon.transform
	var low := Vector3(INF, INF, INF)
	var high := -low
	for node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var rel := Transform3D.IDENTITY
		var walk: Node = mi
		while walk != null and walk != weapon:
			rel = (walk as Node3D).transform * rel
			walk = walk.get_parent()
		for corner in 8:
			var p := rel * mi.get_aabb().get_endpoint(corner)
			low = low.min(p)
			high = high.max(p)
	var fraction := Vector3(0.5, 0.3, 0.7)
	var grip_meta: Variant = weapon.get_meta("unit_weapon_grip_fraction", null)
	if grip_meta is Vector3:
		fraction = grip_meta
	var grip_world: Vector3 = weapon_global * (low + (high - low) * fraction)
	var palm := ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightMiddleProximal"))).origin) * 0.5
	var gap_m := grip_world.distance_to(palm) / FIELD_UNITS_PER_METER
	_check(gap_m < 0.05, "%s Griffpunkt in der Hand (Abstand zur Handflaeche %.3f m < 0,05)" % [tag, gap_m])


## Laengste Achse der Waffe in Welteinheiten (Netz-Grenzen im Waffenraum mal Weltskalierung).
func _weapon_world_length(weapon: Node3D) -> float:
	var size := _weapon_world_size(weapon)
	return maxf(size.x, maxf(size.y, size.z))


## Zweitgroesste Achse (Hoehe oder Breite) in Welteinheiten.
func _weapon_cross_section(weapon: Node3D) -> float:
	var size := _weapon_world_size(weapon)
	var axes: Array = [size.x, size.y, size.z]
	axes.sort()
	return float(axes[1])


func _weapon_world_size(weapon: Node3D) -> Vector3:
	var low := Vector3(INF, INF, INF)
	var high := -low
	for node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var rel := weapon.global_transform.affine_inverse() * mi.global_transform
		var box := mi.get_aabb()
		for corner in 8:
			var p := rel * box.get_endpoint(corner)
			low = low.min(p)
			high = high.max(p)
	return (high - low) * weapon.global_basis.get_scale().x


# ------------------------------------------------------------------ K weitere Ausruestungen

## Alle Tripo-Modelle in Trage-, Bereitschafts- und Anschlagposen.
func _section_k(view: Node, armor_id: String, weapon_id: String) -> void:
	# Kompakt- und Schwerblaster laufen über ihre belegten Ausrüstungszuweisungen.
	var unit_id: String = {"pistol": "enemy_foxtrot", "rail_gun": "enemy_echo"}.get(weapon_id, "pmc_k_%s_%s" % [armor_id, weapon_id])
	var actor := _make_actor(unit_id, armor_id, weapon_id not in ["pistol", "rail_gun"])
	actor.weapon_1_id = weapon_id
	actor.weapon_2_id = weapon_id
	root.add_child(actor)
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	root.add_child(proxy)
	var weapon: Node3D = view.call("_find_unit_blaster_visual_node", proxy)
	var tag := "K %s/%s" % [armor_id, weapon_id]
	var model: Dictionary = _data.loadout_models[WEAPON_LOADOUTS[weapon_id]]
	var expected_name := "BlasterVisual_" + String(model.blaster_path).get_file().get_basename()
	_check(String(proxy.get_meta("unit_model_armor_id", "")) == armor_id and weapon != null
		and String(weapon.name) == expected_name, "%s exakte importierte Rüstung und Ausrüstung" % tag)
	var wanted_m: float = float(weapon.get_meta("unit_weapon_length_m", -1.0)) if weapon != null else -1.0
	var measured_m: float = _weapon_world_length(weapon) / FIELD_UNITS_PER_METER if weapon != null else -1.0
	var cross_m: float = _weapon_cross_section(weapon) / FIELD_UNITS_PER_METER if weapon != null else 99.0
	_check(wanted_m > 0.0 and absf(measured_m - wanted_m) <= wanted_m * 0.15, "%s Länge %.2f m (gemessen %.2f m)" % [tag, wanted_m, measured_m])
	_check(cross_m <= MAX_WEAPON_CROSS_M, "%s Querschnitt %.2f m <= %.2f m" % [tag, cross_m, MAX_WEAPON_CROSS_M])
	_tripo_weapon_checks(tag, view, proxy, weapon)
	if weapon != null:
		_check_weapon_postures(view, proxy, weapon, model.muzzle_mesh_local_position, weapon_id == "rocket_launcher", tag)
	proxy.free()
	actor.free()


func _check_weapon_postures(view: Node, proxy: Node3D, weapon: Node3D, coordinates: Array, on_back: bool, tag: String) -> void:
	var sk := view.call("_find_first_skeleton", proxy) as Skeleton3D
	var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
	var mesh := view.call("_find_unit_weapon_primary_mesh", weapon) as MeshInstance3D
	var socket := weapon.get_parent() as BoneAttachment3D
	var muzzle := weapon.get_meta("unit_muzzle_socket", null) as Marker3D
	var expected_socket := "BackSocket" if on_back else "RightHandSocket"
	var expected_bone := "UpperChest" if on_back else "RightHand"
	var mesh_point := Vector3(float(coordinates[0]), float(coordinates[1]), float(coordinates[2]))
	for pose: Array in WEAPON_POSTURES:
		var phase := "%s %s/%s" % [tag, str(pose[0]), str(pose[2])]
		for frame in 30:
			view.call("_update_unit_visual_animation", proxy, pose[1], pose[2] == "aimed", 0.016, pose[2], pose[3])
			if frame == 0:
				view.call("_update_unit_weapon_aim_pose", proxy, {}, pose[2])
		_check(player != null and player.current_animation == pose[0], "%s importierter Posenclip" % phase)
		_check(socket != null and socket.name == expected_socket and socket.bone_name == expected_bone
			and weapon.get_parent() == socket, "%s fester %s" % [phase, expected_socket])
		_check(mesh != null and muzzle != null and muzzle.get_parent() == mesh
			and muzzle.global_position.distance_to(mesh.to_global(mesh_point)) < .0001, "%s Mündung folgt dem echten Meshpunkt" % phase)
		if not on_back and pose[2] == "aimed":
			var dot := _muzzle_dot(view, proxy, sk)
			_check(dot > 0.5, "%s Mündung vor der Figur (dot %.2f)" % [phase, dot])


# ------------------------------------------------------------------ R Gewehr-Weiche (Tripo-Bewegungen)

## Weiche mit rifle_override = 1 pruefen (Gewehr bekommt den Gewehr-Clip, Kompakt bleibt Pistole), dann die
## Haltung messen: Stuetzhand (links) vor der Schusshand und nahe der Waffenachse. Einschalten in den Daten
## (rifle_clips_enabled) ist nur erlaubt, wenn die Haltung stimmt.
func _section_r(view: Node, armor_id: String) -> void:
	CAT.rifle_override = 1
	var rifle := _make_actor("pmc_r_gewehr", armor_id, true)
	var compact := _make_actor("pmc_r_kompakt", armor_id, false)
	var rifle_proxy: Node3D = view.call("_create_unit_proxy", rifle)
	var compact_proxy: Node3D = view.call("_create_unit_proxy", compact)
	root.add_child(rifle_proxy)
	root.add_child(compact_proxy)
	var rifle_player: AnimationPlayer = view.call("_find_unit_visual_animation_player", rifle_proxy)
	var compact_player: AnimationPlayer = view.call("_find_unit_visual_animation_player", compact_proxy)
	var rifle_source := String(rifle_player.get_meta("source_animation_shoot", "")) if rifle_player != null else ""
	var compact_source := String(compact_player.get_meta("source_animation_shoot", "")) if compact_player != null else ""
	var wanted_source := String(Dictionary(_data.get("rifle_clips", {})).get("shoot", ""))
	_check(rifle_source == wanted_source and not wanted_source.is_empty() and compact_source == "ual1/Pistol_Shoot", "R Weiche: Gewehr schiesst mit dem Gewehr-Clip (%s), Kompakt bleibt Pistole (%s)" % [rifle_source, compact_source])
	rifle_proxy.set_meta("unit_id", "pmc_r_gewehr")
	var sk: Skeleton3D = rifle_proxy.find_children("*", "Skeleton3D", true, false)[0]
	for i in 30:
		view.call("_update_unit_visual_animation", rifle_proxy, false, true, 0.016, "aimed", "idle")
		view.call("_update_unit_weapon_aim_pose", rifle_proxy, {}, "aimed")
	var dot := _muzzle_dot(view, rifle_proxy, sk)
	var weapon: Node3D = view.call("_find_unit_blaster_visual_node", rifle_proxy)
	var support := _support_hand_metrics(sk, weapon)
	var enabled := bool(_data.get("rifle_clips_enabled", false))
	print("GEWEHR_BEFUND armor=%s muendung_dot=%.2f stuetzhand_vor_schusshand_m=%.3f stuetzhand_zur_laufachse_m=%.3f daten_an=%s" % [armor_id, dot, float(support.ahead_m), float(support.axis_m), str(enabled)])
	_check(dot > 0.5 or not enabled, "R Gewehr-Clip: Muendung vorn (dot %.2f) oder Weiche aus" % dot)
	var hold_ok := float(support.ahead_m) > 0.10 and float(support.axis_m) < 0.08
	_check(hold_ok or not enabled, "R Gewehr-Clips nur an, wenn die Stuetzhand am Handschutz liegt (vor %.2f m, zur Achse %.2f m; Daten an=%s)" % [float(support.ahead_m), float(support.axis_m), str(enabled)])
	# Kolben an der rechten Schulter (hinteres Waffenende, +Z) und Fuesse am Boden (Hueft-Positionsspur ohne Normierung).
	var butt_m := _butt_to_shoulder_m(sk, weapon)
	var foot_m := _lowest_foot_m(sk)
	print("GEWEHR_HALTUNG armor=%s kolben_zur_schulter_m=%.3f fuss_gegen_ruhe_m=%.3f" % [armor_id, butt_m, foot_m])
	_check(butt_m < 0.15 or not enabled, "R Kolben an der rechten Schulter (%.3f m < 0,15) oder Weiche aus" % butt_m)
	# Keep the original medium-rig bone-height sanity check. The separate
	# sole verifier measures actual skinned floor contact for all four rigs.
	if armor_id == "medium":
		_check(absf(foot_m) < 0.05 or not enabled, "R Fuesse am Boden (tiefster Fuss %.3f m gegen Ruhe, Betrag < 0,05) oder Weiche aus" % foot_m)
	rifle_proxy.free()
	compact_proxy.free()
	rifle.free()
	compact.free()
	CAT.rifle_override = -1


func _butt_to_shoulder_m(sk: Skeleton3D, weapon: Node3D) -> float:
	if weapon == null:
		return 9.0
	sk.force_update_all_bone_transforms()
	var socket := weapon.get_parent() as BoneAttachment3D
	var weapon_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name)) * weapon.transform
	var low := Vector3(INF, INF, INF)
	var high := -low
	for node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var rel := weapon.global_transform.affine_inverse() * mi.global_transform
		for corner in 8:
			var p := rel * mi.get_aabb().get_endpoint(corner)
			low = low.min(p)
			high = high.max(p)
	var butt: Vector3 = weapon_global * Vector3((low.x + high.x) * 0.5, (low.y + high.y) * 0.5, high.z)
	var shoulder := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightUpperArm"))).origin
	return butt.distance_to(shoulder) / FIELD_UNITS_PER_METER


## Tiefster Fuss (Knochen) gegen seine Ruhehoehe, in Metern (Skelettraum mal Weltskala).
func _lowest_foot_m(sk: Skeleton3D) -> float:
	sk.force_update_all_bone_transforms()
	var now := INF
	var rest := INF
	for side in ["Left", "Right"]:
		var i := sk.find_bone(side + "Foot")
		now = minf(now, sk.get_bone_global_pose(i).origin.y)
		rest = minf(rest, sk.get_bone_global_rest(i).origin.y)
	return (now - rest) * sk.global_basis.get_scale().y / FIELD_UNITS_PER_METER


## Stuetzhand: wie weit liegt die linke Hand entlang der Waffe vor der rechten, und wie weit neben der Laufachse
## (Meter, ueber die Knochenpose; Waffenachse = -Z der Waffe durch den Griff an der rechten Hand).
func _support_hand_metrics(sk: Skeleton3D, weapon: Node3D) -> Dictionary:
	if weapon == null:
		return {"ahead_m": -9.0, "axis_m": 9.0}
	sk.force_update_all_bone_transforms()
	var socket := weapon.get_parent() as BoneAttachment3D
	var weapon_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name)) * weapon.transform
	var axis := (-weapon_global.basis.z).normalized()
	var right := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin
	var left := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftHand"))).origin
	var d := left - right
	var ahead := d.dot(axis)
	var off_axis := (d - axis * ahead).length()
	return {"ahead_m": ahead / FIELD_UNITS_PER_METER, "axis_m": off_axis / FIELD_UNITS_PER_METER}


# ------------------------------------------------------------------ W Waffen-Geometrie (Muendungsrichtung)

## Je Tripo-Waffe: Muendung aus der Geometrie bei -Z (schmales Ende bzw. Warnband, Griff gegenueber) und
## muzzle_mesh_local_position der Daten an diesem Ende (Abstand < 0,02 Roh-Einheiten).
func _section_w() -> void:
	var models: Dictionary = Dictionary(_data.get("loadout_models", {}))
	for loadout in models.keys():
		var entry: Dictionary = models[loadout]
		var path := String(entry.get("blaster_path", ""))
		if not path.begins_with("res://art/waffen_tripo_"):
			continue
		var info: Dictionary = WEAPON_GEO.analyse(path)
		var data_muzzle := Vector3.ZERO
		var raw: Array = Array(entry.get("muzzle_mesh_local_position", []))
		if raw.size() == 3:
			data_muzzle = Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
		print("WAFFE_GEO loadout=%s datei=%s muendung_z=%d grund=%s griff_gegenueber=%s geo_muendung=%s daten=%s" % [loadout, path.get_file(), int(info.get("muzzle_sign", 0)), String(info.get("reason", "")), str(info.get("grip_opposite", false)), str(info.get("muzzle_mesh_local", Vector3.INF)), str(data_muzzle)])
		_check(int(info.get("muzzle_sign", 0)) == -1 and bool(info.get("grip_opposite", false)), "W %s Muendung bei -Z (%s), Griff auf der Gegenseite" % [loadout, String(info.get("reason", ""))])
		_check(not info.is_empty() and Vector3(info.muzzle_mesh_local).distance_to(data_muzzle) < 0.02, "W %s Datenmuendung am Laufende (Abstand %.3f)" % [loadout, Vector3(info.get("muzzle_mesh_local", Vector3.INF)).distance_to(data_muzzle)])


# ------------------------------------------------------------------ E Zielhaltung je Stufe

func _section_e(view: Node, armor_id: String) -> void:
	var actor := _make_actor("pmc_e_%s" % armor_id, armor_id, false)
	root.add_child(actor)
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	root.add_child(proxy)
	# Measure the settled pose after the real transition into the aim clip.
	for frame in 15:
		view.call("_update_unit_visual_animation", proxy, false, true, 0.016, "aimed", "idle")
		if frame == 0:
			view.call("_update_unit_weapon_aim_pose", proxy, {}, "aimed")
	var bones := int(proxy.get_meta("unit_weapon_upper_body_pose_bone_count", 0))
	var player: AnimationPlayer = view.call("_find_unit_visual_animation_player", proxy)
	_check(player != null and String(player.current_animation) == "standShoot" and bones >= 8, "E %s Zielhaltung standShoot treibt >= 8 Oberkoerper-Knochen (%d)" % [armor_id, bones])
	# Muendung vor der Figur und auf Schulterhoehe; Kopfanker oben. Ueber die Knochenpose gerechnet
	# (BoneAttachment3D zieht kopflos erst im naechsten Bild nach). Blickrichtung: Proxy-lokal -X (Kenney-Vertrag).
	var sk: Skeleton3D = proxy.find_children("*", "Skeleton3D", true, false)[0]
	sk.force_update_all_bone_transforms()
	var weapon: Node3D = view.call("_find_unit_blaster_visual_node", proxy)
	var muzzle: Node3D = weapon.get_meta("unit_muzzle_socket") if weapon != null and weapon.has_meta("unit_muzzle_socket") else null
	var forward := proxy.global_basis * Vector3(-1.0, 0.0, 0.0)
	var base := proxy.global_position
	var dot := -2.0
	var height_ratio := -1.0
	if muzzle != null:
		var socket := weapon.get_parent() as BoneAttachment3D
		var bone_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name if socket != null else "RightHand"))
		var weapon_global: Transform3D = bone_global * weapon.transform
		var muzzle_world: Vector3 = weapon_global * (weapon.global_transform.affine_inverse() * muzzle.global_position)
		var chest: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("UpperChest"))).origin
		var d := muzzle_world - chest
		dot = Vector3(d.x, 0.0, d.z).normalized().dot(forward)
		height_ratio = (muzzle_world.y - base.y) / FIELD_TARGET_HEIGHT
	var head_ratio := ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin.y - base.y) / FIELD_TARGET_HEIGHT
	print("ANKER_PRUEF armor=%s muzzle_forward_dot=%.3f muzzle_height_ratio=%.3f head_ratio=%.3f" % [armor_id, dot, height_ratio, head_ratio])
	_check(dot > 0.5, "E %s Muendung vor der Figur (dot %.2f > 0,5)" % [armor_id, dot])
	# Pistolen-Anschlag: Waffe auf Schulter- bis Augenhoehe (82-86 % je nach Waffe), daher bis 90 %.
	_check(height_ratio >= 0.55 and height_ratio <= 0.90, "E %s Muendung auf Brust- bis Augenhoehe 55-90 %% (%.0f %%)" % [armor_id, height_ratio * 100.0])
	_check(head_ratio >= 0.80 and head_ratio <= 0.95, "E %s Kopfanker (Knochen Head) bei 80-95 %% der Hoehe (%.0f %%)" % [armor_id, head_ratio * 100.0])
	# Gewehr-Ersatz (S8): Stuetzhand an der Waffe (seitlich wie task_344: Skelettraum-x unter 0,035).
	var left_hand := sk.get_bone_global_pose(sk.find_bone("LeftHand")).origin
	var right_hand := sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	_check(absf(left_hand.x - right_hand.x) < 0.035 and left_hand.distance_to(right_hand) < 0.15, "E %s Stuetzhand an der Waffe (seitlich %.3f, Abstand %.3f)" % [armor_id, absf(left_hand.x - right_hand.x), left_hand.distance_to(right_hand)])
	proxy.free()
	actor.free()


# ------------------------------------------------------------------ J Posen wie im Spiel (Bild fuer Bild)

## Wie das Spiel: _update_unit_visual_animation jedes Bild (0,016 s), keine Spruenge im Clip. Faengt eine
## haengende Ueberblendung (S6-Aufnahme: Tod in T-Pose, Hocken = Stehen) und eine Zielhaltung ohne Anschlag.
func _section_j(view: Node, armor_id: String) -> void:
	var actor := _make_actor("pmc_j_%s" % armor_id, armor_id, false)
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	proxy.set_meta("unit_id", "pmc_j_%s" % armor_id)
	root.add_child(proxy)
	var sk: Skeleton3D = proxy.find_children("*", "Skeleton3D", true, false)[0]
	for i in 30:
		view.call("_update_unit_visual_animation", proxy, false, true, 0.016, "aimed", "idle")
		view.call("_update_unit_weapon_aim_pose", proxy, {}, "aimed")
	var aim_dot := _muzzle_dot(view, proxy, sk)
	_check(aim_dot > 0.5, "J %s Zielen nach 30 Bildern: Muendung vor der Figur (dot %.2f)" % [armor_id, aim_dot])
	for i in 30:
		view.call("_update_unit_visual_animation", proxy, false, true, 0.016, "aimed", "crouch")
		view.call("_update_unit_weapon_aim_pose", proxy, {}, "aimed")
	var crouch_hip := _hip_ratio(sk)
	_check(crouch_hip < 0.75, "J %s Hocken nach 30 Bildern: Huefte unter 75 %% vom Stehen (%.0f %%)" % [armor_id, crouch_hip * 100.0])
	proxy.set_meta("vital_state", "down")
	for i in 150:
		view.call("_update_unit_visual_animation", proxy, false, false, 0.016, "lowered", "idle")
		view.call("_update_unit_weapon_aim_pose", proxy, {}, "lowered")
	var dead_hip := _hip_ratio(sk)
	_check(dead_hip < 0.3, "J %s Tod nach 2,4 s: liegt am Boden, keine T-Pose (Huefte %.0f %%)" % [armor_id, dead_hip * 100.0])
	print("POSE_SPIEL armor=%s zielen_dot=%.2f hocken_huefte=%.2f tod_huefte=%.2f" % [armor_id, aim_dot, crouch_hip, dead_hip])
	proxy.free()
	actor.free()


func _hip_ratio(sk: Skeleton3D) -> float:
	sk.force_update_all_bone_transforms()
	var i := sk.find_bone("Hips")
	return sk.get_bone_global_pose(i).origin.y / maxf(sk.get_bone_global_rest(i).origin.y, 0.0001)


func _muzzle_dot(view: Node, proxy: Node3D, sk: Skeleton3D) -> float:
	sk.force_update_all_bone_transforms()
	var weapon: Node3D = view.call("_find_unit_blaster_visual_node", proxy)
	var muzzle: Node3D = weapon.get_meta("unit_muzzle_socket") if weapon != null and weapon.has_meta("unit_muzzle_socket") else null
	if muzzle == null:
		return -2.0
	var socket := weapon.get_parent() as BoneAttachment3D
	var bone_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name if socket != null else "RightHand"))
	var muzzle_world: Vector3 = (bone_global * weapon.transform) * (weapon.global_transform.affine_inverse() * muzzle.global_position)
	var chest: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("UpperChest"))).origin
	var d := muzzle_world - chest
	return Vector3(d.x, 0.0, d.z).normalized().dot(proxy.global_basis * Vector3(-1.0, 0.0, 0.0))


# ------------------------------------------------------------------ F Ruestungswechsel im Einsatz

func _find_proxy(node: Node, unit_id: String) -> Node3D:
	if node is Node3D and String(node.get_meta("unit_id", "")) == unit_id and node.has_meta("unit_model_scale"):
		return node as Node3D
	for child in node.get_children():
		var found := _find_proxy(child, unit_id)
		if found != null:
			return found
	return null


func _section_f() -> void:
	var map_data = MAP_DATA.call("create_empty", "pmc_f_map", Vector2i(4, 4), Vector2.ZERO, 64.0, 32.0, 2)
	var terrain_view: Node = VIEW.new()
	root.add_child(terrain_view)
	terrain_view.call("configure_from_map", map_data)
	var actor := _make_actor("pmc_f_unit", "suit", true)
	actor.global_position = Vector2(64.0, 64.0)
	root.add_child(actor)
	terrain_view.call("set_unit_nodes", [actor])
	for i in 8:
		await process_frame
	var before := _find_proxy(terrain_view, "pmc_f_unit")
	var before_position := before.position if before != null else Vector3.INF
	var before_rotation := before.rotation_degrees.y if before != null else 0.0
	var before_clip := String(before.get_meta("unit_visual_animation_name", "")) if before != null else ""
	var before_armor := String(before.get_meta("unit_model_armor_id", "")) if before != null else ""
	var before_id := before.get_instance_id() if before != null else 0
	actor.armor_id = "heavy"
	for i in 4:
		await process_frame
	var after := _find_proxy(terrain_view, "pmc_f_unit")
	_check(before_armor == "suit" and after != null and after.get_instance_id() != before_id and String(after.get_meta("unit_model_armor_id", "")) == "heavy", "F Ruestungswechsel suit -> heavy tauscht die ganze Figur")
	_check(after != null and bool(after.get_meta("unit_proxy_carry_applied", false)), "F Neuaufbau uebernimmt den Laufzeitstand der alten Figur")
	_check(after != null and after.position.distance_to(before_position) < 0.01 and absf(wrapf(after.rotation_degrees.y - before_rotation, -180.0, 180.0)) < 1.0, "F Figur bleibt an Ort und Drehung (Abstand %.4f)" % (after.position.distance_to(before_position) if after != null else -1.0))
	_check(after != null and not before_clip.is_empty() and String(after.get_meta("unit_visual_animation_name", "")) == before_clip, "F Clip laeuft weiter (%s)" % before_clip)
	terrain_view.queue_free()
	actor.queue_free()
	await process_frame


# ------------------------------------------------------------------ G Rueckfall

func _section_g(view: Node) -> void:
	var actor := _make_actor("pmc_g", "heavy", true)
	root.add_child(actor)
	CAT.override_enabled = 0
	var entry: Dictionary = view.call("_get_unit_visual_entry", actor)
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	_check(not entry.has("model_family") and String(entry.get("model_path", "")).ends_with("characterMedium.fbx") and not entry.has("animation_clip_map"), "G Schalter aus: Eintrag ist der Kenney-Eintrag")
	_check(not proxy.has_meta("unit_model_family") and String(proxy.get_meta("worn_armor_id", "")) == "heavy" and _count_named(proxy, ["ArmorVisual_"]) > 0, "G Schalter aus: Kenney-Figur mit Kenney-Ruestungsteilen")
	proxy.free()
	CAT.override_enabled = 1
	var foreign := {"model_path": "res://irgendwo/anders.glb", "scale": 0.3}
	_check(CAT.resolve_entry(foreign, "heavy", true) == foreign, "G fremde Modelle (nicht Kenney-Kampffigur) bleiben unveraendert")
	_check(CAT.resolve_model_armor_id("unbekannt") == String(_data.get("fallback_armor_id", "")) and CAT.resolve_model_armor_id("light") == "light", "G unbekannte Stufe nimmt die Ersatzstufe")
	actor.free()


# ------------------------------------------------------------------ H Vorschau (Inventar)

func _section_h() -> void:
	var actor := _make_actor("pmc_h", "heavy", true)
	root.add_child(actor)
	var preview: Node = PREVIEW.new()
	root.add_child(preview)
	preview.call("update_actor", actor, {"armor": "heavy"})
	var first: Node3D = preview.get("_model")
	_check(first != null and String(first.get_meta("unit_model_armor_id", "")) == "heavy" and preview.get_meta("preview_pose", "") == "idle", "H Vorschau zeigt den Tripo-Soldaten der Stufe heavy in Ruhepose")
	actor.armor_id = "light"
	preview.call("update_actor", actor, {"armor": "light"})
	var second: Node3D = preview.get("_model")
	_check(second != null and second != first and String(second.get_meta("unit_model_armor_id", "")) == "light", "H Ruestungswechsel in der Vorschau tauscht die Figur (light)")
	var view := VIEW.new()
	var loadouts: Dictionary = _data.get("loadout_models", {})
	for armor_id: String in CAT.ARMOR_IDS:
		actor.armor_id = armor_id
		for weapon_id: String in WEAPON_LOADOUTS:
			preview.update_actor(actor, {"armor": armor_id, "weapon_1": weapon_id})
			var displayed: Node3D = preview.get("_model")
			var weapon: Node3D = view.call("_find_unit_blaster_visual_node", displayed)
			var entry: Dictionary = loadouts[WEAPON_LOADOUTS[weapon_id]]
			var expected_mesh := "BlasterVisual_" + String(entry.blaster_path).get_file().get_basename()
			var mesh: MeshInstance3D = view.call("_find_unit_weapon_primary_mesh", weapon) if weapon != null else null
			var carried := false
			if mesh != null:
				if weapon_id == "rocket_launcher":
					carried = weapon.get_meta("attachment_socket", "") == "BackSocket"
				else:
					var weapon_bounds := mesh.global_transform * mesh.get_aabb()
					carried = weapon.get_meta("attachment_socket", "") == "RightHandSocket" \
						and weapon_bounds.position.y >= 0.0 and mesh.global_basis.z.normalized().y > 0.5
			_check(carried and String(weapon.name) == expected_mesh, "H %s/%s shows the equipped mesh supported above the floor" % [armor_id, weapon_id])
	view.free()
	preview.queue_free()
	actor.queue_free()
	await process_frame


# ------------------------------------------------------------------ A Daten

func _section_a() -> void:
	_check(int(_data.get("schema_version", 0)) == 1 and _data.has("tripo_soldiers_enabled"), "A Daten lesbar, schema_version 1, Schalter tripo_soldiers_enabled vorhanden")
	var models: Dictionary = Dictionary(_data.get("models", {}))
	var all_models := true
	for armor_id in CAT.ARMOR_IDS:
		var entry: Dictionary = Dictionary(models.get(armor_id, {}))
		all_models = all_models and ResourceLoader.exists(String(entry.get("path", ""))) and float(entry.get("metres_per_unit", 0.0)) > 0.0
	_check(all_models, "A alle vier Stufen haben ein vorhandenes Modell und eine Skalierung")
	_check(CAT.ARMOR_IDS.has(String(_data.get("fallback_armor_id", ""))), "A Ersatzstufe ist eine der vier Stufen")
	CAT.reset_cache()
	_check(CAT.is_enabled() and CAT.last_disable_reason.is_empty(), "A Gueltigkeitspruefung bestanden (Bibliotheken, Pflicht-Clips, Modelle)")


# ------------------------------------------------------------------ B Import je Stufe

func _section_b(armor_id: String) -> void:
	var entry: Dictionary = Dictionary(Dictionary(_data.get("models", {})).get(armor_id, {})).duplicate()
	# Katalog in Metern je Modelleinheit; die Pruefung misst weiter im Altmass (x 0,2908 = 0,5235 bei 1,8 m).
	entry["scale"] = CAT.FIELD_SCALE.legacy_scale(float(entry.get("metres_per_unit", 0.0)))
	var path := String(entry.get("path", ""))
	var scene := load(path) as PackedScene
	_check(scene != null, "B %s laedt als PackedScene" % armor_id)
	if scene == null:
		for i in 5:
			_check(false, "B %s (Folgepruefung ohne Szene)" % armor_id)
		return
	var model: Node3D = scene.instantiate()
	root.add_child(model)
	var skeletons: Array = model.find_children("*", "Skeleton3D", true, false)
	var sk: Skeleton3D = skeletons[0] if skeletons.size() == 1 else null
	_check(sk != null and String(sk.name) == "GeneralSkeleton" and sk.unique_name_in_owner, "B %s genau ein Skelett %%GeneralSkeleton" % armor_id)
	var core_ok := sk != null
	if sk != null:
		for bone in CORE_BONES:
			core_ok = core_ok and sk.find_bone(bone) >= 0
	_check(core_ok, "B %s Kernknochen %s" % [armor_id, ", ".join(CORE_BONES)])
	var profile_count := 0
	if sk != null:
		var profile := SkeletonProfileHumanoid.new()
		for i in profile.bone_size:
			if sk.find_bone(String(profile.get_bone_name(i))) >= 0:
				profile_count += 1
	_check(profile_count >= 52, "B %s mindestens 52 Profilknochen (%d)" % [armor_id, profile_count])
	# Hoehe in der Ruhepose (Haut, CPU-Skinning) mal Skalierung = 1,8 m.
	var bounds := TOOLS.world_bounds(model)
	var height := bounds.size.y * float(entry.get("scale", 0.0))
	print("HOEHE armor=%s roh=%.4f scale=%.4f welt=%.4f m=%.3f" % [armor_id, bounds.size.y, float(entry.get("scale", 0.0)), height, height / 0.2908])
	_check(absf(height - TARGET_HEIGHT) <= HEIGHT_TOLERANCE, "B %s Hoehe x scale = 0,5235 +- 0,008 (%.4f)" % [armor_id, height])
	# Blickrichtung unter Animation (Gehen, aus der Hueftquerachse), nach der Modelldrehung der Daten:
	# muss dorthin zeigen, wohin Kenney (+Z) mit seinen 270 Grad schaut.
	var player := AnimationPlayer.new()
	var lib := load(String(Dictionary(_data.get("animation_libraries", {})).get("ual1", ""))) as AnimationLibrary
	var forward := Vector3.ZERO
	if lib != null and sk != null:
		player.add_animation_library("ual1", lib)
		model.add_child(player)
		player.root_node = player.get_path_to(model)
		player.play("ual1/Walk")
		player.advance(0.0)
		for k in 8:
			player.seek(player.current_animation_length * float(k) / 8.0, true)
			forward += _hip_forward(sk)
		forward = forward.normalized()
	var rotated := Basis(Vector3.UP, deg_to_rad(float(_data.get("rotation_degrees_y", 0.0)))) * forward
	var kenney := Basis(Vector3.UP, deg_to_rad(270.0)) * Vector3(0, 0, 1)
	print("VORNE armor=%s modell_xz=(%.2f, %.2f) nach_drehung=(%.2f, %.2f) kenney=(%.2f, %.2f)" % [armor_id, forward.x, forward.z, rotated.x, rotated.z, kenney.x, kenney.z])
	_check(rotated.dot(kenney) > 0.95, "B %s schaut nach der Modelldrehung wie Kenney (dot %.3f)" % [armor_id, rotated.dot(kenney)])
	# Retarget wirklich richtig (ohne fix_silhouette lief die Figur seitwaerts mit erhobenen Armen):
	# Idle - Haende haengen; Gehen - die Fuesse schwingen entlang der Blickrichtung, nicht quer.
	var hands_ratio := 1.0
	var stride_along := 0.0
	if lib != null and sk != null:
		player.play("ual1/Idle")
		player.seek(0.1, true)
		hands_ratio = maxf(sk.get_bone_global_pose(sk.find_bone("LeftHand")).origin.y, sk.get_bone_global_pose(sk.find_bone("RightHand")).origin.y) / maxf(bounds.size.y, 0.001)
		player.play("ual1/Walk")
		var along := 0.0
		var across := 0.0
		var last := Vector3.ZERO
		for k in 9:
			player.seek(player.current_animation_length * float(k) / 8.0, true)
			var foot := sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin
			if k > 0:
				var d := foot - last
				along += absf(d.dot(forward))
				across += absf(d.dot(forward.cross(Vector3.UP)))
			last = foot
		stride_along = along / maxf(along + across, 0.0001)
	player.play("ual1/Idle")
	player.seek(0.1, true)
	var idle_height := TOOLS.world_bounds(model).size.y * float(entry.get("scale", 0.0))
	print("ARME armor=%s idle_haende_hoehe_anteil=%.2f gehen_schritt_entlang_blick=%.2f idle_hoehe_m=%.3f" % [armor_id, hands_ratio, stride_along, idle_height / 0.2908])
	_check(hands_ratio < 0.65 and stride_along > 0.75, "B %s Bibliotheks-Clips sitzen (Idle Haende unten %.2f, Schritte entlang der Blickrichtung %.2f)" % [armor_id, hands_ratio, stride_along])
	model.free()


## Vorwaerts aus Fuss -> Zehen (beide Seiten), im Skelettraum. (Die Hueftgelenke der Tripo-Soldaten liegen
## vor/hinter statt neben der Huefte; die Querachse der Oberschenkel taugt daher nicht als Richtung.)
func _hip_forward(sk: Skeleton3D) -> Vector3:
	var acc := Vector3.ZERO
	for side in ["Left", "Right"]:
		var d := sk.get_bone_global_pose(sk.find_bone(side + "Toes")).origin - sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin
		acc += Vector3(d.x, 0.0, d.z)
	return acc.normalized() if acc.length() > 0.0001 else Vector3.ZERO


# ------------------------------------------------------------------ C Clips

func _section_c() -> void:
	var clips: Dictionary = Dictionary(_data.get("clips", {}))
	var expected: PackedStringArray = TOOLS.KENNEY_CLIPS
	var all_present := true
	for clip_name in expected:
		all_present = all_present and CAT.load_library_clip(String(clips.get(clip_name, ""))) != null
	_check(all_present, "C alle 17 Spiel-Clips zeigen auf vorhandene Bibliotheks-Clips")
	var required_ok := true
	for clip_name in Array(_data.get("required_clips", [])):
		required_ok = required_ok and CAT.load_library_clip(String(clips.get(String(clip_name), ""))) != null
	_check(required_ok and Array(_data.get("required_clips", [])).size() >= 7, "C Pflicht-Clips vorhanden")
	var death := CAT.load_library_clip(String(clips.get("death", "")))
	_check(death != null and death.length > 0.5, "C Tod-Clip hat Laenge")
	var hips_tracks_ok := true
	for clip_name in ["idle", "walk", "shoot"]:
		var a := CAT.load_library_clip(String(clips.get(clip_name, "")))
		hips_tracks_ok = hips_tracks_ok and a != null and a.find_track(NodePath("%GeneralSkeleton:Hips"), Animation.TYPE_ROTATION_3D) >= 0
	_check(hips_tracks_ok, "C Spuren heissen %GeneralSkeleton:<Knochen> (Hips in idle/walk/shoot)")
	for clip_name in ["walk", "run", "crouchWalk"]:
		var yaw := _hip_yaw_range(CAT.load_library_clip(String(clips.get(clip_name, ""))))
		print("HUEFTGIER clip=%s max_grad=%.1f" % [clip_name, yaw])
		_check(yaw < 10.0, "C %s Hueft-Gier unter 10 Grad (%.1f) - ohne Kopfspuren-Bereinigung kein Wegdrehen" % [clip_name, yaw])


func _hip_yaw_range(animation: Animation) -> float:
	if animation == null:
		return 999.0
	var track := animation.find_track(NodePath("%GeneralSkeleton:Hips"), Animation.TYPE_ROTATION_3D)
	if track < 0:
		return 999.0
	var q0: Quaternion = animation.rotation_track_interpolate(track, 0.0)
	var worst := 0.0
	for k in 40:
		var q: Quaternion = animation.rotation_track_interpolate(track, animation.length * float(k) / 39.0)
		worst = maxf(worst, absf(rad_to_deg((q0.inverse() * q).get_euler().y)))
	return worst


# ------------------------------------------------------------------ I Farbmaske

## Streifen-Erkennung wie der Shader (sRGB-Farbton-Fenster). Anteil der Texel 0,3-8 %, und mindestens die Haelfte
## der Streifen-Ecken haengt am staerksten an Schulter/Oberarm/Brust.
func _section_i(armor_id: String) -> void:
	var settings: Dictionary = Dictionary(_data.get("team_material", {}))
	var masks: Dictionary = Dictionary(settings.get("mask_textures", {}))
	var model_entry: Dictionary = Dictionary(Dictionary(_data.get("models", {})).get(armor_id, {}))
	var scene := load(String(model_entry.get("path", ""))) as PackedScene
	if scene == null:
		_check(false, "I %s Modell laedt" % armor_id)
		_check(false, "I %s Streifen am Oberkoerper" % armor_id)
		return
	var model: Node3D = scene.instantiate()
	var mesh_instance: MeshInstance3D = null
	for node in model.find_children("*", "MeshInstance3D", true, false):
		mesh_instance = node
		break
	var sk := TOOLS.first_skeleton(model)
	var image: Image = null
	var mask_path := String(masks.get(armor_id, ""))
	var uses_mask := not mask_path.is_empty()
	var source_path := mask_path
	if not uses_mask and mesh_instance != null:
		var material := mesh_instance.get_active_material(0) as BaseMaterial3D
		if material != null and material.albedo_texture != null:
			source_path = material.albedo_texture.resource_path
	if not source_path.is_empty():
		image = Image.load_from_file(ProjectSettings.globalize_path(source_path))
	if image == null or image.is_empty() or mesh_instance == null or sk == null:
		_check(false, "I %s Bild der Basisfarbe/Maske lesbar (%s)" % [armor_id, source_path])
		_check(false, "I %s Streifen am Oberkoerper" % armor_id)
		model.free()
		return
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var hits := 0
	var total := 0
	var step := 2
	for y in range(0, h, step):
		for x in range(0, w, step):
			total += 1
			if _is_stripe(image.get_pixel(x, y), settings, uses_mask):
				hits += 1
	var fraction := float(hits) / maxf(float(total), 1.0)
	var arrays: Array = mesh_instance.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / maxi(uvs.size(), 1)
	var skin := mesh_instance.skin
	var stripe_vertices := 0
	var upper_vertices := 0
	var by_bone := {}
	for i in uvs.size():
		var uv := uvs[i]
		var px := clampi(int(fposmod(uv.x, 1.0) * w), 0, w - 1)
		var py := clampi(int(fposmod(uv.y, 1.0) * h), 0, h - 1)
		if not _is_stripe(image.get_pixel(px, py), settings, uses_mask):
			continue
		stripe_vertices += 1
		var best := -1
		var best_w := -1.0
		for k in per:
			if weights[i * per + k] > best_w:
				best_w = weights[i * per + k]
				best = bones[i * per + k]
		var bone_name := ""
		if skin != null and best >= 0 and best < skin.get_bind_count():
			bone_name = String(skin.get_bind_name(best))
			if bone_name.is_empty() and skin.get_bind_bone(best) >= 0:
				bone_name = sk.get_bone_name(skin.get_bind_bone(best))
		by_bone[bone_name] = int(by_bone.get(bone_name, 0)) + 1
		if STRIPE_BONES.has(bone_name):
			upper_vertices += 1
	var upper_ratio := float(upper_vertices) / maxf(float(stripe_vertices), 1.0)
	var top: Array = []
	for key in by_bone.keys():
		top.append([int(by_bone[key]), String(key)])
	top.sort()
	top.reverse()
	print("STRIPE armor=%s quelle=%s texel_anteil=%.4f ecken=%d oberkoerper_anteil=%.2f haeufigste=%s" % [armor_id, "maske" if uses_mask else "farbton", fraction, stripe_vertices, upper_ratio, str(top.slice(0, 5))])
	_check(fraction >= 0.003 and fraction <= 0.08, "I %s Streifen-Texel 0,3-8 %% (%.2f %%)" % [armor_id, fraction * 100.0])
	_check(upper_ratio >= 0.5, "I %s mindestens die Haelfte der Streifen an Schulter/Oberarm/Brust (%.0f %%)" % [armor_id, upper_ratio * 100.0])
	model.free()


func _is_stripe(c: Color, settings: Dictionary, uses_mask: bool) -> bool:
	if uses_mask:
		return c.r > 0.5
	# Bild = sRGB wie im Shader nach linear_to_srgb.
	return c.s >= float(settings.get("stripe_sat_min", 0.45)) + 0.05 and c.v >= float(settings.get("stripe_val_min", 0.2)) + 0.04 \
		and c.h >= float(settings.get("stripe_hue_min", 0.03)) and c.h <= float(settings.get("stripe_hue_max", 0.12))
