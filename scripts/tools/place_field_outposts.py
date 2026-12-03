"""Set outpost buildings, equipment and pads on separate play-scale plots."""
import argparse
import collections
import copy
import json
import math
from pathlib import Path

import numpy as np

from place_field_scale_regional_assets import (
    OUTPOSTS, UNITS_PER_METER, grid_cells, grid_of, model_limits, plane_of, protected_cells,
)

# A building axis can be rotated independently of the pads and shared scenario anchors.
MAIN_SITES = {
    "muellers_farm": ((-42, 14), 90),
    "shady_lab": ((84, 42), 0),
    "relay_ridge": ((88, 47), 180),
    "templanon": ((-9, 111), -90),
}
HEIGHT_LIMIT = 2


def marker_plane(data, marker_id):
    point = data["markers"][marker_id]
    x = (point["x"] - data["grid_origin"]["x"]) / data["tile_size"]["half_width"]
    y = (point["y"] - data["grid_origin"]["y"]) / data["tile_size"]["half_height"]
    return (y + x) * 0.5, (y - x) * 0.5


def measured_bounds(log):
    result = {}
    for line in log.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("MODEL "):
            entry = json.loads(line[6:])
            result[entry["path"]] = entry
    return result


def coordinate(tile):
    return int(tile["grid_position"]["x"]), int(tile["grid_position"]["y"])


def pos_records(data, bounds):
    presentation = data["place_presentation"]
    reserved = protected_cells(data, presentation)
    for spec in presentation["structures"] + presentation["props"]:
        model = spec.get("model", spec.get("path"))
        angle = math.radians(spec.get("model_rotation_y_deg", spec.get("rotation_degrees", 0)))
        scale = spec.get("model_scale", spec.get("scale", 1.0))
        reserved.update(grid_cells(spec["center"], model_limits(bounds[model], scale), angle, 1.15))
    return reserved


def available(tile, reserved):
    return (coordinate(tile) not in reserved
            and tile.get("surface_type") not in ("water", "road")
            and tile.get("object_type_id", "") in ("", "glut_sandstone_04")
            and tile.get("type_id") in ("ground_flat", "glut_sandstone_04")
            and tile.get("ramp_direction", -1) < 0
            and (tile.get("walkable", True) or tile.get("object_type_id") == "glut_sandstone_04"
                 or tile.get("type_id") == "glut_sandstone_04"))


def shifted(grid, offsets):
    return {(grid[0] + q, grid[1] + r) for q, r in offsets}


def patch_grade(tiles, floor, level):
    for grid in floor:
        tile = tiles[grid]
        tile.update(height_level=level, surface_type="ground", type_id="ground_flat",
                    walkable=True, blocks_los=False, cover_value=0, object_height=0)
        tile.pop("object_type_id", None)


def find_center(free, levels, reserved, origin, offsets, target, reach, height=None):
    """Erode candidate masks by the full rotated placement envelope."""
    focus = plane_of(target)
    qs, rs = np.indices(free.shape)
    zs = (rs + origin[1]) * math.sqrt(3) / 2
    xs = qs + origin[0] + (rs + origin[1]) / 2
    distance2 = (zs - focus[1]) ** 2 + (xs - focus[0]) ** 2
    masks = free.copy()
    for q, r in reserved:
        i, j = q - origin[0], r - origin[1]
        if 0 <= i < masks.shape[0] and 0 <= j < masks.shape[1]:
            masks[i, j] = False
    best = None
    for level in ([height] if height is not None else sorted(set(levels[free]))):
        lower = 0 if height is not None else HEIGHT_LIMIT
        eligible = masks & (levels >= level - lower) & (levels <= level + lower)
        positions = eligible & (distance2 <= reach * reach) & (levels == level)
        for dq, dr in offsets:
            positions &= np.roll(eligible, (-dq, -dr), axis=(0, 1))
            if not positions.any():
                break
        if not positions.any():
            continue
        ranked = np.where(positions, distance2, np.inf)
        q, r = np.unravel_index(ranked.argmin(), ranked.shape)
        grid = (int(q) + origin[0], int(r) + origin[1])
        candidate = float(ranked[q, r]), grid, int(level)
        if best is None or candidate < best:
            best = candidate
    if best is None:
        return None
    return best[1:]


def author(data, entries, bounds):
    tiles = {coordinate(t): t for t in data["tiles"]}
    reserved = pos_records(data, bounds)
    pad = 32
    origin = (min(q for q, _ in tiles) - pad, min(r for _, r in tiles) - pad)
    shape = (max(q for q, _ in tiles) - origin[0] + pad + 1,
             max(r for _, r in tiles) - origin[1] + pad + 1)
    free = np.zeros(shape, dtype=bool)
    levels = np.full(shape, -99, dtype=np.int16)
    for (q, r), tile in tiles.items():
        i, j = q - origin[0], r - origin[1]
        free[i, j] = available(tile, reserved)
        levels[i, j] = tile["height_level"]
    layout = {}
    for entry in entries:
        name = entry["id"]
        anchor = marker_plane(data, entry["marker_id"])
        old_plot = grid_of(tuple(a + b for a, b in zip(anchor, entry["offset"])))
        scale = 13.6 if name == "relay_ridge" else UNITS_PER_METER
        center, yaw = MAIN_SITES.get(name, (old_plot, float(entry["rotation_y_deg"])))
        limits = model_limits(bounds[entry["model"]], scale)
        margin = 1.25
        offsets = grid_cells((0, 0), limits, math.radians(yaw), margin)
        if name in MAIN_SITES:
            level = tiles[center]["height_level"]
            area = shifted(center, offsets)
            if any(not free[q - origin[0], r - origin[1]] or
                   abs(tiles[q, r]["height_level"] - level) > HEIGHT_LIMIT for q, r in area):
                # Search close to the favoured plot if its apron overlaps an existing item.
                plot = find_center(free, levels, reserved, origin, offsets, center, 24)
                if plot is None:
                    raise ValueError(f"{name}: no suitable foundation near {center}")
                center, level = plot
        else:
            center, level = find_center(free, levels, reserved, origin, offsets, center, 96)
        reserved.update(shifted(center, offsets))
        grade_cells = shifted(center, grid_cells((0, 0), limits, math.radians(yaw), 0.66))
        patch_grade(tiles, grade_cells, level)
        position = plane_of(center)
        layout[name] = {"offset": [round(x - y, 7) for x, y in zip(position, anchor)],
                        "scale": scale, "rotation_y_deg": yaw, "blocks_movement": True}
        print(name, "building", center, position, "height", level, "grade cells", len(grade_cells))
        for extra in entry.get("extras", []):
            id_ = extra["id"]
            lift = extra["kind"] == "model"
            if lift:
                extra_scale = round(0.75 * UNITS_PER_METER, 7)
                limits = model_limits(bounds[extra["model"]], extra_scale)
                spec = {"scale": extra_scale, "blocks_movement": True}
            else:
                width, depth = 13.0, 16.0
                limits = (-width / 2, width / 2, -depth / 2, depth / 2)
                spec = {"size": [width, depth], "dressed_by_map": True}
            offsets = grid_cells((0, 0), limits, 0, 1.0)
            # Extra footprints are searched on an existing flat grade.
            plot = find_center(free, levels, reserved, origin, offsets, center, 45, level if lift else 0)
            if plot is None:
                plot = find_center(free, levels, reserved, origin, offsets, center, 62, None if lift else 0)
            if plot is None:
                raise ValueError(f"{name}: no plot for {id_}")
            grid, floor = plot
            reserved.update(shifted(grid, offsets))
            grade = shifted(grid, grid_cells((0, 0), limits, 0, 0.5))
            patch_grade(tiles, grade, floor)
            spec["offset"] = [round(x - y, 7) for x, y in zip(plane_of(grid), anchor)]
            layout[id_] = spec
            if not lift:
                data["place_presentation"]["pads"].append({
                    "id": id_,
                    "name": extra["designation"],
                    "center": [round(v, 7) for v in plane_of(grid)],
                    "size": spec["size"],
                    "field_craft_scale": True,
                })
            print(name, "lift" if lift else "pad", grid, plane_of(grid), "height", floor, "grade cells", len(grade))
    data["place_presentation"]["outpost_field_sites"] = layout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bounds_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source", type=Path, default=Path("maps"))
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    by_map = collections.defaultdict(list)
    for entry in OUTPOSTS["entries"]:
        by_map[entry["map_file_path"].rsplit("/", 1)[-1]].append(entry)
    bounds = measured_bounds(args.bounds_log)
    for filename, entries in by_map.items():
        data = json.loads((args.source / filename).read_bytes())
        if "outpost_field_sites" in data["place_presentation"]:
            raise ValueError(f"{filename} already has the production sites")
        author(data, entries, bounds)
        (args.output / filename).write_text(
            json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n",
            encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
