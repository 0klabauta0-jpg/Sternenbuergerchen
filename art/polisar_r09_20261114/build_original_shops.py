"""Fit the two original shops, open their shutters and measure their hex footprint."""
import hashlib
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


ART = Path(__file__).resolve().parent
ASSETS = ART.parents[1] / "Assets/curated/polisa_raeume_20261201"
ROOMS = [
    ("infantry", "INFANTERIE", -16.0, "shop_waffen/shop_waffen.glb", 0.246),
    ("armor", "RÜSTUNG", 0.0, "shop_ruestung/shop_ruestung.fbx", 0.015),
]
FLOOR = 0.032
ROOM_Z = -10.0
MAP_ORIGIN_Z = -70.0
CLEAR_HEIGHT = 2.44272
DOOR_HALF_WIDTH = 2.05
SQRT3_HALF = math.sqrt(3) / 2


def cut_hatch(mesh: bmesh.types.BMesh) -> None:
    opening = (
        (-DOOR_HALF_WIDTH, -8.1, 0.026),
        (DOOR_HALF_WIDTH, -5.9, FLOOR + CLEAR_HEIGHT),
    )
    for axis, (lower, upper) in enumerate(zip(*opening)):
        for boundary in (lower, upper):
            point, normal = Vector(), Vector()
            point[axis], normal[axis] = boundary, 1.0
            faces = {face for face in mesh.faces if all(
                min(vert.co[i] for vert in face.verts) <= opening[1][i]
                and max(vert.co[i] for vert in face.verts) >= opening[0][i]
                for i in range(3))}
            edges = {edge for face in faces for edge in face.edges}
            verts = {vert for face in faces for vert in face.verts}
            bmesh.ops.bisect_plane(mesh, geom=[*verts, *edges, *faces], dist=0.00001,
                                 plane_co=point, plane_no=normal)
    closed = {face for face in mesh.faces if all(a <= value <= b for a, value, b
              in zip(opening[0], face.calc_center_median(), opening[1]))}
    if closed:
        bmesh.ops.delete(mesh, geom=list(closed), context="FACES")
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    bmesh.ops.dissolve_degenerate(mesh, edges=list(mesh.edges), dist=0.00001)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))


def blocked_cells(tree: BVHTree, center_x: float) -> list:
    directions = [(math.cos(math.radians(30 + step * 60)), math.sin(math.radians(30 + step * 60)))
                  for step in range(6)]
    samples = [(0.0, 0.0)] + [(x * radius, z * radius) for radius in (0.28, 0.55) for x, z in directions]
    blocked = []
    for r in range(-104, -80):
        z = r * SQRT3_HALF - MAP_ORIGIN_Z - ROOM_Z
        begin_q = math.floor(center_x - 8 - r / 2)
        for q in range(begin_q, begin_q + 19):
            x = q + r / 2 - center_x
            if any(tree.ray_cast(Vector((x + dx, -z - dz, 0.17)), (0, 0, 1), 2.18)[0] is not None
                   for dx, dz in samples):
                blocked.append([q, r])
    return blocked


def clean_source_mesh(mesh: bmesh.types.BMesh) -> None:
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=0.00002)
    bmesh.ops.dissolve_degenerate(mesh, edges=list(mesh.edges), dist=0.00002)
    degenerate = [face for face in mesh.faces if face.calc_area() <= 1e-10]
    bmesh.ops.delete(mesh, geom=degenerate, context="FACES")
    bmesh.ops.delete(mesh, geom=[edge for edge in mesh.edges if edge.is_wire], context="EDGES")
    bmesh.ops.delete(mesh, geom=[vert for vert in mesh.verts if not vert.link_edges], context="VERTS")
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    uv = mesh.loops.layers.uv.active
    for face in mesh.faces:
        first, second, third = [loop[uv].uv for loop in face.loops]
        if abs((second - first).cross(third - first)) >= 1e-12:
            continue
        # Tiny cut triangles can collapse to one texel. Keep the texture
        # lookup local to that texel while preserving valid UV geometry.
        center = (first + second + third) / 3.0
        center.x = min(0.9999, max(0.0001, center.x))
        center.y = min(0.9999, max(0.0001, center.y))
        for loop, offset in zip(face.loops, ((0, 0), (0.0001, 0), (0, 0.0001))):
            loop[uv].uv = center + Vector(offset)


def cover_armor_display() -> None:
    # The original rear display has an open back. A thin panel behind the
    # cabinet is below the facade rim and outside the walkable shop interior.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(1.05, 7.72, 2.25))
    panel = bpy.context.object
    panel.name = "ArmorDisplayBacking"
    panel.dimensions = (4.2, 0.12, 2.38)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    material = bpy.data.materials.new(name="Armor cabinet blue-grey backing")
    material.diffuse_color = (0.095, 0.14, 0.19, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Metallic"].default_value = 0.24
    shader.inputs["Roughness"].default_value = 0.65
    panel.data.materials.append(material)


def prepare(source: Path, room_id: str, title: str, center_x: float, floor_source: float) -> dict:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    importer = bpy.ops.import_scene.gltf if source.suffix == ".glb" else bpy.ops.import_scene.fbx
    if importer(filepath=str(source)) != {"FINISHED"}:
        raise RuntimeError(f"Could not load {source}")
    parts = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    obj = bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    obj.name = "PolisarShop_" + room_id
    raw_bounds = [(min(v.co[i] for v in obj.data.vertices), max(v.co[i] for v in obj.data.vertices))
                  for i in range(3)]
    scale_x = 15.92 / (raw_bounds[0][1] - raw_bounds[0][0])
    scale_y = 15.92 / (raw_bounds[1][1] - raw_bounds[1][0])
    scale_z = 3.75 / (raw_bounds[2][1] - floor_source)
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    for vert in mesh.verts:
        vert.co = Vector((vert.co.x * scale_x, vert.co.y * scale_y, (vert.co.z - floor_source) * scale_z + FLOOR))
    cut_hatch(mesh)
    clean_source_mesh(mesh)
    tree = BVHTree.FromBMesh(mesh)
    for x in (-1.92, -0.96, 0.0, 0.96, 1.92):
        for z in (0.20, 1.2, 2.3):
            assert tree.ray_cast(Vector((x, -8.15, z)), (0, 1, 0), 2.2)[0] is None, (room_id, x, z)
    blocked = blocked_cells(tree, center_x)
    mesh.to_mesh(obj.data)
    mesh.free()
    if room_id == "armor":
        cover_armor_display()
    bpy.ops.file.pack_all()
    for image in bpy.data.images:
        if image.packed_file and image.filepath:
            image.filepath = "//" + Path(image.filepath).name
    bpy.context.preferences.filepaths.save_version = 0
    name = "polisar_shop_" + room_id
    blend = ART / "blender" / (name + ".blend")
    export = ASSETS / (name + ".glb")
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    bpy.ops.export_scene.gltf(filepath=str(export), export_format="GLB", export_animations=False)
    return {"id": room_id, "title": title, "center": [center_x, ROOM_Z], "file": export.name,
            "door": [center_x, -2.0], "door_width": DOOR_HALF_WIDTH * 2, "door_height": CLEAR_HEIGHT,
            "blocked_cells": blocked, "source": source.name, "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
            "export_sha256": hashlib.sha256(export.read_bytes()).hexdigest()}


if __name__ == "__main__":
    source_dir = Path(sys.argv[sys.argv.index("--") + 1])
    modules = [prepare(source_dir / asset, room, title, x, floor) for room, title, x, asset, floor in ROOMS]
    (ART / "original_shop_modules.json").write_text(json.dumps(modules, ensure_ascii=False, separators=(",", ":")) + "\n",
                                                  encoding="utf-8", newline="\n")
