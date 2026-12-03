"""Open Polisar room scans. Pass -- --clinic or -- --administration-fitout for the current rooms."""
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
KIT = ROOT / "Assets/curated/polisa_raeume_20261201"


def cut_volume(mesh, lower_bound, upper_bound):
    for axis, (lower, upper) in enumerate(zip(lower_bound, upper_bound)):
        for border in (lower, upper):
            point, normal = Vector(), Vector()
            point[axis], normal[axis] = border, 1.0
            section = {face for face in mesh.faces if all(
                min(v.co[i] for v in face.verts) <= upper_bound[i] and max(v.co[i] for v in face.verts) >= lower_bound[i]
                for i in range(3))}
            edges = {edge for face in section for edge in face.edges}
            verts = {vert for edge in edges for vert in edge.verts}
            bmesh.ops.bisect_plane(mesh, geom=[*verts, *edges, *section], dist=0.000003,
                                 plane_co=point, plane_no=normal)
    opening = [face for face in mesh.faces if all(a - 0.000001 <= c <= b + 0.000001
               for c, a, b in zip(face.calc_center_median(), lower_bound, upper_bound))]
    assert opening, "Cut volume found no faces"
    bmesh.ops.delete(mesh, geom=opening, context="FACES")


def build_open_room(asset, object_name, door_min, door_max, ray_front, ray_depth, heights,
                    remove_furniture=None, output=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(KIT / f"{asset}.glb"))
    room, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    room.name = object_name
    bpy.context.view_layer.objects.active = room
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mesh = bmesh.new()
    mesh.from_mesh(room.data)
    cut_volume(mesh, door_min, door_max)
    if remove_furniture is not None:
        cut_volume(mesh, *remove_furniture)
    bmesh.ops.triangulate(mesh, faces=[face for face in mesh.faces if len(face.verts) > 3])
    bmesh.ops.dissolve_degenerate(mesh, dist=0.000005, edges=list(mesh.edges))
    edited_volumes = [(door_min, door_max)]
    if remove_furniture is not None:
        edited_volumes.append(remove_furniture)
    slivers = []
    for face in mesh.faces:
        area = face.calc_area()
        if area >= 5e-9:
            continue
        center = face.calc_center_median()
        if area < 1e-10 or any(all(a - 0.002 <= c <= b + 0.002 for c, a, b in zip(center, lower, upper))
                               for lower, upper in edited_volumes):
            slivers.append(face)
    bmesh.ops.delete(mesh, geom=slivers, context="FACES")
    if asset == "krankenstation":
        # One doubled triangle in the original scan, on the outside wall above the floor.
        doubled_wall_face = Vector((-0.486469, -0.203114, 0.435436))
        overlap = [face for face in mesh.faces if (face.calc_center_median() - doubled_wall_face).length < .00010]
        bmesh.ops.delete(mesh, geom=overlap, context="FACES")
    # The scan contains one collapsed UV triangle. Give it a subpixel area
    # in the same texture location, without re-unwrapping the original room.
    uv = mesh.loops.layers.uv.active
    for face in mesh.faces:
        a, b, c = [loop[uv].uv.copy() for loop in face.loops]
        if abs((b - a).cross(c - a)) <= 1e-12:
            face.loops[1][uv].uv = a + Vector((0.00005, 0))
            face.loops[2][uv].uv = a + Vector((0, 0.00005))
    mesh.to_mesh(room.data)
    mesh.free()
    room.data.update()

    # Verify a full body-width grid of horizontal rays through the hatch.
    bvh = BVHTree.FromObject(room, bpy.context.evaluated_depsgraph_get())
    for x in (-0.09, -0.045, 0, 0.045, 0.09):
        for z in heights:
            assert bvh.ray_cast(Vector((x, ray_front, z)), Vector((0, 1, 0)), ray_depth)[0] is None, (x, z)
    for x in (-0.15, 0.15):
        assert bvh.ray_cast(Vector((x, ray_front, heights[1])), Vector((0, 1, 0)), ray_depth)[0] is not None, x
    print(f"STATION_ROOM_DOOR_PASS {asset} faces={len(room.data.polygons)} dimensions={tuple(room.dimensions)}")

    output = output or f"{asset}_begehbar"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / f"blender/{output}.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(KIT / f"{output}.glb"), export_format="GLB")


if __name__ == "__main__":
    if "--clinic" in sys.argv:
        build_open_room("krankenstation", "PolisarKrankenstation", (-0.108, -0.47, 0.104),
                        (0.108, -0.327, 0.2322), -0.49, 0.161, (0.115, 0.154, 0.188, 0.215, 0.229),
                        ((-0.412, -0.337, 0.110), (0.412, 0.35, 0.45)))
    elif "--administration-fitout" in sys.argv:
        build_open_room("verwaltung", "PolisarVerwaltungSpielmass", (-0.108, -0.53, 0.058),
                        (0.108, -0.322, 0.1892), -0.55, 0.225, (0.075, 0.115, 0.145, 0.17, 0.187),
                        ((-0.288, -0.343, 0.018), (0.288, 0.372, 0.298)), "verwaltung_spielmass")
    else:
        build_open_room("verwaltung", "PolisarVerwaltung", (-0.108, -0.53, 0.058),
                        (0.108, -0.322, 0.211), -0.55, 0.225, (0.075, 0.115, 0.155, 0.195, 0.208))
