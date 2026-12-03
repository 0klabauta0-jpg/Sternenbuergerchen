"""Re-author the active regional object footprints from native Godot model bounds.

Pass a native bounds log, the original maps directory and an output directory.
The source maps are read-only.
"""
import argparse
import json
import math
from pathlib import Path

MAPS = ("satellite_crash_site", "trade_outpost", "windbruch_outpost", "Ground_Mission02_128x128")
ROW = math.sqrt(3) / 2
UNITS_PER_METER = 0.2908 * 4
SOLID = "frontier_scene_solid"
OUTPOSTS = json.loads(Path("data/visual/outpost_structure_models.json").read_text(encoding="utf-8-sig"))
# These are tied to the authored site, landing footprint or mission target.
FIXED = {
    "aschental_pumpstation", "sat_wreck", "freighter_hull", "freibeuter",
    "bunker", "hagel", "donnerkeil",
}
DECORATION = {"debris", "furrow_stone", "solar_fragment"}
SCALE_BY_MODEL = {
    "basis_home_pod_4k_01_geschlossen.glb": 13.6,
    "basis_lager_werkstatt_01_geschlossen.glb": UNITS_PER_METER,
    "basis_treibstofftank_01.glb": 7.0858,
}


def grid_of(point):
    z = round(point[1] / ROW)
    return round(point[0] - z * 0.5), z


def plane_of(grid):
    return grid[0] + grid[1] * 0.5, grid[1] * ROW


def grid_cells(center, limits, angle, margin=0.0):
    """Test hex centers in the rotated mesh footprint with pedestrian clearance."""
    x0, x1, z0, z1 = limits
    radius = math.hypot(max(abs(x0), abs(x1)) + margin, max(abs(z0), abs(z1)) + margin)
    cx, cz = center
    c, s = math.cos(angle), math.sin(angle)
    result = set()
    for r in range(math.ceil((cz - radius) / ROW), math.floor((cz + radius) / ROW) + 1):
        for q in range(math.ceil(cx - radius - r * 0.5), math.floor(cx + radius - r * 0.5) + 1):
            x, z = plane_of((q, r))
            dx, dz = x - cx, z - cz
            u, v = c * dx - s * dz, s * dx + c * dz
            if x0 - margin <= u <= x1 + margin and z0 - margin <= v <= z1 + margin:
                result.add((q, r))
    return result or {grid_of(center)}


def model_limits(bounds, scale):
    x, _, z = bounds["min"]
    w, _, d = bounds["raw"]
    return x * scale, (x + w) * scale, z * scale, (z + d) * scale


def protected_cells(data, presentation):
    blocked = set()
    ox, oz = (data["grid_origin"][axis] for axis in ("x", "y"))
    half_w, half_h = (data["tile_size"][key] for key in ("half_width", "half_height"))
    def marker_plane(mark):
        xp, yp = (mark["x"] - ox) / half_w, (mark["y"] - oz) / half_h
        return (yp + xp) / 2, (yp - xp) / 2

    for mark in data["markers"].values():
        blocked |= grid_cells(marker_plane(mark), (-1.6, 1.6, -1.6, 1.6), 0)
    for waypoints in data.get("patrol_paths", {}).values():
        for point in waypoints:
            blocked |= grid_cells(marker_plane(point), (-1, 1, -1, 1), 0)
    for pad in presentation.get("pads", []):
        w, d = (size / 2 + 1.0 for size in pad["size"])
        blocked |= grid_cells(pad["center"], (-w, w, -d, d), 0)
    return blocked


def target_scale(name, model, old):
    if model in SCALE_BY_MODEL:
        return SCALE_BY_MODEL[model]
    if math.isclose(old, 0.2908) or math.isclose(old, 0.40712):
        return old * 4
    if name in DECORATION:
        return UNITS_PER_METER * min(old * 2.0, 0.9)
    return old * UNITS_PER_METER


def trade_yard(presentation):
    """Use fewer full-size cargo stacks inside the original walled apron."""
    cargo_locations = [(-0.3, -0.5), (-0.3, 3.2), (-0.3, 7.0), (-0.3, 10.8), (7.4, -0.5)]
    lamp_locations = [(8.8, 3.4), (25.5, 1.0), (25.5, 11.6)]
    cargo_a = [spec for spec in presentation["props"] if spec["asset"] == "fh_row_a"]
    cargo_b = [spec for spec in presentation["props"] if spec["asset"] == "fh_row_b"]
    cargo = cargo_a[:2] + cargo_b[:2] + cargo_a[2:] + cargo_b[2:]
    top = [spec for spec in presentation["props"] if spec["asset"] in ("fh_row_a_oben", "fh_row_b_oben")]
    lamps = [spec for spec in presentation["props"] if spec["asset"] == "fh_lamp"]
    positions = dict(zip(map(id, cargo), cargo_locations)) | dict(zip(map(id, lamps), lamp_locations))
    # Keep one upper container of each paint variant, matched to a retained base.
    wanted_top = {id(next(spec for spec in top if spec["asset"] == name))
                  for name in ("fh_row_a_oben", "fh_row_b_oben")}
    removed = {id(spec) for spec in cargo + lamps if id(spec) not in positions} | (
        {id(spec) for spec in top} - wanted_top)
    return positions, removed


def migrate(source, bounds_by_path):
    data = json.loads(source.read_text(encoding="utf-8-sig"))
    presentation = data["place_presentation"]
    if presentation.get("field_asset_scale_revision") == 1:
        raise ValueError(f"{source.name} already migrated")
    tiles = {(t["grid_position"]["x"], t["grid_position"]["y"]): t for t in data["tiles"]}
    protected = protected_cells(data, presentation)
    yard_positions, removed = trade_yard(presentation) if source.stem == "trade_outpost" else ({}, set())
    for entry in OUTPOSTS["entries"]:
        if entry["map_name"] != data["map_name"]:
            continue
        mark = data["markers"][entry["marker_id"]]
        ox, oz = (data["grid_origin"][axis] for axis in ("x", "y"))
        sx, sz = (data["tile_size"][key] for key in ("half_width", "half_height"))
        dx, dz = (mark["x"] - ox) / sx, (mark["y"] - oz) / sz
        anchor = ((dz + dx) / 2, (dz - dx) / 2)
        for part in [entry] + entry["extras"]:
            part_center = [a + b for a, b in zip(anchor, part["offset"])]
            if "model" in part:
                limits = model_limits(bounds_by_path[part["model"]], part["scale"])
            else:
                w, d = (size / 2 for size in part["size"])
                limits = (-w, w, -d, d)
            protected |= grid_cells(part_center, limits, math.radians(part["rotation_y_deg"]), 0.6)
    items = []
    top_pieces = []
    old_claimed = set()
    fixed_cells = set()
    for spec in presentation["structures"] + presentation["props"]:
        name = spec.get("asset", spec.get("id", ""))
        path = spec.get("path", spec.get("model"))
        if path not in bounds_by_path:
            raise ValueError(f"{source.name} has no measured bounds for {path}")
        bounds = bounds_by_path[path]
        key = "scale" if "scale" in spec else "model_scale"
        old = spec[key]
        angle = math.radians(spec.get("rotation_degrees", spec.get("model_rotation_y_deg", 0)))
        old_cells = grid_cells(spec["center"], model_limits(bounds, old), angle, 0.5)
        if name.startswith("fh_apron"):
            # This mesh is painted pavement, so cargo can stand on it.
            continue
        if name in FIXED or name.startswith(("fh_wall", "fh_gate")) or old >= 7:
            # The Pumpstation already owns its authored cell mask (including corridors).
            protected |= old_cells
            fixed_cells |= old_cells
            continue
        old_claimed |= old_cells - protected
        if id(spec) in removed:
            continue
        scale = target_scale(name, path.rsplit("/", 1)[-1], old)
        if name.endswith("_oben"):
            top_pieces.append((spec, name, scale, bounds))
            continue
        limits = model_limits(bounds, scale)
        items.append((spec, name, key, scale, angle, bounds, limits))

    presentation["props"] = [spec for spec in presentation["props"] if id(spec) not in removed]
    for grid in old_claimed - fixed_cells:
        tile = tiles.get(grid)
        if tile and tile.get("object_type_id") == SOLID:
            tile.pop("object_type_id")
            tile.update(walkable=True, blocks_los=False, object_height=0, cover_value=0)

    blocked = protected.copy()
    building_access = set()
    steps = sorted(
        ((q, r) for q in range(-89, 90) for r in range(-73, 74)
         if math.hypot(*plane_of((q, r))) <= 72),
        key=lambda grid: math.hypot(*plane_of(grid)),
    )
    items.sort(key=lambda i: (id(i[0]) in yard_positions,
                             (i[6][1] - i[6][0]) * (i[6][3] - i[6][2])), reverse=True)
    paired = []
    for top, name, scale, bounds in top_pieces:
        base = min((item[0] for item in items if item[1] == name.removesuffix("_oben")),
                   key=lambda spec: math.dist(spec["center"], top["center"]))
        paired.append((top, base, scale, bounds))
    shifts = []
    height_step = data["regional_height_step"]
    for spec, name, key, scale, angle, bounds, limits in items:
        old_center = spec["center"]
        cq, cr = grid_of(yard_positions.get(id(spec), old_center))
        old_level = tiles.get((cq, cr), {}).get("height_level", 0)
        decoration = name in DECORATION
        # A small prop's clear route is represented by the nearest cell;
        # geometry crossing another center reserves it as well.
        margin = 0.22 if decoration else 0.44
        offsets = grid_cells((0, 0), limits, angle, margin)
        interior = spec.get("path", spec.get("model", "")).endswith("_geschlossen.glb")
        access_offsets = set()
        side_offsets = set()
        if interior:
            # Door is on local +Z. Approach and side sample remain at the
            # same level as the interior in the site's terrain.
            entrance_z = limits[3]
            access_offsets = grid_cells((0, 0), (-1.35, 1.35, entrance_z, entrance_z + 4.0), angle)
            side_distance = 1.5 + 0.5 * max(limits[1] - limits[0], limits[3] - limits[2])
            for x in (-side_distance, side_distance):
                side_offsets |= grid_cells((0, 0), (x - 0.65, x + 0.65, -0.75, 0.75), angle)
        for dq, dr in steps:
            q, r = cq + dq, cr + dr
            center = plane_of((q, r))
            cells = {(q + oq, r + or_) for oq, or_ in offsets}
            access = {(q + oq, r + or_) for oq, or_ in access_offsets}
            if cells & (blocked | building_access) or (access - cells) & blocked:
                continue
            check = [tiles.get(grid, {}) for grid in cells]
            center_tile = tiles.get((q, r), {})
            if not center_tile:
                continue
            level = center_tile.get("height_level", 0)
            if abs(old_level - level) > 4:
                continue
            if any(not t.get("walkable", False) or t.get("height_level") != level
                   or t.get("ramp_direction", -1) != -1
                   or t.get("object_type_id")
                   or t.get("surface_type") == "water"
                   for t in check):
                continue
            outside = {(q + oq, r + or_) for oq, or_ in side_offsets} | access
            if any(not tiles.get(grid, {}).get("walkable", False)
                   or tiles[grid].get("height_level") != level for grid in outside - cells):
                continue
            spec["center"] = [round(v, 7) for v in center]
            spec[key] = round(scale, 7)
            if key == "model_scale":
                spec["terrain_height_level"] = level
            else:
                spec["elevation"] = round(level * height_step - bounds["min"][1] * scale, 6)
            blocked |= cells
            building_access |= outside - cells
            if not decoration:
                height = bounds["raw"][1] * scale
                # Physical cover is quantized to the existing tactical height model.
                object_height = min(3, max(1, math.ceil(height / 0.42)))
                for t in check:
                    t.update(walkable=False, blocks_los=height >= 1.35,
                             object_height=object_height, cover_value=25 + 15 * object_height,
                             object_type_id=SOLID)
            shifts.append((name, round(math.dist(old_center, center), 2)))
            break
        else:
            raise ValueError(f"{source.name}: no suitable site for {name} at {old_center} (size {limits})")
    for top, base, scale, bounds in paired:
        top["center"] = base["center"]
        top["rotation_degrees"] = base["rotation_degrees"]
        top["scale"] = base["scale"]
        top["elevation"] = round(base["elevation"] + bounds["raw"][1] * scale, 6)
    presentation["field_asset_scale_revision"] = 1
    print(source.name, len(shifts), "placements", len(paired), "upper containers",
          "max movements", sorted(shifts, key=lambda a: a[1], reverse=True)[:5])
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bounds_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source", type=Path, default=Path("maps"))
    args = parser.parse_args()
    bounds = {}
    for line in args.bounds_log.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("MODEL "):
            entry = json.loads(line.removeprefix("MODEL "))
            bounds[entry["path"]] = entry
    args.output.mkdir(parents=True, exist_ok=True)
    for name in MAPS:
        file = args.source / f"{name}.json"
        data = migrate(file, bounds)
        (args.output / file.name).write_text(
            json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
