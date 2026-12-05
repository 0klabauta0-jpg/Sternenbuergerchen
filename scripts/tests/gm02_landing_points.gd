extends RefCounted
## L2 (docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md): landing cells the GM02 approach verifiers share, read from the map
## instead of fixed coordinates. Quiet landings use the west deck gm02_pad_alpha; flak scenarios use the two sites
## tools/build_ground_mission02.py --landing-sites writes into place_presentation.air_defense_landing_sites:
##   OFFEN    "Freifeld vor Hagel": open ground in front of the battery; craft_a flying in over the battery (SE) breaks off.
##   GEDECKT  "Senke hinter dem Felskamm": behind the crest for a low approach; a normal approach lands.
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const OFFEN := "gm02_hagel_offen"
const GEDECKT := "gm02_hagel_gedeckt"
const QUIET_PAD := "gm02_pad_alpha"


static func site_cell(presentation: Dictionary, site_id: String) -> Vector2i:
	for site in Array(presentation.get("air_defense_landing_sites", [])):
		if String(site.get("id", "")) == site_id:
			return Vector2i(int(site.cell[0]), int(site.cell[1]))
	return Vector2i(-1, -1)


static func pad_cell(presentation: Dictionary, pad_id: String = QUIET_PAD) -> Vector2i:
	for pad in Array(presentation.get("pads", [])):
		if String(pad.get("id", "")) == pad_id:
			return HEX.round_axial(HEX.plane_to_axial(Vector2(float(pad.center[0]), float(pad.center[1]))))
	return Vector2i(-1, -1)
