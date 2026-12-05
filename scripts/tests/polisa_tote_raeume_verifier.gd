extends SceneTree
## Polisar: die Fuellung der toten Flaechen ist vorhanden, klein, ohne Kollision
## und steht auf keinem begehbaren Hex der aktiven Karte.
## Task: docs/tasks/POLISA_TOTE_RAEUME_2026_12_05.md
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const ACTIVE_MAP := "res://maps/polisa_station.json"
const ORIGIN := Vector2(0, -70)
## Hexzentrum muss mindestens diesen Abstand zum Fussabdruck eines Fuellteils haben.
const CLEARANCE := .35
const MAX_INSTANCES := 80
const MAX_DRAW_NODES := 14

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _run() -> void:
	var map: TerrainMapData = MAP.load_from_file(ACTIVE_MAP)
	_check(map != null and not map.has_load_issue(), "Active Polisar map loads")
	if map == null:
		_finish()
		return
	var path: String = map.get_place_presentation().props[0].path
	var station: Node3D = load(path).instantiate()
	root.add_child(station)
	await process_frame
	var filler := station.get_node_or_null("PolisarDeadSpaceFiller") as Node3D
	_check(filler != null, "Active station scene builds the dead-space filler")
	_check(station.has_node("PolisarModel/PolisarTripoProductionLobby"), "Station still builds its lobby and assembly")
	if filler == null:
		_finish()
		return
	_check(not station.has_node("PolisarModel/PolisarDeadSpaceFiller"),
		"Filler stays outside PolisarModel, so model-based floor/sight probes are unchanged")
	var metrics: Dictionary = filler.metrics()
	print("FILLER METRICS ", metrics)
	_check(int(metrics.instances) > 0 and int(metrics.instances) <= MAX_INSTANCES,
		"Few filler instances (%d <= %d)" % [metrics.instances, MAX_INSTANCES])
	_check(int(metrics.draw_nodes) <= MAX_DRAW_NODES, "Few draw nodes (%d <= %d)" % [metrics.draw_nodes, MAX_DRAW_NODES])
	_check(int(metrics.collision_nodes) == 0, "Filler has no collision bodies")
	var shadows := 0
	for node: GeometryInstance3D in filler.find_children("*", "GeometryInstance3D", true, false):
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: shadows += 1
	_check(shadows == 0, "Filler casts no shadows")
	var footprints := _footprints(filler)
	_check(footprints.size() == int(metrics.instances), "Every filler instance has a measured footprint")
	var walkable := 0
	var hits: Array[String] = []
	for tile: TerrainTileData in map.get_tiles():
		if not tile.walkable:
			continue
		walkable += 1
		var plane := HEX.axial_to_plane(Vector2(tile.grid_position)) - ORIGIN
		for entry: Array in footprints:
			var rect: Rect2 = entry[1]
			if rect.grow(CLEARANCE).has_point(plane):
				hits.append("%s@%s plane=%s rect=%s" % [entry[0], tile.grid_position, plane, rect])
				break
	_check(walkable > 3000 and hits.is_empty(),
		"No filler footprint touches any of %d walkable hexes (hits: %s)" % [walkable, hits.slice(0, 8)])
	station.free()
	_finish()


## XZ-Fussabdruck je Instanz (MultiMesh-Instanzen und Requisitenmeshes).
func _footprints(filler: Node3D) -> Array:
	var result := []
	for node: GeometryInstance3D in filler.find_children("*", "GeometryInstance3D", true, false):
		if node is MultiMeshInstance3D:
			var multimesh := (node as MultiMeshInstance3D).multimesh
			var local := multimesh.mesh.get_aabb()
			# Headless liefert get_instance_transform() nur Identitaet; der Filler legt die Werte ab.
			var transforms: Array = node.get_meta("instance_transforms", [])
			for i in multimesh.instance_count:
				var placed: Transform3D = transforms[i] if i < transforms.size() else multimesh.get_instance_transform(i)
				result.append([String(node.name), _flat(node.global_transform * placed * local)])
		elif node is MeshInstance3D:
			result.append([String(node.get_parent().name), _flat(node.global_transform * (node as MeshInstance3D).get_aabb())])
	return result


func _flat(box: AABB) -> Rect2:
	return Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
