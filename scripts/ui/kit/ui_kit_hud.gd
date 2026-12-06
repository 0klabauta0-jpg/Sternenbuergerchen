class_name UiKitHud
extends RefCounted
## UI-Baukasten „Panzerplatte“, Stufe Einsatz-HUD (docs/tasks/UI_BAUKASTEN_2026_12_06.md): Truppkarten, Befehlskacheln,
## Knopfreihen Haltung/Feuer und das Band unten bekommen Metallrahmen statt 1-px-Linien.
##
## Anders als im Werkstatt-Piloten (UiKit.apply tauscht Overrides nachtraeglich) fragt hier die Stilquelle des HUD selbst:
## Die HUD-Stilfunktionen pruefen ihre Stile ueber Dirty-Metas und wuerden einen nachtraeglichen Tausch bei jedem Refresh
## wieder ueberschreiben. Deshalb liefern box_like()/restyle_button() die Kit-Fassung direkt an der Stelle, an der der HUD-Stil
## entsteht. Innenabstaende kommen immer vom Original: Mindestgroessen, Rects und Lagen bleiben gleich.
## Kein Spielzustand, keine Commands; die Boxen sind je Datei und Innenabstand zwischengespeichert (keine Neubauten pro Refresh).

const TEX_DIR: String = "res://Assets/curated/ui_kit/panzerplatte/"
## Randfelder der Formen (9-Slice).
const CARD_MARGIN: Vector4 = Vector4(12, 12, 12, 12)
const BUTTON_MARGIN: Vector4 = Vector4(8, 8, 8, 8)
const BAND_MARGIN: Vector4 = Vector4(24, 10, 24, 0)
## Knopfzustaende in der Reihenfolge, in der die HUD-Stile sie setzen.
const BUTTON_STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]
const FILES: Dictionary = {
	"button": {"normal": "knopf_normal.svg", "hover": "knopf_hover.svg", "pressed": "knopf_gedrueckt.svg", "hover_pressed": "knopf_gedrueckt.svg", "disabled": "knopf_gesperrt.svg"},
	# Gewaehlte Haltung/Feuerart/Kachel sind Umschaltknoepfe im Zustand pressed: dort ebenfalls die Ockerkante, nicht die Druckplatte.
	"selected": {"normal": "knopf_gewaehlt.svg", "hover": "knopf_gewaehlt.svg", "pressed": "knopf_gewaehlt.svg", "hover_pressed": "knopf_gewaehlt.svg", "disabled": "knopf_gesperrt.svg"},
	# Umschalter (Plan): aus = Metallplatte, an = Ockerkante wie die gewaehlte Haltung.
	"toggle": {"normal": "knopf_normal.svg", "hover": "knopf_hover.svg", "pressed": "knopf_gewaehlt.svg", "hover_pressed": "knopf_gewaehlt.svg", "disabled": "knopf_gesperrt.svg"},
	"primary": {"normal": "knopf_haupt.svg", "hover": "knopf_haupt_hover.svg", "pressed": "knopf_haupt_gedrueckt.svg", "hover_pressed": "knopf_haupt_gedrueckt.svg", "disabled": "knopf_gesperrt.svg"},
}
const META_KIT: StringName = &"ui_kit_hud"
const META_ORIG: StringName = &"ui_kit_hud_orig"

## Stufe an/aus. Aus = Bestandsstil (fuer Vorher-Bild und Pruefer); set_enabled() setzt die Stil-Caches des HUD zurueck.
## Umgebungsvariable UI_KIT_HUD=0 startet ohne Stufe (Ausgangswerte der Nachbarpruefer ohne zweiten Checkout).
static var enabled: bool = OS.get_environment("UI_KIT_HUD") != "0"
static var _boxes: Dictionary = {}


static func is_enabled() -> bool:
	return enabled


## Kit-Box aus file mit den Innenabstaenden von original (bzw. content, falls kein Original). Zwischengespeichert.
static func box_like(file: String, original: StyleBox, tex_margin: Vector4, content: Vector4 = Vector4.ZERO) -> StyleBoxTexture:
	var margins: Vector4 = content
	if original != null:
		margins = Vector4(original.get_margin(SIDE_LEFT), original.get_margin(SIDE_TOP), original.get_margin(SIDE_RIGHT), original.get_margin(SIDE_BOTTOM))
	var key: String = "%s|%s|%s" % [file, tex_margin, margins]
	var cached: StyleBoxTexture = _boxes.get(key, null)
	if cached != null:
		return cached
	var box := StyleBoxTexture.new()
	box.texture = load(TEX_DIR + file) as Texture2D
	box.texture_margin_left = tex_margin.x
	box.texture_margin_top = tex_margin.y
	box.texture_margin_right = tex_margin.z
	box.texture_margin_bottom = tex_margin.w
	box.content_margin_left = margins.x
	box.content_margin_top = margins.y
	box.content_margin_right = margins.z
	box.content_margin_bottom = margins.w
	box.set_meta(META_KIT, file)
	_boxes[key] = box
	return box


## Truppkarte: Metallrand, gewaehlt wie ungewaehlt. Die Auswahl zeigen allein die Amber-Eckwinkel (O10 Runde 5: an der
## Truppkarte nur eine Amber-Ebene je Bedeutung). original liefert die Innenabstaende.
static func card_box(original: StyleBox, _selected: bool) -> StyleBox:
	if not enabled:
		return original
	return box_like("hud_karte.svg", original, CARD_MARGIN)


## Band unten (passive Flaeche ohne Inhalt).
static func band_box(original: StyleBox) -> StyleBox:
	if not enabled:
		return original
	return box_like("band.svg", original, BAND_MARGIN)


## Knopf nach einem HUD-Stil (style_button, _style_tile, style_command_button) auf Kitplatten umstellen.
## kind: "button", "selected" oder "primary". Die Innenabstaende jedes Zustands bleiben die des HUD-Stils.
static func restyle_button(button: Button, kind: String) -> void:
	if not enabled or button == null:
		return
	var files: Dictionary = FILES.get(kind, FILES["button"])
	var normal: StyleBox = button.get_theme_stylebox("normal")
	for state: String in BUTTON_STATES:
		var current: StyleBox = button.get_theme_stylebox(state) if button.has_theme_stylebox_override(state) else normal
		button.add_theme_stylebox_override(state, box_like(String(files[state]), current, BUTTON_MARGIN))


## Knopf, dessen HUD-Stil nur einmal gesetzt wird (Symbolknoepfe, Funk, „Plan“, „Aufsitzen“): im Layoutlauf direkt nach der
## Stilfunktion aufrufen. Merkt sich die Stile des Besitzers (auch wenn er spaeter neu stylt), setzt an die Kitplatten und
## aus wieder die Originale. Overrides werden nur bei Aenderung gesetzt; sonst nur ein paar Vergleiche je Lauf.
static func dress_button(button: Button, kind: String) -> void:
	if button == null:
		return
	var orig: Dictionary = button.get_meta(META_ORIG, {})
	var files: Dictionary = FILES.get(kind, FILES["button"])
	for state: String in BUTTON_STATES:
		var current: StyleBox = button.get_theme_stylebox(state) if button.has_theme_stylebox_override(state) else null
		if current == null or not current.has_meta(META_KIT):
			orig[state] = current
		var original: StyleBox = orig.get(state, null)
		var target: StyleBox = original
		if enabled:
			var source: StyleBox = original if original != null else orig.get("normal", null)
			target = box_like(String(files[state]), source, BUTTON_MARGIN)
		if target == current:
			continue
		if target == null:
			button.remove_theme_stylebox_override(state)
		else:
			button.add_theme_stylebox_override(state, target)
	button.set_meta(META_ORIG, orig)


## Stufe umschalten und die Stil-Caches des HUD verwerfen, damit der naechste _update_ui alles neu setzt.
## Nur fuer Pruefer und Bildbelege, nicht im Spiel (einmaliger Gang ueber die TacticalUI, kein Hotpath).
static func set_enabled(controller: Node, on: bool) -> void:
	enabled = on
	if controller == null:
		return
	var layer: Node = controller.get_node_or_null("../TacticalUI")
	if layer == null:
		return
	var stack: Array[Node] = [layer]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for key: StringName in [&"native_a5_normal_style", &"o5d_card_style", &"native_a5_geometry_signature", &"mission_fireteam_mini_card_static_signature", &"native_a5_readable_geometry"]:
			if node.has_meta(key):
				node.remove_meta(key)
		for child: Node in node.get_children():
			stack.push_back(child)
	if "_last_fireteam_mini_cards_runtime_signature" in controller:
		controller.set("_last_fireteam_mini_cards_runtime_signature", "")
