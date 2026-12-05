class_name TacticalHudLanguagePresenter
extends RefCounted

static var _no_pair_pattern: RegEx = null


static func mission_header(badge_text: String) -> String:
	var badge := badge_text.strip_edges()
	return "#15 EINSATZLAGE" if badge.is_empty() else "#15 EINSATZLAGE | %s" % badge


static func event_log_header() -> String:
	return "Protokoll"


static func selected_filter_label() -> String:
	return "Auswahl"


static func identity_snapshot(raw_text: String) -> Dictionary:
	var display := raw_text.strip_edges()
	display = display.replace("Realtime insertion feed", "Einsatzdaten in Echtzeit")
	display = display.replace("live fireteam deployment", "Trupp im Einsatz")
	display = display.replace("CUE WAIT:", "NÄCHSTER SCHRITT:")
	display = display.replace("CUE DONE:", "ROUTE FERTIG:")
	display = display.replace("CUE USE:", "AKTION:")
	display = display.replace(" | NEXT ", " | WEITER ")
	display = display.replace(" naeher ran", " näher ran")
	return {
		"display_text": display,
		"raw_text": raw_text,
		"read_only": true,
		"sets_gameplay_truth": false,
	}


static func event_text_snapshot(raw_text: String) -> Dictionary:
	var display := raw_text.strip_edges()
	display = display.replace("CONTACT PRESSURE:", "Kontaktdruck:")
	display = display.replace("CONTACT FIRE:", "Feuerkontakt:")
	if display.begins_with("CONTACT:"):
		display = display.replace("CONTACT:", "Kontakt:")
	display = display.replace("FIREFIGHT STATUS", "Gefechtslage")
	display = display.replace("Range schliessen", "Reichweite verkürzen")
	display = display.replace("LOS freiziehen", "Sichtlinie freimachen")
	display = display.replace("Entscheidung pruefen", "Entscheidung prüfen")
	return {
		"display_text": display,
		"raw_text": raw_text,
		"read_only": true,
		"mutates_event": false,
		"sets_gameplay_truth": false,
	}


## Die Sammelzeile "Kontaktdruck"/"Kontakt" entsteht auch dann, wenn es gar keinen
## Gegnerkontakt gibt (Kampfzeile "NO FIRE ... | F2/E0"). Dann trifft sie nicht zu.
static func event_applies(entry: Dictionary) -> bool:
	if String(entry.get("source", "")) != "release_firefight_event_log_fallback":
		return true
	var short_text := String(entry.get("short_text", ""))
	if not (short_text.begins_with("CONTACT PRESSURE:") or short_text.begins_with("CONTACT:")):
		return true
	var detail := String(entry.get("detail_text", ""))
	if _no_pair_pattern == null:
		_no_pair_pattern = RegEx.create_from_string(r"Kampf (NO FIRE|CONTACT) [A-Z_]+ \| F\d+/E\d+")
	return _no_pair_pattern.search(detail) == null


## Haltungs-Tooltip zeilenweise, damit nichts abgeschnitten wird.
static func stance_tooltip(raw_text: String) -> String:
	return raw_text.replace("zuegig", "zügig").replace(" | ", char(10))


static func stance_mode_text(mode_text: String, is_live: bool) -> String:
	return "%s AKTIV" % mode_text.strip_edges() if is_live else mode_text.strip_edges()
