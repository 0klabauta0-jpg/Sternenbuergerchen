class_name MissionTeamChipPresenter
extends RefCounted

const TEAM_OWNERSHIP_CONTRACT_SCRIPT: GDScript = preload("res://scripts/mission/mission_multiplayer_team_ownership_contract.gd")


func build_snapshot(network_contract_snapshot: Dictionary, play_mode: String = "") -> Dictionary:
	var peer_teams: Dictionary = Dictionary(network_contract_snapshot.get("peer_teams", {})).duplicate(true)
	var resolved_play_mode: String = _resolve_play_mode(peer_teams, play_mode)
	var authority_visual: Dictionary = build_authority_visual_snapshot(network_contract_snapshot)
	var ownership_snapshot: Dictionary = Dictionary(TEAM_OWNERSHIP_CONTRACT_SCRIPT.call(
		"build_team_ownership_snapshot",
		TEAM_OWNERSHIP_CONTRACT_SCRIPT.call("build_default_team_readability_slice"),
		{"peer_teams": peer_teams},
		resolved_play_mode
	))
	var chips: Array = []
	for entry_variant in Array(ownership_snapshot.get("team_readability", [])):
		var entry: Dictionary = Dictionary(entry_variant)
		chips.append(_build_chip_entry(entry))
	return {
		"configured": bool(ownership_snapshot.get("configured", false)),
		"valid": bool(ownership_snapshot.get("valid", false)),
		"errors": PackedStringArray(ownership_snapshot.get("errors", PackedStringArray())),
		"runtime_authority": "MissionTeamChipPresenter",
		"source_authority": String(ownership_snapshot.get("runtime_authority", "MissionMultiplayerTeamOwnershipContract")),
		"ui_sets_gameplay_truth": false,
		"play_mode": resolved_play_mode,
		"chip_count": chips.size(),
		"chips": chips,
		"summary_text": String(ownership_snapshot.get("team_readability_summary", "")),
		"status_text": _build_status_text(chips),
		"compact_status_text": _build_compact_status_text(chips),
		"display_text": _build_player_status_text(chips),
		"tooltip_text": _build_tooltip_text(chips),
		"authority_visual": authority_visual,
		"authority_visible": bool(authority_visual.get("visible", false)),
		"authority_compact_text": String(authority_visual.get("compact_text", "")),
		"authority_tooltip_text": String(authority_visual.get("tooltip_text", "")),
	}


func build_authority_visual_snapshot(network_contract_snapshot: Dictionary) -> Dictionary:
	var accepted_count: int = int(network_contract_snapshot.get("accepted_count", 0))
	var rejected_count: int = int(network_contract_snapshot.get("rejected_count", 0))
	var last_rejection: Dictionary = Dictionary(network_contract_snapshot.get("last_rejection", {})).duplicate(true)
	var last_reason: String = String(last_rejection.get("reason", "")).strip_edges()
	var last_peer_id: int = int(last_rejection.get("peer_id", 0))
	var last_reject_label: String = _build_reject_reason_label(last_reason)
	var last_reject_target: String = _build_reject_target_label(last_rejection)
	var feedback_line: String = _build_authority_feedback_line(accepted_count, rejected_count, last_peer_id, last_reject_label)
	var feedback_detail: String = _build_authority_feedback_detail(last_peer_id, last_reject_label, last_reject_target)
	var visible_feedback_text: String = _build_visible_feedback_text(rejected_count, last_peer_id, last_reject_label)
	var action_hint: Dictionary = _build_reject_action_hint(last_reason, last_peer_id, last_rejection, network_contract_snapshot)
	var visible_action_text: String = String(action_hint.get("visible_action_text", "")).strip_edges()
	var next_action_text: String = String(action_hint.get("next_action_text", "")).strip_edges()
	var next_action_detail: String = String(action_hint.get("next_action_detail", "")).strip_edges()
	var visible: bool = accepted_count > 0 or rejected_count > 0 or not last_reason.is_empty()
	var compact_text := ""
	if visible:
		compact_text = "AUTH OK%d/RJ%d" % [accepted_count, rejected_count]
	var attention_tone: String = _build_authority_tone(accepted_count, rejected_count)
	var tooltip_text: String = _build_player_authority_tooltip(accepted_count, rejected_count, last_peer_id, last_reason, _player_team_label(last_peer_id, network_contract_snapshot)) if visible else ""
	return {
		"schema": "sternenbuergerchen.host_client_authority_visual.v1",
		"task_id": "TASK_625",
		"visible": visible,
		"accepted_count": accepted_count,
		"rejected_count": rejected_count,
		"last_reject_reason": last_reason,
		"last_reject_label": last_reject_label,
		"last_reject_target": last_reject_target,
		"last_reject_peer_id": last_peer_id,
		"compact_text": compact_text,
		"visible_feedback_text": visible_feedback_text,
		"visible_feedback_ready": not visible_feedback_text.is_empty(),
		"visible_action_text": visible_action_text,
		"next_action_text": next_action_text,
		"next_action_detail": next_action_detail,
		"next_action_ready": not next_action_text.is_empty() or not next_action_detail.is_empty(),
		"action_followup_task_id": "TASK_650",
		"feedback_line": feedback_line,
		"feedback_detail": feedback_detail,
		"tooltip_text": tooltip_text,
		"input_feedback_ready": visible and (not feedback_line.is_empty() or not compact_text.is_empty()),
		"attention_tone": attention_tone,
		"tone": attention_tone,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


# Spielertext zum Ablehnungs-Tooltip; Rohgrund, Team- und Einheiten-IDs bleiben in den Diagnosefeldern.
func _build_player_authority_tooltip(accepted_count: int, rejected_count: int, peer_id: int, reason: String, team_label: String) -> String:
	var parts := PackedStringArray(["Befehlsprüfung: %d angenommen, %d abgelehnt" % [accepted_count, rejected_count]])
	var normalized: String = reason.strip_edges().to_lower()
	if normalized.is_empty():
		return parts[0]
	var cause := "nicht erlaubt"
	var next_step := ""
	match normalized:
		"peer_team_mismatch":
			cause = "falsches Team"
			next_step = "Nimm einen Trupp deines Teams." if team_label.is_empty() else "Nimm einen Trupp von Team %s." % team_label
		"unit_team_mismatch":
			cause = "Figur gehört zu einem anderen Team"
			next_step = "Wähle eine Figur deines Teams."
		"fireteam_not_assigned_to_peer":
			cause = "Trupp nicht zugewiesen"
			next_step = "Wähle einen dir zugewiesenen Trupp."
		"fireteam_role_missing_fireteam":
			cause = "kein Trupp gewählt"
		"state_mutation_key:damage":
			cause = "Änderung am Spielstand gesperrt"
		"spectator_cannot_command":
			cause = "Zuschauer können nicht befehlen"
			next_step = "Wechsle vom Zuschauerplatz in ein Team."
		"host_required":
			cause = "nur der Host darf das"
		"request_on_non_authority":
			cause = "nicht vom Host bestätigt"
		"peer_has_no_team":
			cause = "noch in keinem Team"
			next_step = "Tritt zuerst einem Team bei."
	var player := "Spieler %d" % peer_id if peer_id > 0 else "Unbekannter Spieler"
	parts.append("Zuletzt abgelehnt: %s, %s" % [player, cause])
	if not next_step.is_empty():
		parts.append("Nächster Schritt: %s" % next_step)
	return "\n".join(parts)


func _player_team_label(peer_id: int, network_contract_snapshot: Dictionary) -> String:
	return _build_reject_action_team_label(_resolve_peer_team_id(peer_id, network_contract_snapshot))


func _build_authority_tone(accepted_count: int, rejected_count: int) -> String:
	if rejected_count > 0 and accepted_count > 0:
		return "mixed"
	if rejected_count > 0:
		return "reject"
	if accepted_count > 0:
		return "accepted"
	return "idle"


func _build_authority_feedback_line(accepted_count: int, rejected_count: int, peer_id: int, reject_label: String) -> String:
	if rejected_count > 0:
		var peer_text: String = "P%d" % peer_id if peer_id > 0 else "P?"
		var reason_text: String = reject_label.strip_edges()
		if reason_text.is_empty():
			reason_text = "command blocked"
		return "AUTH BLOCKED %s: %s" % [peer_text, reason_text]
	if accepted_count > 0:
		return "AUTH ACCEPTED"
	return ""


func _build_visible_feedback_text(rejected_count: int, peer_id: int, reject_label: String) -> String:
	if rejected_count <= 0:
		return ""
	var peer_text: String = "P%d" % peer_id if peer_id > 0 else "P?"
	var reason_text: String = reject_label.strip_edges()
	if reason_text.is_empty():
		reason_text = "command blocked"
	return "BLOCK %s %s" % [peer_text, reason_text]


func _build_authority_feedback_detail(peer_id: int, reject_label: String, target_label: String) -> String:
	if reject_label.strip_edges().is_empty():
		return ""
	var peer_text: String = "Peer %d" % peer_id if peer_id > 0 else "Peer"
	var target_text: String = target_label.strip_edges()
	if target_text.is_empty():
		return "%s command blocked by server authority." % peer_text
	return "%s cannot command %s." % [peer_text, target_text]


func _build_reject_action_hint(reason: String, peer_id: int, last_rejection: Dictionary, network_contract_snapshot: Dictionary) -> Dictionary:
	var normalized_reason: String = reason.strip_edges().to_lower()
	if normalized_reason.is_empty():
		return {}
	var owned_team_id: String = _resolve_peer_team_id(peer_id, network_contract_snapshot)
	var owned_team_label: String = _build_reject_action_team_label(owned_team_id)
	match normalized_reason:
		"peer_team_mismatch":
			if owned_team_label.is_empty():
				return {
					"visible_action_text": "USE OWN TEAM",
					"next_action_text": "Use your assigned team.",
					"next_action_detail": "Use the fireteam assigned to this peer before issuing the command.",
				}
			return {
				"visible_action_text": "USE %s" % owned_team_label,
				"next_action_text": "Use %s fireteam." % owned_team_label,
				"next_action_detail": "Peer %d should command the %s fireteam instead of this target." % [peer_id, owned_team_label],
			}
		"unit_team_mismatch":
			return {
				"visible_action_text": "USE OWN UNIT",
				"next_action_text": "Select a unit from your team.",
				"next_action_detail": "The selected unit belongs to another team; pick one of your assigned units.",
			}
		"fireteam_not_assigned_to_peer":
			return {
				"visible_action_text": "PICK ASSIGNED FT",
				"next_action_text": "Pick an assigned fireteam.",
				"next_action_detail": "This peer can only command fireteams assigned to its team.",
			}
		"peer_has_no_team":
			return {
				"visible_action_text": "JOIN TEAM",
				"next_action_text": "Join or assign a team first.",
				"next_action_detail": "This peer has no team assignment for command authority.",
			}
		"spectator_cannot_command":
			return {
				"visible_action_text": "SPECTATE ONLY",
				"next_action_text": "Switch from spectator to a team slot.",
				"next_action_detail": "Spectator peers cannot issue gameplay commands.",
			}
	if last_rejection.has("team_id") or last_rejection.has("fireteam_id"):
		return {
			"visible_action_text": "CHECK TEAM",
			"next_action_text": "Check team assignment.",
			"next_action_detail": "Review the peer/team/fireteam assignment before retrying.",
		}
	return {}


func _resolve_peer_team_id(peer_id: int, network_contract_snapshot: Dictionary) -> String:
	if peer_id <= 0:
		return ""
	var peer_teams: Dictionary = Dictionary(network_contract_snapshot.get("peer_teams", {}))
	if peer_teams.has(peer_id):
		return String(peer_teams.get(peer_id, "")).strip_edges()
	var peer_id_text: String = str(peer_id)
	if peer_teams.has(peer_id_text):
		return String(peer_teams.get(peer_id_text, "")).strip_edges()
	return ""


func _build_reject_action_team_label(team_id: String) -> String:
	match team_id.strip_edges().to_lower():
		"team_alpha":
			return "ALPHA"
		"team_bravo":
			return "BRAVO"
		"":
			return ""
	var normalized: String = team_id.strip_edges()
	if normalized.to_lower().begins_with("team_"):
		normalized = normalized.substr("team_".length())
	return normalized.to_upper()


func _build_reject_reason_label(reason: String) -> String:
	match reason.strip_edges().to_lower():
		"peer_team_mismatch":
			return "wrong team"
		"unit_team_mismatch":
			return "unit belongs to another team"
		"fireteam_not_assigned_to_peer":
			return "fireteam not assigned"
		"fireteam_role_missing_fireteam":
			return "fireteam missing"
		"state_mutation_key:damage":
			return "state change blocked"
		"spectator_cannot_command":
			return "spectator cannot command"
		"host_required":
			return "host command required"
		"request_on_non_authority":
			return "not the authority"
		"peer_has_no_team":
			return "peer has no team"
		"":
			return ""
	return reason.strip_edges().replace("_", " ")


func _build_reject_target_label(last_rejection: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var team_id: String = String(last_rejection.get("team_id", "")).strip_edges()
	var fireteam_id: String = String(last_rejection.get("fireteam_id", "")).strip_edges()
	var unit_id: String = String(last_rejection.get("unit_id", "")).strip_edges()
	if not team_id.is_empty():
		parts.append(team_id)
	if not fireteam_id.is_empty():
		parts.append("FT %s" % fireteam_id)
	if not unit_id.is_empty():
		parts.append(unit_id)
	return " / ".join(parts)


func _build_chip_entry(entry: Dictionary) -> Dictionary:
	var short_label: String = String(entry.get("short_label", "")).strip_edges()
	var ownership_label: String = String(entry.get("ownership_label", "")).strip_edges()
	var spawn_marker_id: String = String(entry.get("spawn_marker_id", "")).strip_edges()
	var spawn_label: String = String(entry.get("spawn_label", "")).strip_edges()
	var chip_text: String = String(entry.get("badge_text", "")).strip_edges()
	if chip_text.is_empty():
		chip_text = "%s | %s | %s" % [short_label, ownership_label, spawn_marker_id]
	return {
		"team_id": String(entry.get("team_id", "")).strip_edges(),
		"short_label": short_label,
		"team_color_hex": String(entry.get("team_color_hex", "")),
		"icon_text": _team_icon_text(String(entry.get("team_id", ""))),
		"spawn_icon_text": _spawn_icon_text(spawn_marker_id),
		"compact_text": _build_compact_chip_text(String(entry.get("team_id", "")), short_label, ownership_label, spawn_marker_id),
		"compact_owner_label": _compact_owner_label(ownership_label),
		"icon_tooltip": _build_icon_tooltip(short_label, ownership_label, spawn_marker_id),
		"visual_priority": _team_visual_priority(String(entry.get("team_id", ""))),
		"ownership_label": ownership_label,
		"control_label": String(entry.get("control_label", "")),
		"spawn_marker_id": spawn_marker_id,
		"spawn_label": spawn_label,
		"chip_text": chip_text,
		"spawn_chip_text": String(entry.get("spawn_chip_text", "%s | %s" % [short_label, spawn_label])),
		"readability_tone": String(entry.get("readability_tone", "")),
		"npc_controlled": bool(entry.get("npc_controlled", false)),
		"assigned_peer_ids": PackedInt32Array(entry.get("assigned_peer_ids", PackedInt32Array())),
		"ui_sets_gameplay_truth": false,
	}


func _build_status_text(chips: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for chip_variant in chips:
		var chip: Dictionary = Dictionary(chip_variant)
		var short_label: String = String(chip.get("short_label", "")).strip_edges()
		var ownership_label: String = String(chip.get("ownership_label", "")).strip_edges()
		var spawn_marker_id: String = String(chip.get("spawn_marker_id", "")).strip_edges()
		if short_label.is_empty() or ownership_label.is_empty():
			continue
		if spawn_marker_id.is_empty():
			parts.append("%s: %s" % [short_label, ownership_label])
		else:
			parts.append("%s: %s @ %s" % [short_label, ownership_label, spawn_marker_id])
	if parts.is_empty():
		return "Teams: not configured"
	return "Teams: %s" % " | ".join(parts)


func _build_compact_status_text(chips: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for chip_variant in chips:
		var chip: Dictionary = Dictionary(chip_variant)
		var compact_text: String = String(chip.get("compact_text", "")).strip_edges()
		if compact_text.is_empty():
			continue
		parts.append(compact_text)
	if parts.is_empty():
		return "Teams: not configured"
	return "Teams: %s" % " | ".join(parts)


func _build_player_status_text(chips: Array) -> String:
	var parts := PackedStringArray()
	for chip_variant in chips:
		var chip := Dictionary(chip_variant)
		var short_label := String(chip.get("short_label", "")).strip_edges()
		var owner := String(chip.get("compact_owner_label", "")).strip_edges()
		var spawn := String(chip.get("spawn_icon_text", "")).strip_edges()
		if short_label.is_empty():
			continue
		parts.append("%s %s %s" % [short_label.left(1).to_upper(), owner, spawn])
	if parts.is_empty():
		return "Einsatz: kein Team zugewiesen"
	return "Einsatz: %s" % " | ".join(parts)


func _build_tooltip_text(chips: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("Teamzuordnung")
	for chip_variant in chips:
		var chip: Dictionary = Dictionary(chip_variant)
		var short_label: String = String(chip.get("short_label", "")).strip_edges()
		var ownership_label: String = String(chip.get("ownership_label", "")).strip_edges()
		var spawn_marker_id: String = String(chip.get("spawn_marker_id", "")).strip_edges()
		if short_label.is_empty() or ownership_label.is_empty():
			continue
		parts.append("%s: %s · %s" % [
			short_label,
			_player_owner_label(ownership_label),
			_player_landing_label(spawn_marker_id),
		])
	if parts.size() <= 1:
		parts.append("Kein Team zugewiesen")
	return "\n".join(parts)


# Anzeigetexte fuer Spieler; status_text/chip_text behalten die Rohwerte fuer Diagnosen.
func _player_owner_label(ownership_label: String) -> String:
	var owner: String = ownership_label.strip_edges()
	var lower_owner: String = owner.to_lower()
	if lower_owner == "host peer 1":
		return "Spieler 1 (Host)"
	if lower_owner.begins_with("peer "):
		return "Spieler %s" % owner.substr(5).strip_edges()
	if lower_owner.contains("npc"):
		return "Computer"
	return owner if not owner.is_empty() else "nicht besetzt"


func _player_landing_label(spawn_marker_id: String) -> String:
	match spawn_marker_id.strip_edges().to_lower():
		"spawn_alpha":
			return "Landepunkt Alpha"
		"spawn_bravo":
			return "Landepunkt Bravo"
		_:
			return "Landepunkt offen"


func _build_compact_chip_text(team_id: String, short_label: String, ownership_label: String, spawn_marker_id: String) -> String:
	var label: String = short_label.strip_edges()
	if label.is_empty():
		label = "Team"
	var owner: String = _compact_owner_label(ownership_label)
	if owner.is_empty():
		owner = "?"
	return "%s %s %s %s" % [_team_icon_text(team_id), label, owner, _spawn_icon_text(spawn_marker_id)]


func _compact_owner_label(ownership_label: String) -> String:
	var owner: String = ownership_label.strip_edges()
	if owner.is_empty():
		return "?"
	var lower_owner: String = owner.to_lower()
	if lower_owner == "host peer 1":
		return "Host"
	if lower_owner.begins_with("peer "):
		return "P%s" % owner.substr(5).strip_edges()
	if lower_owner.contains("npc"):
		return "NPC"
	return owner


func _build_icon_tooltip(short_label: String, ownership_label: String, spawn_marker_id: String) -> String:
	var owner: String = ownership_label.strip_edges()
	if owner.is_empty():
		owner = "Owner not set"
	var spawn: String = spawn_marker_id.strip_edges()
	if spawn.is_empty():
		spawn = "spawn not set"
	return "%s | %s | %s" % [short_label, owner, spawn]


func _team_icon_text(team_id: String) -> String:
	match team_id.strip_edges().to_lower():
		"team_alpha":
			return "[A]"
		"team_bravo":
			return "[B]"
		_:
			return "[T]"


func _spawn_icon_text(spawn_marker_id: String) -> String:
	match spawn_marker_id.strip_edges().to_lower():
		"spawn_alpha":
			return "A-LZ"
		"spawn_bravo":
			return "B-LZ"
		"":
			return "LZ?"
		_:
			return spawn_marker_id.strip_edges()


func _team_visual_priority(team_id: String) -> int:
	match team_id.strip_edges().to_lower():
		"team_alpha":
			return 10
		"team_bravo":
			return 20
		_:
			return 90


func _resolve_play_mode(peer_teams: Dictionary, requested_play_mode: String) -> String:
	var normalized: String = requested_play_mode.strip_edges().to_lower()
	if normalized in [
		TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_SINGLEPLAYER,
		TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_COOP,
		TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_MULTIPLAYER_PVP,
	]:
		return normalized
	for peer_id_variant in peer_teams.keys():
		var peer_id: int = int(peer_id_variant)
		var team_id: String = String(peer_teams.get(peer_id_variant, "")).strip_edges()
		if peer_id > 1 and team_id == "team_bravo":
			return TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_MULTIPLAYER_PVP
	return TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_COOP
