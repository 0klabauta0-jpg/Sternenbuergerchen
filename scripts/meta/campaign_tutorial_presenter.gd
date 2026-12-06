extends Control
## Presentation only: confirmed onboarding facts remain owned by the runtime.
const HELP_SERVICE = preload("res://scripts/ui/contextual_help_service.gd")
const HELP_POPUP = preload("res://scripts/ui/contextual_help_popup.gd")
const SETTINGS = preload("res://scripts/ui/game_settings_contract.gd")
const THEME = preload("res://scripts/ui/tactical_ui_theme.gd")
const HINT_ARROW = preload("res://scripts/ui/campaign_hint_arrow.gd")
const HINT_ARROWS = preload("res://scripts/meta/campaign_hint_arrows.gd")
## Block C1 (30.11.): ein Auftragssatz mit Ortsnamen, darunter der Einfuehrungssatz (Mission 1-3). Ortsnamen wie in
## scripts/mission/campaign_display_catalog.gd (Aschental/Neralis, Kestrel/Vesper, Windbruch und Fernwacht/Mare Nostrum).
const INTRO_SENTENCE := "Dies ist eine Einführungsmission – ich zeige dir jeden Schritt."
const STEPS := {
	"base_ready":["campaign.boarding","Mission 1 vorbereiten: Im Smart Mobile den Auftrag „Satellitendaten bergen“ annehmen, deine Leute ausrüsten, Pilot und Trupp an Bord nehmen und abheben. " + INTRO_SENTENCE],
	"satellite_uploaded":["campaign.return","Mission 1: Fliege zur Satelliten-Absturzstelle Aschental auf dem Mond Neralis, berge die Satellitendaten und bring sie zum Schiff. Zurück an der Basis fliegst du weiter zur Raumstation Polisa und lädst sie in der Verwaltung hoch. " + INTRO_SENTENCE],
	"outpost_completed":["campaign.movement","Mission 2: Fliege zum Außenposten Kestrel auf dem Mond Vesper, besiege dort den Gegner und berge die C-Benit-Kiste. " + INTRO_SENTENCE],
	"outpost_recruited":["campaign.trade","Mission 2: Sprich in Kestrel (Mond Vesper) den Händler an und nimm im Versorgungsfenster die neue Person auf – dein Team wächst auf drei."],
	"crate_loaded":["campaign.use","Mission 2: Bring die geborgene C-Benit-Kiste in Kestrel (Mond Vesper) ins Schiff."],
	"delivery_completed":["campaign.trade","Mission 3: Fliege mit der C-Benit-Kiste nach Aschental (Mond Neralis) und gib sie beim Händler ab. Belohnung: Hand-Mining-Erlaubnis. " + INTRO_SENTENCE],
	"outpost_chip_uploaded":["campaign.return","Mission 4: Fliege zum gesicherten Außenposten Windbruch auf dem Planeten Mare Nostrum, besiege zwei Gegner, berge den Chip und lade ihn in Polisa in der Verwaltung hoch. Belohnung: Sturmgewehr-Erlaubnis."],
	"rescue_completed":["campaign.movement","Mission 5: Nimm den Notruf an und fliege nach Fernwacht in den Orbit des Planeten Mare Nostrum. Besiege den feindlichen Pallasch und rette den neutralen Sturmvogel."],
	"pilot_recruited":["campaign.use","Nach dem Sieg den Sturmvogel-Piloten retten. Er schließt sich mit seinem Schiff an; das Team wächst auf vier."],
	"second_pad_built":["campaign.return","Zur Basis heimkehren: Kein freies Landepad für den Sturmvogel. Unter Basis → Bauen das zweite Landepad für 100 Credits bauen."],
	"completed":["campaign.complete","Erstes Kampagnenkapitel abgeschlossen: vier Personen, zwei Schiffe und zwei Landepads. Orte bleiben besuchbar; sichere Basisstände können fortgesetzt werden."]
}
var _runtime: Node
var _flow: Node
var _service = HELP_SERVICE.new()
var _popup: Control
var _popup_host: ScrollContainer
var _strip: PanelContainer
var _guidance: Label
var _checkpoint_label: Label
var _title: Label
var _help_button: Button
var _hide_button: Button
var _dismiss_button: Button
var _hide_timer: Timer
var _detail_timer: Timer
var _hover_timer: Timer
var _signature: String = ""
var _help_id: String = ""
var _step_id: String = ""
var _hints_hidden: bool = false
var _guidance_dragging := false
var _guidance_moved := false
var _pinned: bool = false
var _seen: Dictionary = {}
var _render_count: int = 0
var _hint_arrow: Control
## Usability M1 (B1/B2): Ankerplaetze der Hinweiskarte, in dieser Reihenfolge (siehe campaign_hint_arrow.slot_position).
const CARD_SLOTS: Array[String] = ["top_center", "right_upper", "right_lower", "left_lower"]
## Bildschirm, fuer den die Karte zuletzt ihren Platz gewaehlt hat (B2: fester Platz je Bildschirm).
var _slot_screen: String = ""
var _hint_arrows: RefCounted
## Facts and search root of the hint arrows, rebuilt by every refresh() (4 Hz from the flow); the rectangle of
## the target is followed in _process at most every hint_update_interval_msec (find_child is not free).
var _hint_facts: Dictionary = {}
var _hint_root: Node
## HB4 (05.12.2026): Die Ausweichflaechen werden nur neu gerechnet, wenn sich ihr Anlass aendert (_avoid_context_key: Bildschirm,
## Fenstergroesse, offene Fenster, Hinweisstand, Ziel des Pfeils) oder _avoid_dirty gesetzt ist; vorher lief ein Baumabstieg alle 0,5 s.
var _avoid_dirty: bool = true
var _avoid_context_key: String = ""
## Hinweis, fuer den die Ausweichflaechen zuletzt gerechnet wurden (Schrittwechsel rechnet sofort neu).
var _avoid_hint_id: String = ""
## Zahl der Rechnungen der Ausweichflaechen (fuer Pruefer).
var _avoid_compute_count: int = 0
## Zahl der beim letzten Rechnen der Ausweichflaechen betretenen Knoten (Review HB4, fuer Pruefer).
var _avoid_scan_nodes: int = 0
var _hint_update_msec: int = -1000000
var _hint_facts_msec: int = -1000000
## True while no hint can ever open again (stage and satellite job, see "retire_when"): no facts, no operations snapshot.
var _hint_retired: bool = false
var _arrow_rect_seen: Rect2 = Rect2()
var hint_update_interval_msec: int = 50
## O5b (Rahmen E1): Solange die Heimatbasis sichtbar ist, steht der Kampagnenschritt in der Auftragskarte der rechten Spalte
## (UiShellSide im Operations-Presenter). Diese Karte (_strip) wird dann zum kleinen Hilfemenue am "?" der Kopfzeile:
## "Hilfe zeigen", "Hinweise aus", "Hinweis schließen" (Knotennamen unveraendert). Ausserhalb der Basis bleibt alles wie vorher.
var _shell_ops: Node = null
var _menu_open := false
var _saved_signature := ""
var _last_step_push: Dictionary = {}
var _pushed_hint_id := ""
var _pushed_card_state := false
## Zeile "Als Nächstes: …" der Auftragskarte bei offenem Fenster, abgeleitet aus dem aktiven Hinweispfeil (data/campaign_hint_arrows.json).
const NEXT_STEP_TEXT: Dictionary = {"equip_weapon": "Waffe ausrüsten", "refuel_ship": "Schiff auftanken",
	"accept_job": "Satellitenauftrag annehmen", "board_ship": "Trupp einschiffen", "take_off": "Abheben"}

func _exit_tree() -> void:
	# The arrow is a sibling of this card (not a child), so it must be released with it.
	if _hint_arrow != null and is_instance_valid(_hint_arrow):
		if _hint_arrow.get_parent() == null:
			_hint_arrow.free()
		else:
			_hint_arrow.queue_free()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_service.load_catalog()
	_service.set_help_mode(String(SETTINGS.load_settings().get("contextual_help_mode", "compact")))
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	get_viewport().size_changed.connect(_mark_arrow_avoid_dirty)
	_layout()

func configure(runtime: Node, flow: Node) -> void:
	# Review HB2: configure laeuft einmal je Kampagnen-Szene (neue Kampagne, Laden, Ruecksetzen bauen sie neu).
	# Verstandene Erklaerkarten und einmalige Schritte gelten nur fuer diese Kampagne.
	HINT_ARROWS.reset_session_memory()
	_runtime = runtime
	_flow = flow
	_signature = ""
	refresh()

func _build_ui() -> void:
	_strip = PanelContainer.new()
	_strip.name = "CampaignGuidance"
	THEME.style_card(_strip)
	add_child(_strip)
	var rows := VBoxContainer.new()
	_strip.add_child(rows)
	var actions := HBoxContainer.new()
	rows.add_child(actions)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_title)
	_title.mouse_filter=Control.MOUSE_FILTER_STOP
	_title.mouse_default_cursor_shape=Control.CURSOR_DRAG
	_title.tooltip_text="Titel ziehen, um die Kampagnenhilfe zu verschieben"
	_title.gui_input.connect(_drag_guidance)
	# Knoepfe in eigener, umbrechender Zeile unter dem Titel: bei schmaler Karte (1280x720) bleiben alle vollstaendig im Bild.
	var buttons := HFlowContainer.new()
	buttons.name = "CampaignGuidanceButtons"
	rows.add_child(buttons)
	_help_button = Button.new()
	_help_button.name = "CampaignHelpButton"
	_help_button.text = "?"
	_help_button.custom_minimum_size = Vector2(32, 28)
	_help_button.tooltip_text = "Kampagnenhilfe erneut oeffnen"
	_help_button.pressed.connect(reopen_help)
	buttons.add_child(_help_button)
	_hide_button = Button.new()
	_hide_button.text = "Hinweise aus"
	_hide_button.pressed.connect(hide_hints)
	buttons.add_child(_hide_button)
	_dismiss_button = Button.new()
	_dismiss_button.text = "Hinweis schließen"
	_dismiss_button.pressed.connect(_dismiss_popup)
	_dismiss_button.pressed.connect(func() -> void:
		if _menu_open:
			_menu_open = false
			_layout())
	buttons.add_child(_dismiss_button)
	_guidance = Label.new()
	_guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guidance.add_theme_font_size_override("font_size", 13)
	rows.add_child(_guidance)
	_checkpoint_label = Label.new()
	_checkpoint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_checkpoint_label.add_theme_font_size_override("font_size", 11)
	rows.add_child(_checkpoint_label)
	_popup_host = ScrollContainer.new()
	_popup_host.name = "CampaignHelpScroll"
	_popup_host.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_popup_host.hide()
	add_child(_popup_host)
	_popup = HELP_POPUP.new()
	_popup.name = "CampaignContextHelp"
	_popup_host.add_child(_popup)
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = HELP_SERVICE.DEFAULT_COMPACT_DELAY_SECONDS
	_hover_timer.timeout.connect(_show_compact_help)
	add_child(_hover_timer)
	_hide_timer = Timer.new()
	_hide_timer.one_shot = true
	_hide_timer.wait_time = 0.15
	_hide_timer.timeout.connect(_dismiss_popup)
	add_child(_hide_timer)
	_detail_timer = Timer.new()
	_detail_timer.one_shot = true
	_detail_timer.wait_time = HELP_SERVICE.DEFAULT_DETAIL_DELAY_SECONDS
	_detail_timer.timeout.connect(_show_expanded_help)
	add_child(_detail_timer)
	for control in [_help_button, _guidance]:
		control.mouse_entered.connect(_begin_hover)
		control.mouse_exited.connect(_end_hover)
		control.focus_entered.connect(_begin_hover)
		control.focus_exited.connect(_end_hover)
	_guidance.mouse_filter = Control.MOUSE_FILTER_PASS
	_guidance.focus_mode = Control.FOCUS_ALL
	_hint_arrow = HINT_ARROW.new()
	_hint_arrow.name = "CampaignHintArrow"
	# Usability M1 (B2): wenige feste Plaetze je Bildschirm statt einer Karte, die mit jedem Ziel die Ecke wechselt.
	_hint_arrow.set("card_slots", CARD_SLOTS)
	_hint_arrows = HINT_ARROWS.new()
	_hint_arrows.call("attach_arrow", _hint_arrow)
	# Knopf "Hinweise aus" auf der Hinweiskarte (Block C): wie "Hinweise aus" im Hilfemenue.
	_hint_arrow.connect("hints_off_requested", hide_hints)

func _process(_delta: float) -> void:
	# Between two refresh() calls (the flow ticks at 4 Hz) only the target rectangle moves, e.g. while a side
	# window slides in. Follow it with the cached facts, at most every hint_update_interval_msec.
	if _hint_facts.is_empty() or _hint_arrows == null or not is_instance_valid(_hint_arrow):
		return
	var now: int = Time.get_ticks_msec()
	if now - _hint_update_msec < hint_update_interval_msec:
		return
	_hint_update_msec = now
	_apply_hint_arrows()

func _update_hint_arrows() -> void:
	# Runs before the early returns of refresh(): the arrows must outlive the hidden card.
	if _hint_arrows == null or not is_instance_valid(_hint_arrow):
		return
	# Empty list: no snapshot, no facts, nothing to do. Loads the list only once.
	if not bool(_hint_arrows.call("has_hints")):
		return
	if _hint_arrow.get_parent() == null and get_parent() != null:
		get_parent().add_child(_hint_arrow)
	# The 50 ms lock also holds for this path (own stamp: the follow-up in _process must not starve the 4 Hz rebuild).
	var now: int = Time.get_ticks_msec()
	if now - _hint_facts_msec < hint_update_interval_msec:
		return
	_hint_facts_msec = now
	_hint_update_msec = now
	_build_hint_facts()
	if _hint_retired:
		_hint_arrow.call("hide_arrow")
		if _arrow_rect_seen != Rect2():
			_arrow_rect_seen = Rect2()
			if _strip != null:
				_layout()
		return
	_apply_hint_arrows()

## Erzwingt das Neurechnen der Ausweichflaechen beim naechsten Pfeil-Update (Fenstergroesse, neuer Schritt).
func _mark_arrow_avoid_dirty() -> void:
	_avoid_dirty = true


## HB4: Billiger Schluessel fuer alles, was die Ausweichflaechen veraendert: welcher Bildschirm, Fenstergroesse, Ansicht der Basis,
## offene Fenster und Ebenen, Hinweisstand (an/aus, aktiver Hinweis, Fakten) und Zielrechteck des Pfeils (gleitende Fenster).
## Liest nur Felder und Sichtbarkeit, kein Baumabstieg.
func _arrow_avoid_context_key() -> String:
	var parts: Array = [_hint_screen_key(), get_viewport().get_visible_rect().size, bool(_hint_arrows.call("is_enabled")),
		String(_hint_arrows.call("get_active_hint_id"))]
	# Nur die stabilen Hinweisfakten: "runtime" und "operations" tragen laufende Uhren und aendern sich mit jedem Aufbau.
	for fact: String in ["stage", "step", "view", "in_mission", "base_boarding"]:
		parts.append(_hint_facts.get(fact))
	if is_instance_valid(_hint_arrow):
		parts.append(_hint_arrow.call("get_target_rect"))
	if is_instance_valid(_flow):
		var screen: Control = _flow.get_node_or_null("HomebaseScreen")
		parts.append(screen != null and screen.is_visible_in_tree())
		if screen != null:
			parts.append(screen.get("_operations_mode"))
			parts.append(screen.get("_character_sheet_open"))
		var mission: Node = _flow.get("_active_mission")
		if is_instance_valid(mission):
			parts.append(mission.get_instance_id())
			for child: Node in mission.get_children():
				if child is CanvasLayer:
					parts.append((child as CanvasLayer).visible)
		var services: Node = _flow.get_node_or_null("SingleplayerServiceLayer/MissionServices")
		parts.append(services is Control and (services as Control).is_visible_in_tree())
		if _in_shell():
			var drawer: Variant = _shell_ops.get("_shell_drawer")
			if drawer is Control and is_instance_valid(drawer) and bool((drawer as Control).call("is_open")):
				var panel: Variant = (drawer as Control).call("active_panel")
				parts.append((panel as Object).get_instance_id() if panel is Object else 0)
				# Playtest 06.12.: waehrend das Fenster hereingleitet, liegen seine Texte noch abgeschnitten an alter Stelle.
				# Das Ende der Bewegung aendert den Schluessel: einmal neu rechnen (nicht jedes Bild), sonst verdeckt die Karte z. B. "Personal".
				var motion: Tween = UiMotion.tween_of(panel as Control) if panel is Control else null
				parts.append(motion != null and motion.is_valid() and motion.is_running())
			parts.append(_shell_ops.call("get_shell_window_rect"))
	return str(parts)


## Text- und Bedienflaechen der Heimatbasis fuer den Hinweispfeil: sein Schild rutscht an eine freie Stelle (nur bei Anlass gerechnet, HB4).
func _refresh_arrow_avoid() -> void:
	var key: String = _arrow_avoid_context_key()
	if not _avoid_dirty and key == _avoid_context_key:
		return
	_avoid_dirty = false
	_avoid_context_key = key
	_avoid_compute_count += 1
	var rects: Array[Rect2] = []
	# B1: Infofelder und Kartenschilder (Text) der sichtbaren Bildschirme; nur die Karte weicht ihnen aus, nicht der Pfeil.
	var info: Array[Rect2] = []
	_avoid_scan_nodes = 0
	# Review HB4: ausgeschaltete Hinweise brauchen keine Ausweichflaechen.
	if is_instance_valid(_flow) and bool(_hint_arrows.call("is_enabled")):
		var screen: Control = _flow.get_node_or_null("HomebaseScreen")
		if screen != null and screen.is_visible_in_tree():
			_append_text_rects(screen, rects)
		# Block C Runde 2: die Hinweiskarte verdeckt nie Knoepfe, auch nicht im Einsatz, auf der Sternkarte oder im Versorgungsterminal.
		var mission: Node = _flow.get("_active_mission")
		if is_instance_valid(mission):
			for child: Node in mission.get_children():
				if child is CanvasLayer and (child as CanvasLayer).visible:
					_append_button_rects(child, rects)
					_append_text_rects(child, info)
		var star_map: Variant = _flow.get("_star_map_screen")
		if star_map is Control and (star_map as Control).is_visible_in_tree():
			_append_button_rects(star_map as Control, rects)
			_append_text_rects(star_map as Control, info)
		var services: Node = _flow.get_node_or_null("SingleplayerServiceLayer/MissionServices")
		if services is Control and (services as Control).is_visible_in_tree():
			_append_button_rects(services, rects)
			_append_text_rects(services, info)
		# Usability M1 (A9): auch die Polisa-Station ("Schliessen", Listenkoepfe) bleibt frei.
		var station: Variant = _flow.get("_polisa_station_screen")
		if station is Control and (station as Control).is_visible_in_tree():
			_append_button_rects(station as Control, rects)
			_append_text_rects(station as Control, info)
		# B2: die Karte bleibt ueber offenen Fenstern des Rahmens (Leute & Material, RRR-Service) stehen; deren Knoepfe bleiben frei.
		if _in_shell():
			var drawer: Variant = _shell_ops.get("_shell_drawer")
			if drawer is Control and is_instance_valid(drawer) and bool((drawer as Control).call("is_open")):
				var panel: Variant = (drawer as Control).call("active_panel")
				if panel is Control and (panel as Control).is_visible_in_tree():
					_append_button_rects(panel as Control, rects)
					_append_text_rects(panel as Control, info)
	_hint_arrow.set("avoid_rects", rects)
	_hint_arrow.set("info_rects", info)
	var screen_key: String = _hint_screen_key()
	if screen_key != _slot_screen:
		_slot_screen = screen_key
		_hint_arrow.call("reset_card_slot")


## B2: welcher Bildschirm gerade die Hinweiskarte traegt (Basis, Sternkarte, Einsatz, Station).
func _hint_screen_key() -> String:
	if not is_instance_valid(_flow):
		return ""
	var station: Variant = _flow.get("_polisa_station_screen")
	if station is Control and (station as Control).is_visible_in_tree():
		return "station"
	var star_map: Variant = _flow.get("_star_map_screen")
	if star_map is Control and (star_map as Control).is_visible_in_tree():
		return "star_map"
	if is_instance_valid(_flow.get("_active_mission")):
		return "mission"
	return "base"


func _append_text_rects(node: Node, rects: Array[Rect2]) -> void:
	for child: Node in node.get_children():
		# Review HB4: unsichtbare Teilbaeume nicht betreten (ihre Kinder koennen nichts verdecken).
		if child is CanvasItem and not (child as CanvasItem).visible:
			continue
		_avoid_scan_nodes += 1
		if child is Control and (child as Control).is_visible_in_tree():
			var control: Control = child
			var rect: Rect2 = Rect2()
			if control is BaseButton:
				rect = control.get_global_rect()
			elif control is Label and not (control as Label).text.is_empty():
				var label: Label = control
				var font: Font = label.get_theme_font("font")
				var text_width: float = font.get_string_size(label.text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				rect = Rect2(label.get_global_position(), Vector2(minf(label.size.x, text_width + 4.0), label.size.y))
			if rect.has_area():
				var parent: Node = control.get_parent()
				while parent != null and rect.has_area():
					if parent is Control and (parent as Control).clip_contents:
						rect = rect.intersection((parent as Control).get_global_rect())
					parent = parent.get_parent()
				if rect.has_area():
					rects.append(rect)
		_append_text_rects(child, rects)


func _apply_hint_arrows() -> void:
	_refresh_arrow_avoid()
	var search_root: Node = _hint_root if is_instance_valid(_hint_root) else null
	# Rahmen: bei offenem Fenster Pfeil und Schild unter/ueber das Ziel legen (bleibt an der Leiste, nicht ins Fenster).
	var sides: Array[String] = []
	if _in_shell() and (_shell_ops.call("get_shell_window_rect") as Rect2).has_area():
		sides = ["below", "above"]
	_hint_arrow.set("preferred_sides", sides)
	# Block C: bei offenem Fenster im Rahmen nur der kurze Satz am Pfeil (die Karte darf keine Leistenbeschriftung verdecken).
	_hint_arrow.set("compact_card", not sides.is_empty())
	_hint_arrows.call("refresh", search_root, _hint_facts)
	# Neuer Schritt: Ausweichflaechen sofort neu rechnen, sonst verdeckt die Karte bis zu 0,5 s frisch eingeblendete Knoepfe.
	var active_hint_id: String = String(_hint_arrows.call("get_active_hint_id"))
	if active_hint_id != _avoid_hint_id:
		_avoid_hint_id = active_hint_id
		_avoid_dirty = true
		_refresh_arrow_avoid()
		_hint_arrows.call("refresh", search_root, _hint_facts)
	_keep_arrow_off_shell_window()
	# Aktiver Hinweis gewechselt: Zeile "Als Nächstes" der Auftragskarte nachfuehren.
	if not _last_step_push.is_empty() and (String(_hint_arrows.call("get_active_hint_id")) != _pushed_hint_id or _guide_card_visible() != _pushed_card_state) and _in_shell():
		_push_shell_step(Dictionary(_last_step_push.onboarding), String(_last_step_push.sentence))
	# The arrow counts as a protected area for the card (see _launch_action_rects): re-place the card when it moved.
	var arrow_rect: Rect2 = Rect2()
	if bool(_hint_arrow.call("has_content")):
		arrow_rect = _hint_arrow.call("get_arrow_rect")
	if arrow_rect != _arrow_rect_seen:
		_arrow_rect_seen = arrow_rect
		if _strip != null:
			_layout()

## Rahmen: Pfeil und Schild duerfen ein offenes Fenster (Geraet, Streifen) nicht ueberdecken, wenn ihr Ziel ausserhalb liegt
## (z. B. ein Leisteneintrag neben dem Smart Mobile). Dann bleibt der Pfeil aus, bis das Fenster zu ist; Ziele im Fenster
## (z. B. "Auftrag annehmen") zeigt er weiter.
func _keep_arrow_off_shell_window() -> void:
	if not _in_shell():
		_set_pointer_suppressed(false)
		return
	var window: Rect2 = _shell_ops.call("get_shell_window_rect")
	# Usability M1 (B2): die Karte bleibt auch ueber offenen Vollbildfenstern (Leute & Material, RRR-Service) auf ihrem festen
	# Platz sichtbar. Nur der Pfeil entfaellt, wenn er ins Fenster ragen wuerde; dann markiert der Eckwinkel den Leisteneintrag.
	var target: Rect2 = _hint_arrow.call("get_target_rect")
	var suppress: bool = false
	if window.has_area() and target.has_area() and not window.grow(2.0).encloses(target):
		suppress = bool(_shell_ops.call("set_hint_highlight", target))
		if not suppress:
			var pointer: Rect2 = Rect2(Dictionary(_hint_arrow.call("get_layout_snapshot")).get("bounds", Rect2()))
			suppress = window.intersects(pointer)
	else:
		_shell_ops.call("clear_hint_highlight")
	_set_pointer_suppressed(suppress)


func _set_pointer_suppressed(value: bool) -> void:
	if bool(_hint_arrow.get("suppress_pointer")) == value:
		return
	_hint_arrow.set("suppress_pointer", value)
	_hint_arrow.call("refresh_layout")


## Ob der Hinweis gerade als Eckwinkel an einem Leisteneintrag steht (statt als Pfeil); Rechteck des Eintrags.
func get_hint_highlight_rect() -> Rect2:
	return _shell_ops.call("get_hint_highlight_rect") if _shell_ops != null and is_instance_valid(_shell_ops) else Rect2()


func _build_hint_facts() -> void:
	_hint_root = null
	_hint_facts = {}
	_hint_retired = false
	var snapshot: Dictionary = {}
	if is_instance_valid(_runtime) and _runtime.has_method("get_snapshot"):
		snapshot = _runtime.get_snapshot()
	if String(snapshot.get("mode", "")) != "campaign":
		return
	var onboarding: Dictionary = snapshot.get("onboarding", {}) if snapshot.get("onboarding") is Dictionary else {}
	# Light check first (stage + runtime snapshot only): once nothing can open again, stop here.
	if bool(_hint_arrows.call("is_retired", {"stage": int(onboarding.get("stage_index", 0)), "runtime": snapshot})):
		_hint_retired = true
		return
	var homebase: Node = _flow.get_node_or_null("HomebaseScreen") if is_instance_valid(_flow) else null
	var operations_mode: String = _variant_text(homebase.get("_operations_mode")) if homebase != null else ""
	var meta_view: String = _variant_text(_flow.get("_current_meta_view")) if is_instance_valid(_flow) else ""
	var views: Array = []
	for view_name: String in [operations_mode, meta_view]:
		if not view_name.is_empty():
			views.append(view_name)
	var facts: Dictionary = {}
	var onboarding_facts: Variant = onboarding.get("facts", {})
	if onboarding_facts is Dictionary:
		facts = (onboarding_facts as Dictionary).duplicate()
	facts["stage"] = int(onboarding.get("stage_index", 0))
	facts["step"] = String(onboarding.get("next_step_id", ""))
	facts["view"] = operations_mode if not operations_mode.is_empty() else meta_view
	facts["views"] = views
	facts["in_mission"] = is_instance_valid(_flow) and is_instance_valid(_flow.get("_active_mission"))
	# Read-only snapshots for the state words of the hint list (the arrows never write).
	facts["runtime"] = snapshot
	if homebase != null and homebase.has_method("get_operations_snapshot"):
		facts["operations"] = homebase.call("get_operations_snapshot", false)
	_add_mission_facts(facts)
	_add_standing_places(facts, snapshot)
	# Block C: Leute laufen gerade zum Schiff bzw. steigen ein (Basis-Personal, nur lesen) -> Wartekarte statt Pfeil auf "Einsteigen".
	facts["base_boarding"] = false
	var personnel: Node = _runtime.call("get_base_personnel_runtime") if _runtime.has_method("get_base_personnel_runtime") else null
	if personnel != null and personnel.has_method("get_snapshot"):
		for person: Variant in Array(Dictionary(personnel.call("get_snapshot")).get("units", [])):
			if person is Dictionary and String((person as Dictionary).get("status", "")) in ["boarding", "moving"] and not String((person as Dictionary).get("craft_id", "")).is_empty():
				facts["base_boarding"] = true
				break
	_hint_facts = facts
	# Search root = the flow: the ship service card (MissionServices) lives next to the homebase screen, not below it.
	_hint_root = _flow if is_instance_valid(_flow) else homebase

## Block C: Einsatz-Fakten fuer die Fuehrungskette, nur lesend (Steuerung, Treiber und Schiffskarte werden nicht veraendert).
## m_landed (Schiff steht), m_team_selected, m_waypoints (Wegpunkte sichtbar), m_moving (Trupp fuehrt Befehle aus), m_planning
## (Planmodus an: erst "Ausfuehren"), m_ship_ready (Pilot und Trupp an Bord, Abheben moeglich), mission_steps (erledigte Schritte).
## Polisa: m_terminal_walkable (eine abgesetzte Person kann zum Datenterminal), m_terminal_ready (Person am Terminal), m_admin_open (Verwaltung offen).
func _add_mission_facts(facts: Dictionary) -> void:
	if not bool(facts.get("in_mission", false)):
		return
	var mission: Node = _flow.get("_active_mission")
	var driver: Node = mission.get_node_or_null("CombatLoopDriver")
	if driver != null and driver.has_method("get_mission_scenario_runtime_gate_snapshot"):
		var gates: Variant = driver.call("get_mission_scenario_runtime_gate_snapshot")
		if gates is Dictionary:
			facts["mission_steps"] = Array((gates as Dictionary).get("completed_step_ids", []))
	var controller: Node = mission.get_node_or_null("TacticalController")
	if controller == null:
		return
	if controller.has_method("get_selected_fireteam_ids"):
		facts["m_team_selected"] = PackedStringArray(controller.call("get_selected_fireteam_ids")).size() > 0
	if controller.has_method("get_visualized_waypoints_snapshot"):
		facts["m_waypoints"] = not Array(controller.call("get_visualized_waypoints_snapshot")).is_empty()
	if controller.has_method("get_fireteam_movement_snapshot"):
		facts["m_moving"] = not Array(controller.call("get_fireteam_movement_snapshot")).is_empty()
	if controller.has_method("is_planning_enabled"):
		facts["m_planning"] = bool(controller.call("is_planning_enabled"))
	var craft_id: String = String(Dictionary(mission.get_meta("singleplayer_mission_identity", {})).get("craft_id", ""))
	if craft_id.is_empty():
		return
	if controller.has_method("_is_parked_campaign_dropship"):
		facts["m_landed"] = bool(controller.call("_is_parked_campaign_dropship", craft_id))
	if controller.has_method("get_campaign_pilot_flight_guard"):
		var guard: Variant = controller.call("get_campaign_pilot_flight_guard", craft_id)
		facts["m_ship_ready"] = guard is Dictionary and bool((guard as Dictionary).get("ok", false))
	# Usability M1 (A8): Polisa-Schritte je Handlung. Nur lesen: Stationsseite und Zugang zum Datenterminal.
	if String(mission.get_meta("location_id", "")) == "polisa" and controller.has_method("get_polisa_administration_access"):
		var access: Variant = controller.call("get_polisa_administration_access", craft_id)
		if access is Dictionary:
			facts["m_terminal_ready"] = bool((access as Dictionary).get("ready", false))
			facts["m_terminal_walkable"] = bool((access as Dictionary).get("can_walk", false))
		var station: Variant = _flow.get("_polisa_station_screen")
		facts["m_admin_open"] = station is Control and (station as Control).is_visible_in_tree() and (station as Control).has_method("get_page") and String((station as Control).call("get_page")) == "administration"


## Ortsnamen der laufenden Dauerauftraege fuer die Erklaerkarten ({freight.origin}, {freight.destination}, {mining.origin}).
func _add_standing_places(facts: Dictionary, snapshot: Dictionary) -> void:
	var campaign: Dictionary = snapshot.get("campaign", {}) if snapshot.get("campaign") is Dictionary else {}
	var orders: Variant = campaign.get("standing_orders", [])
	if not orders is Array:
		return
	var locations: Dictionary = campaign.get("locations", {}) if campaign.get("locations") is Dictionary else {}
	var places: Dictionary = {}
	for order: Variant in orders:
		if not order is Dictionary or String((order as Dictionary).get("status", "")) != "active":
			continue
		var entry: Dictionary = {}
		for field: String in ["origin", "destination"]:
			var id: String = String((order as Dictionary).get(field, ""))
			if not id.is_empty():
				entry[field] = String(Dictionary(locations.get(id, {})).get("name", id))
		places[String((order as Dictionary).get("kind", ""))] = entry
	if not places.is_empty():
		facts["standing_places"] = places


## Read access for tests and later hint content: the arrow node and its controller.
func get_hint_arrow() -> Control:
	return _hint_arrow

func get_hint_arrows() -> RefCounted:
	return _hint_arrows

func _variant_text(value: Variant) -> String:
	return "" if value == null else String(value)

## Operations-Presenter der Heimatbasis, wenn er sichtbar ist und den Rahmen traegt; sonst null.
func _shell_operations() -> Node:
	if not is_instance_valid(_flow):
		return null
	var screen: Control = _flow.get_node_or_null("HomebaseScreen")
	if screen == null or not screen.is_visible_in_tree():
		return null
	var operations: Control = screen.get("_operations_presenter")
	if operations == null or not operations.is_visible_in_tree() or not operations.has_method("set_campaign_step"):
		return null
	if not operations.is_connected("shell_help_requested", toggle_help_menu):
		operations.connect("shell_help_requested", toggle_help_menu)
	return operations


func _in_shell() -> bool:
	_shell_ops = _shell_operations()
	return _shell_ops != null


## Knopf "?" der Kopfzeile: kleines Hilfemenue auf/zu.
func toggle_help_menu() -> void:
	_menu_open = not _menu_open
	if _menu_open and _hints_hidden:
		_hide_button.hide()
	_layout()


func is_help_menu_open() -> bool:
	return _menu_open


## Kampagnenschritt in die Auftragskarte: Ueberzeile "Kampagne · Schritt N von M", Titel = Satzanfang bis zum Doppelpunkt,
## darunter der Rest des Satzes (ein Satz je Schritt, keine erfundenen Teilschritte). Hinweise aus = Karte eingeklappt.
func _push_shell_step(onboarding: Dictionary, sentence: String) -> void:
	if _shell_ops == null:
		return
	var completed: bool = bool(onboarding.get("completed", false))
	var overline: String = "Kampagne · Kapitel abgeschlossen" if completed else "Kampagne · Schritt %d von %d" % [int(onboarding.get("stage_index", 0)) + 1, int(onboarding.get("stage_count", 7))]
	var title: String = sentence
	var rest: String = ""
	var split: int = sentence.find(": ")
	if split > 0 and split <= 40:
		title = sentence.substr(0, split)
		rest = sentence.substr(split + 2)
	var steps: Array = []
	if not rest.is_empty():
		steps.append({"text": rest, "plain": true})
	_last_step_push = {"onboarding": onboarding, "sentence": sentence}
	_pushed_hint_id = String(_hint_arrows.call("get_active_hint_id")) if _hint_arrows != null else ""
	# Block C: ohne eigenen Kurztext steht der Text des aktiven Schritts der Fuehrungskette dort.
	var next_text: String = String(NEXT_STEP_TEXT.get(_pushed_hint_id, ""))
	if next_text.is_empty() and _hint_arrows != null:
		next_text = String(_hint_arrows.call("get_active_text"))
	# Block C Runde 2: genau EINE Fuehrung. Laeuft die Kette, zaehlt auch die Auftragskarte deren Schritte ("Mission 1 · Schritt 2/19");
	# steht die Hinweiskarte selbst (Pfeil mit Karte oder Karte allein), ist die Auftragskarte ausgeblendet (leerer Titel).
	var step: Dictionary = Dictionary(_hint_arrows.call("get_active_step")) if _hint_arrows != null and not _hints_hidden else {}
	if not String(step.get("chain", "")).is_empty():
		overline = "%s · Schritt %d/%d" % [String(step.chain), int(step.get("index", 1)), int(step.get("count", 1))]
	_pushed_card_state = _guide_card_visible()
	if _pushed_card_state:
		title = ""
	_shell_ops.call("set_campaign_step", overline, title, steps, _hints_hidden, next_text)


func refresh() -> void:
	_update_hint_arrows()
	# O11: Bei offenem Einsatzbericht bleibt die Hinweiskarte aus (sie darf den Bericht nicht überlappen).
	if is_instance_valid(_flow) and String(_flow.get("_current_meta_view")) in ["inspection", "debrief"]:
		visible = false
		return
	if not is_instance_valid(_runtime) or not _runtime.has_method("get_snapshot") or _strip == null:
		visible = false
		return
	var snapshot: Dictionary = _runtime.get_snapshot()
	if String(snapshot.get("mode", "")) != "campaign":
		visible = false
		return
	if is_instance_valid(_flow) and _flow.has_method("is_context_overlay_obscured") and _flow.is_context_overlay_obscured():
		visible = false
		return
	var homebase: Node = _flow.get_node_or_null("HomebaseScreen") if is_instance_valid(_flow) else null
	var detail_popup: Control = homebase.get_node_or_null("CharacterSheetPopup") if homebase != null else null
	var operations:Node=homebase.get("_operations_presenter") if homebase!=null else null
	var flyout_open:bool=operations!=null and operations.has_method("is_workspace_flyout_open") and bool(operations.call("is_workspace_flyout_open"))
	var mission:Node=_flow.get("_active_mission") if is_instance_valid(_flow) else null
	var mission_details:Control=mission.get_node_or_null("TacticalUI/CharacterOverlay") if is_instance_valid(mission) else null
	if flyout_open or (mission_details!=null and mission_details.is_visible_in_tree()) or (detail_popup != null and detail_popup.is_visible_in_tree()) or (homebase != null and String(homebase.get("_operations_mode")) in ["services","jobs"]) or (is_instance_valid(_flow) and String(_flow.get("_current_meta_view")) == "star_map"):
		# These views already carry their own instructions. Keep the global
		# floating guidance clear of identity, map headings and close actions.
		visible = false
		return
	visible = true
	var onboarding: Dictionary = snapshot.get("onboarding", {})
	var checkpoint: Dictionary = _flow.get_meta("campaign_checkpoint_result", {}) if is_instance_valid(_flow) else {}
	var checkpoint_guard: Dictionary=Dictionary(_runtime.call("get_snapshot").get("checkpoint_guard",{}))
	var active_save: Dictionary = _flow.get_meta("campaign_active_checkpoint_result", {}) if is_instance_valid(_flow) else {}
	var in_mission := is_instance_valid(mission)
	var signature := JSON.stringify({"view_mode":String(homebase.get("_operations_mode")) if homebase != null else "", "in_mission":in_mission,"active_save":active_save,"checkpoint_guard":checkpoint_guard,"onboarding": onboarding, "checkpoint_ok": checkpoint.get("ok", true), "checkpoint_deferred": checkpoint.get("deferred", false), "has_checkpoint": not checkpoint.is_empty()})
	if signature == _signature:
		return
	_signature = signature
	_render_count += 1
	_step_id = String(onboarding.get("next_step_id", "base_ready"))
	var step: Array = STEPS.get(_step_id, ["campaign.job", "Aktuellen Auftrag und den Sperrgrund im Operationsfenster prüfen. Ein abgebrochener Ausflug kann erneut begonnen werden."])
	_help_id = String(step[0])
	_title.text = "Kampagne: Kapitel abgeschlossen" if bool(onboarding.get("completed",false)) else "Kampagne: Schritt %d / %d" % [int(onboarding.get("stage_index",0))+1,int(onboarding.get("stage_count",7))]
	_guidance.text = String(step[1])
	_checkpoint_label.text = "Speichert an Basis-Meilensteinen." if checkpoint.is_empty() else ("Automatisches Speichern ausstehend." if bool(checkpoint.get("deferred", false)) else ("Basisstand gespeichert." if bool(checkpoint.get("ok", false)) else "Speichern fehlgeschlagen. Der letzte Basisstand bleibt erhalten."))
	if not bool(checkpoint_guard.get("ok",true)): _checkpoint_label.text=String(checkpoint_guard.get("message","Speichern wartet auf die Rückkehr aller Schiffe"))
	if in_mission:
		_checkpoint_label.text = "Stabilen Einsatz über Escape → Kampagne speichern sichern."
		if not active_save.is_empty():
			_checkpoint_label.text = "Einsatzstand gespeichert; Fortsetzen nimmt diesen Einsatz wieder auf." if active_save.get("ok", false) else "Einsatz noch nicht speicherbar; der letzte gespeicherte Stand bleibt erhalten."
	_service.register_control(_guidance, _help_id)
	_service.register_control(_help_button, _help_id)
	_guidance.visible = not _hints_hidden
	if _in_shell():
		_push_shell_step(onboarding, _guidance.text)
		# Speichermeldung: Zeit in der Kopfzeile, Text im Funk.
		var saved_signature: String = _checkpoint_label.text
		if saved_signature != _saved_signature:
			_saved_signature = saved_signature
			_shell_ops.call("post_radio", "Basis: " + _checkpoint_label.text)
			if bool(checkpoint.get("ok", false)):
				_shell_ops.call("set_shell_saved_text", "Gespeichert " + Time.get_time_string_from_system().substr(0, 5))
	_layout()
	if not _hints_hidden and not _seen.has(_help_id):
		_seen[_help_id] = true
		_show_compact_help()

func hide_hints() -> void:
	_hints_hidden = true
	if _hint_arrows != null: _hint_arrows.call("set_enabled", false)
	_guidance.hide()
	_hide_button.hide()
	_dismiss_popup()
	if _in_shell():
		_signature = ""
		refresh()
	_layout()

func reopen_help() -> void:
	_hints_hidden = false
	if _hint_arrows != null: _hint_arrows.call("set_enabled", true)
	_guidance.show()
	_hide_button.show()
	if _in_shell():
		_menu_open = true
		_signature = ""
		refresh()
	_show_help(true)

func set_help_mode(mode: String) -> void:
	_service.set_help_mode(mode)
	if _hint_arrows != null: _hint_arrows.call("set_help_mode", mode)
	if mode == "off" and _popup != null:
		_dismiss_popup()

func _begin_hover() -> void:
	_hide_timer.stop()
	_hover_timer.start()
	if _service.get_help_mode() == "expanded":
		_detail_timer.start()

func _end_hover() -> void:
	_hover_timer.stop()
	_detail_timer.stop()
	if not _pinned:
		_hide_timer.start()

func _show_expanded_help() -> void:
	if _service.get_help_mode() == "expanded":
		_show_help(true)

func _show_compact_help() -> void:
	_show_help(false)

func _guide_card_visible() -> bool:
	return not _hints_hidden and _hint_arrow != null and is_instance_valid(_hint_arrow) and bool(_hint_arrow.call("has_content"))


func _show_help(pinned: bool) -> void:
	if not visible or _hints_hidden or _help_id.is_empty():
		return
	# Block C: neben der Hinweiskarte kein zweiter Erklaerkasten von selbst (nur auf Wunsch).
	if not pinned and not _in_shell() and _guide_card_visible():
		return
	# Rahmen: ohne sichtbare Auftragskarte (z. B. breiter Streifen Personal/Trupp/Flugdeck offen) erscheint der Erklaerkasten
	# nicht von selbst, nur auf ausdruecklichen Wunsch ("Hilfe zeigen"); er soll keine Leiste und keinen Streifen verdecken.
	if not pinned and _in_shell() and not (_shell_ops.call("get_campaign_step_rect") as Rect2).has_area():
		return
	var payload: Dictionary = _service.request_help(_help_id, HELP_SERVICE.DEFAULT_COMPACT_DELAY_SECONDS, pinned)
	if String(payload.get("level", "none")) == "none":
		_dismiss_popup()
		return
	_pinned = pinned
	_popup.show_help(payload, _strip.get_global_rect(), get_viewport_rect().size, pinned)
	_popup.position = Vector2.ZERO
	_popup_host.show()
	_dismiss_button.show()
	_layout()
	_fit_popup_content()
	call_deferred("_fit_popup_content")

func _dismiss_popup() -> void:
	_pinned = false
	_hover_timer.stop()
	_hide_timer.stop()
	_detail_timer.stop()
	_popup.hide_help()
	_popup_host.hide()
	_dismiss_button.hide()

func _layout() -> void:
	if _strip == null:
		return
	if _in_shell():
		_layout_shell_menu()
		return
	# Block C: zeigt die Fuehrung ihre Hinweiskarte (Einsatz, Sternkarte), gibt es nur diese eine Karte; die alte Kampagnenkarte
	# erscheint wieder, sobald keine Hinweiskarte steht oder die Hinweise aus sind (dort liegt "?" zum Wiedereinschalten).
	_strip.visible = not _guide_card_visible()
	_checkpoint_label.visible = true
	_guidance.visible = not _hints_hidden
	_help_button.text = "?"
	if not _guidance_moved: _strip.position = Vector2(210, 88)
	# UI-Paket Trupp-Kleinfehler: Karte nur so breit wie der freie Streifen rechts neben den Fenstern der Basis
	# (1920: ca. 460 px frei -> 440; 1280: ca. 300 px frei -> 280), Knoepfe umbrechen in eigener Zeile.
	var view_w: float = get_viewport_rect().size.x
	var right_strip: bool = _base_squad_view_visible()
	var card_w: float = 300.0 if _hints_hidden else ((440.0 if view_w >= 1800.0 else 280.0) if right_strip else maxf(300, minf(560, view_w - 640)))
	_strip.size.x = card_w
	if _hints_hidden and not _guidance_moved: _strip.position=Vector2(maxf(210,view_w-500),8)
	_guidance.custom_minimum_size.x = maxf(200.0, card_w - 24.0)
	_checkpoint_label.custom_minimum_size.x = maxf(200.0, card_w - 24.0)
	_strip.reset_size()
	if not _guidance_moved:
		_strip.position = _free_guidance_position(_launch_action_rects())
		var limit: Vector2 = (get_viewport_rect().size - _strip.size - Vector2(8, 8)).max(Vector2(8, 8))
		_strip.position = _strip.position.clamp(Vector2(8, 8), limit)
	if _popup_host.visible:
		_place_popup_host()


## Rahmen: die Karte ist ein kleines Menue unter dem "?" der Kopfzeile (rechts buendig), nur offen nach Klick auf "?".
func _layout_shell_menu() -> void:
	_guidance.visible = false
	_checkpoint_label.visible = false
	_help_button.text = "Hilfe zeigen"
	_help_button.custom_minimum_size = Vector2(0, 28)
	_strip.visible = _menu_open
	_strip.size.x = 0.0
	_strip.reset_size()
	var anchor: Rect2 = _shell_ops.call("get_shell_help_rect")
	var view: Vector2 = get_viewport_rect().size
	var x: float = (anchor.end.x if anchor.has_area() else view.x - 16.0) - _strip.size.x
	var y: float = (anchor.end.y if anchor.has_area() else 32.0) + 6.0
	_strip.position = Vector2(clampf(x, 8.0, maxf(view.x - _strip.size.x - 8.0, 8.0)), y)
	if _popup_host.visible:
		_place_popup_host()


func _free_guidance_position(protected: Array[Rect2]) -> Vector2:
	# Playtest L04: the hint card must never sit on an action and swallow part of its clicks.
	var view: Vector2 = get_viewport_rect().size
	var card: Vector2 = _strip.size
	var right: float = maxf(210.0, view.x - card.x - 8.0)
	var candidates: Array[Vector2] = [_strip.position, Vector2(maxf(210.0, view.x - card.x - 16.0), 88.0), Vector2(maxf(210.0, view.x - card.x - 16.0), 8.0), Vector2(210.0, 8.0)]
	if _base_squad_view_visible():
		# Trupp & Ausruestung / Flugdeck: zuerst der freie Streifen rechts neben den Fenstern (deckt nichts mit Bedienung ab).
		candidates = [Vector2(right, 88.0), Vector2(right, 8.0), _strip.position, Vector2(210.0, 8.0)]
	for protected_rect: Rect2 in protected:
		candidates.append(Vector2(right, protected_rect.end.y + 12.0))
	var best: Vector2 = _strip.position
	var best_overlap: float = INF
	for candidate: Vector2 in candidates:
		var rect := Rect2(candidate, card)
		var overlap: float = 0.0
		for protected_rect: Rect2 in protected:
			overlap += rect.intersection(protected_rect).get_area()
		if overlap < best_overlap:
			best_overlap = overlap
			best = candidate
		if overlap <= 0.0:
			break
	return best


## True, solange die Heimatbasis im Bereich "Trupp & Ausruestung"/Flugdeck (Modus squad) sichtbar ist.
func _base_squad_view_visible() -> bool:
	if not is_instance_valid(_flow):
		return false
	var screen: Control = _flow.get_node_or_null("HomebaseScreen")
	if screen == null or not screen.is_visible_in_tree():
		return false
	var operations: Control = screen.get("_operations_presenter")
	return operations != null and operations.is_visible_in_tree() and String(operations.get("_mode")) in ["squad", "mission"]


func _launch_action_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = _operations_action_rects().duplicate()
	# The hint arrow is protected like the launch actions: the card must not cover it.
	if is_instance_valid(_hint_arrow) and bool(_hint_arrow.call("has_content")):
		# Ankermodus (B2): Karte und Pfeil stehen getrennt; jedes Teil einzeln schuetzen statt der grossen Huelle.
		for arrow_rect: Rect2 in [_hint_arrow.call("get_card_rect"), _hint_arrow.call("get_pointer_rect")] if not String(_hint_arrow.call("get_card_slot")).is_empty() else [_hint_arrow.call("get_arrow_rect")]:
			if arrow_rect.size.x > 0.0 and arrow_rect.size.y > 0.0:
				rects.append(arrow_rect)
	return rects


func _operations_action_rects() -> Array[Rect2]:
	if not is_instance_valid(_flow):
		return []
	var screen: Control = _flow.get_node_or_null("HomebaseScreen")
	if screen == null:
		return []
	var operations: Control = screen.get("_operations_presenter")
	var rects: Array[Rect2] = []
	if operations != null and operations.has_method("get_launch_action_rects"):
		rects.append_array(operations.call("get_launch_action_rects"))
	# Meldung 25.11.: Hinweiskarte und Hilfefenster deckten Knoepfe im Inhalt ab (Personal-Sortierung, Namen, Schiffswahl) und
	# fingen dort die Maus ab. Alle sichtbaren, freigegebenen Knoepfe der Heimatbasis gelten deshalb als geschuetzt.
	_append_button_rects(screen, rects)
	return rects


func _append_button_rects(node: Node, rects: Array[Rect2]) -> void:
	for child: Node in node.get_children():
		if child is BaseButton:
			var button: BaseButton = child
			if button.is_visible_in_tree() and not button.disabled:
				var rect: Rect2 = button.get_global_rect()
				var parent: Node = button.get_parent()
				while parent != null and rect.has_area():
					if parent is Control and (parent as Control).clip_contents:
						rect = rect.intersection((parent as Control).get_global_rect())
					parent = parent.get_parent()
				if rect.has_area():
					rects.append(rect)
		_append_button_rects(child, rects)


func _fit_popup_content() -> void:
	if not _popup.visible:
		return
	var frame: Control = _popup.get_node("HelpFrame")
	var content_height: float = maxf(_popup.size.y, frame.get_combined_minimum_size().y)
	_popup.custom_minimum_size = Vector2(_popup.size.x, content_height)
	_popup.position = Vector2.ZERO
	_place_popup_host()


func _place_popup_host() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var content_width: float = _popup.custom_minimum_size.x + _popup_host.get_v_scroll_bar().get_combined_minimum_size().x + 2
	var height: float = minf(_popup.custom_minimum_size.y, viewport_size.y * 0.45)
	var preferred_y: float = _strip.get_global_rect().end.y + 8
	height = minf(height, maxf(viewport_size.y - preferred_y - 16, 96))
	var window_size := Vector2(minf(content_width, viewport_size.x - 32), height)
	var forbidden: Array[Rect2] = _launch_action_rects()
	var candidates := [Vector2(_strip.position.x, preferred_y), Vector2(viewport_size.x - window_size.x - 16, preferred_y), Vector2(_strip.position.x, viewport_size.y - height - 16)]
	if _shell_ops != null and is_instance_valid(_shell_ops):
		# Rahmen: der Erklaerkasten steht links neben der Auftragskarte der rechten Spalte (oder darunter).
		var card: Rect2 = _shell_ops.call("get_campaign_step_rect")
		var top: float = card.position.y if card.has_area() else 48.0
		var left_edge: float = card.position.x if card.has_area() else viewport_size.x - 336.0
		height = minf(minf(_popup.custom_minimum_size.y, viewport_size.y * 0.45), maxf(viewport_size.y - top - 16.0, 96.0))
		window_size = Vector2(minf(content_width, viewport_size.x - 32), height)
		candidates = [Vector2(left_edge - window_size.x - 8.0, top), Vector2(left_edge - window_size.x - 8.0, viewport_size.y - height - 152.0)]
		if _menu_open:
			forbidden.append(_strip.get_global_rect())
	for point in candidates:
		var candidate := Rect2(point, window_size)
		if not Rect2(Vector2.ZERO, viewport_size).encloses(candidate):
			continue
		var blocked := false
		for protected in forbidden:
			if candidate.intersects(protected):
				blocked = true
				break
		if not blocked:
			_popup_host.position = point
			_popup_host.size = window_size
			return
	# A cramped view keeps the help in the left reading column with scrolling.
	# Im Rahmen liegt links die Leiste: dann rechts am Rand unter der Kopfzeile.
	if _shell_ops != null and is_instance_valid(_shell_ops):
		_popup_host.position = Vector2(maxf(viewport_size.x - window_size.x - 16.0, 64.0), 48.0)
		_popup_host.size = window_size
		return
	_popup_host.position = Vector2(16, preferred_y)
	_popup_host.size = window_size

func get_presentation_snapshot() -> Dictionary:
	return {"step_id": _step_id, "help_id": _help_id, "guidance": _guidance.text if _guidance != null else "", "hints_hidden": _hints_hidden, "popup_visible": _popup.visible if _popup != null else false, "render_count": _render_count, "help_mode": _service.get_help_mode()}

func _drag_guidance(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		_guidance_dragging=event.pressed
	elif event is InputEventMouseMotion and _guidance_dragging:
		_guidance_moved=true
		var limit: Vector2=get_viewport_rect().size-_strip.size-Vector2(8,8)
		_strip.position=(_strip.position+event.relative).clamp(Vector2(8,8),limit.max(Vector2(8,8)))
		if _popup_host.visible: _place_popup_host()
