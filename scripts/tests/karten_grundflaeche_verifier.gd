extends SceneTree
## Task KARTEN_GRUNDFLAECHE_ISO_2026_12_05: Bodenschuerze und Strassenkreuz der Heimatbasis sind reine Darstellung.
## Prueft: Kartendaten unveraendert (Felder, Achsenbereich, Strassenfelder), Strassenfelder im Heimatbasis-Material wie Boden,
## Einsatzkarten unveraendert, Bodenschuerze vorhanden, ohne Kollision, unter den Hexkappen und deckt die ganze Karte.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const PROFILE = preload("res://scripts/terrain/frontier_art_profile.gd")

var _passed := 0
var _failed := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit")
		quit(2))
	call_deferred("_run")


func _map_facts(path: String) -> Dictionary:
	var map = MAP.load_from_file(path)
	var q_min := 1 << 30
	var q_max := -(1 << 30)
	var r_min := 1 << 30
	var r_max := -(1 << 30)
	var roads := 0
	for tile in map.get_tiles():
		var g: Vector2i = tile.grid_position
		q_min = mini(q_min, g.x)
		q_max = maxi(q_max, g.x)
		r_min = mini(r_min, g.y)
		r_max = maxi(r_max, g.y)
		if String(tile.surface_type) == "road":
			roads += 1
	return {"map": map, "tiles": map.get_tiles().size(), "q": Vector2i(q_min, q_max), "r": Vector2i(r_min, r_max), "roads": roads,
		"topology": map.get_grid_topology()}


func _run() -> void:
	for path in ["res://maps/homebase_frontier_exploration.json", "res://maps/campaign_intro_base.json"]:
		var facts := _map_facts(path)
		_check(int(facts.tiles) == 9408 and facts.topology == "hex_axial_v1", "%s: 9408 Hexfelder hex_axial_v1 unveraendert" % path.get_file())
		# BASIS_KARTE_RECHTECK_2026_12_05: versetzte Zeilen statt Parallelogramm (q -54..89 ueber alle Zeilen, r -30..67).
		_check(facts.q == Vector2i(-54, 89) and facts.r == Vector2i(-30, 67), "%s: versetzte Zeilen, q -54..89, r -30..67" % path.get_file())
		_check(int(facts.roads) == 357, "%s: 357 Strassenfelder bleiben Kartenwahrheit" % path.get_file())

	var home = PROFILE.new()
	home.homebase_palette = true
	var road_home: ShaderMaterial = home.surface_material_for("road")
	_check(road_home == home.surface_material_for("ground"), "Heimatbasis: Strassenfeld nutzt dasselbe Material wie Boden")
	_check(road_home.get_shader_parameter("paved_surface") != true, "Heimatbasis: Strassenfeld ohne Plattenpflaster")
	var mission = PROFILE.new()
	var road_mission: ShaderMaterial = mission.surface_material_for("road")
	_check(road_mission.get_shader_parameter("paved_surface") == true and road_mission != mission.surface_material_for("ground"), "Einsatzkarten: Strassenfeld bleibt gepflastert")
	_check(road_mission.get_shader_parameter("surface_mask_neutral") != true, "Einsatzkarten: Oberflaechenmaske bleibt aktiv (Schalter aus)")
	var shader_code: String = (load("res://shaders/terrain/frontier_ground.gdshader") as Shader).code
	_check(shader_code.contains("uniform bool surface_mask_neutral = false") and shader_code.contains("weights.r = 0.0;") and shader_code.contains("surface_mask_neutral ? vec4(0.0, 0.0, 1.0, 0.0)"), "Bodenshader: neutraler Maskenschalter und Heimatbasis ohne Strassengewicht")

	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.call("set_active", true)
	for i in 6:
		await process_frame
	var view = base.get("_view")
	var stage: Node3D = base.get("_authored_stage")
	var apron: MeshInstance3D = stage.get_node_or_null("HomebaseGroundApron") if stage != null else null
	_check(apron != null, "Bodenschuerze ist in der Heimatbasis gebaut")
	if apron != null:
		_check(apron.find_children("*", "CollisionObject3D", true, false).is_empty(), "Bodenschuerze hat keine Kollision")
		_check(apron.position.y < 0.0, "Bodenschuerze liegt unter den Hexkappen")
		var material := apron.material_override as ShaderMaterial
		_check(material != null and material.get_shader_parameter("surface_mask_neutral") == true and material.get_shader_parameter("homebase_palette") == true, "Bodenschuerze: Heimatbasis-Bodenmaterial mit neutraler Maske")
		var aabb: AABB = apron.global_transform * apron.get_aabb()
		var map = base.get("_map_data")
		var outside := 0
		for tile in map.get_tiles():
			var p: Vector3 = view.call("_world_to_3d_position", tile.world_position, 0.0)
			if p.x < aabb.position.x or p.x > aabb.end.x or p.z < aabb.position.z or p.z > aabb.end.z:
				outside += 1
		_check(outside == 0, "Bodenschuerze deckt alle Hexfelder ab (ausserhalb: %d)" % outside)
		var basis := apron.global_transform.basis
		_check(basis.x.normalized().is_equal_approx(Vector3.RIGHT) and basis.z.normalized().is_equal_approx(Vector3.BACK), "Bodenschuerze folgt den Weltachsen (Gebaeuderichtung)")
	var nav_expected: int = int(preload("res://scripts/meta/base_interior_navigation.gd").load_map(String(base.get("_map_path"))).get_tiles().size())
	var nav_actual: int = int(base.get("_navigation_data").get_tiles().size())
	_check(nav_actual == nav_expected and nav_actual > 0, "Basisnavigation liest ihre unveraenderte Karte (%d Felder)" % nav_actual)
	base.call("set_active", false)
	base.queue_free()
	for i in 3:
		await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
