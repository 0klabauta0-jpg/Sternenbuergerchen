extends SceneTree
const STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
var failures := 0
func _initialize() -> void:
	var nested: Variant = "leaf"
	for i in 39: nested = [nested]
	var v2 := {"schema":"campaign_active_checkpoint.v2", "wire_encoding":STORE.V2_WIRE_ENCODING, "components":{"test":nested}}
	check(STORE._json_payload(v2), "canonical V2 accepts bounded nested data")
	var wrong: Dictionary = v2.duplicate(true); wrong.wire_encoding = "other"
	check(not STORE._json_payload(wrong), "unknown encoding keeps old depth limit")
	wrong = v2.duplicate(true); wrong["extra"] = true
	check(not STORE._json_payload(wrong), "extra outer field keeps old depth limit")
	wrong = {"schema":"campaign_active_checkpoint.v1", "payload":nested}
	check(not STORE._json_payload(wrong), "V1 keeps old depth limit")
	for i in 15: nested = [nested]
	v2.components.test = nested
	check(not STORE._json_payload(v2), "V2 depth remains bounded")
	var items := []; items.resize(STORE.MAX_ITEMS + 1)
	v2.components.test = items
	check(not STORE._json_payload(v2), "V2 container size remains bounded")
	v2.components.test = "x".repeat(STORE.MAX_BYTES)
	var path := "user://campaigns/test_v2_depth/active.json"
	var result: Dictionary = STORE.save_checkpoint(v2, func(_v): return {"ok":true}, path, Callable(), "missing")
	check(result.get("reason", "") == "checkpoint_too_large" and not FileAccess.file_exists(path), "V2 byte size is enforced before writing")
	print("ACTIVE_STORE_V2_DEPTH failures=", failures)
	quit(0 if failures == 0 else 1)
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
