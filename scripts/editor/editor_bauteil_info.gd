extends RefCounted
## Anzeige-Angaben zu Bauteilen aus dem E4-Register (data/visual/editor_e4_modelle.json): Dreiecke, Höhe, Sperre.
## Nur Anzeige, ändert nichts an Katalog oder Karte. Eigenschaftsfeld und Kachel-Details rufen build_lines().

const REGISTRY_PATH: String = "res://data/visual/editor_e4_modelle.json"
const WARN_COLOR: Color = Color(1.0, 0.35, 0.3)
const NBSP: String = " "

static var _by_id: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_by_id = {}
	if not FileAccess.file_exists(REGISTRY_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for entry_variant in Array(Dictionary(parsed).get("eintraege", [])):
		var entry: Dictionary = Dictionary(entry_variant)
		_by_id[String(entry.get("id", ""))] = entry


static func has_info(type_id: String) -> bool:
	_load()
	return _by_id.has(type_id.strip_edges().to_lower())


## Ganze Zahl mit Tausenderleerzeichen (geschütztes Leerzeichen): 8370 wird "8 370".
static func format_count(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	var count: int = 0
	for index in range(digits.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = NBSP + out
		out = digits[index] + out
		count += 1
	return ("-" if value < 0 else "") + out


static func format_meters(value: float) -> String:
	return ("%.1f" % value).replace(".", ",")


## Liste von {"text": String, "warn": bool, "tip": String}. Leer, wenn das Bauteil nicht im Register steht.
static func build_lines(type_id: String) -> Array:
	_load()
	var entry: Dictionary = Dictionary(_by_id.get(type_id.strip_edges().to_lower(), {}))
	if entry.is_empty():
		return []
	var lines: Array = []
	var hint: Dictionary = Dictionary(entry.get("poly_budget_hint", {}))
	if hint.has("ist"):
		var ist: int = int(hint.get("ist", 0))
		var soll_variant: Variant = hint.get("soll")
		var over: bool = soll_variant != null and ist > int(soll_variant)
		var soll_text: String = format_count(int(soll_variant)) if soll_variant != null else "–"
		lines.append({
			"text": "Dreiecke: %s (Soll: %s)" % [format_count(ist), soll_text],
			"warn": over,
			"tip": "Dreiecke des Modells (Ist) gegen das Soll. Rot bei Überschreitung. Ohne Soll wird nur der Ist-Wert gezeigt.",
		})
	if entry.has("hoehe_m") and entry.get("hoehe_m") != null:
		var height: float = float(entry.get("hoehe_m"))
		var text: String = "Höhe: wirkt %s m hoch" % format_meters(height)
		var soll_range: Variant = entry.get("hoehe_soll_m")
		if soll_range is Array and Array(soll_range).size() == 2:
			var low: float = float(Array(soll_range)[0])
			var high: float = float(Array(soll_range)[1])
			text += " (Soll %s–%s m)" % [format_meters(low), format_meters(high)]
		lines.append({"text": text, "warn": false, "tip": "Höhe in echten Metern nach der Spielfigur (1,8 m)."})
	var blocks_editor: bool = bool(entry.get("sperrt_im_editor", false))
	var blocks_game: bool = bool(entry.get("sperrt_im_spiel", false))
	var block_text: String
	if blocks_editor and blocks_game:
		block_text = "Sperrt die Grundfläche (Editor und Spiel)."
	elif blocks_editor:
		block_text = "Sperrt im Editor, im Spiel nur Kulisse."
	elif blocks_game:
		block_text = "Sperrt im Spiel, im Editor begehbar."
	else:
		block_text = "Sperrt nichts."
	lines.append({"text": block_text, "warn": false, "tip": String(entry.get("sperre_hinweis", ""))})
	return lines
