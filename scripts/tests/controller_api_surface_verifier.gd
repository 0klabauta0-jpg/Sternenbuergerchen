extends SceneTree
## G1 S0 (Controller-Aufteilung, 01.12.2026): Sicherheitsnetz fuer den Umbau von scripts/tests/mission_tactical_sandbox_controller.gd.
## Liest die eingefrorene Liste scripts/mission/controller/controller_api_surface.json (alle Funktionsnamen, Variablen und Signale des Controllers
## vor dem Umbau) und prueft, dass der Controller sie alle noch hat (Weiterleiter zaehlen). Die Liste wird nur ANGEHAENGT, nie gekuerzt.
## Dazu: Grundmessung der Ladezeit (Missionsszene kalt, Controller-Quelltext neu uebersetzt) und, sobald vorhanden, Weiterleitung an die Hilfsdateien
## unter scripts/mission/controller/ mit einem nackten Controller (ohne Szene).
## Start: godot_console.exe --headless --path . -s scripts/tests/controller_api_surface_verifier.gd
const CONTROLLER_PATH := "res://scripts/tests/mission_tactical_sandbox_controller.gd"
const SURFACE_PATH := "res://scripts/mission/controller/controller_api_surface.json"
const SCENE_PATH := "res://scenes/tests/mission_reactivity_test.tscn"
const DEBUG_SNAPSHOTS_PATH := "res://scripts/mission/controller/mission_debug_snapshots.gd"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL " + label)


func _names(list: Array) -> Dictionary:
	var out := {}
	for entry in list:
		out[String(Dictionary(entry).get("name", ""))] = true
	return out


func _run() -> void:
	# Grundmessung: Szene kalt laden (nur laden, nicht aufbauen), dann den Controller-Quelltext neu uebersetzen.
	var t0 := Time.get_ticks_usec()
	var scene_res: Resource = load(SCENE_PATH)
	var scene_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	_check(scene_res != null, "Missionsszene laedt")
	var controller_script: GDScript = load(CONTROLLER_PATH)
	_check(controller_script != null and controller_script.can_instantiate(), "Controller-Skript laedt und ist instanziierbar")
	var reparse_ms: Array[float] = []
	var source := FileAccess.get_file_as_string(CONTROLLER_PATH).replace("class_name TacticalInputController", "")
	for i in range(3):
		var probe := GDScript.new()
		probe.source_code = source
		var t1 := Time.get_ticks_usec()
		var err: int = probe.reload()
		reparse_ms.append(float(Time.get_ticks_usec() - t1) / 1000.0)
		_check(err == OK, "Controller-Quelltext uebersetzt (Durchgang %d)" % i)
	print("LOADTIME scene_cold_ms=%.1f controller_reparse_ms=%s source_lines=%d" % [scene_ms, str(reparse_ms), source.count("\n")])
	if controller_script == null:
		_finish()
		return
	var methods := _names(controller_script.get_script_method_list())
	var props := _names(controller_script.get_script_property_list())
	var signals_ := _names(controller_script.get_script_signal_list())
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SURFACE_PATH))
	_check(parsed is Dictionary, "Oberflaechenliste lesbar")
	if parsed is Dictionary:
		var frozen: Dictionary = parsed
		var missing_fn: Array[String] = []
		for name_variant in Array(frozen.get("functions", [])):
			if not methods.has(String(name_variant)):
				missing_fn.append(String(name_variant))
		var missing_var: Array[String] = []
		for name_variant in Array(frozen.get("variables", [])):
			if not props.has(String(name_variant)):
				missing_var.append(String(name_variant))
		var missing_sig: Array[String] = []
		for name_variant in Array(frozen.get("signals", [])):
			if not signals_.has(String(name_variant)):
				missing_sig.append(String(name_variant))
		passed += Array(frozen.get("functions", [])).size() - missing_fn.size()
		passed += Array(frozen.get("variables", [])).size() - missing_var.size()
		passed += Array(frozen.get("signals", [])).size() - missing_sig.size()
		for name in missing_fn:
			failed += 1
			print("FAIL Funktion fehlt am Controller: " + name)
		for name in missing_var:
			failed += 1
			print("FAIL Variable fehlt am Controller: " + name)
		for name in missing_sig:
			failed += 1
			print("FAIL Signal fehlt am Controller: " + name)
		print("SURFACE functions=%d variables=%d signals=%d" % [Array(frozen.get("functions", [])).size(), Array(frozen.get("variables", [])).size(), Array(frozen.get("signals", [])).size()])
	# Weiterleitung an die Hilfsdatei (sobald es sie gibt): nackter Controller, kein Szenenbaum.
	if FileAccess.file_exists(DEBUG_SNAPSHOTS_PATH):
		var helper_script: GDScript = load(DEBUG_SNAPSHOTS_PATH)
		_check(helper_script != null and helper_script.can_instantiate(), "mission_debug_snapshots.gd laedt")
		var controller: Node = controller_script.new()
		_check(methods.has("_mission_debug_snapshots"), "Controller hat den Zugriff auf den Schnappschuss-Helfer")
		if controller.has_method("_mission_debug_snapshots"):
			var helper: Object = controller.call("_mission_debug_snapshots")
			_check(helper != null and helper == controller.call("_mission_debug_snapshots"), "Helfer entsteht einmal und wird wiederverwendet")
			_check(helper != null and helper.get("host") == controller, "Helfer kennt den Controller (host)")
			var issue: Dictionary = controller.call("_build_release_first_exchange_contact_fire_readability_issue", "g1_s1a", "Beispieltext")
			_check(String(issue.get("id", "")) == "g1_s1a" and String(issue.get("text", "")) == "Beispieltext", "Weiterleiter liefert dasselbe wie die Helferfunktion")
			var unit_position: Variant = controller.call("_find_unit_world_position_for_release_fire_visual", "")
			_check(unit_position == null, "Weiterleiter mit leerer Einheitenkennung liefert null (Controller ohne Szene)")
		controller.free()
	_finish()


func _finish() -> void:
	print("CONTROLLER_API_SURFACE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
