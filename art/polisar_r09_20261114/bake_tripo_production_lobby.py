"""Measure the qualified, floor-centred Tripo lobby GLB for the Polisar raster.

Run under background Blender with -- --model <normalized.glb> --output <facts.json>.
The normalized GLB is read-only. The playable station layout is not written here.
"""

import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_tripo_lobby import CENTER, FLOOR, ORIGIN, UNITS_PER_METER, mesh_blockers

WIDTH = 2.50
HEIGHT = 2.10 * UNITS_PER_METER
FACES = (("west", 0, -1), ("east", 0, 1), ("front", 1, -1), ("rear", 1, 1))


def import_triangles(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    vertices, triangles = [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        transform = obj.matrix_world
        offset = len(vertices)
        vertices.extend(transform @ vert.co for vert in obj.data.vertices)
        obj.data.calc_loop_triangles()
        triangles.extend(tuple(offset + index for index in loop.vertices) for loop in obj.data.loop_triangles)
    if not triangles or any(not math.isfinite(axis) for point in vertices for axis in point):
        raise ValueError("The lobby GLB needs finite triangle geometry")
    return vertices, triangles


def measure_openings(vertices, triangles, limits):
    bvh = BVHTree.FromPolygons(vertices, triangles, all_triangles=True)
    offsets = [i * WIDTH / 10 for i in range(-5, 6)]
    probe_heights = [.18 + i * (HEIGHT - .18) / 20 for i in range(21)]
    blocked = {}
    result = {}
    for name, axis, sign in FACES:
        boundary = limits[axis][0 if sign < 0 else 1]
        inward = Vector((0, 0, 0))
        inward[axis] = -sign
        for offset in offsets:
            start = Vector((0, 0, 0))
            start[axis] = boundary + sign * .35
            start[1 - axis] = offset
            for height in probe_heights:
                start.z = height
                if bvh.ray_cast(start, inward, 3.10)[0] is not None:
                    blocked.setdefault(name, []).append((round(offset, 3), round(height, 3)))
                    break
        center = [float(CENTER[0]), float(CENTER[1])]
        center[axis] += boundary if axis == 0 else -boundary
        result[name] = {"center": [round(n, 5) for n in center], "width": WIDTH, "sampled_clear_height": HEIGHT}
    if blocked:
        raise ValueError(f"Blocked samples in the required four doorway apertures: {blocked}")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    vertices, triangles = import_triangles(args.model)
    bounds = [(min(p[i] for p in vertices), max(p[i] for p in vertices)) for i in range(3)]
    if any(abs(sum(bounds[axis]) * .5) > .25 for axis in (0, 1)):
        raise ValueError("Normalize the XZ pivot at the lobby centre before measuring")
    width, length = [bounds[axis][1] - bounds[axis][0] for axis in (0, 1)]
    if not (20.5 < width < 22.8 and 20.5 < length < 22.8):
        raise ValueError(f"Expected a normalized lobby near 21.63 × 21.49 WE, got {width:.3f} × {length:.3f}")
    if bounds[2][1] <= HEIGHT:
        raise ValueError("The lobby vertical envelope cannot fit the calibrated doors")
    doors = measure_openings(vertices, triangles, bounds)
    placement = Vector((CENTER[0], -CENTER[1], FLOOR))
    mesh = bpy.data.meshes.new("PolisarLobbyInspection")
    mesh.from_pydata([point + placement for point in vertices], [], triangles)
    mesh.update()
    blocked = mesh_blockers(mesh)
    if not blocked:
        raise ValueError("The lobby has no mesh-derived blockers")
    x, z = CENTER
    facts = {
        "schema": "polisar_tripo_production_lobby.v1",
        "origin_plane": list(ORIGIN), "center": list(CENTER), "floor_height": FLOOR,
        "rect": [x + bounds[0][0], z - bounds[1][1], x + bounds[0][1], z - bounds[1][0]],
        "doors": doors, "blocked_grid_positions": blocked,
        "mesh_sha256": hashlib.sha256(args.model.read_bytes()).hexdigest(), "triangles": len(triangles),
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(facts, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"POLISAR_LOBBY_MEASURED {width:.3f} × {length:.3f} WE, {len(blocked)} blockers from {len(triangles)} triangles")


if __name__ == "__main__":
    main()
