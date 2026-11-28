extends RefCounted
## Einfache Linienzeichen (24 x 24) fuer die Werkzeugleiste und die Leiste des Karten-Editors.
## Wie in homebase_navigation_icons.gd steht der SVG-Text im Skript und wird zur Laufzeit gerastert, damit kein
## Import-Schritt noetig ist. Einklappen/Ausklappen kommen aus HomebaseNavigationIcons.
const NAV_ICONS = preload("res://scripts/ui/homebase_navigation_icons.gd")
const ICON_SIZE: int = 24
const SVG_HEAD := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#f4f2e9" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
const SVG_BODIES := {
	# Setzen: Raute mit Plus
	"setzen": '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z"/><path d="M12 9v6M9 12h6" stroke="#edbb6c"/>',
	# Auswaehlen: Zeiger
	"auswaehlen": '<path d="M6 3l12 8-5.2 1.3L16 19l-2.6 1.2-3.2-6.4L6 17z"/>',
	# Drehen: Kreispfeil
	"drehen": '<path d="M19 12a7 7 0 1 1-2.2-5.1"/><path d="M19 4v4h-4" stroke="#edbb6c"/>',
	# Loeschen: Kreuz
	"loeschen": '<path d="M6 6l12 12M18 6L6 18" stroke="#edbb6c"/><rect x="3" y="3" width="18" height="18" rx="2"/>',
	# Boden: Raster
	"boden": '<path d="M12 4l8 4-8 4-8-4z"/><path d="M4 12l8 4 8-4" stroke="#edbb6c"/><path d="M4 16l8 4 8-4"/>',
	# Hoehe: Stufen
	"hoehe": '<path d="M3 20h6v-5h5v-5h7"/><path d="M12 5l3-2 3 2" stroke="#edbb6c"/>',
	# Bauteile: Kisten
	"bauteile": '<path d="M3 8l9-4 9 4v9l-9 4-9-4z"/><path d="M3 8l9 4 9-4" stroke="#edbb6c"/><path d="M12 12v9"/>',
	# Karte: gefaltete Karte
	"karte": '<path d="M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2z"/><path d="M9 4v14M15 6v14" stroke="#edbb6c"/>',
	# Marker: Fahne
	"marker": '<path d="M6 21V4"/><path d="M6 4h12l-3 4 3 4H6" stroke="#edbb6c"/>',
	# Auftrag: Blatt mit Haken
	"auftrag": '<rect x="5" y="3" width="14" height="18" rx="1.5"/><path d="M8.5 9l2 2 3.5-4" stroke="#edbb6c"/><path d="M8.5 15h7"/>',
	# Pruefen: Haken im Kreis
	"pruefen": '<circle cx="12" cy="12" r="9"/><path d="M7.5 12.5l3 3 6-7" stroke="#edbb6c"/>',
	# Rueckgaengig / Wiederholen
	"rueckgaengig": '<path d="M9 7L4 12l5 5"/><path d="M4 12h10a6 6 0 0 1 0 12" stroke="#edbb6c"/>',
	"wiederholen": '<path d="M15 7l5 5-5 5"/><path d="M20 12H10a6 6 0 0 0 0 12" stroke="#edbb6c"/>',
}
static var _cache: Dictionary = {}


## Setzt das Zeichen auf einen Knopf und begrenzt es auf 24 Pixel.
static func apply_icon(button: Button, id: String) -> void:
	if button == null:
		return
	button.icon = get_icon(id)
	button.add_theme_constant_override("icon_max_width", ICON_SIZE)
	button.expand_icon = false


static func has_icon(id: String) -> bool:
	return SVG_BODIES.has(id) or id == "nav_collapse" or id == "nav_expand"


static func get_icon(id: String) -> Texture2D:
	if id == "nav_collapse" or id == "nav_expand":
		return NAV_ICONS.get_icon(id)
	if not SVG_BODIES.has(id):
		return null
	if not _cache.has(id):
		var image := Image.new()
		if image.load_svg_from_string(SVG_HEAD + String(SVG_BODIES[id]) + "</svg>", 2.0) != OK:
			return null
		_cache[id] = ImageTexture.create_from_image(image)
	return _cache[id]
