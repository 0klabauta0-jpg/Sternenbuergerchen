# Blender 5.1, Hintergrundlauf: Entermesser (cutlass_01, refinement_03) von hinten-schraeg als freigestellte Ebene.
import bpy, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb, out_path, view = argv[0], argv[1], (argv[2] if len(argv) > 2 else "rear")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
for o in objs:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    for p in o.data.polygons:
        p.use_smooth = True
center = (mn + mx) / 2
size = (mx - mn).length
print("BOUNDS", mn, mx)

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.film_transparent = True
scene.render.resolution_x = 1600
scene.render.resolution_y = 1000
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"

world = bpy.data.worlds.new("W"); scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.05, 0.09, 0.10, 1.0)
bg.inputs[1].default_value = 0.6

# Kamera: hinter dem Schiff, leicht oben und seitlich (Schiff fliegt vom Betrachter weg in die Tiefe)
cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = 50
cam = bpy.data.objects.new("Cam", cam_data); scene.collection.objects.link(cam); scene.camera = cam
# glTF-Import: Blender +Y ist die glTF-Vorwaertsrichtung -Z -> Bug zeigt nach Blender +Y? Ausrichtung per Argument pruefen.
dirs = {"rear": Vector((0.55, -1.0, 0.42)), "front": Vector((0.42, 1.0, 0.55)), "warp": Vector((0.0, 1.0, 0.24)), "side": Vector((1.0, 0.0, 0.3))}
d = dirs.get(view, dirs["rear"]).normalized()
cam.location = center + d * size * (1.25 if view == "warp" else 1.55)
look = center - cam.location
cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()

def sun(name, rot, energy, color):
    l = bpy.data.lights.new(name, "SUN"); l.energy = energy; l.color = color; l.angle = math.radians(8)
    o = bpy.data.objects.new(name, l); scene.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]
# warmes Hauptlicht wie im Hauptmenuebild, kuehles Petrol-Randlicht
sun("Key", (55, 0, 125), 3.4, (1.0, 0.78, 0.55))
sun("Rim", (-60, 0, -30), 2.4, (0.45, 0.80, 0.86))
sun("Fill", (120, 0, 60), 0.5, (0.55, 0.62, 0.70))

# Duesenmitten (aus mission_flight_visual.configure_cutlass_ref03, Godot XYZ -> Blender X,-Z,Y) in Bildkoordinaten
from bpy_extras.object_utils import world_to_camera_view
import json
bpy.context.view_layer.update()
nozzles = []
for side in (-1.0, 1.0):
    for pos, radius in (((side * 4.8617345, 8.0, 2.8004422), 0.72), ((side * 4.6327021, -2.8481226, 2.7067473), 0.34)):
        co = world_to_camera_view(scene, cam, Vector(pos))
        edge = world_to_camera_view(scene, cam, Vector(pos) + Vector((radius, 0, 0)))
        nozzles.append({"px": co.x * scene.render.resolution_x, "py": (1 - co.y) * scene.render.resolution_y,
                        "r_px": abs(edge.x - co.x) * scene.render.resolution_x, "depth": co.z, "main": radius > 0.5})
json.dump(nozzles, open(out_path + ".nozzles.json", "w"), indent=1)
scene.render.filepath = out_path
bpy.ops.render.render(write_still=True)
print("WROTE", out_path)
