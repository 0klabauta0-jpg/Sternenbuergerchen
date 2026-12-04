"""Join Tripo window panels into single long assets with end frames only."""

from pathlib import Path
from itertools import combinations

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
KIT = ROOT / "Assets/curated/polisa_raeume_20261201"
OUT = ROOT / "Assets/curated/polisar_r09_20261114"
SOURCE = KIT / "gang_begehbar.glb"
INNER = 4.78
OUTSIDE = 6.0


def section(template, source_bounds, target_bounds):
    lo, hi = source_bounds
    target_lo, target_hi = target_bounds
    mesh = bmesh.new()
    mesh.from_mesh(template.data)
    for value, lower in ((lo, True), (hi, False)):
        bmesh.ops.bisect_plane(mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=1e-6,
                              plane_co=Vector((0, value, 0)), plane_no=Vector((0, 1, 0)),
                              clear_inner=lower, clear_outer=not lower)
    factor = (target_hi - target_lo) / (hi - lo)
    for vertex in mesh.verts:
        vertex.co.y = target_lo + (vertex.co.y - lo) * factor
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    bmesh.ops.dissolve_degenerate(mesh, dist=1e-6, edges=list(mesh.edges))
    data = template.data.copy()
    mesh.to_mesh(data)
    mesh.free()
    obj = bpy.data.objects.new("Tripo_Fensterabschnitt", data)
    bpy.context.collection.objects.link(obj)
    return obj


def qualify(mesh, length):
    mesh.calc_loop_triangles()
    bvh = BVHTree.FromPolygons([v.co for v in mesh.vertices], [tri.vertices for tri in mesh.loop_triangles], all_triangles=True)
    for x in (-2.32, -1.6, -.8, 0, .8, 1.6, 2.32):
        for z in (.25, .75, 1.25, 1.75, 2.35):
            hit = bvh.ray_cast(Vector((x, -length * .5 - .1, z)), Vector((0, 1, 0)), length + .2)[0]
            if hit is not None:
                raise ValueError(f"Blocked service corridor probe {x}, {z}, {hit}")
    floor = [bvh.ray_cast(Vector((0, -length * .5 + i * length / 24, .20)), Vector((0, 0, -1)), .45)[0]
             for i in range(1, 24)]
    if any(point is None for point in floor):
        raise ValueError("An interior floor probe missed the continuous corridor")


def build(name, length):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    template, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    template.data.transform(template.matrix_world)
    template.matrix_world = Matrix.Identity(4)
    cap = OUTSIDE - INNER
    half = length / 2
    span = length - 2 * cap
    repeats = max(1, round(span / (2 * INNER)))
    stride = span / repeats
    pieces = [section(template, (-OUTSIDE, -INNER), (-half, -half + cap))]
    for index in range(repeats):
        start = -half + cap + index * stride
        pieces.append(section(template, (-INNER, INNER), (start, start + stride)))
    pieces.append(section(template, (INNER, OUTSIDE), (half - cap, half)))
    bpy.data.objects.remove(template, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()
    gang = bpy.context.view_layer.objects.active
    gang.name = name
    mesh = bmesh.new()
    mesh.from_mesh(gang.data)
    # Weld the continuous skin and planar floor at the section boundaries.
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-5)
    bmesh.ops.dissolve_degenerate(mesh, dist=1e-6, edges=list(mesh.edges))
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    # The source inlet right end frame has a redundant triangular fan over
    # the top cap. A glTF split at its UV island makes the overlap evident.
    duplicate_fan = [face for face in mesh.faces if
                     all(2.70 < vert.co.x < 2.95 and .48 < vert.co.y + half < .86
                         and abs(vert.co.z - 2.740125) < .00001 for vert in face.verts)
                     and any(abs(vert.co.x - 2.790045) < .00001 and abs(vert.co.y + half - .855888) < .00001
                             for vert in face.verts)]
    if len(duplicate_fan) != 6:
        raise ValueError(f"{name}: the original inlet cap repair does not match the source mesh")
    bmesh.ops.delete(mesh, geom=duplicate_fan, context="FACES")
    duplicate_caps = set()
    for edge in mesh.edges:
        if len(edge.link_faces) <= 2:
            continue
        start, end = [vert.co for vert in edge.verts]
        for first, second in combinations(edge.link_faces, 2):
            first_side = (end - start).cross(first.calc_center_median() - start)
            second_side = (end - start).cross(second.calc_center_median() - start)
            if first.normal.dot(second.normal) > .999 and first_side.dot(second_side) > 0:
                duplicate_caps.add(min((first, second), key=lambda face: face.calc_area()))
    bmesh.ops.delete(mesh, geom=list(duplicate_caps), context="FACES")
    bmesh.ops.delete(mesh, geom=[edge for edge in mesh.edges if edge.is_wire], context="EDGES")
    bmesh.ops.delete(mesh, geom=[vert for vert in mesh.verts if not vert.link_edges], context="VERTS")
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.to_mesh(gang.data)
    mesh.free()
    gang.data.update()
    qualify(gang.data, length)
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "blender" / f"{name}.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True, export_apply=True)
    print(f"POLISAR_TRIPO_CONTINUOUS {name} length={length}, panels={repeats}, tris={len(gang.data.loop_triangles)}")


if __name__ == "__main__":
    build("polisar_tripo_verwaltungsgang", 43.0)
    build("polisar_tripo_klinikgang", 44.124)
