extends SceneTree
## HUD-Spitzen im Einsatz (06.12.2026, Task docs/tasks/HUD_SPITZEN_EINSATZ_2026_12_06.md).
## Kopflos, echte TerrainMap3DView mit Nebel (known_terrain) und gelandetem Landungsschiff:
## Der Missionscontroller schickt den Schiffsauftrag jede Sekunde. Unveränderter Auftrag baut die
## Schiffsknoten nicht neu; geänderte Lage, Nebelzulassung oder neue Karte bauen weiter neu.
## Aufruf: godot --headless --path . -s res://scripts/tests/hud_spitzen_einsatz_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const VIEW_SCRIPT = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")

var passed := 0
var failed := 0
var _map = null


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


func _tile_ids() -> Array:
	var ids: Array = []
	for x in range(12):
		for y in range(12):
			var tile = _map.get_tile_at_grid(Vector2i(x, y))
			if tile != null:
				ids.append(String(tile.tile_id))
	return ids


func _payload(grid: Vector2i) -> Dictionary:
	var position: Vector2 = _map.get_tile_at_grid(grid).world_position
	return {
		"has_lz_position": true, "show_lz_marker": true, "lz_position": position, "lz_label": "LZ 1",
		"dropship_visible": true, "dropship_position": position, "dropship_target_position": position,
		"dropship_visuals": [{
			"craft_id": "fixture_lander", "display_name": "Lander", "state": "landed", "team_id": "team_alpha",
			"dropship_visible": true, "dropship_position": position, "dropship_target_position": position,
			"has_lz_position": true, "show_lz_marker": true, "lz_position": position, "show_approach_vector": false,
		}],
	}


func _counts(view: Node) -> Vector2i:
	return Vector2i(int(view.get("_drop_visual_payload_rebuild_count")), int(view.get("_drop_visual_rebuild_skip_count")))


func _drop_children(view: Node) -> Array:
	var drop_root := view.get("_drop_root") as Node
	var ids: Array = []
	if drop_root != null:
		for child in drop_root.get_children():
			ids.append(child.get_instance_id())
	return ids


func _run() -> void:
	_map = MAP_DATA.create_empty("hud_spitzen", Vector2i(12, 12), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	var view: Node = VIEW_SCRIPT.new()
	view.name = "Primary3DView"
	root.add_child(view)
	view.set_process(false)
	view.call("set_mission_atmosphere_enabled", true)
	view.call("configure_from_map", _map)
	await process_frame
	var all_ids := _tile_ids()
	view.call("set_fog_of_war_state", {"mode": "known_terrain", "team_id": "team_alpha", "visibility_revision": 1,
		"terrain_knowledge": {"visible_tile_ids": all_ids, "explored_tile_ids": all_ids}})
	await process_frame

	view.call("set_mission_drop_visual_state", _payload(Vector2i(5, 5)))
	var first := _counts(view)
	var first_children := _drop_children(view)
	_check(first.x == 1 and not first_children.is_empty(), "erster Auftrag baut die Schiffsknoten (%d Knoten)" % first_children.size())
	_check(not bool(view.call("_can_update_drop_visual_motion", _payload(Vector2i(5, 5)))), "Ausgangslage: im Nebel ist für das gelandete Schiff kein Bewegungsweg möglich (der alte Neuaufbau-Pfad)")

	for _i in range(3):
		view.call("set_mission_drop_visual_state", _payload(Vector2i(5, 5)))
	var same := _counts(view)
	_check(same.x == first.x and same.y == first.y + 3, "dreimal gleicher Auftrag: kein Neuaufbau, drei Überspringer (%s)" % str(same))
	_check(_drop_children(view) == first_children, "die vorhandenen Schiffsknoten bleiben dieselben")

	view.call("set_mission_drop_visual_state", _payload(Vector2i(7, 5)))
	var moved := _counts(view)
	_check(moved.x == first.x + 1, "neue Schiffslage baut neu")

	var hidden: Array = all_ids.filter(func(id): return id != String(_map.get_tile_at_grid(Vector2i(7, 5)).tile_id))
	view.call("set_fog_of_war_state", {"mode": "known_terrain", "team_id": "team_alpha", "visibility_revision": 2,
		"terrain_knowledge": {"visible_tile_ids": [], "explored_tile_ids": hidden}})
	await process_frame
	var after_fog := _counts(view)
	view.call("set_mission_drop_visual_state", _payload(Vector2i(7, 5)))
	var after_fog_apply := _counts(view)
	view.call("set_mission_drop_visual_state", _payload(Vector2i(7, 5)))
	_check(after_fog_apply.x <= after_fog.x + 1 and _counts(view).x == after_fog_apply.x, "nach Nebelwechsel höchstens ein Neuaufbau, danach wieder Überspringen")

	view.call("render_map", _map)
	await process_frame
	var before_clear := _counts(view)
	view.call("set_mission_drop_visual_state", _payload(Vector2i(7, 5)))
	_check(_counts(view).x == before_clear.x + 1, "nach neuem Kartenaufbau baut derselbe Auftrag wieder auf")

	var snapshot: Dictionary = view.call("get_render_snapshot")
	_check(snapshot.has("drop_visual_rebuild_skip_count") and snapshot.has("drop_visual_payload_rebuild_count"), "Diagnose nennt Neuaufbau- und Überspringzähler")

	view.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)
