"""Place the pump station in the authored Aschental dry valley without resizing the hex map."""

import json
from math import sqrt
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
MAP_PATH = PROJECT / "maps/satellite_crash_site.json"
PIPE_PATH = PROJECT / "data/reference/aschental_pipe_cells.json"
HEX_NEIGHBORS = ((1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1))
SCALE = 0.2908 * 4.0
ROW = -6
ROW_HEIGHT = sqrt(3) / 2
ORIGIN_X = -4.75
ORIGIN_Z = ROW * ROW_HEIGHT + 2.0 * SCALE
POD_SCALE = 13.6 / SCALE
POD_X = -5.95 + 0.08 - 0.4895 * POD_SCALE
FUEL_CENTER = (5.0, 18.1)
FUEL_SCALE = 1.77145 * 4.0
# Measured raw tank mesh spans z +/-0.299072 and x +/-0.499756.
# Under the original quarter-turn those axes swap in the map.
FUEL_HALF_X = 0.299072 * FUEL_SCALE
FUEL_HALF_Z = 0.499756 * FUEL_SCALE


def inside(x, z, rect):
    left, right, back, front = rect
    return left <= x <= right and back <= z <= front


def station_cell(x, z, row):
    """Classify wall, cylindrical equipment and walkable interior on the actual hex centers."""
    pod = (POD_X - POD_SCALE * 0.50, -5.87, -1.60 - POD_SCALE * 0.438, -1.60 + POD_SCALE * 0.367)
    hall = (3.3, 16.30, -6.29, 0.29)
    hub = (-1.15, 3.25, -4.15, 0.15)
    gang = (-6.05, -0.45, -3.18, -0.82)
    front_axis = POD_X + 0.009 * POD_SCALE

    if row == ROW and -9.05 <= x <= 6.05:
        return 0
    if abs(x - front_axis) <= 0.58 and pod[3] - 1.8 <= z <= pod[3] + 1.45:
        return 0
    for rect in (pod, hall, hub, gang):
        left, right, back, front = rect
        if not inside(x, z, (left - .31, right + .31, back - .31, front + .31)):
            continue
        if not inside(x, z, (left + .69, right - .69, back + .69, front - .69)):
            return 3
        return 0
    for rect in (
        (16.9, 22.25, .02, 2.27),
        (17.47, 22.17, -1.99, -.06),
        (1.08, 3.72, 1.40, 3.62),
        (3.55, 5.75, .43, 1.81),
        (-.90, 1.20, 1.93, 3.71),
        (-15.70, -14.90, 2.61, 3.93),
        (8.35, 9.84, -3.03, -.55),
        (11.36, 12.99, -3.03, -.55),
        (.75, 2.04, 15.55, 17.45),
        (-3.15, -1.32, 15.71, 17.67),
        (2.70, 5.20, 16.55, 18.85),
        (-16.24, -13.69, 6.63, 8.19),
    ):
        if inside(x, z, rect):
            return 2
    return None


def build(map_data):
    presentation = map_data["place_presentation"]
    prop = {
        "asset": "aschental_pumpstation",
        "path": "res://art/pumpstation_massprobe/aschental_station.scn",
        "center": [ORIGIN_X, ORIGIN_Z],
        "scale": SCALE,
        "elevation": 0.0,
        "rotation_degrees": 0.0,
        "roof_zones": [
            {"node": "Homepoddach", "bounds": [POD_X - POD_SCALE * .5, -5.87, -6.71, 2.68]},
            {"node": "Gangdach", "bounds": [-5.98, -.43, -3.18, -.82]},
            {"node": "Kreuzungsdach", "bounds": [-1.15, 3.35, -4.15, .16]},
            {"node": "Werkstattdach", "bounds": [3.15, 16.3, -6.29, .29]},
        ],
    }
    presentation["props"] = [old for old in presentation["props"] if old["asset"] != prop["asset"]]
    presentation["props"].append(prop)
    fuel_props = [placed for placed in presentation["props"] if placed.get("asset") == "fuel_unit"]
    if len(fuel_props) != 1:
        raise ValueError("Expected the three-cylinder fuel station by the landing pad")
    fuel_props[0].update(center=list(FUEL_CENTER), scale=FUEL_SCALE)

    pipe_footprint = json.loads(PIPE_PATH.read_bytes())
    pipe_cells = {tuple(cell) for cell in pipe_footprint["blockers"]}
    crossing_cells = {tuple(cell) for cell in pipe_footprint["crossing"]}
    pipe_cover = {(q + dq, r + dr) for q, r in pipe_cells for dq, dr in HEX_NEIGHBORS}
    pipe_cover -= pipe_cells | crossing_cells

    # Gentle unpaved service lane from the landing approach to the station forecourt.
    waypoints = [(8.0, 7.0), (3.5, 6.5), (-6.0, 4.2), (-15.0, 4.7), (-21.0, 3.2)]
    marker_x, marker_z = -15.0, 4.7
    origin = map_data["grid_origin"]
    map_data["markers"]["aschental_pumpstation"] = {
        "x": origin["x"] + 64.0 * (marker_x - marker_z),
        "y": origin["y"] + 32.0 * (marker_x + marker_z),
        "marker_type_id": "objective",
        "name": "Pumpstation",
        "placement_context": "editor_only",
        "symbol": "circle",
    }

    edited, cleared, blocked = 0, 0, 0
    for tile in map_data["tiles"]:
        q, r = tile["grid_position"]["x"], tile["grid_position"]["y"]
        px, pz = q + r * .5, r * ROW_HEIGHT
        lx, lz = (px - ORIGIN_X) / SCALE, (pz - ORIGIN_Z) / SCALE
        fuel = abs(px - FUEL_CENTER[0]) <= FUEL_HALF_X and abs(pz - FUEL_CENTER[1]) <= FUEL_HALF_Z
        grid = (q, r)
        if not (fuel or grid in pipe_cells or grid in pipe_cover or grid in crossing_cells) and not inside(lx, lz, (-19, 23, -8, 19)):
            continue
        if tile["height_level"] != 0:
            if fuel:
                raise ValueError(f"Fuel tank foundation crosses a height step at {(q, r)}")
            continue
        cell = 3 if fuel else station_cell(lx, lz, r)
        lane = any(segment_distance(px, pz, a, b) <= 0.80 for a, b in zip(waypoints, waypoints[1:]))
        if cell is None and grid in pipe_cells:
            if tile.get("object_type_id", "") in ("", "glut_sandstone_04", "frontier_scene_solid"):
                tile.update(object_type_id="frontier_scene_solid", object_height=1, walkable=False,
                            blocks_los=False, cover_value=0, object_rotation_degrees=0, object_scale=1)
                edited += 1
                blocked += 1
            continue
        if cell is None and grid in crossing_cells:
            cell = 0
            lane = True
        if cell is None and not lane:
            if grid in pipe_cover and tile["walkable"] and not tile.get("object_type_id"):
                tile["cover_value"] = max(35, tile["cover_value"])
                edited += 1
            continue
        if tile.get("object_type_id", "") not in ("", "glut_sandstone_04", "frontier_scene_solid"):
            raise ValueError(f"Unreviewed object at {(q, r)}: {tile['object_type_id']}")
        if tile.get("object_type_id") == "glut_sandstone_04":
            cleared += 1
        if cell is not None and cell > 0:
            tile.update(object_type_id="frontier_scene_solid", object_height=cell,
                        walkable=False, blocks_los=True, cover_value=80 if cell == 3 else 55,
                        object_rotation_degrees=0, object_scale=1)
            blocked += 1
        else:
            for field in ("object_type_id", "object_height", "object_rotation_degrees", "object_scale"):
                tile.pop(field, None)
            cover_value = 35 if grid in pipe_cover else 0
            tile.update(walkable=True, blocks_los=False, cover_value=cover_value)
            if lane and tile["surface_type"] == "ground":
                tile["surface_type"] = "sand"
        edited += 1
    print(f"Aschental: {edited} station and lane hexes, {blocked} structure or equipment blockers, {cleared} relocated rock cells")


def segment_distance(x, z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    alpha = min(1.0, max(0.0, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz)))
    return sqrt((x - a[0] - alpha * dx) ** 2 + (z - a[1] - alpha * dz) ** 2)


if __name__ == "__main__":
    source = json.loads(MAP_PATH.read_bytes())
    build(source)
    MAP_PATH.write_bytes((json.dumps(source, ensure_ascii=False, separators=(",", ":")) + "\n").encode())
