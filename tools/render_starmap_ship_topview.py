"""Rendert die Draufsicht eines Schiffsmodells fuer die Sternkarte (Blender, transparent, Nase oben).

Aufruf aus dem Projektstamm:
  blender --background --factory-startup --python tools/render_starmap_ship_topview.py -- <glb> <png> [ortho_scale] [hoehe_px]
Das Bild wird auf den sichtbaren Rumpf zugeschnitten (2 px Rand) und auf hoehe_px (Standard 64) verkleinert.
Licht nach STILGUIDE.md: warmes Tageslicht von links oben, kuehles Umgebungslicht; Farben aus dem Modellmaterial.
"""
import math
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
glb, out = args[0], args[1]
ortho = float(args[2]) if len(args) > 2 else 17.0
target_height = int(args[3]) if len(args) > 3 else 64

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
corners = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
center = (lo + hi) * 0.5

scene = bpy.context.scene
try:
	scene.render.engine = "BLENDER_EEVEE"
except TypeError:
	scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.render.film_transparent = True
scene.render.resolution_x = 512
scene.render.resolution_y = 512
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"

camera_data = bpy.data.cameras.new("Draufsicht")
camera_data.type = "ORTHO"
camera_data.ortho_scale = ortho
camera = bpy.data.objects.new("Draufsicht", camera_data)
scene.collection.objects.link(camera)
camera.location = (center.x, center.y, hi.z + 20.0)
# glTF +Z (Modellnase) liegt in Blender auf -Y; 180 Grad um Z stellt die Nase im Bild nach oben.
camera.rotation_euler = (0.0, 0.0, math.pi)
scene.camera = camera

sun_data = bpy.data.lights.new("Tageslicht", type="SUN")
sun_data.energy = 3.2
sun_data.color = (1.0, 0.93, 0.82)
sun = bpy.data.objects.new("Tageslicht", sun_data)
scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(38.0), math.radians(-22.0), math.radians(140.0))

world = bpy.data.worlds.new("Umgebung")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.70, 0.78, 1.0)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
scene.world = world

scene.render.filepath = out
bpy.ops.render.render(write_still=True)

import numpy as np

raw = bpy.data.images.load(out)
w, h = raw.size
pixels = np.array(raw.pixels[:], dtype=np.float32).reshape(h, w, 4)
ys, xs = np.nonzero(pixels[:, :, 3] > 0.02)
x0, x1 = max(0, xs.min() - 2), min(w, xs.max() + 3)
y0, y1 = max(0, ys.min() - 2), min(h, ys.max() + 3)
crop = pixels[y0:y1, x0:x1].copy()
result = bpy.data.images.new("Draufsicht", x1 - x0, y1 - y0, alpha=True)
result.pixels[:] = crop.ravel()
scale = target_height / float(y1 - y0)
result.scale(max(1, round((x1 - x0) * scale)), target_height)
result.filepath_raw = out
result.file_format = "PNG"
result.save()
print("TOPVIEW", out, result.size[:], tuple(round(v, 3) for v in (hi - lo)))
