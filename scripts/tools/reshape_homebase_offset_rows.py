"""Speichert Hex-Karten von axialem Parallelogramm auf versetzte Zeilen (odd-r) um.

Task BASIS_KARTE_RECHTECK_2026_12_05. Jede Zeile r behaelt ihre axialen Koordinaten; nur der
q-Bereich wird je Zeile um floor(r/2) versetzt (q = Spalte - floor(r/2)). In der Ebene
(x = q + r/2) wird die Karte dadurch ein Rechteck entlang Welt-x/z, also entlang der
Gebaeudeachsen. Alle Felder im Rechteck, die es schon gab, bleiben bytegleich; Randfelder
ausserhalb fallen weg, neue Felder auf der Gegenseite liefert eine Fuellfunktion der Karte.

Wiederverwendbarer Teil (ohne Kartensonderfaelle), fuer andere Karten importierbar:
    offset_q_range(r, col_min, cols)        -> range der q-Werte einer Zeile
    middle_row_col_min(q_min, r_min, rows)  -> Spaltenstart, bei dem die mittlere Zeile ihren q-Bereich behaelt
    reshape_rows(tiles, col_min, row_min, cols, rows, fill) -> (neue Feldliste, Statistik)
    mark_offset_layout(data, col_min, row_min, cols, rows)  -> setzt grid_size und place_world.layout
    round_axial(qf, rf)                     -> Hex-Rundung (Cube), z. B. feines Feld -> grobes Feld
`fill(q, r)` gibt das neue Feld als Dictionary zurueck (grid_position, type_id, walkable, ...).

Heimatbasis-Teil (`main`): beide groben Basiskarten mit der Aussenregel des Ortsgenerators
(scripts/tools/build_playtest_20261110_places.py) und die feine Basislaufkarte
(maps/base_interior_navigation.json, 4x feiner), deren neue Felder die Begehbarkeit ihres groben
Kampagnenfeldes uebernehmen. Einmal ausfuehren; ein zweiter Aufruf erkennt das Layout und tut nichts.
"""
from pathlib import Path
import importlib.util
import json
import math

ROOT = Path(__file__).resolve().parents[2]


# --- wiederverwendbarer Zeilenversatz -------------------------------------------------------

def offset_q_range(r, col_min, cols):
    start = col_min - (r // 2)
    return range(start, start + cols)


def middle_row_col_min(q_min, r_min, rows):
    """Spaltenstart, bei dem die mittlere Zeile r_min + rows//2 ihren alten q-Bereich ab q_min behaelt."""
    return q_min + ((r_min + rows // 2) // 2)


def tile_key(tile):
    return tile["grid_position"]["x"], tile["grid_position"]["y"]


def reshape_rows(tiles, col_min, row_min, cols, rows, fill):
    old = {tile_key(t): t for t in tiles}
    result = []
    kept = added = 0
    for r in range(row_min, row_min + rows):
        for q in offset_q_range(r, col_min, cols):
            if (q, r) in old:
                result.append(old[q, r])
                kept += 1
            else:
                result.append(fill(q, r))
                added += 1
    return result, {"kept": kept, "added": added, "removed": len(old) - kept}


def mark_offset_layout(data, col_min, row_min, cols, rows):
    data["grid_size"] = {"x": cols, "y": rows}
    world = data.setdefault("place_world", {})
    world["layout"] = "odd_r_offset"
    world["offset_min"] = [col_min, row_min]
    world["offset_size"] = [cols, rows]
    world["axial_min"] = [col_min - (row_min // 2), row_min]


def is_offset_layout(data):
    return data.get("place_world", {}).get("layout") == "odd_r_offset"


def round_axial(qf, rf):
    x, z = qf, rf
    y = -x - z
    rx, ry, rz = round(x), round(y), round(z)
    dx, dy, dz = abs(rx - x), abs(ry - y), abs(rz - z)
    if dx > dy and dx > dz:
        rx = -ry - rz
    elif dy > dz:
        ry = -rx - rz
    else:
        rz = -rx - ry
    return int(rx), int(rz)


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def save_json(path, data):
    Path(path).write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")


# --- Heimatbasis ----------------------------------------------------------------------------

COARSE = ["campaign_intro_base", "homebase_frontier_exploration"]
NAV = ROOT / "maps" / "base_interior_navigation.json"
ROW_MIN, ROWS, COLS = -30, 98, 96
COL_MIN = middle_row_col_min(-30, ROW_MIN, ROWS)  # -21: Zeile r = 18 behaelt q -30..65
FINE = 4


_PLACES = None


def _places():
    """Ortsgenerator erst bei Bedarf laden, damit der wiederverwendbare Teil ohne Nebenwirkung importierbar bleibt."""
    global _PLACES
    if _PLACES is None:
        spec = importlib.util.spec_from_file_location("places", ROOT / "scripts/tools/build_playtest_20261110_places.py")
        _PLACES = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(_PLACES)
    return _PLACES


def generated_tile(name, q, r, old_width=24, old_height=20):
    """Dieselbe Aussenregel wie places.expand() fuer ein Feld ausserhalb des Kerns."""
    places = _places()
    tile = places.ground(q, r)
    distance = math.hypot(q - old_width / 2, r - old_height / 2)
    ridge = math.sin(q * .13) + math.cos(r * .17) + math.sin((q + r) * .09)
    if distance > 22 and ridge > 1.55 and places.noise(name, q, r) < .20:
        # Ohne object_scale: Modellgroessen werden zentral gefuehrt (Sitzung "Modellgroessen zentral"),
        # neue Platzierungen bekommen keine eigene Skala. Vorhandene Felder behalten ihre Werte.
        tile.update(walkable=False, blocks_los=True, object_type_id="spacekit_rock_large_a",
                    object_rotation_degrees=int(places.noise(name, q + 1, r) * 360), surface_type="rock")
    elif abs(q - 10) <= 1 or abs(r - 10) <= 1:
        tile["surface_type"] = "ground"
    return tile


def reshape_coarse(name):
    path = ROOT / "maps" / (name + ".json")
    data = load_json(path)
    if is_offset_layout(data):
        print(name, "bereits versetzte Zeilen")
        return data
    tiles, stats = reshape_rows(data["tiles"], COL_MIN, ROW_MIN, COLS, ROWS, lambda q, r: generated_tile(name, q, r))
    data["tiles"] = tiles
    mark_offset_layout(data, COL_MIN, ROW_MIN, COLS, ROWS)
    data["place_world"]["reshape"] = "BASIS_KARTE_RECHTECK_2026_12_05: Parallelogramm -> versetzte Zeilen, Bestandsfelder unveraendert"
    save_json(path, data)
    print(name, stats)
    return data


def reshape_navigation(coarse):
    nav = load_json(NAV)
    if is_offset_layout(nav):
        print("base_interior_navigation bereits versetzte Zeilen")
        return
    coarse_cells = {tile_key(t): t for t in coarse["tiles"]}

    def fill(q, r):
        tile = _places().ground(q, r)
        coarse_tile = coarse_cells.get(round_axial(q / FINE, r / FINE))
        tile["walkable"] = bool(coarse_tile and coarse_tile["walkable"])
        tile["blocks_los"] = not tile["walkable"]
        return tile

    tiles, stats = reshape_rows(nav["tiles"], COL_MIN * FINE, ROW_MIN * FINE, COLS * FINE, ROWS * FINE, fill)
    nav["tiles"] = tiles
    mark_offset_layout(nav, COL_MIN * FINE, ROW_MIN * FINE, COLS * FINE, ROWS * FINE)
    save_json(NAV, nav)
    print("base_interior_navigation", stats)


ROCK_ID = "spacekit_rock_large_a"
MAPPING = ROOT / "data" / "terrain_3d_asset_mapping.json"
FIELD_ASSET_SCALE = ROOT / "scripts" / "terrain" / "field_asset_scale.gd"
# Kampagnen-Felsformationen (HomebaseRockRules) zeigen eigene Einzelhex-Felsen, keine Plateaus.
ROCK_RULE_CELLS = {(10, -7), (12, -8), (16, -8), (9, -7), (11, -7), (11, -8), (13, -8), (15, -8), (17, -8)}


def normalize_rock_scales(name):
    """object_scale der Plateaufelder auf 1: die Plateaugroesse steht zentral in reference_mesa (model_scale_contract)."""
    path = ROOT / "maps" / (name + ".json")
    data = load_json(path)
    changed = 0
    for tile in data["tiles"]:
        if tile.get("object_type_id") == ROCK_ID and tile.get("object_scale", 1) != 1:
            tile["object_scale"] = 1
            changed += 1
    if changed:
        save_json(path, data)
    print(name, "object_scale auf 1:", changed)
    return data


def _home_units_per_meter():
    import re
    match = re.search(r"const HOME_UNITS_PER_METER := ([0-9.]+)", FIELD_ASSET_SCALE.read_text(encoding="utf-8"))
    return float(match.group(1))


def mesa_footprint_radius(q, r, units_per_meter):
    """Wie FrontierPlaceProps.mesa_footprint_radius mit seed = q*1709 + r*73 (Darstellungsweg der Heimatbasis)."""
    spec = load_json(MAPPING)["models"][ROCK_ID]["reference_mesa"]
    seed = q * 1709 + r * 73
    variation = 1.0 + float(spec.get("size_variation", 0.0)) * (((seed * 7919 + 104729) % 1000) / 500.0 - 1.0)
    return float(spec.get("footprint_m", 18.0)) * units_per_meter * variation * 0.5


def block_mesa_footprints(coarse):
    """Sperrt in der feinen Laufkarte alle Felder unter den Plateaus der Kampagnenbasis (idempotent).

    Kreis um die Plateaumitte mit dem Katalogradius; feines Feld in der Ebene wie BaseInteriorNavigation.plane_at_grid.
    """
    nav = load_json(NAV)
    units = _home_units_per_meter()
    rocks = [tile_key(t) for t in coarse["tiles"] if t.get("object_type_id") == ROCK_ID and tile_key(t) not in ROCK_RULE_CELLS]
    by_key = {tile_key(t): t for t in nav["tiles"]}
    blocked = 0
    for q, r in rocks:
        cx, cz = q + r * 0.5, r * math.sqrt(3.0) * 0.5
        radius = mesa_footprint_radius(q, r, units)
        reach = int(math.ceil(radius * FINE)) + 2
        for fr in range(r * FINE - reach, r * FINE + reach + 1):
            for fq in range(q * FINE - reach - reach // 2 - 1, q * FINE + reach + reach // 2 + 2):
                tile = by_key.get((fq, fr))
                if tile is None:
                    continue
                px, pz = (fq + fr * 0.5) / FINE, fr * math.sqrt(3.0) * 0.5 / FINE
                if (px - cx) ** 2 + (pz - cz) ** 2 > radius * radius:
                    continue
                if tile["walkable"] or not tile["blocks_los"]:
                    tile["walkable"] = False
                    tile["blocks_los"] = True
                    blocked += 1
    nav.setdefault("place_world", {})["mesa_blocking"] = {
        "source": "data/terrain_3d_asset_mapping.json:spacekit_rock_large_a.reference_mesa",
        "rocks": len(rocks), "units_per_meter": units, "shape": "circle of mesa_footprint_radius per rock cell"}
    save_json(NAV, nav)
    print("base_interior_navigation Plateau-Sperren neu:", blocked, "Plateaus:", len(rocks))


def main():
    maps = {name: reshape_coarse(name) for name in COARSE}
    reshape_navigation(maps["campaign_intro_base"])
    for name in COARSE:
        maps[name] = normalize_rock_scales(name)
    block_mesa_footprints(maps["campaign_intro_base"])


if __name__ == "__main__":
    main()
