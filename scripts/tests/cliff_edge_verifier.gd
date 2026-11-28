extends SceneTree
## Paket K3 (gebrochene Oberkante der Klippen). Kopflos, rechnend (kein Fenster, kein Bild).
## Geprueft: Regler im Art-Profil und SB_CLIFF_EDGE_OVERRIDE; Bruchflaeche: hoechstens 6 Zusatzdreiecke je Wandstueck,
## nur bei jedem dritten Schluessel, nur ab zwei Stufen, nur mit detail=true, deterministisch (zweimal = gleich), Groesse
## 0,15-0,35 m vor der Wand und hoechstens 0,8 m tief, Wandflaechen-Eckpunkte unveraendert (aus = Hash gleich wie ohne Parameter,
## an = die bisherigen Eckpunkte stehen unveraendert vorn); an einer Beispielkarte und zwei echten Karten: Netz aus = Hash gleich,
## aus ist Teilmenge von an, keine Kollisionsknoten, Feld-/Rampendaten unveraendert.
## Abschlusszeile: CLIFF_EDGE passed=%d failed=%d (mit Zaehlern).
const PROFILE: GDScript = preload("res://scripts/terrain/frontier_art_profile.gd")
const FRACTURE: GDScript = preload("res://scripts/terrain/regional_cliff_fracture.gd")
const VIEW: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const ENV_NAME := "SB_CLIFF_EDGE_OVERRIDE"
const REAL_MAPS := ["res://maps/windbruch_outpost.json", "res://maps/satellite_crash_site.json"]
const UPM: float = 0.2908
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
	_check_profile()
	_check_fracture()
	await _check_views()
	if saved_env != "":
		OS.set_environment(ENV_NAME, saved_env)
	print("CLIFF_EDGE_COUNTS ", " | ".join(report))
	print("CLIFF_EDGE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check_profile() -> void:
	var consts: Dictionary = PROFILE.get_script_constant_map()
	check(consts.has("CLIFF_EDGE_BREAK_ENABLED") and bool(consts["CLIFF_EDGE_BREAK_ENABLED"]), "Regler cliff_edge_break_enabled im Art-Profil (Vorgabe an)")
	check(PROFILE.cliff_edge_override() == -1 and PROFILE.cliff_edge_break_enabled(), "Ohne Umgebungsvariable gilt das Profil (an)")
	OS.set_environment(ENV_NAME, "0")
	check(PROFILE.cliff_edge_override() == 0 and not PROFILE.cliff_edge_break_enabled(), "SB_CLIFF_EDGE_OVERRIDE=0 schaltet den Kantenbruch ab")
	OS.set_environment(ENV_NAME, "1")
	check(PROFILE.cliff_edge_override() == 1 and PROFILE.cliff_edge_break_enabled(), "SB_CLIFF_EDGE_OVERRIDE=1 schaltet ihn an")
	OS.unset_environment(ENV_NAME)


## Baut eine Bruchflaeche und liefert {tris, vertices}. steps: Wandhoehe in Hoehenstufen.
func _face(index: int, steps: float, step: float, cell_size: float, detail: bool, edge_break: Vector2, use_param: bool = true) -> Dictionary:
	var angle: float = float(index % 6) * PI / 3.0
	var center := Vector3(float(index % 97) * 1.7, steps * step, float(index % 89) * 1.3)
	var a: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * cell_size * 0.5
	var b: Vector3 = center + Vector3(cos(angle + PI / 3.0), 0.0, sin(angle + PI / 3.0)) * cell_size * 0.5
	var base_a := Vector3(a.x, 0.0, a.z)
	var base_b := Vector3(b.x, 0.0, b.z)
	var seed: int = (index % 61 - 30) * 73856093 ^ ((index / 3) % 59 - 30) * 19349663 ^ ((index / 7) % 12) * 83492791
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris: int
	if use_param:
		tris = FRACTURE.append_face(surface, a, b, base_a, base_b, seed, cell_size, true, detail, edge_break)
	else:
		tris = FRACTURE.append_face(surface, a, b, base_a, base_b, seed, cell_size, true, detail)
	var mesh: ArrayMesh = surface.commit()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	if mesh.get_surface_count() > 0:
		var arrays: Array = mesh.surface_get_arrays(0)
		verts = arrays[Mesh.ARRAY_VERTEX]
		normals = arrays[Mesh.ARRAY_NORMAL]
	var outward := Vector3(b.z - a.z, 0.0, -(b.x - a.x)).normalized()
	return {"tris": tris, "verts": verts, "normals": normals, "a": a, "b": b, "outward": outward, "key": absi(seed)}


func _check_fracture() -> void:
	var step := 0.5
	var cell_size := 1.0
	var on := Vector2(step, UPM)
	var faces := 4000
	var max_extra := 0
	var extra_pieces := 0
	var wrong_gate := 0
	var low_extra := 0
	var coarse_extra := 0
	var nondeterministic := 0
	var off_hash_diff := 0
	var prefix_diff := 0
	var max_out_m := 0.0
	var max_drop_m := 0.0
	var min_out_m := 99.0
	var bad_normal := 0
	var kinds := {}
	for index in range(faces):
		var base: Dictionary = _face(index, 3.0, step, cell_size, true, on, false)
		var off: Dictionary = _face(index, 3.0, step, cell_size, true, Vector2.ZERO)
		var with_edge: Dictionary = _face(index, 3.0, step, cell_size, true, on)
		var again: Dictionary = _face(index, 3.0, step, cell_size, true, on)
		if var_to_bytes(with_edge["verts"]) != var_to_bytes(again["verts"]):
			nondeterministic += 1
		if var_to_bytes(base["verts"]) != var_to_bytes(off["verts"]) or int(base["tris"]) != int(off["tris"]):
			off_hash_diff += 1
		var extra: int = int(with_edge["tris"]) - int(off["tris"])
		max_extra = maxi(max_extra, extra)
		if extra > 0:
			extra_pieces += 1
			kinds[extra] = int(kinds.get(extra, 0)) + 1
			if int(with_edge["key"]) % 3 != 0:
				wrong_gate += 1
		elif int(with_edge["key"]) % 3 == 0 and int(off["tris"]) > 4:
			wrong_gate += 1
		# Die bisherigen Eckpunkte stehen unveraendert vorn, die Zusatzpunkte danach.
		var off_verts: PackedVector3Array = off["verts"]
		var on_verts: PackedVector3Array = with_edge["verts"]
		if on_verts.size() != off_verts.size() + extra * 3 or on_verts.slice(0, off_verts.size()) != off_verts:
			prefix_diff += 1
		var outward: Vector3 = with_edge["outward"]
		var a: Vector3 = with_edge["a"]
		var b: Vector3 = with_edge["b"]
		var on_normals: PackedVector3Array = with_edge["normals"]
		for vi in range(off_verts.size(), on_verts.size()):
			var rel: Vector3 = on_verts[vi] - a
			var front: float = rel.dot(outward)
			max_out_m = maxf(max_out_m, front / UPM)
			min_out_m = minf(min_out_m, front / UPM)
			var edge_y: float = lerpf(a.y, b.y, clampf(Vector3(rel.x, 0.0, rel.z).dot((b - a).normalized()) / maxf((b - a).length(), 0.0001), 0.0, 1.0))
			max_drop_m = maxf(max_drop_m, (edge_y - on_verts[vi].y) / UPM)
			if absf(on_normals[vi].length() - 1.0) > 0.001:
				bad_normal += 1
		# Wand unter zwei Stufen, ohne detail, und ohne Parameter: keine Zusatzdreiecke.
		var low: Dictionary = _face(index, 1.9, step, cell_size, true, on)
		var low_off: Dictionary = _face(index, 1.9, step, cell_size, true, Vector2.ZERO)
		low_extra += int(low["tris"]) - int(low_off["tris"])
		var coarse: Dictionary = _face(index, 3.0, step, cell_size, false, on)
		var coarse_off: Dictionary = _face(index, 3.0, step, cell_size, false, Vector2.ZERO)
		coarse_extra += int(coarse["tris"]) - int(coarse_off["tris"])
		if int(coarse_off["tris"]) != 4 and int(coarse_off["tris"]) < 4:
			coarse_extra += 1000
	var share: float = float(extra_pieces) / float(faces)
	check(max_extra <= 6 and max_extra >= 3, "Hoechstens 6 Zusatzdreiecke je Wandstueck (groesster Wert %d)" % max_extra)
	check(kinds.has(3) and kinds.has(6) and kinds.size() == 2, "Ein Block = 3, zwei Bloecke = 6 Dreiecke: %s" % str(kinds))
	check(wrong_gate == 0, "Zusatzdreiecke nur bei Schluessel durch 3 teilbar, und dort immer (%d Verstoesse)" % wrong_gate)
	check(share > 0.28 and share < 0.38, "Jedes dritte Stueck: %.3f" % share)
	check(low_extra == 0, "Waende unter zwei Stufen bekommen keine Zusatzdreiecke (%d)" % low_extra)
	check(coarse_extra == 0, "Ohne detail (grosse Karten) bleibt es bei 4 Dreiecken (%d)" % coarse_extra)
	check(nondeterministic == 0, "Deterministisch: zweimal gebaut = gleiche Eckpunkte (%d Abweichungen)" % nondeterministic)
	check(off_hash_diff == 0, "Aus (Parameter null) = Eckpunkte und Dreieckszahl wie ohne Parameter (%d Abweichungen)" % off_hash_diff)
	check(prefix_diff == 0, "Wandflaechen-Eckpunkte unveraendert, Zusatzpunkte nur hinten angehaengt (%d Abweichungen)" % prefix_diff)
	check(max_out_m <= 0.35 + 0.001 and min_out_m >= -0.21 - 0.001 and max_out_m >= 0.15, "Block ragt 0,15 bis 0,35 m vor die Wand (vorn %.3f, hinten %.3f m)" % [max_out_m, min_out_m])
	check(max_drop_m <= 0.8 + 0.001 and max_drop_m >= 0.3, "Block reicht hoechstens 0,8 m unter die Kante (%.3f m)" % max_drop_m)
	check(bad_normal == 0, "Normalen der Zusatzdreiecke sind gueltig (%d)" % bad_normal)
	report.append("funktion faces=%d stuecke_mit_bloecken=%d anteil=%.3f max_extra=%d" % [faces, extra_pieces, share, max_extra])


func _fixture_map() -> Object:
	var tiles: Array = []
	for r in range(14):
		for q in range(24):
			var high: bool = q >= 8 and q < 16 and r >= 3 and r < 11
			var tile := {"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 3 if high else 0,
				"surface_type": "ground", "walkable": true, "blocks_los": false}
			tiles.append(tile)
	var raw := {"map_name": "K3 Fixture", "grid_topology": "hex_axial_v1", "tactical_grid_rules": "hex_tactical_v1",
		"regional_terrain_version": 3, "regional_height_step": 0.5, "terrain_height_rules": "explicit_hex_ramps_v1",
		"terrain_visual_theme_id": "frontier_illustrated_v1", "grid_size": {"x": 24, "y": 14}, "tiles": tiles}
	var file := FileAccess.open("user://cliff_edge_fixture.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	return MAP.load_from_file("user://cliff_edge_fixture.json")


func _tile_bytes(map) -> PackedByteArray:
	var records: Array = []
	for tile in map.get_tiles():
		records.append([tile.to_dict(), tile.explicit_hex_ramps])
	return var_to_bytes(records)


func _build(map, override: String) -> Dictionary:
	if override == "":
		OS.unset_environment(ENV_NAME)
	else:
		OS.set_environment(ENV_NAME, override)
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	view.set("_camera_size", 30.0)
	view.configure_from_map(map)
	view.set_process(false)
	var counts := {}
	var vertex_bytes := PackedByteArray()
	var tris := 0
	var wall_nodes := 0
	var custom_formats := 0
	for node in view.find_children("RegionalCliffFaces*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		wall_nodes += 1
		var arrays: Array = mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		vertex_bytes.append_array(var_to_bytes(verts))
		var indices = arrays[Mesh.ARRAY_INDEX]
		tris += (indices.size() if indices != null and indices.size() > 0 else verts.size()) / 3
		for v in verts:
			counts[v] = int(counts.get(v, 0)) + 1
		if (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0:
			custom_formats += 1
	OS.unset_environment(ENV_NAME)
	return {"view": view, "hash": hash(vertex_bytes), "tris": tris, "wall_nodes": wall_nodes, "custom_formats": custom_formats,
		"collision_total": view.find_children("*", "CollisionObject3D", true, false).size(), "counts": counts}


func _subset(small: Dictionary, big: Dictionary) -> bool:
	for v in small:
		if int(big.get(v, 0)) < int(small[v]):
			return false
	return true


func _check_views() -> void:
	var fixture = _fixture_map()
	check(fixture != null, "Beispielkarte laedt")
	if fixture == null:
		return
	var maps: Array = [["beispiel", fixture]]
	for path in REAL_MAPS:
		var real = MAP.load_from_file(String(path))
		check(real != null, "Karte laedt: " + String(path))
		if real != null:
			maps.append([String(path).get_file(), real])
	for entry in maps:
		var name: String = entry[0]
		var map = entry[1]
		var truth := _tile_bytes(map)
		var on: Dictionary = await _build(map, "1")
		var on2: Dictionary = await _build(map, "1")
		var off: Dictionary = await _build(map, "0")
		var off2: Dictionary = await _build(map, "0")
		var extra: int = int(on["tris"]) - int(off["tris"])
		check(int(off["hash"]) == int(off2["hash"]) and int(on["hash"]) == int(on2["hash"]), "%s: zweimal bauen = gleicher Hash (aus und an)" % name)
		check(extra > 0 if name == "beispiel" else extra >= 0, "%s: Zusatzdreiecke %d (aus %d, an %d)" % [name, extra, int(off["tris"]), int(on["tris"])])
		check(int(off["hash"]) != int(on["hash"]) if extra > 0 else true, "%s: an unterscheidet sich vom Aus-Netz" % name)
		check(_subset(off["counts"], on["counts"]), "%s: alle Eckpunkte des Aus-Netzes (Wandflaechen) stehen unveraendert auch im An-Netz" % name)
		check(int(on["custom_formats"]) == int(off["custom_formats"]) and int(on["wall_nodes"]) == int(off["wall_nodes"]), "%s: Netzformat (CUSTOM0, Knotenzahl) gleich" % name)
		check(int(on["collision_total"]) == int(off["collision_total"]), "%s: keine neuen Kollisionsknoten (%d)" % [name, int(on["collision_total"])])
		check(_tile_bytes(map) == truth, "%s: Feld-, Standplatz- und Rampendaten unveraendert" % name)
		report.append("%s aus=%d an=%d extra=%d" % [name, int(off["tris"]), int(on["tris"]), extra])
		for built in [on, on2, off, off2]:
			(built["view"] as Node).free()
