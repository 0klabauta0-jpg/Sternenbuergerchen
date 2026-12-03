"""Fit the two original shops, open their shutters and measure their hex footprint."""
import hashlib
import json
import math
import sys
from pathlib import Path
from typing import NamedTuple

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


ART = Path(__file__).resolve().parent
ASSETS = ART.parents[1] / "Assets/curated/polisa_raeume_20261201"
ROOMS = [
    ("infantry", "INFANTERIE", -16.0, "shop_waffen/shop_waffen.glb", 0.246),
    ("armor", "RÜSTUNG", 0.0, "shop_ruestung/shop_ruestung.fbx", 0.015),
]


class ShopPlacement(NamedTuple):
    door: tuple[float, float]
    width: float = 15.92
    depth: float = 15.92
    entrance_depth: float = 8.0
    yaw: int = 0

    @property
    def center(self) -> tuple[float, float]:
        turn = math.radians(self.yaw)
        return (round(self.door[0] - self.entrance_depth * math.sin(turn), 6),
                round(self.door[1] - self.entrance_depth * math.cos(turn), 6))


EXTRA_ROOMS = [
    ("supplies", "VERSORGUNG", "shop_versorgung/shop_versorgung.fbx", 0.035,
     ShopPlacement((-18.0, 10.0), depth=13.55, entrance_depth=6.78, yaw=90)),
    ("engineering", "TECHNIK", "shop-dinge/shop-dinge.fbx", 0.013,
     ShopPlacement((16.0, -2.0), depth=12.22, entrance_depth=6.11)),
    ("freight", "LAGER & WERKSTATT", "Lager&Workshop/Lager&Workshop.fbx", 0.038,
     ShopPlacement((18.0, 10.0), width=8.05, entrance_depth=6.29, yaw=-90)),
]
FLOOR = 0.032
ROOM_Z = -10.0
MAP_ORIGIN_Z = -70.0
CLEAR_HEIGHT = 2.44272
DOOR_HALF_WIDTH = 2.05
SQRT3_HALF = math.sqrt(3) / 2


def cut_hatch(mesh: bmesh.types.BMesh, entrance_depth: float, exterior_margin: float) -> None:
    opening = (
        (-DOOR_HALF_WIDTH, -entrance_depth - exterior_margin, 0.026),
        (DOOR_HALF_WIDTH, -entrance_depth + 2.10, FLOOR + CLEAR_HEIGHT),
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


def blocked_cells(tree: BVHTree, placement: ShopPlacement) -> list:
    directions = [(math.cos(math.radians(30 + step * 60)), math.sin(math.radians(30 + step * 60)))
                  for step in range(6)]
    samples = [(0.0, 0.0)] + [(x * radius, z * radius) for radius in (0.28, 0.55) for x, z in directions]
    blocked = []
    center_x, center_z = placement.center
    span_x, span_z = (placement.depth, placement.width) if placement.yaw else (placement.width, placement.depth)
    row_start = math.floor((MAP_ORIGIN_Z + center_z - span_z / 2 - 0.60) / SQRT3_HALF)
    row_end = math.ceil((MAP_ORIGIN_Z + center_z + span_z / 2 + 0.60) / SQRT3_HALF)
    undo_rotation = Matrix.Rotation(math.radians(-placement.yaw), 3, 'Z')
    for r in range(row_start, row_end + 1):
        z = r * SQRT3_HALF - MAP_ORIGIN_Z - center_z
        begin_q = math.floor(center_x - span_x / 2 - 0.6 - r / 2)
        end_q = math.ceil(center_x + span_x / 2 + 0.6 - r / 2)
        for q in range(begin_q, end_q + 1):
            x = q + r / 2 - center_x
            if any(tree.ray_cast(undo_rotation @ Vector((x + dx, -z - dz, 0.17)), (0, 0, 1), 2.18)[0] is not None
                   for dx, dz in samples):
                blocked.append([q, r])
    return blocked


def clean_source_mesh(mesh: bmesh.types.BMesh) -> None:
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=0.00002)
    bmesh.ops.dissolve_degenerate(mesh, edges=list(mesh.edges), dist=0.00002)
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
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


def fit_workshop_floor(mesh: bmesh.types.BMesh, placement: ShopPlacement) -> None:
    # The original workshop has shallow floor triangles on both sides of the
    # station deck height. The station owns the visible walkable surface.
    floor_faces = []
    for face in mesh.faces:
        center = face.calc_center_median()
        if (abs(face.normal.z) > 0.88 and abs(center.x) < placement.width * 0.47
                and -placement.entrance_depth + 0.18 < center.y < placement.depth * 0.47
                and all(-0.4 < vert.co.z < 0.15 for vert in face.verts)):
            floor_faces.append(face)
    bmesh.ops.delete(mesh, geom=floor_faces, context="FACES")
    bmesh.ops.delete(mesh, geom=[edge for edge in mesh.edges if edge.is_wire], context="EDGES")
    bmesh.ops.delete(mesh, geom=[vert for vert in mesh.verts if not vert.link_edges], context="VERTS")
    for vert in mesh.verts:
        x, y, z = vert.co
        if -0.65 < x < 1.90 and y < -6.50 and z < 0.14:
            # Measured ramp top rises from -0.414 to -0.151 before fitting.
            # Translate each section equally so the original thickness remains.
            distance = y + placement.depth * 0.5
            source_top = -0.414 + 0.183 * distance
            fitted_top = 0.100 + 0.032 * distance
            vert.co.z += fitted_top - source_top
    mesh.normal_update()
    print("POLISAR_WORKSHOP_DECK removed_low_faces", len(floor_faces))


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


def pack_small_shop_textures(obj, mesh: bmesh.types.BMesh) -> dict:
    """Keep the original main sheet and atlas the small identical-shader parts."""
    materials = list(obj.data.materials)
    if len(materials) < 2:
        return {}
    source_images = []
    for material in materials:
        shader = next(node for node in material.node_tree.nodes if node.type == 'BSDF_PRINCIPLED')
        source_images.append(shader.inputs["Base Color"].links[0].from_node.image)
    ordered = sorted(range(len(materials)), key=lambda index: (
        -source_images[index].size[1], -source_images[index].size[0], index))
    main_index, *small_indices = ordered
    atlas_size, padding = 2048, 8
    pixels = np.zeros((atlas_size, atlas_size, 4), dtype=np.float32)
    pixels[:, :, 3] = 1.0
    x, y, row_height = 0, 0, 0
    slots = {}
    for index in small_indices:
        image = source_images[index]
        width, height = image.size
        tile_width, tile_height = width + 2 * padding, height + 2 * padding
        if x + tile_width > atlas_size:
            x, y, row_height = 0, y + row_height, 0
        if y + tile_height > atlas_size:
            raise RuntimeError(f"Original-size shop tiles do not fit in {atlas_size} atlas")
        rgba = np.empty(width * height * 4, dtype=np.float32)
        image.pixels.foreach_get(rgba)
        padded = np.pad(rgba.reshape(height, width, 4), ((padding, padding), (padding, padding), (0, 0)), mode="edge")
        pixels[y:y + tile_height, x:x + tile_width] = padded
        slots[index] = (x + padding, y + padding, width, height)
        x += tile_width
        row_height = max(row_height, tile_height)

    atlas = bpy.data.images.new(obj.name + "_atlas", width=atlas_size, height=atlas_size, alpha=False)
    atlas.pixels.foreach_set(pixels.reshape(-1))
    atlas.pack()
    atlas_material = materials[small_indices[0]].copy()
    atlas_material.name = obj.name + "_atlas"
    shader = next(node for node in atlas_material.node_tree.nodes if node.type == 'BSDF_PRINCIPLED')
    shader.inputs["Base Color"].links[0].from_node.image = atlas
    uv = mesh.loops.layers.uv.active
    for face in mesh.faces:
        index = face.material_index
        if index == main_index:
            face.material_index = 0
            continue
        x, y, width, height = slots[index]
        for loop in face.loops:
            u, v = loop[uv].uv
            loop[uv].uv = ((x + min(1.0, max(0.0, u)) * width) / atlas_size,
                           (y + min(1.0, max(0.0, v)) * height) / atlas_size)
        face.material_index = 1
    obj.data.materials.clear()
    obj.data.materials.append(materials[main_index])
    obj.data.materials.append(atlas_material)
    return {"size": atlas_size, "padding": padding, "original_surfaces": len(materials),
            "slots": {source_images[index].name: slot for index, slot in slots.items()}}


def prepare(source: Path, room_id: str, title: str, floor_source: float, placement: ShopPlacement) -> dict:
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
    scale_x = placement.width / (raw_bounds[0][1] - raw_bounds[0][0])
    scale_y = placement.depth / (raw_bounds[1][1] - raw_bounds[1][0])
    scale_z = 3.75 / (raw_bounds[2][1] - floor_source)
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    for vert in mesh.verts:
        vert.co = Vector((vert.co.x * scale_x, vert.co.y * scale_y, (vert.co.z - floor_source) * scale_z + FLOOR))
    extra_room = room_id not in {"infantry", "armor"}
    cut_hatch(mesh, placement.entrance_depth, 0.30 if extra_room else 0.10)
    clean_source_mesh(mesh)
    if room_id == "freight":
        fit_workshop_floor(mesh, placement)
    tree = BVHTree.FromBMesh(mesh)
    for x in (-1.92, -0.96, 0.0, 0.96, 1.92):
        for z in (0.20, 1.2, 2.3):
            origin = Vector((x, -placement.entrance_depth - 0.15, z))
            hit = tree.ray_cast(origin, (0, 1, 0), 2.2)[0]
            assert hit is None, (room_id, x, z, hit)
    blocked = blocked_cells(tree, placement)
    atlas = pack_small_shop_textures(obj, mesh) if room_id in {"engineering", "freight"} else {}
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
    result = {"id": room_id, "title": title, "center": placement.center, "file": export.name,
              "door": placement.door, "door_width": DOOR_HALF_WIDTH * 2, "door_height": CLEAR_HEIGHT,
              "blocked_cells": blocked, "source": source.name, "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
              "export_sha256": hashlib.sha256(export.read_bytes()).hexdigest()}
    if placement.yaw:
        result["yaw"] = placement.yaw
    if atlas:
        result["atlas"] = atlas
    return result


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1:]
    source_dir = Path(arguments[0])
    if "--extra" in arguments:
        rooms = EXTRA_ROOMS
        filename = "original_shop_modules_extra.json"
    else:
        rooms = [(room, title, asset, floor, ShopPlacement((x, ROOM_Z + 8.0))) for room, title, x, asset, floor in ROOMS]
        filename = "original_shop_modules.json"
    modules = [prepare(source_dir / asset, room, title, floor, placement) for room, title, asset, floor, placement in rooms]
    (ART / filename).write_text(json.dumps(modules, ensure_ascii=False, separators=(",", ":")) + "\n",
                                encoding="utf-8", newline="\n")
