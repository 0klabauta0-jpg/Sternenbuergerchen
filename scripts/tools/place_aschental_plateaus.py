"""Bake the isolated Aschental formations and two stepped approaches."""
import argparse
import copy
import hashlib
import json
import math
from pathlib import Path

import numpy as np
from scipy import ndimage

from place_aschental_cliffs import HEIGHTMAP_150_SHA, KEEP_ROUTE, quantize
from place_aschental_reference import (
    CENTER, DIRECTIONS, ELEVATION, EXPECTED_HEIGHTMAP, INTERVAL, ORIGIN, SCALE, SIZE,
    component, grid_of, history, local, plane_of, protected_cells,
    tile_key, write_json,
)

SOURCE = Path("art/aschental_reference")
MAP = Path("maps/satellite_crash_site.json")
PREVIOUS = "ec7d1ba312fdf8148b9dced2e34ffa717b246c3a461f59bec77014e2deceb72c"
KIND = "aschental_before_plateaus_3"
ARCHIVE = Path("data/reference/field_scale_legacy/satellite_crash_site_before_plateaus_3.json")
MODEL = "terrain_plateaus_3.scn"
HEIGHTMAP = "heightmap_plateaus_3.f32"
PREFIX = "res://art/aschental_reference/"
DATUM = 1.5
STONE_SCALE = 3.0
# Original, disconnected contours above the common solid-rock datum.
STONES = (("west", (-83.25, 8.75), (-87.0, 8.75)), ("south", (49.5, 89.75), (49.5, 89.75)))
# Axial start, uphill direction, first grade, positions of successive ramp centers.
APPROACHES = (
    ((-71, 0), 0, 8, (3, 7)),
    ((45, -17), 2, 4, (2, 5, 8, 11)),
)
CORE_HALF_WIDTH = 1.32
BLEND_HALF_WIDTH = 3.1


def read_heights(filename, expected):
    buffer = (SOURCE / filename).read_bytes()
    if hashlib.sha256(buffer).hexdigest() != expected:
        raise ValueError(f"{filename} must match the published source")
    return np.frombuffer(buffer, dtype="<f4").reshape((SIZE, SIZE))


def stone_field(original):
    labels, _ = ndimage.label(original > DATUM)
    rocks = np.zeros_like(original)
    for name, (x, z), (tx, tz) in STONES:
        ix, iz = round((x - ORIGIN) / INTERVAL), round((z - ORIGIN) / INTERVAL)
        label = labels[iz, ix]
        if label == 0:
            raise ValueError(f"The original {name} plateau is missing at its pivot")
        rows, cols = np.nonzero(labels == label)
        lo_x, hi_x = cols.min() - 1, cols.max() + 1
        lo_z, hi_z = rows.min() - 1, rows.max() + 1
        source = original[lo_z:hi_z + 1, lo_x:hi_x + 1]
        isolated = labels[lo_z:hi_z + 1, lo_x:hi_x + 1] == label
        profile = np.where(isolated, source - DATUM, 0.0)
        x_out = np.arange(ix + int(STONE_SCALE * (lo_x - ix)), ix + int(STONE_SCALE * (hi_x - ix)) + 1)
        z_out = np.arange(iz + int(STONE_SCALE * (lo_z - iz)), iz + int(STONE_SCALE * (hi_z - iz)) + 1)
        target_z, target_x = np.meshgrid(z_out, x_out, indexing="ij")
        enlarged = STONE_SCALE * ndimage.map_coordinates(
            profile, [(target_z - iz) / STONE_SCALE + iz - lo_z,
                      (target_x - ix) / STONE_SCALE + ix - lo_x], order=1, mode="constant")
        target = np.ix_(z_out + round((tz - z) / INTERVAL), x_out + round((tx - x) / INTERVAL))
        rocks[target] = np.maximum(rocks[target], enlarged)
        print(f"{name} stone core x/z/height original",
              (round((cols.max() - cols.min()) * INTERVAL, 3),
               round((rows.max() - rows.min()) * INTERVAL, 3), round(float(profile.max()), 3)),
              "-> scaled exact x/y/z", STONE_SCALE)
    return rocks


def local_raster():
    coordinates = ORIGIN + INTERVAL * np.arange(SIZE)
    return coordinates[None, :] * SCALE, coordinates[:, None] * SCALE


def approach_coordinates(start, direction, x, z):
    nx, nz = plane_of(DIRECTIONS[direction])
    a, b = plane_of(start)
    x, z = x - a, z - b
    return nx * x + nz * z, abs(nx * z - nz * x)


def ramp_field(result):
    x, z = local_raster()
    x, z = x + CENTER[0], z + CENTER[1]
    for start, direction, grade, ramps in APPROACHES:
        along, side = approach_coordinates(start, direction, x, z)
        last = ramps[-1] + 1
        weight = np.clip(np.minimum((along + 2.5) / 2.5, (last + 2.5 - along) / 2.5), 0.0, 1.0)
        weight *= np.clip((BLEND_HALF_WIDTH - side) / (BLEND_HALF_WIDTH - CORE_HALF_WIDTH), 0.0, 1.0)
        weight *= weight * (3.0 - 2.0 * weight)
        metres = (grade + sum(np.clip(along - ramp + 0.5, 0.0, 1.0) for ramp in ramps) - ELEVATION) / SCALE
        result += weight * (metres - result)


def bilinear(field, x, z):
    fx, fz = (x - ORIGIN) / INTERVAL, (z - ORIGIN) / INTERVAL
    ix, iz = int(fx), int(fz)
    if not (0 <= ix < SIZE - 1 and 0 <= iz < SIZE - 1):
        return 0.0
    tx, tz = fx - ix, fz - iz
    return float((1 - tz) * ((1 - tx) * field[iz, ix] + tx * field[iz, ix + 1])
                 + tz * ((1 - tx) * field[iz + 1, ix] + tx * field[iz + 1, ix + 1]))


def author_map(before, baseline, result, rocks):
    after = copy.deepcopy(before)
    presentation = after["place_presentation"]
    ref = presentation["aschental_reference"]
    ref.update(scene=PREFIX + MODEL, heightmap=PREFIX + HEIGHTMAP,
               pick_top=math.ceil(float(result.max())) + 1)
    tiles = {tile_key(tile): tile for tile in after["tiles"]}
    protected = protected_cells(after, presentation) | set(KEEP_ROUTE)
    pad = next(item for item in presentation["pads"] if item["id"] == "satellite_pad_01")
    start = grid_of(pad["center"])
    former = component({tile_key(tile): tile for tile in before["tiles"]}, start)
    changed = result - baseline
    # Paths and vehicles are authored independently. Only the altered ground
    # is reclassified; the surrounding published ramp network is retained.
    for cell, tile in tiles.items():
        p = plane_of(cell)
        x, z = local(p)
        delta = bilinear(changed, x, z)
        if abs(delta) < 0.035:
            continue
        if cell in protected or tile.get("object_type_id"):
            raise ValueError(f"Effects reach a protected anchor or fixture at {cell}")
        height = ELEVATION + SCALE * bilinear(result, x, z)
        tile.update(height_level=quantize(height), ramp_direction=-1, edge_type="cliff")
        if bilinear(rocks, x, z) > 0.32 and delta > 0.25:
            # A raised stone body admits no movement through the rock. LOS
            # uses the same quantized top, with regular rock cover at its edge.
            tile.update(walkable=False, blocks_los=True, surface_type="rock",
                        cover_value=max(65, tile["cover_value"]))
        for base, direction, grade, ramps in APPROACHES:
            along, side = approach_coordinates(base, direction, *p)
            if side > CORE_HALF_WIDTH or not (-0.5 < along < ramps[-1] + 1.49):
                continue
            count = sum(along > ramp for ramp in ramps)
            tile.update(height_level=grade + count, walkable=True, blocks_los=False,
                        cover_value=0, object_height=0)
            for index, ramp in enumerate(ramps):
                if abs(along - ramp) < 0.1:
                    tile.update(height_level=grade + index, ramp_direction=direction, edge_type="slope")
                    break

    # Every exact authored center is assigned even if it already had the right
    # visible height before the bake, so the grid topology remains deliberate.
    for base, direction, grade, ramps in APPROACHES:
        dq, dr = DIRECTIONS[direction]
        cells = [(base[0] + i * dq, base[1] + i * dr) for i in range(ramps[-1] + 2)]
        if any(cell in protected or tiles[cell].get("object_type_id") for cell in cells):
            raise ValueError(f"Approach would replace an existing attraction at {base}")
        for i, cell in enumerate(cells):
            tile = tiles[cell]
            is_ramp = i in ramps
            step = grade + sum(i > ramp for ramp in ramps)
            tile.update(height_level=step, walkable=True, blocks_los=False, cover_value=0,
                        object_height=0, ramp_direction=direction if is_ramp else -1,
                        edge_type="slope" if is_ramp else "cliff")
            measured = ELEVATION + SCALE * bilinear(result, *local(plane_of(cell)))
            if abs(measured - (step + 0.5 * is_ramp)) > 0.09:
                raise ValueError(f"Approach visual/tactical mismatch at {cell}: {measured}")
        if cells[0] not in former or cells[-1] not in component(tiles, cells[0]):
            raise ValueError(f"Inaccessible approach {base}")
        print("approach", base, direction, "grade", grade, "->", grade + len(ramps), "path", cells)

    reached = component(tiles, start)
    if any(cell not in reached for cell in KEEP_ROUTE):
        raise ValueError("The published Aschental routes must remain connected")
    print("landed component", len(former), "->", len(reached))
    return after


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path, help="Published pre-plateau Aschental map")
    args = parser.parse_args()
    before = json.loads(args.baseline.read_bytes())
    ref = before["place_presentation"]["aschental_reference"]
    if ref["heightmap"] != PREFIX + "heightmap_150.f32" or before["regional_height_step"] != 1.0:
        raise ValueError("Expected the published 1.5 Aschental revision")
    original = read_heights("heightmap.f32", EXPECTED_HEIGHTMAP)
    baseline = read_heights("heightmap_150.f32", HEIGHTMAP_150_SHA)
    rocks = stone_field(original)
    result = np.maximum(baseline, np.where(rocks > 0.0, DATUM + rocks, -np.inf)).astype("<f4")
    ramp_field(result)
    after = author_map(before, baseline, result, rocks)
    previous = history(before, after, PREVIOUS)
    previous.update(kind=KIND, regional_height_step=1.0)
    print("historical rows", len(previous["tiles"]), "maximum local height", float(result.max()))
    (SOURCE / HEIGHTMAP).write_bytes(result.tobytes())
    write_json(MAP, after)
    write_json(ARCHIVE, previous)


if __name__ == "__main__":
    main()
