extends SceneTree
## Skirmish-Startbudget-Dialog: Die umbrechende Beschreibung darf das Fenster beim ersten Oeffnen nicht auf mehrere tausend
## Pixel strecken (vorher 2861 px hoch bei 1920x1080). Erwartet: Fenster hoechstens so hoch wie angefordert (500 px) bzw.
## wie sein Inhalt, Beschreibung mehrzeilig, aber vollstaendig im Fenster, Budgetknoepfe sichtbar im Fenster. Kopflos.
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await _frames(2)
	var dialog: AcceptDialog = load("res://scripts/ui/skirmish_points_dialog.gd").new()
	root.add_child(dialog)
	dialog.popup_centered(Vector2i(740, 500))
	await _frames(4)
	print("INFO: Fenster %s, Inhalt min %s" % [dialog.size, dialog.get_contents_minimum_size()])
	_check(dialog.size.y <= 500, "Fenster nicht hoeher als angefordert (%d px)" % dialog.size.y)
	_check(dialog.size.x >= int(dialog.get_contents_minimum_size().x) and dialog.size.x >= 580, "Fenster breit genug fuer die Beschreibung (%d px)" % dialog.size.x)
	var description: Label = null
	for node: Node in dialog.find_children("*", "Label", true, false):
		if (node as Label).text.begins_with("Starte an deiner Basis"):
			description = node
	_check(description != null and description.get_line_count() >= 2 and description.size.y < 200, "Beschreibung umbricht in wenige Zeilen (%s)" % [description.size if description != null else "-"])
	var window_rect := Rect2(Vector2.ZERO, Vector2(dialog.size))
	for budget: String in ["StartBudget1000", "StartBudget1500"]:
		var button := dialog.find_child(budget, true, false) as Button
		_check(button != null and window_rect.encloses(Rect2(button.position + (button.get_parent() as Control).position, button.size)), "%s liegt im Fenster" % budget)
	# Zweites Oeffnen: gleiches Ergebnis.
	dialog.hide()
	await _frames(2)
	dialog.popup_centered(Vector2i(740, 500))
	await _frames(4)
	_check(dialog.size.y <= 500, "Zweites Oeffnen: Fenster nicht hoeher als angefordert (%d px)" % dialog.size.y)
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
