extends PanelContainer
## Gefecht-Feld neben der Menueleiste: Draufsicht der gewaehlten Karte, Groesse, Gegner, Zeitlimit, Truppe und
## der Knopf "Gefecht starten". Liest nur Daten; die Wahl von Karte und Truppe haelt das Hauptmenue, der Start
## geht weiter ueber GameStartContract. Die Vorschau entsteht je Karte einmal im Hintergrund und bleibt gecacht.
## Task: docs/tasks/GEFECHT_KARTENVORSCHAU_STARTKNOPF_2026_12_05.md

signal start_requested

const BUILDER = preload("res://scripts/ui/skirmish_map_preview_builder.gd")
const THEME = preload("res://scripts/ui/tactical_ui_theme.gd")
const PANEL_WIDTH := 560.0
const IMAGE_SIZE := Vector2(520.0, 270.0)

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
var _legend_label: Label
var _troop_label: Label
var _start_button: Button


func _init() -> void:
	name = "GefechtPreviewPanel"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	THEME.style_card(self)
	var box := VBoxContainer.new()
	box.name = "GefechtPreviewBox"
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_title_label = _make_label(box, "GefechtPreviewTitle", 22, false)
	THEME.style_section_heading(_title_label, 22)
	_image_rect = TextureRect.new()
	_image_rect.name = "GefechtPreviewImage"
	_image_rect.custom_minimum_size = IMAGE_SIZE
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image_rect.tooltip_text = "Draufsicht der Karte in Spielausrichtung."
	box.add_child(_image_rect)
	_status_label = _make_label(box, "GefechtPreviewStatus", 15, true)
	_legend_label = _make_label(box, "GefechtPreviewLegend", 15, true)
	_legend_label.text = "Türkis: eure Landestelle · Rot: Gegner · Gelb: Ziel"
	_size_label = _make_label(box, "GefechtSizeLabel", 17, false)
	_enemy_label = _make_label(box, "GefechtEnemyLabel", 17, false)
	_time_label = _make_label(box, "GefechtTimeLabel", 17, false)
	_troop_label = _make_label(box, "GefechtTroopSummaryLabel", 17, false)
	_start_button = Button.new()
	_start_button.name = "GefechtStartButton"
	_start_button.text = "Gefecht starten"
	_start_button.tooltip_text = "Startet das Gefecht mit der gewählten Karte und Truppe."
	_start_button.custom_minimum_size = Vector2(0.0, 48.0)
	_start_button.focus_mode = Control.FOCUS_ALL
	THEME.style_command_button(_start_button, "accent")
	_start_button.add_theme_font_size_override("font_size", 20)
	_start_button.pressed.connect(_on_start_pressed)
	box.add_child(_start_button)
	set_process(false)
	visibility_changed.connect(_refresh_preview_if_shown)
	_show_empty()


func _make_label(parent: Control, node_name: String, font_size: int, muted: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	THEME.style_label(label, muted, font_size)
	parent.add_child(label)
	return label


## Karte zeigen; ein leerer Eintrag sperrt den Start.
func show_map(entry: Dictionary) -> void:
	_map_path = String(entry.get("path", ""))
	if _map_path.is_empty():
		_show_empty()
		return
	_summary = BUILDER.read_summary(entry)
	_title_label.text = "Karte: %s" % String(_summary.title)
	_enemy_label.text = BUILDER.enemy_text(_summary)
	_time_label.text = BUILDER.time_text(_summary)
	_start_button.disabled = false
	_refresh_preview_if_shown()


## Erst bauen, wenn das Feld sichtbar ist: Das Hauptmenue waehlt beim Start schon eine Karte vor.
func _refresh_preview_if_shown() -> void:
	if _map_path.is_empty() or not is_visible_in_tree():
		return
	_request_preview(_map_path, PackedStringArray(_summary.get("enemy_markers", [])))
	_apply_preview()


func set_troop_text(text: String) -> void:
	_troop_label.text = "Truppe: %s" % text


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
	_title_label.text = "Karte: keine gewählt"
	_image_rect.texture = null
	_status_label.text = "Wähle links eine Karte."
	_status_label.visible = true
	_size_label.text = "Größe: –"
	_enemy_label.text = "Gegner: –"
	_time_label.text = "Zeitlimit: –"
	_start_button.disabled = true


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
		_size_label.text = "Größe: wird ermittelt …"
		return
	_image_rect.texture = preview.texture
	if preview.texture == null:
		_status_label.text = "Für diese Karte gibt es keine Vorschau."
		_status_label.visible = true
		_size_label.text = "Größe: unbekannt"
		return
	_status_label.text = ""
	_size_label.text = BUILDER.size_text(int(preview.columns), int(preview.rows))
	_status_label.visible = false


func _exit_tree() -> void:
	for job: Dictionary in _pending.values():
		WorkerThreadPool.wait_for_task_completion(int(job.task_id))
	_pending.clear()
