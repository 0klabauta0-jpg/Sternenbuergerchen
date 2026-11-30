extends SceneTree
## RF-S1 (30.11.2026): BasePersonnelRuntime ist Owner des Turmschuetzensitzes. Kein HomebaseScreen, kein Flow:
## nur Laufzeit-Objekt mit kleinen Lese-Attrappen (Schiffsdefinition, Pilot, Trupp-Payload).
## Besetzen, Wechsel, Freigabe, anderweitig zugeteilte Person, Austritt, Export/Wiederherstellung, alter Stand ohne Feld.
const RUNTIME = preload("res://scripts/core/base_personnel_runtime.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)
class FlowStub extends Node:
	var definitions := {
		"cutlass_1": {"craft_id": "cutlass_1", "model_id": "cutlass", "crew_capacity": 8, "craft_type": "dropship"},
		"cutlass_2": {"craft_id": "cutlass_2", "model_id": "cutlass", "crew_capacity": 8, "craft_type": "dropship"},
		"small_1": {"craft_id": "small_1", "model_id": "", "crew_capacity": 2, "craft_type": "shuttle"},
	}
	func _find_homebase_aircraft_definition(id: String) -> Dictionary: return Dictionary(definitions.get(id, {})).duplicate(true)
class ScreenStub extends Node:
	var pilots := {"cutlass_1": "pilot_a", "cutlass_2": "pilot_b"}
	var teams := {"cutlass_1": ["t1"], "cutlass_2": ["t2"]}
	var members := {"t1": ["pilot_a", "u1", "u2"], "t2": ["pilot_b", "u3"]}
	func _get_assigned_pilot_id(id: String) -> String: return String(pilots.get(id, ""))
	func _get_homebase_direct_payload_fireteam_ids_for_craft_raw(id: String) -> PackedStringArray: return PackedStringArray(teams.get(id, []))
	func _get_member_unit_ids_for_fireteam(id: String) -> PackedStringArray: return PackedStringArray(members.get(id, []))
func _init() -> void: call_deferred("_run")
func _run() -> void:
	var flow := FlowStub.new()
	var screen := ScreenStub.new()
	var owner: Node = RUNTIME.new()
	owner.set("_flow", flow)
	owner.set("_screen", screen)
	# Besetzen
	var r: Dictionary = owner.call("assign_gunner", "cutlass_1", "u1")
	check(r.get("ok", false) and owner.call("get_gunner_id", "cutlass_1") == "u1", "Besetzen: u1 sitzt auf dem Turmplatz von cutlass_1")
	check(bool(owner.call("assign_gunner", "cutlass_1", "u1").get("unchanged", false)), "Gleiche Person erneut: ok, unveraendert")
	# Ablehnungen
	check(owner.call("assign_gunner", "cutlass_1", "u2").get("reason") == "gunner_taken", "Belegter Platz wird abgelehnt")
	check(owner.call("assign_gunner", "cutlass_1", "pilot_a").get("reason") == "pilot_seat", "Pilot kann nicht Turmschuetze sein")
	check(owner.call("assign_gunner", "cutlass_1", "u3").get("reason") == "not_in_payload", "Person ausserhalb des Schiffs wird abgelehnt")
	check(owner.call("assign_gunner", "small_1", "u1").get("reason") == "no_gunner_seat", "Schiff ohne Turmplatz lehnt ab")
	check(owner.call("assign_gunner", "unbekannt", "u1").get("reason") == "no_gunner_seat", "Unbekanntes Schiff lehnt ab")
	check(owner.call("assign_gunner", "", "u1").get("reason") == "invalid_gunner", "Leere Schiffskennung lehnt ab")
	# Anderweitig zugeteilt
	screen.teams["cutlass_2"] = ["t2", "t1"]
	check(owner.call("assign_gunner", "cutlass_2", "u1").get("reason") == "gunner_elsewhere", "Person ist schon Turmschuetze eines anderen Schiffs")
	screen.teams["cutlass_2"] = ["t2"]
	# Wechsel: Besetzer verlaesst den Payload -> Platz wird frei
	screen.members["t1"] = ["pilot_a", "u2"]
	check(owner.call("get_checkpoint_gunner_id", "cutlass_1") == "", "Besetzer nicht mehr im Payload: Export liefert leer")
	r = owner.call("assign_gunner", "cutlass_1", "u2")
	check(r.get("ok", false) and owner.call("get_gunner_id", "cutlass_1") == "u2", "Wechsel auf u2, weil u1 nicht mehr im Schiff steht")
	# Freigabe
	check(owner.call("release_gunner", "cutlass_1") and owner.call("get_gunner_id", "cutlass_1") == "", "Freigabe leert den Platz")
	check(not owner.call("release_gunner", "cutlass_1"), "Zweite Freigabe meldet nichts zu tun")
	# Austritt
	screen.members["t1"] = ["pilot_a", "u1", "u2"]
	owner.call("assign_gunner", "cutlass_1", "u1")
	owner.call("assign_gunner", "cutlass_2", "u3")
	check(owner.call("release_gunner_units", PackedStringArray(["u1", "fremd"])) == 1 and owner.call("get_gunner_id", "cutlass_1") == "", "Austritt gibt genau den Sitz der austretenden Person frei")
	check(owner.call("get_gunner_id", "cutlass_2") == "u3", "Austritt laesst andere Schiffe unberuehrt")
	# Export ohne Bildschirm-Kopie: Owner-Zustand, validiert beim Schreiben
	owner.call("assign_gunner", "cutlass_1", "u2")
	check(owner.call("get_checkpoint_gunner_id", "cutlass_1") == "u2" and owner.call("get_checkpoint_gunner_id", "cutlass_2") == "u3", "Export nennt beide Turmschuetzen aus dem Owner")
	# Ohne Payload-Leser (kein Bildschirm): Owner exportiert seinen eigenen Zustand
	owner.set("_screen", null)
	check(owner.call("get_checkpoint_gunner_id", "cutlass_1") == "u2", "Ohne Bildschirm exportiert der Owner seinen eigenen Zustand")
	# Wiederherstellung in neuem Owner (ohne Bildschirm)
	var fresh: Node = RUNTIME.new()
	fresh.set("_flow", flow)
	check(fresh.call("restore_checkpoint_gunner", "cutlass_1", "u2") and fresh.call("get_checkpoint_gunner_id", "cutlass_1") == "u2", "Wiederherstellung in neuem Owner ohne Bildschirm")
	check(not fresh.call("restore_checkpoint_gunner", "small_1", "u2"), "Wiederherstellung auf Schiff ohne Turmplatz bleibt leer")
	# Alter Stand ohne Feld: leere Kennung leert den Platz
	check(not fresh.call("restore_checkpoint_gunner", "cutlass_1", "") and fresh.call("get_gunner_id", "cutlass_1") == "", "Alter Stand ohne Feld: Platz leer")
	# Mit Bildschirm: Pilot und Fremde werden beim Wiederherstellen abgelehnt
	fresh.set("_screen", screen)
	check(not fresh.call("restore_checkpoint_gunner", "cutlass_1", "pilot_a") and not fresh.call("restore_checkpoint_gunner", "cutlass_1", "u3"), "Wiederherstellung lehnt Pilot und Fremde ab")
	for n in [owner, fresh, flow, screen]: n.free()
	print("GUNNER_OWNER_RF_S1 checks=%d failures=%d passed=%d" % [checks, failures, checks - failures])
	quit(1 if failures else 0)
