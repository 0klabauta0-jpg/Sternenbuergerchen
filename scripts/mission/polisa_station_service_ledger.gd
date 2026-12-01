extends RefCounted
## MCA-E3 (Missionscontroller-Aufteilung, 30.11.2026): Belegbuch der Polisa-Stationsshuttles.
## Zweck: einzige Quelle fuer Idempotenz-Belege (Schiffsaufnahme, Crew-Uebergabe), Dienstbelege je Schiff
## (Abflug, Ankunft, Ausmusterung, Heimkehr-Aufraeumen, Storno) und halbfertige mehrstufige Commits.
## Lebenszeit: genau eine Controller-/Ortsinstanz (resident ueber Wiederbesuche, neu nach Datei-Continue; nicht gespeichert).
## Owner-Grenze: haelt nur Belege. Pruefungen von Actor/Hex/Visit/Karte und alle Transportmutationen bleiben beim
## Missionscontroller. Kein Node, keine Signale, kein Zugriff auf fremde Objekte.
## Belegform bleibt bitgleich zum frueheren Controllerstand; `controller_id` ist die Instanz-ID des Controllers.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md, Belege: MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_2026_11_30.md

const REQUEST_KINDS := ["craft", "handoff"]
const RECEIPT_KINDS := ["departure", "arrival", "retirement", "home_cleanup", "cancel"]
const PENDING_KINDS := ["retirement", "home_cleanup", "cancel"]

var _controller_instance_id: int = 0
var _station_craft_requests: Dictionary = {}
var _station_handoff_requests: Dictionary = {}
var _station_shuttle_departure_receipts: Dictionary = {}
var _station_shuttle_arrival_receipts: Dictionary = {}
var _station_shuttle_retirement_receipts: Dictionary = {}
var _station_shuttle_retirement_pending: Dictionary = {}
var _station_shuttle_home_cleanup_pending: Dictionary = {}
var _station_shuttle_home_cleanup_receipts: Dictionary = {}
var _station_shuttle_cancel_pending: Dictionary = {}
var _station_shuttle_cancel_receipts: Dictionary = {}


func _init(controller_instance_id: int = 0) -> void:
	_controller_instance_id = controller_instance_id


func controller_id() -> int:
	return _controller_instance_id


# --- Idempotenz-Belege ("craft" = admit_station_craft, "handoff" = commit_station_crew_handoff) ---

## {"state":"new"} | {"state":"conflict"} | {"state":"replay","result":<Kopie mit replayed=true>}
func lookup_request(kind: String, request_id: String, signature: String) -> Dictionary:
	var requests: Dictionary = _requests(kind)
	if not requests.has(request_id):
		return {"state": "new"}
	var previous: Dictionary = requests[request_id]
	if String(previous.signature) != signature:
		return {"state": "conflict"}
	var replay: Dictionary = previous.result.duplicate(true)
	replay["replayed"] = true
	return {"state": "replay", "result": replay}


func store_request(kind: String, request_id: String, signature: String, result: Dictionary) -> void:
	_requests(kind)[request_id] = {"signature": signature, "result": result.duplicate(true)}


func has_request(kind: String, request_id: String) -> bool:
	return _requests(kind).has(request_id)


# --- Belege je Schiff. Gespeichert wird der uebergebene Wert (der Aufrufer kopiert wie bisher). ---
## "arrival" speichert das ganze Dict {landing_polisa, disembark_polisa} je Schiff.

func put_receipt(kind: String, craft_id: String, receipt: Dictionary) -> void:
	_receipts(kind)[craft_id] = receipt


## Referenz wie bisher `X.get(craft_id, {})`; der Aufrufer kopiert, wo er es schon heute tut.
func get_receipt(kind: String, craft_id: String) -> Dictionary:
	return _receipts(kind).get(craft_id, {})


func has_receipt(kind: String, craft_id: String) -> bool:
	return _receipts(kind).has(craft_id)


## Ankunftsbeleg einer Art ("landing_polisa"/"disembark_polisa") als Kopie (wie get_polisa_service_arrival).
func get_arrival(craft_id: String, arrival_kind: String) -> Dictionary:
	return Dictionary(Dictionary(_station_shuttle_arrival_receipts.get(craft_id, {})).get(arrival_kind, {})).duplicate(true)


# --- Halbfertige mehrstufige Commits ---

func get_pending(kind: String, craft_id: String) -> Dictionary:
	return _pending(kind).get(craft_id, {})


func set_pending(kind: String, craft_id: String, pending: Dictionary) -> void:
	_pending(kind)[craft_id] = pending


func clear_pending(kind: String, craft_id: String) -> void:
	_pending(kind).erase(craft_id)


func reset() -> void:
	for store in _all_stores():
		store.clear()


func debug_snapshot() -> Dictionary:
	return {
		"controller_id": _controller_instance_id,
		"requests": {"craft": _station_craft_requests.duplicate(true), "handoff": _station_handoff_requests.duplicate(true)},
		"receipts": {
			"departure": _station_shuttle_departure_receipts.duplicate(true),
			"arrival": _station_shuttle_arrival_receipts.duplicate(true),
			"retirement": _station_shuttle_retirement_receipts.duplicate(true),
			"home_cleanup": _station_shuttle_home_cleanup_receipts.duplicate(true),
			"cancel": _station_shuttle_cancel_receipts.duplicate(true),
		},
		"pending": {
			"retirement": _station_shuttle_retirement_pending.duplicate(true),
			"home_cleanup": _station_shuttle_home_cleanup_pending.duplicate(true),
			"cancel": _station_shuttle_cancel_pending.duplicate(true),
		},
		"read_only": true,
	}


func _requests(kind: String) -> Dictionary:
	match kind:
		"craft": return _station_craft_requests
		"handoff": return _station_handoff_requests
	push_error("PolisaStationServiceLedger: unbekannte Request-Art %s" % kind)
	return {}


func _receipts(kind: String) -> Dictionary:
	match kind:
		"departure": return _station_shuttle_departure_receipts
		"arrival": return _station_shuttle_arrival_receipts
		"retirement": return _station_shuttle_retirement_receipts
		"home_cleanup": return _station_shuttle_home_cleanup_receipts
		"cancel": return _station_shuttle_cancel_receipts
	push_error("PolisaStationServiceLedger: unbekannte Beleg-Art %s" % kind)
	return {}


func _pending(kind: String) -> Dictionary:
	match kind:
		"retirement": return _station_shuttle_retirement_pending
		"home_cleanup": return _station_shuttle_home_cleanup_pending
		"cancel": return _station_shuttle_cancel_pending
	push_error("PolisaStationServiceLedger: unbekannte Pending-Art %s" % kind)
	return {}


func _all_stores() -> Array:
	return [_station_craft_requests, _station_handoff_requests, _station_shuttle_departure_receipts,
		_station_shuttle_arrival_receipts, _station_shuttle_retirement_receipts, _station_shuttle_retirement_pending,
		_station_shuttle_home_cleanup_pending, _station_shuttle_home_cleanup_receipts, _station_shuttle_cancel_pending,
		_station_shuttle_cancel_receipts]
