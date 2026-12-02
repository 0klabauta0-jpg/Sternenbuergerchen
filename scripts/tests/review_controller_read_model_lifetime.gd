extends SceneTree

const INDEX = preload("res://scripts/tactical/mission_runtime_index.gd")
const MODEL = preload("res://scripts/tactical/mission_hud_read_model.gd")

class ProbeController extends "res://scripts/tests/mission_tactical_sandbox_controller.gd":
	func _ready() -> void: pass

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var mission := Node.new()
	root.add_child(mission)
	var controller = ProbeController.new()
	mission.add_child(controller)
	controller._ensure_mission_runtime_read_models()
	var owned_index = weakref(controller._mission_runtime_index)
	var owned_model = weakref(controller._mission_hud_read_model)
	controller.free()
	var ok: bool = owned_index.get_ref() == null and owned_model.get_ref() == null
	var external_index = INDEX.new()
	external_index.name = "MissionRuntimeIndex"
	mission.add_child(external_index)
	var external_model = MODEL.new()
	external_model.name = "MissionHudReadModel"
	mission.add_child(external_model)
	controller = ProbeController.new()
	mission.add_child(controller)
	controller._ensure_mission_runtime_read_models()
	ok = ok and controller._mission_runtime_index == external_index and controller._mission_hud_read_model == external_model
	controller.free()
	ok = ok and is_instance_valid(external_index) and is_instance_valid(external_model)
	mission.free()
	print("REVIEW_CONTROLLER_READ_MODEL_LIFETIME ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
