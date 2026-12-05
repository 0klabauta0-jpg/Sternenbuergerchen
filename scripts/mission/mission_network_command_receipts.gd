extends RefCounted
## MCA-E1 (Missionscontroller-Aufteilung, 30.11.2026): lokale Client-Netzquittungen fuer Missionsschiff- und Truppbefehle.
## Zweck: einzige Quelle fuer command_id-Zaehler, ausstehende Befehle je Schiff/Trupp, kurzlebige Rueckmeldung je Schiff
## und Diagnosezaehler. Bestaetigter Spielzustand bleibt beim Host/SimulationRoot; hier liegt nur "warte auf Host".
## Lebenszeit: genau eine Controller-/Ortsinstanz (Missionsszene der Sitzung). Nicht gespeichert, nicht repliziert.
## Owner-Grenze: kein Node, keine Signale, kein Senden. Der Controller sendet ueber SimulationRoot, verteilt
## network_command_result_received nach source_context und setzt _last_command_text/_update_ui.
## Ausstehende Truppbefehle laufen wie Schiffsbefehle nach PENDING_TIMEOUT_SECONDS ab (Review 04.12. MP4,
## docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md). Kein Reset bei Rejoin (reset() steht bereit).
## Task: docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md

const AIR_DEFENSE_PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const PENDING_TIMEOUT_SECONDS: float = 8.0
const RESULT_FEEDBACK_SECONDS: float = 3.0
const APPROACH_ANGLES: PackedStringArray = ["NW", "NE", "SW", "SE"]

var _network_dropship_command_sequence: int = 0
var _network_fireteam_command_sequence: int = 0
var _pending_network_fireteam_commands: Dictionary = {}
var _pending_network_fireteam_remaining_seconds: Dictionary = {}
var _network_fireteam_command_feedback: Dictionary = {}
var _pending_network_dropship_commands_by_craft: Dictionary = {}
var _network_dropship_feedback_by_craft: Dictionary = {}
var _network_dropship_pending_timeout_count: int = 0
var _network_dropship_pending_blocked_submit_count: int = 0


# --- Missionsschiffe ---

func next_dropship_command_id(peer_id: int, craft_id: String, command_type: String) -> String:
	_network_dropship_command_sequence += 1
	return "dropship:%d:%d:%s:%s" % [peer_id, _network_dropship_command_sequence, craft_id, command_type.strip_edges().to_lower()]


func begin_dropship(craft_id: String, command_id: String, command_type: String, payload: Dictionary, compact_line: String) -> void:
	_pending_network_dropship_commands_by_craft[craft_id] = {
		"command_id": command_id,
		"command_type": command_type,
		"phase": "request_sent",
		"remaining_seconds": PENDING_TIMEOUT_SECONDS,
		"payload": payload.duplicate(true),
		"compact_line": compact_line,
	}


func note_blocked_dropship_submit() -> void:
	_network_dropship_pending_blocked_submit_count += 1


func clear_dropship_feedback(craft_id: String) -> void:
	_network_dropship_feedback_by_craft.erase(craft_id)


## Nur der Pending-Teil des Hostresultats. Rueckmeldungstext/-ton setzt der Controller ueber set_dropship_feedback.
func apply_dropship_result(result: Dictionary) -> void:
	var accepted: bool = bool(result.get("accepted", false))
	var command_type: String = String(result.get("command_type", "")).strip_edges().to_lower()
	var craft_id: String = String(result.get("craft_id", "")).strip_edges()
	var command_id: String = String(result.get("command_id", "")).strip_edges()
	var pending: Dictionary = Dictionary(_pending_network_dropship_commands_by_craft.get(craft_id, {}))
	if not pending.is_empty() and (command_id.is_empty() or String(pending.get("command_id", "")) == command_id):
		if accepted:
			pending["phase"] = "accepted_waiting_snapshot"
			pending["compact_line"] = "%s %s HOST OK" % [action_label(command_type), craft_id]
			_pending_network_dropship_commands_by_craft[craft_id] = pending
		else:
			_pending_network_dropship_commands_by_craft.erase(craft_id)


func set_dropship_feedback(craft_id: String, compact_line: String, tone: String) -> void:
	var normalized_craft_id: String = craft_id.strip_edges()
	if normalized_craft_id.is_empty() or compact_line.strip_edges().is_empty():
		return
	_network_dropship_feedback_by_craft[normalized_craft_id] = {
		"compact_line": compact_line.strip_edges(),
		"tone": tone.strip_edges().to_lower(),
		"remaining_seconds": RESULT_FEEDBACK_SECONDS,
		"read_only": true,
	}


## Host-Karten bestaetigen ausstehende Befehle. true, wenn mindestens ein Pending-Eintrag erfuellt wurde.
func apply_dropship_cards(incoming_cards: Array) -> bool:
	if _pending_network_dropship_commands_by_craft.is_empty():
		return false
	var incoming_by_craft: Dictionary = {}
	for card_variant in incoming_cards:
		if typeof(card_variant) != TYPE_DICTIONARY:
			continue
		var card: Dictionary = Dictionary(card_variant)
		var craft_id: String = String(card.get("craft_id", "")).strip_edges()
		if not craft_id.is_empty():
			incoming_by_craft[craft_id] = card
	var changed := false
	for craft_id_variant in _pending_network_dropship_commands_by_craft.keys():
		var craft_id: String = String(craft_id_variant)
		if not incoming_by_craft.has(craft_id):
			continue
		var pending: Dictionary = Dictionary(_pending_network_dropship_commands_by_craft.get(craft_id, {}))
		if card_satisfies_pending(Dictionary(incoming_by_craft[craft_id]), pending):
			set_dropship_feedback(craft_id, "%s %s HOST OK" % [action_label(String(pending.get("command_type", ""))), craft_id], "success")
			_pending_network_dropship_commands_by_craft.erase(craft_id)
			changed = true
	return changed


## Zeitlicher Abbau. Abgelaufene Befehle erhalten (wie bisher) sofort die Rueckmeldung "DROPSHIP <id> HOST TIMEOUT"
## und unterliegen im selben Aufruf dem Feedback-Abbau. Rueckgabe {"expired": Array[String], "changed": bool}.
func advance(delta: float) -> Dictionary:
	var expired_craft_ids: Array[String] = []
	var expired_fireteam_ids: Array[String] = []
	if delta <= 0.0 or (_pending_network_dropship_commands_by_craft.is_empty() and _network_dropship_feedback_by_craft.is_empty() and _pending_network_fireteam_remaining_seconds.is_empty()):
		return {"expired": expired_craft_ids, "expired_fireteams": expired_fireteam_ids, "changed": false}
	for fireteam_id_variant in _pending_network_fireteam_remaining_seconds.keys():
		var remaining: float = float(_pending_network_fireteam_remaining_seconds[fireteam_id_variant]) - delta
		if remaining > 0.0:
			_pending_network_fireteam_remaining_seconds[fireteam_id_variant] = remaining
		else:
			expired_fireteam_ids.append(String(fireteam_id_variant))
	for fireteam_id in expired_fireteam_ids:
		_expire_fireteam(fireteam_id)
	for craft_id_variant in _pending_network_dropship_commands_by_craft.keys():
		var craft_id: String = String(craft_id_variant)
		var pending: Dictionary = Dictionary(_pending_network_dropship_commands_by_craft.get(craft_id, {}))
		pending["remaining_seconds"] = maxf(float(pending.get("remaining_seconds", PENDING_TIMEOUT_SECONDS)) - delta, 0.0)
		if float(pending.get("remaining_seconds", 0.0)) <= 0.0:
			expired_craft_ids.append(craft_id)
		else:
			_pending_network_dropship_commands_by_craft[craft_id] = pending
	for craft_id in expired_craft_ids:
		_pending_network_dropship_commands_by_craft.erase(craft_id)
		_network_dropship_pending_timeout_count += 1
		set_dropship_feedback(craft_id, timeout_line(craft_id), "blocked")
	var expired_feedback_craft_ids: Array[String] = []
	for craft_id_variant in _network_dropship_feedback_by_craft.keys():
		var craft_id: String = String(craft_id_variant)
		var feedback: Dictionary = Dictionary(_network_dropship_feedback_by_craft.get(craft_id, {}))
		feedback["remaining_seconds"] = maxf(float(feedback.get("remaining_seconds", RESULT_FEEDBACK_SECONDS)) - delta, 0.0)
		if float(feedback.get("remaining_seconds", 0.0)) <= 0.0:
			expired_feedback_craft_ids.append(craft_id)
		else:
			_network_dropship_feedback_by_craft[craft_id] = feedback
	for craft_id in expired_feedback_craft_ids:
		_network_dropship_feedback_by_craft.erase(craft_id)
	return {"expired": expired_craft_ids, "expired_fireteams": expired_fireteam_ids, "changed": not expired_craft_ids.is_empty() or not expired_feedback_craft_ids.is_empty() or not expired_fireteam_ids.is_empty()}


func replace_dropship_pending(values: Dictionary) -> void:
	_pending_network_dropship_commands_by_craft = values


func replace_dropship_feedback(values: Dictionary) -> void:
	_network_dropship_feedback_by_craft = values


func is_dropship_pending(craft_id: String) -> bool:
	return _pending_network_dropship_commands_by_craft.has(craft_id.strip_edges())


func get_dropship_pending(craft_id: String) -> Dictionary:
	return Dictionary(_pending_network_dropship_commands_by_craft.get(craft_id, {}))


func get_dropship_feedback(craft_id: String) -> Dictionary:
	return Dictionary(_network_dropship_feedback_by_craft.get(craft_id, {}))


func get_pending_count() -> int:
	return _pending_network_dropship_commands_by_craft.size()


## Referenz fuer die Kompatibilitaets-Property des Controllers; nicht von aussen mutieren.
func pending_raw() -> Dictionary:
	return _pending_network_dropship_commands_by_craft


func feedback_raw() -> Dictionary:
	return _network_dropship_feedback_by_craft


func debug_snapshot() -> Dictionary:
	return {
		"pending_count": _pending_network_dropship_commands_by_craft.size(),
		"entries": _pending_network_dropship_commands_by_craft.duplicate(true),
		"timeout_count": _network_dropship_pending_timeout_count,
		"blocked_submit_count": _network_dropship_pending_blocked_submit_count,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


# --- Truppbefehle ---

func next_fireteam_command_id(peer_id: int, fireteam_id: String, command_type: String) -> String:
	_network_fireteam_command_sequence += 1
	return "fireteam:%d:%d:%s:%s" % [peer_id, _network_fireteam_command_sequence, fireteam_id, command_type]


func begin_fireteam(fireteam_id: String, command: Dictionary) -> void:
	_pending_network_fireteam_commands[fireteam_id] = command.duplicate(true)
	_pending_network_fireteam_remaining_seconds[fireteam_id] = PENDING_TIMEOUT_SECONDS


func is_fireteam_pending(fireteam_id: String) -> bool:
	return _pending_network_fireteam_commands.has(fireteam_id)


## Loest den passenden Pending-Eintrag und liefert das neue Feedback-Dict (compact_line fuer _last_command_text).
func apply_fireteam_result(result: Dictionary) -> Dictionary:
	var fireteam_id: String = String(result.get("fireteam_id", "")).strip_edges().to_lower()
	var command_id: String = String(result.get("command_id", "")).strip_edges()
	var pending: Dictionary = Dictionary(_pending_network_fireteam_commands.get(fireteam_id, {}))
	if not pending.is_empty() and (command_id.is_empty() or String(pending.get("command_id", "")) == command_id):
		_pending_network_fireteam_commands.erase(fireteam_id)
		_pending_network_fireteam_remaining_seconds.erase(fireteam_id)
	var accepted: bool = bool(result.get("accepted", false))
	var command_type: String = String(result.get("command_type", pending.get("command_type", "move"))).strip_edges().to_lower()
	var reason: String = String(result.get("reason", "")).strip_edges()
	var compact_line: String = "%s %s HOST OK" % [command_type.to_upper(), fireteam_id.to_upper()] if accepted else "%s %s BLOCKIERT | %s" % [command_type.to_upper(), fireteam_id.to_upper(), reason_label(reason)]
	_network_fireteam_command_feedback = {
		"status": "accepted" if accepted else "blocked",
		"accepted": accepted,
		"fireteam_id": fireteam_id,
		"command_type": command_type,
		"reason": reason,
		"compact_line": compact_line,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}
	return _network_fireteam_command_feedback


func _expire_fireteam(fireteam_id: String) -> void:
	var pending: Dictionary = Dictionary(_pending_network_fireteam_commands.get(fireteam_id, {}))
	_pending_network_fireteam_commands.erase(fireteam_id)
	_pending_network_fireteam_remaining_seconds.erase(fireteam_id)
	var command_type: String = String(pending.get("command_type", "move")).strip_edges().to_lower()
	_network_fireteam_command_feedback = {
		"status": "blocked",
		"accepted": false,
		"fireteam_id": fireteam_id,
		"command_type": command_type,
		"reason": "host_timeout",
		"compact_line": "%s %s HOST TIMEOUT" % [command_type.to_upper(), fireteam_id.to_upper()],
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


func fireteam_feedback() -> Dictionary:
	return _network_fireteam_command_feedback.duplicate(true)


func reset() -> void:
	_network_dropship_command_sequence = 0
	_network_fireteam_command_sequence = 0
	_pending_network_fireteam_commands = {}
	_pending_network_fireteam_remaining_seconds = {}
	_network_fireteam_command_feedback = {}
	_pending_network_dropship_commands_by_craft = {}
	_network_dropship_feedback_by_craft = {}
	_network_dropship_pending_timeout_count = 0
	_network_dropship_pending_blocked_submit_count = 0


# --- Reine Hilfen (gleiche Texte wie bisher im Controller) ---

static func timeout_line(craft_id: String) -> String:
	return "DROPSHIP %s HOST TIMEOUT" % craft_id


static func card_satisfies_pending(card: Dictionary, pending: Dictionary) -> bool:
	var command_type: String = String(pending.get("command_type", "")).strip_edges().to_lower()
	var payload: Dictionary = Dictionary(pending.get("payload", {}))
	match command_type:
		"set_lz":
			var expected_position: Vector2 = Vector2(payload.get("lz_position", payload.get("target_position", Vector2.ZERO)))
			return bool(card.get("has_lz_position", false)) and Vector2(card.get("lz_position", Vector2.ZERO)).is_equal_approx(expected_position)
		"clear_lz":
			return not bool(card.get("has_lz_position", false))
		"set_dropship_approach":
			# Bei laufender Absetzfolge haelt der Host die Wahl im Folgewinkel; approach_angle ist dann der geflogene Winkel (C1).
			return sanitize_approach_angle_name(String(card.get("next_approach_angle", card.get("approach_angle", "")))) == sanitize_approach_angle_name(String(payload.get("approach_angle", "")))
		"set_dropship_approach_style":
			return AIR_DEFENSE_PLAN.sanitize_style(String(card.get("approach_style", ""))) == AIR_DEFENSE_PLAN.sanitize_style(String(payload.get("approach_style", "")))
		"set_dropship_approach_path":
			return AIR_DEFENSE_PLAN.sanitize_path(String(card.get("approach_path", ""))) == AIR_DEFENSE_PLAN.sanitize_path(String(payload.get("approach_path", "")))
		"set_dropship_arrival_mode":
			return AIR_DEFENSE_PLAN.sanitize_arrival_mode(String(card.get("arrival_mode", ""))) == AIR_DEFENSE_PLAN.sanitize_arrival_mode(String(payload.get("arrival_mode", "")))
		"call_dropship":
			return String(card.get("state", "")).strip_edges().to_lower() != "waiting"
		"return_dropship":
			# Nur der Rueckweg bestaetigt die Rueckkehr; to_mission ist der Anflug (MP8).
			# Ein gelandetes Schiff startet die Rueckkehr als outbound (Abflug vom Landeplatz).
			return String(card.get("state", "")).strip_edges().to_lower() in ["outbound", "to_fob", "to_homebase"]
	return false


static func sanitize_approach_angle_name(angle_name: String, fallback: String = "NW") -> String:
	var normalized_name: String = angle_name.strip_edges().to_upper()
	if APPROACH_ANGLES.has(normalized_name):
		return normalized_name
	var normalized_fallback: String = fallback.strip_edges().to_upper()
	if APPROACH_ANGLES.has(normalized_fallback):
		return normalized_fallback
	return "NW"


static func action_label(command_type: String) -> String:
	match command_type.strip_edges().to_lower():
		"set_lz":
			return "LZ"
		"set_dropship_approach":
			return "APPROACH"
		"set_dropship_approach_style":
			return "ANFLUGSTIL"
		"set_dropship_approach_path":
			return "ANFLUGART"
		"set_dropship_arrival_mode":
			return "ANKUNFT"
		"call_dropship":
			return "DROP"
		"return_dropship":
			return "RETURN"
	return "DROPSHIP"


static func reason_label(reason: String) -> String:
	var normalized_reason: String = reason.strip_edges().to_lower()
	match normalized_reason:
		"peer_team_mismatch", "unit_team_mismatch":
			return "FALSCHES TEAM"
		"fireteam_not_assigned_to_peer":
			return "FIRETEAM NICHT ZUGEWIESEN"
		"interaction_reserved_by_other_fireteam":
			return "ANDERES FIRETEAM AKTIV"
		"spectator_cannot_command":
			return "ZUSCHAUER KANN NICHT BEFEHLEN"
		"request_on_non_authority", "host_required":
			return "HOST ERFORDERLICH"
		"command_not_whitelisted":
			return "BEFEHL NICHT ERLAUBT"
	if normalized_reason.begins_with("state_mutation_key:"):
		return "UNGUELTIGE DATEN"
	if normalized_reason.is_empty():
		return "UNBEKANNT"
	return normalized_reason.replace("_", " ").to_upper()
