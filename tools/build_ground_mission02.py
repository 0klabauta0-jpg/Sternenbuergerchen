"""Ground Mission 02 "Relay Ridge" (14.11.2026): rebuilt 128 x 128 map.

Replaces the old mixed-theme map with its station-floor block by a frontier
map in the Windbruch style: a relay site on a rock plateau, two landing
fields, a tarred road up two ramps, trails over the side ramps and a dry
riverbed. Grid, markers, patrol routes and enemy team data are taken unchanged
from the old map (now maps/Ground_Mission02_128x128_legacy_theme_fixture.json),
so the scenario data/mission_scenarios/ground_mission02_128x128.json keeps
working as it is.

Run:  python3 tools/build_ground_mission02.py

05.12.2026 (KARTE_GM02_RECHTECK): the map is an odd-r offset rectangle, plane x in [X0, X0 + 128),
rows 0..127 (Iso view: edges parallel to the building edges). The shipped map carries later tool passes
(pads, outpost sites, plateau paths), so it is reshaped in place, not rebuilt:
      python3 tools/build_ground_mission02.py --reshape-offset
keeps every existing cell byte-identical, re-evaluates only the rim bands (old slanted edges, new straight edges), fills the new cells
with this generator's rules and is idempotent. The row offset comes from
scripts/tools/reshape_homebase_offset_rows.py (shared converter, not copied).

05.12.2026 (L2, LOBBY_LANDEPRUEFUNG): two landing sites in reach of the flak "Hagel", also an in-place pass:
      python3 tools/build_ground_mission02.py --landing-sites
Idempotent (place_world.landing_sites). Sites and crest are placed relative to Hagel's authored cell, never to the
map edge. The result lives in place_presentation.air_defense_landing_sites (absolute cell + plane centre, read by the
verifiers): a later pass that shifts the content (resize) must shift these entries with props, pads and markers.

05.12.2026 (GM02_WACHSEN_512X256): the map grows to the regional size 512 x 256 (odd-r, columns -152..359, rows
-64..191), around the outside only, no shift, again in place:
      python3 tools/build_ground_mission02.py --grow-512x256
Run order of the shipped map: main -> --reshape-offset -> --landing-sites -> --grow-512x256 -> --place-scales (a plain
rebuild loses the decks, outposts, L2 sites and the grown country).

05.12.2026 (MODELLGROESSEN_ZENTRAL, Restplan Teil 2): model sizes move from the map into the catalogue, in place:
      python3 tools/build_ground_mission02.py --place-scales
Rewrites only place_presentation (props[].scale -> field_metres + factor, outpost_field_sites scales removed) with the
shared tools/place_scales_to_catalog.py; visible sizes stay the same. Idempotent.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_windbruch_outpost as wb  # shared hex, noise, ramp and asset helpers
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts" / "tools"))
import reshape_homebase_offset_rows as offset_rows  # shared odd-r row offset

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "maps" / "Ground_Mission02_128x128.json"
LEGACY = ROOT / "maps" / "Ground_Mission02_128x128_legacy_theme_fixture.json"
SIZE = 128
X0 = 40          # first offset column: plane x in [40, 168) holds every authored point with 12+ cells to spare
# Offset rectangles (first column, first row, columns, rows). GRID is the one border() and cells() work on; the in-place
# passes set it from the map they read (use_grid_of), so each pass sees the rim of the map as it stands.
OLD_GRID = (X0, 0, SIZE, SIZE)                     # 05.12.2026 KARTE_GM02_RECHTECK
GROWN_GRID = (X0 - 192, -64, 512, 256)             # 05.12.2026 GM02_WACHSEN_512X256: old content centred, no shift
GRID = GROWN_GRID
SQ3H = wb.SQ3H
DIRS = wb.DIRS
plane, cell_at, fbm, blob, dist = wb.plane, wb.cell_at, wb.fbm, wb.blob, wb.dist_to_polyline

RIVERBED = [(26, 14), (48, 36), (70, 54), (88, 72), (100, 90), (110, 112)]
PLATEAU = (128.0, 69.0, 25.0, 17.5)           # relay plateau: centre x, z, radii
KNOLL = (132.5, 65.5, 4.6, 3.2)               # pedestal of the relay dish
# name, plane point below the cliff, uphill direction, band width, base level
RAMPS = [
    ("westrampe", (99.0, 71.0), 0, 4, 0),
    ("nordrampe", (123.5, 46.0), 5, 4, 0),
    ("suedsteig", (118.0, 93.0), 1, 2, 0),
    ("oststeig", (160.0, 73.6), 3, 2, 0),
]
PADS = [
    {"id": "gm02_pad_alpha", "center": (63.9, 91.4), "size": (6.2, 5.2), "name": "LZ · ALPHA"},
    {"id": "gm02_pad_bravo", "center": (130.6, 28.2), "size": (6.2, 5.2), "name": "LZ · BRAVO"},
]
YARD = (121.0, 70.2)
ROADS = [
    [(67.4, 90.1), (80.0, 88.4), (90.0, 79.6), "foot:westrampe"],
    ["head:westrampe", (111.0, 71.0), YARD],
    [(127.0, 29.4), (125.0, 38.0), "foot:nordrampe"],
    ["head:nordrampe", (126.6, 58.0), (124.0, 66.0), YARD],
    [YARD, (131.0, 73.4), (136.0, 76.2)],
]
TRAILS = [
    [(68.0, 92.0), (86.0, 97.0), (104.0, 96.5), "foot:suedsteig"],
    ["head:suedsteig", (121.0, 83.0), (124.0, 74.0)],
    [(128.0, 30.5), (150.0, 44.0), (166.0, 62.0), "foot:oststeig"],
    ["head:oststeig", (148.0, 76.0), (138.0, 77.0)],
    [(82.0, 62.4), (101.0, 79.7)],
    [(128.0, 55.4), (128.0, 62.4), (117.0, 71.0)],
    [(136.0, 76.2), (143.0, 81.4)],
    [(120.0, 83.1), (125.0, 71.0)],
]
# The two air-defence vehicles (own designs, art/flugabwehr_kit_20261114): long axis along X, cab towards -X.
FA = "res://Assets/curated/flugabwehr_kit_20261114/"
wb.ASSETS.update({"hagel": (FA + "fa_hagel.glb", 1.6, 0.75, 3, True, 80), "donnerkeil": (FA + "fa_donnerkeil.glb", 1.6, 0.75, 3, True, 80)})
# (asset, x, z, rotation, scale); kit pieces face +Z at rotation 0
PROPS = [
    # relay site on the plateau
    ("comm_dish", 132.5, 65.3, 0, 1.0),
    ("container_hall", 115.4, 64.4, 0, 1.0),
    ("hull_hab", 114.6, 76.6, 10, 1.0),
    ("power", 127.6, 76.4, 0, 1.0),
    ("solar", 126.6, 81.4, 0, 1.0),
    ("solar", 129.8, 81.8, 0, 1.0),
    ("container_orange", 118.6, 67.6, 90, 1.0),
    ("container_petrol", 131.8, 59.6, 20, 1.0),
    ("crates", 119.4, 61.4, 0, 1.0),
    ("barrels", 119.4, 73.4, 0, 1.0),
    ("crates", 129.6, 69.2, 0, 1.0),
    # air-defence corner: flak truck "Hagel" and missile truck "Donnerkeil" either side of the objective
    ("hagel", 138.6, 74.4, 18, 1.0),
    ("donnerkeil", 133.2, 79.0, -14, 1.0),
    ("container_stack", 142.4, 73.0, -20, 1.0),
    ("power", 144.6, 72.6, 90, 1.0),
    ("crates", 130.4, 77.6, 0, 1.0),
    ("barrels", 137.6, 80.4, 0, 1.0),
    ("container_petrol", 146.6, 80.0, 60, 1.0),
    # landing fields
    ("fuel_unit", 59.4, 95.6, 90, 0.35),
    ("container_orange", 68.6, 94.6, 30, 1.0),
    ("crates", 66.4, 87.4, 0, 1.0),
    ("barrels", 60.4, 87.6, 0, 1.0),
    ("container_petrol", 135.4, 31.4, -20, 1.0),
    ("crates", 133.0, 24.6, 0, 1.0),
    ("barrels", 127.4, 25.4, 0, 1.0),
    # along the routes
    ("wreck_wing", 95.5, 64.0, 35, 1.0),
    ("wreck_engine", 90.5, 61.0, -20, 1.0),
    ("container_stack", 104.6, 75.6, 15, 1.0),
    ("crates", 103.4, 67.4, 0, 1.0),
    ("container_orange", 121.4, 50.4, 70, 1.0),
    ("barrels", 127.4, 49.6, 0, 1.0),
    ("wreck_wing", 146.4, 50.6, -60, 1.0),
    ("crates", 113.4, 91.4, 0, 1.0),
    ("container_petrol", 76.4, 84.6, 10, 1.0),
]


def cells(grid=None):
    col_min, row_min, cols, rows = grid or GRID
    return [(q, r) for r in range(row_min, row_min + rows) for q in offset_rows.offset_q_range(r, col_min, cols)]


def border(q: int, r: int, grid=None) -> int:
    col_min, row_min, cols, rows = grid or GRID
    col = q + r // 2 - col_min                             # odd-r offset column
    row = r - row_min
    return min(col, cols - 1 - col, row, rows - 1 - row)


def use_grid_of(data) -> None:
    """Set GRID to the offset rectangle the map declares (parallelogram maps: the first rectangle)."""
    global GRID
    world = data.get("place_world", {})
    if world.get("layout") == "odd_r_offset":
        GRID = (world["offset_min"][0], world["offset_min"][1], world["offset_size"][0], world["offset_size"][1])
    else:
        GRID = OLD_GRID


def design_level(q: int, r: int) -> int:
    x, z = plane(q, r)
    level = 0
    if blob(x, z, *PLATEAU, 311) > 0.0:
        level = 2
    if blob(x, z, *KNOLL, 313, 0.1) > 0.0:
        level = 4
    # the ridge that gives the place its name: behind and east of the relay
    for cx, cz, rx, rz, lv, seed in ((146.0, 56.0, 13.0, 4.5, 4, 317), (149.0, 55.0, 6.0, 2.2, 6, 319),
                                     (104.0, 52.0, 9.0, 5.0, 2, 331), (106.0, 51.0, 4.0, 2.2, 4, 337),
                                     (84.0, 104.0, 10.0, 4.0, 2, 347), (60.0, 60.0, 8.0, 5.0, 2, 349),
                                     (58.0, 59.0, 3.4, 2.2, 4, 353), (150.0, 96.0, 9.0, 5.0, 2, 359),
                                     (96.0, 30.0, 10.0, 5.0, 2, 367), (160.0, 38.0, 8.0, 5.0, 2, 373),
                                     (40.0, 42.0, 6.0, 4.0, 2, 379), (44.0, 78.0, 6.0, 4.0, 2, 383)):
        if blob(x, z, cx, cz, rx, rz, seed, 0.18) > 0.0:
            level = max(level, lv)
    edge = border(q, r)
    rim = edge - 2.5 - 4.5 * fbm(x * 0.07, z * 0.07, 389)
    if rim < 0.0 or edge < 2:
        level = max(level, 4 if rim < -1.8 else 2)
    if dist(x, z, RIVERBED) < 2.6 + 0.9 * fbm(x * 0.11, z * 0.11, 397) and blob(x, z, *PLATEAU, 311) <= 0.0 and edge >= 2:
        level = 0
    for pad in PADS:
        px, pz = pad["center"]
        if abs(x - px) < pad["size"][0] * 0.5 + 3.0 and abs(z - pz) < pad["size"][1] * 0.5 + 3.0:
            level = 0
    return level


def main() -> None:
    wb.ORIGIN = (0.0, 0.0)
    wb.RAMPS = RAMPS
    legacy = json.loads(LEGACY.read_text(encoding="utf-8"))
    markers = legacy["markers"]

    def marker_plane(m):
        return (m["x"] / 128.0 + m["y"] / 64.0, m["y"] / 64.0 - m["x"] / 128.0)

    points = {name: marker_plane(m) for name, m in markers.items()}
    patrols = {name: [marker_plane(p) for p in pts] for name, pts in legacy["patrol_paths"].items()}
    levels = {cell: design_level(*cell) for cell in cells()}
    # every authored point stands on flat ground of its surroundings
    for name, (x, z) in list(points.items()) + [(k, p) for k, pts in patrols.items() for p in pts]:
        c = cell_at(x, z)
        want = 2 if blob(x, z, *PLATEAU, 311) > -0.12 else 0
        for dq in range(-2, 3):
            for dr in range(-2, 3):
                n = (c[0] + dq, c[1] + dr)
                if n in levels and abs(dq + dr) <= 2 and border(*n) >= 2:
                    levels[n] = want
    for _ in range(3):                                   # no one-cell needles or pits
        for (q, r), lv in list(levels.items()):
            around = [levels.get((q + dq, r + dr), lv) for dq, dr in DIRS]
            if sum(1 for v in around if v == lv) <= 1:
                levels[(q, r)] = max(set(around), key=around.count)
    ramps, owner = wb.carve_ramps(levels)
    spec = {name: (direction, width) for name, _, direction, width, _ in RAMPS}

    def band(name, k):
        direction, width = spec[name]
        first = owner[name][0]
        dq, dr = DIRS[direction]
        lq, lr = DIRS[(direction + 4) % 6]
        half = width // 2
        return [(first[0] + i * lq + k * dq, first[1] + i * lr + k * dr) for i in range(-half, width - half)]

    def anchor(p):
        if isinstance(p, str):
            kind, name = p.split(":")
            cells = band(name, -2 if kind == "foot" else 4)
            return plane(*cells[len(cells) // 2])
        return p

    roads, trails = set(), set()
    for line in ROADS:
        wb.stroke(roads, [anchor(p) for p in line])
    for name in ("westrampe", "nordrampe"):
        for k in range(-2, 5):
            for c in band(name, k)[1:3]:
                roads.add(c)
    for line in TRAILS:
        wb.stroke(trails, [anchor(p) for p in line])
    for name in ("suedsteig", "oststeig"):
        for k in range(-2, 5):
            trails.add(band(name, k)[len(band(name, k)) // 2])
    roads = {c for c in roads if c in levels}
    trails = {c for c in trails if c in levels and c not in roads}
    # a road or trail never crosses a cliff except on its ramp
    for c in list(roads | trails):
        if c not in ramps and levels[c] not in (0, 2):
            levels[c] = 2 if blob(*plane(*c), *PLATEAU, 311) > -0.1 else 0

    surfaces = {}
    for cell, lv in levels.items():
        x, z = plane(*cell)
        surface = "ground"
        if lv >= 2 and fbm(x * 0.2, z * 0.2, 131) > 0.05:
            surface = "rock"
        if lv == 0 and dist(x, z, RIVERBED) < 2.2 + 0.8 * fbm(x * 0.15, z * 0.15, 137):
            surface = "sand"
        if lv == 0 and fbm(x * 0.035, z * 0.035, 271) > 0.6:
            surface = "sand"
        if cell in trails:
            surface = "sand"
        if cell in roads:
            surface = "road"
        for pad in PADS:
            px, pz = pad["center"]
            if abs(x - px) < pad["size"][0] * 0.5 + 0.3 and abs(z - pz) < pad["size"][1] * 0.5 + 0.3:
                surface = "road"
        surfaces[cell] = surface

    props, solids = [], {}
    for asset, x, z, rot, scale in PROPS:
        path, half_w, half_d, height, los, cover = wb.ASSETS[asset]
        props.append({"asset": asset, "center": [x, z], "path": path, "scale": scale, "rotation_degrees": rot,
                      "elevation": levels[cell_at(x, z)] * 0.75})
        c, sn = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        q0, r0 = cell_at(x, z)
        reach = int(math.ceil(max(half_w, half_d) * scale)) + 2
        for dq in range(-reach, reach + 1):
            for dr in range(-reach, reach + 1):
                cell = (q0 + dq, r0 + dr)
                if cell not in levels:
                    continue
                px, pz = plane(*cell)
                lx, lz = (px - x) * c - (pz - z) * sn, (px - x) * sn + (pz - z) * c
                if abs(lx) <= half_w * scale and abs(lz) <= half_d * scale:
                    solids[cell] = (height, los, cover)
    blocked_route = sorted(c for c in solids if c in roads or c in trails or c in ramps)
    if blocked_route:
        raise SystemExit("props block route cells: %s" % [tuple(round(v, 1) for v in plane(*c)) for c in blocked_route])

    keep_clear = set(roads) | set(trails) | set(ramps)
    for name in spec:
        for k in range(-3, 6):
            keep_clear.update(band(name, k))
    for x, z in list(points.values()) + [p for pts in patrols.values() for p in pts]:
        mq, mr = cell_at(x, z)
        keep_clear.update((mq + dq, mr + dr) for dq in range(-2, 3) for dr in range(-2, 3))
    near_solid = {(q + dq, r + dr) for (q, r) in solids for dq in range(-1, 2) for dr in range(-1, 2)}
    rocks = {}
    for cell, lv in levels.items():
        x, z = plane(*cell)
        if cell in keep_clear or cell in near_solid or surfaces[cell] == "road":
            continue
        if any(abs(x - p["center"][0]) < p["size"][0] * 0.5 + 1.6 and abs(z - p["center"][1]) < p["size"][1] * 0.5 + 1.6 for p in PADS):
            continue
        if math.hypot(x - YARD[0], z - YARD[1]) < 7.0:
            continue
        chance = 0.5 if wb.value_noise(x * 0.31, z * 0.31, 151) > 0.8 else 0.0
        if any(levels.get((cell[0] + dq, cell[1] + dr), lv) >= lv + 2 for dq, dr in DIRS):
            chance = max(chance, 0.10)
        if surfaces[cell] == "sand":
            chance *= 0.35
        if wb._hash(cell[0], cell[1], 163) < chance:
            rocks[cell] = (round(0.82 + 0.4 * wb._hash(cell[0], cell[1], 167), 3), int(wb._hash(cell[0], cell[1], 173) * 360))

    tiles = []
    for (q, r), lv in sorted(levels.items(), key=lambda kv: (kv[0][1], kv[0][0])):
        ramp = ramps.get((q, r), -1)
        tile = {"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": lv,
                "surface_type": surfaces[(q, r)], "edge_type": "slope" if ramp >= 0 else "cliff", "ramp_direction": ramp,
                "walkable": True, "blocks_los": False, "cover_value": 0}
        if (q, r) in solids and ramp < 0:
            height, los, cover = solids[(q, r)]
            tile.update({"walkable": False, "blocks_los": los, "cover_value": cover, "object_height": height,
                         "object_type_id": "frontier_scene_solid", "object_rotation_degrees": 0.0, "object_scale": 1.0})
        elif (q, r) in rocks:
            scale, rot = rocks[(q, r)]
            tile.update({"walkable": False, "blocks_los": True, "cover_value": 55, "object_height": 2,
                         "object_type_id": "glut_sandstone_04", "object_rotation_degrees": rot, "object_scale": scale})
        tiles.append(tile)

    by_cell = {(t["grid_position"]["x"], t["grid_position"]["y"]): t for t in tiles}

    def endpoint(tile, neighbour):
        if tile["ramp_direction"] < 0:
            return float(tile["height_level"])
        dq, dr = DIRS[tile["ramp_direction"]]
        delta = (neighbour[0] - tile["grid_position"]["x"], neighbour[1] - tile["grid_position"]["y"])
        return tile["height_level"] + (1.0 if delta == (dq, dr) else 0.0 if delta == (-dq, -dr) else 0.5)

    start = cell_at(*points["spawn_alpha"])
    seen, queue = {start}, [start]
    while queue:
        cur = queue.pop()
        for dq, dr in DIRS:
            nxt = (cur[0] + dq, cur[1] + dr)
            if nxt in seen or nxt not in by_cell or not by_cell[nxt]["walkable"]:
                continue
            if abs(endpoint(by_cell[cur], nxt) - endpoint(by_cell[nxt], cur)) < 1e-6:
                seen.add(nxt)
                queue.append(nxt)
    problems = ["%s at %s unreachable (level %d)" % (name, cell_at(x, z), levels[cell_at(x, z)])
                for name, (x, z) in list(points.items()) + [(k, p) for k, pts in patrols.items() for p in pts]
                if cell_at(x, z) not in seen]
    problems += ["ramp %s end unreachable" % name for name in spec for k in (-2, 4) if band(name, k)[len(band(name, k)) // 2] not in seen]
    if problems:
        raise SystemExit("\n".join(problems))

    data = {
        "tactical_grid_rules": "hex_tactical_v1", "grid_topology": "hex_axial_v1", "map_name": legacy["map_name"],
        "mission_slot_count": legacy["mission_slot_count"], "grid_origin": {"x": 0, "y": 0}, "grid_size": {"x": GRID[2], "y": GRID[3]},
        "tile_size": legacy["tile_size"], "terrain_visual_theme_id": "frontier_illustrated_v1",
        "regional_height_step": 0.75, "regional_terrain_version": 3, "terrain_height_rules": "explicit_hex_ramps_v1",
        "place_world": {"id": "relay_ridge", "kind": "frontier_mission_map", "version": 2, "seed": "mission:gm02-relay-ridge"},
        "enemy_team_configs": legacy["enemy_team_configs"], "patrol_paths": legacy["patrol_paths"], "markers": markers,
        "place_presentation": {
            "initial_camera_size": 24.0,
            "pads": [{"id": p["id"], "center": list(p["center"]), "size": list(p["size"]), "name": p["name"]} for p in PADS],
            "structures": [], "props": props},
        "tiles": tiles,
    }
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    counts = {}
    for t in tiles:
        counts[t["surface_type"]] = counts.get(t["surface_type"], 0) + 1
    print("tiles", len(tiles), "surfaces", counts, "ramp cells", len(ramps), "props", len(props), "rocks", len(rocks), "reachable", len(seen))
    for name, (x, z) in points.items():
        print("marker", name, cell_at(x, z), "level", levels[cell_at(x, z)])


# ------------------------------------------------------------ odd-r reshape of the shipped map
OLD_RIM_BAND = 8          # old slanted edges q = 0 / q = 127: the generator's rim reaches at most 7 cells
PROTECT = 2               # hex steps kept untouched around authored content


def rock_fields(cell):
    """Generator rock rule without object_scale: model sizes are kept centrally (Modellgroessen zentral)."""
    return {"walkable": False, "blocks_los": True, "cover_value": 55, "object_height": 2,
            "object_type_id": "glut_sandstone_04", "object_rotation_degrees": int(wb._hash(cell[0], cell[1], 173) * 360)}


def authored_cells(data, old):
    """Cells of markers, patrol points, pads, roads, ramps and placed structures, grown by PROTECT steps."""
    def marker_cell(m):
        return cell_at(m["x"] / 128.0 + m["y"] / 64.0, m["y"] / 64.0 - m["x"] / 128.0)
    seed = {marker_cell(m) for m in data["markers"].values()}
    seed |= {marker_cell(p) for pts in data["patrol_paths"].values() for p in pts}
    for cell, t in old.items():
        x, z = plane(*cell)
        if t["surface_type"] == "road" or t["ramp_direction"] >= 0 or t.get("object_type_id", "") not in ("", "glut_sandstone_04"):
            seed.add(cell)
        for pad in data["place_presentation"].get("pads", []):
            (px, pz), (sx, sz) = pad["center"], pad["size"]
            if abs(x - px) <= sx * 0.5 + 1.0 and abs(z - pz) <= sz * 0.5 + 1.0:
                seed.add(cell)
    grown = set(seed)
    for _ in range(PROTECT):
        grown |= {(q + dq, r + dr) for q, r in grown for dq, dr in DIRS}
    return grown


def reshape_offset() -> None:
    data = offset_rows.load_json(OUT)
    if offset_rows.is_offset_layout(data):
        print("GM02 already odd-r offset rows")
        return
    use_grid_of(data)
    wb.ORIGIN = (0.0, 0.0)
    old = {offset_rows.tile_key(t): t for t in data["tiles"]}
    target = set(cells(OLD_GRID))
    protected = authored_cells(data, old)
    # old slanted rim (q = 0 / 127) goes, the rim along the new straight edges comes, on kept cells too
    band = {c for c in old if c in target and min(min(c[0], SIZE - 1 - c[0]), border(*c)) < OLD_RIM_BAND and c not in protected}
    fresh = target - set(old)
    rework = band | fresh
    levels = {c: old[c]["height_level"] for c in target if c in old}
    levels.update({c: design_level(*c) for c in rework})
    for _ in range(3):                                   # no one-cell needles or pits, as in main()
        for c in sorted(rework):
            around = [levels.get((c[0] + dq, c[1] + dr), levels[c]) for dq, dr in DIRS]
            if sum(1 for v in around if v == levels[c]) <= 1:
                levels[c] = max(set(around), key=around.count)
    solid = {c for c, t in old.items() if t.get("object_type_id", "") not in ("", "glut_sandstone_04")}
    near_solid = {(q + dq, r + dr) for (q, r) in solid for dq in range(-1, 2) for dr in range(-1, 2)}

    def generated(c):
        lv = levels[c]
        x, z = plane(*c)
        surface = "ground"
        if lv >= 2 and fbm(x * 0.2, z * 0.2, 131) > 0.05:
            surface = "rock"
        if lv == 0 and dist(x, z, RIVERBED) < 2.2 + 0.8 * fbm(x * 0.15, z * 0.15, 137):
            surface = "sand"
        if lv == 0 and fbm(x * 0.035, z * 0.035, 271) > 0.6:
            surface = "sand"
        tile = {"grid_position": {"x": c[0], "y": c[1]}, "type_id": "ground_flat", "height_level": lv,
                "surface_type": surface, "edge_type": "cliff", "ramp_direction": -1,
                "walkable": True, "blocks_los": False, "cover_value": 0}
        chance = 0.5 if wb.value_noise(x * 0.31, z * 0.31, 151) > 0.8 else 0.0
        if any(levels.get((c[0] + dq, c[1] + dr), lv) >= lv + 2 for dq, dr in DIRS):
            chance = max(chance, 0.10)
        if surface == "sand":
            chance *= 0.35
        if c not in protected and c not in near_solid and wb._hash(c[0], c[1], 163) < chance:
            tile.update(rock_fields(c))
        return tile

    def same(a, b):
        keys = ("height_level", "surface_type", "walkable", "object_type_id")
        return all(a.get(k) == b.get(k) for k in keys)

    replaced = 0
    for i, t in enumerate(data["tiles"]):
        c = offset_rows.tile_key(t)
        if c in band:
            new = generated(c)
            if not same(new, t):
                data["tiles"][i] = new
                replaced += 1
    tiles, stats = offset_rows.reshape_rows(data["tiles"], *OLD_GRID, lambda q, r: generated((q, r)))
    data["tiles"] = tiles
    offset_rows.mark_offset_layout(data, *OLD_GRID)
    data["place_world"]["reshape"] = "KARTE_GM02_RECHTECK_2026_12_05: Parallelogramm -> versetzte Zeilen, Bestandsfelder unveraendert, alter Schraegrand neu bewertet"
    offset_rows.save_json(OUT, data)
    print("GM02 odd-r", stats, "band", len(band), "band cells re-evaluated", replaced, "protected", len(protected))


# ------------------------------------------------------------ L2: two landing sites in reach of the flak "Hagel"
# Task docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md (L2). Run once on the shipped map (idempotent):
#       python3 tools/build_ground_mission02.py --landing-sites
# Hagel moves to the east edge of the relay plateau. Then
#   site 1 "offen"   : the open plateau ground west of Hagel, same level, nothing in between (the small knoll that
#                      stood there is levelled; the relay dish keeps its own place north of it),
#   site 2 "gedeckt" : the low basin south-east below the plateau, behind a rock crest at the plateau foot.
# The crest hides the basin from Hagel's gun mount for a low approach (path "tief", terrain masking). A normal
# approach has no terrain masking today (air_defense_approach_plan.build_volleys): there the two sites differ by
# distance and approach line only.
# Decorative props that stood on a clearing or in Hagel's new place are moved to the nearest free spot; roads,
# ramps, decks, the relay objective and the other markers stay where they are; the AA crew markers move with Hagel.
# Everything below is placed relative to the anchor: Hagel's cell as authored, before it moves (today axial (93,84)).
# The map edge never enters a coordinate, so a later resize/shift of the content keeps the sites in place around Hagel.
LANDING_SITES = [
    # id, name, centre cell as axial offset from the anchor, ground level
    {"id": "gm02_hagel_offen", "name": "Freifeld vor Hagel", "offset": (3, -1), "level": 2},          # today (96,83)
    {"id": "gm02_hagel_gedeckt", "name": "Senke hinter dem Felskamm", "offset": (15, 15), "level": 0},  # today (108,99)
]
# Rock crest at the plateau foot between Hagel and the basin: ground in this plane box (one hex row, plane offsets from
# the anchor's plane point) is raised to level 4, except next to the east ramp, on the clearings and on roads.
CREST_BOX = ((16.0, 31.0), (3.0538661, 3.9538661))
CREST_LEVEL = 4
# Measured hull raster of the field-scale dropship (all four approaches, cutlass/buccaneer): it fits a plane box
# of +-8.0 x +-7.8 around the landing cell. One ring more keeps the exit and the landing scatter on clear ground.
SITE_HALF = (8.0, 7.8)
SITE_RING = 1
# Axial cell offsets the two vehicles travel (whole cells, so their blocked cells move with them unchanged).
BATTERY_MOVES = {"hagel": (16, -1)}
AA_MARKERS = ("spawn_enemy_air_defense", "objective_ridge_aa")   # the battery crew moves with Hagel
MOVABLE_DECOR = ("crates", "barrels", "power", "solar", "container_orange", "container_petrol",
                 "container_stack", "container_stack_oben", "fuel_unit")


def hex_distance(a, b):
    dq, dr = a[0] - b[0], a[1] - b[1]
    return (abs(dq) + abs(dr) + abs(dq + dr)) // 2


def site_cells(cell):
    cx, cz = plane(*cell)
    box = set()
    for dr in range(-12, 13):
        for dq in range(-20, 21):
            x, z = plane(cell[0] + dq, cell[1] + dr)
            if abs(x - cx) <= SITE_HALF[0] + 1e-6 and abs(z - cz) <= SITE_HALF[1] + 1e-6:
                box.add((cell[0] + dq, cell[1] + dr))
    for _ in range(SITE_RING):
        box |= {(q + dq, r + dr) for q, r in box for dq, dr in DIRS}
    return box


def prop_cells(data, tiles):
    """Blocked cells of every prop: solid scene cells that lie within 4 plane units of a prop centre, nearest centre wins."""
    props = data["place_presentation"]["props"]
    owned = {i: set() for i in range(len(props))}
    for cell, t in tiles.items():
        if t.get("object_type_id") != "frontier_scene_solid":
            continue
        x, z = plane(*cell)
        best = min(range(len(props)), key=lambda i: math.hypot(props[i]["center"][0] - x, props[i]["center"][1] - z))
        if math.hypot(props[best]["center"][0] - x, props[best]["center"][1] - z) <= 4.0:
            owned[best].add(cell)
    # stacked props (same centre) share their cells
    for i, p in enumerate(props):
        for j, o in enumerate(props):
            if i != j and p["center"] == o["center"]:
                owned[i] |= owned[j]
    return owned


def world_of_plane(x, z):
    return 64.0 * (x - z), 32.0 * (x + z)


def landing_sites() -> None:
    data = offset_rows.load_json(OUT)
    if data["place_world"].get("landing_sites"):
        print("GM02 landing sites already built")
        return
    use_grid_of(data)
    wb.ORIGIN = (0.0, 0.0)
    tiles = {offset_rows.tile_key(t): t for t in data["tiles"]}
    props = data["place_presentation"]["props"]
    anchor = next(cell_at(*p["center"]) for p in props if p["asset"] == "hagel")
    sites = [dict(s, cell=(anchor[0] + s["offset"][0], anchor[1] + s["offset"][1])) for s in LANDING_SITES]
    owned = prop_cells(data, tiles)
    clear = {}
    for site in sites:
        clear[site["id"]] = site_cells(site["cell"])
    all_clear = set().union(*clear.values())
    margin = set(all_clear)
    for _ in range(2):
        margin |= {(q + dq, r + dr) for q, r in margin for dq, dr in DIRS}

    def marker_cell(m):
        return cell_at(m["x"] / 128.0 + m["y"] / 64.0, m["y"] / 64.0 - m["x"] / 128.0)

    def release(cell):
        t = tiles[cell]
        for key in ("object_height", "object_type_id", "object_rotation_degrees", "object_scale"):
            t.pop(key, None)
        t.update({"walkable": True, "blocks_los": False, "cover_value": 0})

    # 1) the two vehicles travel by whole cells; their crew markers travel with Hagel
    moved = {}
    for i, p in enumerate(props):
        if p["asset"] in BATTERY_MOVES:
            moved[i] = BATTERY_MOVES[p["asset"]]
    for i, p in enumerate(props):
        if p["asset"] in MOVABLE_DECOR and owned[i] & margin:
            moved[i] = None                                      # placed below
    battery_targets = set()
    for i, offset in moved.items():
        if offset is not None:
            battery_targets |= {(q + offset[0], r + offset[1]) for q, r in owned[i]}
    for i, p in enumerate(props):
        if i not in moved and p["asset"] in MOVABLE_DECOR and owned[i] & battery_targets:
            moved[i] = None
    snapshot = {i: {c: dict(tiles[c]) for c in owned[i]} for i in moved}
    for i in moved:
        for c in owned[i]:
            release(c)
    all_owned = set().union(*owned.values())
    for c in all_clear:                                         # rocks and stale prop-less solids leave the clearings
        obj = tiles[c].get("object_type_id")
        if obj == "glut_sandstone_04" or (obj == "frontier_scene_solid" and c not in all_owned):
            release(c)
    for site in sites:
        for c in clear[site["id"]]:
            t = tiles[c]
            if t["ramp_direction"] >= 0 or t.get("object_type_id"):
                raise SystemExit("landing site %s blocked at %s" % (site["id"], c))
            t["height_level"] = site["level"]
            if t["surface_type"] == "rock":
                t["surface_type"] = "ground"
    ramps = {c for c, t in tiles.items() if t["ramp_direction"] >= 0}
    near_ramp = {(q + dq, r + dr) for q, r in ramps for dq, dr in DIRS + [(0, 0)]}
    ax, az = plane(*anchor)
    (x0, x1), (z0, z1) = [(lo + base, hi + base) for (lo, hi), base in zip(CREST_BOX, (ax, az))]
    crest = 0
    for c, t in tiles.items():
        x, z = plane(*c)
        if x0 <= x <= x1 and z0 <= z <= z1 and t["height_level"] in (0, 2) and c not in near_ramp and c not in all_clear                 and t["surface_type"] != "road" and t.get("object_type_id", "glut_sandstone_04") == "glut_sandstone_04" and border(*c) >= 2:
            release(c)
            t["height_level"] = CREST_LEVEL
            t["surface_type"] = "rock"
            crest += 1
    markers = {marker_cell(m) for m in data["markers"].values()}
    markers |= {marker_cell(p) for pts in data["patrol_paths"].values() for p in pts}
    route = {c for c, t in tiles.items() if t["surface_type"] in ("road", "sand") or t["ramp_direction"] >= 0}
    taken = {c for c, t in tiles.items() if t.get("object_type_id")}

    def free(cells, level):
        for c in cells:
            t = tiles.get(c)
            if t is None or t["height_level"] != level or c in margin or c in route or c in markers or border(*c) < 3:
                return False
            if any((c[0] + dq, c[1] + dr) in taken for dq, dr in DIRS + [(0, 0)]):
                return False
        return True

    def place(i, offset):
        p = props[i]
        cells = {(q + offset[0], r + offset[1]): snapshot[i][(q, r)] for q, r in owned[i]}
        for c, old in cells.items():
            t = tiles[c]
            for key in ("walkable", "blocks_los", "cover_value", "object_height", "object_type_id", "object_rotation_degrees", "object_scale"):
                if key in old:
                    t[key] = old[key]
            taken.add(c)
        dx, dz = plane(*offset)
        p["center"] = [round(p["center"][0] + dx, 7), round(p["center"][1] + dz, 7)]

    done = {}
    for i in sorted(moved, key=lambda i: (moved[i] is None, i)):
        p = props[i]
        key = tuple(p["center"])
        if key in done:                                          # stacked twin: same move, cells already placed
            dx, dz = plane(*done[key])
            p["center"] = [round(p["center"][0] + dx, 7), round(p["center"][1] + dz, 7)]
            continue
        level = tiles[cell_at(*p["center"])]["height_level"] if owned[i] else 0
        offset = moved[i]
        if offset is not None:
            target = {(q + offset[0], r + offset[1]) for q, r in owned[i]}
            if target & all_clear or any(tiles[c]["height_level"] != level or c in route for c in target):
                raise SystemExit("%s cannot move to %s" % (p["asset"], offset))
        else:
            q0, r0 = cell_at(*p["center"])
            options = sorted(((dq, dr) for dq in range(-30, 31) for dr in range(-30, 31)),
                             key=lambda o: (hex_distance((0, 0), o), o))
            offset = next((o for o in options if free({(q + o[0], r + o[1]) for q, r in owned[i]}, level)), None)
            if offset is None:
                raise SystemExit("no free spot for %s at %s" % (p["asset"], p["center"]))
        place(i, offset)
        done[key] = offset
    hagel_offset = BATTERY_MOVES["hagel"]
    dx, dz = plane(*hagel_offset)
    for name in AA_MARKERS:
        m = data["markers"][name]
        x, z = m["x"] / 128.0 + m["y"] / 64.0, m["y"] / 64.0 - m["x"] / 128.0
        m["x"], m["y"] = world_of_plane(x + dx, z + dz)
    data["place_presentation"]["air_defense_landing_sites"] = [
        {"id": s["id"], "name": s["name"], "cell": list(s["cell"]), "center": [round(v, 7) for v in plane(*s["cell"])], "level": s["level"]}
        for s in sites]
    data["place_world"]["landing_sites"] = "L2 2026-12-05: zwei Landestellen in Hagel-Reichweite, Flugabwehr-Ecke an die Plateaukante versetzt"
    offset_rows.save_json(OUT, data)
    print("landing sites", [(s["id"], s["cell"]) for s in sites], "crest cells", crest, "props moved", len(moved))
    for i in sorted(moved):
        print("  moved", props[i]["asset"], props[i]["center"])


# ------------------------------------------------------------ GM02_WACHSEN_512X256: grow to the regional size
# Task docs/tasks/GM02_WACHSEN_512X256_2026_12_05.md. Run once on the shipped map (idempotent, place_world.grow):
#       python3 tools/build_ground_mission02.py --grow-512x256
# The map grows around the outside only: the 128 x 128 rectangle (columns 40..167, rows 0..127) sits in the middle of the
# 512 x 256 one (columns -152..359, rows -64..191). Axial cells and plane points stay, so markers, pads, props and
# place_presentation.air_defense_landing_sites keep their values. Kept cells are byte-identical, except the old rim band
# (the generator's rim wall along the old 128 edges, < OLD_RIM_BAND cells), which is re-evaluated like the new cells
# unless it lies next to authored content, an L2 landing site or the L2 crest.
GROW_BAND = OLD_RIM_BAND
# The dry riverbed runs on past the old map in both directions.
RIVERBED_GROWN = [(-70, -52), (-20, -26), (8, -4)] + RIVERBED + [(122, 136), (140, 160), (176, 196)]
# Highlands of the new country: large-scale noise, kept away from the old core so its plains and approaches stay open.
HIGHLAND = ((0.29, 2), (0.41, 4), (0.53, 6))
CORE_FADE = 14            # cells outside the old rectangle over which the highlands fade in
# Wreck fields in the new country, cloned from props of the map (same model, scale, rotation and footprint):
# (name, wanted plane point, [(asset, plane offset)])
WRECK_FIELDS = [
    ("wrackfeld_nord", (176.0, -14.0), [("wreck_wing", (0.0, 0.0)), ("wreck_engine", (4.5, 3.0)), ("crates", (-3.5, 3.5))]),
    ("wrackfeld_ost", (206.0, 46.0), [("wreck_engine", (0.0, 0.0)), ("container_petrol", (4.0, -3.0)), ("barrels", (-3.0, 2.5))]),
    ("wrackfeld_west", (8.0, 96.0), [("wreck_wing", (0.0, 0.0)), ("container_stack", (-5.0, 2.5)), ("crates", (3.5, 3.0))]),
]
# The red patrol's outer loop: from its spawn down the north ramp, out over the new north and east country, back to the
# plateau and on along the old ground route towards the west deck. Wanted plane points; each snaps to the nearest cell
# that is reachable from the landing field.
OUTER_ROUTE_ID = "aussenkamm_route"
OUTER_ROUTE = [(128.0, 55.4), (126.0, 30.0), (150.0, -6.0), (180.0, -22.0), (206.0, 6.0), (204.0, 40.0), (178.0, 56.0),
               (128.0, 55.4)]


def outer_level(c) -> int:
    """Generator level for a cell of the grown map: core landforms and rim (design_level) plus the new highlands."""
    q, r = c
    x, z = plane(q, r)
    level = design_level(q, r)
    col = q + r // 2
    outside = max(OLD_GRID[0] - col, col - (OLD_GRID[0] + OLD_GRID[2] - 1), OLD_GRID[1] - r, r - (OLD_GRID[1] + OLD_GRID[3] - 1), 0)
    n = fbm(x * 0.022, z * 0.022, 401) - 0.03 * max(0, CORE_FADE - outside)
    for threshold, lv in HIGHLAND:
        if n > threshold and (lv < 6 or fbm(x * 0.05, z * 0.05, 409) > 0.15):
            level = max(level, lv)
    edge = border(q, r)
    if edge >= 2 and dist(x, z, RIVERBED_GROWN) < 2.6 + 0.9 * fbm(x * 0.11, z * 0.11, 397) and blob(x, z, *PLATEAU, 311) <= 0.0:
        level = 0
    return level


def generated_tile(c, levels, no_rock):
    """New cell after the generator's surface and rock rules (rocks without object_scale, as in reshape_offset)."""
    lv = levels[c]
    x, z = plane(*c)
    surface = "ground"
    if lv >= 2 and fbm(x * 0.2, z * 0.2, 131) > 0.05:
        surface = "rock"
    if lv == 0 and dist(x, z, RIVERBED_GROWN) < 2.2 + 0.8 * fbm(x * 0.15, z * 0.15, 137):
        surface = "sand"
    if lv == 0 and fbm(x * 0.035, z * 0.035, 271) > 0.6:
        surface = "sand"
    tile = {"grid_position": {"x": c[0], "y": c[1]}, "type_id": "ground_flat", "height_level": lv,
            "surface_type": surface, "edge_type": "cliff", "ramp_direction": -1,
            "walkable": True, "blocks_los": False, "cover_value": 0}
    chance = 0.5 if wb.value_noise(x * 0.31, z * 0.31, 151) > 0.8 else 0.0
    if any(levels.get((c[0] + dq, c[1] + dr), lv) >= lv + 2 for dq, dr in DIRS):
        chance = max(chance, 0.10)
    if surface == "sand":
        chance *= 0.35
    if c not in no_rock and wb._hash(c[0], c[1], 163) < chance:
        tile.update(rock_fields(c))
    return tile


def walk_reach(tiles, start):
    """Cells reachable on foot from start with the explicit ramp step rule (as main())."""
    def endpoint(tile, neighbour):
        if tile["ramp_direction"] < 0:
            return float(tile["height_level"])
        dq, dr = DIRS[tile["ramp_direction"]]
        delta = (neighbour[0] - tile["grid_position"]["x"], neighbour[1] - tile["grid_position"]["y"])
        return tile["height_level"] + (1.0 if delta == (dq, dr) else 0.0 if delta == (-dq, -dr) else 0.5)
    seen, queue = {start}, [start]
    while queue:
        cur = queue.pop()
        for dq, dr in DIRS:
            nxt = (cur[0] + dq, cur[1] + dr)
            t = tiles.get(nxt)
            if nxt in seen or t is None or not t["walkable"]:
                continue
            if abs(endpoint(tiles[cur], nxt) - endpoint(t, cur)) < 1e-6:
                seen.add(nxt)
                queue.append(nxt)
    return seen


def marker_plane_of(m):
    return m["x"] / 128.0 + m["y"] / 64.0, m["y"] / 64.0 - m["x"] / 128.0


def grow_512x256() -> None:
    data = offset_rows.load_json(OUT)
    if data["place_world"].get("grow"):
        print("GM02 already grown to 512 x 256")
        return
    if not offset_rows.is_offset_layout(data) or tuple(data["place_world"]["offset_size"]) != (SIZE, SIZE):
        raise SystemExit("grow expects the 128 x 128 odd-r map (run --reshape-offset first)")
    use_grid_of(data)
    old_grid = GRID
    wb.ORIGIN = (0.0, 0.0)
    old = {offset_rows.tile_key(t): t for t in data["tiles"]}
    presentation = data["place_presentation"]
    protected = authored_cells(data, old)
    for site in presentation.get("air_defense_landing_sites", []):      # L2 clearings and the crest stay as built
        protected |= site_cells(tuple(site["cell"]))
    anchor = None
    for p in presentation["props"]:
        if p["asset"] == "hagel":
            anchor = cell_at(*p["center"])
    hq, hr = anchor
    hagel_from = (hq - BATTERY_MOVES["hagel"][0], hr - BATTERY_MOVES["hagel"][1])
    ax, az = plane(*hagel_from)
    (x0, x1), (z0, z1) = [(lo + base, hi + base) for (lo, hi), base in zip(CREST_BOX, (ax, az))]
    crest = {c for c in old if x0 - 1.0 <= plane(*c)[0] <= x1 + 1.0 and z0 - 1.0 <= plane(*c)[1] <= z1 + 1.0}
    protected |= crest
    band = {c for c in old if border(*c, old_grid) < GROW_BAND and c not in protected}
    globals()["GRID"] = GROWN_GRID
    target = set(cells())
    fresh = target - set(old)
    rework = band | fresh
    levels = {c: old[c]["height_level"] for c in old}
    levels.update({c: outer_level(c) for c in rework})
    for _ in range(3):                                   # no one-cell needles or pits, as in main()
        for c in sorted(rework):
            around = [levels.get((c[0] + dq, c[1] + dr), levels[c]) for dq, dr in DIRS]
            if sum(1 for v in around if v == levels[c]) <= 1:
                levels[c] = max(set(around), key=around.count)
    solid = {c for c, t in old.items() if t.get("object_type_id", "") not in ("", "glut_sandstone_04")}
    no_rock = protected | {(q + dq, r + dr) for (q, r) in solid for dq in range(-1, 2) for dr in range(-1, 2)}

    def same(a, b):
        return all(a.get(k) == b.get(k) for k in ("height_level", "surface_type", "walkable", "object_type_id"))

    replaced = 0
    for c in band:
        new = generated_tile(c, levels, no_rock)
        if not same(new, old[c]):
            old[c] = new
            replaced += 1
    tiles = {c: old[c] if c in old else generated_tile(c, levels, no_rock) for c in target}

    # wreck fields: clone the footprint of a prop of the map at a free level-0 spot
    owned = prop_cells(data, {c: t for c, t in tiles.items()})
    markers = {cell_at(*marker_plane_of(m)) for m in data["markers"].values()}
    route = {c for c, t in tiles.items() if t["surface_type"] in ("road",) or t["ramp_direction"] >= 0}
    taken = {c for c, t in tiles.items() if t.get("object_type_id")}

    def free(cells_):
        for c in cells_:
            t = tiles.get(c)
            if t is None or t["height_level"] != 0 or c in route or c in markers or border(*c) < 4 or c in old_grid_cells:
                return False
            for dq, dr in DIRS + [(0, 0)]:
                n = (c[0] + dq, c[1] + dr)
                if n in taken and tiles[n].get("object_type_id") != "glut_sandstone_04" or n in tiles and tiles[n]["height_level"] != 0:
                    return False
        return True

    old_grid_cells = set(cells(old_grid))
    templates = {}
    for i, p in enumerate(presentation["props"]):
        if p["asset"] not in templates and owned[i] and p["elevation"] == 0.0:
            templates[p["asset"]] = i
    added_props = []
    options = sorted(((dq, dr) for dq in range(-30, 31) for dr in range(-30, 31)), key=lambda o: (hex_distance((0, 0), o), o))
    for name, (wx, wz), pieces in WRECK_FIELDS:
        for asset, (px, pz) in pieces:
            i = templates[asset]
            src = presentation["props"][i]
            tq, tr = cell_at(*src["center"])
            want = cell_at(wx + px, wz + pz)
            for o in options:
                off = (want[0] + o[0] - tq, want[1] + o[1] - tr)
                cs = {(q + off[0], r + off[1]) for q, r in owned[i]}
                if free(cs):
                    break
            else:
                raise SystemExit("no free spot for %s in %s" % (asset, name))
            for c in cs:
                tmpl = old[(c[0] - off[0], c[1] - off[1])]
                t = tiles[c]
                for key in ("walkable", "blocks_los", "cover_value", "object_height", "object_type_id", "object_rotation_degrees", "object_scale"):
                    if key in tmpl:
                        t[key] = tmpl[key]
                    else:
                        t.pop(key, None)
            for q, r in cs:                                  # one free ring around the piece: rocks give way
                for dq, dr in DIRS + [(0, 0)]:
                    n = (q + dq, r + dr)
                    taken.add(n)
                    t = tiles.get(n)
                    if n not in cs and t is not None and t.get("object_type_id") == "glut_sandstone_04":
                        for key in ("object_height", "object_type_id", "object_rotation_degrees", "object_scale"):
                            t.pop(key, None)
                        t.update({"walkable": True, "blocks_los": False, "cover_value": 0})
            dx, dz = plane(*off)
            clone = dict(src)
            clone["center"] = [round(src["center"][0] + dx, 7), round(src["center"][1] + dz, 7)]
            clone["site"] = name
            added_props.append(clone)
    presentation["props"].extend(added_props)

    # reachability from the landing field; the outer patrol route snaps to reachable level-0 cells
    start = cell_at(*marker_plane_of(data["markers"]["spawn_alpha"]))
    seen = walk_reach(tiles, start)
    route_points = []
    for wx, wz in OUTER_ROUTE:
        want = cell_at(wx, wz)
        if want in seen:
            best = want
        else:
            best = min((c for c in seen if hex_distance(c, want) <= 20 and tiles[c]["height_level"] in (0, 2)),
                       key=lambda c: (hex_distance(c, want), c), default=None)
        if best is None:
            raise SystemExit("outer route point %s has no reachable cell" % ((wx, wz),))
        x, z = plane(*best)
        wxp, wyp = world_of_plane(x, z)
        route_points.append({"x": round(wxp, 6), "y": round(wyp, 6)})
    route_points += [dict(pt) for pt in data["patrol_paths"]["ground_patrol_route"][1:]]   # then the old ground loop
    data["patrol_paths"][OUTER_ROUTE_ID] = route_points
    problems = []
    for name, m in data["markers"].items():
        if cell_at(*marker_plane_of(m)) not in seen:
            problems.append("marker %s unreachable" % name)
    for name, pts in data["patrol_paths"].items():
        for pt in pts:
            if cell_at(*marker_plane_of(pt)) not in seen:
                problems.append("patrol %s point %s unreachable" % (name, pt))
    for site in presentation.get("air_defense_landing_sites", []):
        if tuple(site["cell"]) not in seen:
            problems.append("landing site %s unreachable" % site["id"])
    if problems:
        raise SystemExit("\n".join(problems))

    ordered = [tiles[c] for c in sorted(tiles, key=lambda c: (c[1], c[0] + c[1] // 2))]
    data["tiles"] = ordered
    offset_rows.mark_offset_layout(data, *GROWN_GRID)
    data["place_world"]["grow"] = "GM02_WACHSEN_512X256 2026-12-05: 128x128 -> 512x256 aussen herum, ohne Verschiebung"
    offset_rows.save_json(OUT, data)
    counts = {}
    for t in ordered:
        counts[t["height_level"]] = counts.get(t["height_level"], 0) + 1
    print("GM02 grown", len(ordered), "fresh", len(fresh), "band", len(band), "band re-evaluated", replaced,
          "protected", len(protected), "levels", dict(sorted(counts.items())), "reachable", len(seen),
          "wreck props", len(added_props), "route", [cell_at(*marker_plane_of(p)) for p in route_points])


if __name__ == "__main__":
    if "--reshape-offset" in sys.argv:
        reshape_offset()
    elif "--landing-sites" in sys.argv:
        landing_sites()
    elif "--grow-512x256" in sys.argv:
        grow_512x256()
    elif "--place-scales" in sys.argv:
        import place_scales_to_catalog
        print(OUT.name, place_scales_to_catalog.migrate_file(OUT))
    else:
        main()
