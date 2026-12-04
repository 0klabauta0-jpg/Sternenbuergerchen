"""Export the original Polisar lobby and its mesh-derived ground blockers.

Run from the repository with Blender 5.1.1 in background mode:
blender -b --factory-startup --python-exit-code 1 -P art/polisar_r09_20261114/build_tripo_lobby.py
"""

import hashlib
import json
import math
import os
import sys
import tempfile
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
OUT = ROOT / "Assets/curated/polisar_r09_20261114"
SOURCE = ART / "source/lobby_tripo_original.zip"
LOBBY = OUT / "polisar_lobby_tripo.glb"
STRUCTURE = OUT / "polisar_lobby_support.glb"
FACTS = ART / "layout_original_lobby.json"
REPAIRS = ART / "lobby_tripo_mesh_repairs.json"

ORIGIN = (0, -70)
CENTER = (0, 10)
SCALE = 12.5
SOURCE_FLOOR = 0.03809
FLOOR = 0.04
UNITS_PER_METER = 1.1632
BODY_BASE = FLOOR + 0.16
BODY_TOP = FLOOR + 2.10 * UNITS_PER_METER
HEX_RADIUS = 1.0 / math.sqrt(3.0)
ROW = math.sqrt(3.0) / 2.0
CORNERS = [(math.cos(math.radians(30 + 60 * i)) * HEX_RADIUS,
            math.sin(math.radians(30 + 60 * i)) * HEX_RADIUS) for i in range(6)]


def clip(points, distance):
    """Keep the half-plane with non-negative signed distance."""
    if not points:
        return []
    result = []
    previous = points[-1]
    before = distance(previous)
    for vertex in points:
        after = distance(vertex)
        if (before < 0.0) != (after < 0.0):
            ratio = before / (before - after)
            result.append(tuple(a + (b - a) * ratio for a, b in zip(previous, vertex)))
        if after >= 0.0:
            result.append(vertex)
        previous, before = vertex, after
    return result


def hex_overlap(points, x, z):
    shape = [(x + dx, z + dz) for dx, dz in CORNERS]
    for (ax, az), (bx, bz) in zip(shape, shape[1:] + shape[:1]):
        points = clip(points, lambda p: (bx - ax) * (p[1] - az) - (bz - az) * (p[0] - ax))
        if not points:
            return False
    return True


def mesh_blockers(mesh):
    """Project only solid surfaces intersecting the upright walking envelope."""
    mesh.calc_loop_triangles()
    bins = defaultdict(list)
    for face in mesh.loop_triangles:
        triangle = []
        for index in face.vertices:
            p = mesh.vertices[index].co
            triangle.append((p.x + ORIGIN[0], -p.y + ORIGIN[1], p.z))
        triangle = clip(triangle, lambda p: p[2] - BODY_BASE)
        triangle = clip(triangle, lambda p: BODY_TOP - p[2])
        if not triangle:
            continue
        xs, zs, _ = zip(*triangle)
        polygon = [(p[0], p[1]) for p in triangle]
        for x in range(math.floor(min(xs) - HEX_RADIUS), math.floor(max(xs) + HEX_RADIUS) + 1):
            for z in range(math.floor(min(zs) - HEX_RADIUS), math.floor(max(zs) + HEX_RADIUS) + 1):
                bins[x, z].append(polygon)
    if not bins:
        return []
    columns = range(min(x for x, _ in bins) - 1, max(x for x, _ in bins) + 2)
    blocked = []
    for r in range(math.floor(min(z for _, z in bins) / ROW), math.ceil((max(z for _, z in bins) + 1) / ROW)):
        z = r * ROW
        for column in columns:
            q = column - r // 2
            x = q + r / 2.0
            if any(hex_overlap(polygon, x, z) for polygon in bins[math.floor(x), math.floor(z)]):
                blocked.append([q, r])
    return blocked


def measure_doors(vertices, faces):
    """Check the central 2.5-unit strip of each of the four original openings."""
    bvh = BVHTree.FromPolygons(vertices, faces)
    doors = {}
    for name, axis, sign in (("west", 0, -1), ("east", 0, 1), ("front", 1, -1), ("rear", 1, 1)):
        minimum = math.inf
        for offset in (-0.10, -0.08, -0.06, -0.04, -0.02, 0, 0.02, 0.04, 0.06, 0.08, 0.10):
            start = Vector((0.0, 0.0, 0.09))
            start[axis] = sign * 0.455
            start[1 - axis] = offset
            threshold = bvh.ray_cast(start, Vector((0, 0, -1)), 0.12)[0]
            lintel = bvh.ray_cast(start, Vector((0, 0, 1)), 0.24)[0]
            assert threshold is not None and lintel is not None
            minimum = min(minimum, (lintel.z - threshold.z) * SCALE)
        assert minimum >= 2.10 * UNITS_PER_METER, (name, minimum)
        doors[name] = {"width": round(0.20 * SCALE, 4), "sampled_clear_height": round(minimum, 5)}
    return doors


def export(path, obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                             export_yup=True, export_apply=True)


def repair_lobby(canonical):
    """Apply the measured corrections to a pinned, tessellated source export."""
    repairs = json.loads(REPAIRS.read_text(encoding="utf-8"))
    assert hashlib.sha256(canonical.read_bytes()).hexdigest() == repairs["canonical_glb_sha256"], (
        "Repair indices require the pinned Blender 5.1.1 source tessellation")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(canonical))
    original = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    original.name = "Tripo_Lobby_Canonical"
    source = original.data
    assert len(source.polygons) == repairs["source_triangle_count"]
    assert len(source.vertices) == repairs["source_vertex_count"]
    skipped = set(repairs["skipped_source_faces"])
    reversed_faces = set(repairs["reversed_source_faces"])
    offsets = {index: Vector((x, y, z)) for index, x, y, z in repairs["vertex_layout_offsets"]}
    assert max(offset.length for offset in offsets.values()) <= 0.006
    coordinates = [original.matrix_world @ vertex.co for vertex in source.vertices]
    for index, offset in offsets.items():
        coordinates[index] += offset
    vertices, triangles, corner_uvs, corner_normals = [], [], [], []
    vertices_by_position = {}
    for face in source.polygons:
        if face.index in skipped:
            continue
        corners = list(face.loop_indices)
        flip = face.index in reversed_faces
        if flip:
            corners.reverse()
        triangle = []
        for corner in corners:
            pos = coordinates[source.loops[corner].vertex_index]
            key = tuple(round(float(axis), 7) for axis in pos)
            if key not in vertices_by_position:
                vertices_by_position[key] = len(vertices)
                vertices.append(pos)
            triangle.append(vertices_by_position[key])
            corner_uvs.append(source.uv_layers.active.data[corner].uv.copy())
            normal = source.corner_normals[corner].vector.copy()
            if flip and normal.dot(face.normal) > 0.0:
                normal.negate()
            corner_normals.append(normal)
        triangles.append(triangle)
    mesh = bpy.data.meshes.new("Tripo_Globuslobby_Repaired")
    mesh.from_pydata(vertices, [], triangles, shade_flat=False)
    mesh.uv_layers.new(name=source.uv_layers.active.name)
    for corner, uv in zip(mesh.uv_layers.active.data, corner_uvs):
        corner.uv = uv
    mesh.normals_split_custom_set(corner_normals)
    mesh.update()
    mesh.materials.append(source.materials[0])
    lobby = bpy.data.objects.new("Tripo_Globuslobby", mesh)
    bpy.context.collection.objects.link(lobby)
    return lobby


def build_lobby(fbx):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    assert len(meshes) == 1, "Original FBX mesh changed"
    source = meshes[0]
    world = source.matrix_world.copy()
    source_vertices = [world @ v.co for v in source.data.vertices]
    source_faces = [tuple(face.vertices) for face in source.data.polygons]
    doors = measure_doors(source_vertices, source_faces)
    scale_to_layout = Matrix.Translation(Vector((CENTER[0], -CENTER[1], FLOOR - SOURCE_FLOOR * SCALE))) @ Matrix.Scale(SCALE, 4)
    lobby_mesh = source.data.copy()
    lobby_mesh.transform(scale_to_layout @ world)
    lobby = bpy.data.objects.new("Tripo_Globuslobby", lobby_mesh)
    bpy.context.collection.objects.link(lobby)
    bpy.ops.file.pack_all()
    assert any(image.packed_file for image in bpy.data.images if image.size[0] == 2048), "Missing original texture"
    canonical = fbx.parent / "lobby_canonical.glb"
    export(canonical, lobby)
    original_blocked = mesh_blockers(lobby_mesh)
    lobby = repair_lobby(canonical)
    lobby_mesh = lobby.data
    blocked = mesh_blockers(lobby_mesh)
    assert blocked == original_blocked, "The local mesh repairs moved a navigation blocker"
    inverse_layout = scale_to_layout.inverted()
    repaired_vertices = [inverse_layout @ vertex.co for vertex in lobby_mesh.vertices]
    repaired_faces = [tuple(face.vertices) for face in lobby_mesh.polygons]
    repaired_doors = measure_doors(repaired_vertices, repaired_faces)
    assert all(abs(info["sampled_clear_height"] - doors[name]["sampled_clear_height"]) < .006
               for name, info in repaired_doors.items()), "A mesh repair moved an original door clearance"
    export(LOBBY, lobby)
    extent = [max(p[axis] for p in source_vertices) - min(p[axis] for p in source_vertices) for axis in range(3)]
    return {"revision": "polisar_original_lobby", "origin_plane": list(ORIGIN), "center": list(CENTER),
            "uniform_scale": SCALE, "extent": [round(n * SCALE, 5) for n in (extent[0], extent[2], extent[1])],
            "field_figure_height": 1.8 * UNITS_PER_METER, "walkable_floor_height": FLOOR,
            "blocker_body_height_range": [BODY_BASE, BODY_TOP], "doors": repaired_doors,
            "replaced_furniture": "globe", "blocked_grid_positions": blocked,
            "source_fbx_sha256": hashlib.sha256(fbx.read_bytes()).hexdigest(),
            "source_archive_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
            "lobby_glb_sha256": hashlib.sha256(LOBBY.read_bytes()).hexdigest(),
            "triangles": len(lobby_mesh.loop_triangles), "original_triangles": sum(len(face) - 2 for face in source_faces),
            "mesh_repairs_sha256": hashlib.sha256(REPAIRS.read_bytes()).hexdigest(), "blender_version": bpy.app.version_string}


def build_candidate_support():
    # The independent candidate needs the old clinic support with its generated globe removed.
    # A combined station can omit that globe when building its own support instead.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for flag in ("SB_POLISA_FIELD_SCALE", "SB_POLISA_ADMINISTRATION", "SB_POLISA_CLINIC"):
        os.environ[flag] = "1"
    sys.path.insert(0, str(ART))
    import build_station as station
    station.L["furniture"] = [item for item in station.L["furniture"] if item["id"] != "globe"]
    obj, _ = station.build_structure().finish()
    export(STRUCTURE, obj)


def main():
    with tempfile.TemporaryDirectory(prefix="polisar_lobby_") as temporary:
        source = Path(temporary)
        with ZipFile(SOURCE) as archive:
            archive.extract("Lobby.fbx", source)
            archive.extract("Lobby.fbm/Lobby_basecolor.jpg", source)
        facts = build_lobby(source / "Lobby.fbx")
    if "--lobby-only" not in sys.argv:
        build_candidate_support()
    facts["candidate_support_sha256"] = hashlib.sha256(STRUCTURE.read_bytes()).hexdigest()
    FACTS.write_text(json.dumps(facts, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"Lobby: {facts['triangles']} triangles, {len(facts['blocked_grid_positions'])} blocked hexes, {facts['doors']}")


if __name__ == "__main__":
    main()
