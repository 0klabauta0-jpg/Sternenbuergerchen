extends SceneTree

const FIXTURE = preload("homepod_fixture.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")

var failed := 0


func _init() -> void:
	var cell_size: float = BLOCKING.cell_size()
	var scales := OS.get_cmdline_user_args()
	if scales.is_empty():
		scales = PackedStringArray(["13.5", "20.55"])
	for argument in scales:
		if not argument.is_valid_float() or float(argument) <= 0.0:
			check(false, "Positiver Modellmaßstab erwartet: " + argument)
			continue
		verify_scale(float(argument), cell_size)
	if failed == 0:
		print("HOMEPOD_MASSPROBE_PASS")
	quit(0 if failed == 0 else 1)


func verify_scale(model_scale: float, cell_size: float) -> void:
	var registry = REGISTRY.new()
	var center: Vector2 = FIXTURE.center_for_scale(model_scale, cell_size)
	var result: Dictionary = FIXTURE.build(registry, center, model_scale, 0.0, cell_size)
	var stands: Array = result.stand_cells
	var path: Array = result.path
	check(stands.size() == 2 and registry.get_legal_hex_neighbors(stands[0]).has(stands[1]), "Zwei begehbare Nachbarfelder")
	check(result.inner.has(result.inside_target) and not result.inner.has(stands[0]), "Start draußen und Ziel im Homepod")
	check(not result.door.is_empty() and not result.has("closed"), "Tür im Einsatzgrundriss freigegeben")
	check(path.size() > 2 and path.front() == stands[0] and path.back() == result.inside_target, "Weg vom ersten Standfeld in den Innenraum")
	var threshold_visited := false
	var legal_steps := true
	for index in range(path.size()):
		threshold_visited = threshold_visited or result.door.has(path[index])
		if index > 0 and not registry.get_legal_hex_neighbors(path[index - 1]).has(path[index]):
			legal_steps = false
	check(legal_steps and threshold_visited, "Weg nutzt die registrierte Tür und nur zulässige Schritte")
	var blocked_wall: bool = not result.wall.is_empty()
	for cell in result.wall:
		var tile = registry.get_tile_at_grid(cell)
		blocked_wall = blocked_wall and not tile.walkable and tile.blocks_los
	check(blocked_wall, "Registrierte Wände sperren Bewegung und Sicht")
	print("Maßstab ", model_scale, ", Standfelder ", stands, ", Tür ", result.door, ", Weg ", path)
	registry.free()


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failed += 1
