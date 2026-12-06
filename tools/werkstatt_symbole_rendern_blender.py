# Blender 5.1, Hintergrundlauf: Werkstatt-Symbole aus GLB-Modellen rendern (256 x 256, transparenter Grund).
# Aufruf: blender -b -P render_icons.py -- <repo> <ausgabeordner> [nur_id]
import bpy, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
REPO, OUT = argv[0], argv[1]
ONLY = argv[2] if len(argv) > 2 else ""

# id, Modell, Ausschnitt (Anteil der Hoehe von oben; 1.0 = ganz), Azimut, Elevation, Massstab
# Massstab: Anteil der Bildbreite gegenueber einem bildfuellenden Gewehr (1.0 = fuellt das Bild). Eine Pistole neben dem
# Gewehr staende bei rund 0.35 (30 cm zu 85 cm); Werkzeuge allein in ihrer Kachel stehen bei 0.55 und bleiben gut erkennbar.
JOBS = [
    ("waffe_gewehr", "art/waffen_tripo_20261128/waffe_gewehr_01.glb", 1.0, 28.0, 18.0, 1.0),
    # Tripo-Handwerkzeug in drei Farben (06.12.2026). Allein in der Kachel, daher groesser als die Pistole neben dem Gewehr: 0.55.
    ("werkzeug_sani", "art/werkzeug_tripo_20261206/werkzeug_sani_01.glb", 1.0, 28.0, 18.0, 0.55),
    ("werkzeug_mining", "art/werkzeug_tripo_20261206/werkzeug_mining_01.glb", 1.0, 28.0, 18.0, 0.55),
    ("werkzeug_bergung", "art/werkzeug_tripo_20261206/werkzeug_bergung_01.glb", 1.0, 28.0, 18.0, 0.55),
    ("ruestung_light", "art/figuren_soldat_20261128/soldat_light_01.glb", 0.46, 32.0, 12.0, 1.0),
    ("ruestung_medium", "art/figuren_soldat_20261128/soldat_medium_01.glb", 0.46, 32.0, 12.0, 1.0),
    ("ruestung_heavy", "art/figuren_soldat_20261128/soldat_heavy_01.glb", 0.46, 32.0, 12.0, 1.0),
]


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
    bg.inputs[0].default_value = (0.18, 0.19, 0.2, 1.0)
    bg.inputs[1].default_value = 0.6
    scene.world = world
    return scene


def verts(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in objs:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(deps)
        mesh = ev.to_mesh()
        mw = ev.matrix_world
        out.extend(mw @ v.co for v in mesh.vertices)
        ev.to_mesh_clear()
    return out


def bounds(objs):
    pts = verts(objs)
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def light(name, kind, energy, rot, size=2.0):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    if kind == "AREA":
        data.size = size
    obj = bpy.data.objects.new(name, data)
    obj.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.scene.collection.objects.link(obj)


for job_id, rel, crop, az, el, scale in JOBS:
    if ONLY and job_id != ONLY:
        continue
    scene = reset()
    bpy.ops.import_scene.gltf(filepath=REPO + "/" + rel)
    # Hilfskugel aus dem Tripo-Export (Icosphere, 2 m) gehoert nicht zur Figur.
    for o in list(scene.objects):
        if o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o, do_unlink=True)
    objs = [o for o in scene.objects]
    # Ruhepose der Figuren: Armature auf Rest stellen, damit kein Animationsrest kippt.
    for o in objs:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    lo, hi = bounds(objs)
    size = hi - lo
    # Gewehr: laengste Achse waagerecht vor die Kamera legen.
    if crop >= 1.0 and size.y > size.x:
        root = bpy.data.objects.new("root", None); scene.collection.objects.link(root)
        for o in objs:
            if o.parent is None:
                o.parent = root
        root.rotation_euler[2] = math.radians(90)
        bpy.context.view_layer.update()
        lo, hi = bounds(objs)
        size = hi - lo
    top = hi.z
    bottom = hi.z - size.z * crop
    center = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (top + bottom) / 2))
    cam_data = bpy.data.cameras.new("cam"); cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data); scene.collection.objects.link(cam); scene.camera = cam
    a = math.radians(az); e = math.radians(el)
    direction = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    dist = max(size) * 4.0
    cam.location = center + direction * dist
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    local = [inv @ p for p in verts(objs) if p.z >= bottom - 1e-4]
    if crop < 1.0:
        # Brustbild: Breite auf Rumpf und Schultern begrenzen (die T-Pose-Arme laufen aus dem Bild).
        half = size.z * crop * 0.5
        local = [p for p in local if abs(p.x) <= half * 0.9]
    x0 = min(p.x for p in local); x1 = max(p.x for p in local); y0 = min(p.y for p in local); y1 = max(p.y for p in local)
    cam.location = cam.matrix_world @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0.0))
    cam_data.ortho_scale = max(x1 - x0, y1 - y0) * (1.08 if crop >= 1.0 else 1.04) / scale
    cam_data.clip_end = dist * 4
    # Weiches Schluessellicht oben links, Fuelllicht, Kante von hinten (wie die Lager-Symbole: ruhig, ohne harte Schatten).
    light("key", "SUN", 3.2, (50, 0, -35))
    light("fill", "SUN", 1.1, (65, 0, 120))
    light("rim", "SUN", 1.6, (-60, 0, 20))
    scene.render.filepath = OUT + "/icon_" + job_id + ".png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", job_id, tuple(round(v, 3) for v in size))
