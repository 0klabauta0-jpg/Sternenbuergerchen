class_name UiSound
extends RefCounted
## Die sechs Bedientöne der Oberfläche (Paket O3) als benannte Aufrufe über den vorhandenen Tonweg
## (AudioEventBus.emit_ui_action). Kein neuer Dienst, keine neuen Tondateien; nur eine feste Zuordnung.
##
## Name         action_type   Ereignis     Datei (Kenney, res://Assets/used/audio/kenney_all_in_one/ui/)
## Klick        click         ui_click     ui_click_soft_01.ogg
## Ablegen      switch        ui_switch    ui_switch_soft_01.ogg
## Bestätigen   confirm       ui_confirm   ui_click_soft_01.ogg          (wie Klick, Auswahl Björn 30.11.2026)
## Abgelehnt    reject        ui_cancel    ui_cancel_back_01_fein.ogg
## Meldung      hover         ui_hover     ui_notify_bong_01_fein.ogg
## Alarm        warning       ui_warning   ui_warning_error_05_fein.ogg
## Die Dateien und Lautstärken stehen in data/audio_sfx_catalog.json (Auswahl: docs/reports/ui_toene_werkbank_20261130.html).

const KLICK: String = "klick"
const ABLEGEN: String = "ablegen"
const BESTAETIGEN: String = "bestaetigen"
const ABGELEHNT: String = "abgelehnt"
const MELDUNG: String = "meldung"
const ALARM: String = "alarm"
## Gemerkter AudioEventBus (Review HU8); ungetypt, weil er freigegeben sein kann.
static var _cached_bus = null

const ALL_KINDS: PackedStringArray = [KLICK, ABLEGEN, BESTAETIGEN, ABGELEHNT, MELDUNG, ALARM]

## Name -> action_type, wie ihn AudioEventBus.emit_ui_action versteht.
const ACTION_TYPES: Dictionary = {
	KLICK: "click",
	ABLEGEN: "switch",
	BESTAETIGEN: "confirm",
	ABGELEHNT: "reject",
	MELDUNG: "hover",
	ALARM: "warning",
}

## Name -> erwartetes Ereignis im Katalog (zur Prüfung).
const EVENT_IDS: Dictionary = {
	KLICK: "ui_click",
	ABLEGEN: "ui_switch",
	BESTAETIGEN: "ui_confirm",
	ABGELEHNT: "ui_cancel",
	MELDUNG: "ui_hover",
	ALARM: "ui_warning",
}


static func action_type(kind: String) -> String:
	return String(ACTION_TYPES.get(kind, "click"))


## Spielt den Ton über den vorhandenen Ereignisdienst. context_node: irgendein Knoten im Baum (zum Finden des Dienstes).
## Ohne Dienst oder ohne Baum bleibt es still. Gibt das Ergebnis des Dienstes zurück (leer, wenn nichts gespielt werden konnte).
static func play(kind: String, context_node: Node, action_id: String = "") -> Dictionary:
	var bus: Node = find_bus(context_node)
	if bus == null:
		return {}
	var id: String = action_id if not action_id.is_empty() else kind
	return bus.call("emit_ui_action", action_type(kind), {
		"action_id": id,
		"unit_id": "ui_sound",
		"dedupe_key": "ui_sound:%s:%s" % [kind, id],
		"dedupe_window_msec": 40,
		"cooldown_msec": 0,
		"polyphony_limit": 4,
	})


static func find_bus(context_node: Node) -> Node:
	if context_node == null or not is_instance_valid(context_node) or not context_node.is_inside_tree():
		return null
	# Review HU8: den Bus einmal suchen und merken (jeder Klick lief sonst durch den ganzen Baum).
	if is_instance_valid(_cached_bus) and not _cached_bus.is_queued_for_deletion() and _cached_bus.is_inside_tree() and _cached_bus.get_tree() == context_node.get_tree():
		return _cached_bus
	_cached_bus = null
	var bus: Node = context_node.get_tree().root.find_child("AudioEventBus", true, false)
	if bus != null and bus.has_method("emit_ui_action"):
		_cached_bus = bus
		return bus
	return null
