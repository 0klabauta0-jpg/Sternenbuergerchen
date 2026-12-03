"""Open the front hatch of the normalized Polisar administration scan."""
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
KIT = ROOT / "Assets/curated/polisa_raeume_20261201"
DOOR_MIN = (-0.108, -0.53, 0.058)
DOOR_MAX = (0.108, -0.322, 0.211)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(KIT / "verwaltung.glb"))
    room, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    room.name = "PolisarVerwaltung"
    bpy.context.view_layer.objects.active = room
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mesh = bmesh.new()
    mesh.from_mesh(room.data)
    for axis, (lower, upper) in enumerate(zip(DOOR_MIN, DOOR_MAX)):
        for border in (lower, upper):
            point, normal = Vector(), Vector()
            point[axis], normal[axis] = border, 1.0
            section = {face for face in mesh.faces if all(
                min(v.co[i] for v in face.verts) <= DOOR_MAX[i] and max(v.co[i] for v in face.verts) >= DOOR_MIN[i]
                for i in range(3))}
            edges = {edge for face in section for edge in face.edges}
            verts = {vert for edge in edges for vert in edge.verts}
            bmesh.ops.bisect_plane(mesh, geom=[*verts, *edges, *section], dist=0.000003,
                                 plane_co=point, plane_no=normal)
    opening = [face for face in mesh.faces if all(a - 0.000001 <= c <= b + 0.000001
               for c, a, b in zip(face.calc_center_median(), DOOR_MIN, DOOR_MAX))]
    assert opening, "Door cut found no faces"
    bmesh.ops.delete(mesh, geom=opening, context="FACES")
    bmesh.ops.triangulate(mesh, faces=[face for face in mesh.faces if len(face.verts) > 3])
    bmesh.ops.dissolve_degenerate(mesh, dist=0.000005, edges=list(mesh.edges))
    slivers = [face for face in mesh.faces if face.calc_area() < 5e-9 and all(
        a - 0.002 <= c <= b + 0.002 for c, a, b in zip(face.calc_center_median(), DOOR_MIN, DOOR_MAX))]
    bmesh.ops.delete(mesh, geom=slivers, context="FACES")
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
        for z in (0.075, 0.115, 0.155, 0.195, 0.208):
            assert bvh.ray_cast(Vector((x, -0.55, z)), Vector((0, 1, 0)), 0.225)[0] is None, (x, z)
    for x in (-0.15, 0.15):
        assert bvh.ray_cast(Vector((x, -0.55, .13)), Vector((0, 1, 0)), 0.225)[0] is not None, x
    print(f"ADMINISTRATION_DOOR_PASS faces={len(room.data.polygons)} dimensions={tuple(room.dimensions)}")

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "blender/verwaltung_begehbar.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(KIT / "verwaltung_begehbar.glb"), export_format="GLB")


if __name__ == "__main__":
    main()
