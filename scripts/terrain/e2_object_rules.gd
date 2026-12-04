extends RefCounted
## Editor E2 (28.11.2026): welche gesetzten Objekte die 3D-Ansicht zeichnet.
##  - Blut (Blutfleck, Schleifspur): nur, wenn der Schalter "Blut anzeigen" an ist (Standard an; Einstellungsdatei, Schlüssel show_blood).
##    Patronenhülsen bleiben immer.
##  - Startpunkte der Gegnergruppen, Vorkommen-Anker und Auftragsmarker sind nur im Editor sichtbar, nicht im Einsatz
##    (im Einsatz zeichnen Gegner, das Vorkommen und die Marker ihre eigenen Darstellungen). Einsatz = Ansicht mit
##    ausgeblendeten Editor-Markierungen, auch die versteckte Anflug-Vorbereitung (Review GE1).
## Reine Optik: keine Spielwirkung, keine Sichtsperre; die Kacheln sind begehbar und ohne Deckung.

const SETTINGS_SCRIPT: GDScript = preload("res://scripts/ui/game_settings_contract.gd")

const BLOOD_TYPE_IDS: PackedStringArray = ["e2_blut_fleck", "e2_blut_schleif"]
const EDITOR_ONLY_TYPE_IDS: PackedStringArray = ["e2_gegnergruppe", "e2_vorkommen"]
const EDITOR_ONLY_PREFIXES: PackedStringArray = ["e2_marker_", "e2_benit_"]

## Für Prüfläufe: -1 = Einstellungsdatei lesen, 0 = Blut aus, 1 = Blut an.
static var blood_override: int = -1
## Für Prüfläufe (Review GE7): Zahl der Lesezugriffe auf die Einstellungsdatei für den Blut-Schalter.
static var settings_read_count: int = 0


static func is_blood(type_id: String) -> bool:
	return BLOOD_TYPE_IDS.has(type_id.strip_edges().to_lower())


static func is_editor_only(type_id: String) -> bool:
	var normalized: String = type_id.strip_edges().to_lower()
	if EDITOR_ONLY_TYPE_IDS.has(normalized):
		return true
	for prefix in EDITOR_ONLY_PREFIXES:
		if normalized.begins_with(prefix):
			return true
	return false


static func show_blood() -> bool:
	if blood_override >= 0:
		return blood_override == 1
	settings_read_count += 1
	return bool(SETTINGS_SCRIPT.call("load_show_blood"))


## true = die 3D-Ansicht zeichnet dieses Objekt nicht. view = die Ansicht (Mission oder Editor).
## blood_visible: Lesekopie des Blut-Schalters aus der Ansicht (1 an, 0 aus); -1 = Einstellung hier lesen (Review GE7:
## die Ansicht liest den Schalter einmal je Aufbau statt je Blutkachel).
static func skip_visual(object_type_id: String, view: Node, blood_visible: int = -1) -> bool:
	var type_id: String = object_type_id.strip_edges().to_lower()
	if not type_id.begins_with("e2_"):
		return false
	if is_blood(type_id) and not (show_blood() if blood_visible < 0 else blood_visible == 1):
		return true
	if is_editor_only(type_id) and _is_mission_view(view):
		return true
	return false


## Review GE1: Einsatz ist, was die Editor-Markierungen ausblendet (Einsatzszene, versteckte Anflug-Vorbereitung unter
## MetaLayerFlow, Heimatbasis). Deren Stuecke uebernimmt die Einsatzansicht ueber den Zwischenspeicher, deshalb zaehlt die
## Vorbereitung als Einsatz. Rueckfall: die Einsatzszene hat neben der Ansicht den Knoten MissionSetup.
static func _is_mission_view(view: Node) -> bool:
	if view == null or not is_instance_valid(view):
		return false
	if view.has_method("are_authoring_markers_visible") and not bool(view.call("are_authoring_markers_visible")):
		return true
	var parent: Node = view.get_parent()
	return parent != null and parent.get_node_or_null("MissionSetup") != null
