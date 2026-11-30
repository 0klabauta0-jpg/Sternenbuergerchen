extends SceneTree
## Versorgung in der Heimatbasis. Seit O5b (Rahmen E1) gibt es im Basisbild keinen Knopf "Versorgung öffnen" mehr: Tanken,
## Reparieren und Schiffswahl stehen im Leisteneintrag RRR-Service (Streifen). Der Knopf lebt weiter fuer den Ortsbesuch.
## Absicht wie vorher: die Schiffsversorgung bleibt in der Basis jederzeit erreichbar und beschrieben, ohne zwei Fenster zugleich.
var failures := 0
func _init() -> void: call_deferred("run")
func check(condition: bool, label: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + label)
	if not condition: failures += 1
func run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	for i in 4: await process_frame
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 6: await process_frame
	flow.call("_refresh_singleplayer_services")
	var toggle: Button = flow.get("_singleplayer_services_toggle")
	var panel: Control = flow.get("_singleplayer_services")
	check(not toggle.visible and not panel.visible, "base shows no separate service toggle or floating service panel")
	var service: Button = presenter.find_child("OpenBaseServices", true, false) as Button
	check(service != null and service.is_visible_in_tree() and not service.disabled, "RRR-Service entry is reachable in the rail")
	check(service != null and not service.tooltip_text.is_empty(), "service purpose is described (%s)" % (service.tooltip_text if service != null else ""))
	service.pressed.emit()
	for i in 8: await process_frame
	var drawer: Control = presenter.get("_shell_drawer")
	var services: Control = presenter.get("_services_view")
	check(String(drawer.call("current_id")) == "service" and services.is_visible_in_tree(), "RRR-Service opens the ship service as a strip")
	check(services.find_child("RefuelCraft", true, false) != null, "the strip carries the actual refuel action")
	flow.call("_refresh_singleplayer_services")
	check(not panel.visible and not toggle.visible, "periodic refresh keeps the old floating panel closed (only one window)")
	toggle.pressed.emit()
	flow.call("_refresh_singleplayer_services")
	check(not panel.visible, "a stray press on the hidden toggle opens no second window in the base")
	check(not toggle.tooltip_text.is_empty(), "the toggle for the location visit keeps its description")
	flow.queue_free()
	await process_frame
	if failures == 0: print("CAMPAIGN_SERVICE_TOGGLE_PASS")
	quit(0 if failures == 0 else 1)
