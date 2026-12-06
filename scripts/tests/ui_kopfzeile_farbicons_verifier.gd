extends SceneTree
## UI_BAUKASTEN_2026_12_06, 2c: Kopfzeile (gemeinsam fuer Basis und Sternkarte) zeigt ab 20 px die farbigen Icons aus dem
## Icon-Satz ungefaerbt: Termine-Knopf "kommendes", Fensterkopf Kasse "credits" bzw. Kommendes "kommendes". Die 16-px-Muenze an
## den Credits bleibt Strichzeichen. Icon-Groessen unveraendert. Leiste: add_entry(..., full_color) faerbt nicht um
## (aktiv WHITE, sonst 72 % deckend); Strich-Eintraege weiter TEXT / TEXT_MUTED. Echter Kampagnenstand, kopflos, Sternkarte.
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


func _is_color_icon(rect: TextureRect, id: String) -> bool:
	return rect != null and rect.texture == CommandIconSet.get_icon(id) and rect.texture != null and rect.modulate == Color.WHITE


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	flow.get_node("HomebaseScreen").call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	flow.call("_show_star_map")
	await _frames(10)
	var screen: Control = flow.get("_star_map_screen") as Control
	var header: Control = screen.get("_shell_header")
	_check(header != null and header.is_visible_in_tree(), "Kopfzeile der Sternkarte sichtbar")
	var time_chip: Control = header.get("_time_chip")
	var time_icon := time_chip.find_child("Zeichen", true, false) as TextureRect
	_check(_is_color_icon(time_icon, "kommendes"), "Termine-Knopf: farbiges Icon kommendes, ungefaerbt")
	_check(time_icon != null and time_icon.custom_minimum_size == Vector2(20, 20), "Termine-Icon bleibt 20 x 20")
	var coin := (header.get("_credits_chip") as Control).find_child("Zeichen", true, false) as TextureRect
	_check(coin != null and coin.texture != CommandIconSet.get_icon("credits") and coin.custom_minimum_size == Vector2(16, 16), "16-px-Muenze bleibt Strichzeichen")
	header.call("_open", "cash")
	await _frames(2)
	var popover_icon: TextureRect = header.get("_popover_icon")
	_check(_is_color_icon(popover_icon, "credits"), "Fensterkopf Kasse: farbiges Icon credits")
	header.call("_open", "calendar")
	await _frames(2)
	_check(_is_color_icon(popover_icon, "kommendes"), "Fensterkopf Kommendes: farbiges Icon kommendes")
	_check(popover_icon.custom_minimum_size == Vector2(20, 20), "Fensterkopf-Icon bleibt 20 x 20")

	# Leiste: vorbereiteter Farbmodus, Strich-Eintraege unveraendert.
	var rail := UiShellRail.new()
	root.add_child(rail)
	rail.add_entry("farbe", CommandIconSet.get_icon("basis"), "Farbe", "", "", false, true)
	rail.add_entry("strich", UiShellIcons.get_icon("base"), "Strich")
	rail.add_entry("farbe2", CommandIconSet.get_icon("handel"), "Farbe 2", "", "", false, true)
	rail.set_active("farbe")
	await _frames(1)
	var entries: Dictionary = rail.get("_entries")
	var on: Color = (Dictionary(entries["farbe"]).icon as TextureRect).modulate
	var idle: Color = (Dictionary(entries["farbe2"]).icon as TextureRect).modulate
	var stroke: Color = (Dictionary(entries["strich"]).icon as TextureRect).modulate
	_check(on == Color.WHITE, "Leiste, Farbicon aktiv: ungefaerbt")
	_check(idle.r == 1.0 and idle.g == 1.0 and idle.b == 1.0 and is_equal_approx(idle.a, 0.72), "Leiste, Farbicon ruhend: nur gedaempft (72 %)")
	_check(stroke == UiTokens.TEXT_MUTED, "Leiste, Strichzeichen ruhend weiter TEXT_MUTED")
	rail.queue_free()
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
