extends RefCounted
## Kampfgedaechtnis-Block des Einsatzstands (docs/tasks/GEFECHTS_SAVE_FEUERPAUSE_2026_12_05.md). Besitzt keinen Zustand: Die Teile
## gehoeren dem CombatLoopDriver und seinen Komponenten (ContactTracker, OverwatchController, SuppressionTracker, CombatAmmo) sowie
## dem Einsatz-Vorrat am SimulationRoot. Dieser Baustein bindet sie an den Takt des Lebenszyklus-Blocks und reicht sie beim Fortsetzen
## in Prepare/Validate/Publish an den Driver zurueck. Gespeichert wird nur in einer Feuerpause (get_checkpoint_fire_pause_blocker).
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const SCHEMA := "mission_combat_memory.v1"

class PreparedCombatMemory extends RefCounted:
	pass

var _preparations: Dictionary = {}

static func export_block(sim: Node, driver: Node) -> Dictionary:
	if not is_instance_valid(sim) or not is_instance_valid(driver) or not driver.has_method("export_checkpoint_combat_memory"): return _reject("mission_combat_unsupported")
	var exported: Dictionary = driver.call("export_checkpoint_combat_memory")
	if not exported.get("ok", false): return exported
	var encoded := CODEC.encode_value(exported.memory)
	if not encoded.ok: return _reject("invalid_combat_memory")
	return {"ok":true, "schema":SCHEMA, "tick":int(sim.get("tick_counter")), "payload":encoded.value}

## lifecycle_tick: Takt des im selben Stand gespeicherten Lebenszyklus-Blocks. unit_ids: alle wiederhergestellten Akteure.
func prepare_restore(sim: Node, driver: Node, block: Variant, lifecycle_tick: Variant, unit_ids: Array) -> Dictionary:
	if not is_instance_valid(sim) or not is_instance_valid(driver) or not driver.has_method("validate_checkpoint_combat_memory") or not driver.has_method("publish_checkpoint_combat_memory"): return _reject("mission_combat_unsupported")
	if not block is Dictionary or block.size() != 4 or not block.has_all(["ok", "schema", "tick", "payload"]) or block.ok != true or block.schema != SCHEMA: return _reject("invalid_combat_memory")
	if typeof(block.tick) not in [TYPE_INT, TYPE_FLOAT] or typeof(lifecycle_tick) not in [TYPE_INT, TYPE_FLOAT] or float(block.tick) != float(lifecycle_tick) or float(block.tick) < 0.0: return _reject("combat_memory_tick_mismatch")
	var decoded := CODEC.decode_value(block.payload)
	if not decoded.ok or not decoded.value is Dictionary: return _reject("invalid_combat_memory")
	var checked: Dictionary = driver.call("validate_checkpoint_combat_memory", decoded.value, unit_ids)
	if not checked.get("ok", false): return checked
	for id in _preparations.keys():
		if _preparations[id].handle.get_ref() == null: _preparations.erase(id)
	if _preparations.size() >= 32: return _reject("combat_memory_capacity")
	var handle := PreparedCombatMemory.new()
	_preparations[handle.get_instance_id()] = {"handle":weakref(handle), "sim":weakref(sim), "driver":weakref(driver), "source_tick":int(sim.get("tick_counter")), "memory":decoded.value}
	return {"ok":true, "prepared":handle}

func validate_restore(handle: RefCounted) -> Dictionary:
	if handle == null or not _preparations.has(handle.get_instance_id()): return _reject("combat_memory_unknown")
	var record: Dictionary = _preparations[handle.get_instance_id()]
	var sim: Node = record.sim.get_ref()
	var driver: Node = record.driver.get_ref()
	if record.handle.get_ref() != handle or not is_instance_valid(sim) or not is_instance_valid(driver) or int(sim.get("tick_counter")) != record.source_tick: return _reject("combat_memory_changed")
	return {"ok":true}

## Nach dem Lebenszyklus-Block veroeffentlichen: Der hat das Aufbau-Gedaechtnis der frischen Szene verworfen und den Takt gesetzt.
func _publish_restore(handle: RefCounted) -> void:
	var record: Dictionary = _preparations[handle.get_instance_id()]
	_preparations.erase(handle.get_instance_id())
	var driver: Node = record.driver.get_ref()
	driver.call("publish_checkpoint_combat_memory", record.memory)

static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason}
