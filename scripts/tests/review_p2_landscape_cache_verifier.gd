extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const CACHE = preload("res://scripts/terrain/terrain_chunk_resource_cache.gd")
var passed := 0
var failed := 0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print("PASS " if value else "FAIL ", label)
func context(map_id: String) -> Dictionary:
	return {"map_id":map_id, "terrain_revision":"terrain", "art_revision":"art", "grid_revision":"grid"}
func payload(res: int) -> Dictionary:
	var side := 8 * res + 1
	var count := side * side
	var vertices := PackedVector3Array(); vertices.resize(count)
	var normals := PackedVector3Array(); normals.resize(count)
	var colors := PackedColorArray(); colors.resize(count)
	var custom := PackedFloat32Array(); custom.resize(count * 4)
	var indices := PackedInt32Array(); indices.resize((side - 1) * (side - 1) * 6)
	var heights := PackedFloat32Array(); heights.resize((side + 2) * (side + 2))
	return {"res":res, "vertices":vertices, "normals":normals, "colors":colors, "custom":custom, "indices":indices, "heights":heights, "stride":side + 2, "triangles":indices.size() / 3, "usec":0, "wall":false}
func run() -> void:
	var cache = CACHE.new()
	if not cache.has_method("store_prepared_landscape") or not cache.has_method("take_prepared_landscape"):
		check(false, "Besitzer unterstuetzt budgetierte Chunk-/LOD-Arrayuebergabe")
		print("REVIEW_P2_LANDSCAPE_CACHE passed=%d failed=%d" % [passed, failed]); quit(1); return
	var chunk := Vector2i(1,2)
	check(cache.begin_map(context("map1"), [chunk], 200000).ok, "gueltiger Kartenkontext")
	var data := payload(4)
	var foreign_node := Node.new()
	data["unexpected"] = foreign_node
	check(cache.store_prepared_landscape(chunk, false, "field1", data).ok, "passende Arrays speichern")
	check(not cache.store_prepared_landscape(Vector2i(9,9), false, "field1", data).ok, "fremdes Chunk abgelehnt")
	check(cache.take_prepared_landscape(chunk, true, "field1").is_empty(), "anderes LOD liefert keinen Treffer")
	check(cache.take_prepared_landscape(chunk, false, "field2").is_empty(), "abweichende Feldparameter liefern keinen Treffer")
	data.vertices[0] = Vector3.ONE
	var got: Dictionary = cache.take_prepared_landscape(chunk, false, "field1")
	check(int(got.get("res",0)) == 4 and got.vertices[0] == Vector3.ZERO and not got.has("unexpected"), "passendes Chunk einmalig, isoliert und ohne fremde Knoten uebernommen")
	foreign_node.free()
	check(cache.take_prepared_landscape(chunk, false, "field1").is_empty(), "uebernommenes Ergebnis nicht erneut entnehmbar")
	check(cache.store_prepared_landscape(chunk, false, "field1", payload(4)).ok, "erneutes Speichern")
	check(cache.begin_map(context("map2"), [chunk], 200000).ok and cache.take_prepared_landscape(chunk, false, "field1").is_empty(), "Kartenwechsel invalidiert Ergebnis")
	var big := payload(8)
	check(not cache.store_prepared_landscape(chunk, true, "field1", big).ok and cache.take_prepared_landscape(chunk, true, "field1").is_empty(), "Budgetgrenze faellt ohne Treffer zurueck")
	cache.clear()
	check(cache.take_prepared_landscape(chunk, false, "field1").is_empty(), "Abbruch/clear entfernt Daten")
	check(cache.begin_map(context("map3"), [chunk], 120000).ok and cache.store_prepared_landscape(chunk, false, "field1", payload(4)).ok, "optionale Arrays passen zunaechst ins Budget")
	var node := Node3D.new()
	var mesh_node := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array()
	verts.resize(3000)
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh_node.mesh = mesh
	node.add_child(mesh_node)
	var captured: Dictionary = cache.capture_chunk(chunk, node)
	check(captured.get("ok", false) and not cache.has_prepared_landscape(chunk, false, "field1"), "statisches Chunk verdraengt optionale Arrays bei Budgetdruck")
	node.free()
	print("REVIEW_P2_LANDSCAPE_CACHE passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)
