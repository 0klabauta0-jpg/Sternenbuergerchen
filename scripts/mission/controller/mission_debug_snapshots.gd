extends RefCounted
## G1 (Controller-Aufteilung, Schritt S1a, 01.12.2026): Pruefer-Schnappschuesse des Missions-Controllers.
## Die Funktionen sind 1:1 aus scripts/tests/mission_tactical_sandbox_controller.gd hierher gewandert (Text unveraendert, nur Zugriffe auf Controller-Zustand
## laufen ueber `host`). Am Controller bleibt unter dem alten Namen eine Weiterleitung. Entsteht erst beim ersten Aufruf (load), nicht beim Parsen des Controllers.

var host: TacticalInputController


func _init(controller: TacticalInputController) -> void:
	host = controller


func get_station_scenario_debrief_handoff_cue_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var handoff: Dictionary = Dictionary(command_feedback.get("station_scenario_debrief_handoff_cue", {})).duplicate(true)
	var mission_control_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var handoff_line: String = String(handoff.get("handoff_line", "")).strip_edges()
	if bool(handoff.get("handoff_ready", false)) and not handoff_line.is_empty() and not mission_control_text.contains(handoff_line):
		mission_control_text = host._build_strategic_status_text()
	var chain: PackedStringArray = PackedStringArray(Array(handoff.get("handoff_chain", [])))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"station_route_complete",
			bool(handoff.get("route_complete", false)),
			"Station route is complete before the Debrief handoff appears."
		),
		host._build_mission_first_move_readability_check(
			"cue_points_to_debrief",
			bool(handoff.get("cue_points_to_debrief", false)) and String(handoff.get("cue_line", "")).contains("Debrief"),
			"Station cue points to Debrief after Cargo is gone."
		),
		host._build_mission_first_move_readability_check(
			"handoff_line_visible",
			bool(handoff.get("handoff_ready", false)) and not handoff_line.is_empty() and mission_control_text.contains(handoff_line),
			"Mission Control shows the Station Debrief/Homebase handoff line."
		),
		host._build_mission_first_move_readability_check(
			"handoff_chain_complete",
			chain.has("station_route_complete") and chain.has("debrief_review") and chain.has("return_homebase"),
			"Handoff chain names station route completion, Debrief review and Homebase return."
		),
		host._build_mission_first_move_readability_check(
			"identity_body_keeps_route_context",
			String(handoff.get("display_route_line", "")).contains("AA > DOOR > COM > CARGO") and String(handoff.get("identity_body_text", "")).contains(String(handoff.get("cue_line", ""))),
			"Identity body keeps the station route and final cue visible together."
		),
		host._build_mission_first_move_readability_check(
			"handoff_line_compact",
			bool(handoff.get("handoff_line_within_limit", false)),
			"Station handoff line stays compact enough for Mission Control."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(handoff.get("read_only", false))
				and not bool(handoff.get("ui_sets_gameplay_truth", true))
				and not bool(handoff.get("creates_navigation", true))
				and not bool(handoff.get("creates_command", true)),
			"Station handoff cue reads existing state and does not navigate or enqueue commands."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.station_scenario_debrief_handoff_cue.v1",
		"task_id": "TASK_743",
		"handoff": handoff,
		"handoff_line": handoff_line,
		"mission_control_status_text": mission_control_text,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"recommended_next_task": "TASK_727 - Station Scenario F6/Host Client Playtest Notes",
	}


func get_station_scenario_hud_overlap_pass_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var density: Dictionary = Dictionary(command_feedback.get("mission_hud_interaction_density", {})).duplicate(true)
	var identity_body: Dictionary = Dictionary(command_feedback.get("station_scenario_identity_body", {})).duplicate(true)
	var route_line: String = String(density.get("station_route_line", command_feedback.get("station_route_run_line", ""))).strip_edges()
	var cue_line: String = String(density.get("station_route_cue_line", command_feedback.get("station_scenario_route_cue_line", ""))).strip_edges()
	var mission_control_line: String = String(density.get("mission_control_line", command_feedback.get("mission_hud_interaction_line", ""))).strip_edges()
	var route_in_identity: bool = bool(identity_body.get("active", false)) and String(identity_body.get("route_line", "")).strip_edges() == route_line
	var route_deferred: bool = bool(density.get("station_route_line_deferred_to_identity", false))
	var cue_prioritized: bool = bool(density.get("station_route_cue_prioritized", false))
	var line_limit: int = int(density.get("line_char_limit", 180))
	return {
		"schema": "sternenbuergerchen.station_scenario_hud_overlap_pass.v1",
		"task_id": "TASK_733",
		"active": route_deferred and cue_prioritized and not cue_line.is_empty(),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"source": "command_feedback_mission_hud_interaction_density",
		"density_policy_id": String(density.get("station_route_density_policy_id", "")),
		"route_line": route_line,
		"cue_line": cue_line,
		"mission_control_line": mission_control_line,
		"route_in_identity_body": route_in_identity,
		"route_line_deferred_to_identity": route_deferred,
		"objective_cargo_deferred_to_route_cue": bool(density.get("objective_cargo_deferred_to_route_cue", false)),
		"cue_prioritized_in_act_line": cue_prioritized,
		"mission_control_contains_route": not route_line.is_empty() and mission_control_line.contains(route_line),
		"mission_control_contains_cue": not cue_line.is_empty() and mission_control_line.contains(cue_line),
		"line_char_limit": line_limit,
		"line_length": mission_control_line.length(),
		"line_within_limit": mission_control_line.length() <= line_limit,
		"visible_line_count": int(density.get("visible_line_count", 0)),
		"max_visible_line_count": int(density.get("max_visible_line_count", 1)),
	}


func get_station_scenario_performance_feel_pass_snapshot(performance_sample: Dictionary = {}) -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var density: Dictionary = Dictionary(command_feedback.get("mission_hud_interaction_density", {})).duplicate(true)
	var overlap: Dictionary = get_station_scenario_hud_overlap_pass_snapshot()
	var cue: Dictionary = Dictionary(command_feedback.get("station_scenario_route_cue_polish", {})).duplicate(true)
	var sample_count: int = int(performance_sample.get("sample_count", 0))
	var total_usec: int = int(performance_sample.get("total_usec", 0))
	var max_usec: int = int(performance_sample.get("max_usec", 0))
	var avg_usec: int = int(performance_sample.get("avg_usec", 0))
	var budget_avg_usec: int = int(performance_sample.get("budget_avg_usec", 2000000))
	var budget_max_usec: int = int(performance_sample.get("budget_max_usec", 2000000))
	var repeated_snapshot_budget_ok: bool = sample_count <= 0 or (avg_usec <= budget_avg_usec and max_usec <= budget_max_usec)
	var density_ok: bool = bool(density.get("line_within_limit", false)) and int(density.get("visible_line_count", 0)) <= int(density.get("max_visible_line_count", 1))
	var route_overlap_ok: bool = bool(overlap.get("route_line_deferred_to_identity", false)) and bool(overlap.get("mission_control_contains_cue", false)) and not bool(overlap.get("mission_control_contains_route", true))
	var cue_ok: bool = bool(cue.get("active", false)) and bool(cue.get("line_within_limit", false))
	return {
		"schema": "sternenbuergerchen.station_scenario_performance_feel_pass.v1",
		"task_id": "TASK_734",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"source": "command_feedback_density_overlap_and_repeated_snapshot_sample",
		"active": density_ok and route_overlap_ok and cue_ok,
		"performance_gate": "pass" if repeated_snapshot_budget_ok else "warn",
		"ready_for_visible_playtest": repeated_snapshot_budget_ok and density_ok and route_overlap_ok and cue_ok,
		"sample_count": sample_count,
		"total_usec": total_usec,
		"avg_usec": avg_usec,
		"max_usec": max_usec,
		"budget_avg_usec": budget_avg_usec,
		"budget_max_usec": budget_max_usec,
		"repeated_snapshot_budget_ok": repeated_snapshot_budget_ok,
		"density_ok": density_ok,
		"route_overlap_ok": route_overlap_ok,
		"cue_ok": cue_ok,
		"line_within_limit": bool(density.get("line_within_limit", false)),
		"visible_line_count": int(density.get("visible_line_count", 0)),
		"max_visible_line_count": int(density.get("max_visible_line_count", 1)),
		"mission_control_line": String(density.get("mission_control_line", "")),
		"cue_line": String(command_feedback.get("station_scenario_route_cue_line", "")),
		"route_line": String(command_feedback.get("station_route_run_line", "")),
		"station_route_density_policy_id": String(density.get("station_route_density_policy_id", "")),
		"manual_profiler_required": true,
		"manual_profiler_done": false,
	}


func _promote_release_first_exchange_visible_status_source_evidence(evidence: Dictionary, now_msec: int) -> Dictionary:
	if evidence.is_empty():
		return {}
	var promoted: Dictionary = evidence.duplicate(true)
	promoted["active"] = true
	promoted["task_id"] = "TASK_876"
	promoted["source_task_id"] = "TASK_873"
	promoted["source_visibility_task_id"] = "TASK_847"
	promoted["style_id"] = host.RELEASE_FIRST_EXCHANGE_VISIBLE_STATUS_SOURCE_RECONCILIATION_STYLE_ID
	promoted["created_msec"] = now_msec
	promoted["expires_msec"] = now_msec + host.RELEASE_FIRST_EXCHANGE_VISIBLE_STATUS_SOURCE_RECONCILIATION_MSEC
	promoted["duration_msec"] = host.RELEASE_FIRST_EXCHANGE_VISIBLE_STATUS_SOURCE_RECONCILIATION_MSEC
	promoted["event_log_short_text"] = String(promoted.get("event_log_short_text", "CONTACT FIRE: Feuerwechsel lesen")).strip_edges()
	promoted["event_log_map_label"] = String(promoted.get("event_log_map_label", "CONTACT FIRE")).strip_edges()
	promoted["read_only"] = true
	promoted["ui_sets_gameplay_truth"] = false
	promoted["creates_command"] = false
	promoted["creates_fire_event"] = false
	promoted["creates_damage_event"] = false
	promoted["creates_movement"] = false
	promoted["sets_multiplayer_truth"] = false
	host._release_first_exchange_visible_status_source_evidence = promoted.duplicate(true)
	return promoted


func _find_unit_world_position_for_release_fire_visual(unit_id: String) -> Variant:
	var normalized_unit_id: String = unit_id.strip_edges()
	if normalized_unit_id.is_empty():
		return null
	var units: Array = []
	units.append_array(host._get_all_friendly_units(true))
	units.append_array(host._get_all_enemy_units(true))
	for unit in units:
		if unit == null or not (unit is Node2D):
			continue
		if unit.has_method("get_unit_id") and String(unit.call("get_unit_id")).strip_edges() == normalized_unit_id:
			return (unit as Node2D).global_position
	return null


func record_release_fire_exchange_visibility_evidence(source_snapshot: Dictionary) -> Dictionary:
	if String(source_snapshot.get("schema", "")) != "sternenbuergerchen.release_first_exchange_tension_tuning.v1":
		return {}
	if not bool(source_snapshot.get("first_exchange_visible", false)):
		return {}
	var diagnostics: Dictionary = Dictionary(source_snapshot.get("contact_decision_diagnostics", host.get_contact_decision_diagnostics_snapshot())).duplicate(true)
	diagnostics["status"] = "fired"
	diagnostics["reason"] = "fired"
	var fire_event_id: String = String(source_snapshot.get("first_fire_event_id", diagnostics.get("fire_event_id", ""))).strip_edges()
	var fire_event: Dictionary = {
		"event_id": fire_event_id,
		"attacker_unit_id": String(diagnostics.get("attacker_unit_id", "")),
		"target_unit_id": String(diagnostics.get("target_unit_id", diagnostics.get("actual_target_id", ""))),
		"weapon_id": String(diagnostics.get("weapon_id", "")),
		"combat_outcome": String(diagnostics.get("combat_outcome", "fired")),
	}
	var attacker_position_variant: Variant = _find_unit_world_position_for_release_fire_visual(String(fire_event.get("attacker_unit_id", "")))
	var target_position_variant: Variant = _find_unit_world_position_for_release_fire_visual(String(fire_event.get("target_unit_id", "")))
	if typeof(attacker_position_variant) == TYPE_VECTOR2:
		fire_event["attacker_position"] = attacker_position_variant
	if typeof(target_position_variant) == TYPE_VECTOR2:
		fire_event["target_position"] = target_position_variant
	var cover_readout: Dictionary = host.get_cover_effectiveness_readout_snapshot()
	var compact_line: String = host._build_release_fire_exchange_visibility_compact_line(diagnostics, cover_readout, fire_event)
	var detail_snapshot: Dictionary = host._build_mission_combat_hud_detail_tooltip_snapshot_from_data(diagnostics, cover_readout, fire_event, compact_line)
	host._release_fire_exchange_visibility_last_seed_event_id = fire_event_id
	host._release_fire_exchange_visibility_persistence_evidence = host._build_release_fire_exchange_visibility_evidence(
		diagnostics,
		cover_readout,
		fire_event,
		compact_line,
		detail_snapshot,
		host._release_fire_exchange_visibility_clock_msec()
	)
	return host._release_fire_exchange_visibility_persistence_evidence.duplicate(true)


func apply_release_first_exchange_contact_fire_readability_fix(source_snapshot: Dictionary = {}) -> Dictionary:
	var seeded_evidence: Dictionary = {}
	if not source_snapshot.is_empty():
		seeded_evidence = record_release_fire_exchange_visibility_evidence(source_snapshot)
	if not seeded_evidence.is_empty():
		_promote_release_first_exchange_visible_status_source_evidence(seeded_evidence, host._release_fire_exchange_visibility_clock_msec())
	host._refresh_world_overlays()
	host._update_ui()
	host._refresh_tactical_event_log_panel()
	_apply_release_fire_exchange_real_window_primary_hud_runtime_text()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var visibility_persistence: Dictionary = Dictionary(combat_hud_density.get("visibility_persistence", {})).duplicate(true)
	var event_log_display: Dictionary = Dictionary(command_feedback.get("release_firefight_event_log_display", {})).duplicate(true)
	var fallback_entry: Dictionary = Dictionary(event_log_display.get("fallback_entry", {})).duplicate(true)
	var selected_text: String = String(command_feedback.get("selected_fireteam_status_label_text", host._get_label_text(host.FIRETEAM_STATUS_LABEL_PATH))).strip_edges()
	var mission_text: String = String(command_feedback.get("mission_control_status_text", host._get_label_text(host.STRATEGIC_STATUS_LABEL_PATH))).strip_edges()
	var primary_line: String = host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_density)
	var event_log_short_text: String = String(fallback_entry.get("short_text", visibility_persistence.get("event_log_short_text", ""))).strip_edges()
	var event_log_contact_fire: bool = event_log_short_text.contains("CONTACT FIRE") \
		or host._release_fire_exchange_event_log_entries_contain_contact_fire(Array(event_log_display.get("entries", [])))
	var primary_lines_text: String = host._join_release_first_exchange_primary_lines([selected_text, mission_text])
	var no_fire_before_contact_fire: bool = host._release_first_exchange_primary_lines_contain_no_fire_before_contact_fire(primary_lines_text)
	var visibility_active: bool = bool(combat_hud_density.get("visibility_persistence_active", false))
	var selected_contact_fire_first: bool = selected_text.to_upper().begins_with("CONTACT FIRE")
	var mission_contact_fire_first: bool = mission_text.to_upper().begins_with("CONTACT FIRE")
	var issues: Array = []
	if seeded_evidence.is_empty():
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("visibility_evidence_not_seeded", "Keine gueltige First-Exchange-Evidence wurde seeded."))
	if not visibility_active:
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("visibility_persistence_not_active", "Release-Fire-Exchange-Persistence ist nach dem Refresh nicht aktiv."))
	if primary_line.is_empty() or not primary_line.to_upper().begins_with("CONTACT FIRE"):
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("primary_line_not_contact_fire", "CONTACT-FIRE-Primaerzeile fehlt."))
	if not selected_contact_fire_first:
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("selected_fireteam_not_contact_fire_first", "#17 Selected Fireteam beginnt nicht mit CONTACT FIRE."))
	if not mission_contact_fire_first:
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("mission_control_not_contact_fire_first", "#18 Mission Control beginnt nicht mit CONTACT FIRE."))
	if not event_log_contact_fire:
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("event_log_not_contact_fire", "#19 Event Log enthaelt kein CONTACT FIRE."))
	if no_fire_before_contact_fire:
		issues.append(_build_release_first_exchange_contact_fire_readability_issue("debug_no_fire_before_contact_fire", "NO FIRE steht vor CONTACT FIRE in der primaeren Lesung."))
	return {
		"schema": "sternenbuergerchen.release_first_exchange_contact_fire_readability_fix.v1",
		"task_id": "TASK_873",
		"source_task_id": "TASK_872",
		"source_exchange_task_id": "TASK_844",
		"source_visibility_task_id": "TASK_847",
		"source_primary_hud_task_id": "TASK_856",
		"source_runtime_text_task_id": "TASK_862",
		"style_id": host.RELEASE_FIRST_EXCHANGE_CONTACT_FIRE_READABILITY_FIX_STYLE_ID,
		"status": "pass" if issues.is_empty() else "review",
		"active": visibility_active and not primary_line.is_empty(),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
		"visibility_persistence_seeded": not seeded_evidence.is_empty(),
		"visibility_persistence_active": visibility_active,
		"contact_fire_primary_line": primary_line,
		"selected_fireteam_status_text": selected_text,
		"mission_control_status_text": mission_text,
		"event_log_short_text": event_log_short_text,
		"selected_fireteam_contact_fire_first": selected_contact_fire_first,
		"mission_control_contact_fire_first": mission_contact_fire_first,
		"event_log_contact_fire": event_log_contact_fire,
		"primary_lines_text": primary_lines_text,
		"primary_lines_contain_debug_no_fire_before_contact_fire": no_fire_before_contact_fire,
		"seeded_evidence": seeded_evidence,
		"combat_hud_density": combat_hud_density,
		"visibility_persistence": visibility_persistence,
		"event_log_display": event_log_display,
		"source": source_snapshot.duplicate(true),
		"issues": issues,
		"issue_count": issues.size(),
		"recommended_next_task": "TASK_874 - Release First Exchange CONTACT-FIRE Real Window Recapture",
	}


func _build_release_first_exchange_contact_fire_readability_issue(issue_id: String, text: String) -> Dictionary:
	return {
		"id": issue_id,
		"text": text,
	}


func _apply_release_fire_exchange_real_window_primary_hud_runtime_text() -> void:
	var combat_hud_density: Dictionary = host._build_mission_combat_hud_density_snapshot()
	var primary_line: String = host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_density)
	if primary_line.is_empty():
		return
	var fireteam_status_label := host.get_node_or_null(host.FIRETEAM_STATUS_LABEL_PATH) as Label
	if fireteam_status_label != null:
		fireteam_status_label.text = host._build_fireteam_status_text()
		fireteam_status_label.set_meta("release_fire_exchange_real_window_runtime_text_style_id", host.RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_RUNTIME_TEXT_POLISH_STYLE_ID)
		fireteam_status_label.set_meta("release_fire_exchange_real_window_runtime_text_task", "TASK_862")
	var strategic_status_label := host.get_node_or_null(host.STRATEGIC_STATUS_LABEL_PATH) as Label
	if strategic_status_label != null:
		strategic_status_label.text = host._build_strategic_status_text()
		strategic_status_label.set_meta("release_fire_exchange_real_window_runtime_text_style_id", host.RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_RUNTIME_TEXT_POLISH_STYLE_ID)
		strategic_status_label.set_meta("release_fire_exchange_real_window_runtime_text_task", "TASK_862")
		host._apply_mission_control_1280_readability()


func get_release_first_exchange_real_window_hud_source_sync_snapshot() -> Dictionary:
	host._update_ui()
	var feedback_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var sync_snapshot: Dictionary = Dictionary(feedback_snapshot.get("release_first_exchange_real_window_hud_source_sync", {})).duplicate(true)
	if sync_snapshot.is_empty():
		sync_snapshot = host._build_release_first_exchange_real_window_hud_source_sync_snapshot_from_feedback(feedback_snapshot)
	var panel := host.get_node_or_null(host.TACTICAL_EVENT_LOG_PANEL_PATH) as Control
	if panel != null and panel.has_method("get_panel_snapshot"):
		sync_snapshot["event_log_panel"] = Dictionary(panel.call("get_panel_snapshot")).duplicate(true)
	if panel != null and panel.has_method("get_rendered_event_entries"):
		sync_snapshot["event_log_rendered_entries"] = Array(panel.call("get_rendered_event_entries"))
	return sync_snapshot
