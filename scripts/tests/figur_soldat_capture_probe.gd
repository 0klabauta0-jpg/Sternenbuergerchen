extends SceneTree
## Aufnahme-Probe Figuren-Umstellung (28.11.2026): echte Kampf-Proxys der Einsatzansicht (TerrainMap3DView.
## _create_unit_proxy) als Tripo-Soldaten, Freund/Feind x 4 Ruestungsstufen, vor einem Tripo-Gebaeude,
## Kamera wie im Einsatz. Startet MIT Fenster (leitende Sitzung), beendet sich selbst (harte Obergrenze 300 s).
## Kopflos mit SB_CAPTURE_DRY=1: keine Bilder, aber alle Messzeilen (Knochenposen gibt es ohne Grafik).
##
## Umgebungsvariablen:
##   SB_CAPTURE_OUT   Pflicht: Ausgabeordner (PNG je Pose und Kameragroesse, tafel_posen.png, befunde.txt)
##   SB_CAPTURE_SIZES Kameragroessen, Standard "5.5,34"
##   SB_CAPTURE_DRY=1 kopflos, ohne Bilder; Bildzeit nur 1 s (nicht aussagekraeftig)
## Start mit Fenster (Beispiel, Wegwerf-Profil):
##   $env:APPDATA="$env:TEMP\sb_gu_profil"; $env:SB_CAPTURE_OUT="$env:TEMP\sb_gu_bilder"
##   godot_console.exe --path <Baum> --windowed --resolution 1280x720 -s scripts/tests/figur_soldat_capture_probe.gd
##
## Messzeilen (auch kopflos):
##   ANKER armor=<stufe> loadout=standard_rifle rotation_degrees=[..] offset=[..] scale=.. muzzle_forward_dot=..
##         muzzle_height_ratio=..   Waffenhaltung aus der Haltepose standShoot: Waffen -Z = Blickrichtung,
##         +Y = oben; offset = Handflaechenmitte (RightHand/RightMiddleProximal) im Raum des Handknochens
##         (Roh-Einheiten). Der Griffpunkt der Waffe kommt zur Laufzeit aus grip_fraction (Grenzen der Waffe).
##   ANKER_BACK armor=.. rotation_degrees=[..] offset=[..]   Rueckenhalterung (Raketenwerfer), Lauf nach oben
##   ANKER_SET  armor=.. muzzle_forward_dot=.. muzzle_height_ratio=.. head_ratio=..   mit den Datenwerten gemessen
##   REFSPEED armor=.. clip=walk|run|crouchWalk speed=.. (Standbein-Fuss, Welteinheiten/s) kenney=..
##   STRIPE armor=.. maske_texel_anteil=..  (Bild: team_pixel=.. je Figur, nur mit Fenster)
##   FRAMETIME figur=tripo_medium|kenney n=40 mean_ms=.. p95_ms=..

const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CAT := preload("res://scripts/terrain/personnel_model_catalog.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const ART := preload("res://scripts/terrain/frontier_art_profile.gd")
const STAGE_PATH := "res://scenes/tests/figur_retarget_probe.tscn"
const BUILDING_PATH := "res://art/tripo_models_20261124/aussenposten_muellers_farm_01.glb"
const UNITS_PER_METER := 0.2908
const TARGET_HEIGHT := 0.5235
const SIZE := Vector2i(1280, 720)
const CAM_YAW_DEG := 45.0
const CAM_PITCH_DEG := 40.0
const HARD_LIMIT_S := 300.0
const FRAMETIME_N := 40
const FRAMETIME_S := 10.0
# 120 statt 45: die ersten Bilder neuer Materialien/Schatten-Varianten kompilieren Shader (p95 180-240 ms in S6).
const FRAMETIME_WARMUP_FRAMES := 120
const SPACING := 0.42
const SETTLE_STEPS := 8
const SETTLE_DELTA := 0.05

## id, Beschriftung, bewegt, feuert, Waffenhaltung, Bewegungshaltung, Zeitpunkt im Clip (0..1)
const POSEN := [
	{"id": "stehen", "label": "Stehen (idle)", "moving": false, "firing": false, "weapon": "lowered", "move": "idle", "t": 0.2},
	{"id": "gehen", "label": "Gehen (walk)", "moving": true, "firing": false, "weapon": "lowered", "move": "tactical", "t": 0.5},
	{"id": "zielen", "label": "Zielen (standShoot)", "moving": false, "firing": true, "weapon": "aimed", "move": "idle", "t": 0.42},
	{"id": "hocken", "label": "Hocken zielen (crouchShoot)", "moving": false, "firing": true, "weapon": "aimed", "move": "crouch", "t": 0.42},
	{"id": "tod", "label": "Tod (death)", "moving": false, "firing": false, "weapon": "lowered", "move": "idle", "t": 0.98, "down": true},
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
var _view: Node
var _right := Vector3.ZERO
var _figures: Array = []  # {proxy, actor, armor, friendly}


func _init() -> void:
	_out = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	_dry = OS.get_environment("SB_CAPTURE_DRY") == "1"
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
	DirAccess.make_dir_recursive_absolute(_out)
	var f := FileAccess.open(_out.path_join("befunde.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()


func _v3(v: Vector3, digits: int = 4) -> String:
	var fmt := "%." + str(digits) + "f"
	return "[" + (fmt % v.x) + ", " + (fmt % v.y) + ", " + (fmt % v.z) + "]"


# ------------------------------------------------------------------ Buehne (wie figur_retarget_capture_probe)

func _setup_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_stage = (load(STAGE_PATH) as PackedScene).instantiate()
	_vp.add_child(_stage)
	_cam = _stage.get_node("Kamera") as Camera3D
	_sun = _stage.get_node("Sonne") as DirectionalLight3D
	_env = (_stage.get_node("Umgebung") as WorldEnvironment).environment
	_prof = ART.new()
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
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.42
	_sun.shadow_blur = 2.15
	_prof.apply_light(_sun)
	_prof.apply_mission_light(_sun)
	var ground := _stage.get_node("Boden") as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _prof.surface_color("ground")
	mat.roughness = 1.0
	ground.set_surface_override_material(0, mat)
	var yaw := deg_to_rad(CAM_YAW_DEG)
	_right = Vector3(cos(yaw), 0.0, -sin(yaw))
	var b_ps := load(BUILDING_PATH) as PackedScene
	if b_ps != null:
		var b: Node3D = b_ps.instantiate()
		b.scale = Vector3.ONE * UNITS_PER_METER
		b.rotation.y = yaw
		b.position = Vector3(-sin(yaw), 0.0, -cos(yaw)) * 5.0
		(_stage.get_node("Gebaeude") as Node3D).add_child(b)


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

func _make_actor(unit_id: String, armor_id: String, friendly: bool) -> Node2D:
	var actor: Node2D = TEST_UNIT.new()
	actor.unit_id = unit_id
	actor.display_name = unit_id
	actor.team_id = "team_alpha" if friendly else "team_bravo"
	actor.armor_id = armor_id
	actor.weapon_1_id = "rifle"
	actor.weapon_2_id = "rifle"
	return actor


## Proxy-Blickrichtung (Welt): Kenney-Vertrag, das Modell schaut bei Proxy-Drehung 0 nach Proxy-lokal -X.
func _proxy_forward(proxy: Node3D) -> Vector3:
	var f := proxy.global_basis * Vector3(-1.0, 0.0, 0.0)
	return Vector3(f.x, 0.0, f.z).normalized()


func _spawn(parent: Node3D, armor_id: String, friendly: bool, offset_right: float, face_camera: bool = true) -> Dictionary:
	# Die Test-Einheit bleibt ausserhalb des Baums: der Proxy-Aufbau braucht sie nicht im Baum, und 40 Einheiten
	# mit eigenem _process/Schild verfaelschten die Bildzeit (S6: Kenney 34,8 ms statt 1,7 ms in F1).
	var actor := _make_actor("cap_%s_%s_%d" % [armor_id, "f" if friendly else "e", _figures.size()], armor_id, friendly)
	var proxy: Node3D = _view.call("_create_unit_proxy", actor)
	parent.add_child(proxy)
	proxy.position = _right * offset_right
	if face_camera:
		var d := Vector3(sin(deg_to_rad(CAM_YAW_DEG)), 0.0, cos(deg_to_rad(CAM_YAW_DEG)))
		proxy.rotation.y = atan2(d.z, -d.x)
	return {"proxy": proxy, "actor": actor, "armor": armor_id, "friendly": friendly}


func _skeleton(proxy: Node) -> Skeleton3D:
	var found: Array = proxy.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


func _bone_world(sk: Skeleton3D, bone: String) -> Vector3:
	var i := sk.find_bone(bone)
	return (sk.global_transform * sk.get_bone_global_pose(i)).origin if i >= 0 else Vector3.ZERO


## Stellt die Pose wie das Spiel ein: mehrere Bilder _update_unit_visual_animation (die Ueberblendung von 0,15 s
## laeuft ganz durch), erst dann auf den Bildzeitpunkt springen. Frueher: ein Bild + seek mitten in der
## Ueberblendung - seek beendet die Ueberblendung, der neue Clip blieb mit 10 % Gewicht gegen die Ruhepose stehen
## (Tod = T-Pose, Hocken = Stehen, Zielen ohne Anschlag; nur die Probe, nicht das Spiel).
func _set_pose(fig: Dictionary, pose: Dictionary) -> void:
	var proxy: Node3D = fig["proxy"]
	proxy.set_meta("vital_state", "down" if bool(pose.get("down", false)) else "")
	for i in SETTLE_STEPS:
		_view.call("_update_unit_visual_animation", proxy, bool(pose["moving"]), bool(pose["firing"]), SETTLE_DELTA, String(pose["weapon"]), String(pose["move"]))
	var player: AnimationPlayer = _view.call("_find_unit_visual_animation_player", proxy)
	if player != null and player.current_animation_length > 0.0:
		player.seek(float(pose["t"]) * player.current_animation_length, true)
	_view.call("_update_unit_weapon_aim_pose", proxy, {}, String(pose["weapon"]))
	var sk := _skeleton(proxy)
	if sk != null:
		sk.force_update_all_bone_transforms()


## Pose-Kennzahlen im Bildzeitpunkt (kopflos und mit Fenster gleich): Hueft-Hoehe gegen Stehen, Oberarm-Winkel
## gegen senkrecht nach unten (T-Pose = 90 Grad), Muendung vor der Figur (dot, ueber die Knochenpose gerechnet).
func _pose_metrics(fig: Dictionary) -> Dictionary:
	var proxy: Node3D = fig["proxy"]
	var sk := _skeleton(proxy)
	if sk == null:
		return {}
	sk.force_update_all_bone_transforms()
	var scale := float(proxy.get_meta("unit_model_scale", 1.0))
	var hips_rest := sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y
	var hips_now := sk.get_bone_global_pose(sk.find_bone("Hips")).origin.y
	var arm := 0.0
	for side in ["Left", "Right"]:
		var d := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm")).origin - sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
		arm = maxf(arm, rad_to_deg(d.normalized().angle_to(Vector3.DOWN)))
	var muzzle_dot := -2.0
	var weapon: Node3D = _view.call("_find_unit_blaster_visual_node", proxy)
	var muzzle: Node3D = weapon.get_meta("unit_muzzle_socket") if weapon != null and weapon.has_meta("unit_muzzle_socket") else null
	if muzzle != null:
		var socket := weapon.get_parent() as BoneAttachment3D
		var bone_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name if socket != null else "RightHand"))
		var weapon_global: Transform3D = bone_global * weapon.transform
		var muzzle_world: Vector3 = weapon_global * (weapon.global_transform.affine_inverse() * muzzle.global_position)
		var d2 := muzzle_world - _bone_world(sk, "UpperChest")
		muzzle_dot = Vector3(d2.x, 0.0, d2.z).normalized().dot(_proxy_forward(proxy))
	var player: AnimationPlayer = _view.call("_find_unit_visual_animation_player", proxy)
	return {"hip": hips_now / maxf(hips_rest, 0.0001), "arm": arm, "muzzle": muzzle_dot, "clip": String(player.current_animation) if player != null else "", "scale": scale}


# ------------------------------------------------------------------ Messungen

func _measure_anchor(armor_id: String) -> void:
	var fig := _spawn(_stage.get_node("Figuren"), armor_id, true, 30.0, false)
	var proxy: Node3D = fig["proxy"]
	_set_pose(fig, POSEN[2])
	var sk := _skeleton(proxy)
	var weapon: Node3D = _view.call("_find_unit_blaster_visual_node", proxy)
	if sk == null or weapon == null:
		_p("ANKER armor=%s FEHLT skelett=%s waffe=%s" % [armor_id, str(sk != null), str(weapon != null)])
		_free(fig)
		return
	var forward := _proxy_forward(proxy)
	var hand := sk.find_bone("RightHand")
	var ba_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(hand)
	var z_axis := -forward
	var y_axis := Vector3.UP
	var x_axis := y_axis.cross(z_axis).normalized()
	var wanted := Basis(x_axis, y_axis, z_axis)
	var r := ba_global.basis.orthonormalized().inverse() * wanted
	var rot := r.get_euler() * (180.0 / PI)
	var palm := (_bone_world(sk, "RightHand") + _bone_world(sk, "RightMiddleProximal")) * 0.5
	var offset := ba_global.affine_inverse() * palm
	_p("ANKER armor=%s loadout=standard_rifle rotation_degrees=%s offset=%s scale=%.5f hand_basis_scale=%.4f" % [armor_id, _v3(rot, 2), _v3(offset, 4), weapon.scale.x, ba_global.basis.get_scale().x])
	# Ruecken: Lauf schraeg nach oben, Oberseite nach hinten.
	var chest := sk.find_bone("UpperChest")
	var back_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(chest)
	var muzzle_dir := (Vector3.UP + (forward.cross(Vector3.UP)) * 0.35).normalized()
	var bz := -muzzle_dir
	var by := (-forward - bz * (-forward).dot(bz)).normalized()
	var bx := by.cross(bz).normalized()
	var rb := back_global.basis.orthonormalized().inverse() * Basis(bx, by, bz)
	var back_point: Vector3 = back_global.origin - forward * 0.05 * float(proxy.get_meta("unit_model_scale", 0.53))
	_p("ANKER_BACK armor=%s rotation_degrees=%s offset=%s" % [armor_id, _v3(rb.get_euler() * (180.0 / PI), 2), _v3(back_global.affine_inverse() * back_point, 4)])
	_free(fig)


## Gewehr-Ersatz (S8): Die Pistolen-Zielhaltung haelt die linke Hand hinter und neben der rechten. Die Stuetzhand
## kommt auf die Laufachse direkt an die Schusshand (AIM_SUPPORT_REACH Roh-Einheiten, negativ = dahinter, etwas
## tiefer). Weiter vorn (echter Gewehrgriff am Handschutz) reicht der Arm nicht: der Pistolen-Clip streckt den
## rechten Arm ganz aus (gemessen: schon 0,05 vor der Schusshand ist ausser Reichweite).
## Zwei-Knochen-IK fuer LeftUpperArm/LeftLowerArm (Ellbogen bleibt in seiner Beugeebene), ausgegeben als
## Versatz zur Clip-Drehung (Euler YXZ in Grad, wie aim_pose_bone_offsets_degrees). Mit den Datenwerten gemessen:
## bereits eingetragene Versaetze werden mitgerechnet (gesamt = alt * Korrektur).
const AIM_SUPPORT_REACH := -0.03


func _measure_aim_offsets(armor_id: String, data: Dictionary) -> void:
	var fig := _spawn(_stage.get_node("Figuren"), armor_id, true, 30.0, false)
	var proxy: Node3D = fig["proxy"]
	_set_pose(fig, POSEN[2])
	var sk := _skeleton(proxy)
	var iu := sk.find_bone("LeftUpperArm")
	var il := sk.find_bone("LeftLowerArm")
	var ih := sk.find_bone("LeftHand")
	var ir := sk.find_bone("RightHand")
	var s := sk.get_bone_global_pose(iu).origin
	var e := sk.get_bone_global_pose(il).origin
	var h := sk.get_bone_global_pose(ih).origin
	var r := sk.get_bone_global_pose(ir).origin
	var a := s.distance_to(e)
	var b := e.distance_to(h)
	# Skelettraum: Figur schaut nach +Z (Pruefer B), die Waffe liegt entlang der Blickrichtung.
	# Links (+X im Skelettraum bei Blick nach +Z) knapp neben der Schusshand, damit die Haende nicht ineinander stecken.
	# Erste erreichbare Stelle auf der Laufachse, von AIM_SUPPORT_REACH nach hinten (Schritte 0,02).
	var reach := AIM_SUPPORT_REACH
	var target := r + Vector3(0.015, -0.02, reach)
	while (target - s).length() > (a + b) * 0.97 and reach > -0.20:
		reach -= 0.02
		target = r + Vector3(0.015, -0.02, reach)
	var to_target := target - s
	var reach_clamped := to_target.length() > (a + b) * 0.98
	var c := minf(to_target.length(), (a + b) * 0.98)
	var dir := to_target.normalized()
	target = s + dir * c
	var cos_a := clampf((a * a + c * c - b * b) / (2.0 * a * c), -1.0, 1.0)
	var bend := (e - s) - dir * (e - s).dot(dir)
	bend = bend.normalized() if bend.length() > 0.0001 else Vector3.DOWN
	var e_new := s + dir * a * cos_a + bend * a * sqrt(1.0 - cos_a * cos_a)
	var q1 := Quaternion((e - s).normalized(), (e_new - s).normalized())
	var g_upper := sk.get_bone_global_pose(iu).basis
	var g_lower := sk.get_bone_global_pose(il).basis
	var g_upper_new := Basis(q1) * g_upper
	var lower_dir_moved := Basis(q1) * (h - e)
	var q2 := Quaternion(lower_dir_moved.normalized(), (target - e_new).normalized())
	var g_lower_new := Basis(q2) * Basis(q1) * g_lower
	var parent_basis := sk.get_bone_global_pose(sk.get_bone_parent(iu)).basis
	var local_upper_new := Quaternion((parent_basis.inverse() * g_upper_new).orthonormalized())
	var local_lower_new := Quaternion((g_upper_new.inverse() * g_lower_new).orthonormalized())
	var offsets: Dictionary = Dictionary(data.get("aim_pose_bone_offsets_degrees", {}))
	var model_offsets: Dictionary = Dictionary(Dictionary(Dictionary(data.get("models", {})).get(armor_id, {})).get("aim_pose_bone_offsets_degrees", {}))
	var parts := PackedStringArray()
	for pair in [["LeftUpperArm", iu, local_upper_new], ["LeftLowerArm", il, local_lower_new]]:
		var current := sk.get_bone_pose_rotation(int(pair[1]))
		var old_deg := Vector3.ZERO
		var source = model_offsets.get(pair[0], offsets.get(pair[0], [0.0, 0.0, 0.0]))
		old_deg = Vector3(float(source[0]), float(source[1]), float(source[2]))
		var old_q := Quaternion.from_euler(old_deg * (PI / 180.0))
		var total := (old_q * (current.inverse() * Quaternion(pair[2]))).normalized()
		parts.append("%s=%s" % [pair[0], _v3(total.get_euler() * (180.0 / PI), 2)])
	var spread_now := absf(h.x - r.x)
	_p("AIM_OFFSET armor=%s %s stuetzhand_vor_jetzt=%.3f seitlich_jetzt=%.3f reichweite_begrenzt=%s (Roh-Einheiten, Ziel vor=%.2f)" % [armor_id, " ".join(parts), h.z - r.z, spread_now, str(reach_clamped), reach])
	_free(fig)


## Mit den Datenwerten: Muendung vor der Figur, Hoehe, Kopf.
func _measure_set(armor_id: String) -> void:
	var fig := _spawn(_stage.get_node("Figuren"), armor_id, false, 30.0, false)
	var proxy: Node3D = fig["proxy"]
	_set_pose(fig, POSEN[2])
	var sk := _skeleton(proxy)
	var weapon: Node3D = _view.call("_find_unit_blaster_visual_node", proxy)
	var muzzle: Node3D = weapon.get_meta("unit_muzzle_socket") if weapon != null and weapon.has_meta("unit_muzzle_socket") else null
	var forward := _proxy_forward(proxy)
	var base := proxy.global_position
	var chest := _bone_world(sk, "UpperChest") if sk != null else base
	var dot := -2.0
	var h_ratio := -1.0
	var barrel_dot := -2.0
	if muzzle != null and sk != null:
		# Ueber die Knochenpose gerechnet (BoneAttachment3D zieht kopflos erst im naechsten Bild nach).
		var socket := weapon.get_parent() as BoneAttachment3D
		var bone_global: Transform3D = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(socket.bone_name if socket != null else "RightHand"))
		var weapon_global: Transform3D = bone_global * weapon.transform
		var muzzle_world: Vector3 = weapon_global * (weapon.global_transform.affine_inverse() * muzzle.global_position)
		var d := muzzle_world - chest
		dot = Vector3(d.x, 0.0, d.z).normalized().dot(forward)
		h_ratio = (muzzle_world.y - base.y) / TARGET_HEIGHT
		var barrel := -weapon_global.basis.z.normalized()
		barrel_dot = barrel.dot(forward)
	_p("ANKER_LAUF armor=%s lauf_vorne_dot=%.3f" % [armor_id, barrel_dot])
	var head_ratio := (_bone_world(sk, "Head").y - base.y) / TARGET_HEIGHT if sk != null else -1.0
	var length := -1.0
	if weapon != null:
		length = _weapon_world_length(weapon)
	_p("ANKER_SET armor=%s muzzle_forward_dot=%.3f muzzle_height_ratio=%.3f head_ratio=%.3f waffe_m=%.3f" % [armor_id, dot, h_ratio, head_ratio, length / UNITS_PER_METER])
	_free(fig)


func _weapon_world_length(weapon: Node3D) -> float:
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var rel := weapon.global_transform.affine_inverse() * mi.global_transform
		var a := mi.get_aabb()
		for c in 8:
			var p := rel * a.get_endpoint(c)
			mn = mn.min(p)
			mx = mx.max(p)
	var size := (mx - mn) * weapon.global_basis.get_scale().x
	return maxf(size.x, maxf(size.y, size.z))


func _measure_refspeed(armor_id: String, kenney: bool) -> Dictionary:
	if kenney:
		CAT.override_enabled = 0
	var fig := _spawn(_stage.get_node("Figuren"), armor_id, true, 40.0, false)
	CAT.override_enabled = 1
	var proxy: Node3D = fig["proxy"]
	var sk := _skeleton(proxy)
	var player: AnimationPlayer = _view.call("_find_unit_visual_animation_player", proxy)
	var forward := _proxy_forward(proxy)
	var result := {}
	for clip in ["walk", "run", "crouchWalk"]:
		if player == null or sk == null or not player.has_animation(clip):
			continue
		player.play(clip, 0.0)
		var length := player.get_animation(clip).length
		var steps := 60
		var dt := length / float(steps)
		var total := 0.0
		var count := 0
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for k in steps + 1:
			player.seek(dt * k, true)
			sk.force_update_all_bone_transforms()
			var lf := _bone_world(sk, "LeftFoot")
			var rf := _bone_world(sk, "RightFoot")
			if k > 0:
				var stance_prev := prev_l if prev_l.y < prev_r.y else prev_r
				var stance_now := lf if prev_l.y < prev_r.y else rf
				total += -(stance_now - stance_prev).dot(forward) / dt
				count += 1
			prev_l = lf
			prev_r = rf
		result[clip] = total / maxf(float(count), 1.0)
	_free(fig)
	return result


func _free(fig: Dictionary) -> void:
	(fig["proxy"] as Node).queue_free()
	(fig["actor"] as Node).free()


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
	var err := img.save_png(_out.path_join(file))
	_p("CAPTURE %s err=%d size=%s" % [file, err, str(img.get_size())])
	return img


## Bildpunkte nahe der Teamfarbe (Freund tuerkis, Feind orange) im ganzen Bild.
func _team_pixels(img: Image, color: Color) -> int:
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			var dh := absf(c.h - color.h)
			if minf(dh, 1.0 - dh) < 0.06 and c.s > 0.25 and c.v > 0.3:
				n += 1
	return n


## Tripo-Waffen (Paket W3): je Waffe eine Figur (medium) links im Stehen, rechts im Zielen, Kameragroesse
## WEAPON_SIZES (Standard 5,5 und 2,0 nah). Bild 10_waffe_<name>_<groesse>.png, Zeile WAFFE_BILD mit Laenge,
## Querschnitt und Muendungs-dot im Zielen.
const WEAPON_CASES := [
	{"name": "gewehr", "unit_id": "cap_w_gewehr", "weapon": "rifle", "friendly": true},
	{"name": "kompakt", "unit_id": "cap_w_kompakt", "weapon": "rifle", "friendly": false},
	{"name": "sani", "unit_id": "cap_w_sani", "weapon": "medictool", "friendly": true},
	{"name": "schwer", "unit_id": "enemy_echo", "weapon": "rail_gun", "friendly": false},
	{"name": "sniper", "unit_id": "cap_w_sniper", "weapon": "sniper", "friendly": true},
	{"name": "rakete", "unit_id": "cap_w_rakete", "weapon": "rocket_launcher", "friendly": true},
	# Gewehr-Weiche zur Ansicht (rifle_override = 1, in den Daten aus): Tripo-Bewegung "Zielen" statt Pistole.
	{"name": "gewehr_tripoclip", "unit_id": "cap_w_gewehr_clip", "weapon": "rifle", "friendly": true, "rifle_clip": true},
]
const WEAPON_SIZES := [5.5, 2.0]


func _capture_weapons() -> void:
	var row: Node3D = _stage.get_node("Figuren")
	var d := Vector3(sin(deg_to_rad(CAM_YAW_DEG)), 0.0, cos(deg_to_rad(CAM_YAW_DEG)))
	for case in WEAPON_CASES:
		CAT.rifle_override = 1 if bool(case.get("rifle_clip", false)) else -1
		var figs: Array = []
		for k in 2:
			var actor := _make_actor(String(case["unit_id"]), "medium", bool(case["friendly"]))
			actor.weapon_1_id = String(case["weapon"])
			actor.weapon_2_id = String(case["weapon"])
			var proxy: Node3D = _view.call("_create_unit_proxy", actor)
			proxy.set_meta("unit_id", String(case["unit_id"]))
			row.add_child(proxy)
			proxy.position = _right * (-0.22 if k == 0 else 0.22)
			# Stehend zur Kamera; zielend seitlich (Blick nach Bild-rechts), damit die Waffe im Profil zu sehen ist.
			proxy.rotation.y = atan2(d.z, -d.x) if k == 0 else atan2(_right.z, -_right.x)
			var fig := {"proxy": proxy, "actor": actor, "armor": "medium", "friendly": bool(case["friendly"])}
			_set_pose(fig, POSEN[0] if k == 0 else POSEN[2])
			figs.append(fig)
		var weapon: Node3D = _view.call("_find_unit_blaster_visual_node", figs[1]["proxy"])
		var m := _pose_metrics(figs[1])
		_p("WAFFE_BILD waffe=%s modell=%s laenge_m=%.2f sockel=%s muendung_dot_zielen=%.2f" % [case["name"], String(weapon.name) if weapon != null else "-",
			(_weapon_world_length(weapon) / UNITS_PER_METER) if weapon != null else -1.0, String(weapon.get_meta("attachment_socket", "")) if weapon != null else "-", float(m.get("muzzle", -2.0))])
		for s in WEAPON_SIZES:
			_apply_camera(float(s), Vector3(0.0, 0.25, 0.0))
			await _grab("10_waffe_%s_%s.png" % [case["name"], ("%.1f" % float(s)).replace(".", "_")])
		for fig in figs:
			_free(fig)
		await process_frame
	CAT.rifle_override = -1


func _frametime(name: String, armor_id: String, kenney: bool) -> void:
	var holder := Node3D.new()
	_stage.get_node("Figuren").add_child(holder)
	if kenney:
		CAT.override_enabled = 0
	var figs: Array = []
	for i in FRAMETIME_N:
		var c := i % 8
		var r := i / 8
		var fig := _spawn(holder, armor_id, i % 2 == 0, (float(c) - 3.5) * 0.45)
		(fig["proxy"] as Node3D).position += Vector3(-sin(deg_to_rad(CAM_YAW_DEG)), 0.0, -cos(deg_to_rad(CAM_YAW_DEG))) * (float(r) - 2.0) * 0.45
		figs.append(fig)
	CAT.override_enabled = 1
	_apply_camera(10.0, Vector3.ZERO)
	var players: Array = []
	for fig in figs:
		var pl: AnimationPlayer = _view.call("_find_unit_visual_animation_player", fig["proxy"])
		if pl != null and pl.has_animation("walk"):
			pl.play("walk", 0.0)
			pl.seek(randf() * pl.current_animation_length, true)
			players.append(pl)
	var rid := _vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in FRAMETIME_WARMUP_FRAMES:
		for pl in players:
			(pl as AnimationPlayer).advance(1.0 / 60.0)
		await process_frame
	var duration := 1.0 if _dry else FRAMETIME_S
	var samples: Array = []
	var anim_usec := 0
	var render_cpu := 0.0
	var render_gpu := 0.0
	var t_start := Time.get_ticks_usec()
	var t_prev := t_start
	while float(Time.get_ticks_usec() - t_start) / 1000000.0 < duration:
		var a0 := Time.get_ticks_usec()
		for pl in players:
			(pl as AnimationPlayer).advance(1.0 / 60.0)
		anim_usec += Time.get_ticks_usec() - a0
		await process_frame
		render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		render_gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var now := Time.get_ticks_usec()
		samples.append(float(now - t_prev) / 1000.0)
		t_prev = now
	samples.sort()
	var n := samples.size()
	var mean := 0.0
	for v in samples:
		mean += v
	mean /= maxf(float(n), 1.0)
	var p95: float = samples[mini(int(n * 0.95), n - 1)] if n > 0 else 0.0
	_p("FRAMETIME figur=%s n=%d mean_ms=%.2f p95_ms=%.2f anim_cpu_ms=%.3f render_cpu_ms=%.2f render_gpu_ms=%.2f frames=%d tree_nodes=%d%s" % [name, figs.size(), mean, p95, float(anim_usec) / 1000.0 / maxf(float(n), 1.0), render_cpu / maxf(float(n), 1.0), render_gpu / maxf(float(n), 1.0), n, get_node_count(), " (KOPFLOS, Bildzeit nicht aussagekraeftig; anim_cpu_ms schon)" if _dry else ""])
	for fig in figs:
		_free(fig)
	holder.queue_free()
	await process_frame


# ------------------------------------------------------------------ Ablauf

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	if not _dry:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	CAT.reset_cache()
	CAT.override_enabled = 1
	_view = VIEW.new()
	_p("START probe=figur_soldat dry=%s out=%s tripo_aktiv=%s" % [str(_dry), _out, str(CAT.is_enabled())])
	_setup_stage()
	await process_frame
	var data := CAT.load_config()
	# Anker, Bezugsgeschwindigkeit, Maske je Stufe
	for armor_id in CAT.ARMOR_IDS:
		_measure_anchor(armor_id)
		_measure_aim_offsets(armor_id, data)
		_measure_set(armor_id)
	var kenney_speed := _measure_refspeed("medium", true)
	for armor_id in CAT.ARMOR_IDS:
		var speeds := _measure_refspeed(armor_id, false)
		for clip in speeds.keys():
			_p("REFSPEED armor=%s clip=%s speed=%.3f kenney=%.3f daten=%.3f" % [armor_id, clip, float(speeds[clip]), float(kenney_speed.get(clip, -1.0)), float(Dictionary(data.get("animation_reference_speed", {})).get(clip, -1.0))])
	var masks: Dictionary = Dictionary(Dictionary(data.get("team_material", {})).get("mask_textures", {}))
	for armor_id in CAT.ARMOR_IDS:
		var mask_path := String(masks.get(armor_id, ""))
		var img := Image.load_from_file(ProjectSettings.globalize_path(mask_path)) if not mask_path.is_empty() else null
		var on := 0
		if img != null:
			img.convert(Image.FORMAT_L8)
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).r > 0.5:
						on += 1
		_p("STRIPE armor=%s maske=%s maske_texel_anteil=%.4f" % [armor_id, mask_path.get_file(), float(on) / maxf(float(img.get_width() * img.get_height()) if img != null else 1.0, 1.0)])
	await process_frame
	# Bilder: 8 Figuren (je Stufe Freund, Feind), Reihe entlang der Bild-Rechten.
	var row: Node3D = _stage.get_node("Figuren")
	var i := 0
	for armor_id in CAT.ARMOR_IDS:
		for friendly in [true, false]:
			_figures.append(_spawn(row, armor_id, friendly, (float(i) - 3.5) * SPACING))
			i += 1
	var sizes: Array = []
	for token in OS.get_environment("SB_CAPTURE_SIZES").split(",", false):
		if String(token).strip_edges().is_valid_float():
			sizes.append(float(String(token).strip_edges()))
	if sizes.is_empty():
		sizes = [5.5, 34.0]
	var settings: Dictionary = Dictionary(data.get("team_material", {}))
	for p in POSEN.size():
		var pose: Dictionary = POSEN[p]
		for fig in _figures:
			_set_pose(fig, pose)
		_p("POSE %s figuren=%d (von links: suit F/E, light F/E, medium F/E, heavy F/E)" % [pose["id"], _figures.size()])
		for fig in _figures:
			var m := _pose_metrics(fig)
			_p("POSE_KENNZAHL pose=%s figur=%s/%s clip=%s hueft_anteil=%.2f arm_grad=%.0f muendung_dot=%.2f" % [pose["id"], fig["armor"], "F" if fig["friendly"] else "E", m.get("clip", ""), float(m.get("hip", -1.0)), float(m.get("arm", -1.0)), float(m.get("muzzle", -2.0))])
			# Selbstpruefung der Probe (Bild zeigt sonst nicht, was der Pruefer misst).
			var bad: bool = (pose["id"] == "tod" and float(m.get("hip", 1.0)) > 0.3) or (pose["id"] == "hocken" and float(m.get("hip", 1.0)) > 0.75) \
				or (pose["id"] in ["zielen", "hocken"] and float(m.get("muzzle", -2.0)) < 0.5)
			if bad:
				_p("POSE_FEHLER pose=%s figur=%s/%s (Tod: Huefte <= 30 %%, Hocken: <= 75 %%, Zielen: Muendung dot >= 0,5)" % [pose["id"], fig["armor"], "F" if fig["friendly"] else "E"])
		for s in sizes:
			_apply_camera(s, Vector3(0.0, 0.2, 0.0))
			var file := "%02d_%s_%s.png" % [p + 1, pose["id"], ("%.1f" % s).replace(".", "_")]
			var img: Image = await _grab(file)
			if img != null:
				_p("STRIPE_BILD pose=%s groesse=%.1f team_pixel_freund=%d team_pixel_feind=%d" % [pose["id"], s, _team_pixels(img, Color.html(String(settings.get("friendly_color", "7fe0dc")))), _team_pixels(img, Color.html(String(settings.get("enemy_color", "ff6a1f"))))])
	for fig in _figures:
		_free(fig)
	_figures.clear()
	await process_frame
	await _capture_weapons()
	await _frametime("tripo_medium", "medium", false)
	await _frametime("kenney", "medium", true)
	CAT.override_enabled = -1
	_view.free()
	_p("CAPTURE_DONE")
	_write_report()
	quit(0)
