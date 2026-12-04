"""Author the 1.5x version of Aschental and its exact previous-state delta."""

import argparse
import copy
import json
import math
from pathlib import Path
import statistics

from place_aschental_reference import (
    DIRECTIONS, ELEVATION, STEP, Relief, add_ramps, component, grid_cells, grid_of,
    history, local, plane_of, protected_cells, smooth, tile_key, write_json,
)


NEW_STEP = 1.0
HEIGHTMAP_150_SHA = "183f024db1ee58841be30a612aef603937d8884d25d4746bbf3af2272291be68"
HISTORY_KIND = "aschental_cliffs_before_150"
PREVIOUS_FINGERPRINT = "81aca461ea3a3b04a58d7ba73cbd0e3fce47752508c5d30356369f0d7072a8ee"
MAP_PATH = Path("maps/satellite_crash_site.json")
DELTA_PATH = Path("data/reference/field_scale_legacy/satellite_crash_site_before_cliffs_150.json")
SOURCES = Path("art/aschental_reference")
PREFIX = "res://art/aschental_reference/"
KEEP_ROUTE = ((-20, 3), (-18, 0), (-13, -6), (-5, -6), (4, -6), (6, 9), (7, 8),
              (-38, 6), (136, -50), (111, -48), (-86, 6))


def quantize(height):
    return min(16, max(0, math.floor(height / NEW_STEP + 0.5)))


def add_prop_contacts(presentation, old_relief, new_relief, tiles, transition):
    for entry in presentation.get("structures", []) + presentation.get("props", []):
        plane = entry["center"]
        cell = grid_of(plane)
        if cell not in tiles or entry.get("asset") == "aschental_pumpstation":
            continue
        if "terrain_height_level" in entry:
            entry["terrain_height_level"] = tiles[cell]["height_level"]
        else:
            # Keep each authored model's local ground offset. Buried pipe and
            # foundation geometry use the reference surface directly in Godot.
            rise = (new_relief.sample(plane) - old_relief.sample(plane)) * transition(plane)
            if abs(rise) > 0.000001:
                entry["elevation"] = round(entry.get("elevation", old_relief.sample(plane)) + rise, 6)


def report_error(label, errors):
    errors.sort()
    print(label, "n", len(errors), "median", round(statistics.median(errors), 4),
          "p95", round(errors[math.ceil(0.95 * len(errors)) - 1], 4), "max", round(errors[-1], 4))


def build(before, old_relief, new_relief):
    after = copy.deepcopy(before)
    after["regional_height_step"] = NEW_STEP
    presentation = after["place_presentation"]
    ref = presentation["aschental_reference"]
    ref.update(scene=PREFIX + "terrain_150.scn", heightmap=PREFIX + "heightmap_150.f32",
               horizon=PREFIX + "apron_150.scn", details=PREFIX + "details_150.scn")
    tiles = {tile_key(tile): tile for tile in after["tiles"]}
    earlier = {tile_key(tile): tile for tile in before["tiles"]}
    old_errors = []
    differences = {}
    heights = {}

    def transition(point):
        return 1.0 - smooth(Relief.from_edge(*local(point)) / 13.0)

    for cell, tile in tiles.items():
        plane = plane_of(cell)
        weight = transition(plane)
        old_height = earlier[cell]["height_level"] * STEP
        if weight > 0.0:
            # The source mesh ends at its registered rectangle; use the same
            # bounded seam as the already published terrain author.
            height = old_height + (new_relief.sample(plane) - old_height) * weight
            if weight == 1.0 and tile["walkable"]:
                expected = old_height + (0.5 * STEP if tile.get("ramp_direction", -1) >= 0 else 0.0)
                old_errors.append(abs(old_relief.sample(plane) - expected))
            if abs(height - old_height) > 0.000001:
                differences[cell] = height
        else:
            height = old_height + (0.5 * STEP if tile.get("ramp_direction", -1) >= 0 else 0.0)
        heights[cell] = height
        tile["height_level"] = quantize(height)
        if tile.get("ramp_direction", -1) >= 0:
            tile.update(ramp_direction=-1, edge_type="cliff")

    pad = next(item for item in presentation["pads"] if item["id"] == "satellite_pad_01")
    pad_grid = grid_of(pad["center"])
    half_x, half_z = (size * 0.5 + 0.5 for size in pad["size"])
    pad_cells = grid_cells(pad["center"], (-half_x, half_x, -half_z, half_z), 0)
    pad_heights = [new_relief.sample((pad["center"][0] + x, pad["center"][1] + z))
                   for x in range(-math.floor(half_x), math.floor(half_x) + 1)
                   for z in range(-math.floor(half_z), math.floor(half_z) + 1)]
    if max(pad_heights) - min(pad_heights) > 0.48 or any(not tiles[cell]["walkable"] for cell in pad_cells):
        raise ValueError("The published Aschental deck is no longer level and unobstructed")
    for cell in pad_cells:
        tiles[cell]["height_level"] = tiles[pad_grid]["height_level"]
    pad["elevation"] = round(max(tiles[pad_grid]["height_level"] * NEW_STEP, max(pad_heights) + 0.02), 6)
    protected = pad_cells | protected_cells(after, {**presentation, "pads": []})
    protected.update(KEEP_ROUTE)

    def fits_edges(cell, low, high, bottom):
        center = plane_of(cell)
        for neighbor, level in ((low, bottom), (high, bottom + 1)):
            endpoint = plane_of(neighbor)
            edge = tuple((start + end) * 0.5 for start, end in zip(center, endpoint))
            weight = transition(edge)
            if weight == 0.0:
                continue
            tactical = level * NEW_STEP
            error = abs(new_relief.sample(edge) - tactical) * weight
            if error > NEW_STEP:
                return False
        return True

    ramps = add_ramps(tiles, heights, protected, NEW_STEP, fits_edges)
    add_prop_contacts(presentation, old_relief, new_relief, tiles, transition)

    reached = component(tiles, pad_grid)
    missing = [cell for cell in KEEP_ROUTE if cell not in reached]
    print("Standard deck", pad_grid, "Registry", tiles[pad_grid]["height_level"], "sampled range",
          round(min(pad_heights), 6), round(max(pad_heights), 6), "surface", pad["elevation"])
    print("Changed sample", len(differences), "ramps", len(ramps), "connected", len(reached), "missing", missing)
    print("Route points", [(cell, tiles[cell]["height_level"], cell in reached) for cell in KEEP_ROUTE])
    report_error("Old walkable centre residual WE", old_errors)
    new_errors = [abs(new_relief.sample(plane_of(cell)) - NEW_STEP * (
                  tile["height_level"] + (0.5 if tile["ramp_direction"] >= 0 else 0.0)))
                  for cell, tile in tiles.items() if tile["walkable"] and transition(plane_of(cell)) == 1.0]
    report_error("New walkable centre residual WE", new_errors)
    for x, z, axis, threshold in ((-43.8, -38, 0, 4.7), (11.5, -47, 1, 4.1)):
        def width(relief, rise=False):
            measured = 0
            for i in range(-20, 21):
                point = (x + 0.25 * i, z) if axis == 0 else (x, z + 0.25 * i)
                limit = 1.0 + (threshold - 1.0) * 1.5 if rise else threshold
                if relief.meters(*point) < limit:
                    measured += 1
            return measured * 0.25
        print("Fissure cross-section local", x, z, "threshold", threshold, "width metres",
              width(old_relief), "->", width(new_relief, True))
    if missing:
        raise ValueError(f"Published Aschental routes disconnected: {missing}")
    return after


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Unmodified 1.0x Aschental JSON from the previous release")
    parser.add_argument("--output", type=Path, default=MAP_PATH)
    parser.add_argument("--history", type=Path, default=DELTA_PATH)
    args = parser.parse_args()
    before = json.loads(args.source.read_bytes())
    if before["map_name"] != "satellite_crash_site" or before["regional_height_step"] != STEP or (
        before["place_presentation"]["aschental_reference"].get("scene") != PREFIX + "terrain.scn"
    ):
        raise ValueError("Source must be the published Aschental reference revision before 1.5x")
    new_path = SOURCES / "heightmap_150.f32"
    after = build(before, Relief(SOURCES / "heightmap.f32"),
                  Relief(new_path, HEIGHTMAP_150_SHA))
    previous = history(before, after, PREVIOUS_FINGERPRINT)
    previous.update(kind=HISTORY_KIND, regional_height_step=STEP)
    write_json(args.output, after)
    write_json(args.history, previous)


if __name__ == "__main__":
    main()
