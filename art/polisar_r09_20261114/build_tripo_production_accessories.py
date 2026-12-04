"""Prepare selected parts of the existing Tripo corridor and service scans."""

import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_tripo_connections import OUT, ROOM_ASSETS, place_fitout


def export(path):
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(filepath=str(OUT / path), export_format="GLB", export_yup=True, export_apply=True)


def build_railing():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(ROOM_ASSETS / "gang_begehbar.glb"))
    obj, = [item for item in bpy.context.selected_objects if item.type == "MESH"]
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    # The long window wall is part of the Tripo corridor scan. Take its side
    # panel and omit the floor and both end frames, which enclose the doors.
    for axis, lower, upper in ((0, 2.45, 3.21), (1, -4.78, 4.78), (2, .075, 2.77)):
        normal = Vector((0, 0, 0))
        normal[axis] = 1
        for border, lower_end in ((lower, True), (upper, False)):
            bmesh.ops.bisect_plane(mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=1e-6,
                                 plane_co=normal * border, plane_no=normal, clear_inner=lower_end, clear_outer=not lower_end)
    bmesh.ops.dissolve_degenerate(mesh, dist=1e-6, edges=list(mesh.edges))
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    assert mesh.faces, "The Tripo corridor has no side-panel faces in the selected region"
    bounds = [(min(v.co[i] for v in mesh.verts), max(v.co[i] for v in mesh.verts)) for i in range(3)]
    (x0, x1), (y0, y1), (z0, z1) = bounds
    for vert in mesh.verts:
        x, y, z = vert.co
        vert.co = (-(y - (y0 + y1) / 2) * 6 / (y1 - y0),
                   (x - (x0 + x1) / 2) * .5 / (x1 - x0), (z - z0) / (z1 - z0))
    # Crop normalization brings two pairs of scan patches very close. Their
    # overlapping faces are covered by the adjacent retained panels.
    duplicate_centres = [Vector(point) for point in (
        (.8627789, .0680029, .5880155), (.8664582, .0760661, .5837286),
        (-2.470602, .0011935, .9369689), (-2.470602, .0668507, .9249656),
    )]
    overlaps = [face for face in mesh.faces if any((face.calc_center_median() - center).length < .00004
                                                   for center in duplicate_centres)]
    assert len(overlaps) == len(duplicate_centres), "The measured railing crop no longer matches its four overlap repairs"
    bmesh.ops.delete(mesh, geom=overlaps, context="FACES")
    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.update()
    obj.name = "Tripo_Window_Railing"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).resolve().parent / "blender" / "polisar_tripo_railing.blend"), compress=True)
    export("polisar_tripo_railing.glb")


def main():
    build_railing()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    place_fitout()
    export("polisar_tripo_service_fitout.glb")


if __name__ == "__main__":
    main()
