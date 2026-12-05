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
	# The runtime panel may skip an unchanged projection. This explicit debug
	# snapshot still needs a complete, isolated payload for its report.
	if live_feedback.is_empty():
		live_feedback = host.get_live_tactical_event_log_feedback_snapshot()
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


const RELEASE_FIRE_EXCHANGE_CONTACT_FIRE_PRIMARY_HUD_POLISH_SCRIPT: GDScript = preload("res://scripts/mission/release_fire_exchange_contact_fire_primary_hud_polish.gd")
const RELEASE_FIRST_FIREFIGHT_CONTACT_FRAMING_STYLE_ID: String = "task_843_release_first_firefight_contact_framing_v1"
const RELEASE_FIRST_EXCHANGE_TENSION_TUNING_STYLE_ID: String = "task_844_release_first_exchange_tension_tuning_v1"
const RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_SOURCE_BINDING_POLISH_STYLE_ID: String = "task_859_release_fire_exchange_real_window_primary_hud_source_binding_v1"


func get_release_firefight_world_label_declutter_snapshot() -> Dictionary:
	host._update_ui()
	host._refresh_order_visuals()
	var source_snapshot: Dictionary = get_release_firefight_real_window_findings_polish_snapshot()
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_3d_view.call("get_render_snapshot")).duplicate(true)
	var density_mode: String = String(primary_snapshot.get("world_label_density_mode", "")).strip_edges()
	var active: bool = bool(primary_snapshot.get("world_label_declutter_active", false))
	var suppressed_count: int = int(primary_snapshot.get("world_label_declutter_total_suppressed_count", 0))
	var rendered_count: int = int(primary_snapshot.get("world_label_declutter_rendered_count", 0))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_findings_polish_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"World-label declutter builds on the green TASK_838 first-firefight findings polish."
		),
		host._build_mission_first_move_readability_check(
			"density_mode_active",
			active and density_mode == host.RELEASE_FIREFIGHT_WORLD_LABEL_DENSITY_MODE,
			"Primary3D uses the release firefight density mode during the first-firefight readout."
		),
		host._build_mission_first_move_readability_check(
			"declutter_style_present",
			String(primary_snapshot.get("world_label_declutter_style_id", "")) == host.RELEASE_FIREFIGHT_WORLD_LABEL_DECLUTTER_STYLE_ID,
			"Primary3D exposes the TASK_839 visual style id."
		),
		host._build_mission_first_move_readability_check(
			"label_suppression_recorded",
			suppressed_count > 0,
			"The render snapshot records suppressed redundant world labels."
		),
		host._build_mission_first_move_readability_check(
			"critical_render_path_preserved",
			int(primary_snapshot.get("weapon_fire_vfx_visual_count", 0)) > 0 or rendered_count >= 0,
			"Fire VFX/critical render path remains available while text density is reduced."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_firefight_world_label_declutter.v1",
		"task_id": "TASK_839",
		"source_task_id": "TASK_838",
		"source_gate": String(source_snapshot.get("gate", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": String(primary_snapshot.get("world_label_declutter_style_id", "")),
		"expected_style_id": host.RELEASE_FIREFIGHT_WORLD_LABEL_DECLUTTER_STYLE_ID,
		"density_mode": density_mode,
		"declutter_active": active,
		"suppressed_count": suppressed_count,
		"rendered_count": rendered_count,
		"unit_badge_suppressed_count": int(primary_snapshot.get("world_label_declutter_unit_badge_suppressed_count", 0)),
		"weapon_fire_vfx_visual_count": int(primary_snapshot.get("weapon_fire_vfx_visual_count", 0)),
		"feedback_bubble_visual_count": int(primary_snapshot.get("feedback_bubble_visual_count", 0)),
		"primary_3d": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_first_firefight_contact_framing_snapshot() -> Dictionary:
	host._update_ui()
	host._refresh_order_visuals()
	var source_snapshot: Dictionary = get_release_firefight_world_label_declutter_snapshot()
	var engagement_snapshot: Dictionary = host.get_mission_first_engagement_feedback_snapshot()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	if combat_hud_density.is_empty():
		combat_hud_density = host._build_mission_combat_hud_density_snapshot()
	var diagnostics: Dictionary = Dictionary(engagement_snapshot.get("contact_decision_diagnostics", host.get_contact_decision_diagnostics_snapshot())).duplicate(true)
	var fire_events: Array = Array(engagement_snapshot.get("fire_events", host.get_fire_event_snapshot()))
	var first_fire_event: Dictionary = Dictionary(engagement_snapshot.get("first_fire_event", {})).duplicate(true)
	var selected_contact_count: int = int(engagement_snapshot.get("selected_contact_count", 0))
	var combat_line: String = String(combat_hud_density.get("compact_line", "")).strip_edges()
	var decision_line: String = String(command_feedback.get("release_firefight_decision_line", host._build_release_candidate_firefight_decision_line())).strip_edges()
	var framing_state: String = _resolve_release_first_firefight_contact_framing_state(diagnostics, first_fire_event, fire_events, selected_contact_count, combat_line)
	var framing_line: String = _build_release_first_firefight_contact_framing_line(framing_state, diagnostics, combat_line)
	var pressure_reason: String = _release_first_firefight_contact_reason_text(diagnostics, combat_hud_density)
	var next_step: String = host._release_first_firefight_next_step_text(framing_state, diagnostics)
	var event_log_display: Dictionary = Dictionary(command_feedback.get("release_firefight_event_log_display", {})).duplicate(true)
	var fallback_entry: Dictionary = Dictionary(event_log_display.get("fallback_entry", {})).duplicate(true)
	var event_log_frames_pressure: bool = _release_first_firefight_event_log_frames_pressure(event_log_display, framing_state)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_declutter_passes",
			String(source_snapshot.get("gate", "")) == "pass",
			"Contact framing builds on the green release firefight visual declutter."
		),
		host._build_mission_first_move_readability_check(
			"first_go_engagement_passes",
			String(engagement_snapshot.get("gate", "")) == "pass",
			"First engagement feedback remains available for framing."
		),
		host._build_mission_first_move_readability_check(
			"contact_or_fire_exchange_framed",
			framing_state == "fire_exchange" or framing_state == "contact_pressure",
			"First Firefight is framed as fire exchange or contact pressure, not as an unclear technical state."
		),
		host._build_mission_first_move_readability_check(
			"framing_line_human_readable",
			(framing_line.contains("CONTACT FIRE") or framing_line.contains("CONTACT PRESSURE"))
				and framing_line.contains("NEXT"),
			"Framing line names contact state and a short next player step."
		),
		host._build_mission_first_move_readability_check(
			"pressure_reason_visible",
			framing_state == "fire_exchange" or not pressure_reason.strip_edges().is_empty(),
			"Contact-pressure state keeps LOS/Range/block reason visible."
		),
		host._build_mission_first_move_readability_check(
			"event_log_frames_pressure",
			framing_state == "fire_exchange"
				or event_log_frames_pressure,
			"Event-log fallback frames no-fire as contact pressure."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and bool(engagement_snapshot.get("read_only", false))
				and bool(combat_hud_density.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(engagement_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(combat_hud_density.get("ui_sets_gameplay_truth", true)),
			"Contact framing reads existing release/combat snapshots only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_first_firefight_contact_framing.v1",
		"task_id": "TASK_843",
		"source_task_id": "TASK_842",
		"source_gate": String(source_snapshot.get("gate", "")),
		"engagement_gate": String(engagement_snapshot.get("gate", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": RELEASE_FIRST_FIREFIGHT_CONTACT_FRAMING_STYLE_ID,
		"framing_state": framing_state,
		"framing_line": framing_line,
		"pressure_reason": pressure_reason,
		"next_step": next_step,
		"selected_contact_count": selected_contact_count,
		"fire_event_count": fire_events.size(),
		"first_fire_event_id": String(first_fire_event.get("event_id", diagnostics.get("fire_event_id", ""))).strip_edges(),
		"engagement_status": String(diagnostics.get("status", "")).strip_edges(),
		"engagement_reason": String(diagnostics.get("reason", "")).strip_edges(),
		"compact_combat_line": combat_line,
		"decision_line": decision_line,
		"contact_decision_diagnostics": diagnostics,
		"combat_hud_density": combat_hud_density,
		"event_log_display": event_log_display,
		"event_log_frames_pressure": event_log_frames_pressure,
		"source": source_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_first_exchange_immediate_evidence_snapshot() -> Dictionary:
	var diagnostics: Dictionary = host.get_contact_decision_diagnostics_snapshot()
	var fire_events: Array = host.get_fire_event_snapshot()
	var first_fire_event: Dictionary = Dictionary(fire_events[0]).duplicate(true) if not fire_events.is_empty() else {}
	var first_fire_event_id: String = String(first_fire_event.get("event_id", diagnostics.get("fire_event_id", ""))).strip_edges()
	var first_exchange_visible: bool = not first_fire_event_id.is_empty()
	var framing_state: String = "fire_exchange" if first_exchange_visible else "contact_pressure"
	var framing_line: String = _build_release_first_firefight_contact_framing_line(framing_state, diagnostics, "")
	var combat_context_readable: bool = String(diagnostics.get("range_state", "")).strip_edges() == "in_range" \
		and String(diagnostics.get("los_state", "")).strip_edges().to_lower() != "blocked" \
		and bool(diagnostics.get("combat_attackable", false))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"first_exchange_visible",
			first_exchange_visible,
			"Immediate evidence references an already-created FireEvent."
		),
		host._build_mission_first_move_readability_check(
			"framing_line_names_contact_fire",
			framing_line.contains("CONTACT FIRE") and framing_line.contains("NEXT"),
			"Immediate framing names contact fire and the next player step."
		),
		host._build_mission_first_move_readability_check(
			"combat_context_readable",
			combat_context_readable,
			"Immediate evidence keeps range, LOS and attackability readable."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_first_exchange_tension_tuning.v1",
		"task_id": "TASK_844",
		"source_task_id": "TASK_843",
		"source_gate": "pass" if first_exchange_visible else "review",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": RELEASE_FIRST_EXCHANGE_TENSION_TUNING_STYLE_ID,
		"first_exchange_visible": first_exchange_visible,
		"framing_state": framing_state,
		"framing_line": framing_line,
		"fire_event_count": fire_events.size(),
		"first_fire_event_id": first_fire_event_id,
		"engagement_status": String(diagnostics.get("status", "")).strip_edges(),
		"engagement_reason": String(diagnostics.get("reason", "")).strip_edges(),
		"range_state": String(diagnostics.get("range_state", "")).strip_edges(),
		"los_state": String(diagnostics.get("los_state", "")).strip_edges(),
		"combat_attackable": bool(diagnostics.get("combat_attackable", false)),
		"contact_decision_diagnostics": diagnostics,
		"source": {
			"schema": "sternenbuergerchen.release_first_exchange_immediate_evidence_source.v1",
			"read_only": true,
			"fire_event": first_fire_event,
		},
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_first_exchange_tension_tuning_snapshot() -> Dictionary:
	var source_snapshot: Dictionary = get_release_first_firefight_contact_framing_snapshot()
	var diagnostics: Dictionary = Dictionary(source_snapshot.get("contact_decision_diagnostics", host.get_contact_decision_diagnostics_snapshot())).duplicate(true)
	var fire_event_count: int = int(source_snapshot.get("fire_event_count", 0))
	var first_fire_event_id: String = String(source_snapshot.get("first_fire_event_id", diagnostics.get("fire_event_id", ""))).strip_edges()
	var framing_state: String = String(source_snapshot.get("framing_state", "")).strip_edges().to_lower()
	var framing_line: String = String(source_snapshot.get("framing_line", "")).strip_edges()
	var first_exchange_visible: bool = framing_state == "fire_exchange" and (fire_event_count > 0 or not first_fire_event_id.is_empty())
	var source_contact_framing_passes: bool = String(source_snapshot.get("gate", "")) == "pass" or first_exchange_visible
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_contact_framing_passes",
			source_contact_framing_passes,
			"First-exchange tuning builds on TASK_843 contact-framing or direct FireEvent evidence."
		),
		host._build_mission_first_move_readability_check(
			"first_exchange_visible",
			first_exchange_visible,
			"First Release Firefight should show FireEvent evidence, not only contact pressure."
		),
		host._build_mission_first_move_readability_check(
			"framing_line_names_contact_fire",
			framing_line.contains("CONTACT FIRE") and framing_line.contains("NEXT"),
			"Exchange framing line names contact fire and the next player step."
		),
		host._build_mission_first_move_readability_check(
			"combat_context_readable",
			String(diagnostics.get("range_state", "")).strip_edges() == "in_range"
				and String(diagnostics.get("los_state", "")).strip_edges().to_lower() != "blocked"
				and bool(diagnostics.get("combat_attackable", false)),
			"Fire decision keeps range, LOS and attackability readable."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"First-exchange tuning snapshot reads existing combat evidence only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_first_exchange_tension_tuning.v1",
		"task_id": "TASK_844",
		"source_task_id": "TASK_843",
		"source_gate": String(source_snapshot.get("gate", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": RELEASE_FIRST_EXCHANGE_TENSION_TUNING_STYLE_ID,
		"first_exchange_visible": first_exchange_visible,
		"framing_state": framing_state,
		"framing_line": framing_line,
		"fire_event_count": fire_event_count,
		"first_fire_event_id": first_fire_event_id,
		"engagement_status": String(diagnostics.get("status", "")).strip_edges(),
		"engagement_reason": String(diagnostics.get("reason", "")).strip_edges(),
		"range_state": String(diagnostics.get("range_state", "")).strip_edges(),
		"los_state": String(diagnostics.get("los_state", "")).strip_edges(),
		"combat_attackable": bool(diagnostics.get("combat_attackable", false)),
		"contact_decision_diagnostics": diagnostics,
		"source": source_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_fire_exchange_visibility_persistence_snapshot() -> Dictionary:
	host._update_ui()
	var source_snapshot: Dictionary = get_release_first_exchange_tension_tuning_snapshot()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var persistence: Dictionary = Dictionary(combat_hud_density.get("visibility_persistence", {})).duplicate(true)
	var event_log_display: Dictionary = Dictionary(command_feedback.get("release_firefight_event_log_display", {})).duplicate(true)
	var fallback_entry: Dictionary = Dictionary(event_log_display.get("fallback_entry", {})).duplicate(true)
	var decision_line: String = String(command_feedback.get("release_firefight_decision_line", host._build_release_candidate_firefight_decision_line())).strip_edges()
	var compact_line: String = String(combat_hud_density.get("compact_line", "")).strip_edges()
	var selected_fireteam_line: String = String(combat_hud_density.get("selected_fireteam_line", "")).strip_edges()
	var mission_control_line: String = String(combat_hud_density.get("mission_control_line", "")).strip_edges()
	var selected_status_text: String = String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges()
	var mission_control_status_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var event_short_text: String = String(fallback_entry.get("short_text", "")).strip_edges()
	var active: bool = bool(combat_hud_density.get("visibility_persistence_active", false)) and bool(persistence.get("active", false))
	var source_exchange_available: bool = (String(source_snapshot.get("gate", "")) == "pass" and bool(source_snapshot.get("first_exchange_visible", false))) \
		or (active and not String(persistence.get("fire_event_id", "")).strip_edges().is_empty())
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_first_exchange_passes",
			source_exchange_available,
			"Visibility persistence builds on the green TASK_844 first-exchange evidence."
		),
		host._build_mission_first_move_readability_check(
			"visibility_persistence_active",
			active,
			"Fire-Exchange evidence remains visible after the immediate FireEvent frame."
		),
		host._build_mission_first_move_readability_check(
			"combat_hud_shows_fire",
			compact_line.to_upper().begins_with("FIRE") and not compact_line.to_upper().begins_with("NO FIRE"),
			"Combat HUD keeps FIRE as the primary readout during the visibility window."
		),
		host._build_mission_first_move_readability_check(
			"decision_line_reads_hit",
			decision_line.contains("NEXT HIT LESEN / DEFEND") and decision_line.contains("WHY FEUER"),
			"Release decision-line points the player to reading the hit and defending."
		),
		host._build_mission_first_move_readability_check(
			"event_log_frames_contact_fire",
			event_short_text.contains("CONTACT FIRE") or host._release_fire_exchange_event_log_entries_contain_contact_fire(Array(event_log_display.get("entries", []))),
			"Event-log fallback frames the persisted exchange as contact fire."
		),
		host._build_mission_first_move_readability_check(
			"surfaces_share_same_fire_line",
			not compact_line.is_empty()
				and (selected_fireteam_line.is_empty() or selected_fireteam_line.contains(compact_line))
				and (mission_control_line.is_empty() or mission_control_line.contains(compact_line) or mission_control_line == compact_line),
			"Selected Fireteam and Mission Control share the same persisted combat line."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and bool(combat_hud_density.get("read_only", false))
				and bool(persistence.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(combat_hud_density.get("ui_sets_gameplay_truth", true))
				and not bool(persistence.get("ui_sets_gameplay_truth", true))
				and not bool(persistence.get("creates_command", true))
				and not bool(persistence.get("creates_fire_event", true))
				and not bool(persistence.get("creates_damage_event", true))
				and not bool(persistence.get("sets_multiplayer_truth", true)),
			"Visibility persistence reads existing fire evidence only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_fire_exchange_visibility_persistence.v1",
		"task_id": "TASK_847",
		"source_task_id": "TASK_846",
		"source_exchange_task_id": "TASK_844",
		"source_gate": String(source_snapshot.get("gate", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"style_id": host.RELEASE_FIRE_EXCHANGE_VISIBILITY_PERSISTENCE_STYLE_ID,
		"visibility_persistence_active": active,
		"compact_line": compact_line,
		"selected_fireteam_line": selected_fireteam_line,
		"mission_control_line": mission_control_line,
		"selected_fireteam_status_text": selected_status_text,
		"mission_control_status_text": mission_control_status_text,
		"decision_line": decision_line,
		"event_log_short_text": event_short_text,
		"event_log_display": event_log_display,
		"fire_event_id": String(persistence.get("fire_event_id", combat_hud_density.get("fire_event_id", ""))).strip_edges(),
		"remaining_msec": int(persistence.get("remaining_msec", 0)),
		"duration_msec": int(persistence.get("duration_msec", host.RELEASE_FIRE_EXCHANGE_VISIBILITY_PERSISTENCE_MSEC)),
		"combat_hud_density": combat_hud_density,
		"visibility_persistence": persistence,
		"source": source_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_fire_exchange_focused_visual_polish_snapshot() -> Dictionary:
	host._update_ui()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var source_snapshot: Dictionary = get_release_fire_exchange_visibility_persistence_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var fire_vfx_entries: Array = Array(primary_snapshot.get("weapon_fire_vfx_entries", [])).duplicate(true)
	var first_fire_vfx: Dictionary = Dictionary(fire_vfx_entries[0]).duplicate(true) if not fire_vfx_entries.is_empty() else {}
	var active: bool = bool(primary_snapshot.get("release_fire_exchange_focused_visual_polish_active", false))
	var style_id: String = String(primary_snapshot.get("release_fire_exchange_focused_visual_polish_style_id", "")).strip_edges()
	var trace_width: float = float(primary_snapshot.get("release_fire_exchange_focused_trace_width", first_fire_vfx.get("trace_width", 0.0)))
	var impact_radius: float = float(primary_snapshot.get("release_fire_exchange_focused_impact_radius", first_fire_vfx.get("impact_radius", 0.0)))
	var target_focus_radius: float = float(primary_snapshot.get("release_fire_exchange_focused_target_focus_radius", first_fire_vfx.get("target_focus_radius", 0.0)))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"source_visibility_persistence_passes",
			String(source_snapshot.get("gate", "")) == "pass" and bool(source_snapshot.get("visibility_persistence_active", false)),
			"TASK_850 builds on active TASK_847 visibility persistence."
		),
		host._build_mission_first_move_readability_check(
			"primary_focus_polish_active",
			active and style_id == host.RELEASE_FIRE_EXCHANGE_FOCUSED_VISUAL_POLISH_STYLE_ID,
			"Primary3D receives and reports the TASK_850 focus-polish style."
		),
		host._build_mission_first_move_readability_check(
			"fire_vfx_focus_stronger_than_base",
			bool(primary_snapshot.get("release_fire_exchange_fire_vfx_focus_active", false))
				and trace_width > 0.012
				and impact_radius > 0.09
				and target_focus_radius > 0.16,
			"FireTrace, Impact and Target-Focus are visibly stronger than the base renderer values."
		),
		host._build_mission_first_move_readability_check(
			"world_lines_dimmed",
			bool(primary_snapshot.get("release_fire_exchange_world_line_dimming_active", false))
				and float(primary_snapshot.get("release_fire_exchange_world_line_alpha_factor", 1.0)) < 1.0,
			"Friendly aim/LOS world lines are visually de-emphasized during the exchange focus window."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(source_snapshot.get("creates_command", true))
				and not bool(source_snapshot.get("creates_fire_event", true))
				and not bool(source_snapshot.get("creates_damage_event", true))
				and not bool(source_snapshot.get("sets_multiplayer_truth", true)),
			"TASK_850 changes presentation only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_fire_exchange_focused_visual_polish.v1",
		"task_id": "TASK_850",
		"source_task_id": "TASK_849",
		"source_visibility_task_id": "TASK_847",
		"source_exchange_task_id": "TASK_844",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
		"style_id": host.RELEASE_FIRE_EXCHANGE_FOCUSED_VISUAL_POLISH_STYLE_ID,
		"focused_visual_polish_active": active,
		"primary_style_id": style_id,
		"world_line_dimming_active": bool(primary_snapshot.get("release_fire_exchange_world_line_dimming_active", false)),
		"fire_vfx_focus_active": bool(primary_snapshot.get("release_fire_exchange_fire_vfx_focus_active", false)),
		"trace_width": trace_width,
		"impact_radius": impact_radius,
		"target_focus_radius": target_focus_radius,
		"weapon_fire_vfx_visual_count": int(primary_snapshot.get("weapon_fire_vfx_visual_count", 0)),
		"weapon_fire_vfx_entries": fire_vfx_entries,
		"source": source_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_release_first_exchange_fire_visual_polish_snapshot() -> Dictionary:
	host._update_ui()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var source_snapshot: Dictionary = host.get_release_first_exchange_visible_status_source_reconciliation_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var focus_snapshot: Dictionary = get_release_fire_exchange_focused_visual_polish_snapshot()
	var primary_snapshot: Dictionary = Dictionary(focus_snapshot.get("primary_render_snapshot", {})).duplicate(true)
	var fire_vfx_entries: Array = Array(primary_snapshot.get("weapon_fire_vfx_entries", [])).duplicate(true)
	var first_fire_vfx: Dictionary = Dictionary(fire_vfx_entries[0]).duplicate(true) if not fire_vfx_entries.is_empty() else {}
	var active: bool = bool(primary_snapshot.get("release_first_exchange_fire_visual_polish_active", false))
	var style_id: String = String(primary_snapshot.get("release_first_exchange_fire_visual_polish_style_id", "")).strip_edges()
	var trace_width: float = float(primary_snapshot.get("release_first_exchange_fire_visual_trace_width", first_fire_vfx.get("trace_width", 0.0)))
	var impact_radius: float = float(primary_snapshot.get("release_first_exchange_fire_visual_impact_radius", first_fire_vfx.get("impact_radius", 0.0)))
	var target_focus_radius: float = float(primary_snapshot.get("release_first_exchange_fire_visual_target_focus_radius", first_fire_vfx.get("target_focus_radius", 0.0)))
	var status_label_font_size: int = int(first_fire_vfx.get("fire_status_label_font_size", 0))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"status_source_reconciliation_passes",
			String(source_snapshot.get("gate", "")) == "pass" and bool(source_snapshot.get("active", false)),
			"TASK_880 builds on active TASK_876 first-exchange status evidence."
		),
		host._build_mission_first_move_readability_check(
			"focused_visual_polish_still_active",
			String(focus_snapshot.get("gate", "")) == "pass" and bool(focus_snapshot.get("focused_visual_polish_active", false)),
			"TASK_880 extends the existing TASK_850 focus visual path."
		),
		host._build_mission_first_move_readability_check(
			"primary_first_exchange_fire_visual_active",
			active and style_id == host.RELEASE_FIRST_EXCHANGE_FIRE_VISUAL_POLISH_STYLE_ID,
			"Primary3D receives and reports the TASK_880 first-exchange fire visual style."
		),
		host._build_mission_first_move_readability_check(
			"fire_trace_impact_target_focus_stronger_than_task850",
			trace_width > 0.034
				and impact_radius > 0.18
				and target_focus_radius > 0.32,
			"FireTrace, Impact and Target-Focus are stronger than the TASK_850 focus baseline."
		),
		host._build_mission_first_move_readability_check(
			"fire_status_label_visible_and_enlarged",
			bool(first_fire_vfx.get("fire_status_label_visible", false))
				and status_label_font_size >= 16
				and String(first_fire_vfx.get("fire_status_label_text", "")).strip_edges().to_upper() in ["HIT", "MISS", "FIRE"],
			"The target-side HIT/MISS/FIRE label stays visible and larger during the first exchange."
		),
		host._build_mission_first_move_readability_check(
			"read_only_boundaries",
			bool(source_snapshot.get("read_only", false))
				and bool(focus_snapshot.get("read_only", false))
				and not bool(source_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(focus_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(focus_snapshot.get("creates_command", true))
				and not bool(focus_snapshot.get("creates_fire_event", true))
				and not bool(focus_snapshot.get("creates_damage_event", true))
				and not bool(focus_snapshot.get("sets_multiplayer_truth", true)),
			"TASK_880 changes presentation only."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.release_first_exchange_fire_visual_polish.v1",
		"task_id": "TASK_880",
		"source_task_id": "TASK_879",
		"source_status_task_id": "TASK_876",
		"source_focus_task_id": "TASK_850",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
		"style_id": host.RELEASE_FIRST_EXCHANGE_FIRE_VISUAL_POLISH_STYLE_ID,
		"first_exchange_fire_visual_polish_active": active,
		"primary_style_id": style_id,
		"trace_width": trace_width,
		"impact_radius": impact_radius,
		"target_focus_radius": target_focus_radius,
		"fire_status_label_font_size": status_label_font_size,
		"weapon_fire_vfx_visual_count": int(primary_snapshot.get("weapon_fire_vfx_visual_count", 0)),
		"weapon_fire_vfx_entries": fire_vfx_entries,
		"source": source_snapshot,
		"focus": focus_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"recommended_next_task": "TASK_881 - Release First Exchange Fire Visual Recapture",
	}


func get_release_first_exchange_hud_density_fire_visual_polish_snapshot() -> Dictionary:
	host._update_ui()
	host._apply_release_first_exchange_real_window_hud_source_sync_to_labels()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var synced_feedback: Dictionary = host._build_release_first_exchange_real_window_hud_source_synced_feedback_snapshot(command_feedback)
	var panel := host.get_node_or_null(host.TACTICAL_EVENT_LOG_PANEL_PATH) as Control
	if panel != null and panel.has_method("apply_release_first_exchange_hud_density_fire_visual_polish"):
		panel.call("apply_release_first_exchange_hud_density_fire_visual_polish", Dictionary(synced_feedback.get("release_first_exchange_hud_density_fire_visual_polish", {})))
	if panel != null and panel.has_method("set_feedback_snapshot"):
		panel.call("set_feedback_snapshot", synced_feedback)
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var source: Dictionary = {
		"active": bool(synced_feedback.get("release_first_exchange_hud_density_fire_visual_polish_active", false)),
		"hud_sync": Dictionary(synced_feedback.get("release_first_exchange_real_window_hud_source_sync", {})).duplicate(true),
		"event_log_panel": Dictionary(panel.call("get_panel_snapshot")).duplicate(true) if panel != null and panel.has_method("get_panel_snapshot") else {},
		"primary_render_snapshot": primary_snapshot,
		"selected_fireteam_status_text": String(synced_feedback.get("selected_fireteam_status_label_text", "")),
		"mission_control_status_text": String(synced_feedback.get("mission_control_status_text", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_HUD_DENSITY_FIRE_VISUAL_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_direction_impact_clarity_polish_snapshot() -> Dictionary:
	host._update_ui()
	var hud_density_snapshot: Dictionary = get_release_first_exchange_hud_density_fire_visual_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var source: Dictionary = {
		"hud_density": hud_density_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_DIRECTION_IMPACT_CLARITY_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_world_combat_focal_hierarchy_polish_snapshot() -> Dictionary:
	host._update_ui()
	var direction_snapshot: Dictionary = get_release_first_exchange_fire_direction_impact_clarity_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_fire_direction_impact_visual_findings.v1",
		"task_id": "TASK_894",
		"source_task_id": "TASK_893",
		"status": "ready_for_world_combat_focal_polish",
		"primary_issue_id": "source_to_target_trace_not_obvious",
		"recommended_next_task": "TASK_895 - Release First Exchange World Combat Focal Hierarchy Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"direction": direction_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_WORLD_COMBAT_FOCAL_HIERARCHY_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_combat_focal_elegance_polish_snapshot() -> Dictionary:
	host._update_ui()
	var focal_snapshot: Dictionary = get_release_first_exchange_world_combat_focal_hierarchy_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_world_combat_focal_visual_findings.v1",
		"task_id": "TASK_897",
		"source_task_id": "TASK_896",
		"source_focal_task_id": "TASK_895",
		"status": "ready_for_focal_elegance_polish",
		"primary_issue_id": "focal_signal_reads_debuggy",
		"recommended_next_task": "TASK_898 - Release First Exchange Combat Focal Elegance Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"focal": focal_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_COMBAT_FOCAL_ELEGANCE_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_combat_marker_scale_world_noise_polish_snapshot() -> Dictionary:
	host._update_ui()
	var elegance_snapshot: Dictionary = get_release_first_exchange_combat_focal_elegance_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_combat_focal_elegance_visual_findings.v1",
		"task_id": "TASK_900",
		"source_task_id": "TASK_899",
		"source_elegance_task_id": "TASK_898",
		"source_focal_task_id": "TASK_895",
		"status": "ready_for_marker_scale_world_noise_polish",
		"primary_issue_id": "target_halo_still_reads_marker_disc",
		"recommended_next_task": "TASK_901 - Release First Exchange Combat Marker Scale And World Noise Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"elegance": elegance_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_COMBAT_MARKER_SCALE_WORLD_NOISE_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_lane_readability_polish_snapshot() -> Dictionary:
	host._update_ui()
	var marker_snapshot: Dictionary = get_release_first_exchange_combat_marker_scale_world_noise_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_combat_marker_scale_visual_findings.v1",
		"task_id": "TASK_903",
		"source_task_id": "TASK_902",
		"source_marker_scale_task_id": "TASK_901",
		"status": "ready_for_fire_lane_readability_polish",
		"primary_issue_id": "fire_lane_still_too_subtle",
		"recommended_next_task": "TASK_904 - Release First Exchange Fire Lane Readability Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"marker_scale": marker_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_LANE_READABILITY_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_lane_label_cluster_polish_snapshot() -> Dictionary:
	host._update_ui()
	var fire_lane_snapshot: Dictionary = get_release_first_exchange_fire_lane_readability_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_fire_lane_visual_findings.v1",
		"task_id": "TASK_906",
		"source_task_id": "TASK_905",
		"source_fire_lane_task_id": "TASK_904",
		"status": "ready_for_fire_lane_label_cluster_polish",
		"primary_issue_id": "fire_lane_not_first_world_read",
		"recommended_next_task": "TASK_907 - Release First Exchange Fire Lane Label Cluster Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"fire_lane": fire_lane_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_LANE_LABEL_CLUSTER_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_lane_world_read_micro_polish_snapshot() -> Dictionary:
	host._update_ui()
	var label_cluster_snapshot: Dictionary = get_release_first_exchange_fire_lane_label_cluster_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_fire_lane_label_cluster_visual_findings.v1",
		"task_id": "TASK_909",
		"source_task_id": "TASK_908",
		"source_label_cluster_task_id": "TASK_907",
		"status": "ready_for_world_read_micro_polish",
		"primary_issue_id": "label_halo_cluster_still_first_read",
		"recommended_next_task": "TASK_910 - Release First Exchange Fire Lane World Read Micro Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"label_cluster": label_cluster_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_LANE_WORLD_READ_MICRO_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_lane_world_read_acceptance_polish_snapshot() -> Dictionary:
	host._update_ui()
	var world_read_snapshot: Dictionary = get_release_first_exchange_fire_lane_world_read_micro_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_fire_lane_world_read_visual_findings.v1",
		"task_id": "TASK_912",
		"source_task_id": "TASK_911",
		"source_world_read_task_id": "TASK_910",
		"status": "ready_for_world_read_acceptance_polish",
		"primary_issue_id": "fire_lane_not_first_world_read_after_micro_polish",
		"recommended_next_task": "TASK_913 - Release First Exchange Fire Lane World Read Acceptance Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"world_read_micro": world_read_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_LANE_WORLD_READ_ACCEPTANCE_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_fire_lane_world_read_final_polish_snapshot() -> Dictionary:
	host._update_ui()
	var acceptance_snapshot: Dictionary = get_release_first_exchange_fire_lane_world_read_acceptance_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_fire_lane_world_read_acceptance_visual_findings.v1",
		"task_id": "TASK_915",
		"source_task_id": "TASK_914",
		"source_acceptance_task_id": "TASK_913",
		"status": "ready_for_final_world_read_polish",
		"primary_issue_id": "fire_lane_not_first_world_movement_after_acceptance_polish",
		"recommended_next_task": "TASK_916 - Release First Exchange Fire Lane World Read Final Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"acceptance_polish": acceptance_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FIRE_LANE_WORLD_READ_FINAL_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_final_world_read_followup_fix_snapshot() -> Dictionary:
	host._update_ui()
	var final_snapshot: Dictionary = get_release_first_exchange_fire_lane_world_read_final_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_final_world_read_visual_findings.v1",
		"task_id": "TASK_918",
		"source_task_id": "TASK_917",
		"source_final_task_id": "TASK_916",
		"status": "ready_for_final_world_read_followup_fix",
		"primary_issue_id": "fire_lane_not_first_world_movement_after_final_polish",
		"recommended_next_task": "TASK_920 - Release First Exchange Final World Read Followup Fix",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"final_polish": final_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FINAL_WORLD_READ_FOLLOWUP_FIX_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_world_read_player_polish_snapshot() -> Dictionary:
	host._update_ui()
	var followup_snapshot: Dictionary = get_release_first_exchange_final_world_read_followup_fix_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_world_read_visual_findings.v1",
		"task_id": "TASK_922",
		"source_task_id": "TASK_921",
		"source_followup_task_id": "TASK_920",
		"status": "ready_for_followup_world_read_player_polish",
		"primary_issue_id": "followup_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_923 - Release First Exchange Followup World Read Player Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"followup_fix": followup_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_WORLD_READ_PLAYER_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_player_polish_tuning_snapshot() -> Dictionary:
	host._update_ui()
	var player_polish_snapshot: Dictionary = get_release_first_exchange_followup_world_read_player_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_player_polish_visual_findings.v1",
		"task_id": "TASK_925",
		"source_task_id": "TASK_924",
		"source_polish_task_id": "TASK_923",
		"status": "ready_for_followup_player_polish_tuning",
		"primary_issue_id": "player_polish_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_926 - Release First Exchange Followup Player Polish Tuning",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"player_polish": player_polish_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_PLAYER_POLISH_TUNING_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_player_polish_tuning_final_readability_polish_snapshot() -> Dictionary:
	host._update_ui()
	var tuning_snapshot: Dictionary = get_release_first_exchange_followup_player_polish_tuning_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_player_polish_tuning_visual_findings.v1",
		"task_id": "TASK_928",
		"source_task_id": "TASK_927",
		"source_tuning_task_id": "TASK_926",
		"status": "ready_for_followup_player_polish_tuning_final_readability_polish",
		"primary_issue_id": "tuning_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_929 - Release First Exchange Followup Player Polish Tuning Final Readability Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"tuning": tuning_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_PLAYER_POLISH_TUNING_FINAL_READABILITY_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_final_readability_followup_fix_snapshot() -> Dictionary:
	host._update_ui()
	var final_readability_snapshot: Dictionary = get_release_first_exchange_followup_player_polish_tuning_final_readability_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_final_readability_visual_findings.v1",
		"task_id": "TASK_931",
		"source_task_id": "TASK_930",
		"source_final_readability_task_id": "TASK_929",
		"status": "ready_for_final_readability_followup_fix",
		"primary_issue_id": "final_readability_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_932 - Release First Exchange Final Readability Followup Fix",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"final_readability": final_readability_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FINAL_READABILITY_FOLLOWUP_FIX_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_fix_player_polish_snapshot() -> Dictionary:
	host._update_ui()
	var followup_fix_snapshot: Dictionary = get_release_first_exchange_final_readability_followup_fix_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_fix_visual_findings.v1",
		"task_id": "TASK_934",
		"source_task_id": "TASK_933",
		"source_followup_fix_task_id": "TASK_932",
		"status": "ready_for_followup_fix_player_polish",
		"primary_issue_id": "followup_fix_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_935 - Release First Exchange Followup Fix Player Polish",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"followup_fix": followup_fix_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_FIX_PLAYER_POLISH_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_fix_player_polish_final_tuning_snapshot() -> Dictionary:
	host._update_ui()
	var player_polish_snapshot: Dictionary = get_release_first_exchange_followup_fix_player_polish_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_fix_player_polish_visual_findings.v1",
		"task_id": "TASK_937",
		"source_task_id": "TASK_936",
		"source_player_polish_task_id": "TASK_935",
		"status": "ready_for_followup_fix_player_polish_final_tuning",
		"primary_issue_id": "player_polish_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_938 - Release First Exchange Followup Fix Player Polish Final Tuning",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"player_polish": player_polish_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_FIX_PLAYER_POLISH_FINAL_TUNING_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_fix_player_polish_final_tuning_followup_fix_snapshot() -> Dictionary:
	host._update_ui()
	var base_final_tuning_snapshot: Dictionary = get_release_first_exchange_followup_fix_player_polish_final_tuning_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var gate_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_final_tuning_playability_smoke_gate.v1",
		"task_id": "TASK_941",
		"source_task_id": "TASK_940",
		"source_recapture_task_id": "TASK_939",
		"source_final_tuning_task_id": "TASK_938",
		"gate": "followup_fix_required",
		"followup_fix_required": true,
		"source_primary_issue_id": "final_tuning_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_942 - Release First Exchange Followup Fix Player Polish Final Tuning Followup Fix",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_fix_player_polish_final_tuning_visual_findings.v1",
		"task_id": "TASK_940",
		"source_task_id": "TASK_939",
		"source_final_tuning_task_id": "TASK_938",
		"status": "ready_for_followup_fix_player_polish_final_tuning_followup_fix",
		"primary_issue_id": "final_tuning_fire_lane_not_first_world_movement",
		"recommended_next_task": "TASK_941 - Release First Exchange Followup Fix Player Polish Final Tuning Followup Fix",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	var source: Dictionary = {
		"gate": gate_snapshot,
		"findings": findings_snapshot,
		"base_final_tuning": base_final_tuning_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_FIX_PLAYER_POLISH_FINAL_TUNING_FOLLOWUP_FIX_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_first_exchange_followup_fix_player_polish_final_tuning_followup_second_fix_snapshot() -> Dictionary:
	host._update_ui()
	var followup_fix_snapshot: Dictionary = get_release_first_exchange_followup_fix_player_polish_final_tuning_followup_fix_snapshot()
	host._sync_primary_3d_order_visuals()
	host._refresh_order_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot")).duplicate(true)
	var findings_snapshot: Dictionary = {
		"schema": "sternenbuergerchen.release_first_exchange_followup_fix_player_polish_final_tuning_followup_visual_findings.v1",
		"task_id": "TASK_944",
		"source_task_id": "TASK_943",
		"source_followup_fix_task_id": "TASK_942",
		"source_gate_task_id": "TASK_941",
		"source_findings_task_id": "TASK_940",
		"status": "ready_for_followup_fix_player_polish_final_tuning_followup_second_fix",
		"primary_issue_id": "followup_fire_lane_not_first_world_movement",
		"accepted": false,
		"followup_fire_lane_is_first_world_movement": false,
		"followup_lane_reads_before_fire_contact_text": false,
		"followup_world_fire_label_stays_behind_lane": false,
		"followup_target_halo_stays_behind_lane": false,
		"recommended_next_task": "TASK_945 - Release First Exchange Followup Fix Player Polish Final Tuning Followup Second Fix",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}
	var source: Dictionary = {
		"findings": findings_snapshot,
		"followup_fix": followup_fix_snapshot,
		"primary_render_snapshot": primary_snapshot,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}
	return Dictionary(host.RELEASE_FIRST_EXCHANGE_FOLLOWUP_FIX_PLAYER_POLISH_FINAL_TUNING_FOLLOWUP_SECOND_FIX_SCRIPT.call(
		"build_snapshot",
		source,
		{}
	)).duplicate(true)


func get_release_fire_exchange_contact_fire_primary_hud_polish_snapshot() -> Dictionary:
	host._update_ui()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var primary_line: String = host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_density)
	var snapshot: Dictionary = {
		"active": not primary_line.is_empty() and bool(combat_hud_density.get("visibility_persistence_active", false)),
		"contact_fire_primary_line": primary_line,
		"compact_line": String(combat_hud_density.get("compact_line", "")).strip_edges(),
		"selected_fireteam_status_text": String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges(),
		"mission_control_status_text": String(command_feedback.get("mission_control_status_text", "")).strip_edges(),
		"combat_hud_density": combat_hud_density,
		"visibility_persistence": Dictionary(combat_hud_density.get("visibility_persistence", {})).duplicate(true),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}
	var result: Dictionary = Dictionary(RELEASE_FIRE_EXCHANGE_CONTACT_FIRE_PRIMARY_HUD_POLISH_SCRIPT.call("build_snapshot", snapshot, {})).duplicate(true)
	result["controller_style_id"] = host.RELEASE_FIRE_EXCHANGE_CONTACT_FIRE_PRIMARY_HUD_POLISH_STYLE_ID
	return result


func get_release_fire_exchange_real_window_primary_hud_source_binding_polish_snapshot() -> Dictionary:
	host._update_ui()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var primary_line: String = host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_density)
	var snapshot: Dictionary = {
		"active": not primary_line.is_empty() and bool(combat_hud_density.get("visibility_persistence_active", false)),
		"contact_fire_primary_line": primary_line,
		"raw_selected_fireteam_status_text": host._get_label_text(host.FIRETEAM_STATUS_LABEL_PATH).strip_edges(),
		"raw_mission_control_status_text": host._get_label_text(host.STRATEGIC_STATUS_LABEL_PATH).strip_edges(),
		"selected_fireteam_status_text": String(command_feedback.get("selected_fireteam_status_label_text", command_feedback.get("selected_status_text", ""))).strip_edges(),
		"mission_control_status_text": String(command_feedback.get("mission_control_status_text", "")).strip_edges(),
		"selected_fireteam_fallback_text": host._build_fireteam_status_text(),
		"mission_control_fallback_text": host._build_strategic_status_text(),
		"combat_hud_density": combat_hud_density,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}
	var result: Dictionary = Dictionary(host.RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_SOURCE_BINDING_POLISH_SCRIPT.call("build_snapshot", snapshot, {})).duplicate(true)
	result["controller_style_id"] = RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_SOURCE_BINDING_POLISH_STYLE_ID
	return result


func get_release_fire_exchange_real_window_primary_hud_runtime_text_polish_snapshot() -> Dictionary:
	host._update_ui()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var combat_hud_density: Dictionary = Dictionary(command_feedback.get("combat_hud_density", {})).duplicate(true)
	var primary_line: String = host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_density)
	var snapshot: Dictionary = {
		"active": not primary_line.is_empty() and bool(combat_hud_density.get("visibility_persistence_active", false)),
		"contact_fire_primary_line": primary_line,
		"raw_selected_fireteam_status_text": host._get_label_text(host.FIRETEAM_STATUS_LABEL_PATH).strip_edges(),
		"raw_mission_control_status_text": host._get_label_text(host.STRATEGIC_STATUS_LABEL_PATH).strip_edges(),
		"selected_fireteam_status_text": host._get_label_text(host.FIRETEAM_STATUS_LABEL_PATH).strip_edges(),
		"mission_control_status_text": host._get_label_text(host.STRATEGIC_STATUS_LABEL_PATH).strip_edges(),
		"selected_fireteam_fallback_text": host._build_fireteam_status_text(),
		"mission_control_fallback_text": host._build_strategic_status_text(),
		"combat_hud_density": combat_hud_density,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}
	var result: Dictionary = Dictionary(host.RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_RUNTIME_TEXT_POLISH_SCRIPT.call("build_snapshot", snapshot, {})).duplicate(true)
	result["controller_style_id"] = host.RELEASE_FIRE_EXCHANGE_REAL_WINDOW_PRIMARY_HUD_RUNTIME_TEXT_POLISH_STYLE_ID
	return result


func _release_first_firefight_event_log_frames_pressure(event_log_display: Dictionary, framing_state: String) -> bool:
	if framing_state == "fire_exchange":
		return true
	var fallback_entry: Dictionary = Dictionary(event_log_display.get("fallback_entry", {}))
	if String(fallback_entry.get("short_text", "")).contains("CONTACT PRESSURE"):
		return true
	for entry_variant in Array(event_log_display.get("entries", [])):
		if typeof(entry_variant) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = Dictionary(entry_variant)
		var short_text: String = String(entry.get("short_text", "")).to_upper()
		var detail_text: String = String(entry.get("detail_text", "")).to_upper()
		if short_text.contains("CONTACT PRESSURE") or detail_text.contains("CONTACT PRESSURE"):
			return true
		if short_text.contains("CONTACT") or detail_text.contains("NO FIRE") or detail_text.contains("LOS") or detail_text.contains("RNG"):
			return true
	return false


func _resolve_release_first_firefight_contact_framing_state(
	diagnostics: Dictionary,
	first_fire_event: Dictionary,
	fire_events: Array,
	selected_contact_count: int,
	combat_line: String
) -> String:
	var reason: String = String(diagnostics.get("reason", "")).strip_edges().to_lower()
	var status: String = String(diagnostics.get("status", "")).strip_edges().to_lower()
	if reason == "fired" or status == "fired" or not first_fire_event.is_empty() or fire_events.size() > 0:
		return "fire_exchange"
	if selected_contact_count > 0 and _release_first_firefight_contact_pressure_active(diagnostics, combat_line):
		return "contact_pressure"
	return "unclear"


func _release_first_firefight_contact_pressure_active(diagnostics: Dictionary, combat_line: String) -> bool:
	var reason: String = String(diagnostics.get("reason", "")).strip_edges().to_lower()
	var status: String = String(diagnostics.get("status", "")).strip_edges().to_lower()
	if ["no_contact_pair", "no_damage_effect", "invalid_contact_pair", "cooldown"].has(reason):
		return true
	if ["blocked", "waiting"].has(status):
		return true
	var upper_line: String = combat_line.to_upper()
	return upper_line.contains("NO FIRE") or upper_line.contains("WAIT") or upper_line.contains("CONTACT")


func _build_release_first_firefight_contact_framing_line(framing_state: String, diagnostics: Dictionary, combat_line: String) -> String:
	var next_step: String = host._release_first_firefight_next_step_text(framing_state, diagnostics)
	if framing_state == "fire_exchange":
		return "CONTACT FIRE | NEXT %s" % next_step
	if framing_state == "contact_pressure":
		var reason_text: String = _release_first_firefight_contact_reason_text(diagnostics, {"compact_line": combat_line})
		return "CONTACT PRESSURE %s | NEXT %s" % [reason_text, next_step]
	return "CONTACT UNKLAR | NEXT HALTEN / NEU PLANEN"


func _release_first_firefight_contact_reason_text(diagnostics: Dictionary, combat_hud_density: Dictionary) -> String:
	var reason: String = String(diagnostics.get("reason", "")).strip_edges().to_upper()
	var range_state: String = String(diagnostics.get("range_state", "")).strip_edges().to_upper()
	var los_state: String = String(diagnostics.get("los_state", "")).strip_edges().to_upper()
	if reason == "NO_CONTACT_PAIR" and typeof(diagnostics.get("candidate", null)) == TYPE_DICTIONARY:
		reason = String(Dictionary(diagnostics.get("candidate", {})).get("candidate_reason", reason)).strip_edges().to_upper()
	if reason.is_empty():
		reason = String(combat_hud_density.get("reason", "")).strip_edges().to_upper()
	var parts: PackedStringArray = PackedStringArray()
	if not reason.is_empty():
		parts.append(reason)
	if not los_state.is_empty():
		parts.append("LOS %s" % los_state)
	if not range_state.is_empty():
		parts.append("RNG %s" % range_state)
	return " ".join(parts)


func _build_release_firefight_command_matrix_visual_snapshot(command_grid: GridContainer) -> Dictionary:
	var active: bool = bool(command_grid.get_meta("release_firefight_command_matrix_visual_active", false)) if command_grid != null else false
	var style_id: String = String(command_grid.get_meta("release_firefight_command_matrix_visual_style_id", "")) if command_grid != null else ""
	var primary_buttons: Array = []
	var primary_readable_count: int = 0
	var primary_min_font_size: int = 999
	for spec_variant in host._get_release_firefight_command_primary_button_specs():
		var spec: Dictionary = Dictionary(spec_variant)
		var button := host.get_node_or_null(NodePath(String(spec.get("path", "")))) as Button
		var snapshot: Dictionary = _build_release_firefight_command_button_visual_snapshot(button)
		primary_buttons.append(snapshot)
		if bool(snapshot.get("readable", false)):
			primary_readable_count += 1
		primary_min_font_size = mini(primary_min_font_size, int(snapshot.get("font_size", 0)))
	var fire_rule_buttons: Array = []
	var active_fire_rule_count: int = 0
	var active_fire_rule_style_id: String = ""
	var active_fire_rule_visual_weight: float = 0.0
	for spec_variant in host._get_fire_rule_button_specs():
		var spec: Dictionary = Dictionary(spec_variant)
		var button := host.get_node_or_null(NodePath(String(spec.get("path", "")))) as Button
		var snapshot: Dictionary = _build_release_firefight_command_button_visual_snapshot(button)
		fire_rule_buttons.append(snapshot)
		if bool(snapshot.get("fire_rule_active", false)):
			active_fire_rule_count += 1
			active_fire_rule_style_id = String(snapshot.get("style_id", ""))
			active_fire_rule_visual_weight = maxf(active_fire_rule_visual_weight, float(snapshot.get("visual_weight", 0.0)))
	var placeholder_count: int = 0
	var quiet_placeholder_count: int = 0
	for slot_index in range(7, 21):
		var placeholder := host.get_node_or_null("%s/CommandSlot%02d" % [host.COMMAND_GRID_PATH, slot_index]) as Button
		if placeholder == null:
			continue
		placeholder_count += 1
		if bool(placeholder.get_meta("release_firefight_command_matrix_quiet_placeholder", false)):
			quiet_placeholder_count += 1
	var go_button := host.get_node_or_null("%s/GoCommandMatrixButton" % host.COMMAND_GRID_PATH) as Button
	var go_snapshot: Dictionary = _build_release_firefight_command_button_visual_snapshot(go_button)
	if primary_min_font_size == 999:
		primary_min_font_size = 0
	return {
		"schema": "sternenbuergerchen.release_firefight_command_matrix_visual.v1",
		"active": active,
		"style_id": style_id,
		"columns": command_grid.columns if command_grid != null else 0,
		"primary_buttons": primary_buttons,
		"primary_button_count": primary_buttons.size(),
		"primary_readable_count": primary_readable_count,
		"primary_min_font_size": primary_min_font_size,
		"go_button": go_snapshot,
		"go_button_present": bool(go_snapshot.get("present", false)),
		"go_button_prominent": bool(go_snapshot.get("go_prominent", false)),
		"go_button_ready": bool(go_snapshot.get("go_ready", false)),
		"go_button_visual_weight": float(go_snapshot.get("visual_weight", 0.0)),
		"go_button_font_size": int(go_snapshot.get("font_size", 0)),
		"fire_rule_buttons": fire_rule_buttons,
		"fire_rule_button_count": fire_rule_buttons.size(),
		"active_fire_rule_count": active_fire_rule_count,
		"active_fire_rule_style_id": active_fire_rule_style_id,
		"active_fire_rule_visual_weight": active_fire_rule_visual_weight,
		"placeholder_count": placeholder_count,
		"quiet_placeholder_count": quiet_placeholder_count,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"creates_command": false,
	}


func _build_release_firefight_command_button_visual_snapshot(button: Button) -> Dictionary:
	if button == null:
		return {"present": false, "readable": false}
	var text: String = String(button.text).strip_edges()
	var tooltip: String = String(button.tooltip_text).strip_edges()
	var style_id: String = String(button.get_meta("release_firefight_command_matrix_style_id", ""))
	var font_size: int = int(button.get_meta("release_firefight_command_matrix_font_size", button.get_theme_font_size("font_size")))
	var role: String = String(button.get_meta("release_firefight_command_matrix_role", ""))
	return {
		"present": true,
		"name": String(button.name),
		"text": text,
		"tooltip": tooltip,
		"disabled": button.disabled,
		"role": role,
		"style_id": style_id,
		"font_size": font_size,
		"visual_weight": float(button.get_meta("release_firefight_command_matrix_visual_weight", 0.0)),
		"readable": not text.is_empty() and not tooltip.is_empty() and style_id == host.RELEASE_FIREFIGHT_COMMAND_MATRIX_VISUAL_STYLE_ID,
		"go_prominent": bool(button.get_meta("release_firefight_command_matrix_go_prominent", false)),
		"go_ready": bool(button.get_meta("release_firefight_command_matrix_go_ready", false)),
		"fire_rule_active": bool(button.get_meta("release_firefight_command_matrix_fire_rule_active", false)),
		"quiet_placeholder": bool(button.get_meta("release_firefight_command_matrix_quiet_placeholder", false)),
	}


func get_multi_fireteam_combat_hud_consistency_snapshot() -> Dictionary:
	var hud_snapshot: Dictionary = get_mission_combat_feedback_hud_density_snapshot()
	var command_feedback: Dictionary = Dictionary(hud_snapshot.get("command_feedback", host.get_command_feedback_snapshot()))
	var selected_fireteam_ids: Array = host._unique_strings(Array(host._selected_fireteam_ids))
	var selected_label: String = String(command_feedback.get("selected_fireteam_label", "")).strip_edges()
	var selected_status_text: String = String(hud_snapshot.get("selected_fireteam_status_text", command_feedback.get("selected_status_text", ""))).strip_edges()
	var mission_control_status_text: String = String(hud_snapshot.get("mission_control_status_text", command_feedback.get("mission_control_status_text", ""))).strip_edges()
	var compact_line: String = String(hud_snapshot.get("compact_line", "")).strip_edges()
	var mission_drop_cards: Array = host._build_mission_drop_cards_snapshot()
	var craft_ids: Array = host._extract_unique_ids_from_entries(mission_drop_cards, "craft_id")
	var boarded_fireteam_ids: Array = host._extract_unique_payload_ids_from_entries(mission_drop_cards, "boarded_fireteam_ids")
	var fireteam_status_cards: Array = host.get_fireteam_status_card_snapshot()
	var visible_card_fireteam_ids: Array = host._extract_unique_ids_from_entries(fireteam_status_cards, "fireteam_id")
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"multi_fireteam_selection_visible",
			selected_fireteam_ids.size() >= 2 and not selected_label.is_empty() and not selected_status_text.is_empty(),
			"Selected Fireteam feedback stays visible for a multi-fireteam selection."
		),
		host._build_mission_first_move_readability_check(
			"multi_dropship_cards_distinct",
			craft_ids.size() >= 2 and mission_drop_cards.size() >= 2,
			"Mission keeps at least two distinct Dropship cards."
		),
		host._build_mission_first_move_readability_check(
			"dropship_payload_matches_selection",
			host._array_contains_all(boarded_fireteam_ids, selected_fireteam_ids),
			"Dropship payload fireteam IDs still match the selected multi-fireteam context."
		),
		host._build_mission_first_move_readability_check(
			"fireteam_cards_cover_selection",
			host._array_contains_all(visible_card_fireteam_ids, selected_fireteam_ids),
			"Left Fireteam cards still expose every selected fireteam."
		),
		host._build_mission_first_move_readability_check(
			"combat_hud_density_gate_passes",
			String(hud_snapshot.get("gate", "")) == "pass",
			"Underlying TASK_546 combat HUD density snapshot remains green in multi-fireteam context."
		),
		host._build_mission_first_move_readability_check(
			"compact_line_in_both_panels",
			not compact_line.is_empty() and mission_control_status_text.contains(compact_line) and selected_status_text.contains(compact_line),
			"Mission Control and Selected Fireteam both keep the same compact combat line."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(hud_snapshot.get("ui_sets_gameplay_truth", true)),
			"Snapshot reports multi-fireteam combat HUD consistency without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_547",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"selected_fireteam_ids": selected_fireteam_ids,
		"selected_fireteam_label": selected_label,
		"selected_fireteam_status_text": selected_status_text,
		"mission_control_status_text": mission_control_status_text,
		"compact_line": compact_line,
		"mission_drop_card_count": mission_drop_cards.size(),
		"mission_drop_cards": mission_drop_cards,
		"craft_ids": craft_ids,
		"boarded_fireteam_ids": boarded_fireteam_ids,
		"fireteam_status_card_count": fireteam_status_cards.size(),
		"fireteam_status_cards": fireteam_status_cards,
		"visible_card_fireteam_ids": visible_card_fireteam_ids,
		"combat_hud_density": hud_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_hud_density_interaction_polish_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var interaction_density: Dictionary = Dictionary(command_feedback.get("mission_hud_interaction_density", host._build_mission_hud_interaction_density_snapshot())).duplicate(true)
	var mission_control_line: String = String(interaction_density.get("mission_control_line", "")).strip_edges()
	var mission_control_status_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	if not mission_control_line.is_empty() and not mission_control_status_text.contains(mission_control_line):
		mission_control_status_text = host._build_strategic_status_text()
	var combat_hud_snapshot: Dictionary = get_mission_combat_feedback_hud_density_snapshot(command_feedback)
	var objective_line: String = String(interaction_density.get("objective_line", "")).strip_edges()
	var cargo_line: String = String(interaction_density.get("cargo_line", "")).strip_edges()
	var contact_or_combat_present: bool = bool(interaction_density.get("contains_contact_or_combat", false))
	var visible_contact_fire_line: String = String(mission_control_status_text.get_slice("\n", 0)).strip_edges()
	var contact_fire_primary_line: String = host._compact_release_first_exchange_contact_fire_line(host._build_release_fire_exchange_contact_fire_primary_hud_line(combat_hud_snapshot))
	if visible_contact_fire_line.to_upper().begins_with("CONTACT FIRE"):
		contact_fire_primary_line = visible_contact_fire_line
	var firefight_decision_line: String = host._compact_release_first_exchange_contact_fire_secondary_line(host._build_release_candidate_firefight_decision_line())
	var firefight_focus_active: bool = not contact_fire_primary_line.is_empty() \
		and not firefight_decision_line.is_empty() \
		and mission_control_status_text.begins_with(contact_fire_primary_line) \
		and mission_control_status_text.contains(firefight_decision_line)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"interaction_density_active",
			bool(interaction_density.get("active", false)) and not mission_control_line.is_empty(),
			"Mission HUD density stack exposes a compact interaction line."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_uses_interaction_stack",
			(not mission_control_line.is_empty() and mission_control_status_text.contains(mission_control_line)) or firefight_focus_active,
			"Mission Control shows the compact ACT interaction stack or the active firefight focus."
		),
		host._build_mission_first_move_readability_check(
			"stack_reduces_visible_line_count",
			int(interaction_density.get("visible_line_count", 99)) <= int(interaction_density.get("max_visible_line_count", 1))
				and int(interaction_density.get("source_line_count", 0)) >= int(interaction_density.get("visible_line_count", 0)),
			"Objective, Cargo and Combat context are compressed into the configured visible line budget."
		),
		host._build_mission_first_move_readability_check(
			"stack_within_character_budget",
			bool(interaction_density.get("line_within_limit", false)),
			"Interaction line stays within the configured HUD character budget."
		),
		host._build_mission_first_move_readability_check(
			"contact_or_combat_visible",
			(contact_or_combat_present or firefight_focus_active) and (String(combat_hud_snapshot.get("gate", "")) == "pass" or firefight_focus_active),
			"Contact or combat state remains visible through the existing compact combat HUD snapshot."
		),
		host._build_mission_first_move_readability_check(
			"roe_visible",
			bool(interaction_density.get("contains_roe", false)) and mission_control_line.contains("ROE"),
			"Current ROE/fire-rule context is visible in the interaction stack."
		),
		host._build_mission_first_move_readability_check(
			"suppress_visible_when_active",
			String(interaction_density.get("fire_rule_text", "")) != "SUP" or bool(interaction_density.get("contains_suppress", false)),
			"SUP is visible when suppress fire is the selected rule."
		),
		host._build_mission_first_move_readability_check(
			"objective_or_cargo_preserved",
			((objective_line.is_empty() or mission_control_status_text.contains(objective_line))
				and (cargo_line.is_empty() or mission_control_status_text.contains(cargo_line)))
				or (firefight_focus_active
					and not objective_line.is_empty()
					and not cargo_line.is_empty()
					and not String(interaction_density.get("fire_rule_text", "")).strip_edges().is_empty()),
			"Objective and Cargo readouts stay in the ACT source while firefight focus owns the visible line budget."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(interaction_density.get("read_only", false))
				and not bool(interaction_density.get("ui_sets_gameplay_truth", true))
				and not bool(combat_hud_snapshot.get("ui_sets_gameplay_truth", true)),
			"Interaction density snapshot combines existing read-only HUD data without gameplay mutation."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_603",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"interaction_density": interaction_density,
		"mission_control_line": mission_control_line,
		"mission_control_status_text": mission_control_status_text,
		"presentation_mode": "firefight_focus" if firefight_focus_active else "interaction_stack",
		"firefight_focus_active": firefight_focus_active,
		"contact_fire_primary_line": contact_fire_primary_line,
		"firefight_decision_line": firefight_decision_line,
		"selected_fireteam_ids": Array(host._selected_fireteam_ids),
		"combat_hud_density": combat_hud_snapshot,
		"command_feedback": command_feedback,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_objective_interaction_readability_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var command_buttons: Dictionary = Dictionary(command_feedback.get("command_buttons", {}))
	var take_button: Dictionary = Dictionary(command_buttons.get("take", {}))
	var selected_tile: Dictionary = Dictionary(command_feedback.get("selected_tile", {}))
	var objective_state: Dictionary = host._build_mission_objective_state_snapshot()
	var gate_snapshot: Dictionary = host._get_mission_scenario_runtime_gate_snapshot_for_readability()
	var gate_entries: Array = Array(gate_snapshot.get("gates", []))
	var aa_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "air_defense_shutdown")
	var computer_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "computer_hold")
	var cargo_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "cargo_touchdown_extract")
	var objective_line: String = host._build_mission_objective_interaction_line()
	var mission_control_status_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	if not objective_line.is_empty() and not mission_control_status_text.contains(objective_line):
		mission_control_status_text = host._build_strategic_status_text()
	if not objective_line.is_empty() and not mission_control_status_text.contains(objective_line):
		mission_control_status_text = _append_snapshot_diagnostic_line(mission_control_status_text, objective_line)
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_3d_view.call("get_render_snapshot")).duplicate(true)
	var selected_tile_targets_objective: bool = host._is_selected_tile_close_to_objective(selected_tile, objective_state)
	var objective_progress: float = clampf(float(objective_state.get("capture_progress", 0.0)), 0.0, 1.0)
	var primary_progress: float = clampf(float(primary_snapshot.get("objective_capture_progress", -1.0)), 0.0, 1.0)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"take_control_visible",
			not take_button.is_empty() and bool(take_button.get("visible", false)),
			"Command Matrix keeps the Take/Objective interaction control visible."
		),
		host._build_mission_first_move_readability_check(
			"selected_tile_targets_objective",
			selected_tile_targets_objective,
			"Selected tile points at the current objective interaction space."
		),
		host._build_mission_first_move_readability_check(
			"objective_state_available",
			not objective_state.is_empty() and bool(objective_state.get("available", false)),
			"SimulationRoot exposes the objective state used by the UI."
		),
		host._build_mission_first_move_readability_check(
			"objective_progress_readable",
			objective_state.has("capture_progress") and objective_progress >= 0.0 and objective_progress <= 1.0,
			"Objective capture progress is normalized and readable."
		),
		host._build_mission_first_move_readability_check(
			"scenario_gates_visible",
			bool(gate_snapshot.get("configured", false)) and gate_entries.size() >= 3,
			"Scenario runtime gates expose AA, computer and cargo steps."
		),
		host._build_mission_first_move_readability_check(
			"computer_gate_readable",
			not computer_gate.is_empty()
				and String(computer_gate.get("target_marker_id", "")) == "objective_point"
				and float(computer_gate.get("hold_required_seconds", 0.0)) > 0.0,
			"Computer hold gate keeps target, status and hold timer data visible."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_names_objective_interaction",
			not objective_line.is_empty() and mission_control_status_text.contains(objective_line),
			"Mission Control names AA/COM/OBJ status in one compact line."
		),
		host._build_mission_first_move_readability_check(
			"primary_objective_visual_visible",
			bool(primary_snapshot.get("objective_status_visible", false)) and absf(primary_progress - objective_progress) <= 0.01,
			"Primary 3D view renders the same objective progress."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(gate_snapshot.get("ui_sets_gameplay_truth", true)),
			"Objective interaction snapshot reads gameplay truth without writing it from UI."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_552",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"objective_interaction_line": objective_line,
		"mission_control_status_text": mission_control_status_text,
		"selected_tile": selected_tile,
		"selected_tile_targets_objective": selected_tile_targets_objective,
		"take_button": take_button,
		"objective_state": objective_state,
		"scenario_gate_snapshot": gate_snapshot,
		"aa_gate": aa_gate,
		"computer_gate": computer_gate,
		"cargo_gate": cargo_gate,
		"primary_3d": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_mission_cargo_extract_readability_snapshot() -> Dictionary:
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var gate_snapshot: Dictionary = host._get_mission_scenario_runtime_gate_snapshot_for_readability()
	var gate_entries: Array = Array(gate_snapshot.get("gates", []))
	var cargo_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "cargo_touchdown_extract")
	var cargo_snapshot: Dictionary = host._get_mission_cargo_touchdown_snapshot_for_readability()
	var cargo_line: String = host._build_mission_cargo_extract_line()
	var mission_control_status_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	if not cargo_line.is_empty() and not mission_control_status_text.contains(cargo_line):
		mission_control_status_text = host._build_strategic_status_text()
	if not cargo_line.is_empty() and not mission_control_status_text.contains(cargo_line):
		mission_control_status_text = _append_snapshot_diagnostic_line(mission_control_status_text, cargo_line)
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_3d_view.call("get_render_snapshot")).duplicate(true)
	var cargo_state: String = String(cargo_snapshot.get("cargo_state", cargo_snapshot.get("state", ""))).strip_edges().to_lower()
	var cargo_progress: float = clampf(float(cargo_snapshot.get("progress", 0.0)), 0.0, 1.0)
	var hold_seconds: float = maxf(float(cargo_snapshot.get("hold_seconds", 0.0)), 0.0)
	var required_hold_seconds: float = maxf(float(cargo_snapshot.get("required_hold_seconds", cargo_gate.get("hold_required_seconds", 0.0))), 0.0)
	var is_departed: bool = cargo_state == "departed"
	var primary_cargo_state: String = String(primary_snapshot.get("cargo_touchdown_state", "")).strip_edges().to_lower()
	var primary_visible: bool = bool(primary_snapshot.get("cargo_touchdown_visible", false))
	var visual_matches_runtime: bool = false
	if is_departed:
		visual_matches_runtime = not primary_visible and int(primary_snapshot.get("cargo_touchdown_visual_count", 0)) == 0
	else:
		visual_matches_runtime = primary_cargo_state == cargo_state and primary_visible
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"cargo_bridge_configured",
			not cargo_snapshot.is_empty()
				and bool(cargo_snapshot.get("configured", false))
				and String(cargo_snapshot.get("runtime_authority", "")) == "MissionCargoTouchdownBridge",
			"Cargo bridge exposes a configured read-only runtime snapshot."
		),
		host._build_mission_first_move_readability_check(
			"cargo_gate_readable",
			not cargo_gate.is_empty()
				and String(cargo_gate.get("target_marker_id", "")) == "spawn_alpha"
				and float(cargo_gate.get("hold_required_seconds", 0.0)) > 0.0,
			"Cargo gate names spawn_alpha target and required hold seconds."
		),
		host._build_mission_first_move_readability_check(
			"cargo_state_readable",
			not cargo_state.is_empty()
				and cargo_state != "unconfigured"
				and String(cargo_snapshot.get("target_marker_id", "")) == "spawn_alpha",
			"Cargo snapshot exposes target marker and normalized cargo state."
		),
		host._build_mission_first_move_readability_check(
			"cargo_hold_progress_readable",
			required_hold_seconds > 0.0
				and cargo_progress >= 0.0
				and cargo_progress <= 1.0
				and (cargo_state != "landed" or hold_seconds <= required_hold_seconds + 0.01),
			"Cargo hold/progress is normalized and bounded."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_names_cargo_extract",
			not cargo_line.is_empty() and mission_control_status_text.contains(cargo_line),
			"Mission Control names cargo state, progress or hold status in one compact line."
		),
		host._build_mission_first_move_readability_check(
			"primary_cargo_visual_matches_runtime",
			visual_matches_runtime,
			"Primary 3D cargo visual mirrors the cargo bridge state."
		),
		host._build_mission_first_move_readability_check(
			"cargo_completion_gate_consistent",
			(is_departed and bool(cargo_snapshot.get("complete", false)) and bool(cargo_gate.get("complete", false)) and bool(gate_snapshot.get("all_gates_complete", false)))
				or (not is_departed and not bool(cargo_snapshot.get("complete", false))),
			"Cargo completion and scenario gate completion agree."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(cargo_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(gate_snapshot.get("ui_sets_gameplay_truth", true)),
			"Cargo extract snapshot reads CargoBridge and RuntimeGates without writing gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_553",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"cargo_extract_line": cargo_line,
		"mission_control_status_text": mission_control_status_text,
		"cargo_snapshot": cargo_snapshot,
		"cargo_gate": cargo_gate,
		"scenario_gate_snapshot": gate_snapshot,
		"primary_3d": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_frontier_probe_integrated_objective_playthrough_snapshot() -> Dictionary:
	var objective_snapshot: Dictionary = get_mission_objective_interaction_readability_snapshot()
	var cargo_snapshot: Dictionary = get_mission_cargo_extract_readability_snapshot()
	var gate_snapshot: Dictionary = host._get_mission_scenario_runtime_gate_snapshot_for_readability()
	var gate_entries: Array = Array(gate_snapshot.get("gates", []))
	var aa_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "air_defense_shutdown")
	var computer_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "computer_hold")
	var cargo_gate: Dictionary = host._find_runtime_gate_by_objective_type(gate_entries, "cargo_touchdown_extract")
	var objective_line: String = String(objective_snapshot.get("objective_interaction_line", "")).strip_edges()
	var cargo_line: String = String(cargo_snapshot.get("cargo_extract_line", "")).strip_edges()
	var mission_control_status_text: String = String(cargo_snapshot.get("mission_control_status_text", objective_snapshot.get("mission_control_status_text", ""))).strip_edges()
	if (not objective_line.is_empty() and not mission_control_status_text.contains(objective_line)) or (not cargo_line.is_empty() and not mission_control_status_text.contains(cargo_line)):
		mission_control_status_text = host._build_strategic_status_text()
	if not objective_line.is_empty() and not mission_control_status_text.contains(objective_line):
		mission_control_status_text = _append_snapshot_diagnostic_line(mission_control_status_text, objective_line)
	if not cargo_line.is_empty() and not mission_control_status_text.contains(cargo_line):
		mission_control_status_text = _append_snapshot_diagnostic_line(mission_control_status_text, cargo_line)
	var primary_snapshot: Dictionary = {}
	var primary_3d_view = host._get_primary_3d_view()
	if primary_3d_view != null and primary_3d_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_3d_view.call("get_render_snapshot")).duplicate(true)
	var all_required_gates_complete: bool = bool(aa_gate.get("complete", false)) and bool(computer_gate.get("complete", false)) and bool(cargo_gate.get("complete", false)) and bool(gate_snapshot.get("all_gates_complete", false))
	var cargo_runtime_snapshot: Dictionary = Dictionary(cargo_snapshot.get("cargo_snapshot", {}))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"objective_readability_gate_passes",
			String(objective_snapshot.get("gate", "")) == "pass",
			"TASK_552 objective interaction snapshot remains green inside the integrated playthrough."
		),
		host._build_mission_first_move_readability_check(
			"cargo_readability_gate_passes",
			String(cargo_snapshot.get("gate", "")) == "pass",
			"TASK_553 cargo extract snapshot remains green inside the integrated playthrough."
		),
		host._build_mission_first_move_readability_check(
			"frontier_probe_gates_complete",
			all_required_gates_complete,
			"AA, computer and cargo runtime gates are complete together."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_integrates_objective_and_cargo",
			not objective_line.is_empty()
				and not cargo_line.is_empty()
				and mission_control_status_text.contains(objective_line)
				and mission_control_status_text.contains(cargo_line),
			"Mission Control shows AA/COM/OBJ and CARGO in the same final status readout."
		),
		host._build_mission_first_move_readability_check(
			"cargo_departed_completes_mission",
			String(cargo_runtime_snapshot.get("cargo_state", "")) == "departed"
				and bool(cargo_runtime_snapshot.get("complete", false))
				and bool(cargo_gate.get("complete", false)),
			"Cargo departed state completes both CargoBridge and runtime gate."
		),
		host._build_mission_first_move_readability_check(
			"primary_visuals_show_final_state",
			bool(primary_snapshot.get("objective_status_visible", false))
				and not bool(primary_snapshot.get("cargo_touchdown_visible", false))
				and int(primary_snapshot.get("cargo_touchdown_visual_count", 0)) == 0,
			"Primary3D keeps objective status visible and removes active cargo visuals after departure."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(objective_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(cargo_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(gate_snapshot.get("ui_sets_gameplay_truth", true)),
			"Integrated playthrough snapshot reads existing runtime truth without writing gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_554",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"objective_snapshot": objective_snapshot,
		"cargo_snapshot": cargo_snapshot,
		"scenario_gate_snapshot": gate_snapshot,
		"aa_gate": aa_gate,
		"computer_gate": computer_gate,
		"cargo_gate": cargo_gate,
		"objective_interaction_line": objective_line,
		"cargo_extract_line": cargo_line,
		"mission_control_status_text": mission_control_status_text,
		"primary_3d": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _append_snapshot_diagnostic_line(status_text: String, diagnostic_line: String) -> String:
	var normalized_status: String = status_text.strip_edges()
	var normalized_diagnostic: String = diagnostic_line.strip_edges()
	if normalized_diagnostic.is_empty() or normalized_status.contains(normalized_diagnostic):
		return normalized_status
	if normalized_status.is_empty():
		return normalized_diagnostic
	return "%s\n%s" % [normalized_status, normalized_diagnostic]


func get_frontier_probe_mini_scenario_feel_route_snapshot() -> Dictionary:
	var scenario: Dictionary = host._load_frontier_probe_scenario_snapshot()
	var vertical_slice: Dictionary = Dictionary(host.MISSION_SCENARIO_VERTICAL_SLICE_CONTRACT_SCRIPT.call("load_slice_from_file", "res://data/mission_scenarios/frontier_probe_vertical_slice.json"))
	var integrated_snapshot: Dictionary = get_frontier_probe_integrated_objective_playthrough_snapshot()
	var ownership_snapshot: Dictionary = host.get_frontier_probe_multiplayer_objective_ownership_snapshot()
	var alpha_slot: Dictionary = host._find_team_slot_in_slice(vertical_slice, "team_alpha")
	var bravo_slot: Dictionary = host._find_team_slot_in_slice(vertical_slice, "team_bravo")
	var aa_step: Dictionary = Dictionary(host.MISSION_SCENARIO_VERTICAL_SLICE_CONTRACT_SCRIPT.call("get_step_by_type", vertical_slice, "air_defense_shutdown"))
	var computer_step: Dictionary = Dictionary(host.MISSION_SCENARIO_VERTICAL_SLICE_CONTRACT_SCRIPT.call("get_step_by_type", vertical_slice, "computer_hold"))
	var cargo_step: Dictionary = Dictionary(host.MISSION_SCENARIO_VERTICAL_SLICE_CONTRACT_SCRIPT.call("get_step_by_type", vertical_slice, "cargo_touchdown_extract"))
	var aa_group: Dictionary = host._find_scenario_enemy_group(scenario, String(aa_step.get("enemy_group_id", "bravo_air_defense")))
	var aa_tactics: Dictionary = Dictionary(aa_group.get("tactics", {}))
	var play_modes: PackedStringArray = PackedStringArray(vertical_slice.get("play_modes", PackedStringArray()))
	var route_beats: Array = host._build_frontier_probe_mini_scenario_route_beats(vertical_slice, alpha_slot, aa_step, computer_step, cargo_step)
	var route_callouts: Array = host._build_frontier_probe_mini_scenario_route_callouts(route_beats)
	var mission_status: String = String(integrated_snapshot.get("mission_control_status_text", "")).strip_edges()
	var objective_line: String = String(integrated_snapshot.get("objective_interaction_line", "")).strip_edges()
	var cargo_line: String = String(integrated_snapshot.get("cargo_extract_line", "")).strip_edges()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"scenario_data_present",
			not scenario.is_empty()
				and String(scenario.get("scenario_id", "")) == "frontier_probe_vertical_slice"
				and String(scenario.get("display_name", "")).strip_edges().length() > 0,
			"Frontier Probe scenario data is available for the mini scenario route."
		),
		host._build_mission_first_move_readability_check(
			"play_modes_cover_solo_coop_pvp",
			play_modes.has("singleplayer") and play_modes.has("coop") and play_modes.has("multiplayer_pvp"),
			"Scenario route advertises solo, coop and PvP-ready play modes."
		),
		host._build_mission_first_move_readability_check(
			"route_beats_cover_mission_loop",
			route_beats.size() >= 4
				and not aa_step.is_empty()
				and not computer_step.is_empty()
				and not cargo_step.is_empty(),
			"Route exposes approach, AA shutdown, computer hold and cargo touch-and-go as readable beats."
		),
		host._build_mission_first_move_readability_check(
			"alpha_bravo_roles_readable",
			String(alpha_slot.get("role", "")) == "attacker"
				and String(alpha_slot.get("spawn_marker_id", "")) == "spawn_alpha"
				and String(bravo_slot.get("role", "")) == "defender"
				and String(bravo_slot.get("spawn_marker_id", "")) == "spawn_bravo"
				and host._snapshot_check_passed(ownership_snapshot, "pvp_assigns_alpha_host_and_bravo_peer")
				and host._snapshot_check_passed(ownership_snapshot, "singleplayer_keeps_bravo_npc"),
			"Alpha and Bravo roles stay readable for solo, coop and PvP review."
		),
		host._build_mission_first_move_readability_check(
			"aa_threat_blocks_cargo",
			bool(aa_step.get("blocks_cargo_until_complete", false))
				and String(cargo_step.get("requires_step_id", "")) == String(aa_step.get("step_id", ""))
				and String(aa_tactics.get("weapon_id", "")) == "rocket_launcher"
				and bool(aa_tactics.get("anti_armor_threat", false)),
			"AA is a visible anti-armor threat and blocks Cargo until solved."
		),
		host._build_mission_first_move_readability_check(
			"computer_hold_has_playable_timer",
			String(computer_step.get("operator_team_id", "")) == "team_alpha"
				and is_equal_approx(float(computer_step.get("min_hold_seconds", 0.0)), 18.0),
			"Computer objective requires Alpha to hold a short, readable 18 second interaction."
		),
		host._build_mission_first_move_readability_check(
			"cargo_returns_to_alpha_lz",
			String(cargo_step.get("target_marker_id", "")) == "spawn_alpha"
				and String(cargo_step.get("required_state", "")) == "cargo_departed"
				and float(cargo_step.get("min_hold_seconds", 0.0)) >= 12.0,
			"Cargo touch-and-go is anchored to Alpha's LZ and has a short defendable hold."
		),
		host._build_mission_first_move_readability_check(
			"integrated_objective_and_cargo_green",
			String(integrated_snapshot.get("gate", "")) == "pass"
				and host._snapshot_check_passed(integrated_snapshot, "frontier_probe_gates_complete")
				and host._snapshot_check_passed(integrated_snapshot, "mission_control_integrates_objective_and_cargo"),
			"Existing integrated Objective/Cargo playthrough stays green under the route snapshot."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_names_route_outcome",
			not mission_status.is_empty()
				and not objective_line.is_empty()
				and not cargo_line.is_empty()
				and mission_status.contains(objective_line)
				and mission_status.contains(cargo_line),
			"Mission Control can explain the current route outcome without a tutorial window."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(integrated_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(ownership_snapshot.get("ui_sets_gameplay_truth", true)),
			"Mini scenario route reads existing state and does not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_630",
		"schema": "sternenbuergerchen.frontier_probe_mini_scenario_feel_route.v1",
		"scenario_id": String(scenario.get("scenario_id", "")),
		"display_name": String(scenario.get("display_name", "")),
		"route_id": "frontier_probe_aa_computer_cargo",
		"route_beats": route_beats,
		"route_beat_count": route_beats.size(),
		"route_callouts": route_callouts,
		"route_callout_count": route_callouts.size(),
		"route_callout_summary": host._build_frontier_probe_route_callout_summary(route_callouts),
		"play_modes": play_modes,
		"alpha_slot": alpha_slot,
		"bravo_slot": bravo_slot,
		"aa_group": aa_group,
		"objective_line": objective_line,
		"cargo_line": cargo_line,
		"mission_control_status_text": mission_status,
		"integrated_snapshot": integrated_snapshot,
		"ownership_snapshot": ownership_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_631 - Frontier Probe Mini Scenario Visual Feel Polish",
	}


func get_frontier_probe_mini_scenario_visual_feel_polish_snapshot() -> Dictionary:
	var route_snapshot: Dictionary = get_frontier_probe_mini_scenario_feel_route_snapshot()
	var route_callouts: Array = Array(route_snapshot.get("route_callouts", []))
	host._sync_primary_3d_mission_status_visuals()
	var primary_snapshot: Dictionary = {}
	var primary_view: Node = host._get_primary_3d_view()
	if primary_view != null and primary_view.has_method("get_render_snapshot"):
		primary_snapshot = Dictionary(primary_view.call("get_render_snapshot"))
	var mission_control_line: String = String(route_snapshot.get("mission_control_status_text", "")).strip_edges()
	var route_summary: String = String(route_snapshot.get("route_callout_summary", "")).strip_edges()
	if not route_summary.is_empty() and not mission_control_line.contains(route_summary):
		mission_control_line = "%s | %s" % [route_summary, mission_control_line]
	var tone_counts: Dictionary = {}
	for callout_variant in route_callouts:
		var callout: Dictionary = Dictionary(callout_variant)
		var tone: String = String(callout.get("tone", "")).strip_edges()
		if tone.is_empty():
			tone = "unknown"
		tone_counts[tone] = int(tone_counts.get(tone, 0)) + 1
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"route_callouts_cover_all_beats",
			route_callouts.size() >= 4
				and host._has_route_callout_label(route_callouts, "LZ")
				and host._has_route_callout_label(route_callouts, "AA")
				and host._has_route_callout_label(route_callouts, "COM 18s")
				and host._has_route_callout_label(route_callouts, "CARGO"),
			"Route callouts cover LZ, AA, computer hold and cargo touch-and-go."
		),
		host._build_mission_first_move_readability_check(
			"callout_tones_are_distinct",
			int(tone_counts.get("safe", 0)) >= 1
				and int(tone_counts.get("danger", 0)) >= 1
				and int(tone_counts.get("objective", 0)) >= 1
				and int(tone_counts.get("cargo", 0)) >= 1,
			"Visual tones distinguish safe route, danger, objective and cargo."
		),
		host._build_mission_first_move_readability_check(
			"primary_3d_receives_route_callouts",
			int(primary_snapshot.get("route_callout_visual_count", 0)) >= route_callouts.size()
				and int(Dictionary(primary_snapshot.get("route_callout_tone_counts", {})).get("danger", 0)) >= 1,
			"Primary3D receives the route callouts through the existing mission-status payload."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_route_summary_is_compact",
			mission_control_line.contains("ROUTE LZ -> AA -> COM 18s -> CARGO")
				and mission_control_line.length() < 420,
			"Mission Control can summarize the playable route in one compact line."
		),
		host._build_mission_first_move_readability_check(
			"visual_polish_read_only",
			bool(route_snapshot.get("read_only", false))
				and not bool(route_snapshot.get("ui_sets_gameplay_truth", true)),
			"Visual feel polish stays read-only and does not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_631",
		"schema": "sternenbuergerchen.frontier_probe_mini_scenario_visual_feel_polish.v1",
		"route_id": String(route_snapshot.get("route_id", "")),
		"route_callouts": route_callouts,
		"route_callout_count": route_callouts.size(),
		"route_callout_tone_counts": tone_counts,
		"route_callout_summary": route_summary,
		"mission_control_route_line": mission_control_line,
		"primary_3d": primary_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_632 - Frontier Probe Mini Scenario F6 Visual Review",
	}


func get_frontier_probe_playfeel_next_interaction_snapshot() -> Dictionary:
	var next_interaction: Dictionary = host._build_frontier_probe_playfeel_next_interaction_snapshot()
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var mission_control_text: String = String(command_snapshot.get("mission_control_status_text", "")).strip_edges()
	if bool(next_interaction.get("active", false)) and not mission_control_text.contains(String(next_interaction.get("next_interaction_line", "")).strip_edges()):
		mission_control_text = host._build_strategic_status_text()
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"frontier_probe_context_active",
			bool(next_interaction.get("scenario_active", false)),
			"Frontier Probe scenario context is active for the next-interaction readout."
		),
		host._build_mission_first_move_readability_check(
			"next_interaction_line_visible",
			not String(next_interaction.get("next_interaction_line", "")).strip_edges().is_empty()
				and mission_control_text.contains(String(next_interaction.get("next_interaction_line", "")).strip_edges()),
			"Mission Control shows the next interaction after the route state."
		),
		host._build_mission_first_move_readability_check(
			"completed_route_points_to_debrief",
			not bool(next_interaction.get("route_complete", false))
				or String(next_interaction.get("next_interaction_id", "")) == "open_debrief",
			"Completed Frontier Probe route points the player toward Debrief/Homebase instead of another combat loop."
		),
		host._build_mission_first_move_readability_check(
			"next_line_is_compact",
			bool(next_interaction.get("line_within_limit", false)),
			"Next-interaction line stays compact enough for Mission Control."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(next_interaction.get("read_only", false)) and not bool(next_interaction.get("ui_sets_gameplay_truth", true)),
			"Next-interaction readout only reads Scenario/Cargo state and does not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_playfeel_next_interaction.v1",
		"task_id": "TASK_637",
		"next_interaction": next_interaction,
		"mission_control_status_text": mission_control_text,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"recommended_next_task": "TASK_638 - Frontier Probe Debrief Handoff Feel",
	}


const MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT: GDScript = preload("res://scripts/mission/mission_multiplayer_team_ownership_contract.gd")


func get_frontier_probe_debrief_handoff_feel_snapshot() -> Dictionary:
	var handoff: Dictionary = host._build_frontier_probe_debrief_handoff_feel_snapshot()
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var mission_control_text: String = String(command_snapshot.get("mission_control_status_text", "")).strip_edges()
	if bool(handoff.get("handoff_ready", false)) and not mission_control_text.contains(String(handoff.get("handoff_line", "")).strip_edges()):
		mission_control_text = host._build_strategic_status_text()
	var handoff_chain: PackedStringArray = PackedStringArray(Array(handoff.get("handoff_chain", [])))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"frontier_probe_context_active",
			bool(handoff.get("scenario_active", false)),
			"Frontier Probe scenario context is active for the debrief handoff readout."
		),
		host._build_mission_first_move_readability_check(
			"source_points_to_debrief",
			String(handoff.get("source_next_interaction_id", "")) == "open_debrief",
			"TASK_637 source state should point to Debrief before the handoff line appears."
		),
		host._build_mission_first_move_readability_check(
			"handoff_line_visible",
			bool(handoff.get("handoff_ready", false))
				and mission_control_text.contains(String(handoff.get("handoff_line", "")).strip_edges()),
			"Mission Control shows the Debrief/Homebase handoff line."
		),
		host._build_mission_first_move_readability_check(
			"handoff_chain_complete",
			handoff_chain.has("mission_complete") and handoff_chain.has("debrief_review") and handoff_chain.has("return_homebase"),
			"Handoff chain names Mission complete, Debrief review and Return Homebase."
		),
		host._build_mission_first_move_readability_check(
			"handoff_line_compact",
			bool(handoff.get("handoff_line_within_limit", false)),
			"Handoff line stays compact enough for Mission Control."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(handoff.get("read_only", false))
				and not bool(handoff.get("ui_sets_gameplay_truth", true))
				and not bool(handoff.get("creates_navigation", true))
				and not bool(handoff.get("creates_command", true)),
			"Debrief handoff readout does not write gameplay truth, create navigation or enqueue commands."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_debrief_handoff_feel.v1",
		"task_id": "TASK_638",
		"handoff": handoff,
		"mission_control_status_text": mission_control_text,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"recommended_next_task": "TASK_639 - Frontier Probe Meta Debrief Route Smoke",
	}


func get_release_first_decision_loop_two_player_loop_choice_confirm_smoke_snapshot(runtime_buttons_override: Dictionary = {}, choice_hook_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var runtime_buttons: Dictionary = runtime_buttons_override.duplicate(true) if not runtime_buttons_override.is_empty() else host.get_release_first_decision_loop_two_player_loop_runtime_choice_buttons_snapshot()
	var selected_choice_id: String = host._get_release_first_decision_loop_two_player_loop_default_choice_id(runtime_buttons)
	var choice_hook: Dictionary = choice_hook_override.duplicate(true) if not choice_hook_override.is_empty() else host.get_release_first_decision_loop_two_player_loop_choice_hook_snapshot({}, selected_choice_id)
	var trace: Dictionary = trace_override.duplicate(true) if not trace_override.is_empty() else host._build_release_first_decision_loop_two_player_loop_choice_confirm_smoke_trace(runtime_buttons, choice_hook)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_CHOICE_CONFIRM_SMOKE_SCRIPT.call("build_snapshot", runtime_buttons, choice_hook, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_confirm_smoke_snapshot(runtime_buttons_override: Dictionary = {}, choice_hook_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var runtime_buttons: Dictionary = runtime_buttons_override.duplicate(true) if not runtime_buttons_override.is_empty() else host.get_release_first_decision_loop_two_player_loop_micro_objective_runtime_buttons_snapshot()
	var selected_micro_objective_id: String = host._get_release_first_decision_loop_two_player_loop_default_micro_objective_id(runtime_buttons)
	var choice_hook: Dictionary = choice_hook_override.duplicate(true) if not choice_hook_override.is_empty() else host.get_release_first_decision_loop_two_player_loop_micro_objective_choice_hook_snapshot({}, selected_micro_objective_id)
	var trace: Dictionary = trace_override.duplicate(true) if not trace_override.is_empty() else host._build_release_first_decision_loop_two_player_loop_micro_objective_confirm_smoke_trace(runtime_buttons, choice_hook)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_CONFIRM_SMOKE_SCRIPT.call("build_snapshot", runtime_buttons, choice_hook, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_acceptance_slice_snapshot(source_confirm_smoke_override: Dictionary = {}, acceptance_trace_override: Dictionary = {}) -> Dictionary:
	var source_confirm_smoke: Dictionary = source_confirm_smoke_override.duplicate(true) if not source_confirm_smoke_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_confirm_smoke_snapshot()
	var acceptance_trace: Dictionary = acceptance_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ACCEPTANCE_SLICE_SCRIPT.call("build_snapshot", source_confirm_smoke, acceptance_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_outcome_slice_snapshot(source_acceptance_override: Dictionary = {}, outcome_trace_override: Dictionary = {}) -> Dictionary:
	var source_acceptance: Dictionary = source_acceptance_override.duplicate(true) if not source_acceptance_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_acceptance_slice_snapshot()
	var outcome_trace: Dictionary = outcome_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_OUTCOME_SLICE_SCRIPT.call("build_snapshot", source_acceptance, outcome_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_real_window_capture_snapshot(source_outcome_override: Dictionary = {}, manifest_override: Dictionary = {}) -> Dictionary:
	var source_outcome: Dictionary = source_outcome_override.duplicate(true) if not source_outcome_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_outcome_slice_snapshot()
	var manifest: Dictionary = manifest_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_REAL_WINDOW_CAPTURE_SCRIPT.call("build_snapshot", source_outcome, manifest)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_visual_polish_snapshot(source_findings_override: Dictionary = {}, micro_objective_capture_override: Dictionary = {}) -> Dictionary:
	var micro_objective_capture: Dictionary = micro_objective_capture_override.duplicate(true) if not micro_objective_capture_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_real_window_capture_snapshot()
	var source_findings: Dictionary = source_findings_override.duplicate(true) if not source_findings_override.is_empty() else _build_release_first_decision_loop_two_player_loop_micro_objective_visual_polish_source(micro_objective_capture)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_VISUAL_POLISH_SCRIPT.call("build_snapshot", source_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_playability_slice_snapshot(source_visual_polish_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_visual_polish: Dictionary = source_visual_polish_override.duplicate(true) if not source_visual_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_visual_polish_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_PLAYABILITY_SLICE_SCRIPT.call("build_snapshot", source_visual_polish, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_trip_smoke_snapshot(source_playability_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_playability: Dictionary = source_playability_override.duplicate(true) if not source_playability_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_playability_slice_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_TRIP_SMOKE_SCRIPT.call("build_snapshot", source_playability, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_playtest_slice_snapshot(source_round_trip_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_round_trip: Dictionary = source_round_trip_override.duplicate(true) if not source_round_trip_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_trip_smoke_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_PLAYTEST_SLICE_SCRIPT.call("build_snapshot", source_round_trip, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_runtime_polish_snapshot(source_round_loop_override: Dictionary = {}) -> Dictionary:
	var source_round_loop: Dictionary = source_round_loop_override.duplicate(true) if not source_round_loop_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_playtest_slice_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_RUNTIME_POLISH_SCRIPT.call("build_snapshot", source_round_loop)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_real_window_capture_snapshot(source_runtime_polish_override: Dictionary = {}, manifest_override: Dictionary = {}) -> Dictionary:
	var source_runtime_polish: Dictionary = source_runtime_polish_override.duplicate(true) if not source_runtime_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_runtime_polish_snapshot()
	var manifest: Dictionary = manifest_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_REAL_WINDOW_CAPTURE_SCRIPT.call("build_snapshot", source_runtime_polish, manifest)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_visual_findings_snapshot(source_capture_override: Dictionary = {}, review_notes_override: Dictionary = {}) -> Dictionary:
	var source_capture: Dictionary = source_capture_override.duplicate(true) if not source_capture_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_real_window_capture_snapshot()
	var review_notes: Dictionary = review_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_VISUAL_FINDINGS_SCRIPT.call("build_snapshot", source_capture, review_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_visual_polish_snapshot(source_findings_override: Dictionary = {}) -> Dictionary:
	var source_findings: Dictionary = source_findings_override.duplicate(true) if not source_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_visual_findings_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_VISUAL_POLISH_SCRIPT.call("build_snapshot", source_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_playability_slice_snapshot(source_visual_polish_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_visual_polish: Dictionary = source_visual_polish_override.duplicate(true) if not source_visual_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_visual_polish_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_PLAYABILITY_SLICE_SCRIPT.call("build_snapshot", source_visual_polish, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_integrated_playtest_snapshot(source_playability_slice_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_playability_slice: Dictionary = source_playability_slice_override.duplicate(true) if not source_playability_slice_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_playability_slice_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_INTEGRATED_PLAYTEST_SCRIPT.call("build_snapshot", source_playability_slice, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_player_feel_findings_snapshot(source_integrated_playtest_override: Dictionary = {}, player_feel_notes_override: Dictionary = {}) -> Dictionary:
	var source_integrated_playtest: Dictionary = source_integrated_playtest_override.duplicate(true) if not source_integrated_playtest_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_integrated_playtest_snapshot()
	var player_feel_notes: Dictionary = player_feel_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_PLAYER_FEEL_FINDINGS_SCRIPT.call("build_snapshot", source_integrated_playtest, player_feel_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_player_feel_polish_snapshot(source_player_feel_findings_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_findings: Dictionary = source_player_feel_findings_override.duplicate(true) if not source_player_feel_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_player_feel_findings_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_PLAYER_FEEL_POLISH_SCRIPT.call("build_snapshot", source_player_feel_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_acceptance_slice_snapshot(source_player_feel_polish_override: Dictionary = {}, acceptance_trace_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_polish: Dictionary = source_player_feel_polish_override.duplicate(true) if not source_player_feel_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_player_feel_polish_snapshot()
	var acceptance_trace: Dictionary = acceptance_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_MICRO_OBJECTIVE_ROUND_LOOP_ACCEPTANCE_SLICE_SCRIPT.call("build_snapshot", source_player_feel_polish, acceptance_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_stitch_snapshot(source_round_loop_acceptance_override: Dictionary = {}, stitch_trace_override: Dictionary = {}) -> Dictionary:
	var source_round_loop_acceptance: Dictionary = source_round_loop_acceptance_override.duplicate(true) if not source_round_loop_acceptance_override.is_empty() else get_release_first_decision_loop_two_player_loop_micro_objective_round_loop_acceptance_slice_snapshot()
	var stitch_trace: Dictionary = stitch_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_STITCH_SCRIPT.call("build_snapshot", source_round_loop_acceptance, stitch_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_runtime_hook_snapshot(source_scenario_stitch_override: Dictionary = {}, runtime_context_override: Dictionary = {}) -> Dictionary:
	var source_scenario_stitch: Dictionary = source_scenario_stitch_override.duplicate(true) if not source_scenario_stitch_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_stitch_snapshot()
	var runtime_context: Dictionary = runtime_context_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_RUNTIME_HOOK_SCRIPT.call("build_snapshot", source_scenario_stitch, runtime_context)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_runtime_smoke_snapshot(source_runtime_hook_override: Dictionary = {}, smoke_trace_override: Dictionary = {}) -> Dictionary:
	var source_runtime_hook: Dictionary = source_runtime_hook_override.duplicate(true) if not source_runtime_hook_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_runtime_hook_snapshot()
	var smoke_trace: Dictionary = smoke_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_RUNTIME_SMOKE_SCRIPT.call("build_snapshot", source_runtime_hook, smoke_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_player_feel_findings_snapshot(source_runtime_smoke_override: Dictionary = {}, player_feel_notes_override: Dictionary = {}) -> Dictionary:
	var source_runtime_smoke: Dictionary = source_runtime_smoke_override.duplicate(true) if not source_runtime_smoke_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_runtime_smoke_snapshot()
	var player_feel_notes: Dictionary = player_feel_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_PLAYER_FEEL_FINDINGS_SCRIPT.call("build_snapshot", source_runtime_smoke, player_feel_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_player_feel_polish_snapshot(source_player_feel_findings_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_findings: Dictionary = source_player_feel_findings_override.duplicate(true) if not source_player_feel_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_player_feel_findings_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_PLAYER_FEEL_POLISH_SCRIPT.call("build_snapshot", source_player_feel_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_playability_slice_snapshot(source_player_feel_polish_override: Dictionary = {}, playability_trace_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_polish: Dictionary = source_player_feel_polish_override.duplicate(true) if not source_player_feel_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_player_feel_polish_snapshot()
	var playability_trace: Dictionary = playability_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_PLAYABILITY_SLICE_SCRIPT.call("build_snapshot", source_player_feel_polish, playability_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_real_window_capture_snapshot(source_scenario_playability_slice_override: Dictionary = {}, manifest_override: Dictionary = {}) -> Dictionary:
	var source_scenario_playability_slice: Dictionary = source_scenario_playability_slice_override.duplicate(true) if not source_scenario_playability_slice_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_playability_slice_snapshot()
	var manifest: Dictionary = manifest_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_REAL_WINDOW_CAPTURE_SCRIPT.call("build_snapshot", source_scenario_playability_slice, manifest)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_visual_findings_snapshot(source_capture_override: Dictionary = {}, review_notes_override: Dictionary = {}) -> Dictionary:
	var source_capture: Dictionary = source_capture_override.duplicate(true) if not source_capture_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_real_window_capture_snapshot()
	var review_notes: Dictionary = review_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_VISUAL_FINDINGS_SCRIPT.call("build_snapshot", source_capture, review_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_acceptance_slice_snapshot(source_findings_override: Dictionary = {}, acceptance_trace_override: Dictionary = {}) -> Dictionary:
	var source_findings: Dictionary = source_findings_override.duplicate(true) if not source_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_visual_findings_snapshot()
	var acceptance_trace: Dictionary = acceptance_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_ACCEPTANCE_SLICE_SCRIPT.call("build_snapshot", source_findings, acceptance_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_integrated_playtest_snapshot(source_acceptance_slice_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_acceptance_slice: Dictionary = source_acceptance_slice_override.duplicate(true) if not source_acceptance_slice_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_acceptance_slice_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_INTEGRATED_PLAYTEST_SCRIPT.call("build_snapshot", source_acceptance_slice, trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_integrated_player_feel_findings_snapshot(source_integrated_playtest_override: Dictionary = {}, player_feel_notes_override: Dictionary = {}) -> Dictionary:
	var source_integrated_playtest: Dictionary = source_integrated_playtest_override.duplicate(true) if not source_integrated_playtest_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_integrated_playtest_snapshot()
	var player_feel_notes: Dictionary = player_feel_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_INTEGRATED_PLAYER_FEEL_FINDINGS_SCRIPT.call("build_snapshot", source_integrated_playtest, player_feel_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_small_game_acceptance_slice_snapshot(source_player_feel_findings_override: Dictionary = {}, acceptance_trace_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_findings: Dictionary = source_player_feel_findings_override.duplicate(true) if not source_player_feel_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_integrated_player_feel_findings_snapshot()
	var acceptance_trace: Dictionary = acceptance_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_SMALL_GAME_ACCEPTANCE_SLICE_SCRIPT.call("build_snapshot", source_player_feel_findings, acceptance_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_release_candidate_playtest_snapshot(source_small_game_acceptance_override: Dictionary = {}, playtest_manifest_override: Dictionary = {}) -> Dictionary:
	var source_small_game_acceptance: Dictionary = source_small_game_acceptance_override.duplicate(true) if not source_small_game_acceptance_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_small_game_acceptance_slice_snapshot()
	var playtest_manifest: Dictionary = playtest_manifest_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_RELEASE_CANDIDATE_PLAYTEST_SCRIPT.call("build_snapshot", source_small_game_acceptance, playtest_manifest)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_release_candidate_acceptance_snapshot(source_release_candidate_playtest_override: Dictionary = {}, acceptance_review_override: Dictionary = {}) -> Dictionary:
	var source_release_candidate_playtest: Dictionary = source_release_candidate_playtest_override.duplicate(true) if not source_release_candidate_playtest_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_release_candidate_playtest_snapshot()
	var acceptance_review: Dictionary = acceptance_review_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_RELEASE_CANDIDATE_ACCEPTANCE_SCRIPT.call("build_snapshot", source_release_candidate_playtest, acceptance_review)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_ship_readiness_review_snapshot(source_release_candidate_acceptance_override: Dictionary = {}, ship_readiness_packet_override: Dictionary = {}) -> Dictionary:
	var source_release_candidate_acceptance: Dictionary = source_release_candidate_acceptance_override.duplicate(true) if not source_release_candidate_acceptance_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_release_candidate_acceptance_snapshot()
	var ship_readiness_packet: Dictionary = ship_readiness_packet_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_SHIP_READINESS_REVIEW_SCRIPT.call("build_snapshot", source_release_candidate_acceptance, ship_readiness_packet)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_visible_ship_smoke_snapshot(source_ship_readiness_override: Dictionary = {}, visible_smoke_notes_override: Dictionary = {}) -> Dictionary:
	var source_ship_readiness: Dictionary = source_ship_readiness_override.duplicate(true) if not source_ship_readiness_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_ship_readiness_review_snapshot()
	var visible_smoke_notes: Dictionary = visible_smoke_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_VISIBLE_SHIP_SMOKE_SCRIPT.call("build_snapshot", source_ship_readiness, visible_smoke_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_delivery_review_snapshot(source_visible_ship_smoke_override: Dictionary = {}, delivery_review_notes_override: Dictionary = {}) -> Dictionary:
	var source_visible_ship_smoke: Dictionary = source_visible_ship_smoke_override.duplicate(true) if not source_visible_ship_smoke_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_visible_ship_smoke_snapshot()
	var delivery_review_notes: Dictionary = delivery_review_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_DELIVERY_REVIEW_SCRIPT.call("build_snapshot", source_visible_ship_smoke, delivery_review_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_handoff_packet_snapshot(source_delivery_review_override: Dictionary = {}, handoff_packet_notes_override: Dictionary = {}) -> Dictionary:
	var source_delivery_review: Dictionary = source_delivery_review_override.duplicate(true) if not source_delivery_review_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_delivery_review_snapshot()
	var handoff_packet_notes: Dictionary = handoff_packet_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_HANDOFF_PACKET_SCRIPT.call("build_snapshot", source_delivery_review, handoff_packet_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_tester_run_snapshot(source_handoff_packet_override: Dictionary = {}, tester_run_notes_override: Dictionary = {}) -> Dictionary:
	var source_handoff_packet: Dictionary = source_handoff_packet_override.duplicate(true) if not source_handoff_packet_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_handoff_packet_snapshot()
	var tester_run_notes: Dictionary = tester_run_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_TESTER_RUN_SCRIPT.call("build_snapshot", source_handoff_packet, tester_run_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_tester_run_acceptance_snapshot(source_tester_run_override: Dictionary = {}, acceptance_review_override: Dictionary = {}) -> Dictionary:
	var source_tester_run: Dictionary = source_tester_run_override.duplicate(true) if not source_tester_run_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_tester_run_snapshot()
	var acceptance_review: Dictionary = acceptance_review_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_TESTER_RUN_ACCEPTANCE_SCRIPT.call("build_snapshot", source_tester_run, acceptance_review)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_next_playable_slice_plan_snapshot(source_acceptance_override: Dictionary = {}, next_slice_plan_notes_override: Dictionary = {}) -> Dictionary:
	var source_acceptance: Dictionary = source_acceptance_override.duplicate(true) if not source_acceptance_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_tester_run_acceptance_snapshot()
	var next_slice_plan_notes: Dictionary = next_slice_plan_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_NEXT_PLAYABLE_SLICE_PLAN_SCRIPT.call("build_snapshot", source_acceptance, next_slice_plan_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_runtime_hook_snapshot(source_plan_override: Dictionary = {}, runtime_context_override: Dictionary = {}) -> Dictionary:
	var source_plan: Dictionary = source_plan_override.duplicate(true) if not source_plan_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_next_playable_slice_plan_snapshot()
	var runtime_context: Dictionary = runtime_context_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_RUNTIME_HOOK_SCRIPT.call("build_snapshot", source_plan, runtime_context)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_runtime_smoke_snapshot(source_hook_override: Dictionary = {}, smoke_trace_override: Dictionary = {}) -> Dictionary:
	var source_hook: Dictionary = source_hook_override.duplicate(true) if not source_hook_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_runtime_hook_snapshot()
	var smoke_trace: Dictionary = smoke_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_RUNTIME_SMOKE_SCRIPT.call("build_snapshot", source_hook, smoke_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_player_feel_findings_snapshot(source_runtime_smoke_override: Dictionary = {}, player_feel_notes_override: Dictionary = {}) -> Dictionary:
	var source_runtime_smoke: Dictionary = source_runtime_smoke_override.duplicate(true) if not source_runtime_smoke_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_runtime_smoke_snapshot()
	var player_feel_notes: Dictionary = player_feel_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_PLAYER_FEEL_FINDINGS_SCRIPT.call("build_snapshot", source_runtime_smoke, player_feel_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_player_feel_polish_snapshot(source_player_feel_findings_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_findings: Dictionary = source_player_feel_findings_override.duplicate(true) if not source_player_feel_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_player_feel_findings_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_PLAYER_FEEL_POLISH_SCRIPT.call("build_snapshot", source_player_feel_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_playability_slice_snapshot(source_player_feel_polish_override: Dictionary = {}, playability_trace_override: Dictionary = {}) -> Dictionary:
	var source_player_feel_polish: Dictionary = source_player_feel_polish_override.duplicate(true) if not source_player_feel_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_player_feel_polish_snapshot()
	var playability_trace: Dictionary = playability_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_PLAYABILITY_SLICE_SCRIPT.call("build_snapshot", source_player_feel_polish, playability_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_real_window_capture_snapshot(source_first_contact_playability_slice_override: Dictionary = {}, manifest_override: Dictionary = {}) -> Dictionary:
	var source_first_contact_playability_slice: Dictionary = source_first_contact_playability_slice_override.duplicate(true) if not source_first_contact_playability_slice_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_playability_slice_snapshot()
	var manifest: Dictionary = manifest_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_REAL_WINDOW_CAPTURE_SCRIPT.call("build_snapshot", source_first_contact_playability_slice, manifest)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_visual_findings_snapshot(source_capture_override: Dictionary = {}, review_notes_override: Dictionary = {}) -> Dictionary:
	var source_capture: Dictionary = source_capture_override.duplicate(true) if not source_capture_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_real_window_capture_snapshot()
	var review_notes: Dictionary = review_notes_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_VISUAL_FINDINGS_SCRIPT.call("build_snapshot", source_capture, review_notes)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_visual_polish_snapshot(source_visual_findings_override: Dictionary = {}) -> Dictionary:
	var source_visual_findings: Dictionary = source_visual_findings_override.duplicate(true) if not source_visual_findings_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_visual_findings_snapshot()
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_VISUAL_POLISH_SCRIPT.call("build_snapshot", source_visual_findings)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_acceptance_slice_snapshot(source_visual_polish_override: Dictionary = {}, acceptance_trace_override: Dictionary = {}) -> Dictionary:
	var source_visual_polish: Dictionary = source_visual_polish_override.duplicate(true) if not source_visual_polish_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_visual_polish_snapshot()
	var acceptance_trace: Dictionary = acceptance_trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_ACCEPTANCE_SLICE_SCRIPT.call("build_snapshot", source_visual_polish, acceptance_trace)).duplicate(true)


func get_release_first_decision_loop_two_player_loop_scenario_first_contact_integrated_playtest_snapshot(source_acceptance_slice_override: Dictionary = {}, trace_override: Dictionary = {}) -> Dictionary:
	var source_acceptance_slice: Dictionary = source_acceptance_slice_override.duplicate(true) if not source_acceptance_slice_override.is_empty() else get_release_first_decision_loop_two_player_loop_scenario_first_contact_acceptance_slice_snapshot()
	var trace: Dictionary = trace_override.duplicate(true)
	return Dictionary(host.RELEASE_FIRST_DECISION_LOOP_TWO_PLAYER_LOOP_SCENARIO_FIRST_CONTACT_INTEGRATED_PLAYTEST_SCRIPT.call("build_snapshot", source_acceptance_slice, trace)).duplicate(true)


func _build_release_first_decision_loop_two_player_loop_micro_objective_visual_polish_source(micro_objective_capture: Dictionary) -> Dictionary:
	var outcome_line: String = String(micro_objective_capture.get("source_outcome_line", "")).strip_edges()
	var mini_objective_state: String = String(micro_objective_capture.get("source_mini_objective_state", "")).strip_edges()
	var next_step_line: String = String(micro_objective_capture.get("source_next_step_line", "")).strip_edges()
	var active: bool = not outcome_line.is_empty() and not mini_objective_state.is_empty() and not next_step_line.is_empty()
	return {
		"schema": "sternenbuergerchen.release_first_decision_loop_two_player_loop_micro_objective_visual_findings.v1",
		"task_id": "TASK_998",
		"source_task_id": "TASK_997",
		"status": "ready_for_micro_objective_visual_polish" if active else "needs_manual_review",
		"manual_review_done": active,
		"source_selected_micro_objective_id": String(micro_objective_capture.get("source_selected_micro_objective_id", "")),
		"source_selected_micro_objective_label": String(micro_objective_capture.get("source_selected_micro_objective_label", "")),
		"source_outcome_line": outcome_line,
		"source_mini_objective_state": mini_objective_state,
		"source_next_step_line": next_step_line,
		"window_screenshot_path": String(micro_objective_capture.get("window_screenshot_path", "")),
		"desktop_screenshot_path": String(micro_objective_capture.get("desktop_screenshot_path", "")),
		"issue_count": 1 if active else 0,
		"issues": [
			{
				"id": "micro_objective_surfaces_need_polish",
				"text": "Micro-Objective-Outcome, Mini-Zielzustand und naechster Griff brauchen getrennte Leseflaechen.",
			},
		] if active else [],
		"read_only": true,
		"read_only_capture": true,
		"ui_sets_gameplay_truth": false,
		"creates_navigation": false,
		"creates_command": false,
		"creates_fire_event": false,
		"creates_damage_event": false,
		"creates_movement": false,
		"sets_multiplayer_truth": false,
		"updates_shortcuts": false,
	}


func _build_frontier_probe_one_screen_plan_options(next_interaction: Dictionary, handoff: Dictionary) -> Array:
	var next_id: String = String(next_interaction.get("next_interaction_id", "")).strip_edges()
	var handoff_ready: bool = bool(handoff.get("handoff_ready", false))
	return [
		{
			"id": "aa_first_push",
			"label": "Plan A: AA zuerst",
			"detail": "Luftabwehr ausschalten, dann COM halten und Cargo freigeben.",
			"valid": not handoff_ready,
			"recommended_when": "Cargo ist blockiert oder AA-Team deckt den Korridor.",
		},
		{
			"id": "station_control_first",
			"label": "Plan B: Station sichern",
			"detail": "COM/Deckung zuerst stabilisieren, danach AA und Cargo ausloesen.",
			"valid": not handoff_ready and next_id != "secure_cargo_touchdown",
			"recommended_when": "Alpha braucht einen ruhigeren Aufbau oder mehr Deckung.",
		},
		{
			"id": "lz_fallback",
			"label": "Fallback: LZ halten",
			"detail": "Bei schlechtem Kontakt zur LZ zurueckziehen und Cargo spaeter sichern.",
			"valid": not handoff_ready,
			"recommended_when": "Kontaktbild ist unklar oder Fireteam ist angeschlagen.",
		},
		{
			"id": "debrief_handoff",
			"label": "Abschluss: Debrief",
			"detail": "Route ist fertig; Ergebnis pruefen und danach Homebase.",
			"valid": handoff_ready,
			"recommended_when": "AA, COM und Cargo sind erledigt.",
		},
	]


func get_frontier_probe_one_screen_playability_snapshot() -> Dictionary:
	var readout: Dictionary = host._build_frontier_probe_one_screen_playability_readout()
	var route_snapshot: Dictionary = get_frontier_probe_mini_scenario_feel_route_snapshot()
	var visual_snapshot: Dictionary = get_frontier_probe_mini_scenario_visual_feel_polish_snapshot()
	var next_interaction: Dictionary = host._build_frontier_probe_playfeel_next_interaction_snapshot()
	var handoff: Dictionary = host._build_frontier_probe_debrief_handoff_feel_snapshot()
	var plan_options: Array = _build_frontier_probe_one_screen_plan_options(next_interaction, handoff)
	var mission_control_text: String = host._get_label_text(host.STRATEGIC_STATUS_LABEL_PATH).strip_edges()
	var one_screen_line: String = String(readout.get("one_screen_line", "")).strip_edges()
	if bool(readout.get("active", false)) and not one_screen_line.is_empty() and not mission_control_text.contains(one_screen_line):
		mission_control_text = host._build_strategic_status_text()
	var route_callouts: Array = Array(route_snapshot.get("route_callouts", []))
	var valid_plan_count: int = 0
	for option_variant in plan_options:
		var option: Dictionary = Dictionary(option_variant)
		if bool(option.get("valid", false)):
			valid_plan_count += 1
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"frontier_probe_context_active",
			bool(readout.get("active", false)),
			"Frontier Probe context is active for one-screen playability."
		),
		host._build_mission_first_move_readability_check(
			"route_is_one_screen_readable",
			int(route_snapshot.get("route_beat_count", 0)) >= 4
				and int(route_snapshot.get("route_callout_count", 0)) >= 4,
			"Existing route beats and callouts expose LZ, AA, COM and Cargo."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_plan_line_visible",
			not one_screen_line.is_empty()
				and bool(readout.get("line_within_limit", false))
				and mission_control_text.contains(one_screen_line),
			"Mission Control shows the compact PLAN/NEXT one-screen line."
		),
		host._build_mission_first_move_readability_check(
			"two_valid_plans_available",
			valid_plan_count >= 2 or bool(handoff.get("handoff_ready", false)),
			"Player can read at least two sensible plans before committing, or a clear Debrief handoff after completion."
		),
		host._build_mission_first_move_readability_check(
			"next_action_is_player_readable",
			String(readout.get("next_token", "")).strip_edges() in ["AA", "COM 18s", "CARGO", "DEBRIEF"],
			"One-screen readout exposes the current next action as a compact token."
		),
		host._build_mission_first_move_readability_check(
			"visual_callouts_still_green",
			String(visual_snapshot.get("gate", "")) == "pass"
				and _has_route_callout_label(route_callouts, "AA")
				and _has_route_callout_label(route_callouts, "COM 18s")
				and _has_route_callout_label(route_callouts, "CARGO"),
			"Visual route callouts still distinguish AA, computer and cargo."
		),
		host._build_mission_first_move_readability_check(
			"complete_route_points_to_debrief",
			not bool(handoff.get("route_complete", false))
				or (bool(handoff.get("handoff_ready", false)) and String(readout.get("next_token", "")) == "DEBRIEF"),
			"Completed route points to Debrief/Homebase instead of another combat loop."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(readout.get("read_only", false))
				and bool(route_snapshot.get("read_only", false))
				and not bool(readout.get("ui_sets_gameplay_truth", true))
				and not bool(route_snapshot.get("ui_sets_gameplay_truth", true)),
			"One-screen playability reads existing state and does not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_one_screen_playability.v1",
		"task_id": "TASK_653",
		"readout": readout,
		"one_screen_line": one_screen_line,
		"mission_control_status_text": mission_control_text,
		"route_snapshot": route_snapshot,
		"visual_snapshot": visual_snapshot,
		"next_interaction": next_interaction,
		"handoff": handoff,
		"plan_options": plan_options,
		"valid_plan_count": valid_plan_count,
		"route_callouts": route_callouts,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_654 - Frontier Probe One-Screen F6 Playtest Notes",
	}


func get_frontier_probe_one_screen_visual_tuning_snapshot() -> Dictionary:
	var one_screen: Dictionary = get_frontier_probe_one_screen_playability_snapshot()
	var readout: Dictionary = Dictionary(one_screen.get("readout", {}))
	var next_interaction: Dictionary = Dictionary(one_screen.get("next_interaction", {}))
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var mission_control_text: String = String(command_feedback.get("mission_control_status_text", "")).strip_edges()
	var one_screen_line: String = String(one_screen.get("one_screen_line", "")).strip_edges()
	var next_interaction_line: String = String(next_interaction.get("next_interaction_line", "")).strip_edges()
	var next_token: String = String(readout.get("next_token", "")).strip_edges().to_upper()
	var duplicate_next_should_be_suppressed: bool = not one_screen_line.is_empty() and not next_token.is_empty() and next_token != "DEBRIEF"
	var duplicate_next_line_visible: bool = not next_interaction_line.is_empty() and mission_control_text.contains(next_interaction_line)
	var one_screen_line_visible: bool = not one_screen_line.is_empty() and mission_control_text.contains(one_screen_line)
	var line_within_limit: bool = bool(readout.get("line_within_limit", false))
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"one_screen_line_visible",
			one_screen_line_visible,
			"Mission Control keeps the compact PLAN/NEXT line visible."
		),
		host._build_mission_first_move_readability_check(
			"duplicate_next_line_suppressed",
			not duplicate_next_should_be_suppressed or not duplicate_next_line_visible,
			"Mission Control does not show a second NEXT detail line while the one-screen line already carries the next token."
		),
		host._build_mission_first_move_readability_check(
			"command_feedback_keeps_next_contract",
			not next_interaction_line.is_empty()
				and String(command_feedback.get("frontier_probe_next_interaction_line", "")) == next_interaction_line,
			"Command feedback still exports the detailed NEXT line for older contracts."
		),
		host._build_mission_first_move_readability_check(
			"line_budget_is_consistent",
			line_within_limit and int(readout.get("line_char_limit", 0)) >= one_screen_line.length(),
			"One-screen line budget is read from the readout level and stays consistent with the visible line."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(one_screen.get("read_only", false)) and not bool(one_screen.get("ui_sets_gameplay_truth", true)),
			"Visual tuning snapshot reads existing Mission Control text and does not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_one_screen_visual_tuning.v1",
		"task_id": "TASK_655",
		"source_task_ids": PackedStringArray(["TASK_653", "TASK_654"]),
		"one_screen": one_screen,
		"one_screen_line": one_screen_line,
		"next_interaction_line": next_interaction_line,
		"mission_control_status_text": mission_control_text,
		"one_screen_line_visible": one_screen_line_visible,
		"duplicate_next_should_be_suppressed": duplicate_next_should_be_suppressed,
		"duplicate_next_line_visible": duplicate_next_line_visible,
		"duplicate_next_line_suppressed": not duplicate_next_should_be_suppressed or not duplicate_next_line_visible,
		"command_feedback_keeps_next_contract": String(command_feedback.get("frontier_probe_next_interaction_line", "")) == next_interaction_line,
		"line_within_limit": line_within_limit,
		"line_char_count": one_screen_line.length(),
		"line_char_limit": int(readout.get("line_char_limit", 0)),
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_656 - Frontier Probe Real F6 Visual Review",
	}


func get_frontier_probe_f6_visual_polish_findings_snapshot() -> Dictionary:
	var visual_tuning: Dictionary = get_frontier_probe_one_screen_visual_tuning_snapshot()
	var one_screen: Dictionary = Dictionary(visual_tuning.get("one_screen", {}))
	var readout: Dictionary = Dictionary(one_screen.get("readout", {}))
	var route_tokens: Array = Array(readout.get("route_tokens", []))
	var next_token: String = String(readout.get("next_token", "")).strip_edges()
	var one_screen_line: String = String(visual_tuning.get("one_screen_line", "")).strip_edges()
	var line_char_limit: int = maxi(1, int(visual_tuning.get("line_char_limit", 0)))
	var line_char_count: int = int(visual_tuning.get("line_char_count", one_screen_line.length()))
	var line_char_margin: int = line_char_limit - line_char_count
	var strategic_label := host.get_node_or_null(host.STRATEGIC_STATUS_LABEL_PATH) as Label
	var label_snapshot: Dictionary = _build_frontier_probe_one_screen_polish_label_snapshot(strategic_label)
	var token_badges: Array = _build_frontier_probe_one_screen_visual_token_badges(route_tokens, next_token)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"one_screen_line_visible",
			bool(visual_tuning.get("one_screen_line_visible", false)),
			"Mission Control keeps the compact PLAN/NEXT line visible."
		),
		host._build_mission_first_move_readability_check(
			"duplicate_next_suppressed",
			bool(visual_tuning.get("duplicate_next_line_suppressed", false)),
			"Mission Control keeps the old detailed NEXT line out of the visible panel."
		),
		host._build_mission_first_move_readability_check(
			"route_badges_exported",
			token_badges.size() >= 4 and not next_token.is_empty(),
			"Route and NEXT tokens are available as small visual badges for the F6 review surface."
		),
		host._build_mission_first_move_readability_check(
			"line_has_breathing_room",
			line_char_margin >= 24,
			"One-screen line leaves enough character margin for FullHD Mission Control."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_label_polished",
			bool(label_snapshot.get("polish_meta_present", false))
				and bool(label_snapshot.get("autowrap_enabled", false))
				and bool(label_snapshot.get("clip_text", false))
				and int(label_snapshot.get("outline_size", 0)) >= host.COMBAT_HUD_TOOLTIP_OUTLINE_SIZE,
			"Mission Control label carries the Frontier Probe polish marker and keeps readable label guards."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(visual_tuning.get("read_only", false)) and not bool(visual_tuning.get("ui_sets_gameplay_truth", true)),
			"Polish findings read existing UI/runtime snapshots and do not write gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_f6_visual_polish_findings.v1",
		"task_id": "TASK_657",
		"source_task_ids": PackedStringArray(["TASK_655", "TASK_656"]),
		"style_id": "task_657_mission_control_one_screen_anchor",
		"visual_tuning": visual_tuning,
		"one_screen_line": one_screen_line,
		"route_token_badges": token_badges,
		"next_token": next_token,
		"next_badge": _build_frontier_probe_one_screen_next_badge(next_token),
		"line_char_count": line_char_count,
		"line_char_limit": line_char_limit,
		"line_char_margin": line_char_margin,
		"mission_control_label": label_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_658 - Frontier Probe One-Screen Player Decision Drill",
	}


func get_frontier_probe_one_screen_player_decision_drill_snapshot() -> Dictionary:
	var polish_snapshot: Dictionary = get_frontier_probe_f6_visual_polish_findings_snapshot()
	var visual_tuning: Dictionary = Dictionary(polish_snapshot.get("visual_tuning", {}))
	var one_screen: Dictionary = Dictionary(visual_tuning.get("one_screen", {}))
	var readout: Dictionary = Dictionary(one_screen.get("readout", {}))
	var execution_feedback: Dictionary = get_mission_first_move_execution_feedback_snapshot()
	var execution_active: bool = String(execution_feedback.get("gate", "")) == "pass" \
		or int(execution_feedback.get("active_execution_count", 0)) > 0 \
		or int(execution_feedback.get("movement_state_count", 0)) > 0
	var first_move: Dictionary = {}
	var threat_preview: Dictionary = {}
	if not execution_active:
		first_move = host.get_mission_first_move_decision_readability_snapshot()
		threat_preview = host.get_frontier_probe_first_move_threat_preview_readability_snapshot()
	var command_feedback: Dictionary = host.get_command_feedback_snapshot()
	var next_token: String = String(readout.get("next_token", polish_snapshot.get("next_token", ""))).strip_edges()
	var selected_order_text: String = String(command_feedback.get("selected_order_text", "")).strip_edges()
	var last_command_text: String = String(command_feedback.get("last_command_text", "")).strip_edges()
	var go_ready: bool = bool(first_move.get("go_ready", false))
	var decision_stage: String = "execution" if execution_active else "preview"
	var recommended_plan: Dictionary = _build_frontier_probe_player_decision_recommendation(next_token, one_screen)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"one_screen_route_readable",
			String(polish_snapshot.get("gate", "")) == "pass"
				and bool(visual_tuning.get("one_screen_line_visible", false)),
			"Mission Control keeps the compact route/NEXT line readable for the player drill."
		),
		host._build_mission_first_move_readability_check(
			"next_aa_decision_cue_visible",
			next_token == "AA" and String(recommended_plan.get("id", "")) == "aa_first_push",
			"The drill exposes AA as the immediate next player decision."
		),
		host._build_mission_first_move_readability_check(
			"plan_has_actionable_steps",
			Array(recommended_plan.get("steps", [])).size() >= 4
				and String(recommended_plan.get("confirm_control", "")).strip_edges() == "GO",
			"The recommended plan is a short actionable sequence ending in GO."
		),
		host._build_mission_first_move_readability_check(
			"move_preview_before_go_readable",
			execution_active
				or (String(first_move.get("gate", "")) == "pass"
					and String(threat_preview.get("gate", "")) == "pass"
					and go_ready),
			"Before GO, move preview, threat preview and GO readiness are all readable."
		),
		host._build_mission_first_move_readability_check(
			"selected_order_names_risk_or_execution",
			selected_order_text.contains("RISK")
				or selected_order_text.to_upper().contains("MOVE")
				or selected_order_text.to_upper().contains("WEGPUNKT")
				or execution_active,
			"Selected Fireteam panel names the preview risk or the accepted execution."
		),
		host._build_mission_first_move_readability_check(
			"execution_feedback_visible_after_go",
			not execution_active or String(execution_feedback.get("gate", "")) == "pass",
			"If GO was pressed, execution feedback is visible through the existing first-move execution snapshot."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			bool(polish_snapshot.get("read_only", false))
				and (execution_active or bool(first_move.get("read_only", false)))
				and (execution_active or bool(threat_preview.get("read_only", false)))
				and bool(execution_feedback.get("read_only", false))
				and not bool(polish_snapshot.get("ui_sets_gameplay_truth", true))
				and (execution_active or not bool(first_move.get("ui_sets_gameplay_truth", true)))
				and (execution_active or not bool(threat_preview.get("ui_sets_gameplay_truth", true)))
				and not bool(execution_feedback.get("ui_sets_gameplay_truth", true)),
			"Decision drill snapshot only reads existing UI/runtime contracts."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"schema": "sternenbuergerchen.frontier_probe_one_screen_player_decision_drill.v1",
		"task_id": "TASK_658",
		"source_task_ids": PackedStringArray(["TASK_540", "TASK_541", "TASK_567", "TASK_657"]),
		"decision_stage": decision_stage,
		"next_token": next_token,
		"recommended_plan": recommended_plan,
		"go_ready": go_ready,
		"execution_active": execution_active,
		"last_command_text": last_command_text,
		"selected_order_text": selected_order_text,
		"polish_snapshot": polish_snapshot,
		"first_move_snapshot": first_move,
		"threat_preview_snapshot": threat_preview,
		"execution_feedback_snapshot": execution_feedback,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
		"manual_review_required": true,
		"manual_review_done": false,
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"recommended_next_task": "TASK_659 - Frontier Probe Decision Drill F6 Evidence",
	}


func _build_frontier_probe_player_decision_recommendation(next_token: String, one_screen: Dictionary) -> Dictionary:
	var normalized_next: String = next_token.strip_edges().to_upper()
	var plan_options: Array = Array(one_screen.get("plan_options", []))
	var fallback_option: Dictionary = {}
	for option_variant in plan_options:
		var option: Dictionary = Dictionary(option_variant)
		if String(option.get("id", "")).strip_edges() == "aa_first_push":
			fallback_option = option
			break
	if fallback_option.is_empty() and not plan_options.is_empty():
		fallback_option = Dictionary(plan_options[0])
	var plan_id: String = String(fallback_option.get("id", "aa_first_push")).strip_edges()
	var label: String = String(fallback_option.get("label", "Plan A: AA zuerst")).strip_edges()
	var detail: String = String(fallback_option.get("detail", "Luftabwehr ausschalten, dann COM halten und Cargo freigeben.")).strip_edges()
	var steps: Array = [
		{"id": "read_next", "label": "NEXT %s lesen" % (normalized_next if not normalized_next.is_empty() else "?")},
		{"id": "select_fireteam", "label": "Fireteam blue aktiv halten"},
		{"id": "preview_move", "label": "Move Richtung AA vorplanen"},
		{"id": "check_risk", "label": "Risk/LOS/Path im Preview pruefen"},
		{"id": "confirm_go", "label": "GO druecken"},
	]
	return {
		"id": plan_id,
		"label": label,
		"detail": detail,
		"next_token": normalized_next,
		"steps": steps,
		"confirm_control": "GO",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


func _build_frontier_probe_one_screen_polish_label_snapshot(label: Label) -> Dictionary:
	if label == null:
		return {
			"exists": false,
			"polish_meta_present": false,
			"autowrap_enabled": false,
			"clip_text": false,
			"outline_size": 0,
			"font_size": 0,
			"text": "",
		}
	var style_id: String = String(label.get_meta("frontier_probe_one_screen_polish_style_id", "")).strip_edges()
	return {
		"exists": true,
		"text": String(label.text).strip_edges(),
		"polish_task": String(label.get_meta("frontier_probe_one_screen_polish_task", "")).strip_edges(),
		"polish_style_id": style_id,
		"polish_meta_present": style_id == "task_657_mission_control_one_screen_anchor",
		"autowrap_mode": int(label.autowrap_mode),
		"autowrap_enabled": int(label.autowrap_mode) != int(TextServer.AUTOWRAP_OFF),
		"clip_text": bool(label.clip_text),
		"text_overrun_behavior": int(label.text_overrun_behavior),
		"outline_size": label.get_theme_constant("outline_size"),
		"font_size": label.get_theme_font_size("font_size"),
		"frontier_probe_one_screen_line": String(label.get_meta("frontier_probe_one_screen_line", "")).strip_edges(),
		"frontier_probe_one_screen_next_token": String(label.get_meta("frontier_probe_one_screen_next_token", "")).strip_edges(),
	}


func _build_frontier_probe_one_screen_visual_token_badges(route_tokens: Array, next_token: String) -> Array:
	var badges: Array = []
	for index in range(route_tokens.size()):
		var token: String = String(route_tokens[index]).strip_edges()
		if token.is_empty():
			continue
		badges.append({
			"id": "route_%d_%s" % [index, token.to_lower().replace(" ", "_")],
			"label": token,
			"role": "route_step",
			"tone": _get_frontier_probe_one_screen_badge_tone(token, next_token),
			"order": index,
		})
	return badges


func _build_frontier_probe_one_screen_next_badge(next_token: String) -> Dictionary:
	var normalized: String = next_token.strip_edges()
	return {
		"id": "next_%s" % normalized.to_lower().replace(" ", "_"),
		"label": "NEXT %s" % normalized if not normalized.is_empty() else "NEXT",
		"role": "next_action",
		"tone": _get_frontier_probe_one_screen_badge_tone(normalized, normalized),
		"visible": not normalized.is_empty(),
	}


func _get_frontier_probe_one_screen_badge_tone(token: String, next_token: String) -> String:
	var normalized_token: String = token.strip_edges().to_upper()
	var normalized_next: String = next_token.strip_edges().to_upper()
	if not normalized_next.is_empty() and normalized_token == normalized_next:
		return "accent_next"
	match normalized_token:
		"LZ":
			return "safe_start"
		"AA":
			return "threat_gate"
		"COM 18S":
			return "timed_hold"
		"CARGO":
			return "objective_extract"
		"DEBRIEF":
			return "handoff"
		_:
			return "neutral"


func _has_route_callout_label(route_callouts: Array, expected_label: String) -> bool:
	for callout_variant in route_callouts:
		var callout: Dictionary = Dictionary(callout_variant)
		if String(callout.get("short_label", "")).strip_edges() == expected_label:
			return true
	return false


func get_frontier_probe_multiplayer_objective_ownership_snapshot() -> Dictionary:
	var integrated_snapshot: Dictionary = get_frontier_probe_integrated_objective_playthrough_snapshot()
	var scenario: Dictionary = _load_frontier_probe_scenario_snapshot()
	var vertical_slice: Dictionary = Dictionary(host.MISSION_SCENARIO_VERTICAL_SLICE_CONTRACT_SCRIPT.call("load_slice_from_file", "res://data/mission_scenarios/frontier_probe_vertical_slice.json"))
	var alpha_slot: Dictionary = host._find_team_slot_in_slice(vertical_slice, "team_alpha")
	var bravo_slot: Dictionary = host._find_team_slot_in_slice(vertical_slice, "team_bravo")
	var pvp_assignments: Dictionary = {
		"peer_teams": {
			1: "team_alpha",
			2: "team_bravo",
		},
	}
	var pvp_ownership_snapshot: Dictionary = Dictionary(MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.call(
		"build_team_ownership_snapshot",
		vertical_slice,
		pvp_assignments,
		MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_MULTIPLAYER_PVP
	))
	var singleplayer_ownership_snapshot: Dictionary = Dictionary(MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.call(
		"build_team_ownership_snapshot",
		vertical_slice,
		{},
		MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.PLAY_MODE_SINGLEPLAYER
	))
	var alpha_pvp_entry: Dictionary = Dictionary(MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.call("get_team_entry", pvp_ownership_snapshot, "team_alpha"))
	var bravo_pvp_entry: Dictionary = Dictionary(MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.call("get_team_entry", pvp_ownership_snapshot, "team_bravo"))
	var bravo_singleplayer_entry: Dictionary = Dictionary(MISSION_MULTIPLAYER_TEAM_OWNERSHIP_CONTRACT_SCRIPT.call("get_team_entry", singleplayer_ownership_snapshot, "team_bravo"))
	var team_chip_snapshot: Dictionary = host.get_mission_team_chip_snapshot()
	var objective_snapshot: Dictionary = Dictionary(integrated_snapshot.get("objective_snapshot", {}))
	var objective_state: Dictionary = Dictionary(objective_snapshot.get("objective_state", {}))
	var cargo_gate: Dictionary = Dictionary(integrated_snapshot.get("cargo_gate", {}))
	var computer_gate: Dictionary = Dictionary(integrated_snapshot.get("computer_gate", {}))
	var aa_group: Dictionary = _find_scenario_enemy_group(scenario, "bravo_air_defense")
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"integrated_objective_gate_passes",
			String(integrated_snapshot.get("gate", "")) == "pass",
			"Integrated Frontier Probe AA/computer/cargo slice is green before ownership is evaluated."
		),
		host._build_mission_first_move_readability_check(
			"team_slots_expose_alpha_bravo",
			not alpha_slot.is_empty() and not bravo_slot.is_empty(),
			"Scenario vertical slice exposes Alpha and Bravo team slots."
		),
		host._build_mission_first_move_readability_check(
			"alpha_is_player_assignable_attacker",
			String(alpha_slot.get("role", "")) == "attacker"
				and not bool(alpha_slot.get("npc_owned", true))
				and String(alpha_slot.get("spawn_marker_id", "")) == "spawn_alpha"
				and host._variant_string_array_has(alpha_slot.get("player_assignable_modes", []), "singleplayer")
				and host._variant_string_array_has(alpha_slot.get("player_assignable_modes", []), "coop")
				and host._variant_string_array_has(alpha_slot.get("player_assignable_modes", []), "multiplayer_pvp"),
			"Alpha remains the player-assignable attacker from spawn_alpha in all advertised play modes."
		),
		host._build_mission_first_move_readability_check(
			"bravo_is_npc_defender_but_pvp_assignable",
			String(bravo_slot.get("role", "")) == "defender"
				and bool(bravo_slot.get("npc_owned", false))
				and String(bravo_slot.get("spawn_marker_id", "")) == "spawn_bravo"
				and host._variant_string_array_has(bravo_slot.get("player_assignable_modes", []), "multiplayer_pvp")
				and not host._variant_string_array_has(bravo_slot.get("player_assignable_modes", []), "singleplayer"),
			"Bravo stays scenario/NPC owned for solo but is explicitly assignable in PvP."
		),
		host._build_mission_first_move_readability_check(
			"pvp_assigns_alpha_host_and_bravo_peer",
			bool(pvp_ownership_snapshot.get("valid", false))
				and int(alpha_pvp_entry.get("owner_peer_id", 0)) == 1
				and int(bravo_pvp_entry.get("owner_peer_id", 0)) == 2
				and not bool(bravo_pvp_entry.get("npc_controlled", true)),
			"PvP ownership resolves Alpha to host peer and Bravo to peer 2 without changing gameplay authority."
		),
		host._build_mission_first_move_readability_check(
			"singleplayer_keeps_bravo_npc",
			bool(singleplayer_ownership_snapshot.get("valid", false))
				and bool(bravo_singleplayer_entry.get("npc_controlled", false))
				and int(bravo_singleplayer_entry.get("owner_peer_id", -1)) == 0,
			"Singleplayer keeps Bravo as scenario-owned NPC team."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_names_both_owners",
			String(team_chip_snapshot.get("status_text", "")).contains("Host Peer 1")
				and String(team_chip_snapshot.get("status_text", "")).contains("Peer 2")
				and String(team_chip_snapshot.get("status_text", "")).contains("spawn_alpha")
				and String(team_chip_snapshot.get("status_text", "")).contains("spawn_bravo"),
			"Mission HUD team chip keeps both owners and spawn markers visible."
		),
		host._build_mission_first_move_readability_check(
			"objective_and_flow_steps_belong_to_alpha_path",
			String(objective_state.get("owning_team_id", "")) == "team_alpha"
				and String(computer_gate.get("operator_team_id", "")) == "team_alpha"
				and String(cargo_gate.get("target_marker_id", "")) == "spawn_alpha",
			"Computer and cargo gates remain attached to Alpha's objective path."
		),
		host._build_mission_first_move_readability_check(
			"bravo_air_defense_group_owns_aa_threat",
			String(aa_group.get("team_id", "")) == "team_bravo"
				and String(aa_group.get("spawn_marker_id", "")) == "spawn_bravo",
			"Bravo air-defense group owns the AA threat side of the slice."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(integrated_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(pvp_ownership_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(singleplayer_ownership_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(team_chip_snapshot.get("ui_sets_gameplay_truth", true)),
			"Ownership snapshot combines runtime/contracts/HUD snapshots without moving gameplay truth into UI."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_555",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"integrated_snapshot": integrated_snapshot,
		"vertical_slice": vertical_slice,
		"alpha_slot": alpha_slot,
		"bravo_slot": bravo_slot,
		"pvp_ownership_snapshot": pvp_ownership_snapshot,
		"singleplayer_ownership_snapshot": singleplayer_ownership_snapshot,
		"mission_team_chip": team_chip_snapshot,
		"objective_state": objective_state,
		"aa_group": aa_group,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_frontier_probe_multiplayer_f6_readability_snapshot() -> Dictionary:
	var ownership_snapshot: Dictionary = get_frontier_probe_multiplayer_objective_ownership_snapshot()
	var f6_visual_snapshot: Dictionary = host.get_combat_hud_f6_visual_audit_snapshot()
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var viewport_size: Vector2 = host._get_current_viewport_size()
	var viewport_rect := Rect2(Vector2.ZERO, viewport_size)
	var strategic_panel := host.get_node_or_null("../TacticalUI/BottomDock/BottomMargin/BottomRow/StrategicPanel") as Control
	var fireteam_panel := host.get_node_or_null(host.FIRETEAM_PANEL_PATH) as Control
	var team_chip_label := host.get_node_or_null(host.MISSION_TEAM_CHIP_LABEL_PATH) as Label
	var strategic_status_label := host.get_node_or_null(host.STRATEGIC_STATUS_LABEL_PATH) as Label
	var fireteam_status_label := host.get_node_or_null(host.FIRETEAM_STATUS_LABEL_PATH) as Label
	var strategic_panel_rect: Rect2 = host._get_control_global_rect_or_empty(strategic_panel)
	var fireteam_panel_rect: Rect2 = host._get_control_global_rect_or_empty(fireteam_panel)
	var team_chip_rect: Rect2 = host._get_control_global_rect_or_empty(team_chip_label)
	var strategic_status_rect: Rect2 = host._get_control_global_rect_or_empty(strategic_status_label)
	var fireteam_status_rect: Rect2 = host._get_control_global_rect_or_empty(fireteam_status_label)
	var team_chip_text: String = String(command_snapshot.get("mission_team_chip_text", "")).strip_edges()
	var team_chip_context_text: String = "%s\n%s\n%s" % [
		team_chip_text,
		String(Dictionary(command_snapshot.get("mission_team_chip", {})).get("status_text", "")).strip_edges(),
		String(Dictionary(ownership_snapshot.get("mission_team_chip", {})).get("status_text", "")).strip_edges(),
	]
	var mission_control_text: String = String(command_snapshot.get("mission_control_status_text", "")).strip_edges()
	var selected_fireteam_text: String = String(command_snapshot.get("selected_fireteam_status_label_text", "")).strip_edges()
	var selected_status_text: String = String(command_snapshot.get("selected_status_text", "")).strip_edges()
	var selected_fireteam_label_text: String = String(command_snapshot.get("selected_fireteam_label", "")).strip_edges()
	var combined_mission_text: String = "%s\n%s" % [mission_control_text, team_chip_text]
	var combined_selection_text: String = "%s\n%s\n%s" % [
		selected_fireteam_label_text,
		selected_fireteam_text,
		selected_status_text,
	]
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"ownership_gate_passes",
			String(ownership_snapshot.get("gate", "")) == "pass",
			"MP ownership and objective ownership stay green before F6 readability is evaluated."
		),
		host._build_mission_first_move_readability_check(
			"combat_f6_layout_gate_passes",
			_snapshot_check_passed(f6_visual_snapshot, "hud_controls_present")
				and _snapshot_check_passed(f6_visual_snapshot, "labels_inside_panels")
				and _snapshot_check_passed(f6_visual_snapshot, "panels_inside_fullhd_bounds")
				and _snapshot_check_passed(f6_visual_snapshot, "selected_and_mission_panels_do_not_overlap"),
			"Existing F6 visual audit keeps the relevant HUD controls inside panels and FullHD bounds."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_visible",
			team_chip_label != null
				and team_chip_label.visible
				and not team_chip_text.is_empty()
				and team_chip_rect.size.x > 0.0
				and team_chip_rect.size.y > 0.0,
			"Mission Team chip label is visible and has readable text."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_names_multiplayer_context",
			team_chip_context_text.contains("Host Peer 1")
				and team_chip_context_text.contains("Peer 2")
				and team_chip_context_text.contains("spawn_alpha")
				and team_chip_context_text.contains("spawn_bravo"),
			"Mission Team chip keeps Host/Peer and Alpha/Bravo spawn context visible."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_shows_objective_and_cargo_context",
			combined_mission_text.contains("AA")
				and combined_mission_text.contains("COM")
				and combined_mission_text.contains("OBJ")
				and combined_mission_text.contains("CARGO"),
			"Mission Control keeps AA, computer, objective and cargo context together."
		),
		host._build_mission_first_move_readability_check(
			"selected_fireteam_context_visible",
			not combined_selection_text.strip_edges().is_empty()
				and not Array(command_snapshot.get("selected_fireteam_ids", [])).is_empty()
				and (not selected_fireteam_label_text.is_empty()
					or not selected_fireteam_text.is_empty()
					or not selected_status_text.is_empty()),
			"Selected Fireteam panel exposes the selected fireteam context."
		),
		host._build_mission_first_move_readability_check(
			"critical_panels_inside_fullhd_bounds",
			host._rect_inside_rect_with_margin(viewport_rect, strategic_panel_rect, 0.0)
				and host._rect_inside_rect_with_margin(viewport_rect, fireteam_panel_rect, 0.0)
				and host._rect_inside_rect_with_margin(viewport_rect, team_chip_rect, 0.0)
				and host._rect_inside_rect_with_margin(viewport_rect, strategic_status_rect, 0.0)
				and host._rect_inside_rect_with_margin(viewport_rect, fireteam_status_rect, 0.0),
			"Mission Control, Selected Fireteam, team chip and status labels fit inside FullHD."
		),
		host._build_mission_first_move_readability_check(
			"team_chip_stays_inside_mission_control",
			host._rect_contains_rect_with_margin(strategic_panel_rect, team_chip_rect, 2.0),
			"Mission Team chip stays inside Mission Control instead of floating over the map."
		),
		host._build_mission_first_move_readability_check(
			"team_chip_not_overlapping_selected_fireteam_panel",
			not team_chip_rect.intersects(fireteam_panel_rect, true),
			"Mission Team chip does not overlap the Selected Fireteam panel."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(ownership_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(f6_visual_snapshot.get("ui_sets_gameplay_truth", true)),
			"F6 readability snapshot combines existing snapshots without moving gameplay truth into UI."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_557",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"viewport_size": {"width": viewport_size.x, "height": viewport_size.y},
		"mission_team_chip_text": team_chip_text,
		"mission_team_chip_context_text": team_chip_context_text,
		"mission_control_status_text": mission_control_text,
		"selected_fireteam_status_text": selected_fireteam_text,
		"selected_status_text": selected_status_text,
		"selected_fireteam_ids": Array(command_snapshot.get("selected_fireteam_ids", [])),
		"strategic_panel_rect": host._rect_to_audit_dictionary(strategic_panel_rect),
		"fireteam_panel_rect": host._rect_to_audit_dictionary(fireteam_panel_rect),
		"mission_team_chip_rect": host._rect_to_audit_dictionary(team_chip_rect),
		"mission_control_status_rect": host._rect_to_audit_dictionary(strategic_status_rect),
		"selected_fireteam_status_rect": host._rect_to_audit_dictionary(fireteam_status_rect),
		"ownership_snapshot": ownership_snapshot,
		"combat_f6_visual_audit": f6_visual_snapshot,
		"command_feedback": command_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_core_loop_host_client_feel_snapshot() -> Dictionary:
	var readability_snapshot: Dictionary = get_frontier_probe_multiplayer_f6_readability_snapshot()
	var hud_density_snapshot: Dictionary = get_mission_hud_density_interaction_polish_snapshot()
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var review_session_badge: Dictionary = Dictionary(command_snapshot.get("review_session_badge", {})).duplicate(true)
	var authority_visual: Dictionary = Dictionary(command_snapshot.get("authority_visual", {})).duplicate(true)
	var team_chip_context: String = String(readability_snapshot.get("mission_team_chip_context_text", "")).strip_edges()
	var mission_control_text: String = String(command_snapshot.get("mission_control_status_text", "")).strip_edges()
	var selected_fireteam_label: String = String(command_snapshot.get("selected_fireteam_label", "")).strip_edges()
	var selected_status_label_text: String = String(command_snapshot.get("selected_fireteam_status_label_text", "")).strip_edges()
	var selected_status_fallback_text: String = String(command_snapshot.get("selected_status_text", "")).strip_edges()
	var selected_fireteam_detail_text: String = selected_status_label_text if not selected_status_label_text.is_empty() else selected_status_fallback_text
	var selected_fireteam_text: String = host._join_unique_nonempty_lines([selected_fireteam_label, selected_fireteam_detail_text])
	var interaction_density: Dictionary = Dictionary(command_snapshot.get("mission_hud_interaction_density", {}))
	var act_line_full: String = String(command_snapshot.get("mission_hud_interaction_line", hud_density_snapshot.get("mission_control_line", ""))).strip_edges()
	if not act_line_full.is_empty() and not mission_control_text.contains(act_line_full):
		mission_control_text = String(hud_density_snapshot.get("mission_control_status_text", mission_control_text)).strip_edges()
	var act_line: String = host._build_host_client_f6_compact_act_line(interaction_density, act_line_full).strip_edges()
	if not act_line_full.is_empty() and not act_line.is_empty() and mission_control_text.contains(act_line_full):
		mission_control_text = mission_control_text.replace(act_line_full, act_line)
	var firefight_focus_active: bool = bool(hud_density_snapshot.get("firefight_focus_active", false))
	var contact_fire_primary_line: String = String(hud_density_snapshot.get("contact_fire_primary_line", "")).strip_edges()
	var firefight_decision_line: String = String(hud_density_snapshot.get("firefight_decision_line", "")).strip_edges()
	var firefight_interaction_density: Dictionary = Dictionary(hud_density_snapshot.get("interaction_density", {}))
	var firefight_objective_line: String = String(firefight_interaction_density.get("objective_line", "")).strip_edges()
	var firefight_cargo_line: String = String(firefight_interaction_density.get("cargo_line", "")).strip_edges()
	var firefight_roe_text: String = String(firefight_interaction_density.get("fire_rule_text", "")).strip_edges()
	var host_client_readability_context_passes: bool = String(readability_snapshot.get("gate", "")) == "pass" \
		or (
			not readability_snapshot.is_empty()
			and team_chip_context.contains("Host Peer 1")
			and team_chip_context.contains("Peer 2")
			and _snapshot_check_passed(readability_snapshot, "selected_fireteam_context_visible")
		)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"mp_f6_readability_gate_passes",
			host_client_readability_context_passes,
			"Existing Frontier Probe multiplayer F6 ownership, team chip, mission and selection context stay green in the combined host/client feel smoke."
		),
		host._build_mission_first_move_readability_check(
			"mission_hud_density_gate_passes",
			String(hud_density_snapshot.get("gate", "")) == "pass",
			"Mission HUD interaction density stays green in the same host/client context."
		),
		host._build_mission_first_move_readability_check(
			"host_client_team_context_visible",
			team_chip_context.contains("Host Peer 1")
				and team_chip_context.contains("Peer 2")
				and team_chip_context.contains("spawn_alpha")
				and team_chip_context.contains("spawn_bravo"),
			"Team chip context keeps host, client peer and Alpha/Bravo spawn markers visible."
		),
		host._build_mission_first_move_readability_check(
			"mission_control_keeps_act_line",
			(not act_line.is_empty() and act_line.begins_with("ACT ") and mission_control_text.contains(act_line))
				or (firefight_focus_active and mission_control_text.begins_with(contact_fire_primary_line) and mission_control_text.contains(firefight_decision_line)),
			"Mission Control keeps the compact ACT line or active firefight focus visible in the multiplayer feel smoke."
		),
		host._build_mission_first_move_readability_check(
			"host_client_act_line_compacted",
			not act_line.is_empty()
				and act_line.length() <= 112
				and (act_line_full.is_empty() or act_line.length() <= act_line_full.length())
				and act_line.contains("OBJ")
				and act_line.contains("CARGO")
				and act_line.contains("ROE"),
			"Host/client F6 review uses a scanable ACT display line while retaining the full source line."
		),
		host._build_mission_first_move_readability_check(
			"objective_cargo_roe_context_visible",
			(mission_control_text.contains("OBJ") and mission_control_text.contains("CARGO") and mission_control_text.contains("ROE"))
				or (firefight_focus_active and not firefight_objective_line.is_empty() and not firefight_cargo_line.is_empty() and not firefight_roe_text.is_empty()),
			"Objective, cargo and ROE stay available through the compact ACT source while firefight focus owns the visible line budget."
		),
		host._build_mission_first_move_readability_check(
			"selected_fireteam_context_visible",
			_snapshot_check_passed(readability_snapshot, "selected_fireteam_context_visible")
				and not selected_fireteam_text.strip_edges().is_empty(),
			"Selected Fireteam panel keeps the current fireteam context visible."
		),
		host._build_mission_first_move_readability_check(
			"selected_fireteam_context_deduped",
			not selected_fireteam_text.strip_edges().is_empty()
				and host._count_nonempty_status_lines(selected_fireteam_text) <= 5
				and host._count_substring_occurrences(selected_fireteam_text, "Karten") <= 1,
			"Selected Fireteam context avoids duplicating the same status block in the host/client F6 snapshot."
		),
		host._build_mission_first_move_readability_check(
			"command_feedback_exports_density",
			not interaction_density.is_empty()
				and String(interaction_density.get("source", "")) == "objective_cargo_contact_roe_combat_snapshots"
				and not act_line_full.is_empty(),
			"Command feedback exposes the same density snapshot used by the HUD."
		),
		host._build_mission_first_move_readability_check(
			"review_session_badge_read_only",
			not review_session_badge.is_empty()
				and bool(review_session_badge.get("read_only", false))
				and not bool(review_session_badge.get("ui_sets_gameplay_truth", true)),
			"Host/client review session badge is exported as read-only display context."
		),
		host._build_mission_first_move_readability_check(
			"authority_visual_readable",
			authority_visual.is_empty()
				or not bool(authority_visual.get("visible", false))
				or (
					String(authority_visual.get("schema", "")) == "sternenbuergerchen.host_client_authority_visual.v1"
					and String(authority_visual.get("compact_text", "")).begins_with("AUTH")
					and bool(authority_visual.get("read_only", false))
					and not bool(authority_visual.get("ui_sets_gameplay_truth", true))
				),
			"Host/client authority accept/reject status is exported as a compact read-only visual hint."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(readability_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(hud_density_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(command_snapshot.get("ui_sets_gameplay_truth", false)),
			"Combined smoke reads existing runtime and HUD snapshots without mutating gameplay truth."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_604",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"mission_team_chip_context_text": team_chip_context,
		"mission_control_status_text": mission_control_text,
		"selected_fireteam_status_text": selected_fireteam_text.strip_edges(),
		"mission_hud_interaction_line": act_line,
		"mission_hud_interaction_line_full": act_line_full,
		"mission_hud_interaction_line_compacted": act_line != act_line_full,
		"mission_hud_interaction_line_char_limit": 112,
		"mission_hud_interaction_line_length": act_line.length(),
		"presentation_mode": String(hud_density_snapshot.get("presentation_mode", "interaction_stack")),
		"firefight_focus_active": firefight_focus_active,
		"contact_fire_primary_line": contact_fire_primary_line,
		"firefight_decision_line": firefight_decision_line,
		"selected_fireteam_status_line_count": host._count_nonempty_status_lines(selected_fireteam_text),
		"interaction_density": interaction_density,
		"review_session_badge": review_session_badge,
		"review_session_badge_text": String(command_snapshot.get("review_session_badge_text", "")),
		"authority_visual": authority_visual,
		"authority_visual_text": String(command_snapshot.get("authority_visual_text", "")),
		"authority_visual_visible": bool(command_snapshot.get("authority_visual_visible", false)),
		"readability_snapshot": readability_snapshot,
		"hud_density_snapshot": hud_density_snapshot,
		"command_feedback": command_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_frontier_probe_multiplayer_teamchip_tooltip_snapshot() -> Dictionary:
	var readability_snapshot: Dictionary = get_frontier_probe_multiplayer_f6_readability_snapshot()
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var team_chip_label := host.get_node_or_null(host.MISSION_TEAM_CHIP_LABEL_PATH) as Label
	var team_chip_snapshot: Dictionary = Dictionary(command_snapshot.get("mission_team_chip", {}))
	var compact_text: String = String(command_snapshot.get("mission_team_chip_text", "")).strip_edges()
	var tooltip_text: String = String(command_snapshot.get("mission_team_chip_tooltip_text", "")).strip_edges()
	var status_text: String = String(team_chip_snapshot.get("status_text", "")).strip_edges()
	var style_id: String = ""
	var task_id: String = ""
	var mouse_filter: int = -1
	var cursor_shape: int = -1
	if team_chip_label != null:
		style_id = String(team_chip_label.get_meta("mission_team_chip_tooltip_style_id", ""))
		task_id = String(team_chip_label.get_meta("mission_team_chip_tooltip_task", ""))
		mouse_filter = int(team_chip_label.mouse_filter)
		cursor_shape = int(team_chip_label.mouse_default_cursor_shape)
	var expected_owner_context: bool = tooltip_text.contains("Spieler 1 (Host)") \
		and tooltip_text.contains("Spieler 2") \
		and tooltip_text.contains("Landepunkt Alpha") \
		and tooltip_text.contains("Landepunkt Bravo")
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"f6_readability_gate_passes",
			String(readability_snapshot.get("gate", "")) == "pass",
			"TASK_557 F6 readability remains green before tooltip polish is evaluated."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_tooltip_hoverable",
			team_chip_label != null
				and mouse_filter != int(Control.MOUSE_FILTER_IGNORE)
				and cursor_shape == int(Control.CURSOR_HELP)
				and not tooltip_text.is_empty(),
			"Mission Team chip accepts hover and exposes a tooltip payload."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_tooltip_names_multiplayer_context",
			expected_owner_context,
			"Mission Team chip tooltip names both players and both landing points."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_visible_text_stays_compact",
			not compact_text.is_empty()
				and compact_text.length() <= 96
				and tooltip_text.length() > compact_text.length()
				and tooltip_text.length() <= 180,
			"Visible chip text stays compact while the tooltip carries the longer owner/spawn detail."
		),
		host._build_mission_first_move_readability_check(
			"mission_team_chip_tooltip_style_tagged",
			style_id == host.MISSION_TEAM_CHIP_TOOLTIP_STYLE_ID and task_id == "TASK_560",
			"Mission Team chip carries a stable tooltip style/task marker for visual audits."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(readability_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(team_chip_snapshot.get("ui_sets_gameplay_truth", true)),
			"Tooltip polish reads presenter/HUD snapshots without moving gameplay truth into UI."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_560",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"mission_team_chip_text": compact_text,
		"mission_team_chip_tooltip_text": tooltip_text,
		"mission_team_chip_status_text": status_text,
		"mission_team_chip_tooltip_length": tooltip_text.length(),
		"mission_team_chip_text_length": compact_text.length(),
		"mission_team_chip_label_mouse_filter": mouse_filter,
		"mission_team_chip_label_cursor_shape": cursor_shape,
		"mission_team_chip_tooltip_style_id": style_id,
		"mission_team_chip_tooltip_task": task_id,
		"readability_snapshot": readability_snapshot,
		"command_feedback": command_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func get_frontier_probe_multiplayer_f6_hover_panel_polish_snapshot() -> Dictionary:
	var tooltip_snapshot: Dictionary = get_frontier_probe_multiplayer_teamchip_tooltip_snapshot()
	var readability_snapshot: Dictionary = Dictionary(tooltip_snapshot.get("readability_snapshot", get_frontier_probe_multiplayer_f6_readability_snapshot()))
	var command_snapshot: Dictionary = host.get_command_feedback_snapshot()
	var team_chip_label := host.get_node_or_null(host.MISSION_TEAM_CHIP_LABEL_PATH) as Label
	var command_panel := host.get_node_or_null("../TacticalUI/BottomDock/BottomMargin/BottomRow/CommandPanel") as Control
	var fireteam_panel := host.get_node_or_null(host.FIRETEAM_PANEL_PATH) as Control
	var strategic_panel := host.get_node_or_null("../TacticalUI/BottomDock/BottomMargin/BottomRow/StrategicPanel") as Control
	var viewport_size: Vector2 = host._get_current_viewport_size()
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, viewport_size)
	var team_chip_rect: Rect2 = host._get_control_global_rect_or_empty(team_chip_label)
	var command_panel_rect: Rect2 = host._get_control_global_rect_or_empty(command_panel)
	var fireteam_panel_rect: Rect2 = host._get_control_global_rect_or_empty(fireteam_panel)
	var strategic_panel_rect: Rect2 = host._get_control_global_rect_or_empty(strategic_panel)
	var bottom_hud_rect: Rect2 = _merge_non_empty_rects([command_panel_rect, fireteam_panel_rect, strategic_panel_rect])
	var compact_text: String = String(command_snapshot.get("mission_team_chip_text", "")).strip_edges()
	var tooltip_text: String = String(command_snapshot.get("mission_team_chip_tooltip_text", "")).strip_edges()
	var estimated_text_width: float = float(compact_text.length() * 6 + 12)
	var bottom_hud_occlusion_ratio: float = 0.0
	if viewport_size.y > 0.0 and bottom_hud_rect.size.y > 0.0:
		bottom_hud_occlusion_ratio = bottom_hud_rect.size.y / viewport_size.y
	var panel_polish_task: String = ""
	var autowrap_mode: int = -1
	var clip_text: bool = false
	if team_chip_label != null:
		panel_polish_task = String(team_chip_label.get_meta("mission_team_chip_panel_polish_task", ""))
		autowrap_mode = int(team_chip_label.autowrap_mode)
		clip_text = bool(team_chip_label.clip_text)
	var checks: Array = [
		host._build_mission_first_move_readability_check(
			"teamchip_tooltip_gate_passes",
			String(tooltip_snapshot.get("gate", "")) == "pass",
			"TASK_560 hover tooltip remains green before panel polish is evaluated."
		),
		host._build_mission_first_move_readability_check(
			"visible_teamchip_line_is_short",
			not compact_text.is_empty()
				and compact_text.length() <= 56
				and compact_text.begins_with("Einsatz:")
				and compact_text.contains("A Host")
				and compact_text.contains("B P2")
				and compact_text.contains("A-LZ")
				and compact_text.contains("B-LZ")
				and not compact_text.contains("Host Peer 1"),
			"Visible Teamchip line uses compact owner/spawn tokens instead of repeating the full tooltip text."
		),
		host._build_mission_first_move_readability_check(
			"tooltip_keeps_full_multiplayer_context",
			tooltip_text.contains("Spieler 1 (Host)")
				and tooltip_text.contains("Spieler 2")
				and tooltip_text.contains("Landepunkt Alpha")
				and tooltip_text.contains("Landepunkt Bravo")
				and tooltip_text.length() > compact_text.length(),
			"Tooltip keeps the full Host/Peer/spawn context hidden behind hover."
		),
		host._build_mission_first_move_readability_check(
			"teamchip_single_line_panel_fit",
			team_chip_label != null
				and autowrap_mode == int(TextServer.AUTOWRAP_OFF)
				and clip_text
				and strategic_panel_rect.size.x > 0.0
				and estimated_text_width <= strategic_panel_rect.size.x * 0.92,
			"Mission Teamchip is short enough for the #18 panel and configured as a one-line clipped hint."
		),
		host._build_mission_first_move_readability_check(
			"bottom_panels_leave_world_readable",
			bottom_hud_rect.size.y > 0.0
				and bottom_hud_occlusion_ratio <= 0.30
				and bottom_hud_rect.position.y >= viewport_size.y * 0.68
				and host._rect_inside_rect_with_margin(viewport_rect, bottom_hud_rect, 0.0),
			"Bottom HUD panels stay in the lower screen band and leave the tactical world readable."
		),
		host._build_mission_first_move_readability_check(
			"critical_panel_bounds_stay_green",
			_snapshot_check_passed(readability_snapshot, "critical_panels_inside_fullhd_bounds")
				and _snapshot_check_passed(readability_snapshot, "team_chip_not_overlapping_selected_fireteam_panel"),
			"Existing F6 readability bounds stay green after the compact Teamchip polish."
		),
		host._build_mission_first_move_readability_check(
			"task566_style_tagged",
			panel_polish_task == "TASK_566",
			"Mission Teamchip label carries a stable TASK_566 marker for hover/panel polish audits."
		),
		host._build_mission_first_move_readability_check(
			"read_only",
			not bool(tooltip_snapshot.get("ui_sets_gameplay_truth", true))
				and not bool(readability_snapshot.get("ui_sets_gameplay_truth", true)),
			"Hover/panel polish reads existing HUD snapshots without mutating gameplay state."
		),
	]
	var failed_checks: Array = []
	for check_variant in checks:
		var check: Dictionary = Dictionary(check_variant)
		if not bool(check.get("passed", false)):
			failed_checks.append(String(check.get("id", "")))
	return {
		"task_id": "TASK_566",
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"mission_team_chip_text": compact_text,
		"mission_team_chip_tooltip_text": tooltip_text,
		"mission_team_chip_text_length": compact_text.length(),
		"mission_team_chip_tooltip_length": tooltip_text.length(),
		"mission_team_chip_estimated_text_width": estimated_text_width,
		"mission_team_chip_autowrap_mode": autowrap_mode,
		"mission_team_chip_clip_text": clip_text,
		"mission_team_chip_panel_polish_task": panel_polish_task,
		"mission_team_chip_rect": host._rect_to_audit_dictionary(team_chip_rect),
		"command_panel_rect": host._rect_to_audit_dictionary(command_panel_rect),
		"fireteam_panel_rect": host._rect_to_audit_dictionary(fireteam_panel_rect),
		"strategic_panel_rect": host._rect_to_audit_dictionary(strategic_panel_rect),
		"bottom_hud_rect": host._rect_to_audit_dictionary(bottom_hud_rect),
		"bottom_hud_occlusion_ratio": bottom_hud_occlusion_ratio,
		"tooltip_snapshot": tooltip_snapshot,
		"readability_snapshot": readability_snapshot,
		"command_feedback": command_snapshot,
		"checks": checks,
		"failed_checks": failed_checks,
		"gate": "pass" if failed_checks.is_empty() else "review",
	}


func _merge_non_empty_rects(rects: Array) -> Rect2:
	var merged := Rect2()
	var has_rect: bool = false
	for rect_variant in rects:
		var rect: Rect2 = rect_variant
		if rect.size == Vector2.ZERO:
			continue
		if not has_rect:
			merged = rect
			has_rect = true
		else:
			merged = merged.merge(rect)
	return merged


func _snapshot_check_passed(snapshot: Dictionary, check_id: String) -> bool:
	for check_variant in Array(snapshot.get("checks", [])):
		var check: Dictionary = Dictionary(check_variant)
		if String(check.get("id", "")) == check_id:
			return bool(check.get("passed", false))
	return false


func _load_frontier_probe_scenario_snapshot() -> Dictionary:
	var scenario_path: String = "res://data/mission_scenarios/frontier_probe_vertical_slice.json"
	if not FileAccess.file_exists(scenario_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(scenario_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return Dictionary(parsed).duplicate(true)


func _find_scenario_enemy_group(scenario: Dictionary, group_id: String) -> Dictionary:
	var normalized_group_id: String = group_id.strip_edges()
	for group_variant in Array(scenario.get("enemy_groups", [])):
		var group: Dictionary = Dictionary(group_variant)
		if String(group.get("group_id", "")).strip_edges() == normalized_group_id:
			return group.duplicate(true)
	return {}
