extends RefCounted
## Tastenbelegung (docs/tasks/TASTENBELEGUNG_2026_12_06.md): einzige Quelle für die Aktionen, ihre Gruppen,
## Standardtasten, Vorlagen und die gespeicherte Belegung. Einstellungsfenster, Spielmenü (F1), Tastenkappen
## und Tooltips lesen von hier (key_text). Gespeichert wird in den Einstellungen (user://, Abschnitt [input]),
## nicht im Spielstand. Wahrheit zur Laufzeit ist die InputMap; diese Datei schreibt sie nur über apply_bindings().
##
## Tastenangabe ("spec") als Text, damit ConfigFile und Vergleiche einfach bleiben:
##   "k:<physical_keycode>" mit optionalem Vorsatz "shift+", "ctrl+", "alt+" (in dieser Reihenfolge), z. B. "shift+k:4194306".
## Physische Tasten: WASD liegt auf jeder Tastaturbelegung an derselben Stelle (wie project.godot).
##
## Feste Tasten (nicht belegbar, Entscheidung im Task): Esc (Spielmenü/Zurück, bricht auch die Tastenaufnahme ab),
## F1 (Kartensteuerung mit dieser Tabelle), F9 (Bodenkacheln). Sie sind im Code direkt abgefragt; Esc und F1 dienen als
## Notausgang und Hilfe, eine Umbelegung könnte den Spieler aussperren. F3 (Bildrate und Spieldaten) ist seit der
## Einsatzkarte eine Eingabeaktion (toggle_performance_overlay) und normal belegbar.

const CONFIG_SECTION: String = "input"
const CONFIG_KEY_BINDINGS: String = "bindings"
const SLOT_COUNT: int = 2

const GROUP_CAMERA: String = "camera"
const GROUP_ORDERS: String = "orders"
const GROUP_DISPLAY: String = "display"
const GROUP_SYSTEM: String = "system"
const GROUPS: Array = [
	{"id": GROUP_CAMERA, "label": "Kamera"},
	{"id": GROUP_ORDERS, "label": "Trupp und Befehle"},
	{"id": GROUP_DISPLAY, "label": "Anzeige auf der Karte"},
	{"id": GROUP_SYSTEM, "label": "Spiel und Fenster"},
]

const ACTION_TERRAIN_GRID: String = "terrain_toggle_grid"

const PRESET_STANDARD: String = "standard"
const PRESET_ARROWS: String = "pfeiltasten"
const PRESETS: Array = [
	{"id": PRESET_STANDARD, "label": "Standard (WASD)"},
	{"id": PRESET_ARROWS, "label": "Pfeiltasten"},
]

## Feste Tasten: physischer Code -> Bedeutung.
const RESERVED_KEYS: Dictionary = {
	KEY_ESCAPE: "Spielmenü und Zurück",
	KEY_F1: "Kartensteuerung",
	KEY_F9: "Bodenkacheln",
}

## Aktionen in Anzeigereihenfolge. "defaults": Taste 1 und Taste 2 als spec ("" = leer).
## "fixed": nur Anzeige (Maus oder feste Taste), Text in "fixed_text".
const ACTIONS: Array = [
	{"action": "tactical_camera_pan_up", "label": "Kamera hoch", "group": GROUP_CAMERA, "defaults": ["k:87", "k:4194320"]},
	{"action": "tactical_camera_pan_down", "label": "Kamera runter", "group": GROUP_CAMERA, "defaults": ["k:83", "k:4194322"]},
	{"action": "tactical_camera_pan_left", "label": "Kamera links", "group": GROUP_CAMERA, "defaults": ["k:65", "k:4194319"]},
	{"action": "tactical_camera_pan_right", "label": "Kamera rechts", "group": GROUP_CAMERA, "defaults": ["k:68", "k:4194321"]},
	{"action": "tactical_camera_rotate_left", "label": "Kamera nach links drehen", "group": GROUP_CAMERA, "defaults": ["k:81", ""]},
	{"action": "tactical_camera_rotate_right", "label": "Kamera nach rechts drehen", "group": GROUP_CAMERA, "defaults": ["k:69", ""]},
	{"action": "tactical_camera_focus_fireteam", "label": "Kamera zum Trupp", "group": GROUP_CAMERA, "defaults": ["k:4194317", ""]},
	{"action": "tactical_camera_rotate_drag", "label": "Kamera drehen", "group": GROUP_CAMERA, "fixed": true, "fixed_text": "Mittlere Maustaste ziehen"},
	{"action": "tactical_camera_zoom_in", "label": "Kamera zoomen", "group": GROUP_CAMERA, "fixed": true, "fixed_text": "Mausrad"},
	{"action": "tactical_select", "label": "Auswählen", "group": GROUP_ORDERS, "fixed": true, "fixed_text": "Linksklick oder ziehen"},
	{"action": "tactical_select_additive", "label": "Auswahl erweitern", "group": GROUP_ORDERS, "fixed": true, "fixed_text": "Strg + Linksklick"},
	{"action": "tactical_order", "label": "Befehl geben", "group": GROUP_ORDERS, "fixed": true, "fixed_text": "Rechtsklick oder ziehen"},
	{"action": "tactical_order_append", "label": "Befehl anhängen", "group": GROUP_ORDERS, "fixed": true, "fixed_text": "Umschalt + Rechtsklick"},
	{"action": "tactical_cycle_fireteam_next", "label": "Nächster Trupp", "group": GROUP_ORDERS, "defaults": ["k:4194306", ""]},
	{"action": "tactical_cycle_fireteam_previous", "label": "Vorheriger Trupp", "group": GROUP_ORDERS, "defaults": ["shift+k:4194306", ""]},
	{"action": "tactical_issue_move", "label": "Bewegen", "group": GROUP_ORDERS, "defaults": ["k:49", ""]},
	{"action": "tactical_issue_defend", "label": "Halten", "group": GROUP_ORDERS, "defaults": ["k:50", ""]},
	{"action": "tactical_issue_flank", "label": "Flankieren", "group": GROUP_ORDERS, "defaults": ["k:51", ""]},
	{"action": "tactical_issue_take", "label": "Nehmen", "group": GROUP_ORDERS, "defaults": ["k:52", ""]},
	{"action": "tactical_issue_breach", "label": "Aufbrechen", "group": GROUP_ORDERS, "defaults": ["k:66", ""]},
	{"action": "tactical_execute_orders", "label": "Befehle ausführen", "group": GROUP_ORDERS, "defaults": ["k:71", ""]},
	{"action": "tactical_delete_order", "label": "Befehl löschen", "group": GROUP_ORDERS, "defaults": ["k:4194312", ""]},
	{"action": "tactical_sort_fireteam", "label": "Trupp sortieren", "group": GROUP_ORDERS, "defaults": ["k:84", ""]},
	{"action": "tactical_toggle_fire_sector", "label": "Feuerbereich zeigen", "group": GROUP_DISPLAY, "defaults": ["k:67", ""]},
	{"action": "tactical_toggle_los", "label": "Sichtlinie zeigen", "group": GROUP_DISPLAY, "defaults": ["k:76", ""]},
	{"action": "show_npc_thoughts", "label": "Gedanken zeigen (halten)", "group": GROUP_DISPLAY, "defaults": ["k:86", ""]},
	{"action": ACTION_TERRAIN_GRID, "label": "Gitter zeigen", "group": GROUP_DISPLAY, "defaults": ["k:72", ""]},
	{"action": "toggle_performance_overlay", "label": "Bildrate und Spieldaten", "group": GROUP_DISPLAY, "defaults": ["k:4194334", ""]},
	{"action": "fixed_ground_tiles", "label": "Bodenkacheln", "group": GROUP_DISPLAY, "fixed": true, "fixed_text": "F9"},
	{"action": "world_pause_toggle", "label": "Pause", "group": GROUP_SYSTEM, "defaults": ["k:80", "k:4194313"]},
	{"action": "campaign_quick_save", "label": "Kampagne speichern", "group": GROUP_SYSTEM, "defaults": ["k:4194336", ""]},
	{"action": "fixed_map_controls", "label": "Kartensteuerung", "group": GROUP_SYSTEM, "fixed": true, "fixed_text": "F1"},
	{"action": "ui_cancel", "label": "Spielmenü und Zurück", "group": GROUP_SYSTEM, "fixed": true, "fixed_text": "Esc"},
]

## Vorlage Pfeiltasten: Kamera auf die Pfeile (WASD wird frei), Drehen auf Ende / Bild ab (über den Pfeilen), Q/E als Taste 2.
const ARROWS_PRESET_OVERRIDES: Dictionary = {
	"tactical_camera_pan_up": ["k:4194320", ""],
	"tactical_camera_pan_down": ["k:4194322", ""],
	"tactical_camera_pan_left": ["k:4194319", ""],
	"tactical_camera_pan_right": ["k:4194321", ""],
	"tactical_camera_rotate_left": ["k:4194318", "k:81"],
	"tactical_camera_rotate_right": ["k:4194324", "k:69"],
}

const KEY_WORDS: Dictionary = {
	"Up": "Pfeil hoch", "Down": "Pfeil runter", "Left": "Pfeil links", "Right": "Pfeil rechts",
	"Home": "Pos1", "End": "Ende", "Delete": "Entf", "Insert": "Einfg", "PageUp": "Bild auf", "PageDown": "Bild ab",
	"Escape": "Esc", "Space": "Leertaste", "Enter": "Enter", "Kp Enter": "Enter (Ziffernblock)", "Backspace": "Rücktaste",
	"Tab": "Tab", "Pause": "Pause", "Shift": "Umschalt", "Ctrl": "Strg", "Alt": "Alt", "CapsLock": "Feststell",
}


# ------------------------------------------------------------------ Katalog

static func get_groups() -> Array:
	return GROUPS.duplicate(true)


static func get_actions() -> Array:
	return ACTIONS.duplicate(true)


static func get_action(action: String) -> Dictionary:
	for entry: Dictionary in ACTIONS:
		if String(entry.get("action", "")) == action:
			return entry.duplicate(true)
	return {}


static func is_rebindable(action: String) -> bool:
	var entry := get_action(action)
	return not entry.is_empty() and not bool(entry.get("fixed", false))


static func get_rebindable_actions() -> PackedStringArray:
	var result := PackedStringArray()
	for entry: Dictionary in ACTIONS:
		if not bool(entry.get("fixed", false)):
			result.append(String(entry.get("action", "")))
	return result


static func get_presets() -> Array:
	return PRESETS.duplicate(true)


## Belegung: Dictionary action -> Array[String] mit genau SLOT_COUNT Einträgen.
static func get_default_bindings() -> Dictionary:
	var result := {}
	for entry: Dictionary in ACTIONS:
		if bool(entry.get("fixed", false)):
			continue
		result[String(entry.action)] = Array(entry.get("defaults", ["", ""])).duplicate()
	return result


static func get_preset_bindings(preset_id: String) -> Dictionary:
	var result := get_default_bindings()
	if preset_id == PRESET_ARROWS:
		for action: String in ARROWS_PRESET_OVERRIDES:
			result[action] = Array(ARROWS_PRESET_OVERRIDES[action]).duplicate()
	return result


## Welche Vorlage entspricht der Belegung genau? "" = eigene Belegung.
static func match_preset(bindings: Dictionary) -> String:
	var normalized := normalize_bindings(bindings)
	for preset: Dictionary in PRESETS:
		if normalized == get_preset_bindings(String(preset.id)):
			return String(preset.id)
	return ""


## Unbekannte Aktionen fallen weg, fehlende bekommen ihre Standardtasten, ungültige Angaben werden leer,
## feste Tasten werden entfernt.
static func normalize_bindings(raw: Variant) -> Dictionary:
	var source: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	var result := get_default_bindings()
	for action: String in result.keys():
		if not source.has(action):
			continue
		var slots_variant: Variant = source[action]
		if typeof(slots_variant) != TYPE_ARRAY and typeof(slots_variant) != TYPE_PACKED_STRING_ARRAY:
			continue
		var slots: Array = Array(slots_variant)
		var clean: Array = []
		for index in SLOT_COUNT:
			var spec: String = normalize_spec(String(slots[index]) if index < slots.size() else "")
			if is_reserved_spec(spec):
				spec = ""
			clean.append(spec)
		result[action] = clean
	return result


# ------------------------------------------------------------------ Tastenangaben

static func normalize_spec(spec: String) -> String:
	var parsed := parse_spec(spec)
	if parsed.is_empty():
		return ""
	return build_spec(int(parsed.keycode), bool(parsed.shift), bool(parsed.ctrl), bool(parsed.alt))


static func build_spec(physical_keycode: int, shift: bool = false, ctrl: bool = false, alt: bool = false) -> String:
	if physical_keycode <= 0:
		return ""
	var prefix := ""
	if shift:
		prefix += "shift+"
	if ctrl:
		prefix += "ctrl+"
	if alt:
		prefix += "alt+"
	return "%sk:%d" % [prefix, physical_keycode]


static func parse_spec(spec: String) -> Dictionary:
	var text := spec.strip_edges().to_lower()
	if text.is_empty():
		return {}
	var parts := text.split("+")
	var key_part := parts[parts.size() - 1]
	if not key_part.begins_with("k:") or not key_part.substr(2).is_valid_int():
		return {}
	var code := int(key_part.substr(2))
	if code <= 0:
		return {}
	var mods := parts.slice(0, parts.size() - 1)
	for mod: String in mods:
		if not ["shift", "ctrl", "alt"].has(mod):
			return {}
	return {"keycode": code, "shift": mods.has("shift"), "ctrl": mods.has("ctrl"), "alt": mods.has("alt")}


## Taste aus einem Tastendruck. Reine Umschalt-/Strg-/Alt-/Meta-Drücke ergeben "" (warten auf die eigentliche Taste).
static func spec_from_event(event: InputEventKey) -> String:
	if event == null:
		return ""
	var code: int = int(event.physical_keycode)
	if code == KEY_NONE:
		code = int(event.keycode)
	if code == KEY_NONE or [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META].has(code):
		return ""
	return build_spec(code, event.shift_pressed, event.ctrl_pressed, event.alt_pressed)


static func event_from_spec(spec: String) -> InputEventKey:
	var parsed := parse_spec(spec)
	if parsed.is_empty():
		return null
	var event := InputEventKey.new()
	event.physical_keycode = int(parsed.keycode) as Key
	event.shift_pressed = bool(parsed.shift)
	event.ctrl_pressed = bool(parsed.ctrl)
	event.alt_pressed = bool(parsed.alt)
	return event


static func is_reserved_spec(spec: String) -> bool:
	var parsed := parse_spec(spec)
	return not parsed.is_empty() and RESERVED_KEYS.has(int(parsed.keycode))


static func reserved_reason(spec: String) -> String:
	var parsed := parse_spec(spec)
	if parsed.is_empty():
		return ""
	return String(RESERVED_KEYS.get(int(parsed.keycode), ""))


## Lesbarer deutscher Tastenname, z. B. "W", "Pfeil hoch", "Umschalt + Tab". Leere Angabe -> "".
static func spec_text(spec: String) -> String:
	var parsed := parse_spec(spec)
	if parsed.is_empty():
		return ""
	var parts := PackedStringArray()
	if bool(parsed.shift):
		parts.append("Umschalt")
	if bool(parsed.ctrl):
		parts.append("Strg")
	if bool(parsed.alt):
		parts.append("Alt")
	parts.append(key_name(int(parsed.keycode)))
	return " + ".join(parts)


static func key_name(physical_keycode: int) -> String:
	var code: int = physical_keycode
	if DisplayServer.get_name() != "headless":
		var mapped: int = int(DisplayServer.keyboard_get_keycode_from_physical(physical_keycode as Key))
		if mapped != KEY_NONE:
			code = mapped
	var text := OS.get_keycode_string(code as Key)
	if text.is_empty():
		text = OS.get_keycode_string(physical_keycode as Key)
	return String(KEY_WORDS.get(text, text))


# ------------------------------------------------------------------ Konflikte und Ändern

## Wo liegt diese Taste schon? Ergebnis {"action", "slot"} oder {} wenn frei. ignore_* überspringt die eigene Zelle.
static func find_binding(bindings: Dictionary, spec: String, ignore_action: String = "", ignore_slot: int = -1) -> Dictionary:
	var wanted := normalize_spec(spec)
	if wanted.is_empty():
		return {}
	for entry: Dictionary in ACTIONS:
		var action := String(entry.get("action", ""))
		if not bindings.has(action):
			continue
		var slots: Array = Array(bindings[action])
		for slot in slots.size():
			if action == ignore_action and slot == ignore_slot:
				continue
			if normalize_spec(String(slots[slot])) == wanted:
				return {"action": action, "slot": slot}
	return {}


## Alle doppelt belegten Tasten: spec -> Array von {"action", "slot"} (nur Einträge mit mindestens zwei Stellen).
static func find_conflicts(bindings: Dictionary) -> Dictionary:
	var seen := {}
	for action: String in bindings.keys():
		var slots: Array = Array(bindings[action])
		for slot in slots.size():
			var spec := normalize_spec(String(slots[slot]))
			if spec.is_empty():
				continue
			if not seen.has(spec):
				seen[spec] = []
			(seen[spec] as Array).append({"action": action, "slot": slot})
	var result := {}
	for spec: String in seen.keys():
		if (seen[spec] as Array).size() > 1:
			result[spec] = seen[spec]
	return result


## Taste in eine Zelle legen, ohne still etwas zu überschreiben.
## Ergebnis "status": "assigned" | "unchanged" | "conflict" (mit "other_action"/"other_slot", nichts geändert) |
## "reserved" (feste Taste, nichts geändert) | "invalid".
## Bei swap=true und Konflikt tauscht die andere Zelle ihre Taste gegen die bisherige Taste dieser Zelle.
static func assign(bindings: Dictionary, action: String, slot: int, spec: String, swap: bool = false) -> Dictionary:
	var result := normalize_bindings(bindings)
	if not result.has(action) or slot < 0 or slot >= SLOT_COUNT:
		return {"status": "invalid", "bindings": result}
	var wanted := normalize_spec(spec)
	if wanted.is_empty():
		return {"status": "invalid", "bindings": result}
	if is_reserved_spec(wanted):
		return {"status": "reserved", "bindings": result, "reason": reserved_reason(wanted)}
	var slots: Array = Array(result[action])
	if String(slots[slot]) == wanted:
		return {"status": "unchanged", "bindings": result}
	var other := find_binding(result, wanted, action, slot)
	if not other.is_empty() and not swap:
		return {"status": "conflict", "bindings": result, "other_action": String(other.action), "other_slot": int(other.slot)}
	var previous := String(slots[slot])
	if not other.is_empty():
		var other_slots: Array = Array(result[String(other.action)])
		other_slots[int(other.slot)] = previous
		result[String(other.action)] = other_slots
		# Taste lag in derselben Zeile in der anderen Spalte: dann ist "tauschen" ein Spaltentausch.
		if String(other.action) == action:
			slots = other_slots
	slots[slot] = wanted
	result[action] = slots
	return {"status": "assigned", "bindings": result, "swapped_with": other}


static func clear_slot(bindings: Dictionary, action: String, slot: int) -> Dictionary:
	var result := normalize_bindings(bindings)
	if result.has(action) and slot >= 0 and slot < SLOT_COUNT:
		var slots: Array = Array(result[action])
		slots[slot] = ""
		result[action] = slots
	return result


## Eine Zeile auf Standard. Liegt eine Standardtaste inzwischen woanders, wird sie dort frei gemacht
## (sonst entstünde still ein Doppel).
static func reset_action(bindings: Dictionary, action: String) -> Dictionary:
	var result := normalize_bindings(bindings)
	var defaults := get_default_bindings()
	if not defaults.has(action):
		return result
	for spec: String in Array(defaults[action]):
		if spec.is_empty():
			continue
		var other := find_binding(result, spec, action, -1)
		while not other.is_empty() and String(other.action) != action:
			var other_slots: Array = Array(result[String(other.action)])
			other_slots[int(other.slot)] = ""
			result[String(other.action)] = other_slots
			other = find_binding(result, spec, action, -1)
	result[action] = Array(defaults[action]).duplicate()
	return result


# ------------------------------------------------------------------ Speichern, Laden, Anwenden

static func load_bindings(config_path: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return get_default_bindings()
	return normalize_bindings(config.get_value(CONFIG_SECTION, CONFIG_KEY_BINDINGS, {}))


## Schreibt nur den Abschnitt [input]; alle anderen Einstellungen bleiben unberührt.
static func save_bindings(bindings: Dictionary, config_path: String) -> Error:
	var config := ConfigFile.new()
	var load_error: Error = config.load(config_path)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		config = ConfigFile.new()
	config.set_value(CONFIG_SECTION, CONFIG_KEY_BINDINGS, normalize_bindings(bindings))
	return config.save(config_path)


## Setzt die Tastaturereignisse aller belegbaren Aktionen in der InputMap. Maus- und andere Ereignisse bleiben.
static func apply_bindings(bindings: Dictionary) -> void:
	var normalized := normalize_bindings(bindings)
	for action: String in normalized.keys():
		var name := StringName(action)
		if not InputMap.has_action(name):
			InputMap.add_action(name, 0.2)
		for event: InputEvent in InputMap.action_get_events(name):
			if event is InputEventKey:
				InputMap.action_erase_event(name, event)
		for spec: String in Array(normalized[action]):
			var event := event_from_spec(spec)
			if event != null:
				InputMap.action_add_event(name, event)


static func apply_saved(config_path: String) -> Dictionary:
	var bindings := load_bindings(config_path)
	apply_bindings(bindings)
	return bindings


## Aktuelle Belegung aus der InputMap lesen (Tastatur, höchstens zwei Tasten je Aktion).
static func read_input_map() -> Dictionary:
	var result := get_default_bindings()
	for action: String in result.keys():
		var name := StringName(action)
		if not InputMap.has_action(name):
			continue
		var slots: Array = []
		for event: InputEvent in InputMap.action_get_events(name):
			var key := event as InputEventKey
			if key == null or slots.size() >= SLOT_COUNT:
				continue
			var spec := spec_from_event(key)
			if not spec.is_empty():
				slots.append(spec)
		while slots.size() < SLOT_COUNT:
			slots.append("")
		result[action] = slots
	return result


# ------------------------------------------------------------------ Anzeige für Tooltips und Hinweise

## Text der Tasten einer Aktion aus der laufenden InputMap, z. B. "W / Pfeil hoch". Feste Zeilen liefern ihren Text.
## first_only: nur die erste Taste (für kleine Tastenkappen).
static func key_text(action: String, first_only: bool = false) -> String:
	var entry := get_action(action)
	if bool(entry.get("fixed", false)):
		return String(entry.get("fixed_text", ""))
	var parts := PackedStringArray()
	if InputMap.has_action(StringName(action)):
		for event: InputEvent in InputMap.action_get_events(StringName(action)):
			var key := event as InputEventKey
			if key == null:
				continue
			var text := spec_text(spec_from_event(key))
			if not text.is_empty():
				parts.append(text)
			if first_only and not parts.is_empty():
				break
	return " / ".join(parts)


## Beschreibung für Einstellungs-Schnappschüsse (ersetzt die alte feste Liste in GameSettingsContract).
static func get_action_descriptors() -> Array:
	var result: Array = []
	for entry: Dictionary in ACTIONS:
		var action := String(entry.get("action", ""))
		var prompt := key_text(action)
		if prompt.is_empty() and not bool(entry.get("fixed", false)):
			var defaults: Array = Array(entry.get("defaults", []))
			var texts := PackedStringArray()
			for spec: String in defaults:
				if not spec.is_empty():
					texts.append(spec_text(spec))
			prompt = " / ".join(texts)
		result.append({
			"action": action,
			"label": String(entry.get("label", "")),
			"group": String(entry.get("group", "")),
			"prompt": prompt,
			"rebindable": not bool(entry.get("fixed", false)),
		})
	return result
