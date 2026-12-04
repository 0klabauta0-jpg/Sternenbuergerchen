extends RefCounted
## One atomic home checkpoint, independent of the editable Skirmish profile.
const DEFAULT_PATH := "user://campaigns/introduction/checkpoint_v1.json"
const MAX_BYTES := 4 * 1024 * 1024
const HEX_CHECKPOINT_CONTRACT := "res://scripts/core/hex_checkpoint_transaction.gd"
## Task 5b: ausstehender Malus nach Totalverlust, eigene Datei neben dem Checkpoint (der Checkpoint selbst bleibt unberuehrt).
const PENDING_TOTAL_LOSS_PATH := "user://campaigns/introduction/pending_total_loss_v1.json"
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")

## Schreibt den ausstehenden Malus (loss_id, job_id, penalty) zusammen mit der Pruefsumme der Checkpoint-Datei, auf die er sich
## bezieht. Erst vollstaendig in eine .tmp-Datei, dann ersetzen (wie der Checkpoint).
static func save_pending_total_loss(record: Dictionary, path: String = PENDING_TOTAL_LOSS_PATH, checkpoint_path: String = DEFAULT_PATH, expected_checkpoint_sha: String = "") -> Dictionary:
	if _is_v4_solo_path(path) or _is_v4_solo_path(checkpoint_path): return {"ok":false,"reason":"bound_owner_required"}
	if not _valid_path(path) or not _valid_path(checkpoint_path):
		return {"ok":false,"reason":"invalid_checkpoint_path"}
	if not _valid_pending_schema(record) or typeof(record.get("loss_id")) != TYPE_STRING or String(record.loss_id).is_empty() or typeof(record.get("penalty")) != TYPE_DICTIONARY:
		return {"ok":false,"reason":"invalid_pending_total_loss"}
	var lease: Dictionary = LOCK.acquire([path, checkpoint_path])
	if not lease.ok: return lease
	var result := _save_pending_total_loss_locked(record, path, checkpoint_path, expected_checkpoint_sha)
	if result.get("retain_lock", false): return result
	if not LOCK.release(lease): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
	return result

static func _save_pending_total_loss_locked(record: Dictionary, path: String, checkpoint_path: String, expected_checkpoint_sha: String) -> Dictionary:
	if not _valid_pending_schema(record): return {"ok":false,"reason":"invalid_pending_total_loss"}
	if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(checkpoint_path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not FileAccess.file_exists(checkpoint_path):
		return {"ok":false,"reason":"checkpoint_missing"}
	var stored: Dictionary = record.duplicate(true)
	stored["checkpoint_sha256"] = FileAccess.get_sha256(checkpoint_path)
	if String(stored.checkpoint_sha256).is_empty(): return {"ok":false,"reason":"checkpoint_unreadable"}
	if not expected_checkpoint_sha.is_empty() and expected_checkpoint_sha != stored.checkpoint_sha256:
		return {"ok":false,"reason":"checkpoint_changed"}
	if FileAccess.file_exists(path):
		var existing := load_pending_total_loss(path, checkpoint_path)
		if not existing.get("ok", false): return {"ok":false,"reason":"pending_invalid"}
		if existing.get("matches_checkpoint", false): return {"ok":false,"reason":"pending_total_loss_already_exists"}
	if ATOMIC.write_text(path, JSON.stringify(stored, "\t", true)) != OK:
		return {"ok":false,"reason":"checkpoint_replace_failed","retain_lock":DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path))}
	return {"ok":true,"record":stored}

## Liest den ausstehenden Malus. ok false: keine Datei (reason pending_missing) oder unlesbar (pending_invalid).
## matches_checkpoint: die Datei bezieht sich auf genau die jetzt vorhandene Checkpoint-Datei.
static func load_pending_total_loss(path: String = PENDING_TOTAL_LOSS_PATH, checkpoint_path: String = DEFAULT_PATH) -> Dictionary:
	if not _valid_path(path) or not _valid_path(checkpoint_path):
		return {"ok":false,"reason":"invalid_checkpoint_path"}
	if not FileAccess.file_exists(path):
		return {"ok":false,"reason":"pending_missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {"ok":false,"reason":"pending_invalid"}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	var parsed: Variant = parser.data
	if parse_error != OK or typeof(parsed) != TYPE_DICTIONARY or not _valid_pending_schema(parsed) or typeof(parsed.get("loss_id")) != TYPE_STRING or String(parsed.loss_id).is_empty() or typeof(parsed.get("penalty")) != TYPE_DICTIONARY or typeof(parsed.get("checkpoint_sha256")) != TYPE_STRING:
		return {"ok":false,"reason":"pending_invalid"}
	var matches := FileAccess.file_exists(checkpoint_path) and FileAccess.get_sha256(checkpoint_path) == String(parsed.checkpoint_sha256)
	return {"ok":true,"record":parsed,"matches_checkpoint":matches}

## Loescht die Zusatzdatei (keine Datei ist auch in Ordnung).
static func _valid_pending_schema(record: Dictionary) -> bool:
	# Historical pending-loss records have no schema field. An explicit future
	# schema must never be silently interpreted as the old penalty format.
	return not record.has("schema") or (typeof(record.get("schema")) == TYPE_STRING and record.schema == "campaign_pending_loss.v1")

static func clear_pending_total_loss(path: String = PENDING_TOTAL_LOSS_PATH, expected_sha: String = "", expected_version: String = "") -> Dictionary:
	if _is_v4_solo_path(path): return {"ok":false,"reason":"bound_owner_required"}
	if not _valid_path(path):
		return {"ok":false,"reason":"invalid_checkpoint_path"}
	var lease: Dictionary = LOCK.acquire([path])
	if not lease.ok: return lease
	var result := _clear_pending_total_loss_locked(path, expected_sha, expected_version)
	if result.get("retain_lock", false): return result
	if not LOCK.release(lease): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
	return result

static func _clear_pending_total_loss_locked(path: String, expected_sha: String, expected_version: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not expected_version.is_empty() and (expected_version == "unreadable" or ATOMIC.file_version(path) != expected_version):
		return {"ok":false,"reason":"pending_changed"}
	if not expected_sha.is_empty() and FileAccess.file_exists(path) and FileAccess.get_sha256(path) != expected_sha:
		return {"ok":false,"reason":"pending_changed"}
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(absolute) != OK:
		return {"ok":false,"reason":"pending_remove_failed"}
	return {"ok":true}
static func validate_payload(payload: Dictionary) -> Dictionary:
	if payload.has("retired_active_checkpoint_sha256"):
		var digest: Variant = payload.retired_active_checkpoint_sha256
		if typeof(digest) != TYPE_STRING or digest.length() != 64: return {"ok":false,"reason":"invalid_active_retirement"}
		for letter in digest:
			if not String(letter) in "0123456789abcdef": return {"ok":false,"reason":"invalid_active_retirement"}
	if typeof(payload.get("schema_version")) not in [TYPE_INT, TYPE_FLOAT] or payload.get("schema_version") != 1 or typeof(payload.get("roster")) != TYPE_ARRAY or payload.roster.size() < 2 or payload.roster.size() > 64 or typeof(payload.get("craft")) != TYPE_DICTIONARY:
		return {"ok":false,"reason":"invalid_checkpoint"}
	var ids: Array = []
	# Respawn: wer gestorben ist oder auf Abholung wartet, steht wie ein Angeworbener als "station" in der Basis.
	var pickup_ids: Array = []
	for unit in payload.roster:
		if typeof(unit) != TYPE_DICTIONARY or typeof(unit.get("unit_id")) != TYPE_STRING or String(unit.unit_id).is_empty() or ids.has(unit.unit_id):
			return {"ok":false,"reason":"invalid_campaign_roster"}
		if String(unit.get("availability_status", "")) in ["respawning", "awaiting_pickup"]: pickup_ids.append(unit.unit_id)
		for field in ["skill_values", "communication_values", "platform_values", "behavior_axes", "method_scores", "function_scores", "recovery_state", "progression", "ftl_tactical_progression"]:
			if unit.has(field) and typeof(unit[field]) != TYPE_DICTIONARY:
				return {"ok":false,"reason":"invalid_roster_field"}
		ids.append(unit.unit_id)
	if payload.has("hex_tactical"):
		var hex_validation := _validate_hex_payload(payload, ids)
		if not hex_validation.get("ok", false): return hex_validation
	if payload.has("base_personnel"):
		if typeof(payload.craft.get("definition")) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"invalid_campaign_craft"}
		var base: Variant = payload.base_personnel
		if typeof(base) != TYPE_DICTIONARY or base.get("version") != 1 or typeof(base.get("units")) != TYPE_DICTIONARY or base.units.size() != payload.roster.size():
			return {"ok":false,"reason":"invalid_base_personnel"}
		var occupied: Array = []
		for id in base.units:
			if not ids.has(id) or typeof(base.units[id]) != TYPE_DICTIONARY:
				return {"ok":false,"reason":"invalid_base_identity"}
			var unit: Dictionary = base.units[id]
			for field in ["auto_rest_enabled","rest_automatic"]:
				if unit.has(field) and typeof(unit[field])!=TYPE_BOOL: return {"ok":false,"reason":"invalid_auto_rest_setting"}
			if typeof(unit.get("position")) != TYPE_ARRAY or unit.position.size() != 2 or not String(unit.get("status", "")) in ["outside","sleeping","aboard","station"]:
				return {"ok":false,"reason":"invalid_base_position"}
			if unit.status == "station" and (not (String(id).begins_with("polisa_recruit_") or pickup_ids.has(id)) or unit.get("location_id") != "polisa" or not String(unit.get("craft_id", "")).is_empty() or not String(unit.get("bed_id", "")).is_empty()): return {"ok":false,"reason":"invalid_station_personnel"}
			for number in unit.position:
				if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
					return {"ok":false,"reason":"invalid_base_position"}
			if unit.status == "sleeping":
				var bed := String(unit.get("bed_id", ""))
				if bed.is_empty() or occupied.has(bed):
					return {"ok":false,"reason":"invalid_base_bed"}
				occupied.append(bed)
			if unit.status == "aboard":
				var valid_craft := false
				for ship: Dictionary in Array(payload.get("fleet",[{"definition":payload.craft.definition}])):
					valid_craft = valid_craft or String(unit.get("craft_id","")) == String(ship.definition.get("craft_id",""))
				if not valid_craft: return {"ok":false,"reason":"invalid_base_craft"}
	var leader: Dictionary = payload.roster[0]
	var pilot: Dictionary = payload.roster[1]
	if String(leader.get("roster_role_category", "")) != "operator" or String(pilot.get("roster_role_category", "")) != "pilot" or not _positive_number(leader.get("skill_leadership", Dictionary(leader.get("skill_values", {})).get("leadership", 0))) or not _positive_number(pilot.get("dropship_piloting")):
		return {"ok":false,"reason":"invalid_campaign_roles"}
	var craft: Dictionary = payload.craft
	if typeof(craft.get("definition")) != TYPE_DICTIONARY or String(craft.definition.get("craft_id", "")).is_empty() or typeof(craft.get("pilot_id")) != TYPE_STRING or not String(craft.pilot_id) in ([""] + ids) or typeof(craft.definition.get("craft_type")) != TYPE_STRING or (craft.definition.get("craft_type") != "dropship" and not _lost_dropship_recorded(payload)):
		return {"ok":false,"reason":"invalid_campaign_craft"}
	for field in ["staged_unit_ids", "staged_fireteam_ids", "fireteam_definitions"]:
		if craft.has(field) and typeof(craft[field]) != TYPE_ARRAY:
			return {"ok":false,"reason":"invalid_craft_field"}
	for field in ["member_loadouts", "selected_cargo", "loaded_cargo"]:
		if craft.has(field) and typeof(craft[field]) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"invalid_craft_field"}
	for unit_id in craft.get("staged_unit_ids", []):
		if typeof(unit_id) != TYPE_STRING or not ids.has(unit_id):
			return {"ok":false,"reason":"invalid_staged_unit"}
	for unit_id in craft.get("member_loadouts", {}):
		if not ids.has(unit_id) or typeof(craft.member_loadouts[unit_id]) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"invalid_saved_loadout"}
	var fireteam_ids: Array = []
	for definition in craft.get("fireteam_definitions", []):
		if typeof(definition) != TYPE_DICTIONARY or typeof(definition.get("id")) != TYPE_STRING or String(definition.id).is_empty() or fireteam_ids.has(definition.id) or typeof(definition.get("lead_unit_id")) != TYPE_STRING:
			return {"ok":false,"reason":"invalid_saved_fireteam"}
		var lead_id: String = definition.lead_unit_id
		if not lead_id.is_empty() and (not ids.has(lead_id)):
			return {"ok":false,"reason":"invalid_saved_fireteam_lead"}
		var member_ids: Array = []
		for field in ["member_unit_ids", "members"]:
			if not definition.has(field):
				continue
			if typeof(definition[field]) not in [TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY]:
				return {"ok":false,"reason":"invalid_saved_fireteam_members"}
			var seen: Array = []
			for member in definition[field]:
				var member_id: Variant = member.get("unit_id", member.get("id", "")) if typeof(member) == TYPE_DICTIONARY else member
				if typeof(member_id) != TYPE_STRING or not ids.has(member_id) or seen.has(member_id):
					return {"ok":false,"reason":"invalid_saved_fireteam_member"}
				seen.append(member_id)
				if not member_ids.has(member_id):
					member_ids.append(member_id)
		if typeof(definition.get("member_loadouts", {})) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"invalid_saved_fireteam_loadouts"}
		for member_id in definition.get("member_loadouts", {}):
			if not ids.has(member_id) or typeof(definition.member_loadouts[member_id]) != TYPE_DICTIONARY:
				return {"ok":false,"reason":"invalid_saved_fireteam_loadout"}
			if not member_ids.has(member_id):
				member_ids.append(member_id)
		if lead_id.is_empty() and not member_ids.is_empty():
			return {"ok":false,"reason":"missing_saved_fireteam_lead"}
		fireteam_ids.append(definition.id)
	for fireteam_id in craft.get("staged_fireteam_ids", []):
		if not fireteam_ids.has(fireteam_id):
			return {"ok":false,"reason":"invalid_staged_fireteam"}
	if craft.definition.has("cargo_options") and typeof(craft.definition.cargo_options) != TYPE_ARRAY:
		return {"ok":false,"reason":"invalid_craft_definition"}
	for field in ["campaign", "supply", "onboarding"]:
		if typeof(payload.get(field)) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"missing_owner_state"}
	if payload.campaign.get("enforce_sequence",true) != true: return {"ok":false,"reason":"campaign_sequence_disabled"}
	var campaign = load("res://scripts/core/singleplayer_campaign_state.gd").new()
	var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	var onboarding = load("res://scripts/core/campaign_onboarding_state.gd").new()
	for pair in [[campaign, payload.campaign], [supply, payload.supply], [onboarding, payload.onboarding]]:
		var result: Dictionary = pair[0].restore_state(pair[1])
		if not result.get("ok", false):
			return result
	# Nottankdienst (T2): Dienstzustand gegen die Bestellbelege des Versorgungsstands pruefen. Fehlt der Schluessel (alter Stand), gilt
	# "kein Auftrag"; ein offener Beleg ohne Auftrag oder ein Auftrag ohne Beleg lehnt den Stand ab (nie stillschweigend reparieren).
	if payload.has("emergency_tanker") and typeof(payload.emergency_tanker) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_tanker_state"}
	var tanker_check: Dictionary = load("res://scripts/core/emergency_tanker_service.gd").validate_against_receipts(Dictionary(payload.get("emergency_tanker", {})), supply.get_open_tanker_orders())
	if not tanker_check.get("ok", false): return {"ok":false,"reason":String(tanker_check.get("reason", "invalid_tanker_state"))}
	# Gefallene verlassen den Kader, ihr Finalize-Beleg bleibt aber im Versorgungsstand (er ist die Rechnung der Anwerbung).
	# Darum gilt ein Beleg auch fuer eine Person aus der Gefallenenliste; jede andere Person muss im Kader stehen.
	if payload.has("fallen") and not _valid_fallen(payload.fallen): return {"ok":false,"reason":"invalid_fallen"}
	var fallen_ids := {}
	for fallen_entry: Dictionary in Array(payload.get("fallen", [])): fallen_ids[String(fallen_entry.unit_id)] = true
	var recruit_receipts := {}
	var recruit_reservations := {}
	var recruit_finalized := {}
	for receipt: Dictionary in Dictionary(payload.supply.get("requests", {})).values():
		var entry: Dictionary = receipt.get("result", {})
		if entry.get("operation") == "station_recruit_reserve": recruit_reservations[String(entry.get("request_id", ""))] = true
		if entry.get("operation") in ["station_recruit_finalize", "station_recruit_cancel"]: recruit_finalized[String(entry.get("reservation_id", ""))] = true
		if entry.get("operation") == "station_recruit_finalize":
			var recruit_id := String(entry.get("unit_id", ""))
			if not recruit_id.begins_with("polisa_recruit_") or not (ids.has(recruit_id) or fallen_ids.has(recruit_id)): return {"ok":false,"reason":"checkpoint_recruit_receipt_mismatch"}
			recruit_receipts[recruit_id] = true
	for reservation_id: String in recruit_reservations:
		if not recruit_finalized.has(reservation_id): return {"ok":false,"reason":"checkpoint_recruit_admission_pending"}
	# Die Basis-Personalliste liegt im Hex-Stand unter hex_tactical.base_personnel, sonst als Top-Level-base_personnel.
	var base_list: Variant = Dictionary(payload.hex_tactical).get("base_personnel") if payload.get("hex_tactical") is Dictionary else payload.get("base_personnel")
	var base_units: Variant = Dictionary(base_list).get("units") if base_list is Dictionary else null
	for id: String in ids:
		if id.begins_with("polisa_recruit_") and not (base_units is Dictionary and Dictionary(base_units).has(id)): return {"ok":false,"reason":"checkpoint_recruit_presence_missing"}
		if id.begins_with("polisa_recruit_") and not recruit_receipts.has(id): return {"ok":false,"reason":"checkpoint_recruit_receipt_missing"}
		if ids.size() > 4 and id not in [String(leader.get("unit_id", "")), String(pilot.get("unit_id", "")), "campaign_outpost_recruit", "campaign_rescue_pilot"] and not recruit_receipts.has(id) and not _side_recruit_backed(id, payload.campaign.get("completion_receipts", {})): return {"ok":false,"reason":"checkpoint_recruit_receipt_missing"}
	if payload.has("polisa_recruitment_market"):
		if typeof(payload.polisa_recruitment_market) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_recruit_market"}
		var market = load("res://scripts/meta/polisa_recruitment_market.gd").new()
		if not market.restore_state(payload.polisa_recruitment_market).get("ok", false): return {"ok":false,"reason":"invalid_recruit_market"}
		var market_recruiter := String(market.snapshot().get("recruiter_id", ""))
		if not market_recruiter.is_empty() and not ids.has(market_recruiter): return {"ok":false,"reason":"invalid_recruit_market_owner"}
	if not payload.campaign.departures_by_craft_id.is_empty() or String(payload.campaign.selected_location_id) != "homebase":
		return {"ok":false,"reason":"checkpoint_not_home"}
	for job in payload.campaign.jobs.values():
		if String(job.status) == "active":
			return {"ok":false,"reason":"checkpoint_active_job"}
	var fleet: Variant = payload.get("fleet",[{"definition":craft.definition,"pilot_id":craft.pilot_id,"location":"homebase"}])
	var station: Dictionary = supply.validate_station_receipts(payload.supply.requests)
	if not station.get("ok", false): return station
	if int(station.capacity) > 2 and not bool(payload.campaign.get("progress", {}).get("second_pad_built", false)): return {"ok":false,"reason":"checkpoint_pad_progress_mismatch"}
	# LC2e B1: Verlustbelege durch Absturz verlorener Schiffe (optional; alte Staende haben den Schluessel nicht). Jeder Beleg traegt Kennung
	# und Definition; eine Kennung steht nie zugleich in der Flotte und im Beleg, und die Flotte darf nur mit Beleg leer sein.
	var lost_ids: Array = []
	var lost_equipment_definitions: Array = []
	if payload.has("lost_craft"):
		if typeof(payload.lost_craft) != TYPE_ARRAY: return {"ok":false,"reason":"invalid_lost_craft"}
		for lost: Variant in payload.lost_craft:
			if typeof(lost) != TYPE_DICTIONARY or typeof(lost.get("craft_id")) != TYPE_STRING or String(lost.craft_id).is_empty() or lost_ids.has(lost.craft_id) or typeof(lost.get("definition")) != TYPE_DICTIONARY or String(lost.definition.get("craft_id", "")) != String(lost.craft_id):
				return {"ok":false,"reason":"invalid_lost_craft"}
			for field in ["ship_name", "outcome"]:
				if lost.has(field) and typeof(lost[field]) != TYPE_STRING: return {"ok":false,"reason":"invalid_lost_craft"}
			if lost.has("equipment_kept") and typeof(lost.equipment_kept) != TYPE_BOOL: return {"ok":false,"reason":"invalid_lost_craft"}
			lost_ids.append(lost.craft_id)
			if bool(lost.get("equipment_kept", false)): lost_equipment_definitions.append(lost.definition)
	if typeof(fleet) != TYPE_ARRAY or (fleet.is_empty() and lost_ids.is_empty()) or fleet.size() > int(station.capacity): return {"ok":false,"reason":"invalid_campaign_fleet"}
	var fleet_ids: Array = []
	for ship in fleet:
		if typeof(ship) != TYPE_DICTIONARY or typeof(ship.get("definition")) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_campaign_fleet"}
		var ship_id := String(ship.definition.get("craft_id",""))
		if ship_id.is_empty() or fleet_ids.has(ship_id) or lost_ids.has(ship_id) or String(ship.get("pilot_id","")) not in ([""]+ids) or String(ship.get("location","homebase")) not in ["homebase","waiting_pad"]: return {"ok":false,"reason":"invalid_campaign_fleet"}
		if ship_id.begins_with("polisa_"):
			var purchased: Dictionary = station.ships.get(ship_id, {})
			if purchased.is_empty() or String(ship.definition.get("model_id", "")) != String(purchased.model_id) or String(ship.definition.get("craft_type", "")) != String(purchased.craft_type): return {"ok":false,"reason":"checkpoint_unverified_station_ship"}
		fleet_ids.append(ship_id)
	if payload.has("orbit_auto_disabled"):
		var preferences: Variant = payload.orbit_auto_disabled
		if typeof(preferences) != TYPE_DICTIONARY or preferences.size() > fleet_ids.size(): return {"ok":false,"reason":"invalid_orbit_automatic_preferences"}
		for ship_id in preferences:
			if typeof(ship_id) != TYPE_STRING or not fleet_ids.has(ship_id) or typeof(preferences[ship_id]) != TYPE_BOOL: return {"ok":false,"reason":"invalid_orbit_automatic_preferences"}
	for purchased_id: String in station.ships:
		if not fleet_ids.has(purchased_id) and not lost_ids.has(purchased_id): return {"ok":false,"reason":"checkpoint_missing_purchased_ship"}
	var equipment = load("res://scripts/core/singleplayer_ship_equipment_state.gd").new()
	var equipment_definitions: Array = []
	for ship: Dictionary in fleet: equipment_definitions.append(ship.definition)
	equipment_definitions.append_array(lost_equipment_definitions)
	var equipment_validation: Dictionary
	if payload.has("ship_equipment"):
		if typeof(payload.ship_equipment) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_equipment_state"}
		equipment_validation = equipment.restore_state(payload.ship_equipment, equipment_definitions, payload.supply.requests, payload.supply.get("inventory", {}))
	else:
		equipment_validation = equipment.validate_legacy(equipment_definitions, payload.supply.requests, payload.supply.get("inventory", {}))
	if not equipment_validation.get("ok", false): return equipment_validation
	if fleet.is_empty():
		# LC2e B1: leere Flotte nach Schiffsverlust: "craft" ist ein verlorenes Schiff (Kennung und Definition aus dem Verlustbeleg), ohne Pilot.
		var lost_primary_ok := false
		for lost: Dictionary in payload.lost_craft:
			if String(lost.craft_id) == String(craft.definition.craft_id) and JSON.stringify(lost.definition,"",true) == JSON.stringify(craft.definition,"",true): lost_primary_ok = true
		if not lost_primary_ok or not String(craft.pilot_id).is_empty(): return {"ok":false,"reason":"checkpoint_primary_craft_mismatch"}
	elif String(fleet[0].definition.get("craft_id","")) != String(craft.definition.craft_id) or JSON.stringify(fleet[0].definition,"",true) != JSON.stringify(craft.definition,"",true) or String(fleet[0].get("pilot_id","")) != String(craft.pilot_id): return {"ok":false,"reason":"checkpoint_primary_craft_mismatch"}
	if payload.has("location_resources"):
		if typeof(payload.location_resources) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_resource_checkpoint"}
		var resources: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/location_resources.json"))
		if typeof(resources) != TYPE_DICTIONARY: return {"ok":false,"reason":"invalid_resource_definitions"}
		for location in payload.location_resources:
			var state: Variant = payload.location_resources[location]
			if not payload.campaign.locations.has(location): return {"ok":false,"reason":"invalid_resource_checkpoint"}
			var resource_owner: RefCounted = supply.get_location_resources(String(location))
			var expected: Variant = resource_owner.get_snapshot() if resource_owner != null else resources.get(location,{})
			if typeof(expected) != TYPE_DICTIONARY or typeof(state) != TYPE_DICTIONARY or state.get("version") != 1 or state.get("location_id") != location or typeof(state.get("sites")) != TYPE_DICTIONARY or state.sites.size() != expected.size(): return {"ok":false,"reason":"invalid_resource_checkpoint"}
			var durable: Dictionary = Dictionary(payload.supply.get("location_resources",{}))
			if durable.has(location) and JSON.stringify(durable[location],"",true) != JSON.stringify(state.sites,"",true): return {"ok":false,"reason":"resource_owner_mismatch"}
			for site in expected:
				var entry: Variant = state.sites.get(site)
				if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("discovered")) != TYPE_BOOL or typeof(entry.get("remaining")) not in [TYPE_INT,TYPE_FLOAT]: return {"ok":false,"reason":"invalid_resource_checkpoint"}
				var remaining := float(entry.remaining)
				if not is_finite(remaining) or remaining < 0 or remaining != floor(remaining) or remaining > float(expected[site].quantity): return {"ok":false,"reason":"invalid_resource_checkpoint"}
	if payload.supply.fuel_by_craft_id.size() != fleet_ids.size(): return {"ok":false,"reason":"checkpoint_craft_mismatch"}
	for ship_id in fleet_ids:
		if not payload.supply.fuel_by_craft_id.has(ship_id): return {"ok":false,"reason":"checkpoint_craft_mismatch"}
	if payload.supply.reward_receipts.size() != payload.campaign.completion_receipts.size():
		return {"ok":false,"reason":"checkpoint_reward_mismatch"}
	for receipt_id in payload.supply.reward_receipts:
		if payload.campaign.completion_receipts.get(receipt_id) != payload.supply.reward_receipts[receipt_id]:
			return {"ok":false,"reason":"checkpoint_receipt_mismatch"}
	var sequence := ["satellite_recovery","outpost_recovery","benit_delivery","outpost_chip_recovery","buccaneer_rescue"]
	for index in range(mini(int(payload.onboarding.stage_index)-1,sequence.size())):
		if not payload.campaign.completion_receipts.has(String(sequence[index])+":completed"): return {"ok":false,"reason":"checkpoint_progress_mismatch"}
	var progress: Dictionary = payload.campaign.get("progress",{})
	if ids.has("campaign_outpost_recruit") != bool(progress.get("recruited_outpost",false)) or ids.has("campaign_rescue_pilot") != bool(progress.get("recruited_pilot",false)): return {"ok":false,"reason":"checkpoint_roster_progress_mismatch"}
	# LC2e B1: verlorene Schiffe zaehlen zu den urspruenglichen bzw. gekauften Schiffen; ohne Verlustbelege bleibt die Rechnung unveraendert.
	var original_fleet_count := fleet_ids.size() + lost_ids.size() - Dictionary(station.ships).size()
	if original_fleet_count not in [1,2] or bool(progress.get("recruited_pilot",false)) != (original_fleet_count == 2) or (original_fleet_count == 2 and not fleet_ids.has("campaign_buccaneer_01") and not lost_ids.has("campaign_buccaneer_01")): return {"ok":false,"reason":"checkpoint_fleet_progress_mismatch"}
	return {"ok":true}
## LC2f K1: Ein Stand, dessen Flotte nur noch aus Jaegern besteht, ist gueltig, wenn ein Verlustbeleg das fehlende Landungsschiff belegt
## (Definition mit craft_type "dropship"). Ohne Schluessel "lost_craft" oder ohne solchen Beleg gilt die alte Pruefung unveraendert.
static func _lost_dropship_recorded(payload: Dictionary) -> bool:
	if typeof(payload.get("lost_craft")) != TYPE_ARRAY: return false
	for lost: Variant in payload.lost_craft:
		if typeof(lost) == TYPE_DICTIONARY and typeof(lost.get("definition")) == TYPE_DICTIONARY and typeof(lost.definition.get("craft_type")) == TYPE_STRING and lost.definition.get("craft_type") == "dropship" and String(lost.definition.get("craft_id", "")) == String(lost.get("craft_id", "x")):
			return true
	return false
## Nebenauftraege (N1): Eine Person "<auftrag>_<n>_<i>" (i ab 1) ist durch den Nebenauftragsbeleg "<auftrag>:completed:<n>"
## (side == true) gedeckt, wenn dessen Belohnung mindestens i Rekruten nennt. Ohne solchen Beleg nie gedeckt.
static func _side_recruit_backed(unit_id: String, receipts: Variant) -> bool:
	if typeof(receipts) != TYPE_DICTIONARY: return false
	var parts: PackedStringArray = unit_id.split("_")
	if parts.size() < 3 or not parts[parts.size() - 1].is_valid_int() or not parts[parts.size() - 2].is_valid_int(): return false
	var job_id := "_".join(parts.slice(0, parts.size() - 2))
	var receipt: Variant = Dictionary(receipts).get("%s:completed:%d" % [job_id, parts[parts.size() - 2].to_int()])
	if typeof(receipt) != TYPE_DICTIONARY or typeof(Dictionary(receipt).get("side")) != TYPE_BOOL or Dictionary(receipt).get("side") != true or typeof(Dictionary(receipt).get("reward")) != TYPE_DICTIONARY: return false
	var index: int = parts[parts.size() - 1].to_int()
	return index >= 1 and index <= int(Dictionary(Dictionary(receipt).reward).get("recruits", 0))
## Gefallenenliste: Array aus Dictionaries mit nicht leerem String unit_id; die drei anderen Schluessel sind optional, aber Strings.
static func _valid_fallen(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY: return false
	for entry in value:
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("unit_id")) != TYPE_STRING or String(entry.unit_id).is_empty(): return false
		for key in ["display_name", "job_id", "location_id"]:
			if entry.has(key) and typeof(entry[key]) != TYPE_STRING: return false
		# Respawn: die neuen Felder sind optional und werden beim Laden einzeln bereinigt (Adapter), nicht hier abgelehnt.
	return true
## Respawn: Der Kader-Eintrag sagt, dass die Person gestorben ist oder auf Abholung wartet.
static func _roster_waits_for_pickup(roster: Variant, unit_id: String) -> bool:
	if typeof(roster) != TYPE_ARRAY: return false
	for entry in roster:
		if typeof(entry) == TYPE_DICTIONARY and String(entry.get("unit_id", "")) == unit_id:
			return String(entry.get("availability_status", "")) in ["respawning", "awaiting_pickup"]
	return false
static func _validate_hex_payload(payload: Dictionary, roster_ids: Array) -> Dictionary:
	# V2 has no free-position mirror. Reject before any Legacy normalization.
	if payload.has("base_personnel") or typeof(payload.hex_tactical) != TYPE_DICTIONARY:
		return {"ok":false,"reason":"invalid_hex_checkpoint_mirror"}
	if not ResourceLoader.exists(HEX_CHECKPOINT_CONTRACT):
		return {"ok":false,"reason":"hex_checkpoint_api_unavailable"}
	var contract = load(HEX_CHECKPOINT_CONTRACT)
	var checked: Dictionary = contract.validate_shape(payload.hex_tactical)
	if not checked.get("ok", false): return checked
	var base: Dictionary = payload.hex_tactical.base_personnel
	if base.get("version") != 2 or typeof(base.get("units")) != TYPE_DICTIONARY or base.units.size() != roster_ids.size():
		return {"ok":false,"reason":"invalid_hex_checkpoint_roster"}
	for id in base.units:
		if not roster_ids.has(id) or typeof(base.units[id]) != TYPE_DICTIONARY:
			return {"ok":false,"reason":"invalid_hex_checkpoint_roster"}
		# Typfremder Status (beschaedigte Datei) wird abgelehnt; ein Vergleich mit "station" waere sonst ein Skriptfehler.
		if typeof(base.units[id].get("status")) != TYPE_STRING:
			return {"ok":false,"reason":"invalid_hex_checkpoint_roster"}
		# Resident auf Polisa: nur angeworbene Personen, wie im Nicht-Hex-Stand (invalid_station_personnel).
		# Auch ohne Schiff und ohne Bett (leere craft_id und bed_id).
		if base.units[id].get("status") == "station" and (not (String(id).begins_with("polisa_recruit_") or _roster_waits_for_pickup(payload.roster, String(id))) or not String(base.units[id].get("craft_id", "")).is_empty() or not String(base.units[id].get("bed_id", "")).is_empty()):
			return {"ok":false,"reason":"invalid_station_personnel"}
	var ships: Dictionary = {}
	var fleet: Variant = payload.get("fleet", [])
	if not fleet is Array: return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
	for ship in fleet:
		if not ship is Dictionary or not ship.get("definition") is Dictionary:
			return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
		ships[String(ship.definition.get("craft_id", ""))] = ship
	var definitions: Dictionary = {}
	var primary: Variant = payload.get("craft", {})
	if not primary is Dictionary or not primary.get("fireteam_definitions", []) is Array:
		return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
	for definition in primary.get("fireteam_definitions", []):
		if not definition is Dictionary or typeof(definition.get("member_unit_ids")) not in [TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY]:
			return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
		var team_id := String(definition.get("id", ""))
		if team_id.is_empty() or team_id != team_id.strip_edges().to_lower(): return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
		definitions[team_id] = Array(definition.member_unit_ids)
	var assigned_teams: Dictionary = {}
	for craft_id in payload.hex_tactical.transport:
		var transport: Variant = payload.hex_tactical.transport[craft_id]
		if not ships.has(craft_id) or not transport is Dictionary or transport.size() != (4 if transport.has("gunner") else 3) or transport.get("home") != true or not transport.get("teams") is Dictionary or typeof(ships[craft_id].get("pilot_id", "")) != TYPE_STRING or transport.get("pilot") != ships[craft_id].get("pilot_id", "") or ships[craft_id].get("location", "homebase") not in ["homebase", "waiting_pad"]:
			return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
		var craft_members: Array = []
		for team in transport.teams:
			if assigned_teams.has(team) or not definitions.has(team) or JSON.stringify(transport.teams[team]) != JSON.stringify(definitions[team]):
				return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
			assigned_teams[team] = craft_id
			craft_members.append_array(Array(transport.teams[team]))
		# Turmschuetze (additives Feld, fehlt in alten Staenden): eine Person aus den Trupps dieses Schiffs, nicht der Pilot.
		if transport.has("gunner") and (typeof(transport.gunner) != TYPE_STRING or String(transport.gunner).is_empty() or not craft_members.has(transport.gunner) or transport.gunner == transport.get("pilot")):
			return {"ok":false,"reason":"invalid_hex_checkpoint_transport"}
	return {"ok":true}

static func _valid_path(path: String) -> bool:
	return path.begins_with("user://campaigns/") and not path.contains("..") and path.ends_with(".json")
## RF-M2: Lesebereich fuer EINEN synchronen Speichervorgang des aktiven Einsatzstands. Innerhalb des Bereichs liefert load_checkpoint
## den Heimstand nur dann aus dem Speicher (tiefe Kopie), wenn die SHA-256 der Datei der des zuletzt wirklich gelesenen Stands gleicht;
## sonst wird neu von der Platte gelesen. Der Bereich endet mit end_read_scope und verwirft den Merker. real_loads zaehlt echte Lesevorgaenge.
static var real_loads: int = 0
static var _scope_depth: int = 0
static var _memo_path: String = ""
static var _memo_digest: String = ""
static var _memo_result: Dictionary = {}

static func begin_read_scope() -> void:
	_scope_depth += 1

static func end_read_scope() -> void:
	_scope_depth = maxi(_scope_depth - 1, 0)
	if _scope_depth == 0:
		_memo_path = ""
		_memo_digest = ""
		_memo_result = {}

static func load_checkpoint(path: String = DEFAULT_PATH) -> Dictionary:
	if _scope_depth <= 0 or not _valid_path(path) or not FileAccess.file_exists(path):
		return _load_checkpoint_from_disk(path)
	var digest := FileAccess.get_sha256(path)
	if path == _memo_path and digest == _memo_digest and not _memo_digest.is_empty():
		return _memo_result.duplicate(true)
	var loaded := _load_checkpoint_from_disk(path)
	_memo_path = path
	_memo_digest = digest
	_memo_result = loaded.duplicate(true)
	return loaded

## Explicit opt-in; callers must publish the returned private owner themselves.
static func load_checkpoint_bound(path: String = DEFAULT_PATH) -> Dictionary:
	if _protected_bound_path(path): return {"ok":false,"reason":"bound_owner_required"}
	return _load_checkpoint_from_disk(path, true)

static func _load_checkpoint_from_disk(path: String = DEFAULT_PATH, allow_bound: bool = false) -> Dictionary:
	# No V4 access to real/team slots until the outer owner provides its
	# authenticated scope and combined transaction capability.
	if allow_bound and _protected_bound_path(path): return {"ok":false,"reason":"bound_owner_required"}
	real_loads += 1
	if not _valid_path(path):
		return {"ok":false,"reason":"invalid_checkpoint_path"}
	if not FileAccess.file_exists(path):
		return {"ok":false,"reason":"checkpoint_missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {"ok":false,"reason":"checkpoint_unreadable"}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	var parsed: Variant = parser.data
	if parse_error != OK or typeof(parsed) != TYPE_DICTIONARY:
		return {"ok":false,"reason":"invalid_checkpoint_json"}
	# Nur im Speicher: die Datei bleibt, wie sie ist (ein Einsatzstand haengt an ihrer Pruefsumme).
	var relocated: Array = adopt_relocated_maps(parsed)
	var result: Dictionary
	if allow_bound:
		var candidate: Dictionary = load("res://scripts/meta/campaign_system_binding.gd").prepare_persisted_home(parsed)
		result = {"ok":true, "candidate":candidate} if candidate.get("ok", false) else candidate
	else:
		result = validate_payload(parsed)
	if result.ok:
		result["payload"] = parsed
		if not relocated.is_empty():
			result["relocated_location_ids"] = relocated
			result["notices"] = _relocation_notices(parsed, relocated)
	return result

## Ein Ort, dessen Karte seit dem Speichern ausgetauscht wurde (anderer map_file_path in locations.json), wird angenommen und beginnt
## frisch: Der Basisstand speichert je Ort nur die Ortsressourcen (Fundstellen: entdeckt / Restmenge), und zwar zweimal -
## oben unter location_resources und beim Besitzer der Vorraete unter supply.location_resources. Beides wird fuer diesen einen Ort
## auf den Anfangszustand der heutigen Ortsdaten gesetzt, alle anderen Orte und alles uebrige (Kader, Guthaben, Lager, Auftraege,
## Fortschritt) bleiben. Landeplaetze, Dienste und Auftragsbindung stehen nicht im Basisstand, sondern in den Ortsdaten
## und werden streng verglichen; Orts-Instanz, Markierungen und Abfluege gibt es im Basisstand nicht (er wird nur zuhause geschrieben).
## Ist der Ortsblock sonst nicht vertraeglich, passiert nichts und validate_payload lehnt den Stand ab.
## Rueckgabe: Ids der neu aufgesetzten Orte (leer = nichts geaendert).
static func adopt_relocated_maps(payload: Dictionary) -> Array:
	var campaign_state: Variant = payload.get("campaign")
	if typeof(campaign_state) != TYPE_DICTIONARY: return []
	var relocated: Array = load("res://scripts/core/singleplayer_campaign_state.gd").adopt_current_location_definitions(campaign_state)
	if relocated.is_empty(): return relocated
	var definitions: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/location_resources.json"))
	if typeof(definitions) != TYPE_DICTIONARY: return relocated
	for place: String in relocated:
		# Die bisherige Karte und ihre Editor-Vorkommen gehoeren zum alten Ortsstand.
		if payload.get("supply") is Dictionary and payload.supply.get("editor_location_resources") is Dictionary:
			payload.supply.editor_location_resources.erase(place)
		if typeof(definitions.get(place)) != TYPE_DICTIONARY: continue
		var fresh = load("res://scripts/core/location_runtime_state.gd").new()
		fresh.configure(definitions[place])
		var sites: Dictionary = fresh.export_state()
		if payload.get("location_resources") is Dictionary and payload.location_resources.has(place):
			payload.location_resources[place] = {"version":1,"location_id":place,"sites":sites.duplicate(true)}
		if payload.get("supply") is Dictionary and payload.supply.get("location_resources") is Dictionary and payload.supply.location_resources.has(place):
			payload.supply.location_resources[place] = sites.duplicate(true)
	return relocated

## Eine einmalige Meldung je neu aufgesetztem Ort (der Spieler sieht sie, wo der Lader Meldungen zeigt; sonst Protokoll).
static func _relocation_notices(payload: Dictionary, relocated: Array) -> Array:
	var display = load("res://scripts/mission/campaign_display_catalog.gd")
	var notices: Array = []
	for place: String in relocated:
		var record: Dictionary = Dictionary(Dictionary(payload.campaign.locations).get(place, {}))
		notices.append("Die Karte von %s wurde überarbeitet; der Ort beginnt frisch." % display.location_name(place, record))
	return notices
static func save_checkpoint(payload: Dictionary, path: String = DEFAULT_PATH) -> Dictionary:
	if _is_v4_solo_path(path): return {"ok":false,"reason":"bound_owner_required"}
	return _save_checkpoint_guarded(payload, path, {})

## Explicit bound save only. Normal callers cannot read or overwrite this schema.
static func save_checkpoint_bound(payload: Dictionary, fleet_state: Dictionary, path: String = DEFAULT_PATH, expected_version: String = "") -> Dictionary:
	if payload.get("schema_version") != 2: return {"ok":false,"reason":"invalid_home_binding"}
	# Introduction and all team slots require the outer campaign/session owner
	# and its combined lease. A raw path is never a team capability.
	if _protected_bound_path(path) or _is_v4_solo_path(path): return {"ok":false,"reason":"bound_owner_required"}
	return _save_checkpoint_guarded(payload, path, fleet_state, expected_version)

static func _is_v4_solo_path(path: String) -> bool:
	var target := ProjectSettings.globalize_path(path).simplify_path().replace("\\", "/").to_lower()
	var protected := ProjectSettings.globalize_path("user://campaigns/blankenstein_v4").simplify_path().replace("\\", "/").to_lower().trim_suffix("/")
	return target == protected or target.begins_with(protected + "/")

static func _protected_bound_path(path: String) -> bool:
	var target := ProjectSettings.globalize_path(path).simplify_path().replace("\\", "/").to_lower()
	var protected := ProjectSettings.globalize_path("user://campaigns/introduction").simplify_path().replace("\\", "/").to_lower().trim_suffix("/")
	return target == protected or target.begins_with(protected + "/")

static func _save_checkpoint_guarded(payload: Dictionary, path: String, fleet_state: Dictionary, expected_version: String = "") -> Dictionary:
	if not _valid_path(path):
		return {"ok":false,"reason":"invalid_checkpoint_path"}
	var guarded_paths := [path]
	if path.to_lower() == DEFAULT_PATH.to_lower(): guarded_paths.append(PENDING_TOTAL_LOSS_PATH)
	var lease: Dictionary = LOCK.acquire(guarded_paths)
	if not lease.ok: return lease
	var saved: Dictionary
	if path.to_lower() == DEFAULT_PATH.to_lower() and DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(PENDING_TOTAL_LOSS_PATH)):
		saved = {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	elif path.to_lower() == DEFAULT_PATH.to_lower() and FileAccess.file_exists(PENDING_TOTAL_LOSS_PATH):
		var pending := load_pending_total_loss(PENDING_TOTAL_LOSS_PATH, path)
		if not pending.get("ok", false): saved = {"ok":false,"reason":"pending_invalid"}
		elif pending.get("matches_checkpoint", false): saved = {"ok":false,"reason":"pending_total_loss_unapplied"}
		else: saved = _save_checkpoint_locked(payload, path, expected_version, fleet_state)
	else:
		saved = _save_checkpoint_locked(payload, path, expected_version, fleet_state)
	if saved.get("retain_lock", false): return saved
	if not LOCK.release(lease): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
	return saved

## Fixed experimental single-player scope only; callers must hold the exact
## registered lease spanning home and both unsupported companion files.
static func _save_solo_v4_prelocked(payload: Dictionary, fleet_state: Dictionary, expected_version: String, handle: Variant, retired_loss_sha: String = "", retired_active_sha: String = "") -> Dictionary:
	var home := "user://campaigns/blankenstein_v4/checkpoint_v2.json"
	var paths := [home, "user://campaigns/blankenstein_v4/active_checkpoint_v2.json", "user://campaigns/blankenstein_v4/pending_total_loss_v2.json"]
	if not LOCK.guarded_covers(handle, paths): return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	if payload.get("schema_version") != 2 or expected_version.is_empty() or expected_version == "unreadable": return {"ok":false,"reason":"invalid_home_binding"}
	for path: String in paths:
		if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not retired_active_sha.is_empty() and not retired_loss_sha.is_empty(): return {"ok":false,"reason":"active_loss_conflict"}
	if FileAccess.file_exists(paths[1]):
		if retired_active_sha.is_empty() or FileAccess.get_sha256(paths[1]) != retired_active_sha or payload.get("retired_active_checkpoint_sha256") != retired_active_sha: return {"ok":false,"reason":"active_checkpoint_changed"}
	elif not retired_active_sha.is_empty(): return {"ok":false,"reason":"active_checkpoint_changed"}
	if FileAccess.file_exists(paths[2]):
		if retired_loss_sha.is_empty() or FileAccess.get_sha256(paths[2]) != retired_loss_sha or payload.get("retired_loss_checkpoint_sha256") != retired_loss_sha: return {"ok":false,"reason":"pending_changed"}
	elif not retired_loss_sha.is_empty(): return {"ok":false,"reason":"pending_changed"}
	return _save_checkpoint_locked(payload, home, expected_version, fleet_state, handle, retired_loss_sha, retired_active_sha)

static func _save_checkpoint_locked(payload: Dictionary, path: String, expected_version: String = "", fleet_state: Dictionary = {}, handle: Variant = null, retired_loss_sha: String = "", retired_active_sha:String = "") -> Dictionary:
	var bound: bool = payload.get("schema_version") == 2
	if bound and _protected_bound_path(path): return {"ok":false,"reason":"bound_owner_required"}
	var result: Dictionary = load("res://scripts/meta/campaign_system_binding.gd").validate_home(payload, fleet_state) if bound else validate_payload(payload)
	if not result.ok:
		return result
	if FileAccess.file_exists(path):
		var prior := _load_checkpoint_from_disk(path, bound)
		if not prior.get("ok", false): return {"ok":false,"reason":"previous_checkpoint_invalid"}
		if bound and prior.payload.get("schema_version") != 2: return {"ok":false,"reason":"previous_checkpoint_version_mismatch"}
	if handle != null:
		var scope := ["user://campaigns/blankenstein_v4/checkpoint_v2.json", "user://campaigns/blankenstein_v4/active_checkpoint_v2.json", "user://campaigns/blankenstein_v4/pending_total_loss_v2.json"]
		if path != scope[0] or not LOCK.guarded_covers(handle, scope): return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
		for companion: String in scope.slice(1):
			if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(companion)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
			if FileAccess.file_exists(companion):
				var allowed_loss:bool=companion==scope[2] and not retired_loss_sha.is_empty() and FileAccess.get_sha256(companion)==retired_loss_sha and payload.get("retired_loss_checkpoint_sha256")==retired_loss_sha
				var allowed_active:bool=companion==scope[1] and not retired_active_sha.is_empty() and FileAccess.get_sha256(companion)==retired_active_sha and payload.get("retired_active_checkpoint_sha256")==retired_active_sha
				if not allowed_loss and not allowed_active:return {"ok":false,"reason":"v4_companion_unsupported"}
	var content := JSON.stringify(payload, "\t", true)
	if content.to_utf8_buffer().size() > MAX_BYTES:
		return {"ok":false,"reason":"checkpoint_too_large"}
	if ATOMIC.write_text(path, content, expected_version) != OK:
		return {"ok":false,"reason":"checkpoint_replace_failed","retain_lock":DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path))}
	var written_version: String = ATOMIC.bytes_version(content.to_utf8_buffer())
	if handle != null and (not LOCK.guarded_covers(handle, [path]) or ATOMIC.file_version(path) != written_version):
		return {"ok":false,"reason":"checkpoint_changed","home_saved":true}
	return {"ok":true,"payload":payload.duplicate(true),"written_version":written_version}

## SP1: Nur fuer den bestaetigten Weg "neue Kampagne ersetzt vorhandenen Stand"; der Aufrufer haelt die Kampagnensperre.
## Ein gueltiger Vorgaenger bleibt unberuehrt (normale Heimspeicher lehnen einen ungueltigen weiter ab). Ein ungueltiger
## Vorgaenger mit genau dieser Pruefsumme wird bytegleich als <name>.retired-<sha256>.json weggelegt. Das Umbenennen ist
## atomar: scheitert es, bleibt die Datei unveraendert.
static func _retire_invalid_checkpoint_locked(expected_sha256: String, path: String = DEFAULT_PATH) -> Dictionary:
	if _is_v4_solo_path(path): return {"ok":false,"reason":"bound_owner_required"}
	if not _valid_path(path): return {"ok":false,"reason":"invalid_checkpoint_path"}
	if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if not FileAccess.file_exists(path): return {"ok":true,"unchanged":true}
	if expected_sha256.length() != 64 or FileAccess.get_sha256(path) != expected_sha256: return {"ok":false,"reason":"checkpoint_changed"}
	var prior := _load_checkpoint_from_disk(path)
	if prior.get("ok", false): return {"ok":true,"unchanged":true}
	# Nur Parse- und Validierungsfehler gelten als ungueltig. Eine (etwa kurz gesperrte) nicht lesbare Datei bleibt liegen.
	if prior.get("reason") == "checkpoint_missing": return {"ok":false,"reason":"checkpoint_changed"}
	if prior.get("reason") == "checkpoint_unreadable":
		var probe := FileAccess.open(path, FileAccess.READ)
		if probe == null: return {"ok":false,"reason":"checkpoint_unreadable"}
		probe.close() # Lesbar, aber ueber MAX_BYTES: wird nie laden und gilt als ungueltig.
	var archived := path.trim_suffix(".json") + ".retired-" + expected_sha256 + ".json"
	if FileAccess.file_exists(archived):
		if FileAccess.get_sha256(archived) != expected_sha256: return {"ok":false,"reason":"checkpoint_archive_conflict"}
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK: return {"ok":false,"reason":"checkpoint_archive_failed"}
		return {"ok":true,"archived_path":archived}
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(archived)) != OK: return {"ok":false,"reason":"checkpoint_archive_failed"}
	return {"ok":true,"archived_path":archived}

static func _positive_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) > 0
