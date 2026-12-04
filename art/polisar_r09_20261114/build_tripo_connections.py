"""Export only the connections needed by the active five-shop Tripo station."""
import hashlib
import json
import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
os.environ.update(SB_POLISA_FIELD_SCALE="1", SB_POLISA_ADMINISTRATION="1", SB_POLISA_CLINIC="1",
                  SB_POLISA_SHOPS="1", SB_POLISA_SHOPS_EXTRA="1")
from build_station import DECK_TOP, E, L, OUT, Part, centre, size

SERVICE_FLOOR_TOP = DECK_TOP - .003
ROOM_ASSETS = OUT.parent / "polisa_raeume_20261201"
# Source boxes in Godot/glTF axes (x, height, z). The retained room shells
# already omit these originals from the walkable rooms.
FITOUT_SOURCES = {
    "terminal": ("verwaltung", (-.168, .078, -.347), (.169, .321, -.222), 1.55, "Datenterminal"),
    "bed": ("krankenstation", (-.164, .117, -.083), (-.005, .363, .231), .88, "Behandlungsliege"),
    "cabinet": ("krankenstation", (-.417, .117, -.089), (-.313, .330, .058), 1.58, "Klinikablage"),
}


def box(part, rect, low, high, color):
    x, z = centre(rect)
    width, length = size(rect)
    part.box(x, z, low, width, length, high - low, color, 0.0)


def connections():
    part = Part("Struktur_Innenbereich", "Tripo-Anschluesse")
    concourse = L["sectors"][0]["concourse"]
    for deck in L["decks"]:
        name, rect = deck["id"], deck["rect"]
        top = DECK_TOP
        if name == "hub":
            # The two layout rectangles overlap. Draw a single continuous floor.
            rect = (*rect[:3], concourse[1])
        if name in L["shop_modules"]:
            # The three adjoining shops share a single support with no seam
            # under the hex centres on the room boundaries.
            if name in ("armor", "engineering"):
                continue
            if name == "infantry":
                engineering = next(deck for deck in L["decks"] if deck["id"] == "engineering")
                rect = (*rect[:2], engineering["rect"][2], rect[3])
            top = 0.012
        if name in ("administration", "medical"):
            # The service meshes use different floor offsets. Keep their support
            # under the room and bridge the door sill to the glass corridor.
            top = -0.2
            x, z = L[name]["door"]
            half_width = L[name]["door_width"] / 2
            box(part, (x - half_width, z - 1.2, x + half_width, rect[3]), top - .015, DECK_TOP, "deck")
            floor = L[name]["fitout_floor"]
            if name == "administration":
                # Cover the original gap between the entry sill and the area
                # whose floor was cut away with the oversized original desk.
                front_wall = L[name]["blockers"][3]
                floor = (*floor[:3], front_wall[1] - .02)
            box(part, floor, top - .015, SERVICE_FLOOR_TOP, "deck")
        box(part, rect, top - .38, top, "deck")
    for wall in L["walls"]:
        if wall["room"] in ("administration_corridor", "medical_corridor"):
            continue  # These barriers are already in the Tripo geometry.
        x0, z0, x1, z1 = wall["rect"]
        box(part, (x0 + .003, z0 + .003, x1 - .003, z1 - .003), DECK_TOP - .008, .56, "steel_dark")
    for passage in L["passages"]:
        if passage["wall_group"] != "pad_access_":
            continue
        x, z = passage["center"]
        half_width = passage["width"] / 2
        for side in (-1, 1):
            part.box(x + side * (half_width + .10), z, .026, .18, .24, .93, "ochre", .025)
    # The slim station deck bears on the axle below the concourse.
    shaft_z = E["axle_z"]
    box(part, (concourse[0], shaft_z - .45, concourse[2], shaft_z + .45), -.73, -.31, "steel_dark")
    return part


def blocker_marks():
    part = Part("Bodenmarkierungen", "Tripo-Anschluesse")
    for furniture in L["furniture"]:
        x0, z0, x1, z1 = furniture["rect"]
        # Flat boundary paint shows exactly where the former bench footprint
        # blocks movement, without introducing a second furniture model.
        for bounds in ((x0, z0, x1, z0 + .07), (x0, z1 - .07, x1, z1),
                       (x0, z0 + .073, x0 + .07, z1 - .073),
                       (x1 - .07, z0 + .073, x1, z1 - .073)):
            box(part, bounds, DECK_TOP - .003, DECK_TOP + .003, "steel_dark")
    return part


def import_original_fitout(kind):
    source, low, high, _, _ = FITOUT_SOURCES[kind]
    bpy.ops.import_scene.gltf(filepath=str(ROOM_ASSETS / f"{source}.glb"))
    obj, = [item for item in bpy.context.selected_objects if item.type == "MESH"]
    obj.data.transform(obj.matrix_world)
    obj.matrix_world.identity()
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bounds = ((low[0], high[0]), (-high[2], -low[2]), (low[1], high[1]))
    for axis, (lower, upper) in enumerate(bounds):
        direction = Vector((0, 0, 0))
        direction[axis] = 1
        for border, lower_end in ((lower, True), (upper, False)):
            point = direction * border
            bmesh.ops.bisect_plane(mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=1e-6,
                                 plane_co=point, plane_no=direction, clear_inner=lower_end, clear_outer=not lower_end)
    bmesh.ops.dissolve_degenerate(mesh, dist=1e-6, edges=list(mesh.edges))
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    assert mesh.faces, f"The source crop of {kind} has no faces"
    # Fix collapsed UVs introduced by cutting a scan triangle at the crop edge.
    layer = mesh.loops.layers.uv.active
    for triangle in mesh.faces:
        a, b, c = [loop[layer].uv.copy() for loop in triangle.loops]
        if abs((b - a).cross(c - a)) <= 1e-12:
            triangle.loops[1][layer].uv = a + Vector((.00005, 0))
            triangle.loops[2][layer].uv = a + Vector((0, .00005))
    mesh.to_mesh(obj.data)
    mesh.free()
    return obj


def place_fitout():
    templates = {}
    objects = []
    for item in L["fitout"]:
        kind = item["kind"]
        if kind not in templates:
            templates[kind] = import_original_fitout(kind)
        template = templates[kind]
        _, _, _, height, title = FITOUT_SOURCES[kind]
        obj = template.copy()
        obj.data = template.data.copy()
        bpy.context.collection.objects.link(obj)
        x, z = item["center"]
        width, depth = item["size"]
        extents = [(min(v.co[i] for v in obj.data.vertices), max(v.co[i] for v in obj.data.vertices)) for i in range(3)]
        (left, right), (near, far), (bottom, top) = extents
        for vertex in obj.data.vertices:
            vx, vy, vz = vertex.co
            vertex.co = (x + (vx - (left + right) * .5) * width / (right - left),
                         -z + (vy - (near + far) * .5) * depth / (far - near),
                         SERVICE_FLOOR_TOP + (vz - bottom) * height / (top - bottom))
        obj.data.update()
        obj.name = f"Tripo_{title}_{len(objects) + 1}"
        objects.append(obj)
    for template in templates.values():
        bpy.data.objects.remove(template, do_unlink=True)
    return objects


def finish(part):
    bm = part.bm
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    obj, triangles = part.finish()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)
    return obj, triangles


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shaft = Part("Achsanbindung", "Tripo-Anschluesse")
    # Only the connection between the rings, solar wings and tanks. The old
    # mock dock heads have no navigable cells or landing markers.
    width = max(abs(wing["center"][0]) + wing["size"][0] * .5 for wing in E["solar_wings"])
    shaft.pipe((-width, E["axle_z"], E["axle_y"]), (width, E["axle_z"], E["axle_y"]), E["axle_radius"], "steel_dark", 24)
    objects = {obj.name: tris for obj, tris in map(finish, (connections(), blocker_marks(), shaft))}
    objects.update((obj.name, len(obj.data.polygons)) for obj in place_fitout())
    source = ART / "blender" / "polisar_tripo_connections.blend"
    target = OUT / "polisar_tripo_connections.glb"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True, export_apply=True)
    print(json.dumps({"triangles": objects, "glb_sha256": hashlib.sha256(target.read_bytes()).hexdigest()}))


if __name__ == "__main__":
    main()
