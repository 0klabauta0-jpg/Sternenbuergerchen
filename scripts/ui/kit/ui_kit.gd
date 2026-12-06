class_name UiKit
extends RefCounted
## UI-Baukasten „Panzerplatte“ (Task docs/tasks/UI_BAUKASTEN_2026_12_06.md, Nutzerwahl A vom 06.12.2026).
## Gebaute Stahlplatte: Metallrahmen mit Fase und Schrauben (9-Slice), erhabene Knoepfe, vertiefte Felder, Lämpchen als eigene Knoten.
##
## Quelle der Formen: Assets/curated/ui_kit/panzerplatte/*.svg (erzeugt von quelle/make_svgs.py).
## Quelle des Themes: build_theme() hier; scripts/tools/build_ui_kit_theme.gd speichert es als panzerplatte_theme.tres.
## Zugriff ueber TacticalUITheme.get_kit_theme() (eine Theme-Quelle, keine zweite Architektur).
##
## Bestandsfenster setzen ihre Stile als Overrides (StyleBoxFlat), die ein Theme nicht ueberschreiben kann. apply(root, true)
## tauscht diese Overrides einmalig gegen die Kit-Fassungen und merkt sich die Originale; apply(root, false) stellt sie wieder her.
## Die Innenabstaende (content margins) der Originale bleiben dabei erhalten: Mindestgroessen und Rects aendern sich nicht.
## Nicht pro Frame rufen: einmal beim Oeffnen und nach einem Stilwechsel des Besitzers (refresh_if_active).
## Rollen: Meta "ui_kit_role" am Knoten ("window", "title", "screen", "column", "tree", "plate", "card"), sonst aus Knotentyp und Originalstil abgeleitet.

const THEME_PATH: String = "res://Assets/curated/ui_kit/panzerplatte/panzerplatte_theme.tres"
const TEX_DIR: String = "res://Assets/curated/ui_kit/panzerplatte/"
const META_ACTIVE: StringName = &"ui_kit_active"
const META_ROLE: StringName = &"ui_kit_role"
const META_ORIG: StringName = &"ui_kit_orig"
const META_APPLIED: StringName = &"ui_kit_applied"
const META_PENDING: StringName = &"ui_kit_pending"
const LAMPS_NAME: String = "KitLampen"
## Hoechstens so viele Ahnen prueft refresh_if_active (kein Baumscan).
const MAX_ANCESTORS: int = 16

const SCREEN: Color = Color("111a1d")
const TEXT: Color = UiTokens.TEXT
const TEXT_MUTED: Color = Color("a7b5b6")
const TEXT_DISABLED: Color = Color("6c7779")
const TITLE: Color = Color("e4d6b9")
const INK: Color = Color("1a1f21")
const LAMP_COLORS: Dictionary = {"gruen": Color("8be07a"), "ocker": Color("f4bf62"), "cyan": Color("7fe9ea"), "aus": Color("262b2b")}

## Typen im Theme (Variationen) und ihre Grundtypen.
const VARIATIONS: Dictionary = {
	"KitWindow": "PanelContainer", "KitScreen": "PanelContainer",
	"KitCard": "PanelContainer", "KitColumn": "PanelContainer", "KitPlate": "PanelContainer", "KitRowSelected": "PanelContainer", "KitCardSelectable": "PanelContainer", "KitCardSelected": "PanelContainer",
	"KitPrimaryButton": "Button", "KitToggleButton": "Button", "KitTab": "Button",
	"KitLampSlot": "PanelContainer", "KitLampGruen": "Panel", "KitLampOcker": "Panel", "KitLampCyan": "Panel", "KitLampAus": "Panel",
}
const BUTTON_ITEMS: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]

static var _theme: Theme = null


## Das gespeicherte Theme (panzerplatte_theme.tres); fehlt es, wird es im Speicher gebaut.
static func get_theme() -> Theme:
	if _theme == null:
		if ResourceLoader.exists(THEME_PATH):
			_theme = load(THEME_PATH) as Theme
		if _theme == null:
			_theme = build_theme()
	return _theme


static func _tex(file: String) -> Texture2D:
	return load(TEX_DIR + file) as Texture2D


## 9-Slice-Rahmen: Rand (Textur) und Innenabstand (Inhalt) getrennt.
static func _box(file: String, tex_margin: Vector4, content: Vector4, expand: Vector4 = Vector4.ZERO) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _tex(file)
	box.texture_margin_left = tex_margin.x
	box.texture_margin_top = tex_margin.y
	box.texture_margin_right = tex_margin.z
	box.texture_margin_bottom = tex_margin.w
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	box.expand_margin_left = expand.x
	box.expand_margin_top = expand.y
	box.expand_margin_right = expand.z
	box.expand_margin_bottom = expand.w
	return box


static func _lamp_box(color: Color, lit: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(5)
	box.anti_aliasing = true
	if lit:
		box.shadow_color = Color(color, 0.55)
		box.shadow_size = 4
	else:
		box.border_color = Color(0.0, 0.0, 0.0, 0.6)
		box.border_width_top = 1
	return box


## Baut das Theme aus den SVG-Rahmen. Werte hier sind die einzige Quelle; die .tres ist das gespeicherte Ergebnis.
static func build_theme() -> Theme:
	var theme := Theme.new()
	for variation: String in VARIATIONS:
		theme.set_type_variation(variation, VARIATIONS[variation])
	var pad12 := Vector4(12, 12, 12, 12)
	# Fenster: Kopfband 54 px Metall, Seiten 10, unten 12. Eckplatten 30 px -> Randfelder 34 / 60 / 34 / 34.
	theme.set_stylebox("panel", "KitWindow", _box("fenster.svg", Vector4(34, 60, 34, 34), pad12))
	var screen := StyleBoxFlat.new()
	screen.bg_color = SCREEN
	screen.content_margin_left = 12
	screen.content_margin_top = 12
	screen.content_margin_right = 12
	screen.content_margin_bottom = 12
	theme.set_stylebox("panel", "KitScreen", screen)
	theme.set_stylebox("panel", "KitCard", _box("karte.svg", Vector4(10, 10, 10, 10), pad12))
	theme.set_stylebox("panel", "KitCardSelectable", _box("karte_waehlbar.svg", Vector4(10, 10, 10, 10), pad12))
	theme.set_stylebox("panel", "KitCardSelected", _box("karte_gewaehlt.svg", Vector4(10, 14, 14, 10), pad12))
	# Spalte ueber einer Karte (Sternkarte): durchscheinende Platte mit Stahlkante, die Sterne bleiben sichtbar.
	theme.set_stylebox("panel", "KitColumn", _box("spalte.svg", Vector4(10, 10, 10, 10), pad12))
	theme.set_stylebox("panel", "KitPlate", _box("tafel.svg", Vector4(10, 10, 10, 10), pad12))
	theme.set_stylebox("panel", "KitRowSelected", _box("zeile_gewaehlt.svg", Vector4(10, 9, 8, 9), Vector4(4, 0, 4, 0)))
	# Knoepfe: erhabene Platte; "pressed" ist der Druck, die Umschaltvariante zeigt "aktiv" mit Leuchtstreifen.
	var btn_tex := Vector4(8, 8, 8, 8)
	var btn_pad := Vector4(12, 4, 12, 4)
	var focus := _box("fokus.svg", Vector4(9, 9, 9, 9), Vector4.ZERO, Vector4(4, 4, 4, 4))
	focus.draw_center = false
	theme.set_stylebox("normal", "Button", _box("knopf_normal.svg", btn_tex, btn_pad))
	theme.set_stylebox("hover", "Button", _box("knopf_hover.svg", btn_tex, btn_pad))
	theme.set_stylebox("pressed", "Button", _box("knopf_gedrueckt.svg", btn_tex, btn_pad))
	theme.set_stylebox("hover_pressed", "Button", _box("knopf_gedrueckt.svg", btn_tex, btn_pad))
	theme.set_stylebox("disabled", "Button", _box("knopf_gesperrt.svg", btn_tex, btn_pad))
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", TEXT)
	theme.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", TEXT_DISABLED)
	theme.set_stylebox("normal", "KitPrimaryButton", _box("knopf_haupt.svg", btn_tex, btn_pad))
	theme.set_stylebox("hover", "KitPrimaryButton", _box("knopf_haupt_hover.svg", btn_tex, btn_pad))
	theme.set_stylebox("pressed", "KitPrimaryButton", _box("knopf_haupt_gedrueckt.svg", btn_tex, btn_pad))
	theme.set_stylebox("hover_pressed", "KitPrimaryButton", _box("knopf_haupt_gedrueckt.svg", btn_tex, btn_pad))
	theme.set_stylebox("disabled", "KitPrimaryButton", _box("knopf_haupt_gesperrt.svg", btn_tex, btn_pad))
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(color_name, "KitPrimaryButton", INK)
	theme.set_color("font_disabled_color", "KitPrimaryButton", Color("8a7a5c"))
	var toggle_tex := Vector4(14, 10, 8, 10)
	theme.set_stylebox("pressed", "KitToggleButton", _box("knopf_aktiv.svg", toggle_tex, btn_pad))
	theme.set_stylebox("hover_pressed", "KitToggleButton", _box("knopf_aktiv_hover.svg", toggle_tex, btn_pad))
	theme.set_stylebox("normal", "KitTab", _box("reiter.svg", Vector4(8, 8, 8, 4), btn_pad))
	theme.set_stylebox("hover", "KitTab", _box("reiter_hover.svg", Vector4(8, 8, 8, 4), btn_pad))
	theme.set_stylebox("pressed", "KitTab", _box("reiter_gewaehlt.svg", Vector4(8, 8, 14, 4), btn_pad))
	theme.set_stylebox("hover_pressed", "KitTab", _box("reiter_gewaehlt.svg", Vector4(8, 8, 14, 4), btn_pad))
	theme.set_color("font_color", "KitTab", TEXT_MUTED)
	theme.set_color("font_pressed_color", "KitTab", TEXT)
	theme.set_color("font_hover_pressed_color", "KitTab", TEXT)
	# Eingabefeld und Fortschritt: vertieft.
	var field_pad := Vector4(8, 4, 8, 4)
	theme.set_stylebox("normal", "LineEdit", _box("feld.svg", Vector4(4, 4, 4, 4), field_pad))
	theme.set_stylebox("focus", "LineEdit", _box("feld_fokus.svg", Vector4(4, 4, 4, 6), field_pad))
	theme.set_stylebox("read_only", "LineEdit", _box("feld.svg", Vector4(4, 4, 4, 4), field_pad))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("caret_color", "LineEdit", Color("55dbdc"))
	theme.set_stylebox("background", "ProgressBar", _box("balken_grund.svg", Vector4(2, 3, 2, 2), Vector4.ZERO))
	theme.set_stylebox("fill", "ProgressBar", _box("balken_fuellung.svg", Vector4(2, 3, 2, 3), Vector4.ZERO))
	theme.set_stylebox("panel", "TooltipPanel", _box("tooltip.svg", Vector4(8, 8, 8, 8), Vector4(14, 10, 14, 10)))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_stylebox("separator", "HSeparator", _box("trennlinie.svg", Vector4(0, 1, 0, 1), Vector4.ZERO))
	theme.set_constant("separation", "HSeparator", 6)
	theme.set_color("font_color", "Label", TEXT)
	# Lämpchen: eigene Knoten (Panel mit Variation), einzeln schalt- und animierbar ueber Variation oder modulate.
	var slot := StyleBoxFlat.new()
	slot.bg_color = Color("0b1113")
	slot.border_color = Color(TITLE, 0.22)
	slot.set_border_width_all(1)
	slot.set_corner_radius_all(3)
	slot.content_margin_left = 8
	slot.content_margin_right = 8
	slot.content_margin_top = 6
	slot.content_margin_bottom = 6
	theme.set_stylebox("panel", "KitLampSlot", slot)
	theme.set_stylebox("panel", "KitLampGruen", _lamp_box(LAMP_COLORS.gruen, true))
	theme.set_stylebox("panel", "KitLampOcker", _lamp_box(LAMP_COLORS.ocker, true))
	theme.set_stylebox("panel", "KitLampCyan", _lamp_box(LAMP_COLORS.cyan, true))
	theme.set_stylebox("panel", "KitLampAus", _lamp_box(LAMP_COLORS.aus, false))
	return theme


# ------------------------------------------------------------------ Bestandsfenster umkleiden

## Kit an root und allen Nachfahren an- (true) oder ablegen (false). Einmalig, nicht pro Frame.
static func apply(root: Control, enabled: bool) -> void:
	_walk(root, enabled)
	if root == null:
		return
	if enabled:
		root.set_meta(META_ACTIVE, true)
	elif root.has_meta(META_ACTIVE):
		root.remove_meta(META_ACTIVE)


## Teilbaum umkleiden (an) oder zurueckkleiden (aus), ohne die Aktiv-Marke zu setzen.
static func _walk(root: Control, enabled: bool) -> void:
	if root == null:
		return
	var theme: Theme = get_theme() if enabled else null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var control := node as Control
		if control != null:
			if enabled:
				_skin(control, theme)
			elif control.has_meta(META_ORIG):
				_unskin(control)
		for child: Node in node.get_children():
			stack.push_back(child)


## Der Besitzer hat Stile neu gesetzt (z. B. Kartenauswahl): nur wenn ein Ahne das Kit traegt, node erneut umkleiden.
static func refresh_if_active(node: Control) -> void:
	if is_active(node):
		_walk(node, true)


## Neu gebaute Knoten unter root ebenfalls umkleiden. Ein einziger Verteiler haengt an SceneTree.node_added, und zwar nur,
## solange mindestens ein Kit-Root beobachtet wird (offenes Kitfenster, sichtbare Sternkarte); sonst kostet es nichts.
## Erste Pruefung O(1): Nicht-Controls (Kartenstuecke, Figuren, Effekte einer Mission) fallen sofort heraus. Fuer Controls
## folgt ein Ahnen-Test gegen die kleine Root-Menge; ein Treffer kleidet root einmal gesammelt (deferred) nach.
## Theme-Vererbung reicht hier nicht, weil die Besitzer eigene Stil-Overrides setzen, die jedes Theme schlagen.
static var _watched: Dictionary = {}  # instance_id -> WeakRef auf den Root
static var _dispatcher: Callable = Callable()
## Messwerte (Task-Datei, Abschnitt Kosten): Aufrufe, davon Controls, Nachkleidungen, Zeit im Verteiler in Mikrosekunden.
static var stats: Dictionary = {"calls": 0, "controls": 0, "rewalks": 0, "usec": 0}


static func watch(root: Control) -> void:
	if root == null or not root.is_inside_tree():
		return
	_watched[root.get_instance_id()] = weakref(root)
	var tree: SceneTree = root.get_tree()
	if not _dispatcher.is_valid():
		_dispatcher = _on_node_added
	if not tree.node_added.is_connected(_dispatcher):
		tree.node_added.connect(_dispatcher)


## Nachkleiden beenden (Fenster geschlossen, Karte verborgen). Der letzte Root trennt den Verteiler vom Baum.
static func unwatch(root: Control) -> void:
	if root == null:
		return
	_watched.erase(root.get_instance_id())
	if root.has_meta(META_PENDING):
		root.remove_meta(META_PENDING)
	if _watched.is_empty():
		_disconnect_dispatcher()


static func is_watching(root: Control) -> bool:
	return root != null and _watched.has(root.get_instance_id())


static func dispatcher_connected() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and _dispatcher.is_valid() and tree.node_added.is_connected(_dispatcher)


static func _disconnect_dispatcher() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and _dispatcher.is_valid() and tree.node_added.is_connected(_dispatcher):
		tree.node_added.disconnect(_dispatcher)


static func _on_node_added(node: Node) -> void:
	var started: int = Time.get_ticks_usec()
	stats.calls += 1
	if node is Control:
		stats.controls += 1
		for id: int in _watched.keys():
			var host := (_watched[id] as WeakRef).get_ref() as Control
			if host == null:
				_watched.erase(id)
				continue
			if bool(host.get_meta(META_PENDING, false)) or not host.is_ancestor_of(node) or not is_active(host):
				continue
			host.set_meta(META_PENDING, true)
			_rewalk.call_deferred(_watched[id])
		if _watched.is_empty():
			_disconnect_dispatcher()
	stats.usec += Time.get_ticks_usec() - started


static func _rewalk(host_ref: WeakRef) -> void:
	var host := host_ref.get_ref() as Control
	if host == null:
		return
	host.remove_meta(META_PENDING)
	stats.rewalks += 1
	if is_active(host):
		_walk(host, true)


static func is_active(node: Node) -> bool:
	var current: Node = node
	for _i: int in MAX_ANCESTORS:
		if current == null:
			return false
		if bool(current.get_meta(META_ACTIVE, false)):
			return true
		current = current.get_parent()
	return false


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.04


static func _role(control: Control) -> String:
	var role: String = String(control.get_meta(META_ROLE, ""))
	if not role.is_empty():
		return role
	if control is UiTerminalPanel:
		return "screen"
	if control is Button:
		var parent: Node = control.get_parent()
		if parent != null and parent.name == "TerminalTabs":
			return "tab"
		var normal := _original_box(control, "normal") as StyleBoxFlat
		if normal != null and _near(normal.bg_color, UiTokens.AMBER) and normal.bg_color.a > 0.5:
			return "primary"
		return "button"
	if control is PanelContainer and control.get_parent() is GridContainer:
		return "card"
	if control is LineEdit:
		return "field"
	if control is ProgressBar:
		return "bar"
	if control is Label:
		return "label"
	if control is TextureRect:
		return "icon"
	return ""


## Originalstil eines Eintrags: gemerktes Original, sonst der aktuelle Override (null = kein Override).
static func _original_box(control: Control, item: String) -> StyleBox:
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	var applied: Dictionary = control.get_meta(META_APPLIED, {})
	var key: String = "sb:" + item
	if not control.has_theme_stylebox_override(item):
		return orig.get(key, null) as StyleBox
	var current: StyleBox = control.get_theme_stylebox(item)
	if applied.get(key) == current:
		return orig.get(key, null) as StyleBox
	return current


## Override item durch kit ersetzen (Innenabstand vom Original), Original merken. Bereits angewandt -> nichts.
static func _set_box(control, item: String, kit: StyleBox) -> void:  # control: Control oder Window (Dialog)
	if kit == null:
		return
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	var applied: Dictionary = control.get_meta(META_APPLIED, {})
	var key: String = "sb:" + item
	var current: StyleBox = control.get_theme_stylebox(item) if control.has_theme_stylebox_override(item) else null
	if current != null and applied.get(key) == current:
		return
	orig[key] = current
	var box: StyleBox = kit.duplicate()
	# Innenabstaende vom Original: eigener Override, sonst der Stil aus dem geerbten Theme (OptionButton, SpinBox usw.).
	var source: StyleBox = current if current != null else control.get_theme_stylebox(item)
	if source != null:
		box.content_margin_left = source.get_margin(SIDE_LEFT)
		box.content_margin_top = source.get_margin(SIDE_TOP)
		box.content_margin_right = source.get_margin(SIDE_RIGHT)
		box.content_margin_bottom = source.get_margin(SIDE_BOTTOM)
	control.add_theme_stylebox_override(item, box)
	applied[key] = box
	control.set_meta(META_ORIG, orig)
	control.set_meta(META_APPLIED, applied)


static func _set_color(control, item: String, color: Color) -> void:
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	var applied: Dictionary = control.get_meta(META_APPLIED, {})
	var key: String = "c:" + item
	var current: Variant = control.get_theme_color(item) if control.has_theme_color_override(item) else null
	if current != null and applied.has(key) and Color(current) == Color(applied[key]):
		return
	orig[key] = current
	control.add_theme_color_override(item, color)
	applied[key] = color
	control.set_meta(META_ORIG, orig)
	control.set_meta(META_APPLIED, applied)


static func _set_modulate(control: Control, color: Color) -> void:
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	var applied: Dictionary = control.get_meta(META_APPLIED, {})
	if applied.has("m:modulate") and control.modulate == Color(applied["m:modulate"]):
		return
	orig["m:modulate"] = control.modulate
	control.modulate = color
	applied["m:modulate"] = color
	control.set_meta(META_ORIG, orig)
	control.set_meta(META_APPLIED, applied)


## Gruene Terminalschrift auf Kitfarben: voll -> TEXT, gedaempft -> TEXT_MUTED, gesperrt -> TEXT_DISABLED.
static func _text_for(color: Color) -> Color:
	if color.a >= 0.95:
		return TEXT
	if color.a >= 0.7:
		return TEXT_MUTED
	return TEXT_DISABLED


static func _recolor_terminal_text(control: Control, items: Array) -> void:
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	for item: String in items:
		var source: Variant = orig.get("c:" + item, null) if orig.has("c:" + item) else (control.get_theme_color(item) if control.has_theme_color_override(item) else null)
		if source != null and _near(Color(source), UiTokens.TERMINAL_TEXT):
			_set_color(control, item, _text_for(Color(source)))


static func _skin(control: Control, theme: Theme) -> void:
	match _role(control):
		"window":
			_set_box(control, "panel", theme.get_stylebox("panel", "KitWindow"))
		"title":
			_set_color(control, "font_color", TITLE)
		"screen":
			_set_box(control, "panel", theme.get_stylebox("panel", "KitScreen"))
			_recolor_terminal_text(control, ["font_color"])
		"card":
			var original := _original_box(control, "panel") as StyleBoxFlat
			var variant: String = "KitCard"
			if original != null and original.border_width_left >= 2:
				variant = "KitCardSelected"
			elif original != null and original.border_width_left == 1:
				variant = "KitCardSelectable"
			_set_box(control, "panel", theme.get_stylebox("panel", variant))
		"column":
			_set_box(control, "panel", theme.get_stylebox("panel", "KitColumn"))
		"plate":
			# Deckende Tafel ohne Kopfband (z. B. Polisa-Menue und -Laden ueber der 3D-Station).
			_set_box(control, "panel", theme.get_stylebox("panel", "KitPlate"))
		"tree":
			# Baum als Spalte; gewaehlte Zeile mit Ockerkante und Marke im linken Band.
			_set_box(control, "panel", theme.get_stylebox("panel", "KitColumn"))
			for item: String in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
				if control.has_theme_stylebox_override(item):
					_set_box(control, item, theme.get_stylebox("panel", "KitRowSelected"))
		"button", "primary", "tab":
			var type_name: String = {"button": "Button", "primary": "KitPrimaryButton", "tab": "KitTab"}[_role(control)]
			# Umschaltknoepfe (Filter-Chips): eingeschaltet die Platte mit Leuchtstreifen statt des Drucks.
			var toggle: bool = type_name == "Button" and (control as Button).toggle_mode
			for item: String in BUTTON_ITEMS:
				if item == "focus" or control.has_theme_stylebox_override(item) or theme.has_stylebox(item, type_name):
					var kit: StyleBox = theme.get_stylebox(item, type_name) if theme.has_stylebox(item, type_name) else theme.get_stylebox(item, "Button")
					if toggle and theme.has_stylebox(item, "KitToggleButton"):
						kit = theme.get_stylebox(item, "KitToggleButton")
					_set_box(control, item, kit)
			for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
				var kit_color: Color = theme.get_color(color_name, type_name) if theme.has_color(color_name, type_name) else theme.get_color(color_name, "Button")
				if toggle and color_name in ["font_color", "font_hover_color"]:
					kit_color = TEXT_MUTED
				if control.has_theme_color_override(color_name) or control.has_meta(META_ORIG):
					_set_color(control, color_name, kit_color)
		"field":
			for item: String in ["normal", "focus", "read_only"]:
				_set_box(control, item, theme.get_stylebox(item, "LineEdit"))
			_recolor_terminal_text(control, ["font_color", "caret_color"])
		"bar":
			_set_box(control, "background", theme.get_stylebox("background", "ProgressBar"))
			_set_box(control, "fill", theme.get_stylebox("fill", "ProgressBar"))
		"label":
			_recolor_terminal_text(control, ["font_color"])
		"icon":
			var orig: Dictionary = control.get_meta(META_ORIG, {})
			var base: Color = Color(orig["m:modulate"]) if orig.has("m:modulate") else control.modulate
			if _near(base, UiTokens.TERMINAL_TEXT):
				_set_modulate(control, Color(TEXT_MUTED, base.a))


static func _unskin(control) -> void:
	var orig: Dictionary = control.get_meta(META_ORIG, {})
	for key: String in orig:
		var item: String = key.get_slice(":", 1)
		var value: Variant = orig[key]
		if key.begins_with("sb:"):
			if value == null:
				control.remove_theme_stylebox_override(item)
			else:
				control.add_theme_stylebox_override(item, value as StyleBox)
		elif key.begins_with("c:"):
			if value == null:
				control.remove_theme_color_override(item)
			else:
				control.add_theme_color_override(item, Color(value))
		elif key == "m:modulate":
			control.modulate = Color(value)
	control.remove_meta(META_ORIG)
	if control.has_meta(META_APPLIED):
		control.remove_meta(META_APPLIED)


# ------------------------------------------------------------------ Dialoge

## Dialogfenster (AcceptDialog/ConfirmationDialog) in die Panzerplatte kleiden oder zurueck. Fenster sind keine Controls,
## darum eigener Weg: Inhaltsflaeche und eingebetteter Rahmen als deckende Tafel (Innenabstaende vom Original, Groesse
## bleibt), Titel in Titelfarbe, OK-Knopf als Hauptknopf, Abbrechen und Zusatzknoepfe als Metallplatte, eigener Inhalt
## ueber apply(). Die Knopfleiste ist ein interner Kindknoten und wird darum einzeln gekleidet.
static func apply_dialog(dialog: AcceptDialog, enabled: bool) -> void:
	if dialog == null:
		return
	if enabled:
		var theme: Theme = get_theme()
		var plate: StyleBox = theme.get_stylebox("panel", "KitPlate")
		for item: String in ["panel", "embedded_border", "embedded_unfocused_border"]:
			_set_box(dialog, item, plate)
		for item: String in ["title_color"]:
			_set_color(dialog, item, TITLE)
		dialog.set_meta(META_ACTIVE, true)
	else:
		if dialog.has_meta(META_ORIG):
			_unskin(dialog)
		if dialog.has_meta(META_ACTIVE):
			dialog.remove_meta(META_ACTIVE)
	var ok: Button = dialog.get_ok_button()
	for node: Node in ok.get_parent().get_children():
		var button := node as Button
		if button == null:
			continue
		if enabled:
			button.set_meta(META_ROLE, "primary" if button == ok else "button")
		_walk(button, enabled)
	for child: Node in dialog.get_children():
		if child is Control:
			apply(child as Control, enabled)


# ------------------------------------------------------------------ Lämpchen

## Lämpchenleiste (eigene Knoten) in parent einsetzen, vor before (falls angegeben). states: "gruen", "ocker", "cyan", "aus".
## Jedes Lämpchen ist ein Panel mit theme_type_variation KitLamp<Farbe>; Zustand wechseln = set_lamp().
static func add_lamps(parent: Control, before: Control, states: Array) -> PanelContainer:
	var existing := parent.get_node_or_null(LAMPS_NAME) as PanelContainer
	if existing != null:
		return existing
	var slot := PanelContainer.new()
	slot.name = LAMPS_NAME
	slot.theme = get_theme()
	slot.theme_type_variation = &"KitLampSlot"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.name = "Reihe"
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(row)
	for index: int in states.size():
		var lamp := Panel.new()
		lamp.name = "Lampe%d" % index
		lamp.custom_minimum_size = Vector2(8, 8)
		lamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lamp)
		set_lamp(lamp, String(states[index]))
	parent.add_child(slot)
	if before != null and before.get_parent() == parent:
		parent.move_child(slot, before.get_index())
	return slot


static func set_lamp(lamp: Panel, state: String) -> void:
	lamp.theme_type_variation = StringName("KitLamp" + state.capitalize())
	lamp.set_meta(&"ui_kit_lamp", state)


static func remove_lamps(parent: Control) -> void:
	var existing: Node = parent.get_node_or_null(LAMPS_NAME)
	if existing != null:
		parent.remove_child(existing)
		existing.queue_free()
