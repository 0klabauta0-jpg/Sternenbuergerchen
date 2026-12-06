# Blender 5.1, Hintergrundlauf: Tripo-Handwerkzeug (Pistolenform) in drei Farbvarianten als GLB ausgeben.
# Aufruf: blender -b -P werkzeug_varianten_blender.py -- <quelle.fbx> <ausgabeordner>
# Quelle: Tripo HD v3.1 text_to_model, Task 01a24a7e-2939-713b-b738-c448f9dc5120, als FBX (Blender-Profil) exportiert.
# Das Grundmodell traegt eine kraeftig gruene Leitflaeche. Sie wird ueber den Farbton freigestellt und je Variante
# umgefaerbt; Helligkeitsverlauf, Abrieb und alle anderen Flaechen bleiben unveraendert.
import bpy, sys, math
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]

LENGTH_M = 0.35  # wie das vorhandene Sanitaetsgeraet (medictool 0,35 m)
VARIANTS = {
    "sani": (0.72, 0.16, 0.13),     # Rot: Sanitaetswerkzeug
    "mining": (0.90, 0.66, 0.12),   # Gelb: Hand-Mining-Tool
    "bergung": (0.15, 0.38, 0.72),  # Blau: Bergungswerkzeug
}


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.fbx(filepath=SRC)
meshes = [o for o in scene.objects if o.type == "MESH"]
assert len(meshes) == 1, "genau ein Mesh erwartet"
obj = meshes[0]
for o in list(scene.objects):
    if o is not obj:
        bpy.data.objects.remove(o, do_unlink=True)
obj.parent = None

# Duese zeigt im Tripo-Export nach -Y (Blender). Nach +Y drehen = glTF -Z (Godot-Vorwaerts wie die Waffen).
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
obj.rotation_euler = (0.0, 0.0, math.radians(180.0))
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
co = np.empty(len(obj.data.vertices) * 3, dtype=np.float32)
obj.data.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
lo, hi = co.min(axis=0), co.max(axis=0)
s = LENGTH_M / float(hi[1] - lo[1])
# Ursprung unten mittig.
co = (co - np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]], dtype=np.float32)) * s
obj.data.vertices.foreach_set("co", co.ravel())
obj.data.update()
obj.location = (0, 0, 0)
dims = co.max(axis=0) - co.min(axis=0)
print("MASSE_M", tuple(round(float(v), 4) for v in dims))

mat = obj.data.materials[0]
tex_node = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
base = tex_node.image
w, h = base.size
px = np.empty(w * h * 4, dtype=np.float32)
base.pixels.foreach_get(px)
px = px.reshape(-1, 4)
rgb = px[:, :3]
mx = rgb.max(axis=1)
mn = rgb.min(axis=1)
sat = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0)
# Farbton in Grad.
r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
d = np.maximum(mx - mn, 1e-6)
hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
# Weiche Maske fuer Gruen (Farbton 80-170 Grad, ausreichend gesaettigt).
hue_w = np.clip(1.0 - np.maximum(0.0, np.abs(hue - 125.0) - 35.0) / 15.0, 0.0, 1.0)
sat_w = np.clip((sat - 0.18) / 0.15, 0.0, 1.0)
mask = hue_w * sat_w
print("GRUENANTEIL", round(float((mask > 0.5).mean()), 4))
lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
ref = float(np.median(lum[mask > 0.8])) if (mask > 0.8).any() else 0.3

for name, color in VARIANTS.items():
    # image.pixels liefert bei 8-Bit-Bildern die gespeicherten sRGB-Werte: Zielfarbe ebenfalls in sRGB.
    target = np.asarray(color, dtype=np.float32)
    shade = np.clip(lum / max(ref, 1e-4), 0.0, 1.6)[:, None]
    new_rgb = np.clip(target[None, :] * shade, 0.0, 1.0)
    out = px.copy()
    out[:, :3] = rgb * (1.0 - mask[:, None]) + new_rgb * mask[:, None]
    img = bpy.data.images.new("werkzeug_%s_basecolor" % name, w, h, alpha=False)
    img.colorspace_settings.name = base.colorspace_settings.name
    img.pixels.foreach_set(out.ravel())
    img.file_format = "JPEG"
    img.pack()
    tex_node.image = img
    obj.name = "werkzeug_%s" % name
    obj.data.name = "werkzeug_%s" % name
    mat.name = "werkzeug_%s" % name
    path = OUT + "/werkzeug_%s_01.glb" % name
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False,
                              export_image_format="JPEG", export_yup=True, export_apply=True)
    print("EXPORT", name, path)
