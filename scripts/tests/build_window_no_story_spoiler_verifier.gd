extends SceneTree
## Playtest 06.12.2026: Das Bauen-Fenster nimmt die Geschichte nicht vorweg. Vor der Pilotenrettung steht dort keine
## Karte "Zweites Landepad" und kein Text, der die Mission nennt; der Wohncontainer bleibt sichtbar.
## Nach der Rettung (recruited_pilot) erscheint die Karte. Start: godot_console.exe --headless --path . -s <diese Datei>

const SPOILER_WORDS: Array[String] = ["Pilotenrettung", "Rettung", "Zweites Landepad"]

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _settle(frames: int = 10) -> void:
	for i in frames:
		await process_frame


## Sichtbare Texte (Label, Button, Tooltips sichtbarer Knoten) im Bauen-Fenster.
func _visible_texts(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	if node is Control and not (node as Control).tooltip_text.is_empty():
		out.append((node as Control).tooltip_text)
	for child in node.get_children():
		_visible_texts(child, out)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(30)
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	presenter.call("_open_base_management", "build")
	await _settle(12)
	var view: Control = presenter.get("_services_view")
	var buttons: Dictionary = view.get("_campaign_buttons")
	_check(not (buttons.campaign_build_pad.card as Control).is_visible_in_tree(), "vor der Rettung: keine Karte 'Zweites Landepad'")
	_check((buttons.campaign_build_housing.card as Control).is_visible_in_tree(), "Wohncontainer-Karte bleibt sichtbar")
	var texts: Array = []
	_visible_texts(view, texts)
	var hits: Array = []
	for text: String in texts:
		for word: String in SPOILER_WORDS:
			if text.contains(word):
				hits.append(text)
	_check(hits.is_empty(), "vor der Rettung: kein Story-Text im Bauen-Fenster (gefunden: %s)" % str(hits))
	# Nach der Rettung ist die Karte da (Freischaltung unveraendert).
	var runtime: Node = flow.get("_singleplayer_runtime")
	var campaign: Object = runtime.get("_campaign")
	# Nur fuer den Pruefer: Fortschritt direkt setzen (restore_state verlangt den ganzen Rettungsauftrag).
	var progress: Variant = campaign.get("_progress") if campaign != null else null
	if progress is Dictionary:
		(progress as Dictionary)["recruited_pilot"] = true
		screen.call("request_operation", "navigate", {"mode": "base"})
		await _settle(6)
		presenter.call("_open_base_management", "build")
		await _settle(12)
		_check((buttons.campaign_build_pad.card as Control).is_visible_in_tree(), "nach der Rettung: Karte 'Zweites Landepad' sichtbar")
	else:
		print("INFO: Kampagnenzustand nicht setzbar, Freischaltung nach der Rettung hier nicht geprueft")
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)
