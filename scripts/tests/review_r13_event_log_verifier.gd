extends SceneTree

const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
const EVENT = preload("res://scripts/tactical/tactical_communication_event.gd")
const RESOLVER = preload("res://scripts/tactical/tactical_communication_resolver.gd")
const SHELL = preload("res://scripts/ui/mission_shell_hud.gd")
var passed := 0
var failed := 0

class ControllerProbe:
	extends Node
	var log = LOG.new()
	var reads := 0
	func get_tactical_event_log_revision() -> int: return log.get_revision()
	func get_tactical_event_log_snapshot(options: Dictionary = {}) -> Array:
		reads += 1
		return log.get_snapshot(options)
	# Gleiche lesende Durchreiche wie MissionTacticalSandboxController (HU2).
	func get_tactical_event_log_entries_since(previous_revision: int) -> Dictionary:
		reads += 1
		var delta: Dictionary = log.get_projection_id_delta(previous_revision)
		var reset: bool = bool(delta.get("reset", false))
		var ids: Array = Array(delta.get("ids", [])) if reset else Array(delta.get("upsert_ids", []))
		return {"revision": int(delta.get("revision", -1)), "reset": reset, "removed_ids": Array(delta.get("removed_ids", [])), "entries": log.get_entries_by_ids(ids)}

## Echter Meldungsstapel (show_toast unverändert), nur ohne Lage am Schiff (HU1).
class StackProbe:
	extends "res://scripts/ui/mission_shell_hud.gd"
	func _ready() -> void:
		_toasts = VBoxContainer.new()
		add_child(_toasts)
	func _place_toasts() -> void: pass

class ShellProbe:
	extends "res://scripts/ui/mission_shell_hud.gd"
	var shown: Array = []
	func _ready() -> void:
		_toasts = VBoxContainer.new()
		add_child(_toasts)
	func _place_toasts() -> void: pass
	func show_toast(value: String, tier: String) -> Control:
		shown.append([value, tier])
		return null

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func event(id: String, when: int) -> Dictionary:
	return RESOLVER.build_event(EVENT.EVENT_CONTACT_REPORT, {"event_id":id,"fireteam_id":"blue","short_text":id,"detail_text":id}, {"now_msec":when})

func ids(entries: Array) -> Array:
	var result := []
	for e: Dictionary in entries: result.append(e.event_id)
	return result

func _run() -> void:
	var log = LOG.new()
	if not log.has_method("get_revision") or not log.has_method("get_snapshot_if_changed"):
		check(false, "Besitzer bietet Revision und nur bei Aenderung kopierte Abfrage")
		print("REVIEW_R13_EVENT_LOG passed=%d failed=%d" % [passed, failed])
		quit(1); return
	var initial: int = log.get_revision()
	check(not bool(log.get_snapshot_if_changed(initial, {"limit":2}).changed), "Stilles Log liefert keine neue Kopie")
	var a: Dictionary = event("a", 2000)
	log.ingest_events([event("c",2000), event("old",1000), a, event("b",2000)])
	var revision: int = log.get_revision()
	check(revision > initial, "Burst aendert Revision")
	check(ids(log.get_snapshot({"limit":2})) == ["a", "b"], "Neueste zuerst mit stabiler ID-Reihenfolge bei gleichem Zeitstempel")
	check(ids(log.get_snapshot({"newest_first":false})) == ["old", "a", "b", "c"], "Aelteste zuerst und Gleichstand konsistent")
	var changed: Dictionary = log.get_snapshot_if_changed(initial, {"limit":2})
	check(changed.changed and changed.revision == revision and ids(changed.entries) == ["a", "b"], "Aenderung liefert nur begrenzte sichtbare Eintraege")
	var original_text: String = String(changed.entries[0].short_text)
	changed.entries[0].short_text = "Fremde Aenderung"
	check(String(log.get_snapshot({"limit":1})[0].short_text) == original_text, "HUD kann die Owner-Daten nicht mutieren")
	log.ingest_events([a])
	check(log.get_revision() == revision and not log.get_snapshot_if_changed(revision).changed, "Duplikat und stille Abfragen erzeugen keine neue Revision")
	log.configure({"max_entries":2})
	check(log.get_revision() > revision and log.get_snapshot().size() == 2, "Kuerzen invalidiert die Revision")
	var after_trim: int = log.get_revision()
	log.reset()
	check(log.get_revision() > after_trim and log.get_snapshot().is_empty(), "Leeren invalidiert die Revision")
	var controller := ControllerProbe.new()
	root.add_child(controller)
	var shell := ShellProbe.new()
	shell.set("_controller", controller)
	root.add_child(shell)
	shell.call("_refresh_toasts")
	shell.call("_refresh_toasts")
	check(controller.reads == 1, "Stilles HUD kopiert Meldungen nur bei geaenderter Revision")
	controller.log.ingest_events([event("new", 3000)])
	shell.call("_refresh_toasts")
	shell.call("_refresh_toasts")
	check(controller.reads == 2 and shell.shown.size() == 1, "Neues Ereignis wird einmal kopiert und einmal angezeigt")
	shell.free()
	controller.free()
	await _check_hu1_stack()
	_check_hu2_catch_up()
	print("REVIEW_R13_EVENT_LOG passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

# ------------------------------------------------------------------ HU1/HU2 (Code-Review 04.12.2026)

func raw(id: String, priority: int, when: int) -> Dictionary:
	return {"event_id": id, "event_type": "contact_report", "priority": priority, "short_text": id, "created_msec": when}

func active_cards(stack: Node) -> Array:
	var result := []
	for card in (stack.call("toasts") as Node).get_children():
		if not bool(card.get_meta("o10_closing", false)): result.append(card)
	return result

func tiers_of(cards: Array) -> Array:
	var result := []
	for card in cards: result.append(String(card.get_meta("o10_tier", "")))
	return result

func texts_of(stack: Node) -> Array:
	var result := []
	for card in active_cards(stack):
		var label := (card as Node).find_child("Text", true, false) as Label
		result.append(label.text if label != null else "")
	return result

func _new_stack() -> Node:
	var stack := StackProbe.new()
	root.add_child(stack)
	return stack

func _check_hu1_stack() -> void:
	# Gefahr-Karte überlebt drei und mehr nachfolgende Meldungen und schließt per Knopf.
	var stack := _new_stack()
	var danger: Control = stack.call("show_toast", "Mann am Boden", "gefahr")
	for i in 4: stack.call("show_toast", "Kontakt %d" % i, "info")
	stack.call("show_toast", "Befehl fehlt", "wichtig")
	var cards := active_cards(stack)
	check(is_instance_valid(danger) and cards.has(danger), "HU1: Gefahr-Karte überlebt fünf nachfolgende Meldungen")
	check(cards.size() <= 3, "HU1: höchstens drei Karten im Stapel (%d)" % cards.size())
	var close: Button = danger.find_child("Bestaetigen", true, false) as Button if is_instance_valid(danger) else null
	if close != null: close.pressed.emit()
	check(close != null and bool(danger.get_meta("o10_closing", false)), "HU1: Gefahr-Karte schließt per „Verstanden\"")
	await create_timer(0.3).timeout
	stack.free()
	# Verdrängung: zuerst Info, dann Wichtig; Gefahr nie.
	stack = _new_stack()
	stack.call("show_toast", "g", "gefahr")
	stack.call("show_toast", "w1", "wichtig")
	stack.call("show_toast", "i1", "info")
	stack.call("show_toast", "w2", "wichtig")
	check(texts_of(stack) == ["g", "w1", "w2"], "HU1: neue Meldung verdrängt zuerst die Info (%s)" % str(texts_of(stack)))
	stack.call("show_toast", "i2", "info")
	check(texts_of(stack) == ["g", "w2", "i2"], "HU1: ohne Info wird die älteste Wichtig-Karte verdrängt (%s)" % str(texts_of(stack)))
	stack.free()
	# Mehr Gefahr-Meldungen als Platz: drei sichtbar, Zähler, die nächste rückt nach Bestätigung nach.
	stack = _new_stack()
	var first: Control = stack.call("show_toast", "g1", "gefahr")
	stack.call("show_toast", "g2", "gefahr")
	var third: Control = stack.call("show_toast", "g3", "gefahr")
	stack.call("show_toast", "g4", "gefahr")
	stack.call("show_toast", "g5", "gefahr")
	var info_on_full: Variant = stack.call("show_toast", "i", "info")
	cards = active_cards(stack)
	check(tiers_of(cards) == ["gefahr", "gefahr", "gefahr"] and texts_of(stack) == ["g1", "g2", "g3"], "HU1: höchstens drei Gefahr-Karten sichtbar, keine verdrängt (%s)" % str(texts_of(stack)))
	check(info_on_full == null, "HU1: Info verdrängt keine Gefahr-Karte (wird nicht eingeblendet)")
	var title: Label = third.find_child("Titel", true, false) as Label if is_instance_valid(third) else null
	check(title != null and title.text.contains("+2 weitere"), "HU1: jüngste Gefahr-Karte zeigt „+2 weitere\" (%s)" % (title.text if title != null else "-"))
	if is_instance_valid(first):
		(first.find_child("Bestaetigen", true, false) as Button).pressed.emit()
	check(texts_of(stack) == ["g2", "g3", "g4"], "HU1: nach Bestätigung rückt die nächste Gefahr nach (%s)" % str(texts_of(stack)))
	await create_timer(0.3).timeout
	stack.free()

func _check_hu2_catch_up() -> void:
	# Mehr als 8 Ereignisse in einem Revisionssprung, kritisches an zweiter Stelle.
	var controller := ControllerProbe.new()
	root.add_child(controller)
	var shell := ShellProbe.new()
	shell.set("_controller", controller)
	root.add_child(shell)
	controller.log.ingest_events([raw("prime", 50, 1000)])
	shell.call("_refresh_toasts")
	var burst := []
	for i in 12: burst.append(raw("burst_%02d" % i, 100 if i == 1 else 50, 2000 + i))
	controller.log.ingest_events(burst)
	shell.call("_refresh_toasts")
	check(shell.shown.has(["burst_01", "gefahr"]), "HU2: 12 Ereignisse in einem Sprung – frühe Gefahr-Meldung erscheint")
	var infos := 0
	for item in shell.shown:
		if item[1] == "info": infos += 1
	check(infos <= 3, "HU2: nach dem Sprung höchstens drei nachgeholte Info-Meldungen (%d)" % infos)
	# Ausgeblendete Oberfläche: keine Abfrage während 12 einzelner Ereignisse, kritisches an zweiter Stelle.
	shell.shown.clear()
	for i in 12: controller.log.ingest_events([raw("hidden_%02d" % i, 100 if i == 1 else 50, 3000 + i)])
	shell.call("_refresh_toasts")
	check(shell.shown.has(["hidden_01", "gefahr"]), "HU2: nach ausgeblendeter Oberfläche erscheint die frühe Gefahr-Meldung")
	# Verlauf überschritten (mehr als 64 Revisionen): Rückfall auf alle IDs, Gefahr trotzdem dabei.
	shell.shown.clear()
	for i in 80: controller.log.ingest_events([raw("long_%02d" % i, 100 if i == 30 else 50, 4000 + i)])
	shell.call("_refresh_toasts")
	check(shell.shown.has(["long_30", "gefahr"]), "HU2: nach langer Pause (Verlauf überschritten) erscheint die Gefahr-Meldung")
	var repeated := false
	for item in shell.shown:
		if String(item[0]).begins_with("burst_") or String(item[0]).begins_with("hidden_") or item[0] == "prime": repeated = true
	check(not repeated, "HU2: Rückfall zeigt schon gesehene Ereignisse nicht erneut")
	shell.shown.clear()
	shell.call("_refresh_toasts")
	controller.log.ingest_events([raw("after", 50, 9000)])
	shell.call("_refresh_toasts")
	shell.call("_refresh_toasts")
	check(shell.shown == [["after", "info"]], "HU2: kein Ereignis wird doppelt gezeigt (%s)" % str(shell.shown))
	# _seen_events bleibt begrenzt.
	for i in 150:
		controller.log.ingest_events([raw("many_%03d" % i, 50, 10000 + i)])
		shell.call("_refresh_toasts")
	var seen: Dictionary = shell.get("_seen_events")
	check(seen.size() <= controller.log.get_entry_count(), "HU2: gesehene IDs bleiben auf den Protokollbestand begrenzt (%d <= %d)" % [seen.size(), controller.log.get_entry_count()])
	shell.free()
	controller.free()
