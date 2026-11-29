extends RefCounted
## Paket N1.3 (Gelaende Stufe 4): echte Figuren in den Aufnahmeproben statt blauer Kapseln. Hilfsklasse, wird nicht gestartet.
## Derselbe Weg wie im Spiel: TerrainMap3DView._create_unit_proxy mit einer TestUnit (Tripo-Katalog, Ruestungsstufe, Team),
## Position ueber _get_hex_unit_motion_visual (Landschaft an) bzw. die Standhoehe des Feldes (Landschaft aus).
## Kapsel nur als Rueckfall, wenn die Figur nicht laedt (Zeile "WARN figur_rueckfall" im Lauf, Zaehler fallback_count).
const CAT = preload("res://scripts/terrain/personnel_model_catalog.gd")
const TEST_UNIT = preload("res://scripts/npc/test_unit.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")

## Ruestungsstufe, Freund?  (je Stufe Freund und Feind; ueber mehr Plaetze wird der Reihe nach wiederholt)
const COMBOS := [["light", true], ["light", false], ["medium", true], ["medium", false], ["heavy", true], ["heavy", false]]

static var real_count := 0
static var fallback_count := 0
static var warnings: PackedStringArray = PackedStringArray()


static func reset() -> void:
	real_count = 0
	fallback_count = 0
	warnings = PackedStringArray()


## Stellt eine Figur auf den Weltpunkt (Karten-Pixel wie bei Einheiten). index waehlt Stufe/Team aus COMBOS.
## Rueckgabe: Knoten (im Baum unter parent) und in Meta "figur_echt" ob echte Figur.
static func spawn(view: Node, parent: Node3D, world: Vector2, index: int, node_name: String = "") -> Node3D:
	var combo: Array = COMBOS[index % COMBOS.size()]
	var armor_id: String = String(combo[0])
	var friendly: bool = bool(combo[1])
	var figure: Node3D = null
	var reason := ""
	if not CAT.is_enabled():
		reason = "Tripo-Katalog aus (%s)" % CAT.last_disable_reason
	else:
		var actor: Node2D = TEST_UNIT.new()
		actor.unit_id = "n13_%s_%s_%d" % [armor_id, "f" if friendly else "e", index]
		actor.display_name = actor.unit_id
		actor.team_id = "team_alpha" if friendly else "team_bravo"
		actor.armor_id = armor_id
		actor.weapon_1_id = "rifle"
		actor.weapon_2_id = "rifle"
		figure = view.call("_create_unit_proxy", actor)
		if figure == null or String(figure.get_meta("unit_model_family", "")) != CAT.FAMILY:
			reason = "Proxy ohne Tripo-Familie (%s)" % armor_id
			if figure != null:
				figure.free()
			figure = null
	if figure == null:
		figure = _capsule(friendly)
		fallback_count += 1
		warnings.append("figur_rueckfall armor=%s friendly=%s grund=%s" % [armor_id, str(friendly), reason])
		print("WARN figur_rueckfall armor=%s friendly=%s grund=%s" % [armor_id, str(friendly), reason])
		figure.set_meta("figur_echt", false)
	else:
		real_count += 1
		figure.set_meta("figur_echt", true)
	figure.name = node_name if node_name != "" else "Figur_%d" % index
	parent.add_child(figure)
	if bool(figure.get_meta("figur_echt", false)):
		_pose_standing(view, figure)
	figure.position = _feet_position(view, world, bool(figure.get_meta("figur_echt", false)))
	# Blick zur Kamera (wie die Aufstellung der Figuren-Aufnahmen); Kenney-Vertrag: Blick bei Drehung 0 nach -X.
	var camera: Camera3D = view.get("_camera")
	var forward := Vector3(0.0, 0.0, -1.0)
	if camera != null:
		forward = -camera.global_transform.basis.z
	var d := Vector3(-forward.x, 0.0, -forward.z)
	if d.length() > 0.001:
		d = d.normalized()
		figure.rotation.y = atan2(d.z, -d.x)
	return figure


## Ruhepose wie im Spiel (Haltung "stehen", Waffe gesenkt): mehrere Bildschritte der Ansicht, damit die Ueberblendung durchlaeuft.
## Ohne das stehen die Figuren in der T-Pose.
static func _pose_standing(view: Node, proxy: Node3D) -> void:
	if not view.has_method("_update_unit_visual_animation"):
		return
	for i in 8:
		view.call("_update_unit_visual_animation", proxy, false, false, 0.05, "lowered", "idle")
	var player: AnimationPlayer = view.call("_find_unit_visual_animation_player", proxy)
	if player != null and player.current_animation_length > 0.0:
		player.seek(0.2 * player.current_animation_length, true)
	view.call("_update_unit_weapon_aim_pose", proxy, {}, "lowered")


static func _feet_position(view: Node, world: Vector2, real: bool) -> Vector3:
	var p: Vector3
	if bool(view.get("_landscape_active")):
		# Wie im Spiel (Paket L3): die Figur folgt der Oberflaeche an ihrem Punkt.
		var unit := Node2D.new()
		unit.set_meta("hex_ground_stand_height_logical", 0.0)
		unit.set_meta("hex_ground_moving", true)
		unit.set_meta("hex_ground_facing_angle", 0.0)
		(Engine.get_main_loop() as SceneTree).root.add_child(unit)
		unit.global_position = world
		var motion: Dictionary = view.call("_get_hex_unit_motion_visual", unit)
		unit.queue_free()
		p = Vector3(motion["position"])
	else:
		var cell: Vector2i = view.call("_world_to_grid_position", world)
		p = view.call("_world_to_3d_position", world, float(view.call("_get_grid_surface_y", cell)) + 0.06)
	return p + (Vector3.ZERO if real else Vector3(0.0, 0.3, 0.0))


static func _capsule(friendly: bool) -> Node3D:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.11
	capsule.height = 0.6
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.42, 0.78) if friendly else Color(0.78, 0.25, 0.20)
	var figure := MeshInstance3D.new()
	figure.mesh = capsule
	figure.material_override = material
	return figure
