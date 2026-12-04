"""Prepare the original Polisar corridor mesh for the existing service halls."""
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
from build_administration_room import cut_volume

OUT = ART.parents[1] / "Assets/curated/polisa_raeume_20261201"
SOURCE = ART / "source/gang_fenster_red.glb"
WALK_HALF_WIDTH = 2.5
DOOR_CLEAR_HEIGHT = 2.1 * 1.1632
SOURCE_FLOOR_Z = 0.14


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    corridor, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    bpy.context.view_layer.update()
    corridor.data.transform(corridor.matrix_world)
    corridor.parent = None
    corridor.matrix_world = Matrix.Identity(4)
    corridor.name = "PolisarTripoGang"

    for vertex in corridor.data.vertices:
        x = vertex.co.x
        # Put the interior wall face on the existing blocked edge. The outer
        # housing can be narrower because it lies above the technical deck.
        side = min(abs(x), 1.65) * 1.58 + max(abs(x) - 1.65, 0.0) * 0.65
        vertex.co.x = side if x >= 0.0 else -side
        vertex.co.z = (vertex.co.z - SOURCE_FLOOR_Z) * 1.18

    bm = bmesh.new()
    bm.from_mesh(corridor.data)
    # Widen the original end frames to the established hall approach. Keep the
    # floor and crown of the model so adjacent modules meet in the same style.
    for near, far in ((-6.1, -4.85), (4.85, 6.1)):
        cut_volume(bm, (-WALK_HALF_WIDTH, near, 0.06), (WALK_HALF_WIDTH, far, DOOR_CLEAR_HEIGHT))
    bmesh.ops.triangulate(bm, faces=[face for face in bm.faces if len(face.verts) > 3])
    bmesh.ops.dissolve_degenerate(bm, dist=0.00001, edges=list(bm.edges))
    bmesh.ops.delete(bm, geom=[face for face in bm.faces if face.calc_area() < 1e-8], context="FACES")
    # Exported window trim includes double surface triangles in the original scan.
    duplicates = [Vector(point) for point in (
        (-2.9246814, 1.5446992, 1.3012972), (-2.9335723, 1.5446992, 1.4050589),
        (3.0059705, -1.3864191, 1.4258115), (2.9970794, -1.3864191, 1.529573),
        (2.9754868, -4.2002926, 2.6248348), (-2.8154483, -0.6927213, 0.99693),
    )]
    overlaps = [face for face in bm.faces if any((face.calc_center_median() - target).length < 0.00005 for target in duplicates)]
    assert len(overlaps) == len(duplicates)
    bmesh.ops.delete(bm, geom=overlaps, context="FACES")
    # Repair source winding on connected surfaces without welding UV seams.
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(corridor.data)
    bm.free()
    corridor.data.update()
    bpy.context.view_layer.update()

    surface = BVHTree.FromObject(corridor, bpy.context.evaluated_depsgraph_get())
    for x in (-2.35, -1.6, -0.8, 0.0, 0.8, 1.6, 2.35):
        for z in (0.25, 0.75, 1.25, 1.75, 2.35):
            hit = surface.ray_cast(Vector((x, -6.1, z)), Vector((0, 1, 0)), 12.2)[0]
            assert hit is None, (x, z, hit)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "blender/gang_begehbar.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "gang_begehbar.glb"), export_format="GLB")
    print(f"POLISAR_TRIPO_GANG_PASS triangles={len(corridor.data.polygons)} dimensions={tuple(corridor.dimensions)}")


if __name__ == "__main__":
    main()
