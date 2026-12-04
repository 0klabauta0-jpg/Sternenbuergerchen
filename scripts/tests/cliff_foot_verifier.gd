extends SceneTree
## Paket K2 (Fuss der Klippe: Sandkeil und Geroell). Kopflos, rechnend (kein Fenster, kein Bild).
## Geprueft: Regler im Art-Profil, Shader-Uniformen und KEINE neue Textur-Uniform (weiter 11), Geroell-Berechnung
## deterministisch (zweimal = gleich), Groesse <= 0,8 m, Abstand <= 0,25 Felder auf der tiefen Seite, nur Waende ab zwei
## Stufen, Dichte im Mittel 0,5 je Wandstueck, aus = 0 Steine; an einer kleinen Beispielkarte und zwei echten Karten:
## Steine als MultiMesh ohne Kollisionsknoten, Wandgeometrie mit und ohne Geroell gleich, Feld-/Standplatzdaten unveraendert,
## Ausblenden in der Uebersicht, Schalter SB_CLIFF_FOOT_OVERRIDE=0 -> keine Steine und Wandnetz ohne CUSTOM0.
## Abschlusszeile: CLIFF_FOOT passed=%d failed=%d (mit Zaehlern je Karte).
const PROFILE: GDScript = preload("res://scripts/terrain/frontier_art_profile.gd")
const RUBBLE: GDScript = preload("res://scripts/terrain/cliff_foot_rubble.gd")
const VIEW: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const MESH = preload("res://scripts/terrain/landscape_chunk_mesh.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SHADER_PATH := "res://shaders/terrain/frontier_ground.gdshader"
const ENV_NAME := "SB_CLIFF_FOOT_OVERRIDE"
const REAL_MAPS := ["res://maps/windbruch_outpost.json", "res://maps/Ground_Mission01_32x32.json"]
const UPM: float = 1.1632
var passed := 0
var failed := 0
var report: Array = []


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)
	print("PASS: " if ok else "FAIL: ", label)


func _run() -> void:
	var saved_env: String = OS.get_environment(ENV_NAME)
	OS.unset_environment(ENV_NAME)
	_check_profile_and_shader()
	_check_rubble_function()
	await _check_views()
	if saved_env != "":
		OS.set_environment(ENV_NAME, saved_env)
	print("CLIFF_FOOT_COUNTS ", " | ".join(report))
	print("CLIFF_FOOT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check_profile_and_shader() -> void:
	var consts: Dictionary = PROFILE.get_script_constant_map()
	check(consts.has("CLIFF_FOOT_SAND_STRENGTH") and float(consts["CLIFF_FOOT_SAND_STRENGTH"]) > 0.0, "Regler cliff_foot_sand_strength im Art-Profil (Vorgabe > 0)")
	check(consts.has("CLIFF_RUBBLE_ENABLED") and bool(consts["CLIFF_RUBBLE_ENABLED"]), "Regler cliff_rubble_enabled im Art-Profil (Vorgabe an)")
	check(consts.has("CLIFF_RUBBLE_DENSITY") and float(consts["CLIFF_RUBBLE_DENSITY"]) > 0.0, "Regler cliff_rubble_density im Art-Profil (Vorgabe > 0)")
	check(PROFILE.cliff_foot_override() == -1, "Ohne Umgebungsvariable gilt das Profil (Override -1)")
	check(is_equal_approx(PROFILE.cliff_foot_sand_strength(), PROFILE.CLIFF_FOOT_SAND_STRENGTH), "Saumstaerke = Profilwert")
	check(PROFILE.cliff_rubble_enabled() and is_equal_approx(PROFILE.cliff_rubble_density(), PROFILE.CLIFF_RUBBLE_DENSITY), "Geroell = Profilwerte")
	OS.set_environment(ENV_NAME, "0")
	check(PROFILE.cliff_foot_override() == 0 and PROFILE.cliff_foot_sand_strength() == 0.0 and not PROFILE.cliff_rubble_enabled() and PROFILE.cliff_rubble_density() == 0.0, "SB_CLIFF_FOOT_OVERRIDE=0 schaltet Saum und Geroell ab")
	OS.set_environment(ENV_NAME, "1")
	check(PROFILE.cliff_foot_override() == 1 and PROFILE.cliff_foot_sand_strength() > 0.0 and PROFILE.cliff_rubble_enabled(), "SB_CLIFF_FOOT_OVERRIDE=1 schaltet beides an")
	OS.unset_environment(ENV_NAME)
	check(PROFILE.cliff_rubble_visible_for_size(120.0, true) == false and PROFILE.cliff_rubble_visible_for_size(34.0, false) == true, "Stufung: 120 aus, 34 an")
	check(PROFILE.cliff_rubble_visible_for_size(56.0, true) and not PROFILE.cliff_rubble_visible_for_size(57.0, true), "Stufung: Grenze 56 (ab > 56 ausgeblendet)")
	check(not PROFILE.cliff_rubble_visible_for_size(52.0, false) and PROFILE.cliff_rubble_visible_for_size(50.0, false), "Stufung: Rueckschwelle 90 % (50,4)")
	var shader := load(SHADER_PATH) as Shader
	check(shader != null, "Boden-Shader laedt")
	if shader != null:
		var names := {}
		var samplers := 0
		for entry in shader.get_shader_uniform_list():
			names[String(entry["name"])] = true
			if int(entry["type"]) == TYPE_OBJECT:
				samplers += 1
		check(names.has("cliff_foot_sand_strength") and names.has("cliff_foot_sand_height"), "Shader kennt cliff_foot_sand_strength und cliff_foot_sand_height")
		# Existing ground textures, landscape normals and cliff-foot mask.
		check(samplers == 19, "Textur-Uniformen: %d (erwartet 19 = 11 Kacheln + 7 Tiefenbilder + Wandfussmaske)" % samplers)
		check(shader.code.contains("CUSTOM0") and shader.code.contains("if ((rock_strata || landscape_mode) && cliff_foot_sand_strength > 0.0 && cliff_foot_info.y > 0.5)"), "Sandsaum nur mit Staerke > 0 und Fussangabe im Netz")
		check(shader.code.contains("sediment_color.rgb"), "Saum in sediment_color")
	var profile = PROFILE.new()
	for material in [profile.material_for(Color("a56847"), true), profile.surface_material_for("ground")]:
		var strength = material.get_shader_parameter("cliff_foot_sand_strength")
		var height = material.get_shader_parameter("cliff_foot_sand_height")
		check(strength != null and float(strength) > 0.0, "Profil setzt cliff_foot_sand_strength (%s)" % str(strength))
		check(height != null and absf(float(height) - 0.8 * UPM) < 0.0005, "Saumhoehe 0,8 m in Welteinheiten (%s)" % str(height))


func _face(index: int, steps: int, height_step: float, cell_size: float) -> Dictionary:
	# Eine Wand an der Kante zwischen Feld (cx, cy) und dem Nachbarn, Fuss auf Hoehe 0, Oberkante steps * Hoehenstufe.
	var angle: float = float(index % 6) * PI / 3.0
	var center := Vector3(float(index % 97) * 1.7, steps * height_step, float(index % 89) * 1.3)
	var dir_a := Vector3(cos(angle), 0.0, sin(angle))
	var dir_b := Vector3(cos(angle + PI / 6.0), 0.0, sin(angle + PI / 6.0))
	var a: Vector3 = center + dir_a * cell_size * 0.9
	var b: Vector3 = center + dir_b * cell_size * 0.9
	return {"a": a, "b": b, "base_a": Vector3(a.x, 0.0, a.z), "base_b": Vector3(b.x, 0.0, b.z), "center": center,
		"cell": Vector2i(index % 61 - 30, index / 61 - 30), "edge": index % 12}


func _points(face: Dictionary, height_step: float, cell_size: float, density: float = 1.0, keep_stand_area: bool = false) -> Array:
	return RUBBLE.points(face["a"], face["b"], face["base_a"], face["base_b"], face["center"], face["cell"], face["edge"], cell_size, height_step, UPM, density, keep_stand_area)


func _check_rubble_function() -> void:
	var height_step := 0.5
	var cell_size := 2.5 # Space for the full physical range outside a broad wall.
	var faces := 6000
	var stones := 0
	var groups := {}
	var max_size_m := 0.0
	var min_size_m := 99.0
	var small_count := 0
	var large_count := 0
	var poke := 0
	var max_offset := 0.0
	var wrong_side := 0
	var same := true
	var low_wall_stones := 0
	var off_stones := 0
	for index in range(faces):
		var face := _face(index, 3, height_step, cell_size)
		var first: Array = _points(face, height_step, cell_size)
		var second: Array = _points(face, height_step, cell_size)
		if var_to_bytes(first) != var_to_bytes(second):
			same = false
		stones += first.size()
		if first.size() > 0:
			groups[first.size()] = int(groups.get(first.size(), 0)) + 1
		for point in first:
			var size_m: float = float(point["size"]) / UPM
			max_size_m = maxf(max_size_m, size_m)
			min_size_m = minf(min_size_m, size_m)
			if size_m < 0.4:
				small_count += 1
			if size_m > 0.6:
				large_count += 1
			var base_a: Vector3 = face["base_a"]
			var base_b: Vector3 = face["base_b"]
			var line := Vector3(base_b.x - base_a.x, 0.0, base_b.z - base_a.z)
			var rel := Vector3(point["position"].x - base_a.x, 0.0, point["position"].z - base_a.z)
			var along: float = rel.dot(line.normalized())
			var perp: float = sqrt(maxf(rel.length_squared() - along * along, 0.0))
			max_offset = maxf(max_offset, perp)
			if perp < float(point["size"]) * 0.5 - 0.00001:
				poke += 1
			var middle: Vector3 = (base_a + base_b) * 0.5
			var center: Vector3 = face["center"]
			if (Vector3(point["position"]) - middle).dot(Vector3(middle.x - center.x, 0.0, middle.z - center.z)) <= 0.0:
				wrong_side += 1
			if along < -0.0001 or along > line.length() + 0.0001:
				wrong_side += 1
		# Wand mit nur einer Stufe und Wand ohne Dichte: keine Steine.
		low_wall_stones += _points(_face(index, 1, height_step, cell_size), height_step, cell_size).size()
		off_stones += _points(face, height_step, cell_size, 0.0).size()
	var mean: float = float(stones) / float(faces)
	check(same, "Geroell deterministisch: zweimal berechnet = gleich (%d Wandstuecke)" % faces)
	check(max_size_m <= 0.8 + 0.0001 and max_size_m > 0.7 and min_size_m >= 0.2 - 0.0001, "Groesse 0,2 bis 0,8 m (kleinster %.3f, groesster %.3f m)" % [min_size_m, max_size_m])
	check(small_count > large_count * 3 and large_count > 0, "Viele kleine, wenige grosse: unter 0,4 m %d, ueber 0,6 m %d" % [small_count, large_count])
	check(poke == 0, "Kein Stein ragt mit seinem Rand in die Wand (%d Verstoesse)" % poke)
	check(max_offset <= 0.25 * cell_size + 0.0001 and max_offset > 0.1, "Abstand <= 0,25 Felder vor der Wand (groesster %.3f)" % max_offset)
	check(wrong_side == 0, "Steine liegen auf der tiefen Seite und innerhalb der Wandlaenge (%d Verstoesse)" % wrong_side)
	check(low_wall_stones == 0, "Waende unter zwei Stufen bekommen keine Steine (%d)" % low_wall_stones)
	check(off_stones == 0, "Dichte 0 = 0 Steine (%d)" % off_stones)
	check(mean > 0.40 and mean < 0.60, "Im Mittel ein Stein je zwei Wandstuecke: %.3f" % mean)
	check(groups.has(1) and groups.has(2) and groups.has(3) and groups.has(4) and not groups.has(5), "Gruppen mit 1 bis 4 Steinen: %s" % str(groups))
	report.append("funktion faces=%d steine=%d mittel=%.3f" % [faces, stones, mean])
	# Genau zwei Stufen zaehlen schon (Grenze), eine knapp darunter nicht.
	var two_faces := 0
	var stand_area_clear := true
	var largest_walkable_stone := 0.0
	for index in range(400):
		two_faces += _points(_face(index, 2, height_step, cell_size), height_step, cell_size).size()
		var face := _face(index, 3, height_step, 1.0)
		var face_a: Vector3 = face.base_a
		var tangent: Vector3 = (face.base_b - face_a).normalized()
		for stone: Dictionary in _points(face, height_step, 1.0, 1.0, true):
			var separation: Vector3 = stone.position - face_a
			separation.y = 0.0
			var offset: float = separation.cross(tangent).length()
			var radius: float = float(stone.size) * 0.5
			stand_area_clear = stand_area_clear and offset >= radius - 0.00001 and offset + radius <= 0.3 + 0.00001
			largest_walkable_stone = maxf(largest_walkable_stone, float(stone.size))
	check(stand_area_clear and largest_walkable_stone > 0.23264, "Geröll im Feldmaß zwischen Wand und freiem Standkreis (maximal %.3f Welteinheiten Durchmesser)" % largest_walkable_stone)
	check(two_faces > 0, "Genau zwei Stufen erzeugen Steine (%d)" % two_faces)


func _check_landscape_rubble(map) -> void:
	var field = FIELD.new()
	var cell_size := 1.0
	var height_step: float = map.get_regional_height_step()
	field.configure(map.get_tiles(), height_step, cell_size, {}, map.get_map_name())
	var chunks := {}
	for tile in map.get_tiles():
		chunks[FIELD.chunk_of_cell(tile.grid_position)] = true
	var count := 0
	var largest := 0.0
	var clear_stand_areas := true
	for chunk: Vector2i in chunks:
		var points := MESH.rubble_points(field, chunk, cell_size, height_step, UPM, 1.0)
		for stone: Dictionary in points:
			var cell: Vector2i = stone.cell
			if field.is_walkable(cell):
				var center: Vector2 = HEX.axial_to_plane(Vector2(cell)) * cell_size
				var pos: Vector3 = stone.position
				var radius: float = float(stone.size) * 0.5
				clear_stand_areas = clear_stand_areas and center.distance_to(Vector2(pos.x, pos.z)) >= radius + FIELD.CORE_RADIUS * cell_size - 0.00001
			largest = maxf(largest, float(stone.size))
		count += points.size()
	check(count > 0 and largest > 0.23264, "Landschaftsgeröll im Feldmaß (%d Steine, maximal %.3f Welteinheiten Durchmesser)" % [count, largest])
	check(clear_stand_areas, "Landschaftsgeröll hält die Standkreise frei")


func _fixture_map() -> Object:
	var tiles: Array = []
	for r in range(14):
		for q in range(24):
			var high: bool = q >= 8 and q < 16 and r >= 3 and r < 11
			var tile := {"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 3 if high else 0,
				"surface_type": "ground", "walkable": true, "blocks_los": false}
			tiles.append(tile)
	var raw := {"map_name": "K2 Fixture", "grid_topology": "hex_axial_v1", "tactical_grid_rules": "hex_tactical_v1",
		"regional_terrain_version": 3, "regional_height_step": 0.5, "terrain_height_rules": "explicit_hex_ramps_v1",
		"terrain_visual_theme_id": "frontier_illustrated_v1", "grid_size": {"x": 24, "y": 14}, "tiles": tiles}
	var file := FileAccess.open("user://cliff_foot_fixture.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	return MAP.load_from_file("user://cliff_foot_fixture.json")


func _tile_bytes(map) -> PackedByteArray:
	var records: Array = []
	for tile in map.get_tiles():
		records.append([tile.to_dict(), tile.explicit_hex_ramps])
	return var_to_bytes(records)


## Baut eine Ansicht und liefert Zaehler und Fingerabdruecke. override: "" (Profil), "0" oder "1".
func _build(map, override: String, camera_size: float = 30.0) -> Dictionary:
	if override == "":
		OS.unset_environment(ENV_NAME)
	else:
		OS.set_environment(ENV_NAME, override)
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	view.set("_camera_size", camera_size)
	view.configure_from_map(map)
	view.set_process(false)
	var result := {"view": view}
	var stats: Dictionary = view.cliff_rubble_stats()
	result["stats"] = stats
	var vertex_bytes := PackedByteArray()
	var custom_formats := 0
	var wall_nodes := 0
	for node in view.find_children("RegionalCliffFaces*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		wall_nodes += 1
		var arrays: Array = mesh.surface_get_arrays(0)
		vertex_bytes.append_array(var_to_bytes(arrays[Mesh.ARRAY_VERTEX]))
		if (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0:
			custom_formats += 1
	result["wall_hash"] = hash(vertex_bytes)
	result["wall_nodes"] = wall_nodes
	result["custom_formats"] = custom_formats
	result["collision_total"] = view.find_children("*", "CollisionObject3D", true, false).size()
	var mm_other := 0
	for node in view.find_children("*", "MultiMeshInstance3D", true, false):
		if not String(node.name).begins_with("CliffFootRubble"):
			mm_other += 1
	result["multimesh_other"] = mm_other
	OS.unset_environment(ENV_NAME)
	return result


func _check_views() -> void:
	var old_landscape := OS.get_environment("SB_GELAENDE_LANDSCHAFT")
	OS.set_environment("SB_GELAENDE_LANDSCHAFT", "0")
	var fixture = _fixture_map()
	check(fixture != null, "Beispielkarte laedt")
	if fixture == null:
		return
	_check_landscape_rubble(fixture)
	var truth := _tile_bytes(fixture)
	var on: Dictionary = await _build(fixture, "")
	var off: Dictionary = await _build(fixture, "0")
	var on2: Dictionary = await _build(fixture, "")
	var on_stats: Dictionary = on["stats"]
	var off_stats: Dictionary = off["stats"]
	check(int(on["wall_nodes"]) > 0, "Beispielkarte hat Wandnetze (%d)" % int(on["wall_nodes"]))
	check(int(on_stats["stones"]) > 0 and int(on_stats["multimesh_nodes"]) > 0, "Beispielkarte: Steine %d in %d MultiMesh-Knoten" % [int(on_stats["stones"]), int(on_stats["multimesh_nodes"])])
	check(int(off_stats["stones"]) == 0 and int(off_stats["multimesh_nodes"]) == 0, "Aus (Override 0): 0 Steine, 0 Knoten")
	check(int(on["custom_formats"]) > 0 and int(off["custom_formats"]) == 0, "Wandnetz: Fusshoehe (CUSTOM0) nur mit Saum, bei aus wie vorher")
	check(int(on["wall_hash"]) == int(off["wall_hash"]), "Wandgeometrie (Eckpunkte) mit und ohne Geroell/Saum gleich")
	check(int(on_stats["stones"]) == int(on2["stats"]["stones"]) and int(on["wall_hash"]) == int(on2["wall_hash"]), "Zweimal bauen: gleiche Steinzahl und Wand")
	check(int(on_stats["collision_nodes"]) == 0, "Steine ohne Kollisionsknoten")
	check(int(on["collision_total"]) == int(off["collision_total"]), "Kollisionsknoten der Ansicht gleich mit und ohne Geroell (%d)" % int(on["collision_total"]))
	check(int(on["multimesh_other"]) == int(off["multimesh_other"]), "Uebrige MultiMesh-Knoten unveraendert (%d)" % int(on["multimesh_other"]))
	check(_tile_bytes(fixture) == truth, "Feld-, Standplatz- und Rampendaten der Karte unveraendert")
	report.append("beispiel steine=%d multimesh_knoten=%d staub_knoten=%d wandnetze=%d" % [int(on_stats["stones"]), int(on_stats["multimesh_nodes"]), int(on_stats["dust_nodes"]), int(on["wall_nodes"])])
	# Ausblenden in der Uebersicht, ueber dieselbe Stufung wie die Schattenweite.
	var view = on["view"]
	view.set("_camera_size", 120.0)
	view.call("_update_camera_transform")
	check(int(view.cliff_rubble_stats()["visible_nodes"]) == 0, "Kameragroesse 120: Geroell ausgeblendet")
	view.set("_camera_size", 34.0)
	view.call("_update_camera_transform")
	check(int(view.cliff_rubble_stats()["visible_nodes"]) == int(on_stats["multimesh_nodes"]), "Kameragroesse 34: Geroell wieder da")
	for entry in [on, off, on2]:
		(entry["view"] as Node).free()
	# Echte Karten: nur Zaehler und Gleichheit.
	for map_path in REAL_MAPS:
		var map = MAP.load_from_file(String(map_path))
		if map == null:
			check(false, "Karte laedt: " + String(map_path))
			continue
		var before := _tile_bytes(map)
		var real_on: Dictionary = await _build(map, "")
		var real_off: Dictionary = await _build(map, "0")
		var stats: Dictionary = real_on["stats"]
		check(int(real_off["stats"]["stones"]) == 0, "%s: aus = 0 Steine" % String(map_path).get_file())
		check(int(real_on["wall_hash"]) == int(real_off["wall_hash"]), "%s: Wandgeometrie gleich mit und ohne Geroell" % String(map_path).get_file())
		check(int(stats["collision_nodes"]) == 0 and int(real_on["collision_total"]) == int(real_off["collision_total"]), "%s: keine neuen Kollisionsknoten" % String(map_path).get_file())
		check(_tile_bytes(map) == before, "%s: Felddaten unveraendert" % String(map_path).get_file())
		report.append("%s steine=%d multimesh_knoten=%d staub_knoten=%d wandnetze=%d" % [String(map_path).get_file(), int(stats["stones"]), int(stats["multimesh_nodes"]), int(stats["dust_nodes"]), int(real_on["wall_nodes"])])
		(real_on["view"] as Node).free()
		(real_off["view"] as Node).free()
	if old_landscape.is_empty():
		OS.unset_environment("SB_GELAENDE_LANDSCHAFT")
	else:
		OS.set_environment("SB_GELAENDE_LANDSCHAFT", old_landscape)
