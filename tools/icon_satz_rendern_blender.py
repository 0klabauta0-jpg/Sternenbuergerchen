# Blender 5.1, Hintergrundlauf: Befehlsleisten-Icons aus Tripo-GLBs (06.12.2026, Teil 3 Icon-Satz).
# Alle Icons bekommen dasselbe Material, dasselbe Licht und denselben Blickwinkel; die Kontur setzt
# tools/icon_satz_bogen.py danach aus der Alpha-Maske (gleich breit fuer alle Icons).
# So wird der Satz einheitlich, auch wenn die Tripo-Formen verschieden ausfallen.
# Tripo-GLBs sind meshopt-komprimiert; Blender 5.1 liest sie nicht. Darum Tripo-Export als FBX (Preset blender).
# Aufruf: blender -b -P tools/icon_satz_rendern_blender.py -- <ausgabeordner> <name>=<fbx|glb> [...]
import bpy, bmesh, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
import os
VIEW_SIGN = float(os.environ.get("ICON_VIEW_SIGN", "1"))
JOBS = [a.split("=", 1) for a in argv[1:]]
# Nachbesserung ohne neue Tripo-Credits: name=pfad#drop=2,3 laesst lose Teile weg (Inseln nach Groesse, 0 = groesste);
# name=pfad#cut=zmin,ymin,ymax schneidet Flaechen oberhalb zmin in einem Streifen weg.


def drop_islands(mesh, indices):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    seen = set()
    islands = []
    for face in bm.faces:
        if face.index in seen:
            continue
        stack = [face]
        seen.add(face.index)
        island = []
        while stack:
            f = stack.pop()
            island.append(f)
            for edge in f.edges:
                for other in edge.link_faces:
                    if other.index not in seen:
                        seen.add(other.index)
                        stack.append(other)
        islands.append(island)
    islands.sort(key=len, reverse=True)
    doomed = [f for i in indices if i < len(islands) for f in islands[i]]
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(mesh)
    bm.free()
    print("DROP", indices, "flaechen", len(doomed))

BONE = (0.776, 0.672, 0.485, 1.0)   # UiKit.TITLE #e4d6b9 linear
# Akzent je Gruppe (UI-Baukasten 06.12.2026, Laempchenfarben aus UiKit.LAMP_COLORS, linear).
OCKER = (0.905, 0.522, 0.122, 1.0)   # f4bf62
CYAN = (0.212, 0.815, 0.823, 1.0)    # 7fe9ea
GRUEN = (0.258, 0.745, 0.195, 1.0)   # 8be07a
ACCENT = {
    "angreifen": OCKER, "ziel": OCKER, "nehmen": OCKER, "credits": OCKER, "handel": OCKER, "auftraege": OCKER,
    "bewegen": CYAN, "flanke": CYAN, "aufsitzen": CYAN, "auge": CYAN, "karte": CYAN, "reichweite": CYAN,
    "erreichbar": CYAN, "sprit": CYAN, "sturmvogel": CYAN,
    "trupp": GRUEN, "basis": GRUEN, "kommendes": GRUEN,
}
OCHRE = (0.82, 0.38, 0.05)           # #E9A43C als Kantenlicht


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.2, 0.2, 0.2, 1.0)
    bg.inputs[1].default_value = 0.7
    scene.world = world
    return scene


def material(name, color, emission=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = 0.5
    if emission:
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = 1.0
    mat.use_backface_culling = True
    return mat


def verts(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in objs:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(deps)
        mesh = ev.to_mesh()
        out.extend(ev.matrix_world @ v.co for v in mesh.vertices)
        ev.to_mesh_clear()
    return out


def mark_accent_islands(mesh, view_axis=None):
    # Akzent auf losen Teilen: alle Inseln ausser der groessten (ab 1 % der Flaechen) bekommen Material 1.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    seen = set()
    islands = []
    for face in bm.faces:
        if face.index in seen:
            continue
        stack = [face]
        seen.add(face.index)
        island = []
        while stack:
            f = stack.pop()
            island.append(f)
            for edge in f.edges:
                for other in edge.link_faces:
                    if other.index not in seen:
                        seen.add(other.index)
                        stack.append(other)
        islands.append(island)
    islands.sort(key=len, reverse=True)
    marked = 0
    total = len(bm.faces)
    for island in islands[1:]:
        if len(island) < total * 0.01:
            continue
        for f in island:
            f.material_index = 1
            marked += 1
    if marked == 0 and view_axis is not None:
        # Ein Stueck: die Seitenflaechen (quer zur Blickachse) bekommen den Akzent, die Vorderseite bleibt knochenweiss.
        for f in bm.faces:
            if abs(f.normal.dot(view_axis)) < 0.35:
                f.material_index = 1
                marked += 1
    bm.to_mesh(mesh)
    bm.free()
    return marked


def light(name, kind, energy, rot, color=(1, 1, 1)):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    obj = bpy.data.objects.new(name, data)
    obj.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.scene.collection.objects.link(obj)


for job_id, path in JOBS:
    scene = reset()
    drop = []
    cut = None
    if "#cut=" in path:
        path, spec = path.split("#cut=", 1)
        cut = [float(x) for x in spec.split(",")]
    if "#drop=" in path:
        path, spec = path.split("#drop=", 1)
        drop = [int(x) for x in spec.split(",") if x]
    if path.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in scene.objects if o.type == "MESH"]
    if drop:
        for o in meshes:
            drop_islands(o.data, drop)
    if cut:
        # name=pfad#cut=zmin,ymin,ymax: Flaechen oberhalb zmin im Streifen ymin..ymax entfernen (z. B. ein Kreuz auf dem Dach).
        for o in meshes:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            doomed = []
            for f in bm.faces:
                w = o.matrix_world @ f.calc_center_median()
                if w.z > cut[0] and cut[1] < w.y < cut[2]:
                    doomed.append(f)
            bmesh.ops.delete(bm, geom=doomed, context="FACES")
            bm.to_mesh(o.data)
            bm.free()
            print("CUT", cut, "flaechen", len(doomed))
    body = material("body", BONE)
    bpy.context.view_layer.update()
    pts = verts(meshes)
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    size = hi - lo
    center = (lo + hi) / 2
    # Name endet auf _t: Tripo-Textur behalten (Vergleichsvariante), sonst gemeinsames Material.
    keep_texture = job_id.endswith("_t")
    accent_color = ACCENT.get(job_id.split("_")[0])
    accent = material("akzent", accent_color) if accent_color else None
    accent_faces = 0
    for o in meshes:
        if keep_texture:
            continue
        o.data.materials.clear()
        o.data.materials.append(body)
        if accent is None:
            continue
        o.data.materials.append(accent)
        thin = min(range(3), key=lambda i: size[i])
        accent_faces += mark_accent_islands(o.data, Vector([1.0 if i == thin else 0.0 for i in range(3)]))
    print("AKZENT", job_id, "flaechen", accent_faces)
    # Blickachse: die duennste Achse des Abzeichens zeigt zur Kamera (flache Rueckseite hinten).
    axis = min(range(3), key=lambda i: size[i])
    view = Vector((0, -1, 0))
    up = Vector((0, 0, 1))
    if axis == 2:
        view = Vector((0, 0, 1)); up = Vector((0, 1, 0))
    elif axis == 0:
        view = Vector((VIEW_SIGN, 0, 0)); up = Vector((0, 0, 1))
    # Leichte, fuer alle gleiche Dreiviertelansicht.
    side = view.cross(up).normalized()
    direction = (view + side * 0.32 + up * 0.22).normalized()
    cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data); scene.collection.objects.link(cam); scene.camera = cam
    dist = max(size) * 4.0
    cam.location = center + direction * dist
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y" if axis != 2 else "Y").to_euler()
    if axis == 2:
        cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    local = [inv @ p for p in verts(meshes)]
    x0 = min(p.x for p in local); x1 = max(p.x for p in local); y0 = min(p.y for p in local); y1 = max(p.y for p in local)
    cam.location = cam.matrix_world @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0.0))
    cam_data.ortho_scale = max(x1 - x0, y1 - y0) * 1.1
    cam_data.clip_end = dist * 4
    # Licht relativ zur Kamera: Schluessel oben links, Fuellung, warme Kante von hinten rechts.
    cam_rot = cam.rotation_euler.to_matrix()
    for name, energy, offset, color in (
        ("key", 5.5, Vector((-0.6, 0.7, 0.6)), (1.0, 0.97, 0.92)),
        ("fill", 2.0, Vector((0.7, -0.2, 0.8)), (0.75, 0.9, 1.0)),
        ("rim", 2.2, Vector((0.8, 0.4, -0.9)), OCHRE),
    ):
        to_light = (cam_rot @ offset).normalized()
        data = bpy.data.lights.new(name, "SUN"); data.energy = energy; data.color = color
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = (-to_light).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(obj)
    scene.render.filepath = OUT + "/" + job_id + "_256.png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", job_id, "achse", "xyz"[axis], tuple(round(v, 3) for v in size))
