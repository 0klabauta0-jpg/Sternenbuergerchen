extends SceneTree
## Bildbeleg Hinweiskarte am Pfeil (Task docs/tasks/LEUTE_MATERIAL_EIGNUNG_ZEILE_HINWEIS_2026_12_06.md, Punkt 6).
## Neue Kampagne: (1) "Leute & Material" offen, Schritt "Auftrag annehmen" (Ziel Leiste "Smart Mobile");
## (2) Auftrag angenommen, Schritt "Hier per Drag and Drop ausruesten" am Waffenplatz; (3) wie 2, Karte vom Spieler verschoben.
## Start (ohne --headless): godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/hint_card_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG. Eigenes Profil: APPDATA und SB_REVIEW2_USER_DIR auf einen Wegwerfordner.

var _out := ""
var _tut: Node
var _screen: Control


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int) -> void:
	for i in frames:
		if _tut != null:
			_tut.call("refresh")
		await process_frame


func _node(name: String) -> Control:
	return _screen.find_child(name, true, false) as Control


func _capture(name: String) -> void:
	await create_timer(0.6, true, false, true).timeout
	await _settle(4)
	await RenderingServer.frame_post_draw
	var path := "%s/hinweis_%s_%d.png" % [_out, name, root.size.x]
	print("CAPTURE ", path, " error=", root.get_texture().get_image().save_png(path))


func _run() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	_out = OS.get_environment("SB_UI_OUT").strip_edges()
	if _out.is_empty():
		_out = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	var arrow_script: GDScript = load("res://scripts/ui/campaign_hint_arrow.gd")
	if arrow_script.has_method("forget_user_card_position"):
		arrow_script.call("forget_user_card_position")
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(40)
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("campaign_intro_cards.gd"):
			node.call("skip")
	_screen = flow.get_node("HomebaseScreen")
	_tut = flow.get("_campaign_tutorial")
	var arrows: Object = _tut.call("get_hint_arrows")
	arrows.set("poll_interval_msec", 0)
	var arrow: Control = _tut.call("get_hint_arrow")
	var presenter: Control = _screen.get("_operations_presenter")
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(10)
	presenter.call("set_nav_collapsed", false)
	# (1) Leute & Material offen, Hinweis zeigt auf "Smart Mobile" in der Leiste.
	_node("Navigate_personnel").pressed.emit()
	await _settle(30)
	print("INFO 1 aktiv=%s Karte=%s" % [arrows.call("get_active_hint_id"), arrow.call("get_card_rect")])
	await _capture("1_auftrag_leiste")
	# Auftrag annehmen (wie der Spieler: Smart Mobile, Annehmen).
	_node("Navigate_jobs").pressed.emit()
	for i in 120:
		await _settle(1)
		if _node("AcceptJob") != null and _node("AcceptJob").is_visible_in_tree():
			break
	(_node("AcceptJob") as Button).pressed.emit()
	await _settle(10)
	# (2) Leute & Material, Hinweis am Waffenplatz.
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(10)
	_node("Navigate_squad").pressed.emit()
	await _settle(10)
	await create_timer(1.0, true, false, true).timeout
	await _settle(10)
	print("INFO 2 aktiv=%s Karte=%s Pfeil=%s" % [arrows.call("get_active_hint_id"), arrow.call("get_card_rect"), arrow.call("get_pointer_rect") if arrow.has_method("get_pointer_rect") else ""])
	await _capture("2_ausruesten")
	# (3) Spieler verschiebt die Karte nach links unten.
	if arrow.has_method("move_card_to"):
		arrow.call("move_card_to", Vector2(420.0, 760.0))
		await _settle(10)
		print("INFO 3 Karte=%s" % arrow.call("get_card_rect"))
		await _capture("3_verschoben")
	if arrow_script.has_method("forget_user_card_position"):
		arrow_script.call("forget_user_card_position")
		arrow.call("refresh_layout")
	# (4) R6: Ausruesten wie der Spieler (Pistole auf den Waffenplatz ziehen), dann Versorgung: Pfeil auf "Volltanken".
	var slot: Control = (presenter.get("_inventory_panel").get("_slots") as Control).get_node_or_null("InventorySlot_weapon_1")
	if slot != null:
		slot.emit_signal("payload_dropped", {"source_container_id": "base:homebase", "item_id": "pistol"})
	await _settle(10)
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(20)
	var open_services: Control = _node("OpenBaseServices")
	if open_services != null:
		(open_services as Button).pressed.emit()
	await create_timer(1.5, true, false, true).timeout
	await _settle(20)
	var full: Control = null
	for found: Node in root.find_children("RefuelFull", "Control", true, false):
		if (found as Control).is_visible_in_tree():
			full = found
	var snap: Dictionary = arrow.call("get_layout_snapshot")
	print("INFO 4 aktiv=%s Spitze=%s Volltanken=%s Ziel=%s" % [arrows.call("get_active_hint_id"), snap.get("tip", "-"), full.get_global_rect() if full != null else "-", arrow.call("get_target_rect")])
	await _capture("4_volltanken")
	flow.queue_free()
	await process_frame
	quit(0)
