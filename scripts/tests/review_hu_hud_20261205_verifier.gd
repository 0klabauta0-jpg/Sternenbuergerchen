extends SceneTree
## Code-Review 04.12., Gruppe HU (Missions-HUD und Shell): je Befund eine Pruefung.
## HU3 Kontexthilfe ueberlebt den Neuaufbau, HU4 Eckwinkel verschwinden mit der weggescrollten Karte,
## HU5 kein Ablehnungssatz bei angenommenem Befehl, HU7 alter Rahmen nullt den Einzug des neuen nicht,
## HU8 Klickton merkt sich den Audio-Bus.
const PANEL: GDScript = preload("res://scripts/ui/components/personnel_inventory_panel.gd")
const HELP: GDScript = preload("res://scripts/ui/campaign_context_help.gd")
const CORNERS: GDScript = preload("res://scripts/ui/components/ui_selection_corners.gd")
const RESOLVER: GDScript = preload("res://scripts/ui/fireteamleader_feedback_bubble_resolver.gd")
const COPY: GDScript = preload("res://scripts/tactical/tactical_communication_copy.gd")
const HUD: GDScript = preload("res://scripts/ui/mission_shell_hud.gd")
const UI_SOUND: GDScript = preload("res://scripts/ui/ui_sound.gd")

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	# HU8 zuerst: spaetere Teile (Personalfenster, HUD) legen einen echten AudioEventBus an.
	await _hu8()
	await _hu3()
	await _hu4()
	_hu5()
	await _hu7()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _helps(node: Node) -> Array:
	var found: Array = []
	for child: Node in node.find_children("*", "", true, false):
		if child.get_script() == HELP:
			found.append(child)
	return found


func _hu3() -> void:
	var panel: Node = PANEL.new()
	root.add_child(panel)
	await process_frame
	check(_helps(panel).size() == 1, "HU3 Kontexthilfe ist nach dem Bau da")
	panel.call("update_snapshot", {}, {"id": "hu3_unit"}, "", [], true, null)
	await process_frame
	var helps: Array = _helps(panel)
	check(helps.size() == 1 and is_instance_valid(helps[0]) and not (helps[0] as Node).is_queued_for_deletion(), "HU3 Kontexthilfe ueberlebt den ersten Neuaufbau")
	panel.queue_free()
	await process_frame


func _hu4() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(100, 100)
	scroll.size = Vector2(200, 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(180, 0)
	scroll.add_child(list)
	var first: Button = null
	for i in 8:
		var card := Button.new()
		card.custom_minimum_size = Vector2(180, 60)
		list.add_child(card)
		if first == null:
			first = card
	for i in 3:
		await process_frame
	var corners: Control = CORNERS.new().configure(10, 2, 3).attach(first)
	await process_frame
	check(corners.visible, "HU4 Eckwinkel sichtbar, solange die Karte in der Liste steht")
	scroll.scroll_vertical = 300
	for i in 3:
		await process_frame
	check(not corners.visible, "HU4 Eckwinkel aus, wenn die gewaehlte Karte aus der Liste gescrollt ist")
	scroll.scroll_vertical = 0
	for i in 3:
		await process_frame
	check(corners.visible, "HU4 Eckwinkel wieder da nach Zurueckscrollen")
	scroll.queue_free()
	await process_frame


func _hu5() -> void:
	var refusal: String = String(COPY.call("validation_text", "default"))
	var result: Dictionary = RESOLVER.call("build_command_feedback", "hu5_probe_unknown_order", "accepted", null, Vector2.ZERO, {}, {})
	print("HU5_RESULT ", result.get("text", "<keine Blase>"), " refusal=", refusal)
	check(String(result.get("text", "")) != refusal, "HU5 angenommener Befehl ohne Funksatz zeigt nicht den Ablehnungssatz")


func _hu7() -> void:
	var old_hud: Control = HUD.new()
	root.add_child(old_hud)
	await process_frame
	var new_hud: Control = HUD.new()
	root.add_child(new_hud)
	await process_frame
	var wanted: Vector2i = new_hud.call("shell_inset")
	old_hud.queue_free()
	await process_frame
	await process_frame
	check(wanted != Vector2i.ZERO and DropLightLayoutContract.mission_shell_inset == wanted, "HU7 Abbau des alten Rahmens laesst den Einzug des neuen stehen (%s)" % str(DropLightLayoutContract.mission_shell_inset))
	new_hud.queue_free()
	await process_frame
	check(DropLightLayoutContract.mission_shell_inset == Vector2i.ZERO, "HU7 ohne lebenden Rahmen ist der Einzug null")


func _hu8() -> void:
	var context := Node.new()
	root.add_child(context)
	var holder := Node.new()
	root.add_child(holder)
	var fake := FakeBus.new()
	fake.name = "AudioEventBus"
	holder.add_child(fake)
	# Im Baum steht schon ein echter Bus (Autoload-Seite); gefunden wird der erste.
	var first: Node = UI_SOUND.call("find_bus", context)
	if not check(first != null and first.has_method("emit_ui_action"), "HU8 Bus wird gefunden"):
		return
	var old_name: StringName = first.name
	# Umbenennen: eine erneute Baumsuche faende ihn nicht mehr, der gemerkte Bus bleibt gueltig.
	first.name = "AudioEventBusRenamedHu8"
	if first != fake:
		fake.name = "AudioEventBusOtherHu8"
	check(UI_SOUND.call("find_bus", context) == first, "HU8 zweiter Klick nutzt den gemerkten Bus statt einer Baumsuche")
	first.name = old_name
	holder.queue_free()
	context.queue_free()
	await process_frame


class FakeBus extends Node:
	func emit_ui_action(_type: Variant, _payload: Variant) -> Dictionary:
		return {}
