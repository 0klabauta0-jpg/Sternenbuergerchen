extends SceneTree
## Review 04.12., Mehrspieler MP7: SimulationRoot liest das Orbit-Anfluglayout nur noch ueber build_cached.
## Task: docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md
const LAYOUT = preload("res://scripts/mission/orbit_approach_layout.gd")
const SIM_PATH := "res://scripts/core/simulation_root.gd"
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	var source: String = FileAccess.get_file_as_string(SIM_PATH)
	var uncached := RegEx.create_from_string("ORBIT_LAYOUT\\.build\\(").search_all(source).size()
	var cached := RegEx.create_from_string("ORBIT_LAYOUT\\.build_cached\\(").search_all(source).size()
	_check(uncached == 0, "MP7 SimulationRoot ruft das ungecachte build() nicht mehr auf (%d Stellen)" % uncached)
	_check(cached >= 15, "MP7 alle lesenden Stellen nutzen build_cached (%d)" % cached)
	var a: Dictionary = LAYOUT.build_cached("moon")
	var b: Dictionary = LAYOUT.build_cached("moon")
	_check(is_same(a, b), "MP7 zweiter Abruf liefert dasselbe gecachte Layout")
	_check(a == LAYOUT.build("moon"), "MP7 gecachtes Layout gleicht dem frisch gebauten")
	_check(LAYOUT.gate_cells("moon") == Array(a.gate_cells), "MP7 gate_cells bleibt inhaltsgleich")
	var copy: Array[Vector2i] = LAYOUT.gate_cells("moon")
	copy.clear()
	_check(not Array(LAYOUT.build_cached("moon").gate_cells).is_empty(), "MP7 gate_cells liefert eine eigene Kopie")
	print("=== MP_ORBIT_LAYOUT_CACHE_20261205: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
