extends SceneTree
## Review 04.12., Mehrspieler MP3: Die Lobby nennt dem Client den Grund, wenn die Karte zu gross zum Uebertragen ist
## oder das Kartenangebot ungueltig ist. Task: docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md
const LOBBY_SCENE: PackedScene = preload("res://scenes/ui/multiplayer_lobby.tscn")
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	var lobby: Node = LOBBY_SCENE.instantiate()
	root.add_child(lobby)
	for _f in range(3): await process_frame
	var status: Label = lobby.get("_status_label")
	var base: Dictionary = lobby.call("get_session_snapshot")
	for case in [["too_large_for_transfer", "zu groß"], ["invalid_manifest", "ungültig"]]:
		var snap: Dictionary = base.duplicate(true)
		snap["status_text"] = "Verbunden."
		snap["map_transfer"] = {"state": case[0], "requires_consent": false, "can_start_client": false}
		snap["map_manifest"] = {"map_name": "Testkarte"}
		lobby.call("_apply_session_snapshot", snap)
		_check(status.text.contains(case[1]), "MP3 %s: Statuszeile nennt den Grund (%s)" % [case[0], status.text])
	var ok_snap: Dictionary = base.duplicate(true)
	ok_snap["status_text"] = "Verbunden."
	ok_snap["map_transfer"] = {"state": "known", "requires_consent": false, "can_start_client": true}
	lobby.call("_apply_session_snapshot", ok_snap)
	_check(status.text == "Verbunden.", "MP3 bekannte Karte: Statuszeile unveraendert")
	lobby.queue_free()
	await process_frame
	print("=== MP_LOBBY_MAP_HINT_20261205: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
