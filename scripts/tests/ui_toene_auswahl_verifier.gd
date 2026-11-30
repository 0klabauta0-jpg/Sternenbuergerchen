extends SceneTree
## Sichert die Bedienton-Auswahl vom 30.11.2026 (docs/tasks/UI_TOENE_WERKBANK_2026_11_30.md):
## Je UI-Ereignis genau ein Katalogeintrag mit der gewählten Datei und Lautstärke, Dateien vorhanden und importiert,
## und der AudioEventBus spielt jede der sechs Rollen aus UiSound über diesen Eintrag.

const CATALOG_PATH: String = "res://data/audio_sfx_catalog.json"
const UI_DIR: String = "res://Assets/used/audio/kenney_all_in_one/ui/"
const AUDIO_EVENT_BUS_SCRIPT: GDScript = preload("res://scripts/audio/audio_event_bus.gd")

## planned_event -> [Datei, default_volume_db]
const ERWARTET: Dictionary = {
	"ui_click": ["ui_click_soft_01.ogg", -9.0],
	"ui_confirm": ["ui_click_soft_01.ogg", -9.0],
	"ui_switch": ["ui_switch_soft_01.ogg", -11.0],
	"ui_cancel": ["ui_cancel_back_01_fein.ogg", 0.0],
	"ui_hover": ["ui_notify_bong_01_fein.ogg", 0.0],
	"ui_warning": ["ui_warning_error_05_fein.ogg", 0.0],
}

var _audio_id_by_event: Dictionary = {}
var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("=== UI-Toene Auswahl Verifier ===")
	_test_catalog()
	await _test_bus_plays_all_kinds()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		print("FAIL")
		quit(1)
	else:
		print("ALL TESTS PASSED")
		quit(0)


func _test_catalog() -> void:
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	_assert(file != null, "Katalog lesbar")
	if file == null:
		return
	var catalog: Dictionary = Dictionary(JSON.parse_string(file.get_as_text()))
	var by_event: Dictionary = {}
	for entry_variant in Array(catalog.get("entries", [])):
		var entry: Dictionary = Dictionary(entry_variant)
		if String(entry.get("category", "")) != "ui":
			continue
		var event_id: String = String(entry.get("planned_event", ""))
		by_event[event_id] = Array(by_event.get(event_id, [])) + [entry]
	for event_id in ERWARTET.keys():
		var entries: Array = Array(by_event.get(event_id, []))
		_assert(entries.size() == 1, "%s hat genau einen UI-Eintrag" % event_id)
		if entries.is_empty():
			continue
		var entry: Dictionary = Dictionary(entries[0])
		_audio_id_by_event[event_id] = String(entry.get("audio_id", ""))
		var expected: Array = Array(ERWARTET[event_id])
		var path: String = UI_DIR + String(expected[0])
		_assert(String(entry.get("path", "")) == path, "%s nutzt %s" % [event_id, expected[0]])
		_assert(is_equal_approx(float(entry.get("default_volume_db", 99.0)), float(expected[1])), "%s Lautstaerke %s dB" % [event_id, expected[1]])
		_assert(ResourceLoader.exists(path), "%s Datei importiert" % event_id)


func _test_bus_plays_all_kinds() -> void:
	var bus: Node = AUDIO_EVENT_BUS_SCRIPT.new()
	bus.name = "AudioEventBus"
	root.add_child(bus)
	await process_frame
	var now: int = 10000
	for kind in UiSound.ALL_KINDS:
		now += 1000
		var result: Dictionary = Dictionary(bus.call("emit_ui_action", UiSound.action_type(kind), {"now_msec": now, "action_id": "verifier_%s" % kind}))
		var expected_event: String = String(UiSound.EVENT_IDS[kind])
		_assert(String(result.get("event_id", "")) == expected_event, "%s -> %s" % [kind, expected_event])
		_assert(bool(result.get("played", false)), "%s wird gespielt" % kind)
		_assert(String(result.get("audio_id", "")) == String(_audio_id_by_event.get(expected_event, "?")), "%s nutzt Katalogeintrag %s" % [kind, _audio_id_by_event.get(expected_event, "?")])
	if bus.has_method("shutdown_for_tests"):
		bus.call("shutdown_for_tests")
	bus.queue_free()


func _assert(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)
