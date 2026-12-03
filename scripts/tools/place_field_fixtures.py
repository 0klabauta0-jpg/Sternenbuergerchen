"""Author the remaining regional fixtures from native Godot measurements.

The starting maps are read-only. GM01 uses the separately built Godot candidate.
"""
import argparse
from itertools import product
import json
import math
from pathlib import Path

from place_field_scale_regional_assets import (
    MAPS, SOLID, UNITS_PER_METER, grid_cells, grid_of, plane_of, protected_cells,
)
from place_field_standard_pads import previous_reference, write_gm01, write_json

GM01 = "Ground_Mission01_32x32"
REFERENCE_KIND = "field_fixtures_previous"
TARGETS = {
    # Metre meshes, except for the Buccaneer's existing normalized ship import.
    "sat_wreck": (1.4 * UNITS_PER_METER, 80, 14),
    "freighter_hull": (UNITS_PER_METER, 80, 40),
    "freibeuter": (0.88, 65, 52),
    "bunker": (UNITS_PER_METER, 75, 4),
    "hagel": (UNITS_PER_METER, 65, 5),
    "donnerkeil": (UNITS_PER_METER, 65, 13),
}
RESOURCE_SITE = "freighter_wreck_01"
RESOURCE_LAYER = "resource_wreck_solid"
NEIGHBORS = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
GATE_LAMP_FLOOR = 1.047
GATE_CLEARANCE = 2.10 * UNITS_PER_METER


def tile_key(tile):
    return tile["grid_position"]["x"], tile["grid_position"]["y"]


def dimensions_and_yaw(spec, bounds, scale):
    x_tilt, z_tilt = map(math.radians, spec.get("tilt_degrees", (0, 0)))
    cx, sx = math.cos(x_tilt), math.sin(x_tilt)
    cz, sz = math.cos(z_tilt), math.sin(z_tilt)
    axes = [(lo * scale, (lo + size) * scale) for lo, size in zip(bounds["min"], bounds["raw"])]
    # Godot uses YXZ. Apply Z then X to obtain local bounds before yaw.
    corners = []
    for x, y, z in product(*axes):
        u, v = x * cz - y * sz, x * sz + y * cz
        corners.append((u, v * cx - z * sx, v * sx + z * cx))
    axes = list(zip(*corners))
    x, y, z = [(min(axis), max(axis)) for axis in axes]
    yaw = math.radians(spec.get("rotation_degrees", spec.get("model_rotation_y_deg", 0)))
    return (x[0], x[1], z[0], z[1]), y, yaw


def footprint(spec, bounds, scale, margin=0.36):
    limits, _, yaw = dimensions_and_yaw(spec, bounds, scale)
    return grid_cells(spec["center"], limits, yaw, margin)


def solid(tile, layer, height, cover):
    tile.update(walkable=False, blocks_los=True, object_type_id=layer,
                object_height=height, cover_value=max(cover, tile.get("cover_value", 0)))


def clear(tile):
    tile.pop("object_type_id", None)
    tile.update(walkable=True, blocks_los=False, object_height=0, cover_value=0)


def candidates(point, radius):
    origin = grid_of(point)
    return sorted(((origin[0] + q, origin[1] + r)
                   for q in range(-radius * 2, radius * 2 + 1)
                   for r in range(-radius * 2, radius * 2 + 1)
                   if math.hypot(*plane_of((q, r))) <= radius),
                  key=lambda cell: (math.dist(point, plane_of(cell)), cell))


def place_body(spec, tiles, bounds, forbidden, level, target, height_step, resource_cell=None):
    scale, cover, radius = target
    limits, heights, angle = dimensions_and_yaw(spec, bounds, scale)
    body = grid_cells((0, 0), limits, angle, 0.39)
    start = spec["center"]
    asset = spec["asset"]
    for q, r in candidates(start, radius):
        local_level = tiles.get((q, r), {}).get("height_level", -100)
        if abs(local_level - level) > (3 if asset == "freibeuter" else 1 if asset == "donnerkeil" else 0):
            continue
        cells = {(q + a, r + b) for a, b in body}
        if cells & forbidden:
            continue
        if not all((tile := tiles.get(cell)) is not None and tile["walkable"]
                   and tile["height_level"] == local_level and not tile.get("object_type_id")
                   and tile.get("surface_type") != "water" and tile.get("ramp_direction", -1) == -1
                   for cell in cells):
            continue
        # The ring around a body needs a genuine approach at the same height.
        ring = {(q + a, r + b) for q, r in cells for a, b in NEIGHBORS} - cells
        exits = [cell for cell in ring if cell in tiles and tiles[cell]["walkable"]
                 and tiles[cell]["height_level"] == local_level and tiles[cell].get("surface_type") != "water"]
        if len(exits) < 3:
            continue
        if asset == "freighter_hull":
            layer = RESOURCE_LAYER
            spec["resource_site_id"] = RESOURCE_SITE
            old_access = plane_of(resource_cell)
            access = min(exits, key=lambda cell: (math.dist(plane_of(cell), old_access), cell))
            spec["resource_access_grid"] = list(access)
        else:
            layer = SOLID
        spec["center"] = [round(v, 7) for v in plane_of((q, r))]
        terrain_y = float(local_level) * height_step
        # Bury the lowest tilted corner slightly, so the crash does not float.
        spec["elevation"] = round(terrain_y - heights[0] - (0.18 if "tilt_degrees" in spec else 0), 6)
        spec["scale"] = round(scale, 7)
        height = min(3, max(1, math.ceil((heights[1] - heights[0]) / 0.42)))
        for cell in cells:
            solid(tiles[cell], layer, height, cover)
        print(asset, "->", (q, r), "cells", len(cells))
        return
    raise ValueError(f"No free same-level site for {spec['asset']} near {start}")


def calibrate_gate(gate, tiles, protected):
    # The known Kenney-style frame was authored against the two wall ends.
    # Preserve the span and fit height below the lowest lamp over the opening.
    gate["vertical_scale"] = round(GATE_CLEARANCE / GATE_LAMP_FLOOR, 7)
    center = gate["center"]
    return_cells = set()
    for x_min, x_max, z_size in [(-1.61, -1.19, 0.21), (1.19, 1.61, 0.21), (1.65, 2.55, 0.40)]:
        angle = math.radians(gate["rotation_degrees"])
        middle = (x_min + x_max) * 0.5
        width = (x_max - x_min) * 0.5
        foot_center = (center[0] + middle * math.cos(angle), center[1] - middle * math.sin(angle))
        feet = grid_cells(foot_center, (-width, width, -z_size, z_size), angle, 0.23)
        if feet & protected or any(cell not in tiles for cell in feet):
            raise ValueError(f"Gate support conflicts with a reserved field at {center}")
        for cell in feet:
            solid(tiles[cell], SOLID, 3, 60)
        return_cells |= feet
    print("fh_gate", center, "supports", sorted(return_cells))


def adjust_aschental_cargo(layout, tiles, bounds, protected, nearby, roadside_crates):
    # These are portable field boxes. A stacked pair must stay below the
    # generator as well, so retain one box per existing placement.
    props = layout["props"]
    cargo = [spec for spec in props if spec.get("asset", "").startswith("container_")]
    moved = cargo + roadside_crates
    remaining = [spec for spec in props if spec not in moved]
    occupied = nearby.copy()
    for spec in moved:
        if spec.get("stacked", False):
            continue
        model = bounds[spec["path"]]
        for cell in footprint(spec, model, spec["scale"], 0.44) - occupied - protected:
            if cell in tiles and tiles[cell].get("object_type_id") == SOLID:
                clear(tiles[cell])
        box = spec["asset"] != "crates"
        if box:
            spec["scale"] = round(UNITS_PER_METER * 2.5 / model["raw"][0], 7)
        limits, _, yaw = dimensions_and_yaw(spec, model, spec["scale"])
        mask = grid_cells((0, 0), limits, yaw, 0.34)
        for q, r in candidates(spec["center"], 8):
            cells = {(q + i, r + j) for i, j in mask}
            if cells & protected or not all((tile := tiles.get(cell)) is not None
                    and tile.get("walkable", False) and tile["height_level"] == 0
                    and tile.get("surface_type") not in ("road", "water")
                    and tile.get("ramp_direction", -1) == -1 for cell in cells):
                continue
            spec["center"] = [round(value, 7) for value in plane_of((q, r))]
            for cell in cells:
                solid(tiles[cell], SOLID, 3, 50 if box else 45)
            remaining.append(spec)
            occupied |= cells
            print(spec["asset"], "roadside", (q, r), "cells", len(cells))
            break
        else:
            raise ValueError(f"No free roadside cargo position near {spec['center']}")
    layout["props"] = remaining


def revise(data, bounds, resources):
    layout = data["place_presentation"]
    tiles = {tile_key(tile): tile for tile in data["tiles"]}
    protected = protected_cells(data, layout)
    props = layout["props"]
    items = [spec for spec in props if spec.get("asset") in TARGETS]
    stable_solids = set(protected)
    roadside_crates = []
    if data["map_name"] == "satellite_crash_site":
        for spec in props:
            if spec.get("asset") == "crates" and any(
                    tiles.get(cell, {}).get("surface_type") == "road"
                    for cell in footprint(spec, bounds[spec["path"]], spec["scale"], 0.44)):
                roadside_crates.append(spec)
    old_slots = []
    for spec in layout.get("structures", []) + props:
        kind = spec.get("asset")
        if (kind in TARGETS or kind in ("aschental_pumpstation", "fh_apron_trade_outpost") or spec in roadside_crates
                or (data["map_name"] == "satellite_crash_site" and str(kind).startswith("container_"))):
            continue
        path = spec.get("path", spec.get("model"))
        stable_solids |= footprint(spec, bounds[path], spec.get("scale", spec.get("model_scale", 1.0)))
    for spec in items:
        grid = grid_of(spec["center"])
        old_slots.append((spec, tiles[grid]["height_level"]))
        for cell in footprint(spec, bounds[spec["path"]], spec["scale"], 0.5) - stable_solids:
            if cell in tiles and tiles[cell].get("object_type_id") == SOLID:
                clear(tiles[cell])
    if data["map_name"] == "satellite_crash_site":
        adjust_aschental_cargo(layout, tiles, bounds, protected, stable_solids, roadside_crates)
        for spec in layout["structures"]:
            if "basis_lager_werkstatt" in spec.get("model", ""):
                spec["rounded_roof"] = [2.76, 1.05]
        for spec in layout["props"]:
            if spec.get("asset") == "hull_hab":
                spec["rounded_roof"] = [0.226, 0.067]
        for tile in tiles.values():
            if tile.get("object_type_id") == RESOURCE_LAYER:
                clear(tile)
        for site in resources["satellite_crash"].values():
            q, r = site["grid"]
            protected |= {(q + a, r + b) for a, b in [(0, 0)] + NEIGHBORS}
    for spec, level in old_slots:
        place_body(spec, tiles, bounds[spec["path"]], protected, level, TARGETS[spec["asset"]],
                   data["regional_height_step"], resources["satellite_crash"][RESOURCE_SITE]["grid"])
    for gate in (spec for spec in props if spec.get("asset") == "fh_gate"):
        calibrate_gate(gate, tiles, protected)
    layout["field_fixtures"] = True


def read_json(path):
    return json.loads(path.read_bytes())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bounds_log", type=Path)
    parser.add_argument("fingerprints_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("references", type=Path)
    parser.add_argument("--source", type=Path, default=Path("maps"))
    parser.add_argument("--gm01-candidate", type=Path, required=True)
    job = parser.parse_args()
    bounds = {}
    for line in job.bounds_log.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("MODEL "):
            model = json.loads(line[6:])
            bounds[model["path"]] = model
    fingerprints = {name: value for _, name, value in
                    (line.split() for line in job.fingerprints_log.read_text(encoding="utf-8-sig").splitlines()
                     if line.startswith("FINGERPRINT "))}
    resources = read_json(Path("data/singleplayer/location_resources.json"))
    job.output.mkdir(parents=True, exist_ok=True)
    job.references.mkdir(parents=True, exist_ok=True)
    for name in (*MAPS, GM01):
        filename = name + ".json"
        before = read_json(job.source / filename)
        if name == GM01:
            after = read_json(job.gm01_candidate)
            write_gm01(job.output / filename, before, after)
        else:
            after = read_json(job.source / filename)
            revise(after, bounds, resources)
            write_json(job.output / filename, after)
        reference = previous_reference(before, after, fingerprints[filename], REFERENCE_KIND)
        write_json(job.references / f"{name}_before_field_fixtures.json", reference)
        print(filename, len(reference["tiles"]), "changed cells")


if __name__ == "__main__":
    main()
