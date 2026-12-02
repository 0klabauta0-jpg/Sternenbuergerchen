extends SceneTree
const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func event(id: String, time: int, text: String = "Meldung") -> Dictionary:
	return {"event_id":id,"event_type":"needs_orders","created_msec":time,"short_text":text}
func run() -> void:
	var owner = LOG.new()
	if not owner.has_method("get_projection_delta"):
		check(false,"Owner liefert revisionsbasierte Indexaenderungen")
		print("REVIEW_R13_INDEX_DELTA passed=%d failed=%d" % [passed, failed]); quit(1); return
	owner.configure({"max_entries":2})
	owner.ingest_events([event("a",1),event("b",2)])
	var rev: int = owner.get_revision()
	owner.ingest_events([event("c",3)])
	var delta: Dictionary = owner.call("get_projection_delta",rev)
	check(not delta.reset and delta.removed_ids == ["a"] and delta.upserts.size() == 1 and delta.upserts[0].event_id == "c", "Hinzufuegen und Kuerzen liefern nur geaenderte IDs")
	delta.upserts[0].short_text = "fremd"
	check(owner.get_entries_by_ids(["c"])[0].short_text == "Meldung", "Delta gibt keine veränderbaren Ownerdaten frei")
	rev = owner.get_revision()
	owner.reset()
	owner.ingest_events([event("c",4,"neuer Inhalt")])
	delta = owner.call("get_projection_delta",rev)
	check(not delta.reset and delta.removed_ids.has("b") and delta.upserts.size() == 1 and delta.upserts[0].event_id == "c" and delta.upserts[0].short_text == "neuer Inhalt", "Reset und wiederverwendete ID ergeben aktuellen Inhalt")
	rev = owner.get_revision()
	for i in 70: owner.ingest_events([event("z%02d" % i,10+i)])
	delta = owner.call("get_projection_delta",rev)
	check(delta.reset and delta.entries.size() == 2, "ueberschrittene Delta-Historie faellt sicher auf vollstaendigen Index zurueck")
	print("REVIEW_R13_INDEX_DELTA passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)
