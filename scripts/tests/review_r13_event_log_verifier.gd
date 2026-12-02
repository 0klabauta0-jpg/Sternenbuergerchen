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
	print("REVIEW_R13_EVENT_LOG passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
