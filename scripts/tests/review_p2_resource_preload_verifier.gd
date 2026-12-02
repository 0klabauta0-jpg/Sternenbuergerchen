extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript = preload("res://scripts/terrain/landscape_kulisse.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
var passed := 0
var failed := 0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func run() -> void:
	var client := Node.new()
	root.add_child(client)
	K.call("acquire_preload_client", client)
	var pending: int = K.call("get_pending_preload_count")
	check(pending == K.TYPES.size(), "eigener Vorladebesitzer verfolgt jede neu gestartete Anfrage")
	K.call("preload_scenes")
	check(int(K.call("get_pending_preload_count")) == pending, "wiederholtes Vorladen startet keine Doppelanfragen")
	var key: String = String(K.TYPES.keys()[0])
	var scene: PackedScene = K.call("_scene", key)
	check(scene != null and int(K.call("get_pending_preload_count")) == pending - 1, "normale Kulissennutzung konsumiert ihren Eintrag genau einmal")
	K.call("collect_preloaded_scenes", true)
	check(int(K.call("get_pending_preload_count")) == 0, "endgueltiger Dienstabbau holt alle eigenen Vorladungen ab")
	K.call("preload_scenes")
	check(int(K.call("get_pending_preload_count")) == 0 and K.call("_scene", key) == scene, "abgeholte Modelle bleiben fuer wiederholte Nutzung verfuegbar")
	K.call("release_preload_client",client,true)
	client.queue_free()
	await process_frame
	print("REVIEW_P2_RESOURCE_PRELOAD passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)
