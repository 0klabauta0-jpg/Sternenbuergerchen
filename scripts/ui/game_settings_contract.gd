class_name GameSettingsContract
extends RefCounted

const FOW_CONTRACT_SCRIPT: GDScript = preload("res://scripts/core/fog_of_war_mode_contract.gd")

const CONFIG_PATH: String = "user://sternenbuergerchen_settings.cfg"
const DISPLAY_SECTION: String = "display"
const AUDIO_SECTION: String = "audio"
const INPUT_SECTION: String = "input"
const GAMEPLAY_SECTION: String = "gameplay"
const KEY_RESOLUTION_PRESET: String = "resolution_preset"
const KEY_WINDOW_MODE: String = "window_mode"
const KEY_VSYNC_ENABLED: String = "vsync_enabled"
## Paket L1 (Gelaende Stufe 4): "Gelaende: Landschaft / Hexfelder". Vorgabe AUS (Hexfelder). Nur Darstellung.
const KEY_TERRAIN_LANDSCAPE: String = "terrain_landscape"
## Landschaft ist seit 01.12.2026 Standard. Aeltere Einstellungsdateien haben "terrain_landscape=false" nur deshalb
## gespeichert, weil beim Speichern alle Werte geschrieben werden. Ohne diese Revision gilt deren Wert nicht,
## einmalig gilt der neue Standard; ab dem naechsten Speichern zaehlt wieder die Wahl im Menue.
const KEY_TERRAIN_LANDSCAPE_REVISION: String = "terrain_landscape_revision"
const TERRAIN_LANDSCAPE_REVISION: int = 2
const DEFAULT_TERRAIN_LANDSCAPE: bool = true
## Paket L3: "Gitter immer zeigen" (nur mit Landschaft). Vorgabe AUS: das Gitter erscheint nur beim Befehlen.
const KEY_TERRAIN_GRID_ALWAYS: String = "terrain_grid_always"
const KEY_MASTER_VOLUME: String = "master_volume"
const KEY_MUSIC_VOLUME: String = "music_volume"
const KEY_SFX_VOLUME: String = "sfx_volume"
const KEY_UI_VOLUME: String = "ui_volume"
const KEY_COMBAT_VOLUME: String = "combat_volume"
const KEY_MOVEMENT_VOLUME: String = "movement_volume"
const KEY_AMBIENT_VOLUME: String = "ambient_volume"
const KEY_FOG_OF_WAR_MODE: String = "fog_of_war_mode"
const KEY_CONTEXTUAL_HELP_MODE: String = "contextual_help_mode"
const KEY_CAMPAIGN_RESPAWN_LIMIT: String = "campaign_respawn_limit"
## Editor E2 (28.11.2026): "Blut anzeigen" (Standard an). Aus: Blutflecke und Schleifspuren werden nicht gezeichnet, Patronenhülsen bleiben.
const KEY_SHOW_BLOOD: String = "show_blood"
## Oberfläche O3 (29.11.2026): "Bewegungen reduzieren" (Standard aus). An: UiMotion setzt jede Bewegung sofort auf den Endzustand.
## Einstellung, nicht Spielstand (Abschnitt "display" der Einstellungsdatei).
const KEY_REDUCE_MOTION: String = "reduce_motion"
## Kartenansicht 06.12.2026, Punkt 6: Bildrate und Spieldaten einblenden (Vorgabe aus, Taste F3 schaltet für die Sitzung um).
const KEY_SHOW_PERFORMANCE_OVERLAY: String = "show_performance_overlay"
## Kartenansicht 06.12.2026 (Nutzerwunsch): Zoomgrenze im Einsatz, wie weit die Kamera höchstens herausfährt (Kameragröße).
## Einstellung, nicht Spielstand (Abschnitt "gameplay"). Standard 120 (bisheriger fester Wert). Höhere Stufen zeigen mehr Karte
## und kosten mehr Kartenstücke im Bild. Kleine Karten begrenzen weiter auf "ganze Karte im Bild".
const KEY_MISSION_ZOOM_LIMIT: String = "mission_zoom_limit"
const DEFAULT_MISSION_ZOOM_LIMIT: int = 120
const MISSION_ZOOM_LIMIT_CHOICES: Array[int] = [80, 100, 120, 160, 200, 260]
## RF-M2b (30.11.2026): zeitgesteuerter Autosave im Kampagneneinsatz. Einstellung, kein Spielstand (Abschnitt "gameplay").
## Standard: an, alle 5 Minuten (heutiges Verhalten). Erlaubte Abstaende in Minuten; ungueltige Werte werden auf den naechsten erlaubten gesetzt.
const KEY_AUTOSAVE_ENABLED: String = "autosave_enabled"
const KEY_AUTOSAVE_INTERVAL_MINUTES: String = "autosave_interval_minutes"
const DEFAULT_AUTOSAVE_ENABLED: bool = true
const DEFAULT_AUTOSAVE_INTERVAL_MINUTES: int = 5
const AUTOSAVE_INTERVAL_CHOICES: Array[int] = [2, 5, 10, 15, 30]
const DEFAULT_CAMPAIGN_RESPAWN_LIMIT: int = 3
const MIN_CAMPAIGN_RESPAWN_LIMIT: int = 0
## Upper bound of the setting. scripts/core/campaign_casualty_rules.gd keeps its own copy (no ui <-> core coupling);
## campaign_respawn_rules_verifier checks that both are equal.
const MAX_CAMPAIGN_RESPAWN_LIMIT: int = 9
const WINDOW_MODE_WINDOWED: String = "windowed"
const WINDOW_MODE_BORDERLESS: String = "borderless"
const WINDOW_MODE_FULLSCREEN: String = "fullscreen"
const CONTEXTUAL_HELP_MODE_OFF: String = "off"
const CONTEXTUAL_HELP_MODE_COMPACT: String = "compact"
const CONTEXTUAL_HELP_MODE_EXPANDED: String = "expanded"
const VALID_WINDOW_MODES: PackedStringArray = [WINDOW_MODE_WINDOWED, WINDOW_MODE_BORDERLESS, WINDOW_MODE_FULLSCREEN]
const RESOLUTION_PRESETS: PackedStringArray = ["1280x720", "1600x900", "1920x1080", "2560x1440"]
const VALID_CONTEXTUAL_HELP_MODES: PackedStringArray = [CONTEXTUAL_HELP_MODE_OFF, CONTEXTUAL_HELP_MODE_COMPACT, CONTEXTUAL_HELP_MODE_EXPANDED]


static func get_default_settings() -> Dictionary:
	return {
		KEY_RESOLUTION_PRESET: "1920x1080",
		KEY_WINDOW_MODE: WINDOW_MODE_WINDOWED,
		KEY_VSYNC_ENABLED: true,
		KEY_TERRAIN_LANDSCAPE: DEFAULT_TERRAIN_LANDSCAPE,
		KEY_TERRAIN_GRID_ALWAYS: false,
		KEY_MASTER_VOLUME: 80.0,
		KEY_MUSIC_VOLUME: 80.0,
		KEY_SFX_VOLUME: 80.0,
		KEY_UI_VOLUME: 100.0,
		KEY_COMBAT_VOLUME: 100.0,
		KEY_MOVEMENT_VOLUME: 100.0,
		KEY_AMBIENT_VOLUME: 100.0,
		KEY_FOG_OF_WAR_MODE: FOW_CONTRACT_SCRIPT.DEFAULT_MODE,
		KEY_CONTEXTUAL_HELP_MODE: CONTEXTUAL_HELP_MODE_COMPACT,
		KEY_CAMPAIGN_RESPAWN_LIMIT: DEFAULT_CAMPAIGN_RESPAWN_LIMIT,
		KEY_SHOW_BLOOD: true,
		KEY_REDUCE_MOTION: false,
		KEY_SHOW_PERFORMANCE_OVERLAY: false,
		KEY_MISSION_ZOOM_LIMIT: DEFAULT_MISSION_ZOOM_LIMIT,
		KEY_AUTOSAVE_ENABLED: DEFAULT_AUTOSAVE_ENABLED,
		KEY_AUTOSAVE_INTERVAL_MINUTES: DEFAULT_AUTOSAVE_INTERVAL_MINUTES,
	}


static func normalize_settings(raw_settings: Dictionary = {}) -> Dictionary:
	var result: Dictionary = get_default_settings()
	for key_variant in result.keys():
		var key: String = String(key_variant)
		if raw_settings.has(key):
			result[key] = raw_settings[key]
	result[KEY_RESOLUTION_PRESET] = normalize_resolution_preset(String(result.get(KEY_RESOLUTION_PRESET, "1920x1080")))
	result[KEY_WINDOW_MODE] = normalize_window_mode(String(result.get(KEY_WINDOW_MODE, WINDOW_MODE_WINDOWED)))
	result[KEY_VSYNC_ENABLED] = bool(result.get(KEY_VSYNC_ENABLED, true))
	result[KEY_TERRAIN_LANDSCAPE] = bool(result.get(KEY_TERRAIN_LANDSCAPE, DEFAULT_TERRAIN_LANDSCAPE))
	result[KEY_TERRAIN_GRID_ALWAYS] = bool(result.get(KEY_TERRAIN_GRID_ALWAYS, false))
	result[KEY_MASTER_VOLUME] = clampf(float(result.get(KEY_MASTER_VOLUME, 80.0)), 0.0, 100.0)
	result[KEY_MUSIC_VOLUME] = clampf(float(result.get(KEY_MUSIC_VOLUME, 80.0)), 0.0, 100.0)
	result[KEY_SFX_VOLUME] = clampf(float(result.get(KEY_SFX_VOLUME, 80.0)), 0.0, 100.0)
	result[KEY_UI_VOLUME] = clampf(float(result.get(KEY_UI_VOLUME, 100.0)), 0.0, 100.0)
	result[KEY_COMBAT_VOLUME] = clampf(float(result.get(KEY_COMBAT_VOLUME, 100.0)), 0.0, 100.0)
	result[KEY_MOVEMENT_VOLUME] = clampf(float(result.get(KEY_MOVEMENT_VOLUME, 100.0)), 0.0, 100.0)
	result[KEY_AMBIENT_VOLUME] = clampf(float(result.get(KEY_AMBIENT_VOLUME, 100.0)), 0.0, 100.0)
	result[KEY_FOG_OF_WAR_MODE] = FOW_CONTRACT_SCRIPT.call("normalize_mode", String(result.get(KEY_FOG_OF_WAR_MODE, FOW_CONTRACT_SCRIPT.DEFAULT_MODE)))
	result[KEY_CONTEXTUAL_HELP_MODE] = normalize_contextual_help_mode(String(result.get(KEY_CONTEXTUAL_HELP_MODE, CONTEXTUAL_HELP_MODE_COMPACT)))
	result[KEY_CAMPAIGN_RESPAWN_LIMIT] = normalize_campaign_respawn_limit(result.get(KEY_CAMPAIGN_RESPAWN_LIMIT, DEFAULT_CAMPAIGN_RESPAWN_LIMIT))
	result[KEY_SHOW_BLOOD] = normalize_show_blood(result.get(KEY_SHOW_BLOOD, true))
	result[KEY_REDUCE_MOTION] = normalize_reduce_motion(result.get(KEY_REDUCE_MOTION, false))
	result[KEY_SHOW_PERFORMANCE_OVERLAY] = normalize_reduce_motion(result.get(KEY_SHOW_PERFORMANCE_OVERLAY, false))
	result[KEY_MISSION_ZOOM_LIMIT] = normalize_mission_zoom_limit(result.get(KEY_MISSION_ZOOM_LIMIT, DEFAULT_MISSION_ZOOM_LIMIT))
	result[KEY_AUTOSAVE_ENABLED] = normalize_autosave_enabled(result.get(KEY_AUTOSAVE_ENABLED, DEFAULT_AUTOSAVE_ENABLED))
	result[KEY_AUTOSAVE_INTERVAL_MINUTES] = normalize_autosave_interval_minutes(result.get(KEY_AUTOSAVE_INTERVAL_MINUTES, DEFAULT_AUTOSAVE_INTERVAL_MINUTES))
	result["fog_of_war_enabled"] = String(result.get(KEY_FOG_OF_WAR_MODE, FOW_CONTRACT_SCRIPT.DEFAULT_MODE)) != FOW_CONTRACT_SCRIPT.MODE_OFF
	return result


## true/false; alles andere (Text, Zahl, null) gibt den Standard "an".
static func normalize_show_blood(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return true


## true/false; alles andere (Text, Zahl, null) gibt den Standard "an".
static func normalize_autosave_enabled(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return DEFAULT_AUTOSAVE_ENABLED


## Minuten aus AUTOSAVE_INTERVAL_CHOICES. Endliche Zahlen werden auf den naechsten erlaubten Abstand gesetzt (Gleichstand: der kleinere);
## alles andere (Text, null, bool, Liste, INF, NAN) gibt den Standard 5.
static func normalize_autosave_interval_minutes(value: Variant) -> int:
	var number: float = 0.0
	if typeof(value) == TYPE_INT:
		number = float(int(value))
	elif typeof(value) == TYPE_FLOAT and is_finite(float(value)):
		number = float(value)
	else:
		return DEFAULT_AUTOSAVE_INTERVAL_MINUTES
	var best: int = AUTOSAVE_INTERVAL_CHOICES[0]
	for choice: int in AUTOSAVE_INTERVAL_CHOICES:
		if absf(float(choice) - number) < absf(float(best) - number):
			best = choice
	return best


## Reiner Leser fuer Spielcode: der Schalter in einem bereits geladenen Einstellungsstand.
static func get_autosave_enabled(settings: Dictionary) -> bool:
	return normalize_autosave_enabled(settings.get(KEY_AUTOSAVE_ENABLED, DEFAULT_AUTOSAVE_ENABLED))


## Reiner Leser fuer Spielcode: der Abstand in Minuten in einem bereits geladenen Einstellungsstand.
static func get_autosave_interval_minutes(settings: Dictionary) -> int:
	return normalize_autosave_interval_minutes(settings.get(KEY_AUTOSAVE_INTERVAL_MINUTES, DEFAULT_AUTOSAVE_INTERVAL_MINUTES))


## true/false; alles andere (Text, Zahl, null) gibt den Standard "aus".
static func normalize_reduce_motion(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return false


## Liest "Bewegungen reduzieren" aus der gespeicherten Einstellungsdatei (aus bei fehlender Datei, fehlendem Schlüssel oder kaputtem Wert).
static func load_reduce_motion(config_path: String = CONFIG_PATH) -> bool:
	return normalize_reduce_motion(load_settings(config_path).get(KEY_REDUCE_MOTION, false))


## Punkt 6: Bildrate/Spieldaten-Anzeige aus der Einstellungsdatei (aus bei fehlender Datei, fehlendem Schlüssel oder kaputtem Wert).
## Nächste erlaubte Stufe; Unsinn (Text, null, NaN) gibt den Standard 120.
static func normalize_mission_zoom_limit(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)):
		return DEFAULT_MISSION_ZOOM_LIMIT
	var best: int = DEFAULT_MISSION_ZOOM_LIMIT
	for choice in MISSION_ZOOM_LIMIT_CHOICES:
		if absf(float(choice) - float(value)) < absf(float(best) - float(value)):
			best = choice
	return best


## Anzeigetext einer Stufe für Haupt- und Spielmenü.
static func mission_zoom_limit_label(limit: int) -> String:
	match limit:
		80: return "80 – nah"
		DEFAULT_MISSION_ZOOM_LIMIT: return "%d – Standard" % limit
		260: return "260 – weit (mehr Last)"
	return str(limit)


static func load_mission_zoom_limit(config_path: String = CONFIG_PATH) -> int:
	return normalize_mission_zoom_limit(load_settings(config_path).get(KEY_MISSION_ZOOM_LIMIT, DEFAULT_MISSION_ZOOM_LIMIT))


static func load_show_performance_overlay(config_path: String = CONFIG_PATH) -> bool:
	return normalize_reduce_motion(load_settings(config_path).get(KEY_SHOW_PERFORMANCE_OVERLAY, false))


## Liest den Schalter aus der gespeicherten Einstellungsdatei (an bei fehlender Datei, fehlendem Schlüssel oder kaputtem Wert).
static func load_show_blood(config_path: String = CONFIG_PATH) -> bool:
	return normalize_show_blood(load_settings(config_path).get(KEY_SHOW_BLOOD, true))


## Whole number 0..9. Floats are rounded; anything that is not a finite number (text, null, bool, array, INF, NAN) gives the default.
static func normalize_campaign_respawn_limit(value: Variant) -> int:
	if typeof(value) == TYPE_INT:
		return clampi(int(value), MIN_CAMPAIGN_RESPAWN_LIMIT, MAX_CAMPAIGN_RESPAWN_LIMIT)
	if typeof(value) == TYPE_FLOAT and is_finite(float(value)):
		return roundi(clampf(float(value), float(MIN_CAMPAIGN_RESPAWN_LIMIT), float(MAX_CAMPAIGN_RESPAWN_LIMIT)))
	return DEFAULT_CAMPAIGN_RESPAWN_LIMIT


## Pure reader for game code: the limit inside an already loaded settings dictionary.
static func get_campaign_respawn_limit(settings: Dictionary) -> int:
	return normalize_campaign_respawn_limit(settings.get(KEY_CAMPAIGN_RESPAWN_LIMIT, DEFAULT_CAMPAIGN_RESPAWN_LIMIT))


## Loads the saved settings file and returns the limit (3 for a missing file, missing key or broken value).
static func load_campaign_respawn_limit() -> int:
	return get_campaign_respawn_limit(load_settings())


static func normalize_window_mode(window_mode: String) -> String:
	var normalized_mode: String = window_mode.strip_edges().to_lower()
	if VALID_WINDOW_MODES.has(normalized_mode):
		return normalized_mode
	return WINDOW_MODE_WINDOWED


static func normalize_resolution_preset(resolution_preset: String) -> String:
	var normalized_resolution: String = resolution_preset.strip_edges().to_lower()
	if RESOLUTION_PRESETS.has(normalized_resolution):
		return normalized_resolution
	return "1920x1080"


static func normalize_contextual_help_mode(mode: String) -> String:
	var normalized_mode: String = mode.strip_edges().to_lower()
	if VALID_CONTEXTUAL_HELP_MODES.has(normalized_mode):
		return normalized_mode
	return CONTEXTUAL_HELP_MODE_COMPACT


static func load_settings(config_path: String = CONFIG_PATH) -> Dictionary:
	var settings: Dictionary = get_default_settings()
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return normalize_settings(settings)
	for key_variant in settings.keys():
		var key: String = String(key_variant)
		settings[key] = config.get_value(_section_for_key(key), key, settings[key])
	if int(config.get_value(DISPLAY_SECTION, KEY_TERRAIN_LANDSCAPE_REVISION, 0)) < TERRAIN_LANDSCAPE_REVISION:
		settings[KEY_TERRAIN_LANDSCAPE] = DEFAULT_TERRAIN_LANDSCAPE
	return normalize_settings(settings)


static func save_settings(settings: Dictionary, config_path: String = CONFIG_PATH) -> Error:
	var normalized_settings: Dictionary = normalize_settings(settings)
	var config := ConfigFile.new()
	var load_error: Error = config.load(config_path)
	if load_error == ERR_PARSE_ERROR or load_error == ERR_FILE_CORRUPT:
		# ST6: Kaputte Datei nicht dauerhaft blockieren lassen: daneben als .defekt sichern und frisch schreiben.
		DirAccess.copy_absolute(ProjectSettings.globalize_path(config_path), ProjectSettings.globalize_path(config_path + ".defekt"))
		config = ConfigFile.new()
	elif load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		return load_error
	for key_variant in normalized_settings.keys():
		var key: String = String(key_variant)
		if key == "fog_of_war_enabled":
			continue
		config.set_value(_section_for_key(key), key, normalized_settings[key])
	config.set_value(DISPLAY_SECTION, KEY_TERRAIN_LANDSCAPE_REVISION, TERRAIN_LANDSCAPE_REVISION)
	return config.save(config_path)


static func build_snapshot(settings: Dictionary = {}) -> Dictionary:
	var normalized_settings: Dictionary = normalize_settings(settings)
	return {
		KEY_RESOLUTION_PRESET: String(normalized_settings.get(KEY_RESOLUTION_PRESET, "1920x1080")),
		KEY_WINDOW_MODE: String(normalized_settings.get(KEY_WINDOW_MODE, WINDOW_MODE_WINDOWED)),
		KEY_VSYNC_ENABLED: bool(normalized_settings.get(KEY_VSYNC_ENABLED, true)),
		KEY_MASTER_VOLUME: float(normalized_settings.get(KEY_MASTER_VOLUME, 80.0)),
		KEY_MUSIC_VOLUME: float(normalized_settings.get(KEY_MUSIC_VOLUME, 80.0)),
		KEY_SFX_VOLUME: float(normalized_settings.get(KEY_SFX_VOLUME, 80.0)),
		KEY_UI_VOLUME: float(normalized_settings.get(KEY_UI_VOLUME, 100.0)),
		KEY_COMBAT_VOLUME: float(normalized_settings.get(KEY_COMBAT_VOLUME, 100.0)),
		KEY_MOVEMENT_VOLUME: float(normalized_settings.get(KEY_MOVEMENT_VOLUME, 100.0)),
		KEY_AMBIENT_VOLUME: float(normalized_settings.get(KEY_AMBIENT_VOLUME, 100.0)),
		KEY_FOG_OF_WAR_MODE: String(normalized_settings.get(KEY_FOG_OF_WAR_MODE, FOW_CONTRACT_SCRIPT.DEFAULT_MODE)),
		KEY_CONTEXTUAL_HELP_MODE: String(normalized_settings.get(KEY_CONTEXTUAL_HELP_MODE, CONTEXTUAL_HELP_MODE_COMPACT)),
		KEY_CAMPAIGN_RESPAWN_LIMIT: int(normalized_settings.get(KEY_CAMPAIGN_RESPAWN_LIMIT, DEFAULT_CAMPAIGN_RESPAWN_LIMIT)),
		KEY_SHOW_BLOOD: bool(normalized_settings.get(KEY_SHOW_BLOOD, true)),
		KEY_REDUCE_MOTION: bool(normalized_settings.get(KEY_REDUCE_MOTION, false)),
		KEY_SHOW_PERFORMANCE_OVERLAY: bool(normalized_settings.get(KEY_SHOW_PERFORMANCE_OVERLAY, false)),
		KEY_MISSION_ZOOM_LIMIT: int(normalized_settings.get(KEY_MISSION_ZOOM_LIMIT, DEFAULT_MISSION_ZOOM_LIMIT)),
		KEY_AUTOSAVE_ENABLED: bool(normalized_settings.get(KEY_AUTOSAVE_ENABLED, DEFAULT_AUTOSAVE_ENABLED)),
		KEY_AUTOSAVE_INTERVAL_MINUTES: int(normalized_settings.get(KEY_AUTOSAVE_INTERVAL_MINUTES, DEFAULT_AUTOSAVE_INTERVAL_MINUTES)),
		"fog_of_war_enabled": bool(normalized_settings.get("fog_of_war_enabled", true)),
		"display": {
			KEY_RESOLUTION_PRESET: String(normalized_settings.get(KEY_RESOLUTION_PRESET, "1920x1080")),
			KEY_WINDOW_MODE: String(normalized_settings.get(KEY_WINDOW_MODE, WINDOW_MODE_WINDOWED)),
			KEY_VSYNC_ENABLED: bool(normalized_settings.get(KEY_VSYNC_ENABLED, true)),
			KEY_REDUCE_MOTION: bool(normalized_settings.get(KEY_REDUCE_MOTION, false)),
			KEY_SHOW_PERFORMANCE_OVERLAY: bool(normalized_settings.get(KEY_SHOW_PERFORMANCE_OVERLAY, false)),
			KEY_TERRAIN_LANDSCAPE: bool(normalized_settings.get(KEY_TERRAIN_LANDSCAPE, DEFAULT_TERRAIN_LANDSCAPE)),
			KEY_TERRAIN_GRID_ALWAYS: bool(normalized_settings.get(KEY_TERRAIN_GRID_ALWAYS, false)),
			"resolution_presets": RESOLUTION_PRESETS,
			"valid_window_modes": VALID_WINDOW_MODES,
		},
		"audio": {
			KEY_MASTER_VOLUME: float(normalized_settings.get(KEY_MASTER_VOLUME, 80.0)),
			KEY_MUSIC_VOLUME: float(normalized_settings.get(KEY_MUSIC_VOLUME, 80.0)),
			KEY_SFX_VOLUME: float(normalized_settings.get(KEY_SFX_VOLUME, 80.0)),
			KEY_UI_VOLUME: float(normalized_settings.get(KEY_UI_VOLUME, 100.0)),
			KEY_COMBAT_VOLUME: float(normalized_settings.get(KEY_COMBAT_VOLUME, 100.0)),
			KEY_MOVEMENT_VOLUME: float(normalized_settings.get(KEY_MOVEMENT_VOLUME, 100.0)),
			KEY_AMBIENT_VOLUME: float(normalized_settings.get(KEY_AMBIENT_VOLUME, 100.0)),
		},
		"input": {
			"rebindable": true,
			"actions": get_input_action_descriptors(),
		},
		"gameplay": {
			KEY_FOG_OF_WAR_MODE: String(normalized_settings.get(KEY_FOG_OF_WAR_MODE, FOW_CONTRACT_SCRIPT.DEFAULT_MODE)),
			"fog_of_war_enabled": bool(normalized_settings.get("fog_of_war_enabled", true)),
			"valid_fog_of_war_modes": FOW_CONTRACT_SCRIPT.VALID_MODES,
			"default_fog_of_war_mode": FOW_CONTRACT_SCRIPT.DEFAULT_MODE,
			KEY_CONTEXTUAL_HELP_MODE: String(normalized_settings.get(KEY_CONTEXTUAL_HELP_MODE, CONTEXTUAL_HELP_MODE_COMPACT)),
			"valid_contextual_help_modes": VALID_CONTEXTUAL_HELP_MODES,
			"default_contextual_help_mode": CONTEXTUAL_HELP_MODE_COMPACT,
			KEY_CAMPAIGN_RESPAWN_LIMIT: int(normalized_settings.get(KEY_CAMPAIGN_RESPAWN_LIMIT, DEFAULT_CAMPAIGN_RESPAWN_LIMIT)),
			KEY_SHOW_BLOOD: bool(normalized_settings.get(KEY_SHOW_BLOOD, true)),
			KEY_MISSION_ZOOM_LIMIT: int(normalized_settings.get(KEY_MISSION_ZOOM_LIMIT, DEFAULT_MISSION_ZOOM_LIMIT)),
			"mission_zoom_limit_choices": MISSION_ZOOM_LIMIT_CHOICES,
			KEY_AUTOSAVE_ENABLED: bool(normalized_settings.get(KEY_AUTOSAVE_ENABLED, DEFAULT_AUTOSAVE_ENABLED)),
			KEY_AUTOSAVE_INTERVAL_MINUTES: int(normalized_settings.get(KEY_AUTOSAVE_INTERVAL_MINUTES, DEFAULT_AUTOSAVE_INTERVAL_MINUTES)),
			"autosave_interval_choices": AUTOSAVE_INTERVAL_CHOICES,
		},
		"valid_fog_of_war_modes": FOW_CONTRACT_SCRIPT.VALID_MODES,
		"default_fog_of_war_mode": FOW_CONTRACT_SCRIPT.DEFAULT_MODE,
		"valid_contextual_help_modes": VALID_CONTEXTUAL_HELP_MODES,
		"default_contextual_help_mode": CONTEXTUAL_HELP_MODE_COMPACT,
	}


static func get_input_action_descriptors() -> Array:
	return [
		{"action": "tactical_camera_pan_up", "label": "Kamera hoch", "prompt": "W / Pfeil hoch"},
		{"action": "tactical_camera_pan_down", "label": "Kamera runter", "prompt": "S / Pfeil runter"},
		{"action": "tactical_camera_pan_left", "label": "Kamera links", "prompt": "A / Pfeil links"},
		{"action": "tactical_camera_pan_right", "label": "Kamera rechts", "prompt": "D / Pfeil rechts"},
		{"action": "tactical_camera_rotate_left", "label": "Kamera drehen links", "prompt": "Q"},
		{"action": "tactical_camera_rotate_right", "label": "Kamera drehen rechts", "prompt": "E"},
		{"action": "tactical_camera_rotate_drag", "label": "Kamera drehen", "prompt": "Mittlere Maustaste ziehen"},
		{"action": "tactical_camera_zoom_in", "label": "Kamera zoomen", "prompt": "Mausrad hoch"},
		{"action": "tactical_camera_zoom_out", "label": "Kamera herauszoomen", "prompt": "Mausrad runter"},
		{"action": "tactical_camera_focus_fireteam", "label": "Kamera zum Trupp", "prompt": "Pos1"},
		{"action": "tactical_select", "label": "Auswahl", "prompt": "Linksklick / ziehen"},
		{"action": "tactical_select_additive", "label": "Auswahl erweitern", "prompt": "Strg + Linksklick"},
		{"action": "tactical_order", "label": "Befehl", "prompt": "Rechtsklick / ziehen"},
		{"action": "tactical_order_append", "label": "Befehl anhängen", "prompt": "Umschalt + Rechtsklick"},
		{"action": "tactical_cycle_fireteam_next", "label": "Nächster Trupp", "prompt": "Tab"},
		{"action": "tactical_cycle_fireteam_previous", "label": "Vorheriger Trupp", "prompt": "Umschalt + Tab"},
		{"action": "tactical_execute_orders", "label": "Befehle ausführen", "prompt": "G"},
		{"action": "tactical_delete_order", "label": "Befehl löschen", "prompt": "Entfernen-Taste"},
		{"action": "tactical_issue_move", "label": "Bewegen", "prompt": "1"},
		{"action": "tactical_issue_defend", "label": "Halten", "prompt": "2"},
		{"action": "tactical_issue_flank", "label": "Flankieren", "prompt": "3"},
		{"action": "tactical_issue_take", "label": "Nehmen", "prompt": "4"},
		{"action": "tactical_issue_breach", "label": "Aufbrechen", "prompt": "B"},
		{"action": "tactical_toggle_fire_sector", "label": "Feuerbereich", "prompt": "C"},
		{"action": "tactical_toggle_los", "label": "Sichtlinie", "prompt": "L"},
		{"action": "tactical_sort_fireteam", "label": "Trupp sortieren", "prompt": "T"},
		{"action": "show_npc_thoughts", "label": "Gedanken halten", "prompt": "V halten"},
		{"action": "ui_cancel", "label": "Zurück", "prompt": "Esc"},
	]


static func _section_for_key(key: String) -> String:
	match key:
		KEY_RESOLUTION_PRESET, KEY_WINDOW_MODE, KEY_VSYNC_ENABLED, KEY_REDUCE_MOTION, KEY_SHOW_PERFORMANCE_OVERLAY, KEY_TERRAIN_LANDSCAPE, KEY_TERRAIN_GRID_ALWAYS:
			return DISPLAY_SECTION
		KEY_MASTER_VOLUME, KEY_MUSIC_VOLUME, KEY_SFX_VOLUME, KEY_UI_VOLUME, KEY_COMBAT_VOLUME, KEY_MOVEMENT_VOLUME, KEY_AMBIENT_VOLUME:
			return AUDIO_SECTION
		KEY_FOG_OF_WAR_MODE, KEY_CONTEXTUAL_HELP_MODE, KEY_CAMPAIGN_RESPAWN_LIMIT, KEY_SHOW_BLOOD, KEY_AUTOSAVE_ENABLED, KEY_AUTOSAVE_INTERVAL_MINUTES:
			return GAMEPLAY_SECTION
		_:
			return GAMEPLAY_SECTION
