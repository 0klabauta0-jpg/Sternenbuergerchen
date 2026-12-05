extends Node
## Zentraler Dienst fuer Szenenwechsel (Paket Z, 27.11.2026). Autoload "SceneLoadingService".
## Statt change_scene_to_file (laedt alles in einem Bild, Windows meldet "reagiert nicht") laedt der Dienst die Zielszene im
## Hintergrund (ResourceLoader.load_threaded_*), fragt jedes Bild den Fortschritt ab und zeigt nach 0,3 s einen Ladebildschirm.
## Balken: 0-90 % Laden, 90-100 % Instanzieren + Wechsel + zwei Bilder danach.
## Rueckfall auf change_scene_to_file bei jedem Fehler und kopflos (ausser force_threaded), damit Pruefer gleich bleiben.
## Zeitmessung: ladezeit() schreibt "[ladezeit] ..."-Zeilen per print und an user://ladezeit.log.

signal loading_finished(path: String, error: int)

const SHOW_DELAY_MSEC: int = 300
const OVERLAY_LAYER: int = 200
const LOAD_SHARE: float = 0.9
const FRAMES_AFTER_SWITCH: int = 2
## D6 (Usability M1, 05.12.2026): Der Hintergrundlader meldet bei großen Szenen lange 0 (gemessen 7,7 s bis „geladen“). Damit die
## Anzeige nicht steht, rückt eine Zeitschätzung vor (Halbwert ESTIMATE_HALF_SECONDS, höchstens ESTIMATE_CAP); der echte Wert gewinnt,
## sobald er größer ist. Vor dem blockierenden Szenenwechsel wird ein Bild „wird aufgebaut“ gezeichnet.
const ESTIMATE_HALF_SECONDS: float = 4.0
const ESTIMATE_CAP: float = 0.85
const BUILD_TITLE_SUFFIX: String = " – Spielwelt wird aufgebaut …"
const HELP_CATALOG_PATH: String = "res://data/contextual_help_catalog.json"
const LADEZEIT_LOG_PATH: String = "user://ladezeit.log"
const WORLD_PREFETCH_SCENE_PATH: String = "res://scenes/meta/meta_layer_test.tscn"
const BASE_NAV_PATH: String = "res://scripts/meta/base_interior_navigation.gd"
## E5 (05.12.2026): Am Ende des Ladebildschirms blitzt der helle Warppunkt auf (nur Anzeige). Die Szene des Übergangs lädt im
## Hintergrund mit; ist sie zum Ende nicht fertig, entfällt der Blitz (kein Warten, kein Laden auf dem Hauptfaden).
## Der Blitz kommt erst, wenn die Zielszene steht (nach den Bildern der Nachlaufphase); das Laden selbst wird nicht länger.
const FINISH_WARP_SCENE_PATH: String = "res://scenes/ui/transition_warp.tscn"
const FINISH_WARP_START: float = 0.8
const FINISH_WARP_LAYER: int = OVERLAY_LAYER + 1
const TARGET_TITLES: Dictionary = {
	"campaign": "Kampagne wird geladen",
	"kampagne": "Kampagne wird geladen",
	"gefecht": "Gefecht wird vorbereitet",
	"frei": "Freies Spiel wird vorbereitet",
	"main_menu": "Hauptmenü wird geladen",
	"mehrspieler": "Mehrspieler-Lobby wird geladen",
	"editor": "Editor wird geladen",
}
## Tipps je Ziel: tip_context -> Bildschirmkennung im Hilfekatalog (nur "ready"-Eintraege werden genutzt).
const TIP_SCREENS: Dictionary = {
	"campaign": "homebase",
	"kampagne": "homebase",
	"gefecht": "mission",
	"frei": "mission",
	"mehrspieler": "multiplayer",
	"editor": "editor",
}
const FALLBACK_TIPS: Array[String] = [
	"Im Orbit planst du Flüge auf der Sternkarte; ein Doppelklick auf einen Ort setzt den Kurs, gestartet wird mit dem Start-Knopf.",
	"Prüfe vor dem Start, ob Treibstoff, Munition und Besatzung für den Einsatz reichen.",
	"Verwundete Personen fallen im Einsatz aus. Plane Ersatz in der Basis ein.",
	"Mit Esc öffnest du das Menü; dort speicherst du und kehrst zum Hauptmenü zurück.",
	"Die Zeit läuft auch in der Basis. Erledigte Aufträge bringen Geld für Wartung und Tanken.",
]

# Long-lived cleanup owners can hand over nonblocking maintenance when a
# scene ends. The service stays alive across scene changes and completes those
# owners only at actual service shutdown.
var _background_cleanups: Array[Callable] = []
var _background_cleanup_elapsed := 0.0
const BACKGROUND_CLEANUP_INTERVAL := 0.2
var _loading: bool = false
var _was_paused: bool = false
var _pause_applied: bool = false
var _external_wait: bool = false
## ST7/ST8: Szene, aus der das Laden bzw. die externe Wartezeit angefordert wurde (Instanz-ID, 0 = keine).
var _origin_scene_id: int = 0
var _external_wait_scene_id: int = 0
var _path: String = ""
var _options: Dictionary = {}
var _phase: String = ""
var _frames_left: int = 0
var _progress: float = 0.0
var _call_msec: int = 0
var _timing_active: bool = false
var _t0_msec: int = 0
var _tips_cache: Array = []
var _overlay: CanvasLayer = null
var _bar: ProgressBar = null
var _percent_label: Label = null
var _title_label: Label = null
var _tip_label: Label = null
var _finish_warp_layer: CanvasLayer = null
var _finish_warp_requested: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # auch bei angehaltenem Baum (Bankrott) weiterlaufen
	set_process(false)
	_t0_msec = Time.get_ticks_msec()


func is_loading() -> bool:
	return _loading


## Aktueller Fortschritt 0..100 (fuer Pruefer und Anzeige).
func get_progress_percent() -> float:
	return _progress * 100.0


func is_overlay_visible() -> bool:
	return is_instance_valid(_overlay) and _overlay.visible


## Wechselt die Szene. options: "tip_context" (String), "force_threaded" (bool), "title" (String, Standard "Spiel").
## Nachlaufphase ("after", die zwei Bilder nach dem Wechsel): Die vorige Szene steht schon; der alte Vorgang wird sofort
## abgeschlossen und die neue Anfrage angenommen (z. B. Rueckweg ins Hauptmenue, wenn das Fortsetzen scheitert). Nur waehrend des
## Hintergrundladens ("load") bleibt es bei ERR_BUSY (zweiter Klick).
## Zusaetzliche Optionen: "title_text" (ganzer Titel), "show_immediately" (Ladebildschirm ohne Verzoegerung).
func change_scene(path: String, options: Dictionary = {}) -> Error:
	if _loading:
		if _phase == "after":
			ladezeit("Anfrage in der Nachlaufphase angenommen: " + path)
			_finish(OK)
		else:
			return ERR_BUSY
	var tree: SceneTree = get_tree()
	if tree == null:
		return ERR_UNCONFIGURED
	_t0_msec = Time.get_ticks_msec()
	_timing_active = true
	_append_log("=== Ladevorgang " + path)
	ladezeit("Klick/Aufruf change_scene " + path)
	var force_threaded: bool = bool(options.get("force_threaded", false))
	if DisplayServer.get_name() == "headless" and not force_threaded:
		return _fallback_change(path)
	if not ResourceLoader.exists(path):
		return _fallback_change(path)
	var request_error: Error = ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if request_error != OK:
		return _fallback_change(path)
	_loading = true
	_origin_scene_id = _current_scene_id(tree)
	_path = path
	_options = options.duplicate()
	_phase = "load"
	_progress = 0.0
	_call_msec = Time.get_ticks_msec()
	_pause_old_scene(tree)
	_request_world_prefetch(path, tree)
	_end_finish_warp()
	_request_finish_warp()
	set_process(true)
	if bool(options.get("show_immediately", false)):
		_show_overlay()
	return OK


func register_background_cleanup(callback: Callable) -> void:
	if not callback.is_valid() or _background_cleanups.has(callback): return
	_background_cleanups.append(callback)
	_background_cleanup_elapsed = BACKGROUND_CLEANUP_INTERVAL
	set_process(true)


func _exit_tree() -> void:
	# D6: Beenden waehrend des Ladens: einen offenen Vorabbau der Basiskarte abwarten (ein laufender Worker-Auftrag beim Abbau stuerzt ab).
	var base_nav: GDScript = load(BASE_NAV_PATH)
	if bool(base_nav.call("has_pending_prefetch")):
		base_nav.call("discard_prefetch")
	for callback: Callable in _background_cleanups:
		if callback.is_valid(): callback.call(true)
	_background_cleanups.clear()


func _process(delta: float) -> void:
	_background_cleanup_elapsed += delta
	var cleanup_interval := 0.02 if DisplayServer.get_name() == "headless" else BACKGROUND_CLEANUP_INTERVAL
	if _background_cleanup_elapsed >= cleanup_interval:
		_background_cleanup_elapsed = 0.0
		for index in range(_background_cleanups.size() - 1, -1, -1):
			var callback: Callable = _background_cleanups[index]
			if not callback.is_valid() or not bool(callback.call(false)):
				_background_cleanups.remove_at(index)
	if _external_wait and _external_wait_scene_id == 0:
		_external_wait_scene_id = _current_scene_id(get_tree()) # Aufruf aus _ready waehrend des Szenenwechsels: Szene uebernehmen
	elif _external_wait and _current_scene_id(get_tree()) != _external_wait_scene_id:
		end_external_wait() # ST8: die Szene des Aufrufers wurde ersetzt; sein end_external_wait() kommt nie
	if not _loading:
		set_process(_external_wait or not _background_cleanups.is_empty())
		return
	var elapsed: int = Time.get_ticks_msec() - _call_msec
	match _phase:
		"load":
			if _origin_scene_id == 0:
				_origin_scene_id = _current_scene_id(get_tree())
			elif _current_scene_id(get_tree()) != _origin_scene_id:
				_abandon_superseded_load()
				return
			var progress_info: Array = []
			var status: int = ResourceLoader.load_threaded_get_status(_path, progress_info)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var fraction: float = float(progress_info[0]) if progress_info.size() > 0 else 0.0
				_progress = maxf(_progress, clampf(fraction, 0.0, 1.0) * LOAD_SHARE)
				_progress = maxf(_progress, _estimated_progress(elapsed))
			elif status == ResourceLoader.THREAD_LOAD_LOADED:
				ladezeit("Szene geladen " + _path)
				_progress = maxf(_progress, LOAD_SHARE)
				if is_overlay_visible():
					# Erst ein Bild „wird aufgebaut“ zeigen; der Wechsel selbst hält das Fenster einige Sekunden an.
					_phase = "build"
					if is_instance_valid(_title_label) and not _title_label.text.ends_with(BUILD_TITLE_SUFFIX):
						_title_label.text += BUILD_TITLE_SUFFIX
				else:
					_switch_to_loaded_scene()
			else:
				ladezeit("Hintergrundladen fehlgeschlagen (Status %d), Rueckfall" % status)
				_abort_with_fallback()
				return
			if _loading and elapsed >= SHOW_DELAY_MSEC:
				_show_overlay()
		"build":
			_switch_to_loaded_scene()
		"after":
			_frames_left -= 1
			_update_overlay()
			if _frames_left <= 0:
				var warp_after: bool = is_overlay_visible() and not _external_wait
				_finish(OK)
				if warp_after:
					_play_finish_warp()
				return
	if _loading:
		_update_overlay()


## Zeitschätzung 0..LOAD_SHARE*ESTIMATE_CAP: halber Weg nach ESTIMATE_HALF_SECONDS.
func _estimated_progress(elapsed_msec: int) -> float:
	var seconds: float = maxf(float(elapsed_msec) / 1000.0, 0.0)
	return LOAD_SHARE * ESTIMATE_CAP * (1.0 - pow(0.5, seconds / ESTIMATE_HALF_SECONDS))


## D6: Die Meta-Szene baut beim Basisstart die feine Basiskarte (rund 4 s). Ihr Bau laeuft jetzt parallel zum Hintergrundladen der
## Szene im WorkerThreadPool; die Basis uebernimmt das Ergebnis (BaseInteriorNavigation.load_map). Welche Starts eine Basis bauen,
## entscheidet die Karte selbst nach der Startanfrage.
func _request_world_prefetch(path: String, tree: SceneTree) -> void:
	if path != WORLD_PREFETCH_SCENE_PATH:
		return
	if bool(load(BASE_NAV_PATH).call("request_prefetch_for_start", tree)):
		ladezeit("Basiskarte: Vorabbau im Hintergrund angestossen")


func _current_scene_id(tree: SceneTree) -> int:
	if tree == null or not is_instance_valid(tree.current_scene): return 0
	return tree.current_scene.get_instance_id()


## ST7: Jemand hat waehrend des Hintergrundladens direkt die Szene gewechselt (z. B. Rueckfall nach ERR_BUSY in Lobby, Meta oder
## Kartenbau). Dann gilt dessen Ziel: nicht mehr auf das alte Ziel umschalten, den Halt der alten Szene loesen, Ladebild schliessen.
func _abandon_superseded_load() -> void:
	ladezeit("Laden von %s verworfen: Szene wurde direkt gewechselt" % _path)
	if _path == WORLD_PREFETCH_SCENE_PATH:
		load(BASE_NAV_PATH).call("discard_prefetch")
	_restore_pause(get_tree())
	_loading = false
	_phase = ""
	_path = ""
	set_process(_external_wait or not _background_cleanups.is_empty())
	_hide_overlay()


func _switch_to_loaded_scene() -> void:
	var packed: PackedScene = ResourceLoader.load_threaded_get(_path) as PackedScene
	if packed == null:
		_abort_with_fallback()
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		_abort_with_fallback()
		return
	_restore_pause(tree)
	var switch_error: Error = tree.change_scene_to_packed(packed)
	if switch_error != OK:
		ladezeit("change_scene_to_packed Fehler %d, Rueckfall" % switch_error)
		_abort_with_fallback()
		return
	ladezeit("Szene instanziert, Wechsel angefordert " + _path)
	_phase = "after"
	_frames_left = FRAMES_AFTER_SWITCH
	_progress = LOAD_SHARE + (1.0 - LOAD_SHARE) * 0.5


## Entscheidung 6: Waehrend des Hintergrundladens steht die alte Szene (Baum angehalten; der Dienst und sein Bildschirm laufen weiter).
## Der Halt laeuft ueber den Pausenbesitzer WorldPause (MANUELLE_PAUSE_2026_12_01), damit er Pleite und manuelle Pause nicht ueberschreibt;
## ohne den Autoload (Skripttests) wie bisher direkt am Baum.
func _pause_old_scene(tree: SceneTree) -> void:
	_was_paused = tree.paused
	_pause_applied = true
	var world_pause: Node = tree.root.get_node_or_null("WorldPause")
	if world_pause != null:
		world_pause.call("set_system_hold", "scene_loading", true)
	else:
		tree.paused = true


func _restore_pause(tree: SceneTree) -> void:
	if not _pause_applied:
		return
	_pause_applied = false
	if tree == null:
		return
	var world_pause: Node = tree.root.get_node_or_null("WorldPause")
	if world_pause != null:
		world_pause.call("set_system_hold", "scene_loading", false)
	else:
		tree.paused = _was_paused


func _abort_with_fallback() -> void:
	var path: String = _path
	_restore_pause(get_tree())
	_loading = false
	set_process(_external_wait or not _background_cleanups.is_empty())
	_hide_overlay()
	_fallback_change(path)


func _finish(error: int) -> void:
	_progress = 1.0
	_update_overlay()
	var path: String = _path
	_loading = false
	_phase = ""
	set_process(_external_wait or not _background_cleanups.is_empty())
	_hide_overlay()
	ladezeit("Ladevorgang abgeschlossen " + path)
	loading_finished.emit(path, error)


## Alter Weg: change_scene_to_file in einem Stueck.
func _fallback_change(path: String) -> Error:
	var tree: SceneTree = get_tree()
	var error: Error = ERR_UNCONFIGURED
	if tree != null:
		error = tree.change_scene_to_file(path)
	_progress = 1.0 if error == OK else 0.0
	ladezeit("Direkter Wechsel (change_scene_to_file) %s Ergebnis %d" % [path, error])
	loading_finished.emit(path, error)
	return error


# ---------------------------------------------------------------- Warpblitz am Ende (E5)

## Ob gerade der Warpblitz am Ende eines Ladebildschirms läuft (für Prüfer).
func is_finish_warp_active() -> bool:
	return is_instance_valid(_finish_warp_layer) and _finish_warp_layer.get_child_count() > 0


func get_finish_warp() -> Control:
	if not is_finish_warp_active():
		return null
	return _finish_warp_layer.get_child(0) as Control


func _request_finish_warp() -> void:
	if _finish_warp_requested or ResourceLoader.has_cached(FINISH_WARP_SCENE_PATH) or not ResourceLoader.exists(FINISH_WARP_SCENE_PATH):
		return
	_finish_warp_requested = ResourceLoader.load_threaded_request(FINISH_WARP_SCENE_PATH, "PackedScene") == OK


## Nur wenn die Übergangsszene schon im Hintergrund fertig geladen ist; sonst kein Blitz.
func _finish_warp_scene() -> PackedScene:
	if ResourceLoader.has_cached(FINISH_WARP_SCENE_PATH):
		return ResourceLoader.load(FINISH_WARP_SCENE_PATH) as PackedScene
	if not _finish_warp_requested:
		return null
	if ResourceLoader.load_threaded_get_status(FINISH_WARP_SCENE_PATH) != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	_finish_warp_requested = false
	return ResourceLoader.load_threaded_get(FINISH_WARP_SCENE_PATH) as PackedScene


func _play_finish_warp() -> void:
	if UiMotion.is_reduced():
		return
	var packed: PackedScene = _finish_warp_scene()
	if packed == null:
		ladezeit("Warpblitz entfaellt (Uebergang noch nicht geladen)")
		return
	if not is_instance_valid(_finish_warp_layer):
		_finish_warp_layer = CanvasLayer.new()
		_finish_warp_layer.name = "SceneLoadingFinishWarp"
		_finish_warp_layer.layer = FINISH_WARP_LAYER
		_finish_warp_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_finish_warp_layer)
	_end_finish_warp()
	var warp: Control = packed.instantiate() as Control
	if warp == null:
		return
	warp.set("fade_out_at_end", true)
	warp.set("free_on_finish", true)
	_finish_warp_layer.add_child(warp)
	warp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warp.call("play_from", FINISH_WARP_START)
	ladezeit("Warpblitz am Ende des Ladens")


func _end_finish_warp() -> void:
	if not is_instance_valid(_finish_warp_layer):
		return
	for child: Node in _finish_warp_layer.get_children():
		_finish_warp_layer.remove_child(child)
		child.queue_free()


# ---------------------------------------------------------------- Ladebildschirm

func _show_overlay() -> void:
	if not is_instance_valid(_overlay):
		_build_overlay()
	if not _overlay.visible:
		_title_label.text = _title_for(_options)
		_tip_label.text = _pick_tip(String(_options.get("tip_context", "")))
		_overlay.visible = true
		ladezeit("Ladebildschirm sichtbar")


## Titel je Ziel: "title_text" gewinnt, dann die Tabelle nach tip_context, dann "<title> wird geladen".
func _title_for(options: Dictionary) -> String:
	var explicit: String = String(options.get("title_text", "")).strip_edges()
	if not explicit.is_empty():
		return explicit
	var by_context: String = String(TARGET_TITLES.get(String(options.get("tip_context", "")).to_lower(), ""))
	if not by_context.is_empty():
		return by_context
	return "%s wird geladen" % String(options.get("title", "Spiel"))


## Fuer Wartezeiten ausserhalb eines Szenenwechsels (z. B. Einsatzstand im Hintergrund laden): Ladebildschirm mit Titel und
## Tipp, bis end_external_wait() gerufen wird. Der Balken zeigt dann nur "laeuft".
func begin_external_wait(title_text: String, tip_context: String = "") -> void:
	_external_wait = true
	_external_wait_scene_id = _current_scene_id(get_tree())
	set_process(true)
	if DisplayServer.get_name() == "headless":
		return
	_options = {"title_text": title_text, "tip_context": tip_context}
	_progress = 0.5
	_show_overlay()
	_update_overlay()


func end_external_wait() -> void:
	if not _external_wait:
		return
	_external_wait = false
	if not _loading:
		_hide_overlay()


func is_external_wait() -> bool:
	return _external_wait


func _hide_overlay() -> void:
	if _external_wait:
		return # eine Wartezeit ausserhalb des Szenenwechsels (Einsatzstand laden) haelt den Bildschirm offen
	if is_instance_valid(_overlay):
		_overlay.visible = false


func _update_overlay() -> void:
	if not is_instance_valid(_overlay) or not _overlay.visible:
		return
	var percent: float = clampf(_progress * 100.0, 0.0, 100.0)
	_bar.value = percent
	_percent_label.text = "%d %%" % int(round(percent))


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "SceneLoadingOverlay"
	_overlay.layer = OVERLAY_LAYER
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	var background := ColorRect.new()
	background.name = "Background"
	background.color = UiTokens.INK # D6: Spielpalette statt Schwarzblau
	background.mouse_filter = Control.MOUSE_FILTER_STOP # kein zweiter Klick waehrend des Ladens
	_overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.name = "Center"
	background.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = "Spiel wird geladen"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_font_override("font", UiTokens.font_heading())
	_title_label.add_theme_color_override("font_color", UiTokens.TEXT)
	box.add_child(_title_label)
	_bar = ProgressBar.new()
	_bar.name = "ProgressBar"
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(620, 26)
	var bar_back := StyleBoxFlat.new()
	bar_back.bg_color = UiTokens.SURFACE_1
	bar_back.border_color = UiTokens.LINE
	bar_back.set_border_width_all(1)
	bar_back.set_corner_radius_all(UiTokens.RADIUS)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = UiTokens.TEAL
	bar_fill.set_corner_radius_all(UiTokens.RADIUS)
	_bar.add_theme_stylebox_override("background", bar_back)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	box.add_child(_bar)
	_percent_label = Label.new()
	_percent_label.name = "PercentLabel"
	_percent_label.text = "0 %"
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_percent_label.add_theme_font_size_override("font_size", 22)
	_percent_label.add_theme_font_override("font", UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	_percent_label.add_theme_color_override("font_color", UiTokens.TEXT)
	box.add_child(_percent_label)
	_tip_label = Label.new()
	_tip_label.name = "TipLabel"
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.custom_minimum_size = Vector2(620, 60)
	_tip_label.add_theme_font_override("font", UiTokens.font_body())
	_tip_label.add_theme_font_size_override("font_size", 18)
	_tip_label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	box.add_child(_tip_label)
	_overlay.visible = false


## Tipp aus dem Hilfekatalog (data/contextual_help_catalog.json), passend zu context (screen_id oder help_id-Anfang), sonst zufaellig.
func _pick_tip(context: String) -> String:
	if _tips_cache.is_empty():
		_load_tips()
	var matching: Array = []
	var wanted: String = context.strip_edges().to_lower()
	wanted = String(TIP_SCREENS.get(wanted, wanted))
	if not wanted.is_empty():
		for entry: Dictionary in _tips_cache:
			if String(entry.get("screen", "")) == wanted or String(entry.get("id", "")).begins_with(wanted):
				matching.append(entry)
	var pool: Array = matching if not matching.is_empty() else _tips_cache
	if pool.is_empty():
		return "Tipp: " + FALLBACK_TIPS[randi() % FALLBACK_TIPS.size()]
	var chosen: Dictionary = pool[randi() % pool.size()]
	return "Tipp: " + String(chosen.get("text", ""))


func _load_tips() -> void:
	_tips_cache = []
	if FileAccess.file_exists(HELP_CATALOG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HELP_CATALOG_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var entries: Variant = (parsed as Dictionary).get("entries", [])
			if typeof(entries) == TYPE_ARRAY:
				for raw: Variant in entries:
					if typeof(raw) != TYPE_DICTIONARY:
						continue
					var entry: Dictionary = raw
					if String(entry.get("status", "")) != "ready":
						continue
					var lines: Variant = entry.get("compact_lines", [])
					if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
						continue
					var text: String = " ".join(PackedStringArray((lines as Array).map(func(l: Variant) -> String: return String(l))))
					if text.strip_edges().is_empty():
						continue
					_tips_cache.append({
						"id": String(entry.get("help_id", "")).to_lower(),
						"screen": String(entry.get("screen_id", "")).to_lower(),
						"text": text,
					})
	if _tips_cache.is_empty():
		for tip: String in FALLBACK_TIPS:
			_tips_cache.append({"id": "", "screen": "", "text": tip.trim_prefix("Tipp: ")})


# ---------------------------------------------------------------- Zeitmessung

## Schreibt "[ladezeit] +<ms> ms  <label>" (ms seit change_scene, sonst seit Dienststart) per print und an user://ladezeit.log.
## Kopflos ohne laufenden Ladevorgang bleibt es still, damit Pruefer nicht mit Zeilen zugemuellt werden.
func ladezeit(label: String) -> void:
	if DisplayServer.get_name() == "headless" and not _timing_active:
		return
	var line: String = "[ladezeit] +%d ms  %s" % [Time.get_ticks_msec() - _t0_msec, label]
	print(line)
	_append_log(line)


## Wie ladezeit(), aber erst nach dem naechsten gezeichneten Bild (ohne await aufrufen).
func ladezeit_after_next_draw(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	ladezeit(label)


func _append_log(line: String) -> void:
	if DisplayServer.get_name() == "headless" and not _timing_active:
		return
	var mode: FileAccess.ModeFlags = FileAccess.READ_WRITE if FileAccess.file_exists(LADEZEIT_LOG_PATH) else FileAccess.WRITE
	var file: FileAccess = FileAccess.open(LADEZEIT_LOG_PATH, mode)
	if file == null:
		return
	file.seek_end()
	file.store_line(line)
	file.close()
