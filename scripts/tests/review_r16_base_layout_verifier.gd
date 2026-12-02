extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const NAV = preload("res://scripts/meta/base_interior_navigation.gd")
const FLOW = preload("res://scenes/meta/meta_layer_test.tscn")
const BASE = preload("res://scenes/meta/explorable_homebase.tscn")
var passed := 0
var failed := 0

func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	START.request_start(self, "campaign", "new")
	var flow: Node = FLOW.instantiate()
	root.add_child(flow)
	await process_frame
	var runtime: Node = flow.get("_singleplayer_runtime")
	var owner: Node = runtime.call("get_base_personnel_runtime") if runtime != null else null
	if owner == null:
		check(false, "echter Personalbesitzer vorhanden")
		flow.queue_free(); await process_frame; quit(1); return
	check(true, "echter Personalbesitzer vorhanden")
	var layout: Dictionary = Dictionary(owner.call("get_snapshot").layout).duplicate(true)
	var terrain: Node = owner.call("get_terrain_registry")
	var graph: Object = owner.get("_navigation_graph")
	var people: Array = owner.call("get_snapshot").units
	var actor: Node2D = owner.call("get_actor", String(people[0].unit_id))
	var bed: Dictionary = Array(layout.get("beds", []))[0]
	var grid: Array = bed.grid
	var target: Vector2 = terrain.call("grid_to_world", Vector2i(int(grid[0]), int(grid[1])))
	var path_before: Array = graph.call("find_world_path", actor.position, target)
	var revision_before: int = int(terrain.call("get_revision"))
	var terminal_grid: Array = Array(layout.get("terminals", []))[0].grid
	var sample: Object = terrain.call("get_tile_at_grid", Vector2i(int(terminal_grid[0]), int(terminal_grid[1])))
	var los_before: bool = bool(sample.get("blocks_los"))
	var base: Control = BASE.instantiate()
	base.call("configure_personnel_runtime", owner, Callable())
	root.add_child(base)
	await process_frame
	base.set("_map_path", "res://maps/campaign_intro_base.json")
	var reads: int = NAV.layout_file_read_count
	base.call("set_active", true)
	check(NAV.layout_file_read_count == reads, "Basis mit Besitzer liest keine Layout-JSONs erneut")
	var observed: Dictionary = base.get("_layout")
	check(observed.get("beds") == layout.get("beds") and observed.get("terminals") == layout.get("terminals"), "Betten und Terminalpositionen stammen unveraendert vom Besitzer")
	check(base.get("_terrain") == terrain and int(terrain.call("get_revision")) == revision_before and bool(sample.get("blocks_los")) == los_before, "Besitzerterrain und Sichtgeometrie unveraendert")
	check(not path_before.is_empty() and graph.call("find_world_path", actor.position, target) == path_before, "Weg zum Bett bleibt identisch")
	base.call("set_active", false)
	base.queue_free()
	await process_frame
	var fallback: Control = BASE.instantiate()
	root.add_child(fallback)
	await process_frame
	reads = NAV.layout_file_read_count
	fallback.call("set_active", true)
	check(NAV.layout_file_read_count == reads + 2, "Ohne Besitzer liest Fallback beide Layout-Dateien")
	check(not Dictionary(fallback.get("_layout")).is_empty() and bool(Dictionary(fallback.call("get_exploration_snapshot")).get("ephemeral_commander", false)), "Fallback baut eigenes Basislayout und lokalen Commander")
	fallback.call("set_active", false)
	fallback.queue_free()
	flow.queue_free()
	await process_frame
	print("REVIEW_R16_BASE_LAYOUT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
