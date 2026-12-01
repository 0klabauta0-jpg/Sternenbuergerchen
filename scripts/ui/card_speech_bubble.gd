class_name CardSpeechBubble
extends PanelContainer
## D4 (Spielfluss 01.12.2026): kleine Sprechblase im Rahmenstil, die neben einer Karte (Truppkarte, Schiffskarte) steht, kurz sichtbar bleibt und
## dann ausblendet. Die Lage bestimmt der Aufrufer (Controller); hier nur Aussehen, Lebensdauer und Ausblenden. Nur Darstellung.

const SHOW_SECONDS: float = 3.2
const FADE_SECONDS: float = 0.6
const FONT_SIZE: int = 14

var born_msec: int = 0
var duration_seconds: float = SHOW_SECONDS
var _label: Label = null


## Flaeche, Rand und Schrift ausschliesslich aus UiTokens / TacticalUITheme.new_box (kein eigener Farbwert).
static func make_box() -> StyleBoxFlat:
	return TacticalUITheme.new_box(UiTokens.SURFACE_2, UiTokens.TEAL, 1, Vector4(10.0, 6.0, 10.0, 6.0))


static func create(owner_id: String, text: String, seconds: float = SHOW_SECONDS) -> CardSpeechBubble:
	var bubble := CardSpeechBubble.new()
	bubble.name = "SpeechBubble_%s" % owner_id.validate_node_name()
	bubble.duration_seconds = seconds
	bubble.born_msec = Time.get_ticks_msec()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.z_index = 80
	bubble.add_theme_stylebox_override("panel", make_box())
	var label := Label.new()
	label.name = "SpeechText"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", UiTokens.TEXT)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	bubble.add_child(label)
	bubble._label = label
	bubble.set_meta("speech_text", text)
	bubble.set_meta("speech_craft_id", owner_id)
	return bubble


## Deckkraft zur Zeit `now_msec`: voll waehrend der Anzeige, dann linear aus; 0 = abgelaufen.
func alpha_at(now_msec: int) -> float:
	var age: float = float(now_msec - born_msec) / 1000.0
	if age <= duration_seconds:
		return 1.0
	return clampf(1.0 - (age - duration_seconds) / FADE_SECONDS, 0.0, 1.0)


func is_expired(now_msec: int) -> bool:
	return alpha_at(now_msec) <= 0.0
