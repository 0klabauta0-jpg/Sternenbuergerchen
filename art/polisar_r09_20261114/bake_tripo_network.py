"""Project the real moved shop, crossover, and window-corridor meshes into the Polisar hex grid."""

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
from author_tripo_network import NETWORK, write
from author_tripo_clinic import CLINIC
from assemble_tripo_production import CORRIDOR_LENGTHS, CORRIDOR_WIDTH, NETWORK_MODULES
from build_tripo_lobby import mesh_blockers
from build_original_shops import EXTRA_ROOMS, ShopPlacement, blocked_cells

ROOT = ART.parents[1]
KIT = ROOT / "Assets/curated/polisa_raeume_20261201"
OUT = ROOT / "Assets/curated/polisar_r09_20261114"


def geometry(file):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(file))
    points, faces = [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        start = len(points)
        points.extend(obj.matrix_world @ vertex.co for vertex in obj.data.vertices)
        obj.data.calc_loop_triangles()
        faces.extend(tuple(start + v for v in triangle.vertices) for triangle in obj.data.loop_triangles)
    if not faces:
        raise ValueError(f"No triangles in {file}")
    return points, faces


def bake(geometry_data, center, size_scale, yaw, height):
    points, faces = geometry_data
    x, z = center
    width, length = size_scale
    transform = Matrix.Translation(Vector((x, -z, height))) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    mesh = bpy.data.meshes.new("PolisarRasterProbe")
    mesh.from_pydata([transform @ Vector((point.x * width, point.y * length, point.z)) for point in points], [], faces)
    mesh.update()
    return mesh_blockers(mesh)


def main():
    source = CLINIC if "--clinic" in sys.argv else NETWORK
    layout = json.loads(source.read_text(encoding="utf-8"))
    original_placements = {name: placement for name, _, _, _, placement in EXTRA_ROOMS}
    for shop in layout["shop_modules"].values():
        points, faces = geometry(KIT / shop["file"])
        original = original_placements.get(shop["id"])
        placement = ShopPlacement(tuple(shop["door"]), width=original.width if original else 16,
                                  depth=original.depth if original else 16,
                                  entrance_depth=shop["door"][1] - shop["center"][1])
        tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
        shop["blocked_cells"] = blocked_cells(tree, placement)

    resources = {name: geometry(ROOT / NETWORK_MODULES[name].removeprefix("res://")) for name in CORRIDOR_LENGTHS}
    cross = geometry(OUT / "polisar_tripo_kreuzung.glb")
    blocked = set()
    for module in layout["network_modules"]:
        width, length = module["size"]
        if module["kind"] == "crossing":
            cells = bake(cross, module["center"], (width / 6.4, length / 6.4), 0, .04)
        else:
            asset = module["asset"]
            nominal_length = CORRIDOR_LENGTHS[asset]
            cells = bake(resources[asset], module["center"], (width / CORRIDOR_WIDTH, length / nominal_length),
                         module["yaw"], .045)
        blocked.update(map(tuple, cells))
        print(f"POLISAR_TRIPO_RASTER {module['id']} blockers={len(cells)}")
    layout["network_blocked_cells"] = sorted(blocked)
    write(layout, source)


if __name__ == "__main__":
    main()
