"""Project the recovered Aschental relief onto the active hex map offline."""
import argparse
from array import array
from collections import deque
import copy
import hashlib
import json
import math
from pathlib import Path
import sys

from place_field_fixtures import candidates
from place_field_scale_regional_assets import grid_cells, grid_of, plane_of, protected_cells

CENTER = (-4.75, -2.869752422706632)
SCALE = 1.1632
ELEVATION = 3.75
STEP = 0.75
BOUNDS = (-120.0, -74.0, 260.0, 179.0)
SIZE = 1641
ORIGIN = -205.0
INTERVAL = 0.25
EXPECTED_HEIGHTMAP = "2e0d5f21317357a53fee01312035be6d623b93fd5804db479402fbcac7c1d82d"
HISTORY_KIND = "aschental_reference_terrain_previous"
FIELDS = ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id",
          "height_level", "type_id", "surface_type", "edge_type", "ramp_direction"]
DIRECTIONS = ((1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1))
SEAM_WIDTH = 13.0
VISUAL = {
    "scene": "res://art/aschental_reference/terrain.scn",
    "heightmap": "res://art/aschental_reference/heightmap.f32",
    "center": CENTER,
    "scale": SCALE,
    "elevation": ELEVATION,
    "local_bounds": BOUNDS,
}


def tile_key(tile):
    pos = tile["grid_position"]
    return pos["x"], pos["y"]


def local(point):
    return tuple((coordinate - offset) / SCALE for coordinate, offset in zip(point, CENTER))


def level_at(y):
    return min(16, max(0, math.floor(y / STEP + 0.5)))


def smooth(t):
    x = min(1.0, max(0.0, t))
    return x * x * (3.0 - 2.0 * x)


class Relief:
    def __init__(self, path, expected_sha=EXPECTED_HEIGHTMAP):
        decoded = path.read_bytes()
        if hashlib.sha256(decoded).hexdigest() != expected_sha:
            raise ValueError(f"{path} does not match the reviewed height source")
        self.heights = array("f")
        self.heights.frombytes(decoded)
        if sys.byteorder != "little":
            self.heights.byteswap()
        if len(self.heights) != SIZE * SIZE:
            raise ValueError("Unexpected heightmap dimensions")

    def meters(self, x, z):
        x_float, z_float = (min(SIZE - 1.00001, max(0.0, (v - ORIGIN) / INTERVAL)) for v in (x, z))
        ix, iz = int(x_float), int(z_float)
        tx, tz = x_float - ix, z_float - iz
        i = ix + iz * SIZE
        heights = self.heights
        return (heights[i] * (1.0 - tx) + heights[i + 1] * tx) * (1.0 - tz) + (
            heights[i + SIZE] * (1.0 - tx) + heights[i + SIZE + 1] * tx) * tz

    @staticmethod
    def from_edge(x, z):
        left, top, width, depth = BOUNDS
        return max(left - x, x - left - width, top - z, z - top - depth)

    def sample(self, point):
        return ELEVATION + self.meters(*local(point)) * SCALE


def grade_of(position, tile, relief):
    x, z = local(position)
    distance = relief.from_edge(x, z)
    if distance >= SEAM_WIDTH:
        return None
    y = relief.sample(position)
    base = tile["height_level"] * STEP
    return base + (y - base) * (1.0 - smooth(distance / SEAM_WIDTH))


def remove_old_terrain(tile):
    # The rock layer of the old field profile sells its old massif silhouette.
    # Actual authored objects, station shells and the salvage wreck stay solid.
    object_id = tile.get("object_type_id")
    is_old_rock = object_id == "glut_sandstone_04" or (not object_id and tile.get("surface_type") == "rock")
    if not is_old_rock or tile.get("surface_type") == "water":
        return
    tile.pop("object_type_id", None)
    tile.update(walkable=True, blocks_los=False, object_height=0, cover_value=0)


def apply_relief(tiles, relief):
    sampled = {}
    for grid, tile in tiles.items():
        p = plane_of(grid)
        height = grade_of(p, tile, relief)
        if height is None:
            continue
        sampled[grid] = height
        tile.update(height_level=level_at(height), ramp_direction=-1, edge_type="cliff")
        if relief.from_edge(*local(p)) <= 0.0:
            remove_old_terrain(tile)
            if tile.get("surface_type") in ("ground", "sand") and relief.meters(*local(p)) < -0.46:
                tile["surface_type"] = "sand"
    return sampled


def choose_pad(tiles, presentation, map_data, relief):
    pad = next(pad for pad in presentation["pads"] if pad["id"] == "satellite_pad_01")
    start = pad["center"]
    protected = protected_cells(map_data, {**presentation, "pads": []})
    half_x, half_z = (size * 0.5 + 0.5 for size in pad["size"])
    extent = (-half_x, half_x, -half_z, half_z)
    sample_xz = [(x, z) for x in range(-math.floor(half_x), math.floor(half_x) + 1)
                 for z in range(-math.floor(half_z), math.floor(half_z) + 1)]
    for grid in candidates(start, 46):
        center = plane_of(grid)
        if relief.from_edge(*local(center)) > -14.0:
            continue
        area = grid_cells(center, extent, 0)
        if area & protected:
            continue
        cell = tiles.get(grid)
        if cell is None:
            continue
        level = cell["height_level"]
        if not all((tile := tiles.get(key)) is not None and tile["walkable"]
                   and not tile.get("object_type_id") and tile["height_level"] == level for key in area):
            continue
        heights = [relief.sample((center[0] + x, center[1] + z)) for x, z in sample_xz]
        if max(heights) - min(heights) > 0.48:
            continue
        pad["center"] = [round(v, 7) for v in center]
        pad["elevation"] = round(max(level * STEP, max(heights) + 0.02), 6)
        for key in area:
            tiles[key]["surface_type"] = "ground"
        return grid, area
    raise ValueError(f"No level pad visible in the reviewed terrain near {start}")


def usable(tile):
    return (tile is not None and tile["walkable"] and tile.get("surface_type") != "water"
            and tile.get("object_type_id") != "glut_bridge_deck")


def add_ramps(tiles, heights, protected, step=STEP, fits_edges=None):
    # Sample the original slope and only emit an explicit ramp where opposite
    # low/high sides are one index apart and both physically reach the midpoint.
    ranked = []
    tolerance_scale = step / STEP
    for grid, y in heights.items():
        if grid in protected or not usable(tiles[grid]) or tiles[grid].get("object_type_id"):
            continue
        q, r = grid
        for direction, (dq, dr) in enumerate(DIRECTIONS):
            low, high = (q - dq, r - dr), (q + dq, r + dr)
            lower, higher = tiles.get(low), tiles.get(high)
            if not (usable(lower) and usable(higher)):
                continue
            bottom, top = lower["height_level"], higher["height_level"]
            if top - bottom != 1 or not 0 <= bottom < 16:
                continue
            y_low = heights.get(low, bottom * step)
            y_high = heights.get(high, top * step)
            if not (0.06 * tolerance_scale <= y - y_low <= 0.69 * tolerance_scale
                    and 0.06 * tolerance_scale <= y_high - y <= 0.69 * tolerance_scale):
                continue
            error = abs(y - (bottom + 0.5) * step)
            if error <= 0.28 * tolerance_scale and (fits_edges is None or fits_edges(grid, low, high, bottom)):
                ranked.append((error, grid, direction, low, high, bottom))
    ramps = set()
    ends = set()
    for _, key, orientation, low, high, bottom in sorted(ranked):
        if key in ramps or key in ends or low in ramps or high in ramps:
            continue
        tile = tiles[key]
        tile.update(ramp_direction=orientation, edge_type="slope", height_level=bottom)
        ramps.add(key)
        ends.update((low, high))
    return ramps


def prop_contact(entries, before_tiles, after_tiles, relief, shifted_floor_ids):
    for entry in entries:
        point = entry["center"]
        key = grid_of(point)
        if relief.from_edge(*local(point)) >= SEAM_WIDTH or key not in after_tiles:
            continue
        if entry.get("asset") in shifted_floor_ids:
            entry["elevation"] = ELEVATION
            continue
        if "terrain_height_level" in entry:
            entry["terrain_height_level"] = after_tiles[key]["height_level"]
        else:
            old_base = before_tiles[key]["height_level"] * STEP
            elevation = grade_of(point, before_tiles[key], relief)
            entry["elevation"] = round(entry.get("elevation", old_base) + elevation - old_base, 6)


def endpoint(tile, heading):
    ramp = tile.get("ramp_direction", -1)
    if ramp < 0:
        return 2 * tile["height_level"]
    if ramp == heading:
        return 2 * (tile["height_level"] + 1)
    if (ramp + 3) % 6 == heading:
        return 2 * tile["height_level"]
    return 2 * tile["height_level"] + 1


def component(tiles, start):
    visited = {start}
    hanging = deque([start])
    while hanging:
        q, r = key = hanging.popleft()
        tile = tiles[key]
        for heading, (dq, dr) in enumerate(DIRECTIONS):
            neighbor = q + dq, r + dr
            if neighbor in visited or not usable(tiles.get(neighbor)):
                continue
            if endpoint(tile, heading) != endpoint(tiles[neighbor], (heading + 3) % 6):
                continue
            visited.add(neighbor)
            hanging.append(neighbor)
    return visited


def build(before, relief):
    result = copy.deepcopy(before)
    tiles = {tile_key(tile): tile for tile in result["tiles"]}
    source_tiles = {tile_key(tile): tile for tile in before["tiles"]}
    presentation = result["place_presentation"]
    presentation["aschental_reference"] = VISUAL
    sampled = apply_relief(tiles, relief)
    pad, pad_cells = choose_pad(tiles, presentation, result, relief)
    protected = pad_cells | protected_cells(result, {**presentation, "pads": []})
    protected |= {(-18, 0), (-20, 3), (-13, -6), (-5, -6), (4, -6), (6, 9), (7, 8)}
    ramps = add_ramps(tiles, sampled, protected)
    prop_contact(presentation.get("structures", []) + presentation.get("props", []),
                 source_tiles, tiles, relief, {"aschental_pumpstation"})
    reached = component(tiles, pad)
    print("New Aschental pad", pad, "floor", presentation["pads"][0]["elevation"],
          "patch", len(sampled), "ramps", len(ramps), "connected", len(reached))
    for label, keys in [("station", [(-20, 3), (-18, 0), (4, -6), (6, 9), (7, 8)]),
                        ("salvage", [(111, -48), (132, -49)]), ("satellite", [(-86, 6)])]:
        print(label, [(key, tiles[key]["height_level"], key in reached) for key in keys])
    return result


def history(before, after, fingerprint):
    former = {tile_key(t): t for t in before["tiles"]}
    records = []
    for tile in after["tiles"]:
        key = tile_key(tile)
        previous = former[key]
        if any(tile.get(field) != previous.get(field) for field in FIELDS):
            records.append([*key, *(previous.get(field) for field in FIELDS)])
    return dict(map_id=before["map_name"], fingerprint=fingerprint, kind=HISTORY_KIND,
                fields=FIELDS, tiles=records, presentation=before["place_presentation"])


def write_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n",
                    encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("heightmap", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("history", type=Path)
    parser.add_argument("fingerprint")
    opts = parser.parse_args()
    before = json.loads(opts.source.read_bytes())
    if before["map_name"] != "satellite_crash_site" or "aschental_reference" in before["place_presentation"]:
        parser.error("The source must be the archived Aschental map before the reference relief")
    after = build(before, Relief(opts.heightmap))
    write_json(opts.output, after)
    write_json(opts.history, history(before, after, opts.fingerprint))


if __name__ == "__main__":
    main()
