"""Bake the hand-placed plateau rocks and short routes into regional map sources."""

import argparse
import json
from pathlib import Path

from place_aschental_reference import tile_key, write_json
from place_field_scale_regional_assets import SOLID, UNITS_PER_METER, grid_cells, plane_of, protected_cells


DIRECTIONS = ((1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1))
PLATEAU = "res://Assets/curated/felsen_20261129/tafelberg_01.glb"
# These maps had no standalone plateau inside the local encounter. Set a base
# model size and use the same multiplier on all axes as GM01's authored rocks.
PLATEAU_BASE_SCALE = 0.32 * UNITS_PER_METER
PLATEAU_MULTIPLIER = 3.0
PLATEAU_BOUNDS = (-7.281778, 7.281778, -7.168889, 7.168889)
PATCH_FIELDS = ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id",
                "height_level", "type_id", "surface_type", "edge_type", "ramp_direction"]
SITES = {
    "Ground_Mission02_128x128": {
        "fingerprint": "099add0b859c911f323ad3061872bea2f79805da3708b37603c0c90a1250f7d8",
        "history_name": "gm02_before_plateau_paths.json",
        "plateaus": ((62, 31), (76, 113)),
        # Effective runtime hulls from OutpostStructureBlocking, including access lifts.
        "runtime_reserves": ((105.0, 36.37307, 23.264, 23.264), (121.0, 36.37307, 4.984894, 6.9792),
                             (106.5, 56.29165, 13.6, 11.9136), (113.0, 76.21024, 4.984894, 6.9792)),
        "replace_scattered_rocks": True,
        "routes": (((64, 73), 0, 4, 2), ((83, 101), 2, 0, 2)),
    },
    "trade_outpost": {
        "fingerprint": "5d38a26a184a40e30fc21dc7c224079f0ce42d5071da6b49a5368e0987f8e1f0",
        "plateaus": ((-48, 66),),
        "routes": (((-24, 16), 3, 4, 2), ((-24, 26), 4, 5, 4)),
    },
    "windbruch_outpost": {
        "fingerprint": "ac0dce08f52e9f54a925b48014d4c1b2522321c3865959f8198093e04703d199",
        "plateaus": ((-48, 66),),
        "routes": (((-9, 72), 1, 0, 2), ((-33, 93), 2, 3, 2)),
    },
}


def offset(cell, direction, steps=1):
    dx, dz = DIRECTIONS[direction]
    return cell[0] + dx * steps, cell[1] + dz * steps


def available(tile):
    return (tile["walkable"] and not tile.get("object_type_id") and
            tile.get("ramp_direction", -1) == -1 and tile["surface_type"] in {"sand", "ground", "rock"})


def place_plateau(data, layout, tiles, protected, center, replace_scattered_rocks=False):
    scale = PLATEAU_BASE_SCALE * PLATEAU_MULTIPLIER
    point = plane_of(center)
    cells = grid_cells(point, tuple(m * scale for m in PLATEAU_BOUNDS), 0.0, 0.36)
    level = tiles[center]["height_level"]
    for cell in cells:
        tile = tiles[cell]
        # A reviewed large rock may replace procedural small stones under its base.
        replaceable = replace_scattered_rocks and tile.get("object_type_id") == "glut_sandstone_04"
        if cell in protected or (not available(tile) and not replaceable) or tile["height_level"] != level:
            raise ValueError(f"{data['map_name']} plateau overlaps existing terrain use at {cell}")
    for cell in sorted(cells):
        tiles[cell].update(walkable=False, blocks_los=True, cover_value=80,
                           object_height=3, object_type_id=SOLID)
    step = data["regional_height_step"] * layout["terrain_relief_scale"]
    layout["props"].append({"asset": "regional_plateau_01", "path": PLATEAU, "center": list(point),
                            "elevation": level * step, "scale": scale, "rotation_degrees": 0.0})
    return len(cells)


def cut_route(tiles, protected, start, uphill, across, rise):
    level = tiles[start]["height_level"]
    route = []
    for foot in (start, offset(start, across)):
        lane = [offset(foot, uphill, steps) for steps in range(rise + 2)]
        if any(cell in protected or not available(tiles[cell]) for cell in lane):
            raise ValueError(f"ramp overlaps existing terrain use at {foot}")
        if tiles[lane[0]]["height_level"] != level or tiles[lane[-1]]["height_level"] != level + rise:
            raise ValueError(f"ramp endpoints do not meet the old ground at {foot}")
        for step, cell in enumerate(lane[1:-1]):
            tiles[cell].update(height_level=level + step, edge_type="slope", ramp_direction=uphill)
        route.append(lane)
    return route


def revise(source, maps, references):
    data = json.loads(source.read_bytes())
    rules = SITES[source.stem]
    layout = data["place_presentation"]
    previous_layout = dict(layout, props=list(layout["props"]))
    if "regional_plateau_routes" in layout or layout.get("terrain_relief_scale") != 1.5:
        raise ValueError(f"{source} does not match the previous regional relief revision")
    tiles = {tile_key(tile): tile for tile in data["tiles"]}
    snapshot = {key: tuple(tile.get(field) for field in PATCH_FIELDS) for key, tile in tiles.items()}
    protected = protected_cells(data, layout)
    for prop in layout["props"]:
        protected |= grid_cells(prop["center"], (-2.5, 2.5, -2.5, 2.5), 0.0)
    for structure in layout["structures"]:
        width, _, depth = structure["size"]
        x, z = width / 2 + 2, depth / 2 + 2
        protected |= grid_cells(structure["center"], (-x, x, -z, z), 0.0)
    for x, z, width, depth in rules.get("runtime_reserves", ()):
        protected |= grid_cells((x, z), (-width / 2, width / 2, -depth / 2, depth / 2), 0.0, 0.65)
    counts = [place_plateau(data, layout, tiles, protected, center, rules.get("replace_scattered_rocks", False))
              for center in rules["plateaus"]]
    routes = [cut_route(tiles, protected, *route) for route in rules["routes"]]
    layout["regional_plateau_routes"] = routes
    changed = [(*key, *old) for key, old in snapshot.items()
               if old != tuple(tiles[key].get(field) for field in PATCH_FIELDS)]
    receipt = {"kind": "planet_before_plateau_paths", "map_id": data["map_name"],
               "fingerprint": rules["fingerprint"], "fields": PATCH_FIELDS, "tiles": changed,
               "presentation": previous_layout}
    write_json(maps / source.name, data)
    write_json(references / rules.get("history_name", f"{source.stem}_before_plateau_paths.json"), receipt)
    print(source.stem, "plateau footprints", counts, "ramp routes", routes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("maps", type=Path)
    parser.add_argument("references", type=Path)
    parser.add_argument("--map", choices=SITES, help="Bake only one of the source maps")
    options = parser.parse_args()
    for name in (options.map,) if options.map else SITES:
        revise(options.source / f"{name}.json", options.maps, options.references)


if __name__ == "__main__":
    main()
