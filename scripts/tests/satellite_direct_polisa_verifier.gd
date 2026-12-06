extends "res://scripts/tests/guided_campaign_c_probe.gd"
## Playtest 06.12.2026 (exe 53acf8a, Punkt 13): Nach der Satellitenmission (Ziel erfuellt, alle an Bord) heisst der Schiffsknopf "Abheben"
## statt "Rückzug", und das Schiff fliegt mit den Daten DIREKT vom Einsatzort nach Polisa (ohne Umweg ueber die Heimatbasis):
## Kurs nach Polisa ist vorgemerkt, die Hinweiskette zeigt den Polisa-Sprung, Anflug, Landung, Weg zum Terminal und Hochladen gelingen.
## Folgt der echten Fuehrungskette einer NEUEN Kampagne wie guided_campaign_c_probe (deren Direktweg nach Polisa); prueft zusaetzlich Punkt 13/14.
## Abschlusszeile: GUIDED_CAMPAIGN_C passed=%d failed=%d (geerbt). Bildbelege: GUIDED_C_CAPTURE_DIR, Fenster (nicht headless).


## Punkt 14 im echten Einsatz: am Landeplatz (weit vom Satelliten) keine Zielbeschriftung, Haendler beschriftet; am Satelliten beschriftet.
func _after_crew_dropped(mission: Node) -> void:
	var view: Node = mission.get_node_or_null("Primary3DView")
	# Einfuehrungskarte schliessen, damit der Bildbeleg die Karte zeigt (die Karte ist nur Begruessung, keine Fuehrung).
	var intro: Node = root.find_child("CampaignIntroCards", true, false)
	if intro != null and intro.has_method("is_open") and bool(intro.call("is_open")):
		intro.call("skip")
	await _wait_frames_c(30)
	await _capture("karte_fern_landeplatz")
	if view == null or not view.has_method("get_player_label_proximity_snapshot"):
		_check(false, "P14: 3D-Ansicht mit Naehe-Regel vorhanden")
		return
	var snapshot: Dictionary = view.call("get_player_label_proximity_snapshot")
	print("P14_FERN ", _one_line(snapshot))
	_check(not String(snapshot.get("own_team_id", "")).is_empty(), "P14: eigenes Team der Ansicht bekannt (%s)" % String(snapshot.get("own_team_id", "")))
	_check(_label_state(view, "satellite_data") == "hidden", "P14: am Landeplatz ist 'Satellitendaten' nicht beschriftet (%s)" % _label_state(view, "satellite_data"))
	_check(_label_state(view, "trade_service") == "visible", "P14: Händler/Tankservice bleibt beschriftet (%s)" % _label_state(view, "trade_service"))
	_check(view.find_child("MissionResultLabel3D", true, false) == null, "P14: kein englisches Ergebnisschild")
	_check(_ring_count(view, "ship_return") == 0 and _label_state(view, "ship_return") == "missing", "P14: vor dem Sichern kein 'Mit dem Chip zum Schiff' am Landeplatz (Ring %d, Text %s)" % [_ring_count(view, "ship_return"), _label_state(view, "ship_return")])


func _after_data_secured(mission: Node) -> void:
	var view: Node = mission.get_node_or_null("Primary3DView")
	await _wait_frames_c(30)
	await _capture("karte_nah_satellit")
	if view == null or not view.has_method("get_player_label_proximity_snapshot"):
		return
	print("P14_NAH ", _one_line(view.call("get_player_label_proximity_snapshot")))
	_check(_label_state(view, "satellite_data") == "visible", "P14: am Satelliten ist 'Satellitendaten' beschriftet (%s)" % _label_state(view, "satellite_data"))
	var controller: Node = mission.get_node_or_null("TacticalController")
	var access: Dictionary = controller.call("get_campaign_ground_ship_access", _craft_id) if controller != null and controller.has_method("get_campaign_ground_ship_access") else {}
	_check(_ring_count(view, "ship_return") == 1, "P14: nach dem Sichern erscheint 'Mit dem Chip zum Schiff' (Ring %d)" % _ring_count(view, "ship_return"))
	var entry: Dictionary = _visual_entry(controller, "ship_return")
	_check(bool(access.get("ok", false)) and Vector2(entry.get("world_position", Vector2.INF)).distance_to(Vector2(access.get("position", Vector2.ZERO))) < 1.0, "P14: der Rueckkehrpunkt liegt am tatsaechlich gelandeten Schiff (%s / %s)" % [str(entry.get("world_position", "-")), str(access.get("position", "-"))])
	var smoke: Node = view.find_child("WreckSmoke_column", true, false)
	_check(smoke != null, "P14: ueber dem Satellitenwrack steigt die Rauchsaeule auf")


func _ring_count(view: Node, state_id: String) -> int:
	var count := 0
	for node_name in ["MissionInteractionStateMarker_interaction_visual_" + state_id, "MissionInteractionStateMarker_" + state_id]:
		var node := view.find_child(node_name, true, false) as Node3D
		if node != null and node.is_visible_in_tree(): count += 1
	return count


func _visual_entry(controller: Node, interaction_id: String) -> Dictionary:
	if controller == null or not controller.has_method("get_mission_interaction_visual_state_snapshot"): return {}
	for entry in Array(Dictionary(controller.call("get_mission_interaction_visual_state_snapshot")).get("entries", [])):
		if String(Dictionary(entry).get("interaction_id", "")) == interaction_id: return entry
	return {}


## "visible" / "hidden" / "missing": Zustand der Text-Beschriftung eines Auftragspunkts in der 3D-Ansicht.
func _label_state(view: Node, state_id: String) -> String:
	var label := view.find_child("MissionInteractionStateLabel_interaction_visual_" + state_id, true, false) as Node3D
	if label == null:
		label = view.find_child("MissionInteractionStateLabel_" + state_id, true, false) as Node3D
	if label == null:
		return "missing"
	return "visible" if label.is_visible_in_tree() else "hidden"


func _after_mission_lift() -> bool:
	_check(_lift_button_text == "Abheben", "P13: Ziel erfuellt, alle an Bord: der Schiffsknopf heisst 'Abheben' (ist '%s')" % _lift_button_text)
	return await super()


func _one_line(value: Variant) -> String:
	return var_to_str(value).replace("\n", " ")
