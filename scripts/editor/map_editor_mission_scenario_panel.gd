extends RefCounted

const ENEMY_TEAM_TACTICS_PROFILE_SCRIPT: GDScript = preload("res://scripts/tactical/enemy_team_tactics_profile.gd")
const DEFAULT_SCENARIO_DIR: String = "res://data/mission_scenarios"
const SCENARIO_POSITION_META: String = "__position__"
## Editor E2: Gegnergruppen (Zahl, Ausrüstung, Verhalten) und Anbindung der Objekt-Eigenschaften an Karte und Szenario.
const BESTUECKEN: GDScript = preload("res://scripts/editor/editor_bestuecken.gd")
const OBJECT_PROPERTIES: GDScript = preload("res://scripts/editor/editor_object_properties.gd")
const E2_GROUP_ID_PREFIX: String = "gruppe_"

var _host: Node = null


func setup(host_node: Node) -> void:
	_host = host_node


func ensure_controls() -> void:
	if _host == null:
		return
	var panel_parent := _host.get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	var ui_root := _host.get_node_or_null("UI") as CanvasLayer
	if panel_parent == null or ui_root == null:
		return

	var scenario_panel := panel_parent.get_node_or_null("MissionScenarioPanel") as VBoxContainer
	if scenario_panel == null:
		var separator := HSeparator.new()
		separator.name = "MissionScenarioSeparator"
		panel_parent.add_child(separator)

		scenario_panel = VBoxContainer.new()
		scenario_panel.name = "MissionScenarioPanel"
		scenario_panel.add_theme_constant_override("separation", 5)
		panel_parent.add_child(scenario_panel)
		var marker_panel := panel_parent.get_node_or_null("MarkerEditorPanel") as VBoxContainer
		if marker_panel != null:
			panel_parent.move_child(separator, marker_panel.get_index())
			panel_parent.move_child(scenario_panel, marker_panel.get_index())

		var title_label := Label.new()
		title_label.name = "ScenarioTitleLabel"
		title_label.text = "Einsatz-Szenario"
		scenario_panel.add_child(title_label)

		var toolbar := HBoxContainer.new()
		toolbar.name = "ScenarioToolbarRow"
		toolbar.add_theme_constant_override("separation", 4)
		scenario_panel.add_child(toolbar)

		var load_button := Button.new()
		load_button.name = "ScenarioLoadButton"
		load_button.text = "Laden"
		toolbar.add_child(load_button)

		var save_button := Button.new()
		save_button.name = "ScenarioSaveButton"
		save_button.text = "Speichern"
		toolbar.add_child(save_button)

		var save_as_button := Button.new()
		save_as_button.name = "ScenarioSaveAsButton"
		save_as_button.text = "Speichern unter"
		toolbar.add_child(save_as_button)

		var live_test_button := Button.new()
		live_test_button.name = "ScenarioLiveTestButton"
		live_test_button.text = "Probespiel"
		toolbar.add_child(live_test_button)

		var path_label := Label.new()
		path_label.name = "ScenarioPathLabel"
		path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scenario_panel.add_child(path_label)

		var map_label := Label.new()
		map_label.name = "ScenarioMapLabel"
		map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scenario_panel.add_child(map_label)

		_add_line_edit_row(scenario_panel, "ScenarioIdRow", "ID:", "ScenarioIdLineEdit")
		_add_line_edit_row(scenario_panel, "ScenarioNameRow", "Name:", "ScenarioNameLineEdit")
		_add_option_row(scenario_panel, "ScenarioObjectiveRow", "Ziel:", "ScenarioObjectiveOption", "ScenarioObjectiveTileButton", "Feld nehmen")
		_add_spinbox_row(scenario_panel, "ScenarioCaptureRadiusRow", "Radius:", "ScenarioCaptureRadiusSpinBox", 1.0, 1000.0, 1.0)
		_add_spinbox_row(scenario_panel, "ScenarioTimeLimitRow", "Zeit:", "ScenarioTimeLimitSpinBox", 0.0, 7200.0, 30.0)
		_add_line_edit_row(scenario_panel, "ScenarioEnemyIdsRow", "Gegner:", "ScenarioEnemyIdsLineEdit")
		_add_option_row(scenario_panel, "ScenarioSpawnRow", "Start:", "ScenarioSpawnOption", "ScenarioSpawnTileButton", "Feld nehmen")
		_add_select_row(scenario_panel, "ScenarioEnemyTacticProfileRow", "Taktik:", "ScenarioEnemyTacticProfileOption")
		_add_select_row(scenario_panel, "ScenarioEnemySecurityModeRow", "Sicherung:", "ScenarioEnemySecurityModeOption")
		_add_select_row(scenario_panel, "ScenarioEnemyFacingRow", "Blickrichtung:", "ScenarioEnemyFacingOption")
		_add_select_row(scenario_panel, "ScenarioEnemyHeavyRoleRow", "Schwer:", "ScenarioEnemyHeavyRoleOption")
		_add_select_row(scenario_panel, "ScenarioEnemyATWeaponRow", "Panzerabwehr:", "ScenarioEnemyATWeaponOption")
		_add_select_row(scenario_panel, "ScenarioAirAssetRiskRow", "Luftrisiko:", "ScenarioAirAssetRiskOption")
		_add_select_row(scenario_panel, "ScenarioLZThreatZoneRow", "Landezone-Gefahr:", "ScenarioLZThreatZoneOption")
		_add_select_row(scenario_panel, "ScenarioCommIntensityRow", "Funk:", "ScenarioCommIntensityOption")
		_add_spinbox_row(scenario_panel, "ScenarioWaveCountRow", "Wellen:", "ScenarioWaveCountSpinBox", 0.0, 20.0, 1.0)
		_add_spinbox_row(scenario_panel, "ScenarioUnitsPerWaveRow", "Je Welle:", "ScenarioUnitsPerWaveSpinBox", 1.0, 20.0, 1.0)
		_add_spinbox_row(scenario_panel, "ScenarioFirstWaveDelayRow", "Erste:", "ScenarioFirstWaveDelaySpinBox", 0.0, 900.0, 1.0)
		_add_spinbox_row(scenario_panel, "ScenarioWaveDelayRow", "Pause:", "ScenarioWaveDelaySpinBox", 0.0, 1800.0, 1.0)

		var patrol_row := HBoxContainer.new()
		patrol_row.name = "ScenarioPatrolBindingsRow"
		patrol_row.add_theme_constant_override("separation", 4)
		scenario_panel.add_child(patrol_row)
		var patrol_label := Label.new()
		patrol_label.text = "Streife:"
		patrol_row.add_child(patrol_label)
		var patrol_line_edit := LineEdit.new()
		patrol_line_edit.name = "ScenarioPatrolBindingsLineEdit"
		patrol_line_edit.placeholder_text = "gegner_kennung:streifenweg"
		patrol_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		patrol_row.add_child(patrol_line_edit)
		var auto_bind_button := Button.new()
		auto_bind_button.name = "ScenarioAutoBindButton"
		auto_bind_button.text = "Automatisch"
		patrol_row.add_child(auto_bind_button)

		_build_groups_section(scenario_panel)

		var info_label := Label.new()
		info_label.name = "ScenarioInfoLabel"
		info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scenario_panel.add_child(info_label)

	var load_dialog := ui_root.get_node_or_null("ScenarioLoadDialog") as FileDialog
	if load_dialog == null:
		load_dialog = FileDialog.new()
		load_dialog.name = "ScenarioLoadDialog"
		load_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		load_dialog.title = "Einsatz-Szenario laden" # nach file_mode: das setzt sonst den englischen Standardtitel
		load_dialog.access = FileDialog.ACCESS_RESOURCES
		load_dialog.current_dir = DEFAULT_SCENARIO_DIR
		load_dialog.filters = PackedStringArray(["*.json ; JSON-Einsatz-Szenario"])
		ui_root.add_child(load_dialog)

	var save_dialog := ui_root.get_node_or_null("ScenarioSaveAsDialog") as FileDialog
	if save_dialog == null:
		save_dialog = FileDialog.new()
		save_dialog.name = "ScenarioSaveAsDialog"
		save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		save_dialog.title = "Einsatz-Szenario speichern"
		save_dialog.access = FileDialog.ACCESS_RESOURCES
		save_dialog.current_dir = DEFAULT_SCENARIO_DIR
		save_dialog.filters = PackedStringArray(["*.json ; JSON-Einsatz-Szenario"])
		ui_root.add_child(save_dialog)

	connect_signals()
	if _host.has_method("_apply_contextual_help_ids"):
		_host.call("_apply_contextual_help_ids")
	refresh()


func connect_signals() -> void:
	var load_button := get_button("ScenarioLoadButton")
	var save_button := get_button("ScenarioSaveButton")
	var save_as_button := get_button("ScenarioSaveAsButton")
	var live_test_button := get_button("ScenarioLiveTestButton")
	var objective_tile_button := get_button("ScenarioObjectiveTileButton")
	var spawn_tile_button := get_button("ScenarioSpawnTileButton")
	var auto_bind_button := get_button("ScenarioAutoBindButton")
	if load_button != null and not load_button.pressed.is_connected(_on_load_pressed):
		load_button.pressed.connect(_on_load_pressed)
	if save_button != null and not save_button.pressed.is_connected(_on_save_pressed):
		save_button.pressed.connect(_on_save_pressed)
	if save_as_button != null and not save_as_button.pressed.is_connected(_on_save_as_pressed):
		save_as_button.pressed.connect(_on_save_as_pressed)
	if live_test_button != null and not live_test_button.pressed.is_connected(_on_live_test_pressed):
		live_test_button.pressed.connect(_on_live_test_pressed)
	if objective_tile_button != null and not objective_tile_button.pressed.is_connected(_on_use_objective_tile_pressed):
		objective_tile_button.pressed.connect(_on_use_objective_tile_pressed)
	if spawn_tile_button != null and not spawn_tile_button.pressed.is_connected(_on_use_spawn_tile_pressed):
		spawn_tile_button.pressed.connect(_on_use_spawn_tile_pressed)
	if auto_bind_button != null and not auto_bind_button.pressed.is_connected(_on_auto_bind_pressed):
		auto_bind_button.pressed.connect(_on_auto_bind_pressed)

	for line_edit in [
		get_line_edit("ScenarioIdLineEdit"),
		get_line_edit("ScenarioNameLineEdit"),
		get_line_edit("ScenarioEnemyIdsLineEdit"),
		get_line_edit("ScenarioPatrolBindingsLineEdit"),
	]:
		if line_edit != null and not line_edit.text_changed.is_connected(_on_text_changed):
			line_edit.text_changed.connect(_on_text_changed)

	for spinbox in [
		get_spinbox("ScenarioCaptureRadiusSpinBox"),
		get_spinbox("ScenarioTimeLimitSpinBox"),
		get_spinbox("ScenarioWaveCountSpinBox"),
		get_spinbox("ScenarioUnitsPerWaveSpinBox"),
		get_spinbox("ScenarioFirstWaveDelaySpinBox"),
		get_spinbox("ScenarioWaveDelaySpinBox"),
	]:
		if spinbox != null and not spinbox.value_changed.is_connected(_on_value_changed):
			spinbox.value_changed.connect(_on_value_changed)

	for option_button in [
		get_option_button("ScenarioObjectiveOption"),
		get_option_button("ScenarioSpawnOption"),
		get_option_button("ScenarioEnemyTacticProfileOption"),
		get_option_button("ScenarioEnemySecurityModeOption"),
		get_option_button("ScenarioEnemyFacingOption"),
		get_option_button("ScenarioEnemyHeavyRoleOption"),
		get_option_button("ScenarioEnemyATWeaponOption"),
		get_option_button("ScenarioAirAssetRiskOption"),
		get_option_button("ScenarioLZThreatZoneOption"),
		get_option_button("ScenarioCommIntensityOption"),
	]:
		if option_button != null and not option_button.item_selected.is_connected(_on_option_selected):
			option_button.item_selected.connect(_on_option_selected)

	_connect_groups_signals()

	var load_dialog: FileDialog = _host.get_node_or_null("UI/ScenarioLoadDialog") as FileDialog if _host != null else null
	if load_dialog != null and not load_dialog.file_selected.is_connected(_on_load_file_selected):
		load_dialog.file_selected.connect(_on_load_file_selected)
	var save_dialog: FileDialog = _host.get_node_or_null("UI/ScenarioSaveAsDialog") as FileDialog if _host != null else null
	if save_dialog != null and not save_dialog.file_selected.is_connected(_on_save_as_file_selected):
		save_dialog.file_selected.connect(_on_save_as_file_selected)


func refresh() -> void:
	if _host == null:
		return
	var panel := get_panel()
	if panel == null:
		return
	var scenario = _host.call("_ensure_mission_scenario") if _host.has_method("_ensure_mission_scenario") else null
	if scenario == null:
		return

	_host.set("_is_refreshing_scenario_controls", true)
	_refresh_marker_options()
	_refresh_enemy_tactics_options()
	_refresh_groups_section()
	bind_object_properties()

	var path_label := panel.get_node_or_null("ScenarioPathLabel") as Label
	var map_label := panel.get_node_or_null("ScenarioMapLabel") as Label
	var id_line_edit := get_line_edit("ScenarioIdLineEdit")
	var name_line_edit := get_line_edit("ScenarioNameLineEdit")
	var enemy_ids_line_edit := get_line_edit("ScenarioEnemyIdsLineEdit")
	var patrol_line_edit := get_line_edit("ScenarioPatrolBindingsLineEdit")
	var radius_spinbox := get_spinbox("ScenarioCaptureRadiusSpinBox")
	var time_spinbox := get_spinbox("ScenarioTimeLimitSpinBox")
	var wave_count_spinbox := get_spinbox("ScenarioWaveCountSpinBox")
	var units_per_wave_spinbox := get_spinbox("ScenarioUnitsPerWaveSpinBox")
	var first_wave_delay_spinbox := get_spinbox("ScenarioFirstWaveDelaySpinBox")
	var wave_delay_spinbox := get_spinbox("ScenarioWaveDelaySpinBox")
	var info_label := panel.get_node_or_null("ScenarioInfoLabel") as Label
	if path_label != null:
		path_label.text = "Szenario: %s%s" % [_get_current_scenario_path() if not _get_current_scenario_path().is_empty() else "(neu)", " *" if _is_scenario_dirty() else ""]
	if map_label != null:
		map_label.text = "Karte: %s" % (_get_current_map_path() if not _get_current_map_path().is_empty() else "(nicht gespeichert)")
	if id_line_edit != null:
		id_line_edit.text = String(scenario.get("scenario_id"))
	if name_line_edit != null:
		name_line_edit.text = String(scenario.get("display_name"))
	if enemy_ids_line_edit != null:
		enemy_ids_line_edit.text = ", ".join(scenario.call("get_enemy_ids"))
	if patrol_line_edit != null:
		patrol_line_edit.text = String(_host.call("_format_patrol_bindings_text", Array(scenario.get("patrol_bindings"))))
	if radius_spinbox != null:
		radius_spinbox.value = float(Dictionary(scenario.get("objective")).get("capture_radius", 80.0))
	if time_spinbox != null:
		time_spinbox.value = maxf(float(scenario.get("time_limit_seconds")), 0.0)
	var wave_config: Dictionary = Dictionary(scenario.get("wave_config"))
	if wave_count_spinbox != null:
		wave_count_spinbox.value = int(wave_config.get("wave_count", 1))
	if units_per_wave_spinbox != null:
		units_per_wave_spinbox.value = int(wave_config.get("units_per_wave", 2))
	if first_wave_delay_spinbox != null:
		first_wave_delay_spinbox.value = float(wave_config.get("first_wave_delay_seconds", 0.0))
	if wave_delay_spinbox != null:
		wave_delay_spinbox.value = float(wave_config.get("wave_delay_seconds", 90.0))
	if info_label != null:
		info_label.text = String(_host.call("_build_mission_scenario_info_text"))
	_host.set("_is_refreshing_scenario_controls", false)
	_host.call("_refresh_top_bar")
	_host.call("_apply_inspector_section_visibility")


func sync_from_controls() -> void:
	if _host == null:
		return
	var scenario = _host.call("_ensure_mission_scenario")
	if scenario == null:
		return
	var id_line_edit := get_line_edit("ScenarioIdLineEdit")
	var name_line_edit := get_line_edit("ScenarioNameLineEdit")
	var enemy_ids_line_edit := get_line_edit("ScenarioEnemyIdsLineEdit")
	var patrol_line_edit := get_line_edit("ScenarioPatrolBindingsLineEdit")
	var radius_spinbox := get_spinbox("ScenarioCaptureRadiusSpinBox")
	var time_spinbox := get_spinbox("ScenarioTimeLimitSpinBox")
	var wave_count_spinbox := get_spinbox("ScenarioWaveCountSpinBox")
	var units_per_wave_spinbox := get_spinbox("ScenarioUnitsPerWaveSpinBox")
	var first_wave_delay_spinbox := get_spinbox("ScenarioFirstWaveDelaySpinBox")
	var wave_delay_spinbox := get_spinbox("ScenarioWaveDelaySpinBox")

	var scenario_id: String = id_line_edit.text.strip_edges() if id_line_edit != null else String(scenario.get("scenario_id")).strip_edges()
	if scenario_id.is_empty():
		scenario_id = String(_host.call("_build_default_scenario_id"))
	var display_name: String = name_line_edit.text.strip_edges() if name_line_edit != null else String(scenario.get("display_name")).strip_edges()
	if display_name.is_empty():
		display_name = scenario_id.capitalize()
	scenario.set("scenario_id", scenario_id)
	scenario.set("display_name", display_name)
	scenario.set("map_file_path", _get_current_map_path() if not _get_current_map_path().is_empty() else "res://maps/test_mission.json")
	scenario.set("mission_slot_count_override", int(_host.call("_get_current_map_mission_slot_count")))
	if time_spinbox != null:
		scenario.set("time_limit_seconds", maxf(float(time_spinbox.value), 0.0))

	var objective: Dictionary = Dictionary(scenario.get("objective")).duplicate(true)
	objective["capture_radius"] = maxf(float(radius_spinbox.value if radius_spinbox != null else objective.get("capture_radius", 80.0)), 1.0)
	var objective_selection: String = _get_selected_metadata("ScenarioObjectiveOption")
	if objective_selection == SCENARIO_POSITION_META:
		objective.erase("marker_id")
		objective["position"] = _host.call("_get_selected_or_existing_position", objective, _host.call("_get_selected_or_map_center_position", Vector2.ZERO))
	elif not objective_selection.is_empty():
		objective["marker_id"] = objective_selection
		objective.erase("position")
	scenario.set("objective", objective)

	var enemy_ids: PackedStringArray = _host.call("_parse_string_list", enemy_ids_line_edit.text if enemy_ids_line_edit != null else "")
	if enemy_ids.is_empty():
		enemy_ids = PackedStringArray(["enemy_delta", "enemy_echo"])
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	var group: Dictionary = Dictionary(_host.call("_get_primary_enemy_group")).duplicate(true)
	if group.is_empty():
		group = {
			"group_id": "red_test_group",
			"display_name": "Test Contacts",
			"team_id": "team_bravo",
		}
	# Editor E2: Nur übernehmen, wenn das Feld wirklich geändert wurde. Sonst würden bei mehreren Gruppen (auch denen aus dem
	# Bereich "Gegnergruppen") alle Gegnerkennungen in die erste Gruppe wandern.
	var shown_enemy_ids_text: String = ", ".join(scenario.call("get_enemy_ids"))
	var typed_enemy_ids_text: String = enemy_ids_line_edit.text.strip_edges() if enemy_ids_line_edit != null else shown_enemy_ids_text
	if typed_enemy_ids_text != shown_enemy_ids_text or Array(group.get("enemy_ids", [])).is_empty():
		group["enemy_ids"] = Array(enemy_ids)
	group["team_id"] = String(group.get("team_id", "team_bravo")).strip_edges()
	if String(group.get("group_id", "")).strip_edges().is_empty():
		group["group_id"] = "red_test_group"
	var spawn_selection: String = _get_selected_metadata("ScenarioSpawnOption")
	if spawn_selection == SCENARIO_POSITION_META:
		group.erase("spawn_marker_id")
		group["spawn_position"] = _host.call("_get_selected_or_existing_position", group, _host.call("_get_selected_or_map_center_position", Vector2.ZERO), "spawn_position")
	elif not spawn_selection.is_empty():
		group["spawn_marker_id"] = spawn_selection
		group.erase("spawn_position")
	var tactic_profile_id: String = _get_selected_metadata("ScenarioEnemyTacticProfileOption")
	var security_mode: String = _get_selected_metadata("ScenarioEnemySecurityModeOption")
	var facing: String = _get_selected_metadata("ScenarioEnemyFacingOption")
	var heavy_weapon_role: String = _get_selected_metadata("ScenarioEnemyHeavyRoleOption")
	var at_weapon_id: String = _get_selected_metadata("ScenarioEnemyATWeaponOption")
	var air_asset_risk_profile: String = _get_selected_metadata("ScenarioAirAssetRiskOption")
	var lz_threat_zone_id: String = _get_selected_metadata("ScenarioLZThreatZoneOption")
	var communication_intensity: String = _get_selected_metadata("ScenarioCommIntensityOption")
	var tactic_input: Dictionary = Dictionary(group.get("tactics", {})).duplicate(true)
	if not tactic_profile_id.is_empty():
		tactic_input["profile_id"] = tactic_profile_id
	if not security_mode.is_empty():
		tactic_input["security_mode"] = security_mode
	if not facing.is_empty():
		tactic_input["facing"] = facing
	if not heavy_weapon_role.is_empty():
		tactic_input["heavy_weapon_role"] = heavy_weapon_role
	if at_weapon_id == "none":
		tactic_input["weapon_id"] = ""
	elif not at_weapon_id.is_empty():
		tactic_input["weapon_id"] = at_weapon_id
	if not air_asset_risk_profile.is_empty():
		tactic_input["air_asset_risk_profile"] = air_asset_risk_profile
	tactic_input["lz_threat_zone_id"] = lz_threat_zone_id
	if not communication_intensity.is_empty():
		tactic_input["communication_intensity"] = communication_intensity
	group["tactics"] = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("serialize_config", tactic_input, _host.call("_get_current_grid_size"))
	if groups.is_empty():
		groups.append(group)
	else:
		groups[0] = group
	scenario.set("enemy_groups", groups)
	_host.call("_apply_tactical_authoring_from_controls", scenario, group)

	scenario.set(
		"wave_config",
		{
			"wave_count": maxi(int(wave_count_spinbox.value if wave_count_spinbox != null else 1), 0),
			"units_per_wave": maxi(int(units_per_wave_spinbox.value if units_per_wave_spinbox != null else 2), 1),
			"first_wave_delay_seconds": maxf(float(first_wave_delay_spinbox.value if first_wave_delay_spinbox != null else 0.0), 0.0),
			"wave_delay_seconds": maxf(float(wave_delay_spinbox.value if wave_delay_spinbox != null else 90.0), 0.0),
		}
	)
	scenario.set("patrol_bindings", _host.call("_parse_patrol_bindings_text", patrol_line_edit.text if patrol_line_edit != null else ""))


func get_panel() -> VBoxContainer:
	if _host == null:
		return null
	return _host.get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionScenarioPanel") as VBoxContainer


func get_button(button_name: String) -> Button:
	var panel := get_panel()
	if panel == null:
		return null
	return panel.find_child(button_name, true, false) as Button


func get_line_edit(line_edit_name: String) -> LineEdit:
	var panel := get_panel()
	if panel == null:
		return null
	return panel.find_child(line_edit_name, true, false) as LineEdit


func get_spinbox(spinbox_name: String) -> SpinBox:
	var panel := get_panel()
	if panel == null:
		return null
	return panel.find_child(spinbox_name, true, false) as SpinBox


func get_option_button(option_name: String) -> OptionButton:
	var panel := get_panel()
	if panel == null:
		return null
	return panel.find_child(option_name, true, false) as OptionButton


func get_debug_snapshot() -> Dictionary:
	return {
		"script_path": get_script().resource_path,
		"panel_exists": get_panel() != null,
		"owns_control_setup": true,
		"owns_signal_connections": true,
		"owns_refresh": true,
		"owns_sync": true,
		"scenario_id": _get_scenario_id(),
		"scenario_dirty": _is_scenario_dirty(),
	}


func _add_line_edit_row(parent: VBoxContainer, row_name: String, label_text: String, line_edit_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var line_edit := LineEdit.new()
	line_edit.name = line_edit_name
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(line_edit)


func _add_option_row(parent: VBoxContainer, row_name: String, label_text: String, option_name: String, button_name: String, button_text: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var option := OptionButton.new()
	option.name = option_name
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)
	var button := Button.new()
	button.name = button_name
	button.text = button_text
	row.add_child(button)


func _add_select_row(parent: VBoxContainer, row_name: String, label_text: String, option_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var option := OptionButton.new()
	option.name = option_name
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)


func _add_spinbox_row(parent: VBoxContainer, row_name: String, label_text: String, spinbox_name: String, min_value: float, max_value: float, step_value: float) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var spinbox := SpinBox.new()
	spinbox.name = spinbox_name
	spinbox.min_value = min_value
	spinbox.max_value = max_value
	spinbox.step = step_value
	spinbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spinbox)


func _refresh_marker_options() -> void:
	var scenario = _host.call("_ensure_mission_scenario") if _host != null else null
	if scenario == null:
		return
	var objective: Dictionary = Dictionary(scenario.get("objective"))
	var objective_option := get_option_button("ScenarioObjectiveOption")
	if objective_option != null:
		_populate_marker_option(objective_option, String(objective.get("marker_id", "")).strip_edges(), objective.has("position"))

	var spawn_option := get_option_button("ScenarioSpawnOption")
	if spawn_option != null:
		var group: Dictionary = Dictionary(_host.call("_get_primary_enemy_group"))
		_populate_marker_option(spawn_option, String(group.get("spawn_marker_id", "")).strip_edges(), group.has("spawn_position"))


func _refresh_enemy_tactics_options() -> void:
	var group: Dictionary = Dictionary(_host.call("_get_primary_enemy_group"))
	var tactics: Dictionary = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("normalize_config", group.get("tactics", {}), _host.call("_get_current_grid_size"))
	_host.call("_populate_string_option", get_option_button("ScenarioEnemyTacticProfileOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_profile_ids"), String(tactics.get("profile_id", "")))
	_host.call("_populate_string_option", get_option_button("ScenarioEnemySecurityModeOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_security_modes"), String(tactics.get("security_mode", "")))
	_host.call("_populate_string_option", get_option_button("ScenarioEnemyFacingOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_facing_options"), String(tactics.get("facing", "")))
	_host.call("_populate_string_option", get_option_button("ScenarioEnemyHeavyRoleOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_heavy_weapon_roles"), String(tactics.get("heavy_weapon_role", "none")))
	_host.call("_populate_optional_string_option", get_option_button("ScenarioEnemyATWeaponOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_anti_armor_weapon_ids"), String(tactics.get("weapon_id", "")))
	var scenario = _host.call("_ensure_mission_scenario")
	_host.call("_populate_string_option", get_option_button("ScenarioAirAssetRiskOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_air_asset_risk_profiles"), String(tactics.get("air_asset_risk_profile", Dictionary(scenario.call("get_air_asset_risk_config")).get("profile_id", "none"))))
	_host.call("_populate_optional_marker_option", get_option_button("ScenarioLZThreatZoneOption"), String(tactics.get("lz_threat_zone_id", Dictionary(scenario.call("get_air_asset_risk_config")).get("lz_threat_zone_id", ""))))
	_host.call("_populate_string_option", get_option_button("ScenarioCommIntensityOption"), ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_communication_intensities"), String(tactics.get("communication_intensity", Dictionary(scenario.call("get_tactical_authoring_config")).get("communication_intensity", "normal"))))


func _populate_marker_option(option_button: OptionButton, selected_marker_id: String, use_position: bool) -> void:
	var previous_selection: String = selected_marker_id
	if use_position:
		previous_selection = SCENARIO_POSITION_META
	option_button.clear()
	var selected_index: int = -1
	var terrain_map_data = _host.get("_terrain_map_data") if _host != null else null
	if terrain_map_data != null:
		for marker_id in PackedStringArray(terrain_map_data.call("get_marker_ids")):
			var marker_text: String = String(marker_id)
			option_button.add_item(marker_text)
			option_button.set_item_metadata(option_button.item_count - 1, marker_text)
			if marker_text == previous_selection:
				selected_index = option_button.item_count - 1
	if not selected_marker_id.is_empty() and selected_index < 0:
		option_button.add_item(selected_marker_id)
		option_button.set_item_metadata(option_button.item_count - 1, selected_marker_id)
		selected_index = option_button.item_count - 1
	option_button.add_item("Eigene Position")
	option_button.set_item_metadata(option_button.item_count - 1, SCENARIO_POSITION_META)
	if previous_selection == SCENARIO_POSITION_META:
		selected_index = option_button.item_count - 1
	if selected_index < 0 and option_button.item_count > 0:
		selected_index = 0
	if selected_index >= 0:
		option_button.select(selected_index)


func _get_selected_metadata(option_name: String) -> String:
	var option_button := get_option_button(option_name)
	if option_button == null or option_button.selected < 0 or option_button.selected >= option_button.item_count:
		return ""
	return String(option_button.get_item_metadata(option_button.selected)).strip_edges()


func _on_text_changed(_new_text: String) -> void:
	_on_control_changed()


func _on_value_changed(_value: float) -> void:
	_on_control_changed()


func _on_option_selected(_index: int) -> void:
	_on_control_changed()


func _on_control_changed() -> void:
	if _host == null or bool(_host.get("_is_refreshing_scenario_controls")):
		return
	sync_from_controls()
	_host.set("_scenario_feedback_text", "")
	_host.call("_mark_scenario_dirty", true)


func _on_load_pressed() -> void:
	var load_dialog: FileDialog = _host.get_node_or_null("UI/ScenarioLoadDialog") as FileDialog if _host != null else null
	if load_dialog == null:
		return
	load_dialog.current_dir = DEFAULT_SCENARIO_DIR
	load_dialog.popup_centered_ratio(0.65)


func _on_save_pressed() -> void:
	if _get_current_scenario_path().is_empty():
		_on_save_as_pressed()
		return
	_host.call("save_mission_scenario_from_editor", _get_current_scenario_path())


func _on_save_as_pressed() -> void:
	var save_dialog: FileDialog = _host.get_node_or_null("UI/ScenarioSaveAsDialog") as FileDialog if _host != null else null
	if save_dialog == null:
		return
	save_dialog.current_dir = DEFAULT_SCENARIO_DIR
	save_dialog.current_file = _get_current_scenario_path().get_file() if not _get_current_scenario_path().is_empty() else "%s.json" % String(_host.call("_build_default_scenario_id"))
	save_dialog.popup_centered_ratio(0.65)


func _on_live_test_pressed() -> void:
	var scene = _host.call("create_live_test_scene_from_current_scenario") if _host != null else null
	if scene == null:
		return
	var tree: SceneTree = _host.get_tree()
	if tree == null:
		scene.queue_free()
		return
	var current_scene: Node = tree.current_scene
	tree.root.add_child(scene)
	tree.current_scene = scene
	if current_scene != null:
		current_scene.queue_free()


func _on_use_objective_tile_pressed() -> void:
	var scenario = _host.call("_ensure_mission_scenario")
	if scenario == null:
		return
	var position = _host.call("_get_required_selected_tile_world_position", "Zuerst ein Feld für das Einsatzziel wählen.")
	if position == null:
		return
	var objective: Dictionary = Dictionary(scenario.get("objective")).duplicate(true)
	objective.erase("marker_id")
	objective["position"] = Vector2(position)
	scenario.set("objective", objective)
	_host.set("_scenario_feedback_text", "Position des Einsatzziels gesetzt.")
	_host.call("_mark_scenario_dirty", true)
	refresh()


func _on_use_spawn_tile_pressed() -> void:
	var scenario = _host.call("_ensure_mission_scenario")
	if scenario == null:
		return
	var position = _host.call("_get_required_selected_tile_world_position", "Zuerst ein Feld für den Gegnerstart wählen.")
	if position == null:
		return
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	var group: Dictionary = Dictionary(_host.call("_get_primary_enemy_group")).duplicate(true)
	if group.is_empty():
		group = {
			"group_id": "red_test_group",
			"display_name": "Test Contacts",
			"team_id": "team_bravo",
			"enemy_ids": ["enemy_delta"],
		}
	group.erase("spawn_marker_id")
	group["spawn_position"] = Vector2(position)
	if groups.is_empty():
		groups.append(group)
	else:
		groups[0] = group
	scenario.set("enemy_groups", groups)
	_host.set("_scenario_feedback_text", "Startposition der Gegner gesetzt.")
	_host.call("_mark_scenario_dirty", true)
	refresh()


func _on_auto_bind_pressed() -> void:
	var scenario = _host.call("_ensure_mission_scenario")
	if scenario == null:
		return
	sync_from_controls()
	var enemy_ids: PackedStringArray = scenario.call("get_enemy_ids")
	scenario.set("patrol_bindings", _host.call("_build_auto_patrol_bindings", enemy_ids))
	_host.set("_scenario_feedback_text", "Streifenbindungen erneuert.")
	_host.call("_mark_scenario_dirty", true)
	refresh()


func _on_load_file_selected(path: String) -> void:
	_host.call("request_mission_scenario_load", path)


func _on_save_as_file_selected(path: String) -> void:
	_host.call("save_mission_scenario_from_editor", path)


## Editor E2: sagt der Schnittstelle der Objekt-Eigenschaften, in welche Karte und welches Szenario sie schreibt.
func bind_object_properties() -> void:
	if _host == null:
		return
	OBJECT_PROPERTIES.call("bind", _host.get("_terrain_map_data"), _host.get("_mission_scenario"))


# ---------------------------------------------------------------- Gegnergruppen (Editor E2)

func _build_groups_section(scenario_panel: VBoxContainer) -> void:
	var title := Label.new()
	title.name = "E2GroupsTitleLabel"
	title.text = "Gegnergruppen"
	scenario_panel.add_child(title)
	_add_select_row(scenario_panel, "E2GroupRow", "Gruppe:", "E2GroupOption")
	_add_spinbox_row(scenario_panel, "E2GroupCountRow", "Zahl:", "E2GroupCountSpinBox", 1.0, float(BESTUECKEN.MAX_GROUP_SIZE), 1.0)
	_add_select_row(scenario_panel, "E2GroupWeaponRow", "Waffe:", "E2GroupWeaponOption")
	_add_select_row(scenario_panel, "E2GroupArmorRow", "Rüstung:", "E2GroupArmorOption")
	_add_select_row(scenario_panel, "E2GroupBehaviorRow", "Verhalten:", "E2GroupBehaviorOption")
	_add_select_row(scenario_panel, "E2GroupPatrolRow", "Streife:", "E2GroupPatrolOption")
	var buttons := HBoxContainer.new()
	buttons.name = "E2GroupButtonRow"
	buttons.add_theme_constant_override("separation", 4)
	scenario_panel.add_child(buttons)
	var add_button := Button.new()
	add_button.name = "E2GroupAddButton"
	add_button.text = "Gruppe am gewählten Feld"
	buttons.add_child(add_button)
	var remove_button := Button.new()
	remove_button.name = "E2GroupRemoveButton"
	remove_button.text = "Gruppe entfernen"
	buttons.add_child(remove_button)


func _connect_groups_signals() -> void:
	var add_button := get_button("E2GroupAddButton")
	if add_button != null and not add_button.pressed.is_connected(_on_group_add_pressed):
		add_button.pressed.connect(_on_group_add_pressed)
	var remove_button := get_button("E2GroupRemoveButton")
	if remove_button != null and not remove_button.pressed.is_connected(_on_group_remove_pressed):
		remove_button.pressed.connect(_on_group_remove_pressed)
	var group_option := get_option_button("E2GroupOption")
	if group_option != null and not group_option.item_selected.is_connected(_on_group_selected):
		group_option.item_selected.connect(_on_group_selected)
	var count_box := get_spinbox("E2GroupCountSpinBox")
	if count_box != null and not count_box.value_changed.is_connected(_on_group_value_changed):
		count_box.value_changed.connect(_on_group_value_changed)
	for option_name in ["E2GroupWeaponOption", "E2GroupArmorOption", "E2GroupBehaviorOption", "E2GroupPatrolOption"]:
		var option := get_option_button(option_name)
		if option != null and not option.item_selected.is_connected(_on_group_option_changed):
			option.item_selected.connect(_on_group_option_changed)


func _fill_option(option: OptionButton, options: Array, selected_value: String) -> void:
	if option == null:
		return
	option.clear()
	var selected_index: int = 0
	for entry_variant in options:
		var entry: Dictionary = entry_variant
		option.add_item(String(entry.get("label", entry.get("value", ""))))
		option.set_item_metadata(option.item_count - 1, String(entry.get("value", "")))
		if String(entry.get("value", "")) == selected_value:
			selected_index = option.item_count - 1
	if option.item_count > 0:
		option.select(selected_index)


func _refresh_groups_section() -> void:
	var group_option := get_option_button("E2GroupOption")
	if group_option == null or _host == null:
		return
	var scenario = _host.get("_mission_scenario")
	if scenario == null:
		return
	var previous: String = _get_selected_metadata("E2GroupOption")
	var entries: Array = []
	for group_variant in Array(scenario.get("enemy_groups")):
		var group: Dictionary = group_variant
		var group_id: String = String(group.get("group_id", ""))
		entries.append({"value": group_id, "label": "%s (%d)" % [group_id, Array(group.get("enemy_ids", [])).size()]})
	_fill_option(group_option, entries, previous)
	var selected_id: String = _get_selected_metadata("E2GroupOption")
	var values: Dictionary = BESTUECKEN.call("read_group", scenario, selected_id)
	var count_box := get_spinbox("E2GroupCountSpinBox")
	if count_box != null:
		count_box.value = int(values.get("zahl", 2))
	_fill_option(get_option_button("E2GroupWeaponOption"), _with_current(BESTUECKEN.WEAPON_ITEMS, String(values.get("waffe", "rifle")), "Eigene Waffe"), String(values.get("waffe", "rifle")))
	_fill_option(get_option_button("E2GroupArmorOption"), _with_current(BESTUECKEN.ENEMY_ARMOR, String(values.get("ruestung", "medium")), "Eigene Rüstung"), String(values.get("ruestung", "medium")))
	# ED3: ein eigenes Taktikprofil (nicht Wache/Streife/Halten) steht als eigener Eintrag zur Wahl und bleibt so erhalten.
	var behaviors: Array = BESTUECKEN.VERHALTEN.duplicate(true)
	var shown_behavior: String = String(values.get("verhalten", "wache"))
	if not BESTUECKEN.PROFILE_BY_VERHALTEN.has(shown_behavior):
		behaviors.append({"value": shown_behavior, "label": "Eigenes Profil (%s)" % shown_behavior})
	_fill_option(get_option_button("E2GroupBehaviorOption"), behaviors, shown_behavior)
	_fill_option(get_option_button("E2GroupPatrolOption"), OBJECT_PROPERTIES.call("get_patrol_path_options"), String(values.get("streife_weg", "")))
	var has_group: bool = not selected_id.is_empty()
	for control_name in ["E2GroupCountSpinBox"]:
		var spin := get_spinbox(control_name)
		if spin != null:
			spin.editable = has_group
	for option_name in ["E2GroupWeaponOption", "E2GroupArmorOption", "E2GroupBehaviorOption", "E2GroupPatrolOption"]:
		var option := get_option_button(option_name)
		if option != null:
			option.disabled = not has_group
	# Nacharbeit ED3: bei eigenem Profil bleibt die Streifenbindung, wie sie im Auftrag steht; der Weg ist hier gesperrt.
	var patrol_option := get_option_button("E2GroupPatrolOption")
	if patrol_option != null:
		var own_profile: bool = has_group and not BESTUECKEN.PROFILE_BY_VERHALTEN.has(shown_behavior)
		if own_profile:
			patrol_option.disabled = true
		patrol_option.tooltip_text = "Eigenes Profil: Streifenweg bleibt wie im Auftrag. Erst ein Verhalten wählen, um ihn hier zu ändern." if own_profile else ""
	var remove_button := get_button("E2GroupRemoveButton")
	if remove_button != null:
		remove_button.disabled = not has_group


func _read_group_controls() -> Dictionary:
	var count_box := get_spinbox("E2GroupCountSpinBox")
	return {
		"zahl": int(count_box.value) if count_box != null else 2,
		"waffe": _get_selected_metadata("E2GroupWeaponOption"),
		"ruestung": _get_selected_metadata("E2GroupArmorOption"),
		"verhalten": _get_selected_metadata("E2GroupBehaviorOption"),
		"streife_weg": _get_selected_metadata("E2GroupPatrolOption"),
	}


func _group_position(scenario, group_id: String) -> Vector2:
	for group_variant in Array(scenario.get("enemy_groups")):
		var group: Dictionary = group_variant
		if String(group.get("group_id", "")) == group_id:
			if group.has("spawn_position"):
				return Vector2(group.get("spawn_position"))
			break
	return Vector2.ZERO


func _on_group_selected(_index: int) -> void:
	if _host == null or bool(_host.get("_is_refreshing_scenario_controls")):
		return
	_host.set("_is_refreshing_scenario_controls", true)
	_refresh_groups_section()
	_host.set("_is_refreshing_scenario_controls", false)


func _on_group_value_changed(_value: float) -> void:
	_apply_group_controls()


func _on_group_option_changed(_index: int) -> void:
	_apply_group_controls()


func _apply_group_controls() -> void:
	if _host == null or bool(_host.get("_is_refreshing_scenario_controls")):
		return
	var scenario = _host.call("_ensure_mission_scenario")
	var group_id: String = _get_selected_metadata("E2GroupOption")
	if scenario == null or group_id.is_empty():
		return
	var before: Array = _group_state(scenario)
	BESTUECKEN.call("write_group", _host.get("_terrain_map_data"), scenario, group_id, _group_position(scenario, group_id), _read_group_controls())
	if JSON.stringify(_group_state(scenario)) == JSON.stringify(before):
		_host.set("_scenario_feedback_text", "Keine Änderung an der Gegnergruppe.")
	else:
		_host.set("_scenario_feedback_text", "Gegnergruppe geändert.")
		_host.call("_mark_scenario_dirty", true)
	refresh()


## Alles, was write_group anfassen kann: Gruppen, Streifenbindungen, Wellen, endlicher Bestand. Taktik in Speicherform,
## weil geladene Gruppen die ausfuehrliche Normalform tragen (z. B. leere Diagnosen), geschriebene die Speicherform.
## Verglichen wird als JSON, weil Listen geladen als PackedStringArray, geschrieben als Array vorliegen koennen.
func _group_state(scenario) -> Array:
	var groups: Array = []
	for group_variant in Array(scenario.get("enemy_groups")):
		var group: Dictionary = Dictionary(group_variant).duplicate(true)
		if group.has("tactics"):
			group["tactics"] = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("serialize_config", group.get("tactics"), Vector2i.ZERO)
		groups.append(group)
	return [groups, Array(scenario.get("patrol_bindings")).duplicate(true),
		Dictionary(scenario.get("wave_config")).duplicate(true), Dictionary(scenario.get("vertical_slice")).duplicate(true)]


## Auswahlliste plus Eintrag fuer den aktuellen Wert, wenn er nicht darin steht ("" = keine Vorgabe, sonst eigene Kennung).
func _with_current(options: Array, current: String, own_label: String) -> Array:
	for entry_variant in options:
		if String(Dictionary(entry_variant).get("value", "")) == current:
			return options
	var result: Array = options.duplicate(true)
	result.append({"value": current, "label": "Keine Vorgabe" if current.is_empty() else "%s (%s)" % [own_label, current]})
	return result


func _on_group_add_pressed() -> void:
	var scenario = _host.call("_ensure_mission_scenario")
	if scenario == null:
		return
	var position = _host.call("_get_required_selected_tile_world_position", "Zuerst ein Feld für den Startpunkt der Gruppe wählen.")
	if position == null:
		return
	var number: int = 1
	var known: Dictionary = {}
	for group_variant in Array(scenario.get("enemy_groups")):
		known[String(Dictionary(group_variant).get("group_id", ""))] = true
	while known.has("%s%02d" % [E2_GROUP_ID_PREFIX, number]):
		number += 1
	var group_id: String = "%s%02d" % [E2_GROUP_ID_PREFIX, number]
	var values: Dictionary = BESTUECKEN.call("read_group", scenario, group_id)
	BESTUECKEN.call("write_group", _host.get("_terrain_map_data"), scenario, group_id, Vector2(position), values)
	_host.set("_scenario_feedback_text", "Gegnergruppe %s hinzugefügt." % group_id)
	_host.call("_mark_scenario_dirty", true)
	refresh()


func _on_group_remove_pressed() -> void:
	var scenario = _host.call("_ensure_mission_scenario")
	var group_id: String = _get_selected_metadata("E2GroupOption")
	if scenario == null or group_id.is_empty():
		return
	var groups: Array = []
	for group_variant in Array(scenario.get("enemy_groups")):
		if String(Dictionary(group_variant).get("group_id", "")) != group_id:
			groups.append(group_variant)
	scenario.set("enemy_groups", groups)
	var bindings: Array = []
	for binding_variant in Array(scenario.get("patrol_bindings")):
		if String(Dictionary(binding_variant).get("target_id", "")) != group_id:
			bindings.append(binding_variant)
	scenario.set("patrol_bindings", bindings)
	_host.set("_scenario_feedback_text", "Gegnergruppe %s entfernt." % group_id)
	_host.call("_mark_scenario_dirty", true)
	refresh()


func _get_current_map_path() -> String:
	return String(_host.get("_current_map_path")).strip_edges() if _host != null else ""


func _get_current_scenario_path() -> String:
	return String(_host.get("_current_scenario_path")).strip_edges() if _host != null else ""


func _is_scenario_dirty() -> bool:
	return bool(_host.get("_scenario_dirty")) if _host != null else false


func _get_scenario_id() -> String:
	if _host == null:
		return ""
	var scenario = _host.get("_mission_scenario")
	return String(scenario.get("scenario_id")).strip_edges() if scenario != null else ""
