"""Re-site standard landing decks on protected, shallow terrain grades."""
import argparse
import copy
import json
import math
import re
from pathlib import Path

import numpy as np

from place_field_outposts import coordinate, find_center, marker_plane, measured_bounds, patch_grade, shifted
from place_field_scale_regional_assets import (
    MAPS, OUTPOSTS, UNITS_PER_METER, grid_cells, grid_of, model_limits, plane_of, protected_cells,
)

DECK_SIZE = (13.0, 16.0)
REACH = 55.0
TILE_FIELDS = ("walkable", "blocks_los", "cover_value", "object_height", "object_type_id",
               "height_level", "type_id", "surface_type")


def keep_object(reserved, spec, bounds, *, margin=1.0):
    path = spec.get("model", spec.get("path"))
    scale = spec.get("model_scale", spec.get("scale", 1.0))
    if spec.get("field_metres"):
        scale *= UNITS_PER_METER
    yaw = math.radians(spec.get("model_rotation_y_deg", spec.get("rotation_degrees", 0.0)))
    reserved.update(grid_cells(spec["center"], model_limits(bounds[path], scale), yaw, margin))


def reserved_cells(data, bounds):
    presentation = data["place_presentation"]
    reserved = protected_cells(data, {**presentation, "pads": [
        pad for pad in presentation["pads"] if pad.get("field_craft_scale")
    ]})
    for spec in presentation["structures"] + presentation["props"]:
        keep_object(reserved, spec, bounds)
    for spec in presentation.get("cargo_lifts", []):
        reserved.update(grid_cells(spec["center"], (-1.6, 1.6, -1.6, 1.6), 0.0, 1.0))
    sites = presentation.get("outpost_field_sites", {})
    for entry in OUTPOSTS["entries"]:
        if entry["id"] not in sites:
            continue
        anchor = marker_plane(data, entry["marker_id"])
        for asset in [entry] + [extra for extra in entry.get("extras", []) if extra["kind"] == "model"]:
            layout = sites[asset["id"]]
            keep_object(reserved, {
                "model": asset["model"], "scale": layout["scale"],
                "center": [x + offset for x, offset in zip(anchor, layout["offset"])],
                "rotation_degrees": layout.get("rotation_y_deg", asset.get("rotation_y_deg", 0.0)),
            }, bounds)
    return reserved


def free_cells(tiles):
    origin = (min(q for q, _ in tiles) - 24, min(r for _, r in tiles) - 24)
    shape = (max(q for q, _ in tiles) - origin[0] + 25,
             max(r for _, r in tiles) - origin[1] + 25)
    free = np.zeros(shape, dtype=bool)
    level = np.zeros(shape, dtype=np.int16)
    for (q, r), tile in tiles.items():
        level[q - origin[0], r - origin[1]] = tile["height_level"]
        small_rock = tile.get("object_type_id") == "glut_sandstone_04"
        free[q - origin[0], r - origin[1]] = (
            tile["height_level"] in (0, 1, 2)
            and (tile.get("walkable", True) or small_rock)
            and (not tile.get("object_type_id") or small_rock)
            and tile.get("ramp_direction", -1) < 0 and tile.get("edge_type") != "slope"
            and tile.get("surface_type") not in ("water", "road")
        )
    return free, level, origin



def author(data, bounds):
    tiles = {coordinate(tile): tile for tile in data["tiles"]}
    reserved = reserved_cells(data, bounds)
    free, levels, origin = free_cells(tiles)
    width, length = DECK_SIZE
    limits = (-width / 2, width / 2, -length / 2, length / 2)
    offsets = grid_cells((0, 0), limits, 0, 1.0)
    grade_offsets = grid_cells((0, 0), limits, 0, 0.6)
    ground = np.zeros_like(levels)
    presentation = data["place_presentation"]
    if all(pad.get("field_craft_scale") for pad in presentation["pads"]):
        raise ValueError(f"{data['map_name']}: the standard pads already use field scale")
    for pad in presentation["pads"]:
        if pad.get("field_craft_scale"):
            continue
        target = grid_of(pad["center"])
        plot = None
        # Prefer a close grade with at most one step. Use a deeper grade only
        # when the existing approaches and buildings limit the nearby sites.
        for max_grade in (0, 1, 2):
            plot = find_center(free & (levels <= max_grade), ground, reserved, origin, offsets,
                               target, 25 if max_grade < 2 else REACH, 0)
            if plot is not None:
                break
        if plot is None:
            raise ValueError(f"{data['map_name']}: no level site for {pad['id']}")
        grid, _ = plot
        reserved.update(shifted(grid, offsets))
        grade = shifted(grid, grade_offsets)
        # Keep a clean native flat tile exactly as authored. Change only local
        # grade or removable small dressing in the rectangle below the deck.
        grade = {cell for cell in grade if tiles[cell]["height_level"] != 0
                 or not tiles[cell].get("walkable", True) or tiles[cell].get("blocks_los", False)
                 or tiles[cell].get("object_type_id") or tiles[cell].get("object_height", 0)}
        patch_grade(tiles, grade, 0)
        pad.update(center=[round(x, 7) for x in plane_of(grid)], size=list(DECK_SIZE), field_craft_scale=True)
        print(data["map_name"], pad["id"], target, "->", grid, "graded", len(grade))



def previous_reference(before, after, fingerprint, kind="standard_landing_decks_previous"):
    former = {coordinate(tile): tile for tile in before["tiles"]}
    current = {coordinate(tile): tile for tile in after["tiles"]}
    if former.keys() != current.keys() or before["markers"] != after["markers"]:
        raise ValueError("A landing layout must preserve the grid and mission markers")
    records = []
    for cell, old in former.items():
        new = current[cell]
        changed = {field for field in old.keys() | new.keys() if old.get(field) != new.get(field)}
        if not changed <= set(TILE_FIELDS):
            raise ValueError(f"Unsupported historic terrain delta at {cell}: {changed}")
        if changed:
            records.append([*cell, *(old.get(field) for field in TILE_FIELDS)])
    return {"kind": kind, "map_id": before["map_name"],
            "fingerprint": fingerprint, "fields": TILE_FIELDS, "tiles": records,
            "presentation": before.get("place_presentation", {})}


def write_json(path, data):
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"
    path.write_text(text, encoding="utf-8", newline="\n")


def write_gm01(path, before, adopted):
    # The editor's production map has its own JSON order and integer spellings.
    # Carry over just the authored values instead of reformatting all 9408 cells.
    result = copy.deepcopy(before)
    by_grid = {coordinate(tile): tile for tile in adopted["tiles"]}
    for tile in result["tiles"]:
        update = by_grid[coordinate(tile)]
        if tile == update:
            continue
        for field in TILE_FIELDS:
            if tile.get(field) == update.get(field):
                continue
            if field not in update:
                tile.pop(field, None)
                continue
            value = update[field]
            if field in ("cover_value", "object_height", "height_level"):
                value = int(value)
            tile[field] = value
        sorted_tile = sorted(tile.items())
        tile.clear()
        tile.update(sorted_tile)
    result.setdefault("place_presentation", {})["authored_landing_decks"] = (
        adopted["place_presentation"]["authored_landing_decks"]
    )
    if "gm01_field_installations" in adopted["place_presentation"]:
        result["place_presentation"]["gm01_field_installations"] = adopted["place_presentation"]["gm01_field_installations"]
    else:
        result["place_presentation"].pop("gm01_field_installations", None)
    if result != adopted:
        raise ValueError("GM01 adoption changed unrelated map metadata")
    path.write_text(json.dumps(result, ensure_ascii=False, indent="\t") + "\n",
                    encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bounds_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("fingerprints_log", type=Path)
    parser.add_argument("references", type=Path)
    parser.add_argument("--source", type=Path, default=Path("maps"))
    parser.add_argument("--gm01-after", type=Path,
                        help="Also write the previous Registry delta for an adopted GM01 output.")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    args.references.mkdir(parents=True, exist_ok=True)
    bounds = measured_bounds(args.bounds_log)
    fingerprints = dict(re.findall(r"^ASCHENTAL_FINGERPRINT res://maps/(\S+) ([a-f0-9]{64})$",
                                   args.fingerprints_log.read_text(encoding="utf-8-sig"), re.MULTILINE))
    for name in MAPS:
        filename = f"{name}.json"
        before = json.loads((args.source / filename).read_bytes())
        data = copy.deepcopy(before)
        author(data, bounds)
        reference = previous_reference(before, data, fingerprints[filename])
        write_json(args.references / f"{name}_before_standard_pads.json", reference)
        write_json(args.output / filename, data)
    if args.gm01_after:
        filename = "Ground_Mission01_32x32.json"
        before = json.loads((args.source / filename).read_bytes())
        data = json.loads(args.gm01_after.read_bytes())
        reference = previous_reference(before, data, fingerprints[filename])
        write_json(args.references / "Ground_Mission01_32x32_before_standard_pads.json", reference)
        write_gm01(args.output / filename, before, data)



if __name__ == "__main__":
    main()
