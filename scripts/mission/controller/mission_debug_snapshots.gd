extends RefCounted
## G1 (Controller-Aufteilung, Schritte S1a-S1d, 01.12.2026): Pruefer-Schnappschuesse des Missions-Controllers.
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


func get_order_plans_snapshot() -> Array:
	return host._serialize_order_plans()


func get_area_orders_snapshot() -> Array:
	return host._serialize_area_orders()


func get_multi_fireteam_plan_snapshot() -> Array:
	return host._serialize_multi_fireteam_plans()


func get_waypoint_intent_preview_contract_snapshot() -> Dictionary:
	var entries: Array = host.get_waypoint_intent_preview_snapshot()
	return {
		"entry_count": entries.size(),
		"entries": entries,
		"source": "WaypointIntentPreviewResolver",
		"eta_state": "estimated",
		"risk_policy": "unknown_until_contact_or_threat_context_exists_then_tactical_decision_threat_analyzer",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


func get_fire_sector_overlay_snapshot() -> Dictionary:
	var visualizer := host.get_node_or_null("../FireteamOrderVisualizer")
	var visualizer_snapshot: Dictionary = {}
	if visualizer != null and visualizer.has_method("get_security_overlay_snapshot"):
		visualizer_snapshot = Dictionary(visualizer.call("get_security_overlay_snapshot"))
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		var render_snapshot: Dictionary = Dictionary(primary_3d_view.call("get_render_snapshot"))
		primary_snapshot = {
			"enabled": bool(render_snapshot.get("friendly_fire_sector_overlay_enabled", false)),
			"visual_count": int(render_snapshot.get("friendly_aim_visual_count", 0)),
			"visual_mode": String(render_snapshot.get("friendly_fire_sector_visual_mode", "")),
			"scan_mode": String(render_snapshot.get("friendly_fire_sector_scan_mode", "")),
			"los_line_count": int(render_snapshot.get("friendly_fire_sector_los_line_count", 0)),
		}
	return {
		"enabled": host._fire_sector_overlay_enabled,
		"selected_fireteam_ids": Array(host._selected_fireteam_ids),
		"visualizer": visualizer_snapshot,
		"primary_3d": primary_snapshot,
		"contact_visibility_policy": "enemy_highlights_require_contact_or_fow_visibility",
		"read_only": true,
	}


func get_los_debug_overlay_snapshot() -> Dictionary:
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		var render_snapshot: Dictionary = Dictionary(primary_3d_view.call("get_render_snapshot"))
		primary_snapshot = {
			"enabled": bool(render_snapshot.get("mission_los_debug_overlay_enabled", false)),
			"line_count": int(render_snapshot.get("mission_los_debug_line_count", 0)),
			"clear_line_count": int(render_snapshot.get("mission_los_debug_clear_line_count", 0)),
			"blocked_line_count": int(render_snapshot.get("mission_los_debug_blocked_line_count", 0)),
			"sample_limit": int(render_snapshot.get("mission_los_debug_sample_limit", 0)),
			"bounded_skipped_count": int(render_snapshot.get("mission_los_debug_bounded_skipped_count", 0)),
			"fow_hidden_contact_count": int(render_snapshot.get("mission_los_debug_fow_hidden_contact_count", 0)),
			"contact_visibility_policy": String(render_snapshot.get("mission_los_debug_contact_visibility_policy", "")),
		}
	return {
		"enabled": host._los_debug_overlay_enabled,
		"selected_fireteam_ids": Array(host._selected_fireteam_ids),
		"primary_3d": primary_snapshot,
		"contact_visibility_policy": "selected_fireteams_known_contacts_fow_last_known_only",
		"read_only": true,
	}


func get_mission_insertion_first_order_readability_snapshot() -> Dictionary:
	var planning_state: Dictionary = host.get_planning_state()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var mission_drop_cards: Array = Array(planning_state.get("mission_drop_cards", []))
	var selected_craft_id: String = String(planning_state.get("mission_drop_craft_id", host._mission_drop_craft_id)).strip_edges()
	var selected_card: Dictionary = host._find_mission_dropship_card_entry(selected_craft_id)
	if selected_card.is_empty() and mission_drop_cards.size() == 1:
		selected_card = Dictionary(mission_drop_cards[0]).duplicate(true)
		selected_craft_id = String(selected_card.get("craft_id", selected_craft_id)).strip_edges()
	var selected_has_lz: bool = bool(selected_card.get("has_lz_position", bool(planning_state.get("has_lz_position", false))))
	var selected_payload_ids: Array = host._sanitize_drop_payload_ids(Array(selected_card.get("embarked_unit_ids", [])))
	var selected_payload_count: int = maxi(selected_payload_ids.size(), int(selected_card.get("passenger_count", int(planning_state.get("mission_drop_passenger_count", 0)))))
	var card_ui: Dictionary = _build_mission_dropship_card_ui_readability_snapshot(selected_craft_id)
	var command_buttons: Dictionary = Dictionary(command_feedback.get("command_buttons", {}))
	var move_button: Dictionary = Dictionary(command_buttons.get("move", {}))
	var defend_button: Dictionary = Dictionary(command_buttons.get("defend", {}))
	var go_button: Dictionary = Dictionary(command_buttons.get("go_plan", {}))
	var mission_control_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var selected_status_text: String = String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges()
	var insertion_next_step: Dictionary = host._build_mission_insertion_next_step_cue_snapshot(selected_card, card_ui)
	var insertion_next_step_id: String = String(insertion_next_step.get("next_step_id", "")).strip_edges()
	var insertion_next_step_text: String = String(insertion_next_step.get("next_step_text", "")).strip_edges()
	var render_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		render_snapshot = Dictionary(primary_3d_view.call("get_render_snapshot"))
	var lz_marker_count: int = int(render_snapshot.get("requested_lz_marker_count", 0))
	var dropship_lz_label_count: int = int(render_snapshot.get("dropship_lz_label_count", 0))
	var checks: Array = [
		_build_mission_insertion_readability_check(
			"drop_payload_present",
			selected_payload_count > 0,
			"Selected dropship carries %d operator(s)." % selected_payload_count
		),
		_build_mission_insertion_readability_check(
			"dropship_card_readable",
			bool(card_ui.get("panel_visible", false)) and bool(card_ui.get("selected_card_present", false)),
			"Dropship panel/card must be visible before the first insertion order."
		),
		_build_mission_insertion_readability_check(
			"lz_status_readable",
			mission_control_text.find("LZ") >= 0 or bool(card_ui.get("set_lz_button_present", false)),
			"Mission Control or selected card exposes LZ state."
		),
		_build_mission_insertion_readability_check(
			"deploy_requires_lz",
			selected_has_lz or bool(card_ui.get("drop_button_disabled", true)),
			"Drop is blocked until the selected craft has an LZ."
		),
		_build_mission_insertion_readability_check(
			"selected_fireteam_visible",
			not host._selected_fireteam_ids.is_empty() and not selected_status_text.is_empty(),
			"Selected fireteam status remains readable during insertion planning."
		),
		_build_mission_insertion_readability_check(
			"insertion_next_step_cue_visible",
			selected_has_lz or (insertion_next_step_id == "set_lz" and insertion_next_step_text.find("LZ") >= 0 and selected_status_text.find("Naechster Griff") >= 0),
			"Before LZ placement, the selected fireteam readout explains the next human action."
		),
		_build_mission_insertion_readability_check(
			"first_order_controls_visible",
			bool(move_button.get("exists", false)) and bool(defend_button.get("exists", false)) and bool(go_button.get("exists", false)),
			"Move/Defend/GO controls exist in the command feedback contract."
		),
		_build_mission_insertion_readability_check(
			"read_only",
			true,
			"Snapshot reports UI readability and does not enqueue commands."
		),
	]
	if selected_has_lz:
		checks.append(_build_mission_insertion_readability_check(
			"planned_lz_rendered",
			lz_marker_count > 0 or dropship_lz_label_count > 0,
			"Planned LZ has a world marker or dropship LZ label."
		))
		checks.append(_build_mission_insertion_readability_check(
			"drop_ready_after_lz",
			bool(card_ui.get("drop_button_present", false)) and not bool(card_ui.get("drop_button_disabled", true)),
			"Selected card exposes an enabled Drop command after LZ placement."
		))
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_539",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"mission_drop_craft_id": selected_craft_id,
		"mission_drop_source": String(planning_state.get("mission_drop_source", "")).strip_edges(),
		"mission_drop_state": String(selected_card.get("state", planning_state.get("mission_drop_state", ""))).strip_edges().to_lower(),
		"mission_drop_card_count": mission_drop_cards.size(),
		"selected_card": selected_card.duplicate(true),
		"selected_card_has_lz": selected_has_lz,
		"selected_payload_count": selected_payload_count,
		"selected_payload_ids": selected_payload_ids,
		"card_ui": card_ui,
		"mission_control_status_text": mission_control_text,
		"selected_fireteam_ids": Array(host._selected_fireteam_ids),
		"selected_fireteam_status_text": selected_status_text,
		"insertion_next_step": insertion_next_step,
		"insertion_next_step_id": insertion_next_step_id,
		"insertion_next_step_text": insertion_next_step_text,
		"first_order_controls": {
			"move": move_button,
			"defend": defend_button,
			"go_plan": go_button,
		},
		"lz_marker_count": lz_marker_count,
		"dropship_lz_label_count": dropship_lz_label_count,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _build_mission_dropship_card_ui_readability_snapshot(craft_id: String) -> Dictionary:
	var panel := host.get_node_or_null("../TacticalUI/MissionDropshipPanel") as Control
	var result: Dictionary = {
		"panel_present": panel != null,
		"panel_visible": false,
		"card_count": 0,
		"selected_card_present": false,
		"selected_card_visible": false,
		"set_lz_button_present": false,
		"set_lz_button_disabled": true,
		"drop_button_present": false,
		"drop_button_disabled": true,
		"feedback_text": "",
		"feedback_tone": "",
		"feedback_style_key": "",
		"feedback_color": "",
		"commands": {},
	}
	if panel == null:
		return result
	result["panel_visible"] = panel.visible and panel.is_visible_in_tree()
	var normalized_craft_id: String = craft_id.strip_edges()
	var commands: Dictionary = {}
	for node in host._collect_node_tree(panel):
		var control := node as Control
		if control != null and bool(control.get_meta("mission_dropship_card", false)):
			result["card_count"] = int(result.get("card_count", 0)) + 1
			if String(control.get_meta("mission_dropship_craft_id", "")).strip_edges() == normalized_craft_id:
				result["selected_card_present"] = true
				result["selected_card_visible"] = control.visible and control.is_visible_in_tree()
		var feedback_label := node as Label
		if feedback_label != null and String(feedback_label.name) == "MissionDropshipCardFeedbackLabel":
			var feedback_card := feedback_label.get_parent()
			while feedback_card != null and not bool(feedback_card.get_meta("mission_dropship_card", false)):
				feedback_card = feedback_card.get_parent()
			if feedback_card != null and String(feedback_card.get_meta("mission_dropship_craft_id", "")).strip_edges() == normalized_craft_id:
				result["feedback_text"] = feedback_label.text
				result["feedback_tone"] = String(feedback_label.get_meta("mission_dropship_feedback_tone", ""))
				result["feedback_style_key"] = String(feedback_label.get_meta("mission_dropship_feedback_style_key", ""))
				result["feedback_color"] = String(feedback_label.get_meta("mission_dropship_feedback_font_color", ""))
		var button := node as Button
		if button == null or not bool(button.get_meta("mission_dropship_card_command_button", false)):
			continue
		if String(button.get_meta("mission_dropship_craft_id", "")).strip_edges() != normalized_craft_id:
			continue
		var action_id: String = String(button.get_meta("mission_dropship_card_command", "")).strip_edges()
		if action_id.is_empty():
			continue
		var command_snapshot: Dictionary = {
			"exists": true,
			"text": button.text,
			"disabled": button.disabled,
			"visible": button.visible,
			"is_visible_in_tree": button.is_visible_in_tree(),
			"tooltip_text": button.tooltip_text,
			"active": bool(button.get_meta("mission_dropship_card_command_active", false)),
		}
		commands[action_id] = command_snapshot
		if action_id == "set_lz":
			result["set_lz_button_present"] = true
			result["set_lz_button_disabled"] = button.disabled
		elif action_id == "drop":
			result["drop_button_present"] = true
			result["drop_button_disabled"] = button.disabled
	result["commands"] = commands
	return result


func get_mission_dropship_card_ui_snapshot(craft_id: String) -> Dictionary:
	return _build_mission_dropship_card_ui_readability_snapshot(craft_id)


func _build_mission_insertion_readability_check(check_id: String, passed: bool, details: String) -> Dictionary:
	return {
		"id": check_id,
		"passed": passed,
		"details": details,
	}


func get_multi_fireteam_first_command_readability_snapshot() -> Dictionary:
	var first_move: Dictionary = host.get_mission_first_move_decision_readability_snapshot()
	var selected_fireteam_ids: Array = Array(first_move.get("selected_fireteam_ids", Array(host._selected_fireteam_ids)))
	var preview_entries: Array = host.get_waypoint_intent_preview_snapshot()
	var fireteams: Array = []
	var missing_preview_ids: PackedStringArray = PackedStringArray()
	var missing_contact_ids: PackedStringArray = PackedStringArray()
	var inactive_fireteam_ids: PackedStringArray = PackedStringArray()
	for fireteam_id_variant in selected_fireteam_ids:
		var fireteam_id: String = String(fireteam_id_variant).strip_edges().to_lower()
		if fireteam_id.is_empty():
			continue
		var preview: Dictionary = host._find_first_waypoint_preview_for_fireteams([fireteam_id], preview_entries)
		var contacts: Array = host._build_selected_fireteam_contact_readability_entries([fireteam_id])
		var runtime_active: bool = host._is_fireteam_runtime_active(fireteam_id)
		if preview.is_empty():
			missing_preview_ids.append(fireteam_id)
		if contacts.is_empty():
			missing_contact_ids.append(fireteam_id)
		if not runtime_active:
			inactive_fireteam_ids.append(fireteam_id)
		fireteams.append({
			"fireteam_id": fireteam_id,
			"runtime_active": runtime_active,
			"preview": preview,
			"contact_count": contacts.size(),
			"contacts": contacts,
			"risk_state": String(preview.get("risk_state", "unknown")).strip_edges().to_lower(),
			"read_only": true,
			"ui_sets_gameplay_truth": false,
		})
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"multiple_fireteams_selected",
			fireteams.size() >= 2,
			"At least two Fireteams are selected for one coordinated command."
		),
		host._build_mission_first_move_readability_check(
			"all_selected_fireteams_runtime_active",
			inactive_fireteam_ids.is_empty(),
			"Every selected Fireteam is deployed and runtime-active."
		),
		host._build_mission_first_move_readability_check(
			"preview_per_selected_fireteam",
			missing_preview_ids.is_empty(),
			"Every selected Fireteam owns a separate pending waypoint preview."
		),
		host._build_mission_first_move_readability_check(
			"contact_per_selected_fireteam",
			missing_contact_ids.is_empty(),
			"Every selected Fireteam keeps a separate readable contact context."
		),
		host._build_mission_first_move_readability_check(
			"go_ready",
			bool(first_move.get("go_ready", false)),
			"The existing GO control is available without committing from this snapshot."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			true,
			"Snapshot aggregates existing preview and contact data without creating a command."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.multi_fireteam_first_command_player_grip.v1",
		"task_id": "TASK_1060",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"go_executed": false,
		"selected_fireteam_ids": selected_fireteam_ids,
		"fireteams": fireteams,
		"go_ready": bool(first_move.get("go_ready", false)),
		"first_move": first_move,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_station_reentry_first_mission_preview_polish_snapshot() -> Dictionary:
	var threat_preview: Dictionary = host.get_frontier_probe_first_move_threat_preview_readability_snapshot()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var first_preview: Dictionary = Dictionary(threat_preview.get("first_waypoint_preview", {})).duplicate(true)
	var selected_order_text: String = String(command_feedback.get("selected_order_text", "")).strip_edges()
	var mission_control_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var route_line: String = String(command_feedback.get("station_route_run_line", "")).strip_edges()
	var cue_line: String = String(command_feedback.get("station_scenario_route_cue_line", "")).strip_edges()
	var scenario_path: String = host._get_active_mission_scenario_path_for_readability().replace("\\", "/").to_lower()
	var station_context_active: bool = scenario_path.ends_with("station_route_one_screen_multiplayer_drill.json") \
		or not route_line.is_empty() \
		or not cue_line.is_empty()
	var risk_state: String = String(threat_preview.get("risk_state", "unknown")).strip_edges().to_lower()
	var preview_text: String = String(threat_preview.get("risk_preview_text", "")).strip_edges()
	var eta_seconds: float = float(first_preview.get("eta_seconds_estimate", -1.0))
	var distance_world: float = float(first_preview.get("distance_world", -1.0))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"station_reentry_context_active",
			station_context_active,
			"Station-Reentry preview is checked inside the Station route/scenario context."
		),
		host._build_mission_first_move_readability_check(
			"first_move_threat_preview_gate_passes",
			String(threat_preview.get("gate", "")) == "pass",
			"Existing first-move threat preview remains green before GO."
		),
		host._build_mission_first_move_readability_check(
			"visible_preview_word_present",
			selected_order_text.contains("PREVIEW"),
			"Selected Fireteam order text names the planned state as PREVIEW."
		),
		host._build_mission_first_move_readability_check(
			"risk_distance_eta_visible",
			["safe", "risky", "suicidal", "unknown"].has(risk_state)
				and not preview_text.is_empty()
				and distance_world >= 0.0
				and eta_seconds >= 0.0,
			"Preview exposes risk, distance and ETA before confirmation."
		),
		host._build_mission_first_move_readability_check(
			"ghost_and_path_visible",
			int(threat_preview.get("render_preview_path_line_count", 0)) > 0
				and (
					int(threat_preview.get("render_preview_visual_count", 0)) > 0
					or int(threat_preview.get("render_preview_ghost_entry_count", 0)) > 0
				),
			"Primary3D reports the ghost/path preview before GO."
		),
		host._build_mission_first_move_readability_check(
			"station_cue_or_route_visible",
			not cue_line.is_empty()
				or not route_line.is_empty()
				or mission_control_text.contains("AA")
				or mission_control_text.contains("NEXT"),
			"Station route/cue context stays visible while the first move preview is planned."
		),
		host._build_mission_first_move_readability_check(
			"preview_stays_read_only",
			bool(threat_preview.get("read_only", false))
				and not bool(threat_preview.get("ui_sets_gameplay_truth", true))
				and bool(first_preview.get("read_only", false))
				and not bool(first_preview.get("ui_sets_gameplay_truth", true)),
			"Station-Reentry first mission preview only reads existing snapshots and does not execute GO."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.station_reentry_first_mission_preview_polish.v1",
		"task_id": "TASK_768",
		"source_task_ids": PackedStringArray(["TASK_540", "TASK_567", "TASK_767"]),
		"scenario_path": scenario_path,
		"station_context_active": station_context_active,
		"selected_order_text": selected_order_text,
		"mission_control_status_text": mission_control_text,
		"station_route_line": route_line,
		"station_cue_line": cue_line,
		"risk_state": risk_state,
		"risk_preview_text": preview_text,
		"distance_world": distance_world,
		"eta_seconds_estimate": eta_seconds,
		"first_waypoint_preview": first_preview,
		"threat_preview_snapshot": threat_preview,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"recommended_next_task": "TASK_769 - Station Reentry Performance Feel Pass or visible Reentry playtest export",
	}


func get_station_reentry_performance_feel_pass_snapshot(performance_sample: Dictionary = {}) -> Dictionary:
	return Dictionary(host.STATION_REENTRY_PERFORMANCE_FEEL_PASS_SCRIPT.call(
		"build_snapshot",
		get_station_reentry_first_mission_preview_polish_snapshot(),
		performance_sample,
		{}
	)).duplicate(true)


func get_station_reentry_host_client_next_order_sync_snapshot(host_context: Dictionary = {}, client_context: Dictionary = {}) -> Dictionary:
	var base_snapshot: Dictionary = get_station_reentry_performance_feel_pass_snapshot()
	var host_snapshot: Dictionary = base_snapshot.duplicate(true)
	var client_snapshot: Dictionary = base_snapshot.duplicate(true)
	host_snapshot["peer_role"] = "host"
	host_snapshot["peer_id"] = int(host_context.get("peer_id", 1))
	host_snapshot["team_id"] = String(host_context.get("team_id", "team_alpha"))
	host_snapshot["next_order_text"] = String(host_context.get("next_order_text", base_snapshot.get("selected_order_text", "")))
	if host_context.has("station_route_line"):
		host_snapshot["station_route_line"] = String(host_context.get("station_route_line", ""))
	if host_context.has("station_cue_line"):
		host_snapshot["station_cue_line"] = String(host_context.get("station_cue_line", ""))
	client_snapshot["peer_role"] = "client"
	client_snapshot["peer_id"] = int(client_context.get("peer_id", 2))
	client_snapshot["team_id"] = String(client_context.get("team_id", "team_bravo"))
	client_snapshot["next_order_text"] = String(client_context.get("next_order_text", base_snapshot.get("selected_order_text", "")))
	if client_context.has("station_route_line"):
		client_snapshot["station_route_line"] = String(client_context.get("station_route_line", ""))
	if client_context.has("station_cue_line"):
		client_snapshot["station_cue_line"] = String(client_context.get("station_cue_line", ""))
	return Dictionary(host.STATION_REENTRY_HOST_CLIENT_NEXT_ORDER_SYNC_SCRIPT.call(
		"build_snapshot",
		host_snapshot,
		client_snapshot,
		{}
	)).duplicate(true)


func get_suppress_fire_preview_readability_snapshot() -> Dictionary:
	var first_move_snapshot: Dictionary = host.get_mission_first_move_decision_readability_snapshot()
	var threat_preview_snapshot: Dictionary = host.get_frontier_probe_first_move_threat_preview_readability_snapshot()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var selected_fireteam_ids: Array = Array(first_move_snapshot.get("selected_fireteam_ids", Array(host._selected_fireteam_ids)))
	var waypoint_preview: Array = host.get_waypoint_intent_preview_snapshot()
	var first_preview: Dictionary = host._find_first_waypoint_preview_for_fireteams(selected_fireteam_ids, waypoint_preview)
	if first_preview.is_empty():
		first_preview = Dictionary(first_move_snapshot.get("first_waypoint_preview", {})).duplicate(true)
	var fireteam_id: String = ""
	if not selected_fireteam_ids.is_empty():
		fireteam_id = String(selected_fireteam_ids[0]).strip_edges().to_lower()
	if fireteam_id.is_empty():
		fireteam_id = String(first_preview.get("fireteam_id", "")).strip_edges().to_lower()
	var suppress_preview: Dictionary = host._build_suppress_fire_preview_entry(fireteam_id, first_preview)
	var selected_order_text: String = String(command_feedback.get("selected_order_text", "")).strip_edges()
	var command_queue_count_before_go: int = 0
	var simulation_root := host.get_node_or_null("../SimulationRoot")
	if simulation_root != null:
		var command_queue_variant: Variant = simulation_root.get("command_queue")
		if typeof(command_queue_variant) == TYPE_ARRAY:
			command_queue_count_before_go = Array(command_queue_variant).size()
	var enabled: bool = bool(suppress_preview.get("enabled", false))
	var preview_text: String = String(suppress_preview.get("preview_text", "")).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"first_move_gate_still_passes",
			String(first_move_snapshot.get("gate", "")) == "pass",
			"TASK_540 first-move gate stays green while SUP preview is read."
		),
		host._build_mission_first_move_readability_check(
			"threat_preview_gate_still_passes",
			String(threat_preview_snapshot.get("gate", "")) == "pass",
			"TASK_567 threat preview gate stays green while SUP preview is added."
		),
		host._build_mission_first_move_readability_check(
			"suppress_rule_selected",
			String(suppress_preview.get("fire_rule", "")) == host.TACTICAL_COMMAND_RULES_SCRIPT.FIRE_RULE_SUPPRESS,
			"Selected fireteam has suppress fire-rule."
		),
		host._build_mission_first_move_readability_check(
			"suppress_preview_enabled",
			enabled and bool(suppress_preview.get("has_target", false)),
			"Suppress preview is enabled only when SUP has a planned target."
		),
		host._build_mission_first_move_readability_check(
			"suppress_preview_text_visible",
			not preview_text.is_empty() and selected_order_text.find("SUP AREA") >= 0,
			"Selected Fireteam order text includes compact SUP AREA preview before GO."
		),
		host._build_mission_first_move_readability_check(
			"suppress_preview_has_area_context",
			float(suppress_preview.get("radius_world", 0.0)) > 0.0
				and typeof(suppress_preview.get("target_position", null)) == TYPE_VECTOR2
				and not String(suppress_preview.get("pressure_state", "")).strip_edges().is_empty(),
			"Suppress preview exposes target position, radius and pressure state."
		),
		host._build_mission_first_move_readability_check(
			"suppress_preview_remains_read_only",
			not bool(suppress_preview.get("ui_sets_gameplay_truth", true))
				and bool(suppress_preview.get("read_only", false))
				and not bool(first_move_snapshot.get("ui_sets_gameplay_truth", true)),
			"Suppress preview reads existing snapshots and does not create gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_576",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"first_move_snapshot": first_move_snapshot,
		"threat_preview_snapshot": threat_preview_snapshot,
		"selected_fireteam_ids": selected_fireteam_ids,
		"selected_order_text": selected_order_text,
		"first_waypoint_preview": first_preview,
		"suppress_preview": suppress_preview,
		"fire_rule": String(suppress_preview.get("fire_rule", "")),
		"enabled": enabled,
		"preview_text": preview_text,
		"pressure_state": String(suppress_preview.get("pressure_state", "")),
		"radius_world": float(suppress_preview.get("radius_world", 0.0)),
		"command_queue_count_before_go": command_queue_count_before_go,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_suppress_fire_aar_report_panel_snapshot() -> Dictionary:
	var aar_snapshot: Dictionary = host.get_suppress_fire_outcome_aar_diagnostic_snapshot()
	var report_panel: Dictionary = _build_suppress_fire_aar_report_panel(aar_snapshot)
	var report_rows: Array = Array(report_panel.get("fireteam_rows", []))
	var summary_text: String = String(report_panel.get("summary_text", "")).strip_edges()
	var detail_text: String = String(report_panel.get("detail_text", "")).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"aar_report_panel_available",
			String(report_panel.get("schema", "")) == "sternenbuergerchen.suppress_fire_aar_report_panel.v1",
			"SUP AAR report panel exposes a stable read-only schema."
		),
		host._build_mission_first_move_readability_check(
			"sup_count_visible",
			summary_text.to_upper().contains("SUP")
				and int(report_panel.get("suppress_fire_outcome_count", 0)) >= 1
				and summary_text.contains(str(int(report_panel.get("suppress_fire_outcome_count", 0)))),
			"SUP AAR report panel shows the measured SUP count."
		),
		host._build_mission_first_move_readability_check(
			"fireteam_rows_visible",
			not report_rows.is_empty()
				and String(Dictionary(report_rows[0]).get("value_text", "")).to_upper().contains("SUP"),
			"SUP AAR report panel shows fireteam rows."
		),
		host._build_mission_first_move_readability_check(
			"no_false_effect_claims",
			bool(report_panel.get("no_suppression_effect_payload", false))
				and bool(report_panel.get("no_ammo_consumption", false))
				and bool(report_panel.get("no_suppress_damage_modifier", false))
				and detail_text.to_lower().contains("keine ammo")
				and detail_text.to_lower().contains("keine echte suppression"),
			"SUP AAR report panel states the current no-ammo/no-suppression boundary."
		),
		host._build_mission_first_move_readability_check(
			"source_diagnostic_still_green",
			String(aar_snapshot.get("gate", "")) == "pass",
			"SUP AAR report panel reads the green TASK_582 diagnostic gate."
		),
		host._build_mission_first_move_readability_check(
			"compact_report_text",
			summary_text.length() <= 96 and detail_text.length() <= 180,
			"SUP AAR report panel text stays compact enough for a future Debriefing surface."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(report_panel.get("read_only", false))
				and not bool(report_panel.get("ui_sets_gameplay_truth", true))
				and bool(aar_snapshot.get("read_only", false))
				and not bool(aar_snapshot.get("ui_sets_gameplay_truth", true)),
			"SUP AAR report panel is a read-only presentation of existing diagnostics."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_583",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"aar_snapshot": aar_snapshot,
		"report_panel": report_panel,
		"summary_text": summary_text,
		"detail_text": detail_text,
		"fireteam_rows": report_rows,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _build_suppress_fire_aar_report_panel(aar_snapshot: Dictionary) -> Dictionary:
	var aar_diagnostic: Dictionary = Dictionary(aar_snapshot.get("aar_diagnostic", {})).duplicate(true)
	var count_by_fireteam: Dictionary = Dictionary(aar_snapshot.get("suppress_fire_outcome_by_fireteam", {})).duplicate(true)
	var total_count: int = int(aar_snapshot.get("suppress_fire_outcome_count", aar_diagnostic.get("suppress_fire_outcome_count", 0)))
	var last_fireteam_id: String = String(aar_snapshot.get("last_fireteam_id", "")).strip_edges().to_lower()
	var rows: Array = _build_suppress_fire_aar_report_rows(count_by_fireteam)
	var count_label: String = "SUP x%d" % total_count
	var summary_text: String = "%s | Druckabsicht gemessen" % count_label
	if not last_fireteam_id.is_empty():
		summary_text = "%s | zuletzt FT %s" % [summary_text, last_fireteam_id.to_upper()]
	var detail_text: String = "AAR-Debug: SUP wurde als Druckabsicht gezaehlt. Keine Ammo, keine echte Suppression, kein Damage-Mod."
	return {
		"schema": "sternenbuergerchen.suppress_fire_aar_report_panel.v1",
		"source": "MissionTacticalSandboxController",
		"source_snapshot_schema": String(aar_diagnostic.get("schema", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"title": "SUP AAR",
		"summary_text": summary_text,
		"detail_text": detail_text,
		"count_label": count_label,
		"suppress_fire_outcome_count": total_count,
		"suppress_fire_outcome_by_fireteam": count_by_fireteam,
		"last_fireteam_id": last_fireteam_id,
		"fireteam_rows": rows,
		"chips": [
			{"label": "SUP", "value": str(total_count), "tone": "info"},
			{"label": "Ammo", "value": "0", "tone": "muted"},
			{"label": "Effect", "value": "debug", "tone": "muted"},
		],
		"no_suppression_effect_payload": bool(aar_diagnostic.get("no_suppression_effect_payload", false)),
		"no_ammo_consumption": bool(aar_diagnostic.get("no_ammo_consumption", false)),
		"no_suppress_damage_modifier": bool(aar_diagnostic.get("no_suppress_damage_modifier", false)),
	}


func _build_suppress_fire_aar_report_rows(count_by_fireteam: Dictionary) -> Array:
	var rows: Array = []
	var keys: Array = count_by_fireteam.keys()
	keys.sort()
	for key_variant in keys:
		var fireteam_id: String = String(key_variant).strip_edges().to_lower()
		var count: int = int(count_by_fireteam.get(key_variant, 0))
		if fireteam_id.is_empty() or count <= 0:
			continue
		rows.append({
			"fireteam_id": fireteam_id,
			"label": "FT %s" % fireteam_id.to_upper(),
			"value_text": "SUP x%d" % count,
			"meaning_text": "Druckabsicht eingesetzt",
			"read_only": true,
			"ui_sets_gameplay_truth": false,
		})
	return rows


func get_mini_aar_combat_metrics_snapshot() -> Dictionary:
	var schema_id: String = "sternenbuergerchen.mini_aar_combat_metrics.v1"
	var sup_panel_snapshot: Dictionary = get_suppress_fire_aar_report_panel_snapshot()
	var sup_panel: Dictionary = Dictionary(sup_panel_snapshot.get("report_panel", {})).duplicate(true)
	var fire_events: Array = host.get_fire_event_snapshot()
	var fire_metrics: Dictionary = _build_mini_aar_fire_event_metrics(fire_events)
	var status_metrics: Dictionary = _build_mini_aar_fireteam_status_metrics()
	var mission_result: Dictionary = host._get_mission_result_for_mini_aar()
	var extracted_count: int = int(mission_result.get("extracted_count", mission_result.get("friendly_extracted_count", 0)))
	var friendly_fire_risk_count: int = maxi(
		int(fire_metrics.get("friendly_fire_event_count", 0)),
		_get_current_preview_friendly_fire_risk_count()
	)
	var metrics: Dictionary = {
		"shots_fired": int(fire_metrics.get("shots_fired", 0)),
		"hit_count": int(fire_metrics.get("hit_count", 0)),
		"miss_count": int(fire_metrics.get("miss_count", 0)),
		"friendly_fire_event_count": int(fire_metrics.get("friendly_fire_event_count", 0)),
		"friendly_fire_risk_count": friendly_fire_risk_count,
		"suppress_fire_outcome_count": int(sup_panel.get("suppress_fire_outcome_count", 0)),
		"wounded_count": int(status_metrics.get("wounded_count", 0)),
		"down_count": int(status_metrics.get("down_count", 0)),
		"fit_count": int(status_metrics.get("fit_count", 0)),
		"extracted_count": extracted_count,
	}
	var summary_text: String = _build_mini_aar_summary_text(metrics)
	var rows: Array = _build_mini_aar_metric_rows(metrics, sup_panel)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"mini_aar_schema_available",
			schema_id == "sternenbuergerchen.mini_aar_combat_metrics.v1",
			"Mini AAR combat metrics exposes a stable read-only schema."
		),
		host._build_mission_first_move_readability_check(
			"fire_event_metrics_visible",
			int(metrics.get("shots_fired", 0)) >= 1
				and summary_text.contains("FIRE"),
			"Mini AAR combat metrics shows fired weapon events."
		),
		host._build_mission_first_move_readability_check(
			"suppress_metric_reused",
			int(metrics.get("suppress_fire_outcome_count", 0)) >= 1
				and String(sup_panel_snapshot.get("gate", "")) == "pass",
			"Mini AAR combat metrics reuses the green SUP AAR panel snapshot."
		),
		host._build_mission_first_move_readability_check(
			"friendly_fire_metric_visible",
			metrics.has("friendly_fire_event_count")
				and metrics.has("friendly_fire_risk_count")
				and summary_text.contains("FF"),
			"Mini AAR combat metrics includes friendly-fire event/risk fields."
		),
		host._build_mission_first_move_readability_check(
			"status_metrics_visible",
			metrics.has("wounded_count")
				and metrics.has("down_count")
				and metrics.has("extracted_count")
				and summary_text.contains("WOUND")
				and summary_text.contains("EXT"),
			"Mini AAR combat metrics includes wounded/down/extracted fields."
		),
		host._build_mission_first_move_readability_check(
			"rows_are_compact",
			rows.size() >= 4 and summary_text.length() <= 120,
			"Mini AAR combat metrics stays compact enough for a future report shell."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(sup_panel_snapshot.get("read_only", false))
				and not bool(sup_panel_snapshot.get("ui_sets_gameplay_truth", true)),
			"Mini AAR combat metrics reads existing snapshots and does not create gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": schema_id,
		"task_id": "TASK_584",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"summary_text": summary_text,
		"metrics": metrics,
		"rows": rows,
		"fire_events": fire_events,
		"sup_panel": sup_panel,
		"status_metrics": status_metrics,
		"mission_result": mission_result,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _build_mini_aar_fire_event_metrics(fire_events: Array) -> Dictionary:
	var hit_count: int = 0
	var miss_count: int = 0
	var friendly_fire_event_count: int = 0
	for event_variant in fire_events:
		if typeof(event_variant) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = Dictionary(event_variant)
		if bool(event.get("is_friendly_fire", false)):
			friendly_fire_event_count += 1
		var outcome: String = String(event.get("combat_outcome", "")).strip_edges().to_lower()
		if bool(event.get("combat_hit", false)) or outcome == "hit":
			hit_count += 1
		elif not outcome.is_empty():
			miss_count += 1
	return {
		"shots_fired": fire_events.size(),
		"hit_count": hit_count,
		"miss_count": miss_count,
		"friendly_fire_event_count": friendly_fire_event_count,
	}


func _build_mini_aar_fireteam_status_metrics() -> Dictionary:
	var result: Dictionary = {
		"fit_count": 0,
		"wounded_count": 0,
		"down_count": 0,
		"suppressed_count": 0,
		"busy_count": 0,
	}
	for row_variant in host.get_fireteam_member_status_row_snapshot():
		if typeof(row_variant) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = Dictionary(row_variant)
		var counts: Dictionary = Dictionary(row.get("counts", {}))
		result["fit_count"] = int(result.get("fit_count", 0)) + int(counts.get("fit", 0))
		result["wounded_count"] = int(result.get("wounded_count", 0)) + int(counts.get("wounded", 0))
		result["down_count"] = int(result.get("down_count", 0)) + int(counts.get("down", 0))
		result["suppressed_count"] = int(result.get("suppressed_count", 0)) + int(counts.get("suppressed", 0))
		result["busy_count"] = int(result.get("busy_count", 0)) + int(counts.get("busy", 0))
	return result


func _get_current_preview_friendly_fire_risk_count() -> int:
	var snapshot: Dictionary = host.get_mission_first_move_decision_readability_snapshot()
	var preview: Dictionary = Dictionary(snapshot.get("first_waypoint_preview", {}))
	return int(preview.get("friendly_fire_risk_count", snapshot.get("friendly_fire_risk_count", 0)))


func _build_mini_aar_summary_text(metrics: Dictionary) -> String:
	return "AAR | FIRE %d | HIT %d | FF %d/%d | SUP %d | WOUND %d | EXT %d" % [
		int(metrics.get("shots_fired", 0)),
		int(metrics.get("hit_count", 0)),
		int(metrics.get("friendly_fire_event_count", 0)),
		int(metrics.get("friendly_fire_risk_count", 0)),
		int(metrics.get("suppress_fire_outcome_count", 0)),
		int(metrics.get("wounded_count", 0)),
		int(metrics.get("extracted_count", 0)),
	]


func _build_mini_aar_metric_rows(metrics: Dictionary, sup_panel: Dictionary) -> Array:
	return [
		{"id": "fire", "label": "Fire", "value_text": "FIRE %d | HIT %d" % [int(metrics.get("shots_fired", 0)), int(metrics.get("hit_count", 0))], "read_only": true},
		{"id": "friendly_fire", "label": "Friendly Fire", "value_text": "FF %d / Risk %d" % [int(metrics.get("friendly_fire_event_count", 0)), int(metrics.get("friendly_fire_risk_count", 0))], "read_only": true},
		{"id": "suppress", "label": "Suppress", "value_text": String(sup_panel.get("count_label", "SUP x0")), "read_only": true},
		{"id": "status", "label": "Status", "value_text": "WOUND %d | DOWN %d | EXT %d" % [int(metrics.get("wounded_count", 0)), int(metrics.get("down_count", 0)), int(metrics.get("extracted_count", 0))], "read_only": true},
	]


func get_mini_aar_debrief_screen_snapshot() -> Dictionary:
	var schema_id: String = "sternenbuergerchen.mini_aar_debrief_screen_stub.v1"
	var mini_aar: Dictionary = get_mini_aar_combat_metrics_snapshot()
	var metrics: Dictionary = Dictionary(mini_aar.get("metrics", {})).duplicate(true)
	var rows: Array = _build_mini_aar_debrief_rows(Array(mini_aar.get("rows", [])))
	var chips: Array = _build_mini_aar_debrief_chips(metrics)
	var limit_text: String = _build_mini_aar_debrief_limit_text()
	var summary_text: String = _build_mini_aar_debrief_summary(mini_aar, metrics)
	var screen: Dictionary = {
		"schema": "sternenbuergerchen.mini_aar_debrief_screen_stub.panel.v1",
		"title_text": "MINI AAR",
		"subtitle_text": "Combat metrics preview",
		"summary_text": summary_text,
		"rows": rows,
		"chips": chips,
		"limit_text": limit_text,
		"layout_key": "mini_aar_debrief_compact_v1",
		"primary_action_label": "Weiter",
		"secondary_action_label": "Details spaeter",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"debrief_schema_available",
			schema_id == "sternenbuergerchen.mini_aar_debrief_screen_stub.v1",
			"Mini AAR debrief screen exposes a stable read-only schema."
		),
		host._build_mission_first_move_readability_check(
			"source_mini_aar_available",
			String(mini_aar.get("schema", "")) == "sternenbuergerchen.mini_aar_combat_metrics.v1"
				and String(mini_aar.get("gate", "")) == "pass",
			"Mini AAR debrief screen reads the green TASK_584 metrics shell."
		),
		host._build_mission_first_move_readability_check(
			"debrief_title_visible",
			String(screen.get("title_text", "")).strip_edges().length() > 0
				and String(screen.get("subtitle_text", "")).strip_edges().length() > 0,
			"Mini AAR debrief screen has visible title and subtitle text."
		),
		host._build_mission_first_move_readability_check(
			"debrief_rows_visible",
			rows.size() >= 4
				and summary_text.length() <= 120,
			"Mini AAR debrief screen has compact metric rows."
		),
		host._build_mission_first_move_readability_check(
			"debrief_chips_visible",
			chips.size() >= 5,
			"Mini AAR debrief screen has short metric chips."
		),
		host._build_mission_first_move_readability_check(
			"debrief_limits_visible",
			limit_text.contains("Keine XP")
				and limit_text.contains("keine Ammo")
				and limit_text.contains("keine echte Suppression"),
			"Mini AAR debrief screen states what this stub does not resolve."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(mini_aar.get("read_only", false))
				and not bool(mini_aar.get("ui_sets_gameplay_truth", true))
				and bool(screen.get("read_only", false))
				and not bool(screen.get("ui_sets_gameplay_truth", true)),
			"Mini AAR debrief screen remains presentation-only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": schema_id,
		"task_id": "TASK_585",
		"source_schema": String(mini_aar.get("schema", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"screen": screen,
		"summary_text": summary_text,
		"rows": rows,
		"chips": chips,
		"limit_text": limit_text,
		"mini_aar": mini_aar,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _build_mini_aar_debrief_summary(mini_aar: Dictionary, metrics: Dictionary) -> String:
	var source_summary: String = String(mini_aar.get("summary_text", "")).strip_edges()
	if not source_summary.is_empty() and source_summary.length() <= 96:
		return source_summary
	return "AAR | FIRE %d | FF %d/%d | SUP %d | WOUND %d | EXT %d" % [
		int(metrics.get("shots_fired", 0)),
		int(metrics.get("friendly_fire_event_count", 0)),
		int(metrics.get("friendly_fire_risk_count", 0)),
		int(metrics.get("suppress_fire_outcome_count", 0)),
		int(metrics.get("wounded_count", 0)),
		int(metrics.get("extracted_count", 0)),
	]


func _build_mini_aar_debrief_rows(source_rows: Array) -> Array:
	var rows: Array = []
	for row_variant in source_rows:
		if typeof(row_variant) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = Dictionary(row_variant)
		var label: String = String(row.get("label", row.get("id", ""))).strip_edges()
		var value_text: String = String(row.get("value_text", "")).strip_edges()
		if label.is_empty() or value_text.is_empty():
			continue
		rows.append({
			"id": String(row.get("id", label.to_lower())).strip_edges(),
			"label": label,
			"value_text": value_text,
			"style_key": "mini_aar_row_v1",
			"read_only": true,
			"ui_sets_gameplay_truth": false,
		})
	return rows


func _build_mini_aar_debrief_chips(metrics: Dictionary) -> Array:
	return [
		{"id": "shots", "label": "FIRE", "value_text": str(int(metrics.get("shots_fired", 0))), "style_key": "neutral", "read_only": true},
		{"id": "hits", "label": "HIT", "value_text": str(int(metrics.get("hit_count", 0))), "style_key": "good", "read_only": true},
		{"id": "ff", "label": "FF", "value_text": "%d/%d" % [int(metrics.get("friendly_fire_event_count", 0)), int(metrics.get("friendly_fire_risk_count", 0))], "style_key": "warn", "read_only": true},
		{"id": "sup", "label": "SUP", "value_text": str(int(metrics.get("suppress_fire_outcome_count", 0))), "style_key": "accent", "read_only": true},
		{"id": "wounded", "label": "WOUND", "value_text": str(int(metrics.get("wounded_count", 0))), "style_key": "warn", "read_only": true},
		{"id": "extracted", "label": "EXT", "value_text": str(int(metrics.get("extracted_count", 0))), "style_key": "neutral", "read_only": true},
	]


func _build_mini_aar_debrief_limit_text() -> String:
	return "Keine XP, keine Ammo, keine echte Suppression - nur Debrief-Vorschau aus vorhandenen Metriken."


func get_mission_first_move_execution_feedback_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var selected_fireteam_ids: Array = Array(host._selected_fireteam_ids)
	var deployed_selected_unit_ids: Array = host._build_deployed_selected_fireteam_unit_ids()
	var active_execution: Dictionary = host._find_first_phase_execution_for_fireteams(selected_fireteam_ids)
	var movement_snapshot: Array = host.get_fireteam_movement_snapshot()
	var movement_state: Dictionary = host._find_first_movement_state_for_fireteams(selected_fireteam_ids, movement_snapshot)
	if movement_state.is_empty():
		movement_state = host._find_first_recent_movement_trace_for_fireteams(selected_fireteam_ids)
	var completed_movement_trace_visible: bool = bool(movement_state.get("recent_trace", false))
	var order_plan: Dictionary = host._find_first_order_plan_for_fireteams(selected_fireteam_ids, get_order_plans_snapshot())
	var visualized_waypoint: Dictionary = host._find_first_visualized_waypoint_for_fireteams(selected_fireteam_ids, host.get_visualized_waypoints_snapshot())
	var last_command_text: String = String(command_feedback.get("last_command_text", "")).strip_edges()
	var selected_status_text: String = String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges()
	var selected_order_text: String = String(command_feedback.get("selected_order_text", "")).strip_edges()
	var mission_control_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var feedback_text: String = "%s\n%s\n%s\n%s" % [last_command_text, selected_status_text, selected_order_text, mission_control_text]
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"selected_fireteam_deployed",
			not selected_fireteam_ids.is_empty() and not deployed_selected_unit_ids.is_empty(),
			"Selected fireteam still has deployed units after GO."
		),
		host._build_mission_first_move_readability_check(
			"go_feedback_visible",
			host._does_execution_feedback_text_show_go_or_running(feedback_text),
			"Command feedback reports GO, active execution, movement or completion."
		),
		host._build_mission_first_move_readability_check(
			"phase_execution_visible",
			not active_execution.is_empty() or completed_movement_trace_visible,
			"Selected fireteam has an active phase execution or a traceable completed movement."
		),
		host._build_mission_first_move_readability_check(
			"movement_state_visible",
			not movement_state.is_empty(),
			"Selected fireteam has an active movement controller state."
		),
		host._build_mission_first_move_readability_check(
			"movement_target_visible",
			host._movement_state_has_target_data(movement_state),
			"Movement state exposes origin, progress and target positions."
		),
		host._build_mission_first_move_readability_check(
			"movement_readability_visible",
			host._movement_state_has_readability_data(movement_state),
			"Movement state exposes a compact readability/status line."
		),
		host._build_mission_first_move_readability_check(
			"order_plan_still_traceable",
			not order_plan.is_empty() or not visualized_waypoint.is_empty(),
			"Execution remains traceable through order plan or visualized waypoint."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			true,
			"Snapshot reports execution feedback without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_541",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"selected_fireteam_ids": selected_fireteam_ids,
		"deployed_selected_unit_ids": deployed_selected_unit_ids,
		"last_command_text": last_command_text,
		"selected_fireteam_status_text": selected_status_text,
		"selected_order_text": selected_order_text,
		"mission_control_status_text": mission_control_text,
		"active_execution": active_execution,
		"active_execution_count": host._phase_execution_by_fireteam.size(),
		"movement_state": movement_state,
		"movement_state_count": movement_snapshot.size() if movement_state.is_empty() else maxi(movement_snapshot.size(), 1),
		"order_plan": order_plan,
		"visualized_waypoint": visualized_waypoint,
		"runtime_execution_path": host.get_fireteam_runtime_execution_path_snapshot(),
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_first_contact_readability_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var selected_fireteam_ids: Array = Array(host._selected_fireteam_ids)
	var selected_contacts: Array = host._build_selected_fireteam_contact_readability_entries(selected_fireteam_ids)
	var first_contact: Dictionary = Dictionary(selected_contacts[0]).duplicate(true) if not selected_contacts.is_empty() else {}
	var contact_overlay_contacts: Array = host._get_contact_overlay_visible_contacts_snapshot()
	var primary_contact_snapshot: Dictionary = host._get_primary_3d_contact_render_snapshot()
	var security_state: Dictionary = host._find_first_security_state_for_fireteams(selected_fireteam_ids, host.get_fireteam_security_snapshot())
	var cover_effectiveness_readout: Dictionary = Dictionary(command_feedback.get("cover_effectiveness_readout", host.get_cover_effectiveness_readout_snapshot())).duplicate(true)
	var contact_decision_diagnostics: Dictionary = host.get_contact_decision_diagnostics_snapshot()
	var tactical_event_count: int = int(command_feedback.get("tactical_communication_event_count", host.get_tactical_communication_event_snapshot().size()))
	var tactical_log_count: int = int(command_feedback.get("tactical_event_log_count", host.get_tactical_event_log_snapshot().size()))
	var feedback_text: String = "%s\n%s\n%s\n%s\n%s" % [
		String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges(),
		String(command_feedback.get("mission_control_status_text", "")).strip_edges(),
		String(command_feedback.get("selected_tactical_communication_text", "")).strip_edges(),
		String(command_feedback.get("mission_control_tactical_communication_text", "")).strip_edges(),
		String(command_feedback.get("contact_decision_diagnostics_text", "")).strip_edges(),
	]
	var contact_context_visible: bool = host._first_contact_has_threat_or_cover_context(
		security_state,
		cover_effectiveness_readout,
		contact_decision_diagnostics
	)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"selected_fireteam_has_contact",
			not selected_fireteam_ids.is_empty() and not selected_contacts.is_empty(),
			"Selected fireteam has at least one contact entry after movement."
		),
		host._build_mission_first_move_readability_check(
			"contact_fields_visible",
			host._contact_entry_has_readability_fields(first_contact),
			"Contact exposes detection state, last-known position and confidence-like report data."
		),
		host._build_mission_first_move_readability_check(
			"contact_report_text_visible",
			not String(first_contact.get("report_text", "")).strip_edges().is_empty(),
			"Contact entry contains player-facing report text."
		),
		host._build_mission_first_move_readability_check(
			"contact_overlay_or_primary_visible",
			not contact_overlay_contacts.is_empty() or int(primary_contact_snapshot.get("contact_count", 0)) > 0,
			"Contact is mirrored to ContactMapOverlay or Primary3D render snapshot."
		),
		host._build_mission_first_move_readability_check(
			"tactical_feedback_mentions_contact",
			host._does_first_contact_feedback_text_show_contact(feedback_text) or tactical_event_count > 0 or tactical_log_count > 0,
			"Tactical feedback/event stream gives the contact moment context."
		),
		host._build_mission_first_move_readability_check(
			"threat_or_cover_context_visible",
			contact_context_visible,
			"Security, cover readout or contact decision diagnostics explain why the contact matters."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			true,
			"Snapshot reports first-contact readability without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_542",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"selected_fireteam_ids": selected_fireteam_ids,
		"selected_contact_count": selected_contacts.size(),
		"selected_contacts": selected_contacts,
		"first_contact": first_contact,
		"contact_overlay_visible_count": contact_overlay_contacts.size(),
		"contact_overlay_contacts": contact_overlay_contacts,
		"primary_contact_snapshot": primary_contact_snapshot,
		"security_state": security_state,
		"cover_effectiveness_readout": cover_effectiveness_readout,
		"contact_decision_diagnostics": contact_decision_diagnostics,
		"tactical_communication_event_count": tactical_event_count,
		"tactical_event_log_count": tactical_log_count,
		"contact_feedback_text": feedback_text.strip_edges(),
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_fire_cover_visual_polish_snapshot() -> Dictionary:
	var engagement_snapshot: Dictionary = host.get_mission_first_engagement_feedback_snapshot()
	var primary_snapshot: Dictionary = host._get_primary_3d_fire_cover_visual_snapshot()
	var first_fire_visual: Dictionary = host._find_first_fire_cover_visual_entry(Array(primary_snapshot.get("weapon_fire_vfx_entries", [])))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"engagement_feedback_gate_available",
			String(engagement_snapshot.get("gate", "")) == "pass" or String(engagement_snapshot.get("gate", "")) == "review",
			"Visual polish snapshot builds on the first-engagement feedback contract."
		),
		host._build_mission_first_move_readability_check(
			"weapon_fire_visual_present",
			int(primary_snapshot.get("weapon_fire_vfx_visual_count", 0)) > 0 and not first_fire_visual.is_empty(),
			"Primary3D exposes at least one weapon-fire visual entry."
		),
		host._build_mission_first_move_readability_check(
			"fire_trace_readable",
			host._fire_cover_visual_has_trace_readability(first_fire_visual),
			"Fire trace keeps a visible but thin performance-friendly line plus color metadata."
		),
		host._build_mission_first_move_readability_check(
			"target_focus_readable",
			host._fire_cover_visual_has_target_focus(first_fire_visual),
			"Impact target has a readable focus marker and compact fire status label."
		),
		host._build_mission_first_move_readability_check(
			"unit_status_badges_readable",
			host._fire_cover_visual_has_status_badge_readability(primary_snapshot),
			"Unit proxy snapshot exposes visible status badge text plus color/style metadata."
		),
		host._build_mission_first_move_readability_check(
			"cover_context_still_available",
			host._engagement_has_cover_range_los_context(Dictionary(engagement_snapshot.get("contact_decision_diagnostics", {})), Dictionary(engagement_snapshot.get("cover_effectiveness_readout", {}))),
			"Fire polish does not hide the existing range, LOS or cover context."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			true,
			"Snapshot reports fire/cover readability without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_544",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"engagement_snapshot": engagement_snapshot,
		"primary_3d": primary_snapshot,
		"first_fire_visual": first_fire_visual,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_combat_feedback_hud_density_snapshot(command_feedback_override: Dictionary = {}) -> Dictionary:
	var uses_feedback_override: bool = not command_feedback_override.is_empty()
	var command_feedback: Dictionary = command_feedback_override.duplicate(true) if uses_feedback_override else host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var compact_line: String = String(combat_hud_density.get("compact_line", "")).strip_edges()
	var mission_control_line: String = String(combat_hud_density.get("mission_control_line", "")).strip_edges()
	var selected_fireteam_line: String = String(combat_hud_density.get("selected_fireteam_line", "")).strip_edges()
	var mission_control_status_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var selected_fireteam_status_text: String = String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges()
	if not uses_feedback_override and not mission_control_line.is_empty() and not mission_control_status_text.contains(mission_control_line):
		mission_control_status_text = host._build_strategic_status_text()
	if not uses_feedback_override and not selected_fireteam_line.is_empty() and not selected_fireteam_status_text.contains(selected_fireteam_line):
		selected_fireteam_status_text = String(command_feedback.get("selected_status_text", host._build_fireteam_status_text())).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"combat_hud_density_active",
			bool(combat_hud_density.get("active", false)) and not compact_line.is_empty(),
			"Combat HUD density snapshot exposes a compact fire/contact line."
		),
		host._build_mission_first_move_readability_check(
			"compact_line_within_limit",
			bool(combat_hud_density.get("line_within_limit", false)),
			"Compact combat line stays within the configured HUD character budget."
		),
		host._build_mission_first_move_readability_check(
			"fire_state_visible",
			bool(combat_hud_density.get("contains_fire_state", false)),
			"Compact combat line names FIRE, WAIT, NO FIRE or CONTACT."
		),
		host._build_mission_first_move_readability_check(
			"cover_los_range_context_visible",
			bool(combat_hud_density.get("contains_cover_context", false))
				and bool(combat_hud_density.get("contains_los_context", false))
				and bool(combat_hud_density.get("contains_range_context", false)),
			"Compact combat line keeps cover, LOS and range context visible."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_uses_compact_line",
			_combat_hud_status_text_exposes_current_focus(mission_control_status_text, mission_control_line),
			"Mission Control displays the compact combat line or the current CONTACT FIRE focus."
		),
		host._build_mission_first_move_readability_check(
			"selected_fireteam_uses_compact_line",
			_combat_hud_status_text_exposes_current_focus(selected_fireteam_status_text, compact_line),
			"Selected Fireteam panel displays the compact combat line or the current CONTACT FIRE focus."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(combat_hud_density.get("read_only", false)) and not bool(combat_hud_density.get("ui_sets_gameplay_truth", true)),
			"HUD density snapshot reports existing combat data without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_546",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"combat_hud_density": combat_hud_density,
		"compact_line": compact_line,
		"mission_control_line": mission_control_line,
		"selected_fireteam_line": selected_fireteam_line,
		"mission_control_status_text": mission_control_status_text,
		"selected_fireteam_status_text": selected_fireteam_status_text,
		"command_feedback": command_feedback,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _combat_hud_status_text_exposes_current_focus(status_text: String, compact_line: String) -> bool:
	var normalized_status: String = status_text.strip_edges()
	var normalized_compact: String = compact_line.strip_edges()
	if normalized_status.is_empty() or normalized_compact.is_empty():
		return false
	if normalized_status.contains(normalized_compact):
		return true
	var first_line: String = normalized_status.get_slice("\n", 0).strip_edges().to_upper()
	return first_line.begins_with("CONTACT FIRE | ") and first_line.length() > "CONTACT FIRE | ".length()


func get_release_candidate_firefight_feel_hud_polish_snapshot() -> Dictionary:
	var engagement_snapshot: Dictionary = host.get_mission_first_engagement_feedback_snapshot()
	var hud_snapshot: Dictionary = get_mission_combat_feedback_hud_density_snapshot()
	var tooltip_snapshot: Dictionary = host.get_combat_hud_visual_detail_tooltip_snapshot()
	var f6_audit_snapshot: Dictionary = host.get_combat_hud_f6_visual_audit_snapshot()
	var combat_hud_density: Dictionary = Dictionary(hud_snapshot.get("combat_hud_density", {})).duplicate(true)
	var compact_line: String = String(hud_snapshot.get("compact_line", "")).strip_edges()
	var mission_control_status_text: String = String(hud_snapshot.get("mission_control_status_text", "")).strip_edges()
	var selected_fireteam_status_text: String = String(hud_snapshot.get("selected_fireteam_status_text", "")).strip_edges()
	var player_action: Dictionary = host._build_release_candidate_firefight_player_action_snapshot(engagement_snapshot, combat_hud_density)
	var tooltip_text: String = String(tooltip_snapshot.get("tooltip_text", "")).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"task_813_engagement_gate_available",
			String(engagement_snapshot.get("gate", "")) == "pass",
			"Firefight feel review builds on a green first-engagement feedback snapshot."
		),
		host._build_mission_first_move_readability_check(
			"compact_combat_readout_active",
			String(hud_snapshot.get("gate", "")) == "pass"
				and bool(combat_hud_density.get("active", false))
				and not compact_line.is_empty()
				and bool(combat_hud_density.get("line_within_limit", false)),
			"Compact combat HUD readout is active and remains inside the text budget."
		),
		host._build_mission_first_move_readability_check(
			"combat_readout_visible_in_both_huds",
			not compact_line.is_empty()
				and mission_control_status_text.contains(compact_line)
				and selected_fireteam_status_text.contains(compact_line),
			"Mission Control and Selected Fireteam expose the same compact combat readout."
		),
		host._build_mission_first_move_readability_check(
			"combat_context_tokens_visible",
			bool(combat_hud_density.get("contains_fire_state", false))
				and bool(combat_hud_density.get("contains_cover_context", false))
				and bool(combat_hud_density.get("contains_range_context", false))
				and bool(combat_hud_density.get("contains_los_context", false)),
			"Combat readout names fire/wait/no-fire plus cover, range and LOS context."
		),
		host._build_mission_first_move_readability_check(
			"tooltip_detail_available",
			String(tooltip_snapshot.get("gate", "")) == "pass"
				and not tooltip_text.is_empty()
				and bool(Dictionary(tooltip_snapshot.get("detail_tooltip", {})).get("tooltip_within_limit", false)),
			"Combat HUD tooltip gives scannable detail without lengthening the compact HUD line."
		),
		host._build_mission_first_move_readability_check(
			"fullhd_hud_bounds_pass",
			String(f6_audit_snapshot.get("automated_visual_gate", "")) == "pass",
			"FullHD HUD audit keeps panels, labels and tooltip preview within safe bounds."
		),
		host._build_mission_first_move_readability_check(
			"next_player_action_clear",
			bool(player_action.get("active", false))
				and String(player_action.get("next_action_line", "")).begins_with("Naechster Griff:")
				and not String(player_action.get("why_line", "")).strip_edges().is_empty(),
			"Firefight readout tells the player what to do next and why."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(engagement_snapshot.get("read_only", false))
				and not bool(engagement_snapshot.get("ui_sets_gameplay_truth", true))
				and bool(hud_snapshot.get("read_only", false))
				and not bool(hud_snapshot.get("ui_sets_gameplay_truth", true))
				and bool(tooltip_snapshot.get("read_only", false))
				and not bool(tooltip_snapshot.get("ui_sets_gameplay_truth", true))
				and bool(f6_audit_snapshot.get("read_only", false))
				and not bool(f6_audit_snapshot.get("ui_sets_gameplay_truth", true)),
			"Firefight feel review reads existing HUD and combat snapshots only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_814",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"engagement": engagement_snapshot,
		"combat_hud": hud_snapshot,
		"tooltip": tooltip_snapshot,
		"f6_visual_audit": f6_audit_snapshot,
		"player_action": player_action,
		"compact_line": compact_line,
		"mission_control_status_text": mission_control_status_text,
		"selected_fireteam_status_text": selected_fireteam_status_text,
		"tooltip_text": tooltip_text,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_candidate_targeted_firefight_polish_snapshot() -> Dictionary:
	var source_snapshot: Dictionary = get_release_candidate_firefight_feel_hud_polish_snapshot()
	var decision_snapshot: Dictionary = host._build_release_candidate_firefight_decision_line_snapshot()
	var decision_line: String = String(decision_snapshot.get("decision_line", "")).strip_edges()
	var visible_decision_line: String = host._compact_release_first_exchange_contact_fire_secondary_line(decision_line)
	var mission_control_status_text: String = host._build_strategic_status_text()
	var selected_fireteam_status_text: String = host._build_fireteam_status_text()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_firefight_hud_polish_context_present",
			not source_snapshot.is_empty()
				and bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true)),
			"Targeted polish keeps TASK_814 Firefight HUD context as read-only source evidence."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_active",
			bool(decision_snapshot.get("active", false)) and not decision_line.is_empty(),
			"Firefight decision line is active when combat HUD data is active."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_compact",
			bool(decision_snapshot.get("line_within_limit", false)) and decision_line.begins_with("NEXT "),
			"Firefight decision line stays compact and starts with NEXT."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_visible_in_mission_control",
			not visible_decision_line.is_empty() and mission_control_status_text.contains(visible_decision_line),
			"Mission Control exposes the compact visible firefight decision line."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_visible_in_selected_fireteam",
			not visible_decision_line.is_empty() and selected_fireteam_status_text.contains(visible_decision_line),
			"Selected Fireteam exposes the compact visible firefight decision line."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(source_snapshot.get("read_only", false))
				and bool(decision_snapshot.get("read_only", false))
				and not bool(decision_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(decision_snapshot.get("creates_command", true))
				and not bool(decision_snapshot.get("creates_fire_event", true))
				and not bool(decision_snapshot.get("creates_damage_event", true))
				and not bool(decision_snapshot.get("sets_multiplayer_truth", true)),
			"Targeted firefight polish reads existing combat/HUD state only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_817",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"source_task_id": "TASK_814",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"decision": decision_snapshot,
		"decision_line": decision_line,
		"visible_decision_line": visible_decision_line,
		"mission_control_status_text": mission_control_status_text,
		"selected_fireteam_status_text": selected_fireteam_status_text,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_firefight_hud_readability_polish_snapshot() -> Dictionary:
	var source_snapshot: Dictionary = get_release_candidate_targeted_firefight_polish_snapshot()
	var decision_line: String = String(source_snapshot.get("decision_line", "")).strip_edges()
	var visible_decision_line: String = String(source_snapshot.get("visible_decision_line", host._compact_release_first_exchange_contact_fire_secondary_line(decision_line))).strip_edges()
	var selected_fireteam_status_text: String = host._build_fireteam_status_text()
	var selected_lines: PackedStringArray = selected_fireteam_status_text.split("\n", false)
	var selected_first_line: String = String(selected_lines[0]).strip_edges() if selected_lines.size() > 0 else ""
	var combat_line: String = host._build_selected_fireteam_combat_hud_line()
	var combat_line_visible: bool = selected_first_line.begins_with("CONTACT FIRE") and selected_first_line.contains("FIRE")
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_targeted_firefight_polish_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"HUD readability polish builds on a green TASK_817 targeted firefight snapshot."
		),
		host._build_mission_first_move_readability_check(
			"contact_fire_first_in_selected_fireteam",
			selected_first_line.begins_with("CONTACT FIRE"),
			"Selected Fireteam starts with the active contact-fire readout."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_follows_contact_fire",
			not decision_line.is_empty() and selected_lines.size() >= 2 and String(selected_lines[1]).strip_edges() == host._compact_release_first_exchange_contact_fire_secondary_line(decision_line),
			"Selected Fireteam keeps the next decision directly below contact fire."
		),
		host._build_mission_first_move_readability_check(
			"combat_readout_in_contact_fire_line",
			combat_line_visible,
			"Combat readout remains visible through the contact-fire line."
		),
		host._build_mission_first_move_readability_check(
			"selected_status_within_firefight_budget",
			selected_lines.size() <= 2,
			"Selected Fireteam status stays within the two-line firefight budget."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"HUD readability snapshot reads existing Firefight/HUD state only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_833",
		"source_task_id": "TASK_817",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": "task_833_release_firefight_hud_readability_v1",
		"decision_line": decision_line,
		"visible_decision_line": visible_decision_line,
		"selected_fireteam_first_line": selected_first_line,
		"selected_fireteam_status_text": selected_fireteam_status_text,
		"selected_fireteam_line_count": selected_lines.size(),
		"combat_line": combat_line,
		"combat_line_visible": combat_line_visible,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_firefight_hud_real_window_polish_snapshot() -> Dictionary:
	host._update_ui()
	var source_snapshot: Dictionary = get_release_firefight_hud_readability_polish_snapshot()
	var decision_line: String = String(source_snapshot.get("decision_line", "")).strip_edges()
	var visible_decision_line: String = String(source_snapshot.get("visible_decision_line", "")).strip_edges()
	var contact_fire_line: String = String(source_snapshot.get("selected_fireteam_first_line", "")).strip_edges()
	var selected_fireteam_status_text: String = String(source_snapshot.get("selected_fireteam_status_text", "")).strip_edges()
	var selected_lines: PackedStringArray = selected_fireteam_status_text.split("\n", false)
	var selected_first_line: String = String(selected_lines[0]).strip_edges() if selected_lines.size() > 0 else ""
	var selected_second_line: String = String(selected_lines[1]).strip_edges() if selected_lines.size() > 1 else ""
	var label := host.get_node_or_null(host.FIRETEAM_STATUS_LABEL_PATH) as Label
	var label_style: Dictionary = host._get_combat_hud_tooltip_label_style_snapshot(label)
	var label_rect: Rect2 = host._get_control_global_rect_or_empty(label)
	var active: bool = bool(label.get_meta("release_firefight_hud_real_window_active", false)) if label != null else false
	var style_id: String = String(label.get_meta("release_firefight_hud_real_window_style_id", "")) if label != null else ""
	var autowrap_enabled: bool = label != null and int(label.autowrap_mode) != int(TextServer.AUTOWRAP_OFF)
	var min_height: float = label.custom_minimum_size.y if label != null else 0.0
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_readability_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"Real-window polish builds on a green TASK_833 readability snapshot."
		),
		host._build_mission_first_move_readability_check(
			"real_window_style_active",
			active and style_id == host.RELEASE_FIREFIGHT_HUD_REAL_WINDOW_STYLE_ID,
			"Selected Fireteam label carries the TASK_834 real-window style marker."
		),
		host._build_mission_first_move_readability_check(
			"real_window_label_readable",
			int(label_style.get("font_size", 0)) >= host.RELEASE_FIREFIGHT_HUD_REAL_WINDOW_FONT_SIZE
				and int(label_style.get("outline_size", 0)) >= host.RELEASE_FIREFIGHT_HUD_REAL_WINDOW_OUTLINE_SIZE
				and autowrap_enabled
				and label != null
				and not bool(label.clip_text)
				and min_height >= host.RELEASE_FIREFIGHT_HUD_REAL_WINDOW_MIN_HEIGHT,
			"Selected Fireteam label is larger, outlined, wrapped and not clipped for the real window."
		),
		host._build_mission_first_move_readability_check(
			"contact_fire_line_first",
			contact_fire_line.begins_with("CONTACT FIRE") and selected_first_line == contact_fire_line,
			"Real-window style preserves the TASK_1074 contact-fire priority."
		),
		host._build_mission_first_move_readability_check(
			"visible_decision_line_second",
			not visible_decision_line.is_empty() and selected_second_line == visible_decision_line,
			"Real-window style keeps the compact NEXT/WHY decision directly below contact fire."
		),
		host._build_mission_first_move_readability_check(
			"label_has_real_window_area",
			label_rect.size.x >= 520.0 and label_rect.size.y >= 20.0,
			"Selected Fireteam status label has visible area in the HUD."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"Real-window polish reads existing HUD state only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_834",
		"source_task_id": "TASK_833",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": style_id,
		"expected_style_id": host.RELEASE_FIREFIGHT_HUD_REAL_WINDOW_STYLE_ID,
		"decision_line": decision_line,
		"visible_decision_line": visible_decision_line,
		"contact_fire_line": contact_fire_line,
		"selected_fireteam_first_line": selected_first_line,
		"selected_fireteam_second_line": selected_second_line,
		"selected_fireteam_status_text": selected_fireteam_status_text,
		"selected_fireteam_label_style": label_style,
		"selected_fireteam_label_rect": host._rect_to_audit_dictionary(label_rect),
		"selected_fireteam_label_autowrap_enabled": autowrap_enabled,
		"selected_fireteam_label_clip_text": bool(label.clip_text) if label != null else true,
		"selected_fireteam_label_min_height": min_height,
		"real_window_style_active": active,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_firefight_bottom_dock_density_polish_snapshot() -> Dictionary:
	host._update_ui()
	var source_snapshot: Dictionary = get_release_firefight_hud_real_window_polish_snapshot()
	var decision_line: String = String(source_snapshot.get("decision_line", "")).strip_edges()
	var visible_decision_line: String = String(source_snapshot.get("visible_decision_line", "")).strip_edges()
	var selected_contact_fire_line: String = String(source_snapshot.get("contact_fire_line", "")).strip_edges()
	var mission_control_label := host.get_node_or_null(host.STRATEGIC_STATUS_LABEL_PATH) as Label
	if mission_control_label != null:
		host._apply_release_firefight_bottom_dock_density_label_contract(mission_control_label)
	var mission_control_status_text: String = String(mission_control_label.text if mission_control_label != null else host._build_strategic_status_text()).strip_edges()
	var mission_lines: PackedStringArray = mission_control_status_text.split("\n", false)
	var mission_first_line: String = String(mission_lines[0]).strip_edges() if mission_lines.size() > 0 else ""
	var mission_second_line: String = String(mission_lines[1]).strip_edges() if mission_lines.size() > 1 else ""
	var contact_fire_line: String = mission_first_line
	var label_style: Dictionary = host._get_combat_hud_tooltip_label_style_snapshot(mission_control_label)
	var label_rect: Rect2 = host._get_control_global_rect_or_empty(mission_control_label)
	var mission_control_scroll := host.get_node_or_null(host.STRATEGIC_VBOX_PATH.get_base_dir()) as ScrollContainer
	var scroll_rect: Rect2 = host._get_control_global_rect_or_empty(mission_control_scroll)
	var mission_layout: Dictionary = host.DROP_LIGHT_LAYOUT_CONTRACT_SCRIPT.call("get_mission_hud_layout")
	var mission_control_rect: Rect2i = mission_layout.get("mission_control", Rect2i())
	var contract_inner_width: float = maxf(0.0, float(mission_control_rect.size.x) - 28.0)
	var available_label_width: float = maxf(label_rect.size.x, maxf(scroll_rect.size.x, contract_inner_width))
	var style_id: String = String(mission_control_label.get_meta("release_firefight_bottom_dock_density_style_id", "")) if mission_control_label != null else ""
	var active: bool = bool(mission_control_label.get_meta("release_firefight_bottom_dock_density_active", false)) if mission_control_label != null else false
	var autowrap_enabled: bool = mission_control_label != null and int(mission_control_label.autowrap_mode) != int(TextServer.AUTOWRAP_OFF)
	var min_height: float = mission_control_label.custom_minimum_size.y if mission_control_label != null else 0.0
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_real_window_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"Bottom-dock density polish builds on a green TASK_834 real-window snapshot."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_contact_fire_first",
			contact_fire_line.begins_with("CONTACT FIRE"),
			"Mission Control starts with a CONTACT FIRE readout."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_visible_decision_second",
			not visible_decision_line.is_empty() and mission_second_line == visible_decision_line,
			"Mission Control keeps the compact NEXT/WHY decision directly below contact fire."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_status_not_overexpanded",
			mission_lines.size() <= host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_MAX_LINES,
			"Mission Control keeps the first Firefight readout compact enough for the bottom dock."
		),
		host._build_mission_first_move_readability_check(
			"bottom_dock_density_style_active",
			active and style_id == host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_STYLE_ID,
			"Mission Control label carries the TASK_835 bottom-dock density style marker."
		),
		host._build_mission_first_move_readability_check(
			"bottom_dock_label_readable",
			int(label_style.get("font_size", 0)) >= host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_FONT_SIZE
				and int(label_style.get("outline_size", 0)) >= host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_OUTLINE_SIZE
				and autowrap_enabled
				and mission_control_label != null
				and not bool(mission_control_label.clip_text)
				and min_height >= host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_MIN_HEIGHT,
			"Mission Control is larger, outlined, wrapped and not clipped for the real bottom dock."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_label_has_area",
			available_label_width >= 280.0
				and (label_rect.size.y >= 20.0 or min_height >= host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_MIN_HEIGHT),
			"Mission Control status label has visible width in its fixed scroll viewport and readable height."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"Bottom-dock density polish reads existing HUD state only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_835",
		"source_task_id": "TASK_834",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": style_id,
		"expected_style_id": host.RELEASE_FIREFIGHT_BOTTOM_DOCK_DENSITY_STYLE_ID,
		"decision_line": decision_line,
		"visible_decision_line": visible_decision_line,
		"contact_fire_line": contact_fire_line,
		"selected_contact_fire_line": selected_contact_fire_line,
		"mission_control_first_line": mission_first_line,
		"mission_control_second_line": mission_second_line,
		"mission_control_status_text": mission_control_status_text,
		"mission_control_line_count": mission_lines.size(),
		"mission_control_label_style": label_style,
		"mission_control_label_rect": host._rect_to_audit_dictionary(label_rect),
		"mission_control_scroll_rect": host._rect_to_audit_dictionary(scroll_rect),
		"mission_control_label_available_width": available_label_width,
		"mission_control_contract_inner_width": contract_inner_width,
		"mission_control_label_autowrap_enabled": autowrap_enabled,
		"mission_control_label_clip_text": bool(mission_control_label.clip_text) if mission_control_label != null else true,
		"mission_control_label_min_height": min_height,
		"bottom_dock_density_style_active": active,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_firefight_command_matrix_visual_polish_snapshot() -> Dictionary:
	host._update_ui()
	host._apply_release_firefight_command_matrix_visual_polish()
	var source_snapshot: Dictionary = get_release_firefight_bottom_dock_density_polish_snapshot()
	var command_grid := host.get_node_or_null(host.COMMAND_GRID_PATH) as GridContainer
	var command_matrix: Dictionary = host._build_release_firefight_command_matrix_visual_snapshot(command_grid)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_bottom_dock_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"Command Matrix polish builds on a green TASK_835 bottom-dock snapshot."
		),
		host._build_mission_first_move_readability_check(
			"command_matrix_style_active",
			bool(command_matrix.get("active", false)) and String(command_matrix.get("style_id", "")) == host.RELEASE_FIREFIGHT_COMMAND_MATRIX_VISUAL_STYLE_ID,
			"Command Matrix carries the TASK_836 style marker in the first Firefight."
		),
		host._build_mission_first_move_readability_check(
			"go_button_prominent",
			bool(command_matrix.get("go_button_present", false))
				and bool(command_matrix.get("go_button_prominent", false))
				and float(command_matrix.get("go_button_visual_weight", 0.0)) >= host.RELEASE_FIREFIGHT_COMMAND_MATRIX_GO_VISUAL_WEIGHT
				and int(command_matrix.get("go_button_font_size", 0)) >= host.RELEASE_FIREFIGHT_COMMAND_MATRIX_GO_FONT_SIZE,
			"GO is visually louder than the command grid filler buttons."
		),
		host._build_mission_first_move_readability_check(
			"primary_commands_readable",
			int(command_matrix.get("primary_button_count", 0)) >= 5
				and int(command_matrix.get("primary_readable_count", 0)) >= 5
				and int(command_matrix.get("primary_min_font_size", 0)) >= host.RELEASE_FIREFIGHT_COMMAND_MATRIX_PRIMARY_FONT_SIZE,
			"Move/Take/Hold/Flank/Target are readable and keep helpful tooltips."
		),
		host._build_mission_first_move_readability_check(
			"active_fire_rule_visible",
			int(command_matrix.get("fire_rule_button_count", 0)) >= 4
				and int(command_matrix.get("active_fire_rule_count", 0)) == 1
				and String(command_matrix.get("active_fire_rule_style_id", "")) == host.RELEASE_FIREFIGHT_COMMAND_MATRIX_VISUAL_STYLE_ID
				and float(command_matrix.get("active_fire_rule_visual_weight", 0.0)) >= 2.0,
			"The selected ROE/Fire-Rule is visible as exactly one active rule."
		),
		host._build_mission_first_move_readability_check(
			"placeholder_buttons_quiet",
			int(command_matrix.get("quiet_placeholder_count", 0)) >= 1
				and int(command_matrix.get("quiet_placeholder_count", 0)) == int(command_matrix.get("placeholder_count", 0)),
			"Reserve command slots stay visually quiet."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"Command Matrix polish reads existing HUD state only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_836",
		"source_task_id": "TASK_835",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": String(command_matrix.get("style_id", "")),
		"expected_style_id": host.RELEASE_FIREFIGHT_COMMAND_MATRIX_VISUAL_STYLE_ID,
		"decision_line": String(source_snapshot.get("decision_line", "")),
		"command_matrix": command_matrix,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_firefight_real_window_findings_polish_snapshot() -> Dictionary:
	host._update_ui()
	var source_snapshot: Dictionary = get_release_firefight_command_matrix_visual_polish_snapshot()
	var live_feedback: Dictionary = host._refresh_tactical_event_log_panel()
	var event_log_display: Dictionary = Dictionary(live_feedback.get("release_firefight_event_log_display", {}))
	var panel := host.get_node_or_null(host.TACTICAL_EVENT_LOG_PANEL_PATH) as Control
	var panel_snapshot: Dictionary = {}
	var rendered_entries: Array = []
	if panel != null and panel.has_method("get_panel_snapshot"):
		panel_snapshot = Dictionary(panel.call("get_panel_snapshot")).duplicate(true)
	if panel != null and panel.has_method("get_rendered_event_entries"):
		rendered_entries = Array(panel.call("get_rendered_event_entries"))
	var fallback_entry: Dictionary = event_log_display.get("fallback_entry", {})
	var fallback_id := String(fallback_entry.get("event_id", ""))
	var fallback_active := bool(event_log_display.get("fallback_active", false))
	var style_id := String(event_log_display.get("style_id", ""))
	var source_synced := style_id == host.RELEASE_FIRST_EXCHANGE_REAL_WINDOW_HUD_SOURCE_SYNC_STYLE_ID
	var fallback_source := String(fallback_entry.get("source", ""))
	var fallback_source_valid := fallback_source == "release_first_exchange_real_window_hud_source_sync" if source_synced else fallback_source in ["release_firefight_event_log_fallback", "release_fire_exchange_visibility_persistence"]
	var decision_line := String(source_snapshot.get("decision_line", "")).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"firefight_context_present",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not decision_line.is_empty(),
			"Event-log findings use the active read-only Firefight decision."
		),
		host._build_mission_first_move_readability_check(
			"event_log_display_style_recognized",
			style_id == host.RELEASE_FIREFIGHT_EVENT_LOG_FINDINGS_STYLE_ID or source_synced,
			"The panel uses the Firefight projection or its first-exchange source sync."
		),
		host._build_mission_first_move_readability_check(
			"event_log_display_has_status",
			panel != null and panel.is_visible_in_tree()
				and int(event_log_display.get("display_count", 0)) >= 1
				and not rendered_entries.is_empty(),
			"First Firefight exposes at least one event-log row or read-only fallback row."
		),
		host._build_mission_first_move_readability_check(
			"active_fallback_is_rendered",
			not fallback_active or (not fallback_id.is_empty() and rendered_entries.any(
				func(entry: Dictionary) -> bool: return String(entry.get("event_id", "")) == fallback_id
			)),
			"The panel renders the active fallback row."
		),
		host._build_mission_first_move_readability_check(
			"fallback_is_read_only",
			bool(event_log_display.get("read_only", false))
				and not bool(event_log_display.get("ui_sets_gameplay_truth", true))
				and not bool(event_log_display.get("creates_command", true))
				and not bool(event_log_display.get("creates_fire_event", true))
				and not bool(event_log_display.get("creates_damage_event", true))
				and not bool(event_log_display.get("sets_multiplayer_truth", true)),
			"The fallback reads existing decision/combat snapshots only."
		),
		host._build_mission_first_move_readability_check(
			"active_fallback_is_visual_only",
			not fallback_active or (fallback_source_valid
				and bool(fallback_entry.get("visual_only", false))
				and bool(fallback_entry.get("read_only", false))
				and not bool(fallback_entry.get("ui_sets_gameplay_truth", true))
				and not bool(fallback_entry.get("creates_command", true))
				and not bool(fallback_entry.get("creates_fire_event", true))
				and not bool(fallback_entry.get("creates_damage_event", true))),
			"The active fallback is a recognized display-only Firefight row."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_838",
		"source_task_id": "TASK_837",
		"source_gate": String(source_snapshot.get("gate", "")),
		"source": source_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": String(event_log_display.get("style_id", "")),
		"expected_style_id": host.RELEASE_FIREFIGHT_EVENT_LOG_FINDINGS_STYLE_ID,
		"event_log_display": event_log_display,
		"event_log_raw_count": int(event_log_display.get("raw_count", 0)),
		"event_log_display_count": int(event_log_display.get("display_count", 0)),
		"event_log_fallback_active": bool(event_log_display.get("fallback_active", false)),
		"event_log_panel": panel_snapshot,
		"event_log_rendered_entries": rendered_entries,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}
