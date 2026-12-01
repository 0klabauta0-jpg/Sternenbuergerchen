extends SceneTree
## Paket A (Spielfluss 30.11.): A1 ein neues Spiel beginnt in der Heimatbasis ohne offenen Streifen; A2 die Leiste hat genau einen
## Eintrag "Leute & Material" (Zeichen personnel), die alten Knoten Navigate_personnel/Navigate_squad/BaseAction_inventory bleiben
## auffindbar (Squad und Lager unsichtbar) und loesen das Oeffnen des Streifens "people" aus. Echter Kampagnenstart, kopflos.
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	# A1: nichts bedient, nur gewartet; das Spiel muss ruhig auf dem Basisbild stehen.
	await _settle(40)
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Control = screen.get("_operations_presenter")
	var rail: Control = presenter.get("_shell_rail")
	var drawer: Control = presenter.get("_shell_drawer")
	_check(String(screen.get("_operations_mode")) == "base", "A1: Ansicht beim Start ist 'base' (beobachtet %s)" % String(screen.get("_operations_mode")))
	_check(String(presenter.get("_mode")) == "base", "A1: Darstellung steht auf 'base' (beobachtet %s)" % String(presenter.get("_mode")))
	_check(String(drawer.call("current_id")).is_empty(), "A1: kein Streifen offen beim Start (beobachtet '%s')" % String(drawer.call("current_id")))
	_check(String(rail.call("active_id")) == "base", "A1: aktiver Leisteneintrag ist Basis (beobachtet %s)" % String(rail.call("active_id")))
	# A2: genau ein sichtbarer Eintrag fuer Leute und Material, keine Doppelten.
	presenter.call("set_nav_collapsed", false)
	await _settle(6)
	var people_entries := 0
	var old_visible: Array = []
	for button: Button in presenter.get("_nav_items"):
		var label := String(button.get_meta("nav_label", ""))
		if not button.is_visible_in_tree():
			continue
		if label == "Leute & Material":
			people_entries += 1
		if label in ["Personal", "Trupp", "Lager"]:
			old_visible.append(label)
	_check(people_entries == 1, "A2: genau ein sichtbarer Eintrag 'Leute & Material' (%d)" % people_entries)
	_check(old_visible.is_empty(), "A2: Personal, Trupp und Lager stehen nicht mehr einzeln in der Leiste (%s)" % str(old_visible))
	var people_button: Button = flow.find_child("Navigate_personnel", true, false) as Button
	_check(people_button != null and people_button.is_visible_in_tree() and String(people_button.get_meta("nav_icon_key", "")) == "personnel", "A2: Navigate_personnel ist der sichtbare Eintrag mit dem Zeichen personnel")
	# Alte Knotennamen: auffindbar, Squad und Lager unsichtbar, jeder oeffnet den Streifen "people" und markiert den einen Eintrag.
	for target: String in ["Navigate_personnel", "Navigate_squad", "BaseAction_inventory"]:
		screen.call("request_operation", "navigate", {"mode": "base"})
		await _settle(6)
		var node: Button = flow.find_child(target, true, false) as Button
		_check(node != null, "A2: Knoten %s ist auffindbar" % target)
		if node == null:
			continue
		_check(node.is_visible_in_tree() == (target == "Navigate_personnel"), "A2: %s Sichtbarkeit wie vorgesehen (sichtbar=%s)" % [target, str(node.is_visible_in_tree())])
		node.pressed.emit()
		await _settle(12)
		_check(String(drawer.call("current_id")) == "people" and String(drawer.call("current_kind")) == "strip", "A2: %s oeffnet den Streifen 'people' (beobachtet '%s')" % [target, String(drawer.call("current_id"))])
		_check(String(rail.call("active_id")) == "personnel", "A2: %s markiert 'Leute & Material' (beobachtet %s)" % [target, String(rail.call("active_id"))])
	# Zurueck aufs Basisbild: der Streifen schliesst sich wieder.
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(10)
	_check(String(drawer.call("current_id")).is_empty(), "Basisbild: Streifen wieder zu")
	flow.queue_free()
	await process_frame
	print("SPIELFLUSS_A passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
