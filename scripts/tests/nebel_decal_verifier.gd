extends SceneTree
## Nebel „bekanntes Gelände“ als Decal (06.12.2026, Task docs/tasks/NEBEL_DECAL_2026_12_06.md).
## Kopflos, echte TerrainMap3DView mit kleiner Hexkarte. Prüft Maske und Abdeckung, nicht die Pixel (dafür die Messprobe
## karten_zoom_flecken_probe.gd mit echtem Renderer):
##   A  Abdeckung: ein Texel je Kartenfeld, Texelmitte = Feldmitte, senkrechter Bereich über alle Felder.
##   B  Maske: sichtbare Felder klar, übrige bekannt, Nicht-Felder klar; kein MultiMesh im Modus known_terrain.
##   C  Zoom/Schwenk (Kartenstück-Wechsel): Decal, Textur und Maske bleiben dieselben, kein Neuaufbau, kein Stapelaufbau.
##   D  Sichtänderung: Dirty-Flag, nur geänderte Felder, eine Schreibung je Änderung, keine Schreibung ohne Änderung.
##   E  Moduswechsel: unexplored_blackout und off nutzen das Decal nicht; zurück auf known_terrain wieder.
## Aufruf: godot --headless --path . -s res://scripts/tests/nebel_decal_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const VIEW_SCRIPT = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _run() -> void:
	var holder := Node.new()
	holder.name = "Mission"
	root.add_child(holder)
	await process_frame
	var view: Node = VIEW_SCRIPT.new()
	view.name = "Primary3DView"
	holder.add_child(view)
	view.set_process(false)
	var map = MAP_DATA.create_empty("nebel_decal_probe", Vector2i(30, 22), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	view.call("configure_from_map", map)
	await process_frame
	var tiles: Array = Array(map.get_tiles())
	var visible_a: Array = _visible_ring(tiles, Vector2i(12, 10), 3)
	_set_state(view, "known_terrain", visible_a, 1)
	view.call("_flush_fow_known_decal_mask")
	_case_coverage(view, tiles)
	_case_mask(view, tiles, visible_a)
	_case_zoom(view)
	var visible_b: Array = _visible_ring(tiles, Vector2i(15, 11), 3)
	_case_visibility_change(view, tiles, visible_a, visible_b)
	_case_modes(view, visible_b)
	holder.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _visible_ring(tiles: Array, centre: Vector2i, radius: int) -> Array:
	var ids: Array = []
	for tile in tiles:
		if HEX.distance(Vector2i(tile.grid_position), centre) <= radius:
			ids.append(String(tile.tile_id))
	return ids


func _set_state(view: Node, mode: String, visible_ids: Array, revision: int) -> void:
	view.call("set_fog_of_war_state", {"mode": mode, "team_id": "team_alpha", "visibility_revision": revision,
		"terrain_knowledge": {"visible_tile_ids": visible_ids, "explored_tile_ids": visible_ids}})


func _decal(view: Node) -> Decal:
	var helper = view.get("_fow_known_decal")
	return helper.decal if helper != null and is_instance_valid(helper.decal) else null


func _case_coverage(view: Node, tiles: Array) -> void:
	var snap: Dictionary = view.call("get_fow_known_decal_snapshot")
	var decal := _decal(view)
	_check(bool(snap.mode_active) and decal != null and decal.visible and decal.is_inside_tree(), "A: Modus known_terrain auf Hexkarte zeichnet ein sichtbares Decal")
	_check(decal != null and decal.get_parent() == view.get("_fow_root"), "A: Decal hängt unter der Nebelwurzel der Ansicht")
	_check(int(snap.tile_count) == tiles.size(), "A: Maske hat genau einen Texel je Kartenfeld (%d)" % tiles.size())
	var bounds: Rect2i = view.get("_map_axial_bounds")
	_check(Vector2i(snap.mask_size) == bounds.size and Vector2i(snap.axial_origin) == bounds.position, "A: Maskengröße = axiale Kartengrenzen (höchstens ein Texel je Feld, keine Vergröberung)")
	if decal == null:
		return
	var size := Vector2(Vector2i(snap.mask_size))
	var origin := Vector2(Vector2i(snap.axial_origin))
	var worst := 0.0
	var y_ok := true
	var step: float = view.call("_get_3d_height_step")
	for tile in tiles:
		var grid := Vector2i(tile.grid_position)
		var texel := Vector2(grid) - origin
		var local := Vector3((texel.x + 0.5) / size.x - 0.5, 0.0, (texel.y + 0.5) / size.y - 0.5)
		var world: Vector3 = decal.transform * local
		var expected: Vector3 = view.call("_grid_to_3d_position", Vector2(grid), 0.0)
		worst = maxf(worst, Vector2(world.x - expected.x, world.z - expected.z).length())
		var stand_y: float = TILE.stand_height(tile) * step
		var half_height := decal.size.y * 0.5
		y_ok = y_ok and stand_y > decal.position.y - half_height and stand_y < decal.position.y + half_height
	_check(worst < 0.001, "A: jede Texelmitte liegt auf ihrer Feldmitte (größte Abweichung %.5f)" % worst)
	_check(y_ok, "A: senkrechter Bereich umfasst jede Standhöhe")
	_check(decal.upper_fade == 0.0 and decal.lower_fade == 0.0 and decal.normal_fade == 0.0, "A: keine Ausblendung nach Höhe oder Neigung (Felswände werden mit abgedunkelt)")
	var helper = view.get("_fow_known_decal")
	_check(helper.texture != null and decal.texture_albedo == helper.texture, "A: Decal nutzt die Maskentextur")


func _case_mask(view: Node, tiles: Array, visible_ids: Array) -> void:
	var helper = view.get("_fow_known_decal")
	var visible_lookup := {}
	for id in visible_ids:
		visible_lookup[id] = true
	var wrong := 0
	for tile in tiles:
		var expected := 0.0 if visible_lookup.has(String(tile.tile_id)) else 1.0
		if absf(float(helper.mask_alpha_at(Vector2i(tile.grid_position))) - expected) > 0.01:
			wrong += 1
	_check(wrong == 0, "B: Maske = Gameplay-Sicht (sichtbar klar, sonst abgedunkelt), %d falsche Felder" % wrong)
	var present: PackedByteArray = helper.tile_present
	var stray := 0
	for index in range(present.size()):
		if present[index] == 0 and helper.image.get_pixel(index % helper.mask_size.x, index / helper.mask_size.x).a > 0.0:
			stray += 1
	_check(stray == 0, "B: Texel ohne Kartenfeld bleiben klar (keine Abdunklung außerhalb der Karte)")
	_check(view.get("_fow_overlay_multimesh_instance") == null and view.get("_fow_overlay_multimesh") == null, "B: kein MultiMesh-Overlay im Modus known_terrain")
	_check(not bool(view.get("_fow_overlay_full_rebuild_pending")), "B: kein stufenweiser Aufbau im Modus known_terrain")
	var snap: Dictionary = view.call("get_fow_overlay_rebuild_snapshot")
	_check(bool(snap.overlay_visible) and bool(snap.decal), "B: Rebuild-Snapshot meldet sichtbare Abdunklung über das Decal")
	_check(int(view.get("_fow_visible_tile_count")) == visible_ids.size(), "B: Zähler sichtbarer Felder stimmt")


func _case_zoom(view: Node) -> void:
	var before: Dictionary = view.call("get_fow_known_decal_snapshot")
	var full_before: int = int(view.get("_fow_overlay_full_rebuild_count"))
	for _i in range(3):
		# Wie _publish_regional_chunks beim Zoomen/Schwenken.
		view.call("_rebuild_fog_of_war_visuals", true)
		_check(not bool(view.get("_fow_overlay_full_rebuild_pending")) and _decal(view) != null and _decal(view).visible, "C: Zoomschritt: Decal sofort sichtbar, nichts baut stufenweise")
		view.call("_flush_fow_known_decal_mask")
	var after: Dictionary = view.call("get_fow_known_decal_snapshot")
	_check(int(after.decal_id) == int(before.decal_id) and int(after.texture_id) == int(before.texture_id), "C: Zoom/Schwenk behält dasselbe Decal und dieselbe Textur")
	_check(int(after.build_count) == int(before.build_count) and int(view.get("_fow_overlay_full_rebuild_count")) == full_before, "C: Zoom/Schwenk baut die Maske nicht neu")
	_check(int(after.last_changed_texels) == 0, "C: Zoom/Schwenk ohne Sichtänderung schreibt kein Feld")
	var source := FileAccess.get_file_as_string("res://scripts/terrain/terrain_map_3d_view.gd")
	var start := source.find("func _rebuild_fog_of_war_visuals(")
	var body := source.substr(start, source.find("\nfunc ", start + 10) - start)
	_check(body.find("_is_fow_known_decal_mode()") >= 0 and body.find("_is_fow_known_decal_mode()") < body.find("_create_fow_overlay_multimesh()"), "C: Decal-Weg steht vor dem alten MultiMesh-Aufbau (alter Pfad abgeschaltet)")


func _case_visibility_change(view: Node, tiles: Array, visible_a: Array, visible_b: Array) -> void:
	var before: Dictionary = view.call("get_fow_known_decal_snapshot")
	_set_state(view, "known_terrain", visible_b, 2)
	var pending: Dictionary = view.call("get_fow_known_decal_snapshot")
	_check(bool(pending.dirty) and int(pending.write_count) == int(before.write_count), "D: Sichtänderung setzt nur das Dirty-Flag (Schreiben im nächsten Bild)")
	view.call("_flush_fow_known_decal_mask")
	var after: Dictionary = view.call("get_fow_known_decal_snapshot")
	var a := {}
	for id in visible_a:
		a[id] = true
	var b := {}
	for id in visible_b:
		b[id] = true
	var expected_changes := 0
	for id in a:
		if not b.has(id):
			expected_changes += 1
	for id in b:
		if not a.has(id):
			expected_changes += 1
	_check(not bool(after.dirty) and int(after.write_count) == int(before.write_count) + 1, "D: genau eine Schreibung je Änderung")
	_check(int(after.last_changed_texels) == expected_changes, "D: nur geänderte Felder geschrieben (%d erwartet, %d geschrieben)" % [expected_changes, int(after.last_changed_texels)])
	_check(int(after.texture_id) == int(before.texture_id) and int(after.build_count) == int(before.build_count), "D: Sichtänderung aktualisiert die Textur, ohne sie neu anzulegen")
	_case_mask(view, tiles, visible_b)
	for _i in range(5):
		view.call("_flush_fow_known_decal_mask")
	_check(int(view.call("get_fow_known_decal_snapshot").write_count) == int(after.write_count), "D: ohne Änderung keine weitere Schreibung (nicht pro Frame)")


func _case_modes(view: Node, visible_ids: Array) -> void:
	_set_state(view, "unexplored_blackout", visible_ids, 3)
	_check(_decal(view) == null or not _decal(view).visible, "E: unexplored_blackout zeigt kein Decal")
	_check(view.get("_fow_overlay_multimesh_instance") != null, "E: unexplored_blackout nutzt weiter das MultiMesh")
	_set_state(view, "known_terrain", visible_ids, 4)
	view.call("_flush_fow_known_decal_mask")
	_check(_decal(view) != null and _decal(view).visible and view.get("_fow_overlay_multimesh_instance") == null, "E: zurück auf known_terrain: Decal statt MultiMesh")
	_set_state(view, "off", [], 5)
	_check(_decal(view) == null or not _decal(view).visible, "E: Nebel aus zeigt kein Decal")
