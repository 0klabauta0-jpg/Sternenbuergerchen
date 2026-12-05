extends "res://scripts/tests/campaign_casualty_apply_verifier.gd"
## Usability Paket E1 (05.12.2026, docs/tasks/USABILITY_M1_PAKET_E_2026_12_05.md):
## Nach einem Kampagneneinsatz, bei dem das Schiff in den Orbit aufsteigt, kommt die Einsatzauswertung
## (bisher sprang der Ablauf direkt zur Sternkarte). "Weiter zur Sternkarte" fuehrt dann dorthin.
## Echter Kampagnenweg bis zur Landung auf satellite_crash, Ergebnis ueber den Kampftreiber.

func _run() -> void:
	_configure_entry()
	await _e1_debrief_after_orbit_departure()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)


func _e1_debrief_after_orbit_departure() -> void:
	var s: Dictionary = await _begin_sortie()
	if s.is_empty(): return
	if not _place_at(s.simulation, s.access, "campaign_leader", Vector2.ZERO): return
	if not _place_at(s.simulation, s.access, "campaign_pilot", Vector2.ZERO): return
	s.driver.call("_resolve_combat", "victory", String(s.driver.get("friendly_team_id")))
	if not await _wait_released("E1: Einsatz wird freigegeben"): return
	await process_frame
	var view: String = String(_flow.get("_current_meta_view"))
	var space: Dictionary = _runtime.call("get_space_travel_snapshot")
	print("E1_VIEW view=", view, " space_phase=", space.get("phase"))
	_check(view == "debrief", "E1: nach dem Einsatz ist die Auswertung sichtbar (Ansicht %s, Raumphase %s)" % [view, space.get("phase")])
	var debrief: Control = _flow.get_node("DebriefScreen")
	_check(debrief.visible, "E1: Auswertungsbildschirm ist eingeblendet")
	var button: Button = debrief.get_node("Panel/Margin/VBox/ButtonRow/ReturnToHomebaseButton")
	var route: bool = bool(_flow.call("_has_space_route_in_progress"))
	print("E1_BUTTON text=", button.text, " route=", route)
	if route:
		_check(button.text == "Weiter zur Sternkarte", "E1: Weiter-Knopf nennt die Sternkarte (%s)" % button.text)
	var text: String = _all_text(debrief)
	_check(text.contains("Dauer"), "E1: Auswertung nennt die Dauer")
	button.emit_signal("pressed")
	await process_frame
	var after: String = String(_flow.get("_current_meta_view"))
	_check(after == ("star_map" if route else "homebase"), "E1: Weiter fuehrt zum richtigen Ziel (%s)" % after)
	_check(not debrief.visible, "E1: Auswertung ist danach ausgeblendet")
	await _end_sortie()


func _all_text(node: Node) -> String:
	var parts := PackedStringArray()
	if node is Label and (node as Label).is_visible_in_tree():
		parts.append((node as Label).text)
	for child in node.get_children():
		parts.append(_all_text(child))
	return "\n".join(parts)
