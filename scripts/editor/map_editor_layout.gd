extends RefCounted
## Reine Rechnung fuer die Aufteilung des Karten-Editors (logische Pixel, wie root.content_scale_size).
## Oben Kopfzeile und Werkzeugleiste, links die Leiste und ein Fenster, rechts das Eigenschaftsfeld,
## unten die Statuszeile. Dazwischen bleibt die Karte frei.

const TOP_BAR_HEIGHT: float = 40.0
const TOOL_BAR_HEIGHT: float = 48.0
const STATUS_BAR_HEIGHT: float = 26.0
const GAP: float = 6.0
const TOP_GAP: float = 4.0
const WIDE_BREAKPOINT: float = 1600.0
const WINDOW_WIDTH_WIDE: float = 400.0
const WINDOW_WIDTH_NARROW: float = 340.0
const OBJECT_WIDTH_WIDE: float = 320.0
const OBJECT_WIDTH_NARROW: float = 280.0
const RAIL_WIDTH_COLLAPSED: float = 52.0
const RAIL_WIDTH_EXPANDED: float = 176.0
const MIN_MAP_WIDTH_WIDE: float = 1000.0
const MIN_MAP_WIDTH_NARROW: float = 540.0


static func default_rail_collapsed(view_width: float) -> bool:
	return view_width < WIDE_BREAKPOINT


static func window_width(view_width: float) -> float:
	return WINDOW_WIDTH_WIDE if view_width >= WIDE_BREAKPOINT else WINDOW_WIDTH_NARROW


static func object_width(view_width: float) -> float:
	return OBJECT_WIDTH_WIDE if view_width >= WIDE_BREAKPOINT else OBJECT_WIDTH_NARROW


static func min_map_width(view_width: float) -> float:
	return MIN_MAP_WIDTH_WIDE if view_width >= WIDE_BREAKPOINT else MIN_MAP_WIDTH_NARROW


## Liefert Rect2 fuer: top_bar, tool_bar, rail, window, object_panel, status_bar, map.
## "window" hat Groesse 0, wenn window_open false ist.
static func compute(view: Vector2, rail_width: float, window_open: bool) -> Dictionary:
	var width: float = maxf(view.x, 1.0)
	var height: float = maxf(view.y, 1.0)
	var top_bar := Rect2(0.0, 0.0, width, TOP_BAR_HEIGHT)
	var tool_bar := Rect2(0.0, TOP_BAR_HEIGHT + TOP_GAP, width, TOOL_BAR_HEIGHT)
	var status_bar := Rect2(0.0, maxf(height - STATUS_BAR_HEIGHT, 0.0), width, minf(STATUS_BAR_HEIGHT, height))
	var content_top: float = tool_bar.end.y + TOP_GAP
	var content_height: float = maxf(status_bar.position.y - content_top, 0.0)
	var rail := Rect2(0.0, content_top, rail_width, content_height)
	var object_w: float = object_width(width)
	var object_panel := Rect2(width - object_w, content_top, object_w, content_height)
	var window := Rect2(rail.end.x + GAP, content_top, 0.0, content_height)
	if window_open:
		var wanted: float = window_width(width)
		# Reicht der Platz nicht, schrumpft das Fenster, aber nie unter 240.
		var room: float = object_panel.position.x - GAP - window.position.x - GAP - min_map_width(width)
		window.size.x = clampf(wanted, minf(240.0, wanted), maxf(minf(wanted, room), minf(240.0, wanted)))
	var map_left: float = window.end.x + GAP if window_open else rail.end.x + GAP
	var map_right: float = object_panel.position.x - GAP
	var map := Rect2(map_left, content_top, maxf(map_right - map_left, 0.0), content_height)
	return {
		"top_bar": top_bar,
		"tool_bar": tool_bar,
		"rail": rail,
		"window": window,
		"object_panel": object_panel,
		"status_bar": status_bar,
		"map": map,
	}
