extends SceneTree
## UI_BAUKASTEN_2026_12_06, Kosten des Nachkleidens: Eine Mission (mission_reactivity_test.tscn) wird dreimal geladen,
## erst ohne offenes Kitfenster (kein Verteiler an SceneTree.node_added), dann mit offener Werkstatt (schlechtester Fall:
## Verteiler verbunden), dann wieder ohne. Gemessen: Verteiler-Aufrufe, davon Controls, Nachkleidungen, Zeit im Verteiler,
## Ladezeit (Instanziieren + Einhaengen + 30 Frames). Kopflos; Ergebnis als MESS-Zeilen.
const MISSION_SCENE: String = "res://scenes/tests/mission_reactivity_test.tscn"


func _init() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _count_nodes(node: Node) -> int:
	var total := 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total


func _load_mission(label: String) -> void:
	for key: String in UiKit.stats:
		UiKit.stats[key] = 0
	var started: int = Time.get_ticks_usec()
	var mission: Node = (load(MISSION_SCENE) as PackedScene).instantiate()
	root.add_child(mission)
	var attached: int = Time.get_ticks_usec()
	await _frames(30)
	var finished: int = Time.get_ticks_usec()
	print("MESS %s: verteiler=%s knoten=%d aufrufe=%d controls=%d nachkleidungen=%d verteiler_us=%d einhaengen_ms=%.1f laden_ms=%.1f" % [
		label, "an" if UiKit.dispatcher_connected() else "aus", _count_nodes(mission), UiKit.stats.calls, UiKit.stats.controls,
		UiKit.stats.rewalks, UiKit.stats.usec, (attached - started) / 1000.0, (finished - started) / 1000.0])
	mission.queue_free()
	await _frames(5)


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	var drawer: Control = presenter.get("_shell_drawer")
	# Aufwaermen (Ressourcen laden), nicht gewertet.
	await _load_mission("aufwaermen")
	await _load_mission("ohne_fenster_1")
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _frames(8)
	print("INFO: Werkstatt offen=%s, Verteiler=%s" % [String(drawer.call("current_id")), UiKit.dispatcher_connected()])
	await _load_mission("werkstatt_offen")
	drawer.call("close")
	await _frames(3)
	await _load_mission("ohne_fenster_2")
	quit(0)
