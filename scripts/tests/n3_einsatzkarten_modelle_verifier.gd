extends SceneTree
## N3 (29.11.2026): Altbestand auf den Einsatzkarten durch die neuen Tripo-Modelle ersetzt.
## Prueft je umgestellter Karte (nur place_presentation; Felder unveraendert):
##  1. kein altes Modell mehr (Liste OLD_PATHS) in Requisiten und Gebaeuden,
##  2. jedes Modell der Karte laedt (Szene instanziierbar),
##  3. gesperrte Felder und Sichtsperre gleich wie vorher (Zahl je Karte, gezaehlt vor dem Umbau),
##  4. Bergung / Handel / Terminal liegen am neuen Modell (Abstand Marke bzw. Fundstelle zum Modell),
##  5. jedes neue Modell hat den Staub-Shader (Darstellung wie im Spiel, place_reference_dressing.gd),
##  6. jedes neue Modell sitzt auf der Landschaft (Hoehe = Standhoehe des Feldes, hoechstens leicht eingesunken),
##  7. Massstab (Huellquader in der Ebene, also mit Drehung): Satellit 4 bis 11 m, Wrack 15 bis 35 m lang (Figur 1,8 m = 0,5235 Einheiten, 0,2908 je Meter).
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const DUST = preload("res://scripts/terrain/frontier_model_dust.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const U := 0.2908
const OLD_PATHS := [
	"res://Assets/curated/absturz_kit_20261114/ab_satellite_wreck.glb",
	"res://Assets/curated/absturz_kit_20261114/ab_furrow_berm.glb",
	"res://Assets/curated/absturz_kit_20261114/ab_freighter_hull.glb",
	"res://Assets/curated/absturz_kit_20261114/ab_debris_small.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_container_stack.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_container_petrol.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_container_orange.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_crate_cluster.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_barrel_cluster.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_power_unit.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_hull_hab_long.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_wreck_wing.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_wreck_engine.glb",
	"res://Assets/curated/frontier_illustrated_20261101/structures_pass04/utility_fuel_01.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_container_hall.glb",
	"res://Assets/curated/windbruch_kit_20261114/wb_comm_dish.glb",
	"res://scenes/terrain/frontier_hall_exterior.tscn",
	"res://scenes/terrain/frontier_habitat_exterior.tscn",
	"res://Assets/curated/freihafen_kit_20261114/fh_warehouse.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_office.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_workshop.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_container_row_a.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_container_row_b.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_pallet_stack.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_tank_pair.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_radio_mast.glb",
	"res://Assets/curated/freihafen_kit_20261114/fh_yard_lamp.glb",
	# oben offene Schnittmodelle der Heimatbasis: auf Einsatzkarten nur die *_geschlossen.glb (Dach)
	"res://art/tripo_models_20261124/basis_lager_werkstatt_01.glb",
	"res://art/tripo_models_20261124/basis_home_pod_4k_01.glb",
]
## Neue Modelle (Tripo). Nur diese muessen Staub haben und auf dem Boden sitzen.
const NEW_PREFIXES := [
	"res://Assets/curated/satellit_20261129/", "res://Assets/curated/wrack_20261129/", "res://Assets/curated/felsen_20261129/",
	"res://Assets/curated/paket01_requisiten_20261128/", "res://Assets/curated/frachtcontainer_20261128/", "res://art/tripo_models_20261124/",
]
## Je Karte: Feldzahlen vor dem Umbau (gezaehlt aus der Karte vor N3) und Funktionen am neuen Modell.
const MAPS := {
	"res://maps/satellite_crash_site.json": {
		# A4 (29.11., Bjoern 13:35): Terrassen-Massive sperren Halde und Wandkrone (vor A4: 535 / 8213; nach N3 unveraendert gemessen)
		"blocked": 7323, "los": 14078,
		"functions": [
			{"label": "Satellitendaten bergen am neuen Satelliten", "marker": "satellite_data", "asset": "sat_wreck", "max": 3.0},
			{"label": "Haendler am neuen Lager", "marker": "trade_service", "structure_hall": true, "max": 5.0},
			{"label": "Transporterwrack bergen am neuen Wrack", "resource": ["satellite_crash", "freighter_wreck_01"], "asset": "freighter_hull", "max": 8.0},
		],
		"sizes": [{"asset": "sat_wreck", "min_m": 4.0, "max_m": 11.0}, {"asset": "freighter_hull", "min_m": 15.0, "max_m": 35.0}],
	},
	"res://maps/windbruch_outpost.json": {
		"blocked": 1401, "los": 1363,
		"functions": [{"label": "Chip bergen an den neuen Kisten", "marker": "outpost_chip", "any_new": true, "max": 2.0}],
	},
	"res://maps/trade_outpost.json": {
		"blocked": 861, "los": 8476,
		"functions": [
			{"label": "Haendler an der neuen Handelshalle", "marker": "trade_service", "structure_hall": true, "max": 6.5},
			{"label": "Kiste bergen an neuen Modellen", "marker": "recover_crate", "any_new": true, "max": 3.0},
		],
	},
	"res://maps/fortified_outpost.json": {
		"blocked": 2841, "los": 7271,
		"functions": [{"label": "Chip bergen am neuen Aussenposten-Lager", "marker": "outpost_chip", "structure_hall": true, "max": 6.0}],
	},
	"res://maps/Ground_Mission02_128x128.json": {
		"blocked": 844, "los": 825,
		"functions": [{"label": "Verteidiger-Stellung an neuen Containern", "marker": "spawn_enemy_defense", "any_new": true, "max": 4.5}],
	},
}
var failed := 0
var passed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _is_new(path: String) -> bool:
	for prefix: String in NEW_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false


func _plane_of_marker(data: Dictionary, marker_id: String) -> Vector2:
	var marker: Dictionary = Dictionary(data.markers).get(marker_id, {})
	var origin: Dictionary = data.grid_origin
	var tile: Dictionary = data.tile_size
	var a: float = (float(marker.get("x", 0.0)) - float(origin.x)) / float(tile.half_width)
	var b: float = (float(marker.get("y", 0.0)) - float(origin.y)) / float(tile.half_height)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


func _bounds(node: Node3D) -> AABB:
	return DRESSING.mesh_bounds(node, node.get_parent() as Node3D)


func _has_dust(node: Node) -> bool:
	for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			if DUST.is_dust_material(mesh_instance.get_surface_override_material(surface)):
				return true
	return false


func _run() -> void:
	var resources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/location_resources.json"))
	for map_path: String in MAPS.keys():
		var spec: Dictionary = MAPS[map_path]
		var name := map_path.get_file().get_basename()
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map_path))
		var pres: Dictionary = data.get("place_presentation", {})
		var props: Array = pres.get("props", [])
		var structures: Array = pres.get("structures", [])
		# 1. keine alten Modelle
		var old_left: PackedStringArray = []
		for prop: Dictionary in props:
			if String(prop.get("path", "")) in OLD_PATHS:
				old_left.append(String(prop.get("asset", "")) + " " + String(prop.path).get_file())
		for structure: Dictionary in structures:
			if String(structure.get("model", "")) in OLD_PATHS:
				old_left.append(String(structure.get("id", "")) + " " + String(structure.model).get_file())
		check(old_left.is_empty(), "%s: kein altes Modell mehr (%s)" % [name, ", ".join(old_left)])
		# 2. jedes Modell laedt
		var paths: Dictionary = {}
		for prop: Dictionary in props:
			paths[String(prop.get("path", ""))] = true
		for structure: Dictionary in structures:
			if not String(structure.get("model", "")).is_empty():
				paths[String(structure.model)] = true
		var broken: PackedStringArray = []
		for path: String in paths.keys():
			var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
			var node: Node = scene.instantiate() if scene != null else null
			if node == null:
				broken.append(path)
			else:
				node.free()
		check(broken.is_empty() and paths.size() > 0, "%s: alle %d Modelle laden (%s)" % [name, paths.size(), ", ".join(broken)])
		# 3. Felder gleich wie vorher
		var blocked := 0
		var los := 0
		var height_of: Dictionary = {}
		var old_tiles := 0  # Kenney-Felsen (spacekit_rock_large_a) als Feldobjekt -> felsen_brockenfeld_01
		for tile: Dictionary in data.tiles:
			if String(tile.get("object_type_id", "")) == "spacekit_rock_large_a":
				old_tiles += 1
			if not bool(tile.walkable):
				blocked += 1
			if bool(tile.blocks_los):
				los += 1
			height_of[Vector2i(int(tile.grid_position.x), int(tile.grid_position.y))] = float(tile.height_level) + (0.5 if int(tile.get("ramp_direction", -1)) >= 0 else 0.0)
		check(old_tiles == 0, "%s: keine Kenney-Felsen mehr als Feldobjekt (%d)" % [name, old_tiles])
		check(blocked == int(spec.blocked), "%s: gesperrte Felder %d (vorher %d)" % [name, blocked, int(spec.blocked)])
		check(los == int(spec.los), "%s: Sichtsperre-Felder %d (vorher %d)" % [name, los, int(spec.los)])
		# 4. Funktionen am neuen Modell
		for fn: Dictionary in spec.functions:
			var target := Vector2(INF, INF)
			if fn.has("marker"):
				target = _plane_of_marker(data, String(fn.marker))
			elif fn.has("resource"):
				var site: Dictionary = Dictionary(resources.get(String(fn.resource[0]), {})).get(String(fn.resource[1]), {})
				target = HEX.axial_to_plane(Vector2(float(site.grid[0]), float(site.grid[1]))) if not site.is_empty() else target
			var best := INF
			var model_ok := false
			if bool(fn.get("structure_hall", false)):
				for structure: Dictionary in structures:
					if bool(structure.get("hall", false)):
						best = minf(best, Vector2(float(structure.center[0]), float(structure.center[1])).distance_to(target))
						model_ok = _is_new(String(structure.get("model", "")))
			else:
				for prop: Dictionary in props:
					if (bool(fn.get("any_new", false)) and _is_new(String(prop.get("path", "")))) or String(prop.get("asset", "")) == String(fn.get("asset", "")):
						best = minf(best, Vector2(float(prop.center[0]), float(prop.center[1])).distance_to(target))
						model_ok = _is_new(String(prop.get("path", "")))
			check(model_ok and best <= float(fn.max), "%s: %s (Abstand %.2f, hoechstens %.1f, neues Modell %s)" % [name, String(fn.label), best, float(fn.max), str(model_ok)])
		# 5.-7. wie im Spiel aufbauen
		var stage := Node3D.new()
		root.add_child(stage)
		pres["height_step"] = float(data.get("regional_height_step", 0.5))
		var built: Dictionary = DRESSING.build(stage, pres)
		var dressing: Node3D = built.root
		var new_count := 0
		var no_dust: PackedStringArray = []
		var not_seated: PackedStringArray = []
		var step: float = float(data.get("regional_height_step", 0.5))
		var by_asset: Dictionary = {}
		var stacked: Array = []  # Requisiten mit "stacked": true stehen auf einer anderen (Containerstapel)
		for prop: Dictionary in props:
			if bool(prop.get("stacked", false)):
				stacked.append(Vector2(float(prop.center[0]), float(prop.center[1])))
		for child in dressing.get_children():
			var path: String = String(child.scene_file_path)
			if path.is_empty() or not _is_new(path):
				continue
			new_count += 1
			if not _has_dust(child):
				no_dust.append(String(child.name) + " " + path.get_file())
			var position: Vector3 = (child as Node3D).position
			var axial: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(position.x, position.z)))
			var ground: float = float(height_of.get(axial, 0.0)) * step
			var on_stack := false
			for point: Vector2 in stacked:
				on_stack = on_stack or point.distance_to(Vector2(position.x, position.z)) < 0.01
			if on_stack:
				ground += 2.6 * U
			# +0,15: Requisiten auf Landedeck oder Vorfeldplatte (PAD_DECK_TOP 0,12, Platte 0,09) stehen auf dem Deck
			if position.y > ground + 0.15 or position.y < ground - 0.45:
				not_seated.append("%s %s y=%.2f Boden=%.2f" % [child.name, path.get_file(), position.y, ground])
			by_asset[child] = path
		check(new_count > 0 and no_dust.is_empty(), "%s: %d neue Modelle, alle mit Staub (%s)" % [name, new_count, ", ".join(no_dust)])
		check(not_seated.is_empty(), "%s: neue Modelle sitzen auf der Landschaft (%s)" % [name, "; ".join(not_seated)])
		for size: Dictionary in spec.get("sizes", []):
			var longest := 0.0
			for child in dressing.get_children():
				var path: String = String(child.scene_file_path)
				for prop: Dictionary in props:
					if String(prop.get("asset", "")) == String(size.asset) and String(prop.get("path", "")) == path and Vector2(float(prop.center[0]), float(prop.center[1])).distance_to(Vector2((child as Node3D).position.x, (child as Node3D).position.z)) < 0.01:
						var box: AABB = _bounds(child as Node3D)
						longest = maxf(longest, maxf(box.size.x, box.size.z) / U)
			check(longest >= float(size.min_m) and longest <= float(size.max_m), "%s: %s wirkt %.1f m (soll %.0f bis %.0f m)" % [name, String(size.asset), longest, float(size.min_m), float(size.max_m)])
		stage.free()
	await process_frame
	print("N3_EINSATZKARTEN passed=", passed, " failed=", failed)
	quit(1 if failed else 0)
