extends SceneTree
## Kopflos: Code-Review 04.12., ST7 und ST8 (Ladedienst).
## ST7: Wechselt jemand waehrend des Hintergrundladens direkt die Szene (Lobby/Meta/Kartenbau nach ERR_BUSY), schaltet der Dienst
##      danach nicht mehr auf sein altes Ziel um und gibt den angehaltenen Baum frei.
## ST8: Eine externe Wartezeit (Ladebild "Einsatzstand wird geladen") endet, wenn die Szene ihres Aufrufers ersetzt wird.
const TARGET_A: String = "user://ladedienst_st7_a.tscn"
const TARGET_B: String = "user://ladedienst_st7_b.tscn"
const TARGET_C: String = "user://ladedienst_st7_c.tscn"
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _make_target(path: String, node_name: String) -> bool:
	var node := Node.new()
	node.name = node_name
	var packed := PackedScene.new()
	var ok: bool = packed.pack(node) == OK and ResourceSaver.save(packed, path) == OK
	node.free()
	return ok


func _frames(count: int) -> void:
	for i in count: await process_frame


func _scene_name() -> String:
	return String(current_scene.name) if current_scene != null else "keine"


func _run() -> void:
	var service: Node = root.get_node_or_null("SceneLoadingService")
	_check(service != null, "Autoload SceneLoadingService vorhanden")
	if service == null:
		quit(1)
		return
	_check(_make_target(TARGET_A, "St7A") and _make_target(TARGET_B, "St7B") and _make_target(TARGET_C, "St7C"), "Zielszenen gespeichert")
	change_scene_to_file(TARGET_C)
	await _frames(3)
	_check(_scene_name() == "St7C", "Ausgangsszene C ist aktuell")

	# ST7: Hintergrundladen von A laeuft, dann direkter Wechsel nach B (wie der Rueckfall nach 120 Bildern ERR_BUSY).
	var request: int = int(service.call("change_scene", TARGET_A, {"force_threaded": true}))
	_check(request == OK, "ST7: Hintergrundladen von A gestartet (%d)" % request)
	change_scene_to_file(TARGET_B)
	for i in range(240):
		await process_frame
		if not bool(service.call("is_loading")): break
	await _frames(4)
	_check(_scene_name() == "St7B", "ST7: nach dem direkten Wechsel bleibt B aktuell (ist %s)" % _scene_name())
	_check(not bool(service.call("is_loading")), "ST7: der Dienst laedt nicht mehr")
	_check(not paused, "ST7: der Baum ist nicht angehalten")

	# ST8: Wartezeit beginnt in Szene B; B wird ersetzt, ohne dass end_external_wait gerufen wird.
	service.call("begin_external_wait", "Einsatzstand wird geladen", "campaign")
	_check(bool(service.call("is_external_wait")), "ST8: Wartezeit laeuft")
	change_scene_to_file(TARGET_C)
	await _frames(6)
	_check(_scene_name() == "St7C", "ST8: Szene C ist aktuell")
	_check(not bool(service.call("is_external_wait")), "ST8: die Wartezeit endet mit der Szene ihres Aufrufers")
	# Gepaarter Fall: Wartezeit in C, Ende normal gerufen.
	service.call("begin_external_wait", "Einsatzstand wird geladen", "campaign")
	await _frames(3)
	_check(bool(service.call("is_external_wait")), "ST8: ohne Szenenwechsel bleibt die Wartezeit bestehen")
	service.call("end_external_wait")
	_check(not bool(service.call("is_external_wait")), "ST8: end_external_wait beendet sie wie bisher")

	for path in [TARGET_A, TARGET_B, TARGET_C]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LADEDIENST_ST7_ST8 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
