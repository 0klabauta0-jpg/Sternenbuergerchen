"""Prepare the original Polisar solar wing with its attachment pivot.

Run Blender in the background with this script and pass the FBX after "--".
"""
import hashlib
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


ART = Path(__file__).resolve().parent
SOLAR_SOURCE = "33c91b1fffcaab791d9042d9bbcf516233429527489f850c9e736cbed0926711"
HUB_PIVOT = Vector((-0.49975586, 0.00708008, 0.09204102))
SOURCE_LENGTH = 0.99951172


def build(source: Path) -> None:
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOLAR_SOURCE:
        raise ValueError(f"{source} is not the Polisar Solar-space source")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if bpy.ops.import_scene.fbx(filepath=str(source), use_image_search=True) != {"FINISHED"}:
        raise RuntimeError(f"Could not import {source}")
    model, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    model.name = "PolisarSolarSpace"
    mesh = bmesh.new()
    mesh.from_mesh(model.data)
    mesh.transform(model.matrix_world)
    for edge in list(mesh.edges):
        if len(edge.link_faces) > 2:
            mesh.faces.remove(min(edge.link_faces, key=lambda face: face.calc_area()))
    for edge in list(mesh.edges):
        if edge.is_wire:
            mesh.edges.remove(edge)
    for vert in list(mesh.verts):
        if not vert.link_edges:
            mesh.verts.remove(vert)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))

    bracket = bpy.data.materials.new("SolarPanelMount")
    bracket.diffuse_color = (0.12, 0.16, 0.19, 1.0)
    model.data.materials.append(bracket)
    uv_layer = mesh.loops.layers.uv.verify()
    # Six narrow cross mounts close the tiny gaps between the source's
    # separate photovoltaic wings and the common metal spar.
    for x in (-0.309, -0.171, -0.033, 0.105, 0.244, 0.385):
        verts = bmesh.ops.create_cube(mesh, size=1.0)["verts"]
        for vert in verts:
            vert.co = Vector((x + vert.co.x * 0.015, vert.co.y * 0.123, 0.093 + vert.co.z * 0.012))
        for face in {face for vert in verts for face in vert.link_faces}:
            face.material_index = len(model.data.materials) - 1
            for loop, uv in zip(face.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                loop[uv_layer].uv = uv

    for vert in mesh.verts:
        vert.co = (vert.co - HUB_PIVOT) / SOURCE_LENGTH
    mesh.to_mesh(model.data)
    mesh.free()
    model.matrix_world = Matrix.Identity(4)
    bpy.ops.file.pack_all()
    for image in bpy.data.images:
        if image.packed_file:
            image.filepath = "//" + Path(image.filepath).name
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "blender/polisar_solar_space.blend"))
    target = ART.parents[1] / "Assets/curated/polisar_r09_20261114/polisar_solar_space.glb"
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_animations=False)


if __name__ == "__main__":
    build(Path(sys.argv[sys.argv.index("--") + 1]))
