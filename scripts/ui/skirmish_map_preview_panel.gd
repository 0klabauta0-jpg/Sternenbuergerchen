extends PanelContainer
## Gefecht-Feld neben der Menueleiste: Draufsicht der gewaehlten Karte, Groesse, Gegner, Zeitlimit, Truppe und
## der Knopf "Gefecht starten". Liest nur Daten; die Wahl von Karte und Truppe haelt das Hauptmenue, der Start
## geht weiter ueber GameStartContract. Die Vorschau entsteht je Karte einmal im Hintergrund und bleibt gecacht.
## Task: docs/tasks/GEFECHT_KARTENVORSCHAU_STARTKNOPF_2026_12_05.md

signal start_requested

const BUILDER = preload("res://scripts/ui/skirmish_map_preview_builder.gd")
const THEME = preload("res://scripts/ui/tactical_ui_theme.gd")
const TOKENS = preload("res://scripts/ui/ui_tokens.gd")
## Ruhige Tafel (Nutzerrueckmeldung 05.12.2026): halbtransparent, gleichmaessiger Innenabstand, Angaben als
## Bezeichnung/Wert-Zeilen, Startknopf dunkel mit schmalem Ocker-Strich wie die Hauptmenue-Eintraege.
## Task: docs/tasks/HAUPTMENUE_LESBARKEIT_GEFECHT_FELD_2026_12_05.md
const PANEL_WIDTH := 600.0
const PANEL_PADDING := 24.0
const PANEL_ALPHA := 0.86
const WELL_PADDING := 8.0
## Breite folgt dem Inhalt (600 - 2 x 24 - 2 x 8); Hoehe dem Bildformat des Builders (520 x 270).
const IMAGE_SIZE := Vector2(536.0, 278.0)
const START_BUTTON_SIZE := Vector2(240.0, 44.0)
const ACCENT_WIDTH := 3.0

## map_path -> {"texture", "columns", "rows", "source"}; bleibt fuer die Laufzeit des Menues.
var _previews: Dictionary = {}
## map_path -> {"task_id", "key"} fuer laufende Hintergrundarbeit.
var _pending: Dictionary = {}
var _results: Dictionary = {}
var _results_mutex := Mutex.new()
var _summary: Dictionary = {}
var _map_path := ""

var _title_label: Label
var _image_rect: TextureRect
var _status_label: Label
var _size_label: Label
var _enemy_label: Label
var _time_label: Label
var _legend_row: HBoxContainer
var _troop_label: Label
var _start_button: Button
var _start_accent: ColorRect


func _init() -> void:
	name = "GefechtPreviewPanel"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	add_theme_stylebox_override("panel", THEME.new_shadow_box(Color(TOKENS.SURFACE_1, PANEL_ALPHA), TOKENS.LINE, 1,
		Vector4(PANEL_PADDING, PANEL_PADDING, PANEL_PADDING, PANEL_PADDING), TOKENS.RADIUS, 8, 2, 0.35))
	var box := VBoxContainer.new()
	box.name = "GefechtPreviewBox"
	box.add_theme_constant_override("separation", TOKENS.SPACE_16)
	add_child(box)
	_build_header(box)
	_build_image_well(box)
	_build_legend(box)
	_build_facts(box)
	_build_divider(box)
	_build_start_button(box)
	set_process(false)
	visibility_changed.connect(_refresh_preview_if_shown)
	_show_empty()


func _build_header(parent: Control) -> void:
	var header := VBoxContainer.new()
	header.name = "GefechtPreviewHeader"
	header.add_theme_constant_override("separation", TOKENS.SPACE_4)
	parent.add_child(header)
	var overline := _make_label(header, "GefechtPreviewOverline", TOKENS.FONT_14, true)
	overline.text = "GEFECHTSKARTE"
	var tracked := FontVariation.new()
	tracked.base_font = TOKENS.font_body(TOKENS.WEIGHT_MEDIUM)
	tracked.spacing_glyph = 2
	overline.add_theme_font_override("font", tracked)
	_title_label = _make_label(header, "GefechtPreviewTitle", TOKENS.FONT_26, false)
	_title_label.add_theme_font_override("font", TOKENS.font_heading(TOKENS.WEIGHT_SEMIBOLD))


## Dunkle Mulde mit duenner Kante; Bild und Statuszeile liegen uebereinander, die Hoehe bleibt beim Laden gleich.
func _build_image_well(parent: Control) -> void:
	var well := PanelContainer.new()
	well.name = "GefechtPreviewWell"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_theme_stylebox_override("panel", THEME.new_box(Color(TOKENS.INK, 0.72), Color(TOKENS.LINE, 0.7), 1,
		Vector4(WELL_PADDING, WELL_PADDING, WELL_PADDING, WELL_PADDING), TOKENS.RADIUS_CHIP))
	parent.add_child(well)
	_image_rect = TextureRect.new()
	_image_rect.name = "GefechtPreviewImage"
	_image_rect.custom_minimum_size = IMAGE_SIZE
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image_rect.tooltip_text = "Draufsicht der Karte in Spielausrichtung."
	well.add_child(_image_rect)
	var center := CenterContainer.new()
	center.name = "GefechtPreviewStatusCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(center)
	_status_label = _make_label(center, "GefechtPreviewStatus", TOKENS.FONT_16, true)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Farbpunkte in denselben Farben, die der Builder in die Vorschau zeichnet.
func _build_legend(parent: Control) -> void:
	_legend_row = HBoxContainer.new()
	_legend_row.name = "GefechtPreviewLegend"
	_legend_row.add_theme_constant_override("separation", TOKENS.SPACE_16)
	_legend_row.tooltip_text = "Türkis: eure Landestelle · Rot: Gegner · Gelb: Ziel"
	parent.add_child(_legend_row)
	for item: Array in [["Own", BUILDER.OWN_MARKER_COLOR, "Eure Landestelle"], ["Enemy", BUILDER.ENEMY_MARKER_COLOR, "Gegner"],
			["Objective", BUILDER.OBJECTIVE_MARKER_COLOR, "Ziel"]]:
		var entry := HBoxContainer.new()
		entry.name = "GefechtLegend" + String(item[0])
		entry.add_theme_constant_override("separation", TOKENS.SPACE_8)
		_legend_row.add_child(entry)
		var dot_center := CenterContainer.new()
		entry.add_child(dot_center)
		var dot := ColorRect.new()
		dot.name = "Dot"
		dot.color = item[1]
		dot.custom_minimum_size = Vector2(10.0, 10.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_center.add_child(dot)
		var label := _make_label(entry, "Label", TOKENS.FONT_14, true)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.text = String(item[2])


## Zwei Spalten: Bezeichnung gedaempft, Wert in Creme. Die Werte-Labels behalten ihre Namen fuer die Pruefer.
func _build_facts(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.name = "GefechtFactsGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", TOKENS.SPACE_24)
	grid.add_theme_constant_override("v_separation", TOKENS.SPACE_8)
	parent.add_child(grid)
	_size_label = _add_fact(grid, "Größe", "GefechtSizeLabel")
	_enemy_label = _add_fact(grid, "Gegner", "GefechtEnemyLabel")
	_time_label = _add_fact(grid, "Zeitlimit", "GefechtTimeLabel")
	_troop_label = _add_fact(grid, "Truppe", "GefechtTroopSummaryLabel")


func _add_fact(grid: GridContainer, caption: String, value_name: String) -> Label:
	var key := _make_label(grid, value_name.replace("Label", "Caption"), TOKENS.FONT_16, true)
	key.autowrap_mode = TextServer.AUTOWRAP_OFF
	key.text = caption
	var value := _make_label(grid, value_name, TOKENS.FONT_16, false)
	value.add_theme_font_override("font", TOKENS.font_body(TOKENS.WEIGHT_MEDIUM))
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return value


func _build_divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.name = "GefechtPreviewDivider"
	line.color = Color(TOKENS.LINE, 0.8)
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


## Dunkler Knopf mit Creme-Schrift und schmalem Ocker-Strich links; Hover hebt die Flaeche und rahmt in Ocker.
func _build_start_button(parent: Control) -> void:
	_start_button = Button.new()
	_start_button.name = "GefechtStartButton"
	_start_button.text = "Gefecht starten"
	_start_button.tooltip_text = "Startet das Gefecht mit der gewählten Karte und Truppe."
	_start_button.custom_minimum_size = START_BUTTON_SIZE
	_start_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_start_button.focus_mode = Control.FOCUS_ALL
	var margin := Vector4(TOKENS.SPACE_24, 0.0, TOKENS.SPACE_24, 0.0)
	_start_button.add_theme_stylebox_override("normal", THEME.new_box(TOKENS.SURFACE_2, TOKENS.LINE, 1, margin, TOKENS.RADIUS))
	_start_button.add_theme_stylebox_override("hover", THEME.new_box(TOKENS.SURFACE_3, TOKENS.AMBER, 1, margin, TOKENS.RADIUS))
	_start_button.add_theme_stylebox_override("pressed", THEME.new_box(TOKENS.SURFACE_3, TOKENS.AMBER, 1, margin, TOKENS.RADIUS))
	_start_button.add_theme_stylebox_override("hover_pressed", THEME.new_box(TOKENS.SURFACE_3, TOKENS.AMBER, 1, margin, TOKENS.RADIUS))
	_start_button.add_theme_stylebox_override("disabled", THEME.new_box(Color(TOKENS.SURFACE_1, 0.6), Color(TOKENS.LINE, 0.6), 1, margin, TOKENS.RADIUS))
	var focus: StyleBoxFlat = THEME.new_box(TOKENS.AMBER, TOKENS.AMBER, 2, margin, TOKENS.RADIUS)
	focus.draw_center = false
	focus.expand_margin_left = 3.0
	focus.expand_margin_right = 3.0
	focus.expand_margin_top = 3.0
	focus.expand_margin_bottom = 3.0
	_start_button.add_theme_stylebox_override("focus", focus)
	_start_button.add_theme_font_override("font", TOKENS.font_heading(TOKENS.WEIGHT_SEMIBOLD))
	_start_button.add_theme_font_size_override("font_size", TOKENS.FONT_20)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_start_button.add_theme_color_override(color_name, TOKENS.TEXT)
	_start_button.add_theme_color_override("font_disabled_color", TOKENS.TEXT_DISABLED)
	_start_button.pressed.connect(_on_start_pressed)
	parent.add_child(_start_button)
	_start_accent = ColorRect.new()
	_start_accent.name = "GefechtStartAccent"
	_start_accent.color = TOKENS.AMBER
	_start_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_accent.anchor_bottom = 1.0
	_start_accent.offset_left = 1.0
	_start_accent.offset_top = 1.0
	_start_accent.offset_right = 1.0 + ACCENT_WIDTH
	_start_accent.offset_bottom = -1.0
	_start_button.add_child(_start_accent)


func _make_label(parent: Control, node_name: String, font_size: int, muted: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", TOKENS.font_body(TOKENS.WEIGHT_REGULAR))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TOKENS.TEXT_MUTED if muted else TOKENS.TEXT)
	parent.add_child(label)
	return label


## Builder-Texte lauten "Bezeichnung: Wert"; die Bezeichnung steht schon in der linken Spalte.
static func _value_of(text: String) -> String:
	var split := text.find(": ")
	return text.substr(split + 2) if split >= 0 else text


func _set_start_enabled(enabled: bool) -> void:
	_start_button.disabled = not enabled
	_start_accent.visible = enabled


## Karte zeigen; ein leerer Eintrag sperrt den Start.
func show_map(entry: Dictionary) -> void:
	_map_path = String(entry.get("path", ""))
	if _map_path.is_empty():
		_show_empty()
		return
	_summary = BUILDER.read_summary(entry)
	_title_label.text = String(_summary.title)
	_enemy_label.text = _value_of(BUILDER.enemy_text(_summary))
	_time_label.text = _value_of(BUILDER.time_text(_summary))
	_set_start_enabled(true)
	_refresh_preview_if_shown()


## Erst bauen, wenn das Feld sichtbar ist: Das Hauptmenue waehlt beim Start schon eine Karte vor.
func _refresh_preview_if_shown() -> void:
	if _map_path.is_empty() or not is_visible_in_tree():
		return
	_request_preview(_map_path, PackedStringArray(_summary.get("enemy_markers", [])))
	_apply_preview()


func set_troop_text(text: String) -> void:
	_troop_label.text = text


func get_preview_state(map_path: String) -> String:
	if _previews.has(map_path):
		return "ready"
	if _pending.has(map_path):
		return "building"
	return "none"


func get_preview_source(map_path: String) -> String:
	return String(Dictionary(_previews.get(map_path, {})).get("source", ""))


func _show_empty() -> void:
	_summary = {}
	_title_label.text = "Keine Karte gewählt"
	_image_rect.texture = null
	_status_label.text = "Wähle links eine Karte."
	_status_label.visible = true
	_size_label.text = "–"
	_enemy_label.text = "–"
	_time_label.text = "–"
	_set_start_enabled(false)


func _on_start_pressed() -> void:
	if _start_button.disabled or _map_path.is_empty():
		return
	start_requested.emit()


func _request_preview(map_path: String, enemy_markers: PackedStringArray) -> void:
	if _previews.has(map_path) or _pending.has(map_path):
		if _previews.has(map_path):
			_previews[map_path]["source"] = "memory"
		return
	var key: String = BUILDER.cache_key(map_path)
	var cached: Dictionary = BUILDER.load_cached(key)
	if bool(cached.get("ok", false)):
		_store_preview(map_path, cached, "disk")
		return
	var task_id: int = WorkerThreadPool.add_task(_build_in_background.bind(map_path, enemy_markers), false, "Gefecht-Kartenvorschau")
	_pending[map_path] = {"task_id": task_id, "key": key}
	set_process(true)


func _build_in_background(map_path: String, enemy_markers: PackedStringArray) -> void:
	var result: Dictionary = BUILDER.build_preview(map_path, enemy_markers)
	_results_mutex.lock()
	_results[map_path] = result
	_results_mutex.unlock()


## Laeuft nur, solange eine Vorschau im Hintergrund entsteht.
func _process(_delta: float) -> void:
	for map_path: String in _pending.keys():
		var job: Dictionary = _pending[map_path]
		if not WorkerThreadPool.is_task_completed(int(job.task_id)):
			continue
		WorkerThreadPool.wait_for_task_completion(int(job.task_id))
		_pending.erase(map_path)
		_results_mutex.lock()
		var result: Dictionary = _results.get(map_path, {})
		_results.erase(map_path)
		_results_mutex.unlock()
		if bool(result.get("ok", false)):
			BUILDER.store_cached(String(job.key), result)
			_store_preview(map_path, result, "built")
		else:
			_previews[map_path] = {"texture": null, "columns": 0, "rows": 0, "source": "failed"}
		if map_path == _map_path:
			_apply_preview()
	if _pending.is_empty():
		set_process(false)


func _store_preview(map_path: String, result: Dictionary, source: String) -> void:
	_previews[map_path] = {
		"texture": ImageTexture.create_from_image(result.image),
		"columns": int(result.columns),
		"rows": int(result.rows),
		"source": source,
	}


func _apply_preview() -> void:
	var preview: Dictionary = _previews.get(_map_path, {})
	if preview.is_empty():
		_image_rect.texture = null
		_status_label.text = "Vorschau wird erstellt …"
		_status_label.visible = true
		_size_label.text = "wird ermittelt …"
		return
	_image_rect.texture = preview.texture
	if preview.texture == null:
		_status_label.text = "Für diese Karte gibt es keine Vorschau."
		_status_label.visible = true
		_size_label.text = "unbekannt"
		return
	_status_label.text = ""
	_size_label.text = _value_of(BUILDER.size_text(int(preview.columns), int(preview.rows)))
	_status_label.visible = false


func _exit_tree() -> void:
	for job: Dictionary in _pending.values():
		WorkerThreadPool.wait_for_task_completion(int(job.task_id))
	_pending.clear()
