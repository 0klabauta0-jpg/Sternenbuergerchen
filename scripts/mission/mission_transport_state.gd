extends RefCounted
## MCA-R2a (Missionscontroller-Aufteilung, 01.12.2026): Planungs-Owner fuer Transportbesatzung und Praesenz.
## Zweck: einzige Quelle fuer "laut Transportplanung an Bord / am Boden / Absetzpunkt", die Trupp-Flags nach dem
## Absetzen, die Landungen je Schiff und die laufenden Vorgaenge "Trupp geht zum Schiff" und "Kampagnen-Abholung".
## Wahrheitsgrenze: Bestaetigte physische Praesenz (Actor-Meta `dropship_embarked`, Sichtbarkeit, Hex-State) setzt
## SimulationRoot beim Effekt-Commit. Dieser Owner setzt KEINE Meta und reiht KEINE Effekte ein; er haelt nur Plan/Intent.
## Lebenszeit: genau eine Controller-/Ortsinstanz (resident ueber Wiederbesuche). Kein automatischer Reset (heutiges
## Verhalten); reset() steht bereit. Ersetzen uebernimmt Dicts OHNE Kopie (wie bisher Checkpoint-publish/Setter).
## Feldnamen und Dict-Form wie vorher im Controller; die Kompatibilitaets-Properties dort liefern die Referenzen.
## Getter liefern nie null. TransportNextDropChoice ist als Member `next_drop_choice` komponiert.
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md, Belege: ..._BESITZBELEGE_R2_2026_12_01.md

const TRANSPORT_NEXT_DROP_CHOICE = preload("res://scripts/mission/transport_next_drop_choice.gd")
const POLL_SECONDS: float = 0.25

var next_drop_choice: RefCounted = TRANSPORT_NEXT_DROP_CHOICE.new()

var _embarked_unit_ids: Dictionary = {}
var _deployed_unit_ids: Dictionary = {}
var _deployed_unit_positions: Dictionary = {}
# Live transport evidence, scoped to this controller and never restored from a plan.
var _ground_transfers_by_unit: Dictionary = {}
var _reboard_transfers_by_unit: Dictionary = {}
var _runtime_activation_pending_fireteam_ids: Dictionary = {}
var _post_drop_security_pending_fireteam_ids: Dictionary = {}
var _field_landing_by_craft: Dictionary = {}
var _selected_team_boarding_requests: Dictionary = {}
var _campaign_extraction_craft_id: String = ""
var _campaign_extraction_poll: float = 0.0
var _campaign_extraction_elapsed: float = 0.0


# --- Praesenz: Einsteigen / Absetzen / Boden ohne Schiff / Position / Entfernen ---

## Einsteigen: an Bord, nicht mehr am Boden, Absetzpunkt verworfen.
func mark_embarked(unit_id: String) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_reboard_transfers_by_unit.erase(unit_id)
	_embarked_unit_ids[unit_id] = true
	_deployed_unit_ids.erase(unit_id)
	_deployed_unit_positions.erase(unit_id)


## The controller supplies the checked ground transfer and the new Root receipt.
func mark_hex_reboarded(unit_id: String, craft_id: String, ground_transfer: Dictionary, root_id: int, actor_binding: Dictionary) -> void:
	var recorded := get_ground_transfer(craft_id, unit_id)
	mark_embarked(unit_id)
	if recorded.is_empty() or recorded != ground_transfer or root_id == 0:
		return
	var previous: Dictionary = recorded.actor_binding
	if previous.get("root_id") != root_id or actor_binding.get("actor", 0) == 0:
		return
	if previous.get("actor") != actor_binding.actor or previous.get("context") != actor_binding.get("context"):
		return
	if int(previous.get("lifecycle", -1)) + 1 != int(actor_binding.get("lifecycle", -1)):
		return
	_reboard_transfers_by_unit[unit_id] = {
		"craft_id": craft_id,
		"admission_id": recorded.admission_id,
		"root_id": root_id,
		"actor_binding": actor_binding.duplicate(true),
	}


func get_reboard_transfer(craft_id: String, unit_id: String) -> Dictionary:
	var transfer: Dictionary = _reboard_transfers_by_unit.get(unit_id, {})
	if transfer.get("craft_id") != craft_id or not is_embarked(unit_id) or is_deployed(unit_id):
		return {}
	return transfer.duplicate(true)


## Nur an Bord vermerken; Boden-Eintrag und Position bleiben (Rueckflug des Stationsshuttles).
func note_embarked(unit_id: String) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_reboard_transfers_by_unit.erase(unit_id)
	_embarked_unit_ids[unit_id] = true


## Absetzen: nicht mehr an Bord, am Boden; Position nur, wenn uebergeben (nicht null).
func mark_deployed(unit_id: String, position: Variant = null) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_reboard_transfers_by_unit.erase(unit_id)
	_embarked_unit_ids.erase(unit_id)
	_deployed_unit_ids[unit_id] = true
	if position != null:
		_deployed_unit_positions[unit_id] = position


## Only supplied by the controller after the Hex Root commits an actual unload.
func mark_hex_deployed(unit_id: String, position: Vector2, craft_id: String, admission_id: String, actor_binding: Dictionary) -> void:
	mark_deployed(unit_id, position)
	if craft_id.is_empty() or admission_id.is_empty() or actor_binding.is_empty():
		return
	_ground_transfers_by_unit[unit_id] = {
		"craft_id": craft_id,
		"admission_id": admission_id,
		"actor_binding": actor_binding.duplicate(),
	}


## The controller still verifies the Root and its live admission before publishing.
func get_ground_transfer(craft_id: String, unit_id: String) -> Dictionary:
	var transfer: Dictionary = _ground_transfers_by_unit.get(unit_id, {})
	if transfer.get("craft_id") != craft_id or not is_deployed(unit_id) or is_embarked(unit_id):
		return {}
	return transfer.duplicate(true)


## Am Boden registrieren ohne Schiffsbezug (Bewohner, Rekrut, Startaufstellung). embarked bleibt unberuehrt.
func register_ground(unit_id: String, position: Variant = null) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_reboard_transfers_by_unit.erase(unit_id)
	_deployed_unit_ids[unit_id] = true
	if position != null:
		_deployed_unit_positions[unit_id] = position


func set_deployed_position(unit_id: String, position: Variant) -> void:
	_deployed_unit_positions[unit_id] = position


func forget_unit(unit_id: String) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_reboard_transfers_by_unit.erase(unit_id)
	_deployed_unit_ids.erase(unit_id)
	_deployed_unit_positions.erase(unit_id)
	_embarked_unit_ids.erase(unit_id)


func forget_embarked(unit_id: String) -> void:
	_reboard_transfers_by_unit.erase(unit_id)
	_embarked_unit_ids.erase(unit_id)


## Nur der Boden-Eintrag; die Position bleibt (wie bisher in retire_polisa_service_after_home / cancel).
func forget_deployed(unit_id: String) -> void:
	_ground_transfers_by_unit.erase(unit_id)
	_deployed_unit_ids.erase(unit_id)


# --- Komplett ersetzen (Planung, Meta-Delta, Host-Snapshot, Kartenwechsel, Checkpoint, Setter) ---

## null = Teil bleibt unveraendert. Ohne Kopie. Prune macht der Aufrufer dort, wo er es bisher tat.
func replace_presence(embarked: Variant = null, deployed: Variant = null, positions: Variant = null) -> void:
	if embarked != null:
		_embarked_unit_ids = embarked
	if deployed != null:
		_deployed_unit_ids = deployed
	if positions != null:
		_deployed_unit_positions = positions
	if embarked != null or deployed != null:
		for unit_id: String in _ground_transfers_by_unit.keys():
			if not is_deployed(unit_id) or is_embarked(unit_id):
				_ground_transfers_by_unit.erase(unit_id)
		for unit_id: String in _reboard_transfers_by_unit.keys():
			if not is_embarked(unit_id) or is_deployed(unit_id):
				_reboard_transfers_by_unit.erase(unit_id)


## Kartenwechsel: embarked aus der (bereits sanitierten) Kartenfracht neu, ohne schon Abgesetzte. Liefert die aktiven ids.
func rebuild_embarked_from_payload(payload_ids: Array) -> Array:
	var active_payload_ids: Array = []
	for unit_id_variant in payload_ids:
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty() or _deployed_unit_ids.has(unit_id):
			continue
		active_payload_ids.append(unit_id)
	replace_presence(build_unit_state_dict(active_payload_ids))
	return active_payload_ids


## Positionen ohne Boden-Eintrag verwerfen (wie _prune_deployed_unit_positions).
func prune_positions() -> void:
	for unit_id_variant in _deployed_unit_positions.keys():
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty() or not _deployed_unit_ids.has(unit_id):
			_deployed_unit_positions.erase(unit_id_variant)


# --- Trupp-Flags nach dem Absetzen ---

func mark_security_pending(fireteam_id: String) -> void:
	_post_drop_security_pending_fireteam_ids[fireteam_id] = true


func mark_activation_pending(fireteam_id: String) -> void:
	_runtime_activation_pending_fireteam_ids[fireteam_id] = true


## Beides (Absturz, Hex-Absetzen).
func mark_fireteam_landed(fireteam_id: String) -> void:
	_post_drop_security_pending_fireteam_ids[fireteam_id] = true
	_runtime_activation_pending_fireteam_ids[fireteam_id] = true


func clear_security(fireteam_id: Variant) -> void:
	_post_drop_security_pending_fireteam_ids.erase(fireteam_id)


func clear_activation(fireteam_id: Variant) -> void:
	_runtime_activation_pending_fireteam_ids.erase(fireteam_id)


func has_pending_security(fireteam_id: String) -> bool:
	return _post_drop_security_pending_fireteam_ids.has(fireteam_id)


func has_pending_activation(fireteam_id: String) -> bool:
	return _runtime_activation_pending_fireteam_ids.has(fireteam_id)


# --- Landungen je Schiff ---

func set_landing(craft_id: String, landing: Dictionary) -> void:
	_field_landing_by_craft[craft_id] = landing


## Landung an anderer Stelle: vorhandene Landeplatzfelder zeigen auf die neue Stelle, resolved_lz_position immer.
func relocate_landing(craft_id: String, new_position: Vector2) -> void:
	if not _field_landing_by_craft.has(craft_id):
		return
	var landing: Dictionary = _field_landing_by_craft[craft_id]
	for key in ["requested_lz_position", "resolved_lz_position", "actual_landing_position"]:
		if landing.has(key) or key == "resolved_lz_position":
			landing[key] = new_position


func forget_landing(craft_id: String) -> void:
	_field_landing_by_craft.erase(craft_id)


func get_landing(craft_id: String) -> Dictionary:
	return _field_landing_by_craft.get(craft_id, {})


# --- Laufender Vorgang: Trupp geht zum Schiff (nur Zustand; Pruefung/Bewegung bleibt Controller) ---

func begin_team_boarding(fireteam_id: String, craft_id: String) -> void:
	_selected_team_boarding_requests[fireteam_id] = {"craft_id": craft_id, "elapsed": 0.0, "poll": 0.0}


func has_team_boarding(fireteam_id: String) -> bool:
	return _selected_team_boarding_requests.has(fireteam_id)


## Referenz auf den Auftrag {craft_id, elapsed, poll}.
func get_team_boarding(fireteam_id: String) -> Dictionary:
	return _selected_team_boarding_requests.get(fireteam_id, {})


## Zeit fortschreiben; liefert die Trupps, deren Abfrage jetzt faellig ist (poll wird auf 0,25 s zurueckgesetzt).
func advance_team_boarding(delta: float) -> Array[String]:
	var due: Array[String] = []
	for team: String in _selected_team_boarding_requests.keys():
		var request: Dictionary = _selected_team_boarding_requests[team]
		request.elapsed += delta
		request.poll -= delta
		if float(request.poll) > 0:
			continue
		request.poll = POLL_SECONDS
		due.append(team)
	return due


func end_team_boarding(fireteam_id: String) -> void:
	_selected_team_boarding_requests.erase(fireteam_id)


# --- Laufender Vorgang: Kampagnen-Abholung (ein Schiff) ---

func begin_extraction(craft_id: String) -> void:
	_campaign_extraction_craft_id = craft_id
	_campaign_extraction_poll = 0.0
	_campaign_extraction_elapsed = 0.0


## Zeit fortschreiben; liefert die craft_id, wenn eine Abfrage faellig ist, sonst "".
func advance_extraction(delta: float) -> String:
	if _campaign_extraction_craft_id.is_empty():
		return ""
	_campaign_extraction_elapsed += delta
	_campaign_extraction_poll -= delta
	if _campaign_extraction_poll > 0.0:
		return ""
	_campaign_extraction_poll = POLL_SECONDS
	return _campaign_extraction_craft_id


func end_extraction() -> void:
	_campaign_extraction_craft_id = ""


func extraction_craft_id() -> String:
	return _campaign_extraction_craft_id


func extraction_elapsed() -> float:
	return _campaign_extraction_elapsed


func extraction_poll() -> float:
	return _campaign_extraction_poll


## Wie transport_checkpoint.stable(): kein Trupp unterwegs zum Schiff und keine Abholung.
func is_stable_for_checkpoint() -> bool:
	return _selected_team_boarding_requests.is_empty() and _campaign_extraction_craft_id.is_empty()


# --- Lesen ---

func is_embarked(unit_id: String) -> bool:
	return _embarked_unit_ids.has(unit_id)


func is_deployed(unit_id: String) -> bool:
	return _deployed_unit_ids.has(unit_id)


func get_position(unit_id: String, fallback: Variant = null) -> Variant:
	return _deployed_unit_positions.get(unit_id, fallback)


func embarked_count() -> int:
	return _embarked_unit_ids.size()


func sorted_embarked_ids() -> Array:
	return sorted_ids(_embarked_unit_ids)


func sorted_deployed_ids() -> Array:
	return sorted_ids(_deployed_unit_ids)


## Wie _serialize_deployed_unit_positions: nur Vector2-Positionen am Boden befindlicher ids.
func serialize_positions() -> Dictionary:
	var result: Dictionary = {}
	for unit_id_variant in _deployed_unit_positions.keys():
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty() or not _deployed_unit_ids.has(unit_id):
			continue
		var position_variant = _deployed_unit_positions[unit_id_variant]
		if typeof(position_variant) == TYPE_VECTOR2:
			result[unit_id] = Vector2(position_variant)
	return result


# --- Referenzen fuer die Kompatibilitaets-Properties des Controllers (nicht kopieren, nie null) ---

func embarked_raw() -> Dictionary:
	return _embarked_unit_ids


func deployed_raw() -> Dictionary:
	return _deployed_unit_ids


func positions_raw() -> Dictionary:
	return _deployed_unit_positions


func activation_raw() -> Dictionary:
	return _runtime_activation_pending_fireteam_ids


func security_raw() -> Dictionary:
	return _post_drop_security_pending_fireteam_ids


func landings_raw() -> Dictionary:
	return _field_landing_by_craft


func team_boarding_raw() -> Dictionary:
	return _selected_team_boarding_requests


func replace_activation(values: Dictionary) -> void:
	_runtime_activation_pending_fireteam_ids = values


func replace_security(values: Dictionary) -> void:
	_post_drop_security_pending_fireteam_ids = values


func replace_landings(values: Dictionary) -> void:
	_field_landing_by_craft = values


func replace_team_boarding(values: Dictionary) -> void:
	_selected_team_boarding_requests = values


## Kompatibilitaets-Setter fuer _campaign_extraction_* (Tests/Fixtures); Abfragetakt und Dauer bleiben.
func set_extraction_craft_id(craft_id: String) -> void:
	_campaign_extraction_craft_id = craft_id


func set_extraction_timing(poll: float, elapsed: float) -> void:
	_campaign_extraction_poll = poll
	_campaign_extraction_elapsed = elapsed


func reset() -> void:
	_ground_transfers_by_unit.clear()
	_reboard_transfers_by_unit.clear()
	_embarked_unit_ids = {}
	_deployed_unit_ids = {}
	_deployed_unit_positions = {}
	_runtime_activation_pending_fireteam_ids = {}
	_post_drop_security_pending_fireteam_ids = {}
	_field_landing_by_craft = {}
	_selected_team_boarding_requests = {}
	_campaign_extraction_craft_id = ""
	_campaign_extraction_poll = 0.0
	_campaign_extraction_elapsed = 0.0
	next_drop_choice.reset()


# --- Reine Hilfen (gleich den Controllerhelfern) ---

static func build_unit_state_dict(unit_ids: Array) -> Dictionary:
	var result: Dictionary = {}
	for unit_id_variant in unit_ids:
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty():
			continue
		result[unit_id] = true
	return result


static func sorted_ids(unit_state: Dictionary) -> Array:
	var unit_ids: Array = []
	for unit_id_variant in unit_state.keys():
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty():
			continue
		unit_ids.append(unit_id)
	unit_ids.sort()
	return unit_ids
