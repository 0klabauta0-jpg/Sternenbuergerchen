"""Prueft ein Dach (kopflos in Blender): Wandkrone ausserhalb des Dachumrisses?  Aufruf:
blender -b --factory-startup -P tools/gebaeude_dach_pruefen_blender.py -- <glb> <zc> <schritt> [band_unten band_oben [z_unterkante_bruestung]]
Gibt aus: Zellen mit Treffer der Hoehe zc-unten..zc+oben, die ausserhalb des aeusseren Dachumrisses liegen (mit Abstand), und
Zellen des Dachumrisses, in denen unter dem Dach keine Wand liegt (Ueberstand)."""
import sys, bpy, numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
path, zc, step = a[0], float(a[1]), float(a[2])
lo = float(a[3]) if len(a) > 3 else 0.15
hi = float(a[4]) if len(a) > 4 else 0.2
zbot_arg = float(a[5]) if len(a) > 5 else None   # Unterkante der Bruestung des Hauptdachs (sonst tiefster Punkt)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
dach = bpy.data.objects["Dach"]
others = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Dach"]
# aeusserer Umriss: Huelle der Dach-Eckpunkte in der Naehe der Hoehe zc (Unterkante der Bruestung)
vs = [dach.matrix_world @ v.co for v in dach.data.vertices]
zmin = zbot_arg if zbot_arg is not None else min(v.z for v in vs)
bot = [(v.x, v.y) for v in vs if abs(v.z - zmin) < 1e-4]
def hull(points):
    pts = sorted(set(points))
    def cross(o, a, b): return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    lo_ = []
    for p in pts:
        while len(lo_) >= 2 and cross(lo_[-2], lo_[-1], p) <= 0: lo_.pop()
        lo_.append(p)
    up = []
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0: up.pop()
        up.append(p)
    return lo_[:-1] + up[:-1]
H = hull(bot)
def dist_out(p):
    # Abstand eines Punkts ausserhalb des konvexen Vielecks (0 innen)
    best = -1e9
    n = len(H)
    for i in range(n):
        x1, y1 = H[i]; x2, y2 = H[(i+1) % n]
        ex, ey = x2-x1, y2-y1
        l = (ex*ex+ey*ey) ** 0.5
        d = ((p[0]-x1)*ey - (p[1]-y1)*ex) / l   # rechts der Kante (CCW -> aussen) positiv
        best = max(best, d)
    return best
# Szene ohne Dach fuer die Strahlen
bpy.data.objects.remove(dach)
dg = bpy.context.evaluated_depsgraph_get(); dg.update()
sc = bpy.context.scene
ws = [o.matrix_world @ v.co for o in others for v in o.data.vertices]
mn = [min(w[i] for w in ws) for i in range(3)]; mx = [max(w[i] for w in ws) for i in range(3)]
nx = int((mx[0]-mn[0])/step)+1; ny = int((mx[1]-mn[1])/step)+1
out = []; inside_empty = 0; inside_total = 0
for j in range(ny):
    for i in range(nx):
        x = mn[0]+i*step; y = mn[1]+j*step
        hit, loc, *_ = sc.ray_cast(dg, Vector((x, y, mx[2]+1)), Vector((0, 0, -1)))
        d = dist_out((x, y))
        has = hit and (zc-lo) <= loc.z <= (zc+hi)
        if d > 0 and has: out.append((round(x, 3), round(y, 3), round(d, 3), round(loc.z, 3)))
        if d < -0.0 and d > -(step*1.5) :   # Randstreifen innen
            inside_total += 1
            if not (hit and loc.z >= zc-lo): inside_empty += 1
# Kantenvergleich (Mitte jeder Seite): aeusserste Wandkronenzelle vs. Dachumriss
hx = [p[0] for p in H]; hy = [p[1] for p in H]
cx = (min(hx)+max(hx))/2; cy = (min(hy)+max(hy))/2
def crown(x, y):
    hit, loc, *_ = sc.ray_cast(dg, Vector((x, y, mx[2]+1)), Vector((0, 0, -1)))
    return hit and (zc-lo) <= loc.z <= (zc+hi)
res = {}
for nm, rng, fixed, axis in (("x_min", np.arange(min(hx)-0.4, cx, step/2), cy, 0), ("x_max", np.arange(max(hx)+0.4, cx, -step/2), cy, 0)):
    for v in rng:
        if crown(v, fixed): res[nm] = round(v, 3); break
for nm, rng in (("y_min", np.arange(min(hy)-0.4, cy, step/2)), ("y_max", np.arange(max(hy)+0.4, cy, -step/2))):
    for v in rng:
        if crown(cx, v): res[nm] = round(v, 3); break
print("PRUEF Mitte der Seiten: aeusserste Wandkrone", res, "Dachumriss x", round(min(hx), 3), round(max(hx), 3), "y", round(min(hy), 3), round(max(hy), 3))
print("PRUEF aussen: Zellen mit Wandkrone ausserhalb:", len(out), "max Abstand", max([o[2] for o in out], default=0))
print("PRUEF aussen Beispiele", sorted(out, key=lambda o: -o[2])[:8])
print("PRUEF Randstreifen innen ohne Wand darunter:", inside_empty, "von", inside_total)
