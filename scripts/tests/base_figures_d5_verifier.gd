extends SceneTree
## Paket D5 (Spielfluss, 01.12.2026): Die 3D-Basis zeigt dieselben Tripo-Soldaten wie der Einsatz.
## - Baustein (personnel_figure_builder.gd): Modellpfad je Ruestungsstufe = Katalogpfad des Einsatzes, Fuesse auf y = 0, gemeinsame Clips.
## - Echte Basis (Kampagne): jede Person traegt das Modell ihrer Ruestungsstufe, Ruestungswechsel tauscht die Figur,
##   die Gehanimation spielt, solange die Person zum Schiff geht.
## - Rueckfall: Tripo-Figuren aus -> avatar_visual der Kartendaten.
const BUILDER := preload("res://scripts/terrain/personnel_figure_builder.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const CAT := preload("res://scripts/terrain/personnel_model_catalog.gd")
const START: GDScript = preload("res://scripts/meta/game_start_contract.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")
var checks := 0
var failures := 0
var _flow: Node
var _screen: Node
var _presenter: Node


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_builder_alone()
	await _real_base()
	CAT.override_enabled = -1
	print("BASE_FIGURES_D5 passed=%d failed=%d" % [checks - failures, failures])
	quit(1 if failures else 0)


func _data_path(armor_id: String) -> String:
	return String(Dictionary(Dictionary(CAT.load_config().get("models", {})).get(armor_id, {})).get("path", ""))


func _models_of(node: Node) -> Array:
	var result: Array = []
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		result.append(mesh)
	return result


func _builder_alone() -> void:
	check(CAT.is_enabled(), "Tripo-Figuren sind an (%s)" % CAT.last_disable_reason)
	var libraries: Array = []
	for armor_id in CAT.ARMOR_IDS:
		var entry: Dictionary = CAT.figure_entry(armor_id, true)
		check(String(entry.get("model_path", "")) == _data_path(armor_id) and not _data_path(armor_id).is_empty(), "Katalogeintrag %s: Modellpfad = Einsatzpfad (%s)" % [armor_id, entry.get("model_path", "")])
		var figure: Node3D = BUILDER.build_figure(armor_id, true)
		check(figure != null and String(figure.get_meta("figure_model_path", "")) == _data_path(armor_id), "Figur %s traegt den Katalogpfad" % armor_id)
		if figure == null:
			continue
		root.add_child(figure)
		var model_root: Node3D = figure.get_node("FigureModel") as Node3D
		var want_scale: float = SCALE.world_scale(float(entry.get("metres_per_unit", 0.0)), SCALE.HOME_UNITS_PER_METER)
		check(is_equal_approx(model_root.scale.x, want_scale) and is_equal_approx(model_root.rotation_degrees.y, float(entry.get("rotation_degrees_y", 0.0))), "Figur %s: Basismassstab %.4f und Katalogdrehung %.0f" % [armor_id, model_root.scale.x, model_root.rotation_degrees.y])
		var bounds: Dictionary = BUILDER.local_visual_bounds(figure)
		var low: float = Vector3(bounds.min).y
		var high: float = Vector3(bounds.max).y
		check(bool(bounds.valid) and absf(low) < 0.01 and absf((high - low) / SCALE.HOME_UNITS_PER_METER - 1.8) < 0.06, "Figur %s: Fuesse auf dem Boden (%.3f), Hoehe %.3f (Soll 1,8 m im Basisraster)" % [armor_id, low, high - low])
		var player: AnimationPlayer = BUILDER.figure_player(figure)
		check(player != null and player.has_animation("idle") and player.has_animation("walk") and player.has_animation("run"), "Figur %s: Player mit idle/walk/run" % armor_id)
		check(player != null and player.is_playing() and player.current_animation == "idle", "Figur %s: steht (idle laeuft)" % armor_id)
		check(player != null and player.get_animation("walk").loop_mode == Animation.LOOP_LINEAR, "Figur %s: Gehen ist eine Schleife" % armor_id)
		check(String(figure.get_meta("unit_team_material", "")) == "friend", "Figur %s: Team-Material (Freund) wie im Einsatz" % armor_id)
		libraries.append(player.get_animation_library("") if player != null else null)
		figure.queue_free()
	check(libraries.size() == 4 and libraries[0] != null and libraries.all(func(l): return l == libraries[0]), "Clip-Bibliothek wird von allen Figuren geteilt (nicht je Figur neu gebaut)")
	CAT.override_enabled = 0
	check(BUILDER.build_figure("medium", true) == null and CAT.figure_entry("medium", true).is_empty(), "Tripo-Figuren aus: kein Baustein-Ergebnis (Rueckfall avatar_visual)")
	CAT.override_enabled = -1


func _wait_for(condition: Callable, limit_msec: int) -> bool:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < limit_msec:
		if bool(condition.call()):
			return true
		await process_frame
	return bool(condition.call())


func _real_base() -> void:
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_screen.request_operation("navigate", {"mode": "mission"})
	_presenter = _screen.get("_operations_presenter")
	for i in 30:
		await process_frame
	_presenter.call("refresh")
	for i in 6:
		await process_frame
	var base: Control = _presenter.get("_base") as Control
	check(base != null, "3D-Basis vorhanden")
	if base == null:
		return
	var visuals: Dictionary = base.get("_person_visuals")
	check(not visuals.is_empty(), "die Basis hat Figuren (%d)" % visuals.size())
	var runtime: Node = base.call("_personnel_runtime")
	var shown_armors := {}
	for id: String in visuals.keys():
		var entry: Dictionary = visuals[id]
		var model: Node3D = entry.model
		var armor_id: String = String(runtime.call("get_actor", id).call("get_armor_id"))
		var expected: String = String(CAT.figure_entry(armor_id, true).get("model_path", ""))
		check(bool(entry.get("figure", false)) and String(model.get_meta("figure_model_path", "")) == expected and not expected.is_empty(), "Person %s (%s): Modellpfad = Katalogpfad des Einsatzes" % [id, armor_id])
		check(model.find_children("*", "MeshInstance3D", true, false).size() > 0 and model.is_inside_tree(), "Person %s: Figur steht in der Szene" % id)
		var player: AnimationPlayer = entry.player as AnimationPlayer
		check(player != null and player.is_playing() and player.current_animation == "idle", "Person %s: Stehen-Animation laeuft" % id)
		shown_armors[armor_id] = true
	# Groessenvergleich mit der alten Figur (nur Bericht)
	var any_id: String = String(visuals.keys()[0])
	var new_height: float = float((visuals[any_id].model as Node3D).get_meta("figure_height", 0.0))
	var old_visual: Node3D = load("res://Assets/curated/frontier_illustrated_20261101/citizens_pass02/operator.glb").instantiate()
	old_visual.scale = Vector3.ONE * 0.35
	root.add_child(old_visual)
	var old_bounds: Dictionary = BUILDER.local_visual_bounds(old_visual)
	var old_height: float = (Vector3(old_bounds.max).y - Vector3(old_bounds.min).y) * 0.35
	old_visual.queue_free()
	print("HOEHE neu=%.3f alt(operator, 0.35)=%.3f" % [new_height, old_height])
	check(new_height > 0.25 and new_height < 0.9, "Figurhoehe plausibel (%.3f, alt %.3f)" % [new_height, old_height])
	# Gemeinsame Clips: alle Figuren der Basis teilen eine Bibliothek.
	var libs := {}
	for id: String in visuals.keys():
		var player: AnimationPlayer = visuals[id].player as AnimationPlayer
		if player != null:
			libs[player.get_animation_library("").get_instance_id()] = true
	check(libs.size() == 1, "alle Basisfiguren teilen eine Clip-Bibliothek (%d)" % libs.size())
	# Ruestungswechsel tauscht die Figur
	var swap_id: String = any_id
	var before_model: Node3D = visuals[swap_id].model
	var before_id: int = before_model.get_instance_id()
	var before_parent: Node = before_model.get_parent()
	var before_position: Vector3 = before_model.position
	var before_armor: String = String(runtime.call("get_actor", swap_id).call("get_armor_id"))
	var target_armor: String = "heavy" if before_armor != "heavy" else "light"
	var simulation: Node = (runtime.call("get_actor", swap_id).get("_simulation") as WeakRef).get_ref()
	var loadouts: RefCounted = simulation.call("get_personnel_loadout_state")
	loadouts.call("set_slot", swap_id, "armor", target_armor)
	base.call("_update_personnel_controls")
	for i in 3:
		await process_frame
	var after_model: Node3D = visuals[swap_id].model
	check(after_model.get_instance_id() != before_id and String(after_model.get_meta("figure_model_path", "")) == String(CAT.figure_entry(target_armor, true).get("model_path", "")), "Ruestungswechsel %s -> %s tauscht das Modell" % [before_armor, target_armor])
	check(after_model.is_inside_tree() and after_model.get_parent() == before_parent and not is_instance_valid(instance_from_id(before_id)), "neue Figur steht an gleicher Stelle im Baum, alte ist entfernt")
	check(after_model.position.is_equal_approx(before_position), "neue Figur steht am selben Ort")
	loadouts.call("set_slot", swap_id, "armor", before_armor)
	base.call("_update_personnel_controls")
	for i in 3:
		await process_frame
	check(String((visuals[swap_id].model as Node3D).get_meta("figure_model_path", "")) == String(CAT.figure_entry(before_armor, true).get("model_path", "")), "zurueck auf %s tauscht wieder" % before_armor)
	# Gehen zum Schiff
	Engine.time_scale = 4.0
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft_id: String = String(Dictionary(operations.get("selected_craft", {})).get("id", ""))
	var team_id := ""
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			team_id = String(team.id)
			break
	check(not craft_id.is_empty() and not team_id.is_empty(), "Schiff %s und Trupp %s da" % [craft_id, team_id])
	var board: Dictionary = _screen.call("request_operation", "board", {"craft_id": craft_id, "fireteam_id": team_id})
	if not bool(board.get("ok", false)):
		board = _screen.call("request_operation", "base_board", {"craft_id": craft_id, "fireteam_id": team_id, "whole_fireteam": true})
	check(bool(board.get("ok", false)), "Einsteigen angenommen")
	var walking_seen := false
	var walk_playing := false
	var walk_advancing := false
	var started: int = Time.get_ticks_msec()
	var last_pos := {}
	var samples := 0
	while Time.get_ticks_msec() - started < 60000 and not (walking_seen and walk_playing and walk_advancing):
		await process_frame
		var ids: Array = base.call("get_boarding_person_ids")
		for id: String in ids:
			if not visuals.has(id):
				continue
			var entry: Dictionary = visuals[id]
			var player: AnimationPlayer = entry.player as AnimationPlayer
			if bool(entry.moving):
				walking_seen = true
				if player != null and player.is_playing() and player.current_animation == "walk":
					walk_playing = true
					var pos: float = player.current_animation_position
					if samples < 6:
						samples += 1
						print("WALK_SAMPLE id=%s pos=%.4f len=%.3f speed=%.2f can_process=%s mode=%d callback=%d active=%s base_active=%s base_visible=%s" % [id, pos, player.current_animation_length, player.speed_scale, str(player.can_process()), player.process_mode, player.callback_mode_process, str(player.active), str(base.get("_active")), str(base.is_visible_in_tree())])
					if last_pos.has(id) and pos != float(last_pos[id]):
						walk_advancing = true
					last_pos[id] = pos
	Engine.time_scale = 1.0
	check(walking_seen, "mindestens eine Person geht zum Schiff (Basis meldet Bewegung)")
	check(walk_playing, "waehrend des Gehens spielt 'walk'")
	check(walk_advancing, "die Gehanimation laeuft weiter (Position aendert sich)")
	_flow.queue_free()
	await process_frame
