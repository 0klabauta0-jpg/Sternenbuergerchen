extends PanelContainer
## Cached presentation over the real Operations command bridge.
const SKIN=preload("res://scripts/ui/smart_mobile_theme.gd")
const DISPLAY=preload("res://scripts/mission/campaign_display_catalog.gd")
const JOBS=preload("res://scripts/mission/singleplayer_job_contract.gd")
const MENU_ICONS=preload("res://scripts/ui/menu_equipment_icons.gd")
const NAV_ICONS=preload("res://scripts/ui/homebase_navigation_icons.gd")
const TACTICAL_UI_THEME=preload("res://scripts/ui/tactical_ui_theme.gd")
## Usability E6: Munition vor dem ersten Einsatz erklären (Magazine kommen von Hand ins Fach, siehe departure_ammo_notice im Laufzeit-Adapter).
const AMMO_NOTE := "Jede Waffe schießt aus den Magazinfächern ihrer Person. Zieh Magazine unter „Leute & Material“ per Drag and Drop in die Fächer; leer geschossene Fächer füllen sich nicht von selbst. Beim Abheben meldet das Spiel leere Fächer."
static var _time_limit_cache: Dictionary = {}

var _screen: WeakRef
var _content: VBoxContainer
var _device: PanelContainer
var _scroll: ScrollContainer
var _actions: HBoxContainer
var _footer_slot: MarginContainer
var _footer_align_pending := false
var _jobs: OptionButton
var _details: Label
var _accept: Button
var _show_map: Button
var _abandon: Button
var _job_id: String = ""
var _signature: String = ""
var _job_cards:VBoxContainer
var _body:GridContainer
var _card_buttons:Dictionary={}
var _visible_job_ids:PackedStringArray=PackedStringArray()
var _objectives:Label
var _detail_card:PanelContainer
var _details_expanded:bool=false
var _footer: PanelContainer
var _picture: TextureRect
var _illustration_column: VBoxContainer
var _dossier_heading: Label
var _summary: Label
var _job_list_rebuilds := 0
var _picture_key := ""
var _empty: Label
var _standing_box: VBoxContainer
var _standing_signature: String = ""
var _standing_entries: Array = []
var _standing_id: String = ""
var _standing_buttons: Dictionary = {}
var _selector: VBoxContainer
var _side_box: VBoxContainer
var _side_heading: Label
var _side_reputation: Label
var _side_empty: Label
var _side_cards: VBoxContainer
var _side_visible_count := 0
var _item_labels: Dictionary = {}
## Geraete-Ansicht im Rahmen (O5b, Entwurf E1b): Reiter oben, Abschnitt KAMPAGNE mit hervorgehobener Auftragskarte und den
## Knoepfen in der Karte, dann LAEUFT GERADE und DAUERAUFTRAEGE. Ohne Geraet (Pruefer, alte Ansicht) bleibt alles wie vorher.
signal help_requested
const CORNERS: GDScript = preload("res://scripts/ui/components/ui_selection_corners.gd")
const RING: GDScript = preload("res://scripts/ui/shell/ui_shell_ring.gd")
const DASHED: GDScript = preload("res://scripts/ui/shell/ui_shell_dashed_frame.gd")
## O6: Zeilenhoehe einer Auftragskarte im Geraet ohne / mit Sperrgrund-Zeile.
const ROW_HEIGHT := 60
const ROW_HEIGHT_REASON := 84
const DEVICE_TABS: Array = [["jobs", "Aufträge"], ["market", "Börse"], ["routes", "Routen"], ["messages", "Nachrichten"], ["help", "Hilfe"]]
var _device_mode := false
var _heading: Label
var _tabs: HBoxContainer
var _reward_label: Label
var _dossier: VBoxContainer
var _accepted_marker: Label
var _campaign_heading: Label
var _card_corners: Control = null
const DEVICE_BUTTON_MIN_W: float = 120.0
var _scroll_gap: Control
var _facts_row: HBoxContainer
var _fact_values: Dictionary = {}
var _fact_columns: Dictionary = {}
var _running_box: VBoxContainer
var _running_heading: Label
var _more_heading: Label
var _reason_label: Label
var _detail_ring: Control
var _device_side_shown := 0
var _issuer_label: Label
var _snap_pending := false
const CARD_WIDTH := 230
const CARD_HEIGHT := 72
const SIDE_CARD_HEIGHT := 140
const STANDING_CARD_HEIGHT := 96
const CARD_NORMAL_BG := UiTokens.SURFACE_2
const CARD_NORMAL_BORDER := UiTokens.LINE
const CARD_HOVER_BG := UiTokens.SURFACE_3
const CARD_HOVER_BORDER := UiTokens.TEXT_DISABLED
const CARD_LOCKED_BG := UiTokens.SURFACE_1
const CARD_LOCKED_BORDER := UiTokens.LINE
const CARD_LOCKED_HOVER_BORDER := UiTokens.TEXT_DISABLED
const CARD_LOCKED_HOVER_BG := UiTokens.SURFACE_2
const CARD_FOCUS_BORDER := UiTokens.AMBER

func configure(screen: Control) -> void:
	_screen = weakref(screen)
	name = "JobBoard"
	theme = SKIN.get_theme()
	add_theme_stylebox_override("panel", SKIN.box("shell"))
	var layout := VBoxContainer.new()
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 6)
	add_child(layout)
	var heading := Label.new()
	heading.text = "SMART MOBILE  /  AUFTRÄGE"
	heading.add_theme_font_override("font", SKIN.HEADING)
	heading.add_theme_font_size_override("font_size", 24)
	layout.add_child(heading)
	_heading = heading
	_build_device_tabs(layout)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	layout.add_child(scroll)
	_scroll = scroll
	_scroll_gap = Control.new()
	_scroll_gap.name = "DeviceScrollGap"
	_scroll_gap.custom_minimum_size = Vector2(0, UiTokens.SPACE_8)
	_scroll_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_gap.visible = false
	# Ausblendkante (Korrektur 1): ueber dem Abstand unter der Liste blendet der Inhalt in die Geraetefarbe aus, ein angeschnittener
	# Eintrag endet so nicht hart am Rand.
	_scroll_gap.draw.connect(func() -> void:
		var fade: float = 28.0
		var width: float = _scroll_gap.size.x
		var clear: Color = Color(UiTokens.SURFACE_1, 0.0)
		_scroll_gap.draw_polygon(PackedVector2Array([Vector2(0, -fade), Vector2(width, -fade), Vector2(width, 0), Vector2(0, 0)]), PackedColorArray([clear, clear, UiTokens.SURFACE_1, UiTokens.SURFACE_1])))
	_scroll_gap.resized.connect(_scroll_gap.queue_redraw)
	layout.add_child(_scroll_gap)
	_device = PanelContainer.new()
	_device.name = "MobileDevice"
	_device.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_device.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_device.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	scroll.add_child(_device)
	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_device.add_child(_content)
	_body = GridContainer.new()
	_body.add_theme_constant_override("h_separation", 12)
	_content.add_child(_body)
	var selector := VBoxContainer.new()
	selector.custom_minimum_size.x = CARD_WIDTH
	_selector = selector
	_body.add_child(selector)
	_jobs = OptionButton.new()
	_jobs.custom_minimum_size.y = 34
	_jobs.fit_to_longest_item = false
	selector.add_child(_jobs)
	_jobs.item_selected.connect(func(index: int): _job_id = String(_jobs.get_item_metadata(index)); _standing_id = ""; _details_expanded = true; refresh())
	# Geraet (O6): LAEUFT GERADE steht ueber allen Listen (angenommene Auftraege, die nicht gerade gross offen sind, und laufende
	# Dauerauftraege), danach WEITERE AUFTRAEGE (uebrige Kampagnenauftraege). Ausserhalb des Geraets bleiben beide Kaesten leer/unsichtbar.
	_running_box = VBoxContainer.new()
	_running_box.name = "RunningOrders"
	_running_box.add_theme_constant_override("separation", 6)
	_running_box.visible = false
	selector.add_child(_running_box)
	_running_heading = _section_label("LÄUFT GERADE")
	_running_heading.name = "RunningOrdersHeading"
	_running_box.add_child(_running_heading)
	_more_heading = _section_label("WEITERE AUFTRÄGE")
	_more_heading.name = "OtherJobsHeading"
	_more_heading.visible = false
	selector.add_child(_more_heading)
	_job_cards = VBoxContainer.new()
	_job_cards.add_theme_constant_override("separation", 6)
	selector.add_child(_job_cards)
	_empty = Label.new()
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size.x = CARD_WIDTH
	selector.add_child(_empty)
	# Nebenauftraege (N1): eigener Abschnitt zwischen Kampagnen- und Dauerauftraegen; ohne definierte Nebenauftraege ausgeblendet.
	_side_box = VBoxContainer.new()
	_side_box.name = "SideJobs"
	_side_box.add_theme_constant_override("separation", 6)
	_side_box.visible = false
	selector.add_child(_side_box)
	_side_heading = Label.new()
	_side_heading.name = "SideJobsHeading"
	_side_heading.text = "Nebenaufträge"
	_side_heading.add_theme_font_size_override("font_size", 16)
	_side_box.add_child(_side_heading)
	_side_reputation = Label.new()
	_side_reputation.name = "SideJobsReputation"
	_side_reputation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_reputation.custom_minimum_size.x = CARD_WIDTH
	_side_reputation.add_theme_font_size_override("font_size", 14)
	_side_box.add_child(_side_reputation)
	_side_empty = Label.new()
	_side_empty.name = "SideJobsEmpty"
	_side_empty.text = "Gerade keine Nebenaufträge."
	_side_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_empty.custom_minimum_size.x = CARD_WIDTH
	_side_box.add_child(_side_empty)
	_side_cards = VBoxContainer.new()
	_side_cards.name = "SideJobCards"
	_side_cards.add_theme_constant_override("separation", 6)
	_side_box.add_child(_side_cards)
	# Dauerauftraege (H3): nur Anzeige unter den normalen Auftraegen, kein Annehmen-Knopf (Annahme beim Haendler).
	_standing_box = VBoxContainer.new()
	_standing_box.name = "StandingOrders"
	_standing_box.add_theme_constant_override("separation", 6)
	selector.add_child(_standing_box)
	_detail_card = PanelContainer.new()
	_detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(_detail_card)
	var dossier := VBoxContainer.new()
	dossier.add_theme_constant_override("separation", 6)
	_detail_card.add_child(dossier)
	_dossier_heading = Label.new()
	_dossier_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_heading.add_theme_font_override("font", SKIN.HEADING)
	_dossier_heading.add_theme_font_size_override("font_size", 21)
	_dossier_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Titelzeile: Titel links, im Geraet (O5b) die Belohnung rechts ("150 Cr").
	var title_row := HBoxContainer.new()
	title_row.name = "DossierTitleRow"
	dossier.add_child(title_row)
	title_row.add_child(_dossier_heading)
	_reward_label = Label.new()
	_reward_label.name = "DossierReward"
	_reward_label.add_theme_font_override("font", SKIN.HEADING)
	_reward_label.add_theme_font_size_override("font_size", 21)
	_reward_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_reward_label.visible = false
	title_row.add_child(_reward_label)
	# Ablaufring (O6): nur bei einem Auftrag mit Frist sichtbar.
	_detail_ring = RING.new()
	_detail_ring.name = "DossierExpiryRing"
	_detail_ring.visible = false
	title_row.add_child(_detail_ring)
	_dossier = dossier
	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_font_size_override("font_size", 16)
	_summary.max_lines_visible = 3
	dossier.add_child(_summary)
	# Sperrgrund (O6, nur Geraet): eigene kleine Zeile, gedaempft, bei gesperrtem Auftrag / Rueckzug / Wartezeit.
	_reason_label = Label.new()
	_reason_label.name = "DeviceReason"
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_label.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	_reason_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	_reason_label.visible = false
	dossier.add_child(_reason_label)
	var briefing_columns := HBoxContainer.new()
	briefing_columns.name = "BriefingColumns"
	briefing_columns.add_theme_constant_override("separation", 12)
	dossier.add_child(briefing_columns)
	_illustration_column = VBoxContainer.new()
	_illustration_column.name = "IllustrationAndObjectives"
	_illustration_column.add_theme_constant_override("separation", 6)
	briefing_columns.add_child(_illustration_column)
	_picture = TextureRect.new()
	_picture.name = "MissionPanorama"
	_picture.custom_minimum_size = Vector2(180, 132)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.tooltip_text = "Gebietsillustration"
	_illustration_column.add_child(_picture)
	_details = Label.new()
	_details.name = "MissionFacts"
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size.x = 155
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	briefing_columns.add_child(_details)
	# Geraet (E1b): drei kleine Spalten unter dem Kurztext (Beschriftung gedaempft, Wert darunter). Nur im Geraet sichtbar.
	_facts_row = HBoxContainer.new()
	_facts_row.name = "DeviceFacts"
	_facts_row.add_theme_constant_override("separation", UiTokens.SPACE_16)
	_facts_row.visible = false
	dossier.add_child(_facts_row)
	# O6: Ort, Auftraggeber, Sprit hin und zurueck (nur mit Daten). "Gefahr" fehlt: es gibt keine Gefahrenangabe je Auftrag im Spielstand.
	# Korrektur 1: kein Umbruch; Beschriftung 14 gedaempft, Wert 16; lange Werte mit Auslassungspunkten und Tooltip. Die Spalte Sprit ist
	# mindestens so breit wie ihre Beschriftung.
	# Korrektur 2: nur zwei Spalten (Ort, Sprit); Werte brechen bei Platzmangel um (kein "..."). Der Auftraggeber steht als eigene
	# gedaempfte Zeile darunter.
	for key: String in ["place", "fuel"]:
		var column := VBoxContainer.new()
		column.name = "Fact_" + key
		column.add_theme_constant_override("separation", 0)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.mouse_filter = Control.MOUSE_FILTER_STOP
		var caption := Label.new()
		caption.name = "Caption"
		caption.text = String({"place": "Ort", "fuel": "Sprit hin und zurück"}[key])
		caption.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		caption.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
		column.add_child(caption)
		var value := Label.new()
		value.name = "Value"
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		column.add_child(value)
		_facts_row.add_child(column)
		_fact_values[key] = value
		_fact_columns[key] = column
	(_fact_columns["fuel"] as Control).visible = false
	_issuer_label = Label.new()
	_issuer_label.name = "DeviceIssuer"
	_issuer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_issuer_label.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	_issuer_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	_issuer_label.visible = false
	dossier.add_child(_issuer_label)
	_objectives = Label.new()
	_objectives.name = "MissionObjectives"
	_objectives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objectives.custom_minimum_size.x = 150
	_objectives.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_illustration_column.add_child(_objectives)
	_detail_card.resized.connect(_layout_dossier)
	# Die ganze Karte ist ein Klickziel (O6): Klick auf eine freie Stelle waehlt den Auftrag (wie ein Klick auf sein Feld in der Liste);
	# die Knoepfe in der Karte bleiben eigene Klickziele und bekommen ihre Klicks zuerst.
	_detail_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_card.gui_input.connect(_on_detail_card_input)
	# Fussleiste: ohne eigenen Rahmen und Innenabstand, damit NUR die Knoepfe als Felder sichtbar sind.
	# Die Knoepfe sind gleich breit (gleiches Streckverhaeltnis, Text wird gekuerzt) und schliessen links und rechts
	# buendig mit dem Inhalt der Karte darueber ab (der Platzhalter folgt der Karte, siehe _align_footer).
	_actions = HBoxContainer.new()
	_actions.name = "JobActions"
	_actions.add_theme_constant_override("separation", 8)
	_footer_slot = MarginContainer.new()
	_footer_slot.name = "JobActionFooterSlot"
	layout.add_child(_footer_slot)
	_footer = PanelContainer.new()
	_footer.name = "JobActionFooter"
	_footer.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_footer_slot.add_child(_footer)
	_footer.visibility_changed.connect(func(): _footer_slot.visible = _footer.visible)
	_footer.add_child(_actions)
	_detail_card.item_rect_changed.connect(_align_footer_later)
	item_rect_changed.connect(_align_footer_later)
	_accept = _button("AcceptJob", "Auftrag annehmen")
	SKIN.primary(_accept)
	# Absicherung (Meldung 25.11.): der Knopf loest beim Druecken aus; ein leichtes Wegrutschen beim Loslassen kostet den Klick nicht.
	_accept.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_accept.pressed.connect(func(): _request("standing_accept", {"order_id": _standing_id}) if not _standing_id.is_empty() else _request("accept_job", {"job_id": _job_id}))
	_show_map = _button("ShowOnMap", "Auf Karte zeigen")
	_show_map.pressed.connect(_show_selected_on_map)
	_abandon = _button("AbandonJob", "Auftrag abbrechen")
	_abandon.pressed.connect(func(): _request("standing_abandon", {"order_id": _standing_id}) if not _standing_id.is_empty() else _request("abandon_job", {"job_id": _job_id}))
	# Geraet (O5b, Entwurf E1b): gruene Marke "Angenommen" vor den Knoepfen, Abschnittszeile "KAMPAGNE" ueber der Karte.
	_accepted_marker = Label.new()
	_accepted_marker.name = "AcceptedMarker"
	_accepted_marker.text = "Angenommen"
	_accepted_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_accepted_marker.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	_accepted_marker.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	_accepted_marker.add_theme_color_override("font_color", UiTokens.INK)
	_accepted_marker.add_theme_stylebox_override("normal", TACTICAL_UI_THEME.new_box(UiTokens.GREEN, UiTokens.GREEN, 0, Vector4(UiTokens.SPACE_8, 2, UiTokens.SPACE_8, 2), UiTokens.RADIUS_CHIP))
	_accepted_marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_accepted_marker.visible = false
	_actions.add_child(_accepted_marker)
	_actions.move_child(_accepted_marker, 0)
	_campaign_heading = _section_label("KAMPAGNE")
	_campaign_heading.name = "CampaignSectionHeading"
	_campaign_heading.visible = false
	_content.add_child(_campaign_heading)
	_content.move_child(_campaign_heading, 0)
	resized.connect(_layout_device)
	_layout_device()

## Reiterzeile des Geraets: Aufträge (aktiv), Routen (Sternkarte), Hilfe (Hilfemenue des Rahmens); Börse und Nachrichten sind
## sichtbar, aber noch ohne Ziel (gesperrt, Tooltip).
func _build_device_tabs(layout: VBoxContainer) -> void:
	_tabs = HBoxContainer.new()
	_tabs.name = "DeviceTabs"
	_tabs.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_tabs.visible = false
	layout.add_child(_tabs)
	for entry: Array in DEVICE_TABS:
		var id: String = String(entry[0])
		var tab := Button.new()
		tab.name = "DeviceTab_" + id
		tab.text = String(entry[1])
		tab.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
		tab.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		var active: bool = id == "jobs"
		var normal: StyleBoxFlat = TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_1, UiTokens.AMBER if active else UiTokens.SURFACE_1, 0, Vector4(UiTokens.SPACE_12, 0, UiTokens.SPACE_12, 0), 0)
		if active:
			normal.border_width_bottom = 2
		var hover: StyleBoxFlat = TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.AMBER if active else UiTokens.SURFACE_2, 0, Vector4(UiTokens.SPACE_12, 0, UiTokens.SPACE_12, 0), 0)
		if active:
			hover.border_width_bottom = 2
		for state: String in ["normal", "pressed", "hover_pressed", "disabled", "focus"]:
			tab.add_theme_stylebox_override(state, normal)
		tab.add_theme_stylebox_override("hover", hover)
		# Bedienbare Reiter normal hell; nur die gesperrten (Börse, Nachrichten) gedaempft (font_disabled_color).
		# Korrektur 1: nur der aktive Reiter hell (TEXT, Amber-Unterstrich), alle anderen einheitlich TEXT_MUTED (auch die gesperrten, sie tragen den Tooltip).
		tab.add_theme_color_override("font_color", UiTokens.TEXT if active else UiTokens.TEXT_MUTED)
		tab.add_theme_color_override("font_hover_color", UiTokens.TEXT)
		tab.add_theme_color_override("font_disabled_color", UiTokens.TEXT_MUTED)
		match id:
			"routes":
				tab.tooltip_text = "Routen auf der Sternkarte"
				tab.pressed.connect(func() -> void: _request("navigate", {"mode": "map"}))
			"help":
				tab.tooltip_text = "Hilfe zeigen"
				tab.pressed.connect(func() -> void: help_requested.emit())
			"market", "messages":
				tab.disabled = true
				tab.tooltip_text = "Kommt später"
		_tabs.add_child(tab)


func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	label.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	return label


## Vom Rahmen beim Oeffnen als Geraet gesetzt (O5b). Schaltet Kopf, Reiter, Kartenreihenfolge und Knoepfe in der Karte um.
func set_device_mode(enabled: bool) -> void:
	if _content == null:
		return
	if enabled == _device_mode:
		return
	_device_mode = enabled
	_heading.visible = not enabled
	_tabs.visible = enabled
	_campaign_heading.visible = enabled
	_illustration_column.visible = not enabled
	# Angaben als drei kleine Spalten statt der Zeilenliste (die Zeilen bleiben als Text in _details, unsichtbar).
	(_details.get_parent() as Control).visible = not enabled
	_facts_row.visible = enabled
	# Etwas Luft unter dem letzten Feld, damit beim Bildlauf nichts am Rand klebt.
	var device_box := StyleBoxEmpty.new()
	device_box.content_margin_bottom = UiTokens.SPACE_8 if enabled else 0
	_device.add_theme_stylebox_override("panel", device_box)
	# Geraet: Abschnitt KAMPAGNE und Kampagnenkarte stehen fest ueber der Liste (ausserhalb des Bildlaufs, die Eckwinkel
	# ragen so nie aus dem sichtbaren Ausschnitt); darunter scrollen Liste und Dauerauftraege.
	var layout: Control = _heading.get_parent() as Control
	_campaign_heading.get_parent().remove_child(_campaign_heading)
	_detail_card.get_parent().remove_child(_detail_card)
	if enabled:
		layout.add_child(_campaign_heading)
		layout.move_child(_campaign_heading, _tabs.get_index() + 1)
		layout.add_child(_detail_card)
		layout.move_child(_detail_card, _tabs.get_index() + 2)
	else:
		_content.add_child(_campaign_heading)
		_content.move_child(_campaign_heading, 0)
		_body.add_child(_detail_card)
	# Knoepfe in die Karte (unter die Angaben, in eigener Breite linksbuendig) bzw. zurueck unter das Fenster (gleich breit).
	# Wichtig: Mit Kuerzen (Auslassungspunkte) oder clip_text zaehlt Godot den Text NICHT zur Mindestbreite – im Geraet daher
	# ohne Kuerzen, damit die Breite = Text + Innenabstand ist (mindestens 120).
	for action: Button in [_accept, _show_map, _abandon]:
		action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if enabled else Control.SIZE_EXPAND_FILL
		action.clip_text = not enabled
		action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if enabled else TextServer.OVERRUN_TRIM_ELLIPSIS
		action.custom_minimum_size.x = DEVICE_BUTTON_MIN_W if enabled else 0.0
		# Korrektur 1: im Geraet alle Knoepfe der Karte H_NORMAL hoch, in der Schrift der Marke (Ueberschriftschrift, halbfett).
		action.custom_minimum_size.y = UiTokens.H_NORMAL if enabled else 34.0
		if enabled:
			action.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
			action.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		else:
			action.remove_theme_font_override("font")
			action.remove_theme_font_size_override("font_size")
	# "Auftrag abbrechen" als Gefahr-Zweitknopf: Rand RED, Text TEXT (E1b).
	if enabled:
		var pad := Vector4(UiTokens.SPACE_16, 0, UiTokens.SPACE_16, 0)
		_abandon.add_theme_stylebox_override("normal", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_1, UiTokens.RED, 1, pad))
		_abandon.add_theme_stylebox_override("hover", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.RED, 1, pad))
		_abandon.add_theme_stylebox_override("pressed", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_3, UiTokens.RED, 1, pad))
		_abandon.add_theme_color_override("font_color", UiTokens.TEXT)
	else:
		for state: String in ["normal", "hover", "pressed"]: _abandon.remove_theme_stylebox_override(state)
		_abandon.remove_theme_color_override("font_color")
	_accepted_marker.custom_minimum_size.y = UiTokens.H_NORMAL if enabled else 0.0
	# Karte: Titel und Lohn 20, Kurztext 14 gedaempft (max. 2 Zeilen), Zeilentitel 16, Unterzeilen 14.
	for big: Label in [_dossier_heading, _reward_label]:
		big.add_theme_font_size_override("font_size", UiTokens.FONT_20 if enabled else 21)
		big.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD) if enabled else SKIN.HEADING)
	# Marke "Angenommen" (Korrektur 2): GREEN als Rand und Text auf SURFACE_2 statt voller gruener Flaeche.
	_accepted_marker.add_theme_color_override("font_color", UiTokens.GREEN if enabled else UiTokens.INK)
	_accepted_marker.add_theme_stylebox_override("normal", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2 if enabled else UiTokens.GREEN, UiTokens.GREEN, 1, Vector4(UiTokens.SPACE_12, 2, UiTokens.SPACE_12, 2), UiTokens.RADIUS_CHIP))
	# Abstaende (Korrektur 2): Abschnitte SPACE_16 (Abstand SPACE_8 plus Kopfrand SPACE_8), Zeilen und Kopf-zu-Inhalt SPACE_8.
	var gap: int = UiTokens.SPACE_8 if enabled else 6
	_selector.add_theme_constant_override("separation", gap)
	for list: BoxContainer in [_job_cards, _side_cards, _running_box, _standing_box, _side_box]:
		list.add_theme_constant_override("separation", gap)
	(_heading.get_parent() as BoxContainer).add_theme_constant_override("separation", gap)
	for section: Label in [_running_heading, _more_heading, _side_heading, _campaign_heading]:
		if enabled:
			var head_box := StyleBoxEmpty.new()
			head_box.content_margin_top = UiTokens.SPACE_8
			section.add_theme_stylebox_override("normal", head_box)
		else:
			section.remove_theme_stylebox_override("normal")
	_summary.max_lines_visible = 2 if enabled else 3
	_summary.add_theme_font_size_override("font_size", UiTokens.FONT_14 if enabled else UiTokens.FONT_16)
	if enabled: _summary.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	else: _summary.remove_theme_color_override("font_color")
	# Unten etwas Abstand unter der scrollenden Liste, damit ein angeschnittener Eintrag nicht am Geraeterand klebt.
	_scroll_gap.visible = enabled
	# O6: Abschnittszeilen im Geraet in Grossbuchstaben und gedaempft (wie KAMPAGNE), ausserhalb wie bisher.
	_side_heading.text = "NEBENAUFTRÄGE" if enabled else "Nebenaufträge"
	if enabled:
		_side_heading.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
		_side_heading.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	else:
		_side_heading.remove_theme_font_override("font")
		_side_heading.remove_theme_color_override("font_color")
		_running_box.visible = false
		_more_heading.visible = false
	_footer_slot.get_parent().remove_child(_footer_slot)
	if enabled:
		_dossier.add_child(_footer_slot)
		for side: String in ["margin_left", "margin_right"]:
			_footer_slot.add_theme_constant_override(side, 0)
		_detail_card.add_theme_stylebox_override("panel", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_16, UiTokens.SPACE_16, UiTokens.SPACE_16)))
		_details_expanded = true
	else:
		(_heading.get_parent() as Control).add_child(_footer_slot)
		_detail_card.remove_theme_stylebox_override("panel")
	_standing_signature = ""
	_signature = ""
	refresh()


func is_device_mode() -> bool:
	return _device_mode


## Hoehe, die das Geraet fuer seinen ganzen Inhalt braucht (Reiter + Inhalt + Fussleiste); der Rahmen begrenzt sie.
func device_content_height() -> float:
	if _content == null:
		return 0.0
	var height: float = _content.get_combined_minimum_size().y + float(UiTokens.SPACE_8)
	if _tabs != null and _tabs.visible:
		height += _tabs.get_combined_minimum_size().y + 6.0
	if _heading != null and _heading.visible:
		height += _heading.get_combined_minimum_size().y + 6.0
	return height


func _layout_device() -> void:
	if _device == null: return
	if _device_mode:
		var bar: float = _scroll.get_v_scroll_bar().get_combined_minimum_size().x if _scroll != null else 0.0
		_device.custom_minimum_size.x = maxf(size.x - bar - 4.0, 280)
		_body.columns = 1
		_jobs.visible = false
		# Geraet (O6): die Karten entscheiden einzeln (die gerade gross offene steht nur oben in der Karte); ein Kasten ohne sichtbare Karte braucht keinen Platz.
		_job_cards.visible = true
		_snap_later()
		_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	# Platz fuer die senkrechte Bildlaufleiste freihalten: sonst ist der Inhalt um ihre Breite zu breit und die Liste
	# rutscht seitlich (unsichtbarer waagerechter Bildlauf), sobald die Liste laenger als die Tafel ist (N1, 28.11.).
	var bar_width: float = _scroll.get_v_scroll_bar().get_combined_minimum_size().x if _scroll != null else 0.0
	_device.custom_minimum_size.x = maxf(size.x - 20 - bar_width, 280)
	_body.columns = 2 if size.x >= 640 and _details_expanded else 1
	_job_cards.visible = size.x >= 640 or not _details_expanded
	_jobs.visible = size.x < 640 and _details_expanded
	# Schmale Ansicht: eine Spalte, die Felder fuellen die ganze Breite der Liste.
	_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _body.columns == 1 else Control.SIZE_FILL
	_layout_dossier()

func _layout_dossier() -> void:
	if _illustration_column == null: return
	# Schmales Geraet (O5b: Smart Mobile 520 breit): das Bild etwas schmaler, damit die Angaben daneben lesbar breit bleiben.
	if size.x < 640.0:
		_illustration_column.custom_minimum_size.x = clampf((_detail_card.size.x - 32.0) * 0.36, 150.0, 300.0)
	else:
		_illustration_column.custom_minimum_size.x = clampf((_detail_card.size.x - 32.0) * 0.5, 180.0, 300.0)

func _button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size.y = 34
	# Der Knopf fuellt die Fussleiste (mehrere teilen sich die Breite gleichmaessig): sichtbare Flaeche = Klickflaeche.
	# Langer Text wird mit Auslassungspunkten gekuerzt und steht voll im Tooltip.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = 1.0
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = text
	_actions.add_child(button)
	return button

func _align_footer_later() -> void:
	if _footer_align_pending: return
	_footer_align_pending = true
	_align_footer.call_deferred()

func _align_footer() -> void:
	_footer_align_pending = false
	if _footer_slot == null or _detail_card == null or not is_inside_tree() or _device_mode: return
	var style: StyleBox = _detail_card.get_theme_stylebox("panel")
	var host: Rect2 = (_footer_slot.get_parent() as Control).get_global_rect()
	var card: Rect2 = _detail_card.get_global_rect()
	var left := maxi(0, roundi(card.position.x + style.get_margin(SIDE_LEFT) - host.position.x))
	var right := maxi(0, roundi(host.end.x - (card.end.x - style.get_margin(SIDE_RIGHT))))
	if _footer_slot.get_theme_constant("margin_left") != left: _footer_slot.add_theme_constant_override("margin_left", left)
	if _footer_slot.get_theme_constant("margin_right") != right: _footer_slot.add_theme_constant_override("margin_right", right)

func _request(operation: String, payload: Dictionary) -> Dictionary:
	var screen: Control = _screen.get_ref()
	var result: Dictionary = screen.call("request_operation", operation, payload)
	refresh()
	return result

func _show_selected_on_map() -> void:
	var campaign: Dictionary = _snapshot()
	var job: Dictionary = Dictionary(campaign.get("jobs", {}).get(_job_id, {}))
	if job.is_empty():
		return
	var result: Dictionary = _request("select_destination", {"location_id": String(job.location_id), "job_id": _job_id if String(job.get("status", "")) in ["accepted", "active"] else ""})
	if result.get("ok", false):
		_request("navigate", {"mode": "map"})

func _snapshot() -> Dictionary:
	var screen: Control = _screen.get_ref()
	return Dictionary(screen.call("get_operations_snapshot").get("singleplayer", {}).get("campaign", {}))

func refresh() -> void:
	if _content == null:
		return
	var screen: Control = _screen.get_ref()
	var singleplayer: Dictionary = screen.call("get_operations_snapshot").get("singleplayer", {})
	var campaign: Dictionary = singleplayer.get("campaign", {})
	var jobs: Dictionary = campaign.get("jobs", {})
	var availability: Dictionary = campaign.get("job_availability", {})
	var travel: Dictionary = singleplayer.get("space_travel", {})
	_refresh_standing_orders(Array(campaign.get("standing_orders", [])))
	# Verschwindet der gewaehlte Dauerauftrag, wird die Wahl zurueckgesetzt (sonst blieben alle Auftragsfelder grau).
	if not _standing_id.is_empty() and _standing_entry(_standing_id).is_empty(): _standing_id = ""
	var signature: String = JSON.stringify([jobs, availability, campaign.get("reputation", {}), campaign.get("factions", {})])
	if signature != _signature:
		_signature = signature
		_job_list_rebuilds += 1
		var focused_job := ""
		for id: String in _card_buttons:
			if _card_buttons[id].has_focus(): focused_job = id; break
		_jobs.clear()
		for child:Node in _job_cards.get_children():_job_cards.remove_child(child);child.queue_free()
		# Geraet (O6): angenommene Karten koennen im Kasten LAEUFT GERADE stehen.
		for old_card: Variant in _card_buttons.values():
			if is_instance_valid(old_card) and (old_card as Node).get_parent() == _running_box:
				_running_box.remove_child(old_card as Node)
				(old_card as Node).queue_free()
		_card_buttons.clear()
		_visible_job_ids.clear()
		for child:Node in _side_cards.get_children():_side_cards.remove_child(child);child.queue_free()
		_side_visible_count = 0
		for id in jobs:
			# Nebenauftrag in der Sperrzeit: grau sichtbar mit Restzeit (visible bleibt false, damit Sternkarte und Annahme ihn nicht kennen).
			if not bool(Dictionary(availability.get(id, {})).get("visible", false)) and not (bool(jobs[id].get("side", false)) and bool(Dictionary(availability.get(id, {})).get("waiting", false))): continue
			_visible_job_ids.append(String(id))
			_jobs.add_item(String(jobs[id].title))
			_jobs.set_item_metadata(_jobs.item_count - 1, id)
			var is_side_card: bool = bool(jobs[id].get("side", false))
			var card:=Button.new();card.name=("SideJobCard_" if is_side_card else "JobCard_")+String(id);card.text=String(jobs[id].title);card.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			card.custom_minimum_size=Vector2(CARD_WIDTH,SIDE_CARD_HEIGHT if is_side_card else CARD_HEIGHT)
			if is_side_card:
				_side_cards.add_child(card)
				_side_visible_count += 1
			else:
				_job_cards.add_child(card)
			card.alignment=HORIZONTAL_ALIGNMENT_LEFT;card.icon=MENU_ICONS.get_icon("satellite_chip");card.expand_icon=true;card.add_theme_constant_override("icon_max_width",30)
			if _device_mode:
				# Geraet (O6): Zeile wie die Dauerauftraege (Titel, Ort, Sperrgrund, Lohn rechts, Ring bei Frist); der Knopf selbst traegt keinen Text.
				card.text = ""
				card.icon = null
				card.custom_minimum_size = Vector2(CARD_WIDTH, ROW_HEIGHT)
				_build_card_row(card)
			# Das ganze Feld ist der Treffer (Maus ueberall im Feld, Fokus + Enter); das Zeichen vor dem Titel ist nur Zierde.
			var locked_card: bool = bool(Dictionary(availability.get(id, {})).get("shown_as_locked", false)) or bool(Dictionary(availability.get(id, {})).get("waiting", false)) or bool(jobs[id].get("locked", false))
			_style_card(card, locked_card)
			var target_id:String=String(id)
			card.pressed.connect(_toggle_job_details.bind(target_id))
			_card_buttons[target_id]=card
		if not _visible_job_ids.has(_job_id):
			_job_id = String(_visible_job_ids[0]) if not _visible_job_ids.is_empty() else ""
		if _card_buttons.has(focused_job): _card_buttons[focused_job].call_deferred("grab_focus")
	# Nebenauftraege haben ihren eigenen Abschnitt: der Leertext gilt nur den Kampagnenauftraegen.
	_empty.visible = _visible_job_ids.size() - _side_visible_count <= 0
	_empty.text = "Zurzeit keine verfügbaren Aufträge."
	if _visible_job_ids.is_empty(): _details_expanded = false
	_refresh_side_section(jobs, campaign)
	if _empty.visible:
		for id: String in jobs:
			if bool(jobs[id].get("side", false)): continue
			if String(jobs[id].get("status", "")) == "failed":
				_empty.text += "\n" + String(Dictionary(availability.get(id, {})).get("message", ""))
				break
	for index in range(_jobs.item_count):
		if String(_jobs.get_item_metadata(index)) == _job_id:
			_jobs.select(index)
	# Dauerauftrag offen: keine Auswahl im Feld, damit man in der schmalen Ansicht auch denselben Auftrag wieder waehlen kann (item_selected kommt dann).
	if not _standing_id.is_empty() and _jobs.selected != -1:
		_jobs.select(-1)
	var job: Dictionary = jobs.get(_job_id, {})
	for id:String in _card_buttons:
		if _device_mode:
			_card_buttons[id].modulate = Color.WHITE
			_fill_job_row(_card_buttons[id], Dictionary(jobs[id]), Dictionary(availability.get(id, {})), campaign)
			continue
		_card_buttons[id].modulate=Color.WHITE if id==_job_id and _standing_id.is_empty() else UiTokens.TEXT_MUTED
		var opened: bool = id==_job_id and _details_expanded and _standing_id.is_empty()
		_card_buttons[id].icon = NAV_ICONS.get_icon("nav_collapse" if opened else "nav_expand")
		_card_buttons[id].add_theme_constant_override("icon_max_width", 16)
		if bool(jobs[id].get("side", false)):
			_card_buttons[id].text = String(jobs[id].title) + "\n" + _side_card_lines(jobs[id], Dictionary(availability.get(id, {})), campaign)
		else:
			_card_buttons[id].text = String(jobs[id].title) + "\n" + _lock_text(availability, id, _status_text(jobs[id]))
	var status: String = String(job.get("status", "offered"))
	var locations: Dictionary = campaign.get("locations", {})
	var location_id := String(job.get("location_id", ""))
	var location: Dictionary = locations.get(location_id, {})
	var picture_key := _job_id + "|" + location_id
	if picture_key != _picture_key:
		_picture_key = picture_key
		_picture.texture = SKIN.job_picture(_job_id, location_id)
		# Preserve the entire dish and broken solar panels within the compact band.
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if _job_id == "satellite_recovery" else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dossier_heading.text = String(job.get("title", "Aufträge"))
	_summary.text = String(job.get("description", ""))
	_summary.tooltip_text = _summary.text
	_summary.visible = not _summary.text.is_empty() and not _summary.text.contains("Bestätigten Fortschritt im Auftrag verfolgen.")
	_details.text = "Zielort: %s\nStatus: %s\nBelohnung: %d Credits" % [DISPLAY.location_name(location_id, location), "Vorherigen Auftrag abschließen" if bool(job.get("locked",false)) else _lock_text(availability, _job_id, _status_text(job)), int(Dictionary(job.get("reward", {})).get("credits", 0))]
	var issuer:Dictionary=JOBS.get_issuer_for_job(_job_id)
	if not issuer.is_empty():_details.text="Auftraggeber: %s\n\n%s"%[String(issuer.display_name),_details.text]
	var briefing:Dictionary=JOBS.get_briefing(_job_id,campaign,singleplayer.get("space_travel",{}))
	var body_name:String=String(briefing.get("body_name",""))
	if not body_name.is_empty():
		_details.text="Himmelskörper: %s (%s)\nEinsatzgebiet: %s\nStatus: %s\nBelohnung: %d Credits"%[body_name,String(briefing.get("body_kind","")),String(briefing.get("site_label",location.get("name","—"))),_lock_text(availability,_job_id,_status_text(job)),int(Dictionary(job.get("reward",{})).get("credits",0))]
		if not issuer.is_empty():_details.text+="\nAuftraggeber: "+String(issuer.display_name)
	if bool(job.get("side", false)):
		_details.text = _side_facts(job, Dictionary(availability.get(_job_id, {})), campaign)
	# Geraet: Spalten aus denselben Daten (Ort, Auftraggeber, Sprit hin und zurueck); Belohnung steht im Titel, der Sperrgrund in einer eigenen Zeile.
	if _device_mode:
		var place: String = DISPLAY.location_name(location_id, location)
		if not body_name.is_empty():
			place = "%s · %s" % [body_name, String(briefing.get("site_label", location.get("name", "—")))]
		_set_fact("place", place)
		var issuer_name: String = String(issuer.get("display_name", "")) if not issuer.is_empty() else (_side_faction_name(job, campaign) if bool(job.get("side", false)) else "—")
		var issuer_text: String = "Auftraggeber: " + issuer_name if issuer_name != "—" else ""
		if _issuer_label.text != issuer_text: _issuer_label.text = issuer_text
		_fill_fuel_fact(location_id, travel)
		# Kurztext unter dem Titel (E1b): hat der Auftrag nur den Platzhalter-Satz, stehen die Ziele (max. 2 Zeilen, gedaempft).
		if not _summary.visible and not Array(briefing.get("objectives", [])).is_empty():
			_summary.text = ", ".join(PackedStringArray(briefing.get("objectives", []))) + "."
			_summary.tooltip_text = _summary.text
			_summary.visible = true
	# Block C1 (30.11.): Geraet zeigt fuer die Kampagnenauftraege einen Auftragssatz mit Ortsnamen (data/campaign_job_leads.json);
	# bei Einfuehrungsauftraegen steht ueber den Zielen "Dies ist eine Einfuehrungsmission – ich zeige dir jeden Schritt."
	var lead: Dictionary = _job_lead(_job_id) if _device_mode else {}
	if not String(lead.get("lead", "")).is_empty():
		_summary.text = String(lead.lead)
		_summary.tooltip_text = _summary.text
		_summary.visible = true
	var objectives:PackedStringArray=PackedStringArray()
	for objective:String in briefing.get("objectives",[]):objectives.append("- "+objective)
	_objectives.text="ZIELE\n" + "\n".join(objectives) if not objectives.is_empty() else ""
	# Usability E3/E6: Einsatzzeit und (beim ersten Auftrag) Munition erklären, bevor der Auftrag angenommen wird.
	var time_note: String = mission_time_note(String(job.get("scenario_id", "")))
	if not _objectives.text.is_empty() and not time_note.is_empty():
		_objectives.text += "\n\nEINSATZZEIT\n" + time_note
	if not _objectives.text.is_empty() and _job_id == "satellite_recovery":
		_objectives.text += "\n\nMUNITION\n" + AMMO_NOTE
	if bool(lead.get("intro", false)) and not _objectives.text.is_empty():
		_objectives.text = String(_job_leads.get("intro_sentence", "")) + "\n\n" + _objectives.text
	var campaign_mode := String(singleplayer.get("mode", "")) == "campaign"
	_accept.disabled = not bool(Dictionary(availability.get(_job_id, {})).get("can_accept", false))
	_accept.text = "Erneut annehmen" if campaign_mode and status == "failed" else "Auftrag annehmen"
	# Der Text kann gekuerzt erscheinen: der Tooltip nennt ihn voll; ist der Knopf gesperrt, steht dort der Grund (bestehende Zusage).
	var accept_message := String(Dictionary(availability.get(_job_id, {})).get("message", ""))
	_accept.tooltip_text = (_accept.text + " – danach zeigt dir der Pfeil den nächsten Schritt") if accept_message.is_empty() else accept_message
	_show_map.disabled = not status in ["accepted", "active", "completed"]
	# Geraet (E1b): "Auf Karte zeigen" ist auch vor der Annahme ein normaler Zweitknopf (zeigt den Zielort, ohne Auftrag).
	if _device_mode and not location_id.is_empty():
		_show_map.disabled = false
	_show_map.text = "Ort erneut besuchen" if status == "completed" else "Auf Karte zeigen"
	_show_map.tooltip_text = _show_map.text
	_abandon.disabled = not status in ["accepted", "active"]
	# Dauerauftrag gewaehlt: dieselbe grosse Ansicht, gefuellt aus dem Eintrag des Besitzers; keine Annehmen-Knoepfe (Annahme beim Haendler).
	var standing_entry: Dictionary = _standing_entry(_standing_id)
	var standing_open: bool = not standing_entry.is_empty()
	_picture.visible = not standing_open
	if standing_open:
		_dossier_heading.text = String(standing_entry.get("title", ""))
		_summary.text = _standing_message(standing_entry)
		_summary.tooltip_text = _summary.text
		_summary.visible = true
		_details.text = _standing_facts(standing_entry)
		_objectives.text = ""
	# Kopfgeld-Dauerauftrag: im Smart Mobile annehmen und abgeben (Fracht-Dauerauftraege bleiben beim Haendler, ohne Knoepfe).
	var bounty_open: bool = standing_open and String(standing_entry.get("kind", "")) == "bounty"
	_show_map.visible = not standing_open
	if bounty_open:
		var bounty_active: bool = String(standing_entry.get("status", "")) == "active"
		_accept.text = "Auftrag annehmen"
		_accept.disabled = bounty_active
		_accept.tooltip_text = "Rebellen hetzen annehmen: 50 Credits je ausgeschaltetem Gegner"
		_abandon.text = "Auftrag abgeben"
		_abandon.disabled = not bounty_active
		_abandon.tooltip_text = _abandon.text
	else:
		var side_selected: bool = bool(job.get("side", false))
		_abandon.text = "Auftrag abgeben" if side_selected else "Auftrag abbrechen"
		_abandon.tooltip_text = "Auftrag abgeben: er kommt nach der Sperrzeit wieder ins Angebot." if side_selected else _abandon.text  # nach der Kopfgeld-Karte nicht den alten Tooltip behalten (Nachpruefung S3)
		_accept.tooltip_text = _accept.text if accept_message.is_empty() else accept_message
	# O5b (E1): "Auftrag annehmen" nur bei einem nicht angenommenen Auftrag, "Auftrag abbrechen"/"abgeben" nur bei einem angenommenen.
	# Die Knoten bleiben (gesperrt/frei wie bisher), nur das jeweils unpassende ist ausgeblendet.
	var taken: bool = String(standing_entry.get("status", "")) == "active" if bounty_open else status in ["accepted", "active"]
	_accept.visible = not taken and (bounty_open or status != "completed")
	_abandon.visible = taken
	if _device_mode:
		_arrange_device_lists(jobs)
		_apply_device_card(job, standing_open, taken, Dictionary(availability.get(_job_id, {})), campaign)
	_detail_card.visible=_details_expanded;_objectives.visible=_details_expanded and not standing_open;_actions.visible=_details_expanded and (not standing_open or bounty_open)
	_footer.visible = _details_expanded and (not standing_open or bounty_open)
	_layout_device()

## Geraet: Abschnittszeile, Belohnung rechts im Titel, gruene Marke "Angenommen", Eckwinkel um die Kampagnenkarte,
## Nebenauftraege nur, wenn es welche gibt.
func _apply_device_card(job: Dictionary, standing_open: bool, taken: bool, entry: Dictionary, campaign: Dictionary) -> void:
	var side_selected: bool = bool(job.get("side", false))
	_campaign_heading.text = "DAUERAUFTRAG" if standing_open else ("NEBENAUFTRAG" if side_selected else "KAMPAGNE")
	var credits: int = int(Dictionary(job.get("reward", {})).get("credits", 0))
	_reward_label.text = "%d Credits" % credits if credits > 0 and not standing_open else ""
	_reward_label.visible = not _reward_label.text.is_empty()
	_accepted_marker.visible = taken
	# Nebenauftraege: ohne sichtbare Karte (nur der gerade gross offene) braucht der Abschnitt keinen Platz.
	_side_box.visible = _side_box.visible and _side_visible_count > 0 and _device_side_shown > 0
	# Sperrgrund und Frist der gewaehlten Karte.
	var standing_entry: Dictionary = _standing_entry(_standing_id) if standing_open else {}
	var reason: String = ""
	var deadline: Dictionary = {}
	if standing_open:
		if String(standing_entry.get("status", "")) in ["locked", "unavailable"]: reason = _standing_message(standing_entry)
		# Ort der Karte = Weg des Auftrags; Auftraggeber und Sprit gibt es fuer Dauerauftraege nicht.
		var locations: Dictionary = Dictionary(campaign.get("locations", {}))
		var origin: String = String(standing_entry.get("origin", ""))
		var destination: String = String(standing_entry.get("destination", ""))
		var route: String = DISPLAY.location_name(origin, Dictionary(locations.get(origin, {})))
		if not destination.is_empty(): route += " → " + DISPLAY.location_name(destination, Dictionary(locations.get(destination, {})))
		_set_fact("place", route)
	else:
		reason = _job_reason(job, entry, false)
		deadline = _deadline(job, entry)
	_summary.visible = _summary.visible and not (standing_open and not reason.is_empty())
	if _reason_label.text != reason: _reason_label.text = reason
	_reason_label.visible = not reason.is_empty()
	_issuer_label.visible = not standing_open and not _issuer_label.text.is_empty()
	if standing_open: (_fact_columns["fuel"] as Control).visible = false
	_detail_ring.visible = not deadline.is_empty()
	if not deadline.is_empty():
		_detail_ring.call("set_fraction", float(deadline.fraction))
		_detail_ring.tooltip_text = String(deadline.tooltip)
	var want_corners: bool = _details_expanded and (standing_open or not job.is_empty())
	if want_corners and (_card_corners == null or not is_instance_valid(_card_corners)):
		_card_corners = CORNERS.new().configure(10, 2, 3).attach(_detail_card)
	elif not want_corners and _card_corners != null and is_instance_valid(_card_corners):
		_card_corners.queue_free()
		_card_corners = null


## Nebenauftraege (N1): Abschnitt ein-/ausblenden, Rufzeile setzen. Die Karten baut refresh() bei Signaturwechsel.
func _refresh_side_section(jobs: Dictionary, campaign: Dictionary) -> void:
	var defined := false
	for id: String in jobs:
		if bool(jobs[id].get("side", false)): defined = true; break
	_side_box.visible = defined
	_side_cards.visible = _side_visible_count > 0
	_side_empty.visible = _side_visible_count == 0
	var reputation_text := _side_reputation_text(campaign)
	if _side_reputation.text != reputation_text: _side_reputation.text = reputation_text
	_side_reputation.visible = not reputation_text.is_empty()

## "Ruf: Verwaltung 5 · Müllers Hof 0 · Templer −3 · Shady Lab 10" (Reihenfolge wie die Fraktionen im Kampagnenstand).
func _side_reputation_text(campaign: Dictionary) -> String:
	var factions: Dictionary = Dictionary(campaign.get("factions", {}))
	if factions.is_empty(): return ""
	var reputation: Dictionary = Dictionary(campaign.get("reputation", {}))
	var parts: PackedStringArray = PackedStringArray()
	for faction_id: String in factions:
		parts.append("%s %s" % [String(factions[faction_id]), _signed(int(reputation.get(faction_id, 0)), false)])
	return "Ruf: " + " · ".join(parts)

func _signed(value: int, with_plus: bool) -> String:
	if value < 0: return "−%d" % -value
	if with_plus and value > 0: return "+%d" % value
	return "%d" % value

func _item_label(item_id: String) -> String:
	if _item_labels.is_empty():
		_item_labels = load("res://scripts/ui/components/personnel_inventory_panel.gd").LABELS
	return String(_item_labels.get(item_id, item_id))

## "100 Cr · Leichte Rüstung · 2× Rakete · 1 neue Person · Ruf Verwaltung +5"
func _side_reward_text(job: Dictionary, campaign: Dictionary) -> String:
	var reward: Dictionary = Dictionary(job.get("reward", {}))
	var parts: PackedStringArray = PackedStringArray()
	if int(reward.get("credits", 0)) > 0: parts.append("%d Credits" % int(reward.credits))
	for entry: Variant in Array(reward.get("items", [])):
		if typeof(entry) != TYPE_DICTIONARY: continue
		var quantity := int(Dictionary(entry).get("quantity", 1))
		var label := _item_label(String(Dictionary(entry).get("item_id", "")))
		parts.append(label if quantity <= 1 else "%d× %s" % [quantity, label])
	if not String(reward.get("blueprint_id", "")).is_empty(): parts.append("Bauplan " + String(reward.blueprint_id))
	var recruits := int(reward.get("recruits", 0))
	if recruits == 1: parts.append("1 neue Person")
	elif recruits > 1: parts.append("%d neue Personen" % recruits)
	var factions: Dictionary = Dictionary(campaign.get("factions", {}))
	var gains: Dictionary = Dictionary(reward.get("reputation", {}))
	for faction_id: String in gains:
		if int(gains[faction_id]) != 0:
			parts.append("Ruf %s %s" % [String(factions.get(faction_id, faction_id)), _signed(int(gains[faction_id]), true)])
	return " · ".join(parts) if not parts.is_empty() else "keine"

## Zustandszeile: Sperrgrund (Wortlaut des Kampagnenstands) oder Status, Rest des Angebots, bisherige Abschluesse.
func _side_state_text(job: Dictionary, entry: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var status := String(job.get("status", "offered"))
	if bool(entry.get("waiting", false)):
		# Sperrzeit nach Abschluss, Aufgabe oder abgelaufenem Angebot: grau, mit Restzeit.
		var wait := maxi(1, int(entry.get("wait_landings", 1)))
		parts.append("Wieder verfügbar in %d Heimlandung%s" % [wait, "" if wait == 1 else "en"])
		var done_waiting := int(job.get("completions", 0))
		if done_waiting > 0: parts.append("Schon %d× erledigt" % done_waiting)
		return "\n".join(parts)
	if bool(entry.get("shown_as_locked", false)) and not String(entry.get("message", "")).is_empty():
		parts.append("Gesperrt: " + String(entry.message))
	elif status != "offered":
		parts.append(_status_text(job))
	var left := int(entry.get("landings_left", -1))
	if status == "offered" and left >= 0:
		parts.append("Angebot noch %d Heimlandung%s" % [left, "" if left == 1 else "en"])
	var done := int(job.get("completions", 0))
	if done > 0: parts.append("Schon %d× erledigt" % done)
	return "\n".join(parts) if not parts.is_empty() else _status_text(job)

func _side_faction_name(job: Dictionary, campaign: Dictionary) -> String:
	var faction_id := String(job.get("faction", ""))
	return String(Dictionary(campaign.get("factions", {})).get(faction_id, faction_id))

func _side_card_lines(job: Dictionary, entry: Dictionary, campaign: Dictionary) -> String:
	var location_id := String(job.get("location_id", ""))
	var place: String = DISPLAY.location_name(location_id, Dictionary(Dictionary(campaign.get("locations", {})).get(location_id, {})))
	return "%s · %s\n%s\n%s" % [_side_faction_name(job, campaign), place, _side_reward_text(job, campaign), _side_state_text(job, entry)]

func _side_facts(job: Dictionary, entry: Dictionary, campaign: Dictionary) -> String:
	var location_id := String(job.get("location_id", ""))
	var place: String = DISPLAY.location_name(location_id, Dictionary(Dictionary(campaign.get("locations", {})).get(location_id, {})))
	return "Auftraggeber: %s\nZielort: %s\nStatus: %s\nBelohnung: %s" % [_side_faction_name(job, campaign), place, _side_state_text(job, entry).replace("\n", " · "), _side_reward_text(job, campaign)]

## Dauerauftraege (H3) unter den normalen Auftraegen: Titel, darunter der Satz des Besitzers; gesperrt und nicht verfuegbar mit "Gesperrt: ".
## Baut nur neu, wenn sich der Snapshot aendert (die Sperrzeit tickt im Sekundentakt). Ohne Eintraege (Skirmish, alter Stand) bleibt der Block leer.
func _refresh_standing_orders(entries: Array) -> void:
	_standing_entries = entries.duplicate(true)
	# Die Felder werden nur neu gebaut, wenn sich Reihenfolge/Kennungen aendern. Tickende Werte (Sperrzeit) aendern Text und Zustand
	# der vorhandenen Felder an Ort und Stelle: dieselben Knoten, kein verlorener Klick, kein Flackern.
	var ids: Array = []
	for entry: Dictionary in entries:
		ids.append(String(entry.get("id", "")))
		# Geraet: laufende Auftraege stehen in einem eigenen Abschnitt, ein Wechsel des Zustands baut die Felder neu.
		if _device_mode: ids.append(String(entry.get("status", "")))
	var signature: String = JSON.stringify(ids)
	if signature == _standing_signature:
		for entry: Dictionary in entries:
			var existing: Button = _standing_buttons.get(String(entry.get("id", "")), null)
			if existing == null: continue
			if _device_mode:
				_fill_standing_row(existing, entry)
			else:
				var text: String = String(entry.get("title", "")) + "\n" + _standing_message(entry)
				if existing.text != text: existing.text = text
			var locked: bool = String(entry.get("status", "")) in ["locked", "unavailable"]
			if locked != bool(existing.get_meta("locked", false)): _style_card(existing, locked)
		return
	_standing_signature = signature
	var focused_standing := ""
	# Geraet (O6): laufende Dauerauftraege stehen im Kasten LAEUFT GERADE, auch sie werden neu gebaut.
	for old_line: Variant in _standing_buttons.values():
		if is_instance_valid(old_line) and (old_line as Node).get_parent() == _running_box:
			if (old_line as Button).has_focus(): focused_standing = String((old_line as Node).name)
			_running_box.remove_child(old_line as Node)
			(old_line as Node).queue_free()
	_standing_buttons.clear()
	for child: Node in _standing_box.get_children():
		if child is Button and (child as Button).has_focus(): focused_standing = String(child.name)
		_standing_box.remove_child(child)
		child.queue_free()
	if entries.is_empty(): return
	var ordered: Array = entries
	if _device_mode:
		# Geraet (E1b): zuerst LAEUFT GERADE (angenommene Dauerauftraege), dann DAUERAUFTRAEGE.
		var running: Array = entries.filter(func(entry: Dictionary) -> bool: return String(entry.get("status", "")) == "active")
		var rest: Array = entries.filter(func(entry: Dictionary) -> bool: return String(entry.get("status", "")) != "active")
		ordered = running + rest
	# Index des ersten nicht laufenden Eintrags: dort steht die Zeile "Daueraufträge" (-1 = alle laufen, keine Zeile).
	var rest_start: int = -1
	for index in ordered.size():
		if not _device_mode or String(Dictionary(ordered[index]).get("status", "")) != "active":
			rest_start = index
			break
	var entry_index: int = 0
	for entry: Dictionary in ordered:
		if entry_index == rest_start:
			var heading: Label = _section_label("DAUERAUFTRÄGE") if _device_mode else Label.new()
			heading.name = "StandingOrdersHeading"
			if _device_mode:
				var head_box := StyleBoxEmpty.new()
				head_box.content_margin_top = UiTokens.SPACE_8
				heading.add_theme_stylebox_override("normal", head_box)
			if not _device_mode:
				heading.text = "Daueraufträge"
				heading.add_theme_font_size_override("font_size", 16)
			_standing_box.add_child(heading)
		entry_index += 1
		# Jeder Dauerauftrag ist ein eigenes Feld; das ganze Feld ist anklickbar und oeffnet die grosse Ansicht dieses Auftrags.
		var line := Button.new()
		var entry_id: String = String(entry.get("id", ""))
		line.name = "StandingOrder_" + entry_id.replace(":", "_")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style_card(line, String(entry.get("status", "")) in ["locked", "unavailable"])
		if _device_mode:
			# Geraet (E1b): Zeile mit Titel links, Preis rechtsbuendig, darunter eine kleine gedaempfte Zeile (ganzer Satz im Tooltip).
			line.custom_minimum_size = Vector2(CARD_WIDTH, ROW_HEIGHT)
			_build_card_row(line)
			_fill_standing_row(line, entry)
		else:
			line.custom_minimum_size = Vector2(CARD_WIDTH, STANDING_CARD_HEIGHT)
			line.text = String(entry.get("title", "")) + "\n" + _standing_message(entry)
		line.pressed.connect(_open_standing.bind(entry_id))
		# Geraet: laufende Dauerauftraege in den Kasten LAEUFT GERADE, sonst in den Dauerauftrags-Kasten.
		if _device_mode and String(entry.get("status", "")) == "active":
			_running_box.add_child(line)
		else:
			_standing_box.add_child(line)
		_standing_buttons[entry_id] = line
		if String(line.name) == focused_standing: line.call_deferred("grab_focus")

## Zeile einer Auftragskarte im Geraet (Dauerauftraege und Auftraege): Titel, Unterzeile, Sperrgrund-Zeile, rechts Ablaufring,
## Knopf (nur laufender Kopfgeld-Dauerauftrag: "Abgeben", eigenes Klickziel) und Lohn. Alle Teile ausser dem Knopf fangen keine Maus.
func _build_card_row(line: Button) -> void:
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiTokens.SPACE_12
	row.offset_right = -UiTokens.SPACE_12
	row.add_theme_constant_override("separation", UiTokens.SPACE_12)
	line.add_child(row)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	for part: String in ["Title", "Sub", "Reason"]:
		var label := Label.new()
		label.name = part
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", UiTokens.FONT_16 if part == "Title" else UiTokens.FONT_14)
		label.add_theme_color_override("font_color", UiTokens.TEXT if part == "Title" else UiTokens.TEXT_MUTED)
		label.visible = part != "Reason"
		texts.add_child(label)
	var ring: Control = RING.new()
	ring.visible = false
	row.add_child(ring)
	var action := Button.new()
	action.name = "RowAction"
	action.text = "Abgeben"
	action.focus_mode = Control.FOCUS_ALL
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.custom_minimum_size = Vector2(0, UiTokens.H_COMPACT)
	action.clip_text = false
	action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	action.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	action.visible = false
	# Innenabstand SPACE_12 links und rechts, Hoehe H_COMPACT (Entwurf).
	var action_pad := Vector4(UiTokens.SPACE_12, 0, UiTokens.SPACE_12, 0)
	action.add_theme_stylebox_override("normal", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, action_pad))
	action.add_theme_stylebox_override("hover", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_3, UiTokens.TEXT_DISABLED, 1, action_pad))
	action.add_theme_stylebox_override("pressed", TACTICAL_UI_THEME.new_box(UiTokens.SURFACE_3, UiTokens.TEXT_DISABLED, 1, action_pad))
	action.pressed.connect(func() -> void: _request("standing_abandon", {"order_id": String(line.get_meta("order_id", ""))}))
	row.add_child(action)
	var price := Label.new()
	price.name = "Price"
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	price.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	row.add_child(price)


## Zeile fuellen: spec = {title, sub, reason, price, locked, deadline {fraction, tooltip}, action (Text des Knopfes) und tooltip}.
## Setzt nur, was sich aendert (laeuft bei jedem Lesen, die Sperrzeit tickt).
func _set_row(line: Button, spec: Dictionary) -> void:
	var row: Node = line.get_node_or_null("Row")
	if row == null:
		return
	var locked: bool = bool(spec.get("locked", false))
	var ink: Color = UiTokens.TEXT_DISABLED if locked else UiTokens.TEXT
	# Review HB8: Labels beim ersten Fuellen merken, Farben nur bei Wechsel der Sperre setzen (laeuft alle 0,25 s).
	var labels: Array = line.get_meta("row_labels", [])
	if labels.size() != 4 or not labels.all(func(label: Variant) -> bool: return is_instance_valid(label)):
		labels = [row.find_child("Title", true, false), row.find_child("Sub", true, false), row.find_child("Reason", true, false), row.get_node("Price")]
		line.set_meta("row_labels", labels)
		line.remove_meta("row_locked_ink")
	var title_label := labels[0] as Label
	var sub_label := labels[1] as Label
	var reason_label := labels[2] as Label
	var price_label := labels[3] as Label
	var ink_changed: bool = not line.has_meta("row_locked_ink") or bool(line.get_meta("row_locked_ink")) != locked
	line.set_meta("row_locked_ink", locked)
	if title_label.text != String(spec.get("title", "")): title_label.text = String(spec.get("title", ""))
	if ink_changed: title_label.add_theme_color_override("font_color", ink)
	var sub: String = String(spec.get("sub", ""))
	if sub_label.text != sub: sub_label.text = sub
	sub_label.visible = not sub.is_empty()
	var reason: String = String(spec.get("reason", ""))
	if reason_label.text != reason: reason_label.text = reason
	reason_label.visible = not reason.is_empty()
	if ink_changed: reason_label.add_theme_color_override("font_color", UiTokens.TEXT_DISABLED if locked else UiTokens.TEXT_MUTED)
	var has_action: bool = not String(spec.get("action", "")).is_empty()
	var price: String = "" if has_action else String(spec.get("price", ""))
	if price_label.text != price: price_label.text = price
	price_label.visible = not price.is_empty()
	if ink_changed: price_label.add_theme_color_override("font_color", ink)
	var ring: Control = row.get_child(1) as Control
	var deadline: Dictionary = Dictionary(spec.get("deadline", {}))
	ring.visible = not deadline.is_empty()
	if not deadline.is_empty():
		ring.call("set_fraction", float(deadline.fraction))
		ring.tooltip_text = String(deadline.tooltip)
	var action := row.get_node("RowAction") as Button
	action.visible = has_action
	if has_action:
		action.text = String(spec.action)
		action.tooltip_text = String(spec.action)
		# SPACE_12 Abstand zwischen Text und Rand, H_COMPACT hoch, rechts mittig.
		var action_font: Font = action.get_theme_font("font")
		var text_width: float = action_font.get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, action.get_theme_font_size("font_size")).x
		var action_width: float = ceilf(text_width) + float(UiTokens.SPACE_12 * 2) + 4.0
		if not is_equal_approx(action.custom_minimum_size.x, action_width): action.custom_minimum_size.x = action_width
	# Alle Zeilen gleich hoch (zwei Zeilen): der Sperrgrund steht in der Unterzeile ("Gesperrt. Braucht: ...").
	if not is_equal_approx(line.custom_minimum_size.y, float(ROW_HEIGHT)): line.custom_minimum_size.y = float(ROW_HEIGHT)
	# Gesperrt: gestrichelter Rand (statt des durchgezogenen), gedaempfter Text.
	var dashed: Control = line.get_node_or_null("DashedFrame") as Control
	if locked and dashed == null:
		dashed = DASHED.new()
		line.add_child(dashed)
	if dashed != null: dashed.visible = locked
	line.tooltip_text = String(spec.get("tooltip", ""))


## Titel ohne angehaengten Preis (" · 30 Cr"), Preis aus pay / pay_per_unit, Unterzeile = Satz des Besitzers.
## Gesperrt: Unterzeile "Gesperrt", darunter in eigener Zeile der Sperrgrund (erster Satz; der ganze Text steht im Tooltip).
func _fill_standing_row(line: Button, entry: Dictionary) -> void:
	var price: String = ""
	if int(entry.get("pay", 0)) > 0: price = "%d Credits" % int(entry.get("pay", 0))
	elif int(entry.get("pay_per_unit", 0)) > 0: price = "%d Credits je Stück" % int(entry.get("pay_per_unit", 0))
	var title: String = String(entry.get("title", ""))
	var cut: int = title.rfind(" · ")
	if cut > 0 and title.substr(cut + 3).contains("Cr"):
		title = title.substr(0, cut)
	var status: String = String(entry.get("status", ""))
	var locked: bool = status in ["locked", "unavailable"]
	var message: String = String(entry.get("message", ""))
	var sub: String = message
	if String(entry.get("kind", "")) == "bounty":
		# Kopfgeld: kurzer Titel und Zustandszeile statt des ganzen Satzes (der steht im Tooltip).
		var colon: int = title.find(": ")
		if colon > 0: title = title.substr(0, colon)
		price = "%d Credits je Gegner" % int(entry.get("pay_per_unit", 0))
		sub = "Läuft · %d Credits je Gegner" % int(entry.get("pay_per_unit", 0)) if status == "active" else _first_sentence(message)
	line.set_meta("order_id", String(entry.get("id", "")))
	_set_row(line, {"title": title, "sub": _locked_sub(message) if locked else sub, "reason": "", "price": price, "locked": locked,
		"action": "Abgeben" if status == "active" and String(entry.get("kind", "")) == "bounty" else "", "tooltip": title + "\n" + _standing_message(entry)})


## Auftragskarte (Kampagne oder Neben) als Zeile: Titel, Ort (bei Nebenauftraegen mit Auftraggeber), Sperrgrund bzw. Zustand, Lohn, Ring bei Frist.
func _fill_job_row(card: Button, job: Dictionary, entry: Dictionary, campaign: Dictionary) -> void:
	var location_id: String = String(job.get("location_id", ""))
	var place: String = DISPLAY.location_name(location_id, Dictionary(Dictionary(campaign.get("locations", {})).get(location_id, {})))
	var is_side: bool = bool(job.get("side", false))
	var credits: int = int(Dictionary(job.get("reward", {})).get("credits", 0))
	var locked: bool = bool(entry.get("shown_as_locked", false)) or bool(entry.get("waiting", false)) or bool(job.get("locked", false))
	var tooltip: String = String(job.get("title", "")) + "\n" + (_side_card_lines(job, entry, campaign) if is_side else _lock_text({String(job.get("id", "")): entry}, String(job.get("id", "")), _status_text(job)))
	var where: String = "%s · %s" % [_side_faction_name(job, campaign), place] if is_side else place
	var state: String = _job_reason(job, entry, true)
	var sub: String = _locked_sub(state) if locked else (where if state.is_empty() else "%s · %s" % [where, state])
	_set_row(card, {"title": String(job.get("title", "")), "sub": sub, "reason": "",
		"price": "%d Credits" % credits if credits > 0 else "", "locked": locked, "deadline": _deadline(job, entry), "tooltip": tooltip})


## Sperrgrund bzw. Zustand einer Karte; leer, wenn nichts sperrt. Zeilen (for_row) nennen auch laufende Zustaende ("Angenommen"),
## die grosse Karte nur, was nicht schon die Marke / der Knopf sagt.
func _job_reason(job: Dictionary, entry: Dictionary, for_row: bool) -> String:
	if bool(entry.get("waiting", false)):
		return String(entry.get("message", ""))
	if bool(entry.get("shown_as_locked", false)) and not String(entry.get("message", "")).is_empty():
		return "Gesperrt: " + String(entry.message)
	if bool(job.get("locked", false)):
		var hint: String = String(job.get("locked_hint", ""))
		return "Gesperrt: " + (hint if not hint.is_empty() else "Vorherigen Auftrag abschließen")
	var status: String = String(job.get("status", "offered"))
	var text: String = _status_text(job)
	if status == "offered":
		return text if int(job.get("retreat_count", 0)) > 0 else ""
	if for_row or status in ["failed", "pending_upload"]:
		return text
	return ""


## Frist einer Karte als Anteil (verbleibend / gesamt) fuer den Ablaufring; leer ohne Frist. Einzige Quelle im Spielstand: das Angebot eines
## Nebenauftrags (landings_left von offer_landings Heimlandungen). Kampagnen- und Dauerauftraege haben keine Frist.
func _deadline(job: Dictionary, entry: Dictionary) -> Dictionary:
	if not bool(job.get("side", false)) or String(job.get("status", "offered")) != "offered":
		return {}
	var total: int = int(job.get("offer_landings", 0))
	var left: int = int(entry.get("landings_left", -1))
	if total <= 0 or left < 0:
		return {}
	return {"fraction": clampf(float(left) / float(total), 0.0, 1.0), "tooltip": "Noch %d von %d Heimlandung%s" % [left, total, "" if total == 1 else "en"]}


## Unterzeile einer gesperrten Karte: "Gesperrt. <erster Satz des Grundes>" (E1b); der ganze Text steht im Tooltip der Karte.
static func _locked_sub(text: String) -> String:
	var reason: String = _first_sentence(text.trim_prefix("Gesperrt: ").strip_edges())
	return "Gesperrt." if reason.is_empty() else "Gesperrt. " + reason


static func _first_sentence(text: String) -> String:
	var cut: int = text.find(". ")
	return text.substr(0, cut + 1) if cut > 0 else text


static func _fuel_number(value: float) -> String:
	return "%d" % int(round(value)) if is_equal_approx(value, round(value)) else "%.1f" % value


## Spalte "Sprit hin und zurueck": Bedarf ab der Heimatbasis (round_trip_fuel des Adapters) und, wenn bekannt, der Tankstand des Schiffs
## (fuel_reachability.available). Ohne Bedarfswert fuer den Ort bleibt die Spalte weg.
func _fill_fuel_fact(location_id: String, travel: Dictionary) -> void:
	var column: Control = _fact_columns["fuel"]
	var table: Dictionary = Dictionary(travel.get("round_trip_fuel", {}))
	if location_id.is_empty() or not table.has(location_id):
		column.visible = false
		return
	var need: float = float(table[location_id])
	var reach: Dictionary = Dictionary(Dictionary(travel.get("fuel_reachability", {})).get(location_id, {}))
	var value: Label = _fact_values["fuel"]
	var text: String = _fuel_number(need)
	var enough: bool = true
	if reach.has("available"):
		var have: float = float(reach.available)
		text += " von " + _fuel_number(have)
		enough = have + 0.00001 >= need
		column.tooltip_text = "Sprit für Hin- und Rückflug ab der Heimatbasis, im Tank: %s" % _fuel_number(have)
	else:
		column.tooltip_text = "Sprit für Hin- und Rückflug ab der Heimatbasis"
	if value.text != text: value.text = text
	value.add_theme_color_override("font_color", UiTokens.TEXT if enough else UiTokens.RED)
	# Mindestbreite = Beschriftung ohne Umbruch (Schrift erst im Baum bekannt).
	var caption: Label = column.get_node("Caption")
	var caption_width: float = ceilf(caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14).x) + 4.0
	if not is_equal_approx(column.custom_minimum_size.x, caption_width): column.custom_minimum_size.x = caption_width
	column.visible = true


## Wert einer Angaben-Spalte setzen; der Tooltip nennt Beschriftung und ganzen Wert (lange Werte stehen mit Auslassungspunkten).
var _job_leads: Dictionary = {}


## Auftragssatz (C1) aus data/campaign_job_leads.json; einmal gelesen. Leer, wenn der Auftrag keinen hat.
func _job_lead(job_id: String) -> Dictionary:
	if _job_leads.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_job_leads.json")) if FileAccess.file_exists("res://data/campaign_job_leads.json") else null
		_job_leads = parsed if parsed is Dictionary else {"jobs": {}}
	var jobs: Variant = _job_leads.get("jobs", {})
	return Dictionary((jobs as Dictionary).get(job_id, {})) if jobs is Dictionary else {}


func _set_fact(key: String, text: String) -> void:
	var value: Label = _fact_values[key]
	if value.text != text: value.text = text
	var column: Control = _fact_columns[key]
	column.tooltip_text = "%s: %s" % [String((column.get_node("Caption") as Label).text), text]


## Karten auf die Kaesten verteilen (Geraet): die gerade gross offene Karte steht nur oben (ihre Zeile ist unsichtbar), angenommene Karten
## stehen unter LAEUFT GERADE (zuerst, vor den laufenden Dauerauftraegen), die uebrigen Kampagnenkarten unter WEITERE AUFTRAEGE, Nebenauftraege
## in ihrem Abschnitt. Umhaengen nur, wenn sich der Kasten aendert.
func _arrange_device_lists(jobs: Dictionary) -> void:
	var selected_job: String = _job_id if _details_expanded and _standing_id.is_empty() else ""
	var next_index: Dictionary = {_running_box: 1, _job_cards: 0, _side_cards: 0}
	var running_shown: int = 0
	var other_shown: int = 0
	_device_side_shown = 0
	for id: String in _card_buttons:
		var card: Button = _card_buttons[id]
		var job: Dictionary = Dictionary(jobs.get(id, {}))
		var is_side: bool = bool(job.get("side", false))
		var running: bool = String(job.get("status", "")) in ["accepted", "active", "pending_upload"]
		var target: Container = _running_box if running else (_side_cards if is_side else _job_cards)
		if card.get_parent() != target:
			card.get_parent().remove_child(card)
			target.add_child(card)
		target.move_child(card, mini(int(next_index[target]), target.get_child_count() - 1))
		next_index[target] = int(next_index[target]) + 1
		card.visible = id != selected_job
		if card.visible:
			if running: running_shown += 1
			elif is_side: _device_side_shown += 1
			else: other_shown += 1
	for line: Variant in _standing_buttons.values():
		if is_instance_valid(line) and (line as Node).get_parent() == _running_box:
			running_shown += 1
	_running_box.visible = running_shown > 0
	_more_heading.visible = other_shown > 0


func _snap_later() -> void:
	if _snap_pending: return
	_snap_pending = true
	_snap_list_height.call_deferred()


## Liste endet an einer Zeilengrenze (Korrektur 2): die sichtbare Listenhoehe wird auf den letzten ganz passenden Eintrag (Zeile oder
## Abschnittskopf) gerundet, der Rest des Geraets bleibt unten als Innenabstand. Passt alles, entfaellt das Runden (kein Rollbalken).
func _snap_list_height() -> void:
	_snap_pending = false
	if not _device_mode or _scroll == null or _content == null or not is_inside_tree():
		return
	var layout: BoxContainer = _scroll.get_parent() as BoxContainer
	var used: float = 0.0
	var shown: int = 0
	for child: Node in layout.get_children():
		var control: Control = child as Control
		if control == null or not control.visible: continue
		shown += 1
		if control != _scroll: used += control.get_combined_minimum_size().y
	# Gesamthoehe: die vom Rahmen vorgegebene Hoehe (nicht die aktuelle Groesse, die waechst mit einem zu hohen Listenwert mit).
	var outer: float = custom_minimum_size.y if custom_minimum_size.y > 0.0 else size.y
	var box: StyleBox = get_theme_stylebox("panel")
	var inner: float = outer - (box.get_margin(SIDE_TOP) + box.get_margin(SIDE_BOTTOM) if box != null else 0.0)
	var avail: float = inner - used - float(layout.get_theme_constant("separation")) * float(maxi(shown - 1, 0))
	var content_height: float = _content.get_combined_minimum_size().y + (_device.get_theme_stylebox("panel").get_margin(SIDE_BOTTOM))
	var target: float = 0.0
	if content_height > avail and avail > 0.0:
		var origin: float = _content.get_global_rect().position.y
		var best: float = 0.0
		for section: Control in [_running_box, _job_cards, _side_box, _side_cards, _standing_box, _more_heading]:
			if not section.is_visible_in_tree(): continue
			var items: Array = section.get_children() if section in [_running_box, _job_cards, _side_cards, _standing_box, _side_box] else [section]
			for item: Variant in items:
				var control: Control = item as Control
				if control == null or not control.is_visible_in_tree(): continue
				var bottom: float = control.get_global_rect().end.y - origin
				if bottom <= avail + 0.5 and bottom > best: best = bottom
		target = best if best > 0.0 else avail
	if target > 0.0:
		_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if not is_equal_approx(_scroll.custom_minimum_size.y, target): _scroll.custom_minimum_size.y = target
	else:
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not is_zero_approx(_scroll.custom_minimum_size.y): _scroll.custom_minimum_size.y = 0.0


func _on_detail_card_input(event: InputEvent) -> void:
	if not _device_mode or not (event is InputEventMouseButton):
		return
	var click: InputEventMouseButton = event
	if click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	_detail_card.accept_event()
	if not _details_expanded:
		_details_expanded = true
		refresh()


## Satz des Besitzers; gesperrt und nicht verfuegbar mit "Gesperrt: " davor (wie bisher).
func _standing_message(entry: Dictionary) -> String:
	var message: String = String(entry.get("message", ""))
	if String(entry.get("status", "")) in ["locked", "unavailable"] and not message.is_empty(): message = "Gesperrt: " + message
	return message

func _standing_entry(id: String) -> Dictionary:
	if id.is_empty(): return {}
	for entry: Dictionary in _standing_entries:
		if String(entry.get("id", "")) == id: return entry
	return {}

func _standing_facts(entry: Dictionary) -> String:
	var status_names: Dictionary = {"open": "Offen", "active": "Unterwegs", "locked": "Gesperrt", "unavailable": "Nicht verfügbar"}
	var pay: String = ""
	if int(entry.get("pay", 0)) > 0: pay = "%d Credits" % int(entry.get("pay", 0))
	elif int(entry.get("pay_per_unit", 0)) > 0: pay = "%d Credits je Stück" % int(entry.get("pay_per_unit", 0))
	var text: String = "Art: Dauerauftrag\nStatus: %s" % String(status_names.get(String(entry.get("status", "")), String(entry.get("status", ""))))
	if not pay.is_empty(): text += "\nBezahlung: " + pay
	text += "\nAnnahme: beim Händler"
	return text

func _open_standing(id: String) -> void:
	# Zweiter Klick auf dasselbe Feld schliesst die grosse Ansicht (wie bei den Auftragsfeldern).
	_details_expanded = not _details_expanded if id == _standing_id else true
	_standing_id = id
	refresh()

## Feld: Rahmen, Hintergrund, Abstand; Rahmen heller beim Ueberfahren, gesperrt grau. Gilt fuer Auftraege und Dauerauftraege.
func _style_card(card: Button, locked: bool) -> void:
	var background: Color = CARD_LOCKED_BG if locked else CARD_NORMAL_BG
	var border: Color = CARD_LOCKED_BORDER if locked else CARD_NORMAL_BORDER
	# Geraet: gesperrte Karten tragen statt des durchgezogenen einen gestrichelten Rand (UiShellDashedFrame, siehe _set_row).
	if locked and _device_mode: border = background
	var hover_border: Color = CARD_LOCKED_HOVER_BORDER if locked else CARD_HOVER_BORDER
	var hover_background: Color = CARD_LOCKED_HOVER_BG if locked else CARD_HOVER_BG
	card.add_theme_stylebox_override("normal", _card_box(background, border))
	card.add_theme_stylebox_override("hover", _card_box(hover_background, hover_border))
	card.add_theme_stylebox_override("pressed", _card_box(hover_background, hover_border))
	card.add_theme_stylebox_override("focus", _card_box(hover_background, CARD_FOCUS_BORDER))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.focus_mode = Control.FOCUS_ALL
	card.set_meta("locked", locked)
	if locked: card.add_theme_color_override("font_color", UiTokens.TEXT_DISABLED)
	else: card.remove_theme_color_override("font_color")

func _card_box(background: Color, border: Color) -> StyleBoxFlat:
	return TACTICAL_UI_THEME.new_box(background, border, 2, Vector4(10, 6, 10, 6))

## Gesperrt gelisteter Auftrag (Vorgaenger fertig, Vorbedingung fehlt): statt des Statustexts steht der
## Grund der Sperre im Wortlaut des Kampagnenstands. Sonst unveraenderter Statustext.
func _lock_text(availability: Dictionary, id: String, status_text: String) -> String:
	var entry: Dictionary = availability.get(id, {})
	if bool(entry.get("shown_as_locked", false)) and not String(entry.get("message", "")).is_empty():
		return "Gesperrt: " + String(entry.message)
	return status_text

## Statuszeile eines Auftrags. Nach einem Rueckzug bleibt der Auftrag offen; die Anzeige liest nur
## retreat_count und reopen_at_home aus dem Kampagnenstand. Ohne Rueckzug der heutige Statustext.
func _status_text(job: Dictionary) -> String:
	var status := String(job.get("status", "offered"))
	var text := String(DISPLAY.STATUS.get(status, status))
	var retreats := int(job.get("retreat_count", 0))
	if retreats > 0 and status == "failed" and bool(job.get("reopen_at_home", false)):
		return "Rückzug · wird an der Basis wieder geöffnet"
	if retreats > 0 and status in ["offered", "accepted"]:
		return "Offen · 1 Rückzug" if retreats == 1 else "Offen · %d Rückzüge" % retreats
	return text

func _toggle_job_details(id:String)->void:
	_details_expanded=not _details_expanded if id==_job_id and _standing_id.is_empty() else true
	_standing_id=""
	_job_id=id
	refresh()


## Usability E3: Erklärung der Einsatzzeit aus dem Zeitlimit des Szenarios (data/mission_scenarios/<id>.json); ohne Limit leer.
static func mission_time_note(scenario_id: String) -> String:
	if scenario_id.is_empty():
		return ""
	if not _time_limit_cache.has(scenario_id):
		var path := "res://data/mission_scenarios/%s.json" % scenario_id
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_time_limit_cache[scenario_id] = float(Dictionary(parsed).get("time_limit_seconds", 0.0)) if parsed is Dictionary else 0.0
	var seconds: float = float(_time_limit_cache[scenario_id])
	if seconds <= 0.0:
		return ""
	return "Ab der Landung am Einsatzort hast du %d Minuten, um den Auftrag zu erfüllen und wieder abzuheben. Die Zeit steht oben im Einsatz und steht still, solange du pausierst. Läuft sie ab, scheitert der Einsatz." % int(round(seconds / 60.0))
