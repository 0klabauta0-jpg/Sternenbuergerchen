"""Neues Dach fuer die geschlossenen Gebaeude-Fassungen (Gelaende, Dach, 29.11.2026).

Kopflos in Blender (>= 4.2, getestet mit 5.1):

  blender -b --factory-startup -P tools/gebaeude_dach_neu_blender.py -- <pod|lager> <eingabe.glb> <ausgabe.glb> [bericht.json]

Eingabe: die geschlossene Fassung (N3, Stand d0cfc59d0). Der Knoten "Dach" (altes Rechteck) wird entfernt und durch
ein neues Dach ersetzt (laeuft deshalb auch auf der eigenen Ausgabe noch einmal, ohne etwas zu verdoppeln):

  * Umriss = Wandkrone (Huelle der Oberkante der Aussenwand), nicht das Rechteck; Ueberstand <= 2 cm im Weltmass.
  * Rand/Bruestung umlaufend in Wandfarbe mit dem orangen Streifen der Fassade.
  * Dachflaeche dunkles Grau-Beige mit Paneelfugen (eigene, kachelnde Textur), eigener Knoten "Dach".
  * 2 bis 4 kleine Aufbauten im Dach (Klimakasten, Luefter, beim Lager auch Antennenmast).
  * Pod: kleines, niedrigeres Vordach auf dem Eingangsvorbau; Tank (Dach-Aufbau des Originals) nach innen gerueckt.
  * Innenteile hoeher als die Dachunterseite werden im Dachbereich gekuerzt (nur in der geschlossenen Fassung).

Farben aus dem Texturatlas der Modelle abgenommen (Wand ~ (150,146,130), orange ~ (165,98,36)).
Mit Texturen und UV, damit der Staub-Shader greift (jedes Material hat eine Albedo-Textur).
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

# ---------------------------------------------------------------- Einstellungen je Gebaeude
CFG = {
    "pod": {
        "zc": 0.224,            # Hoehe der Wandkrone (Oberkante Aussenwand)
        "deck": 0.006,          # Plattenstaerke ueber der Krone (Dachflaeche)
        "rim_h": 0.024,         # Bruestung ueber der Krone
        "rim_t": 0.012,         # Bruestungsdicke
        "outset": 0.004,        # Ueberstand ueber die Wand (3,4 m / 1 Rohmass -> 1,4 cm Welt)
        "tile": 0.157,          # Kantenlaenge einer Dachplatte (Paneel)
        "simplify": 0.0012,
        "outline": {"part": "tripo_part_2", "zmin": 0.205},
        "clip": ["tripo_part_131", "tripo_part_217", "tripo_part_220"],
        "move": {"parts": ["tripo_part_5", "tripo_part_30", "tripo_part_68", "tripo_part_69"], "delta": (0.0, -0.035, -0.004)},
        "vorbau": {"zbase": 0.22, "rim_h": 0.014, "rim_t": 0.008, "deck": 0.004, "outset": 0.003,
                   "poly": [(-0.085, -0.296), (0.105, -0.296), (0.105, -0.363), (0.093, -0.375), (-0.073, -0.375), (-0.085, -0.363)]},
        "items": [
            {"typ": "klima", "pos": (-0.10, 0.0), "size": (0.15, 0.09, 0.05)},
            {"typ": "luefter", "pos": (0.12, -0.13), "r": 0.028, "h": 0.03},
        ],
    },
    "lager": {
        "zc": 2.70,
        "deck": 0.06,
        "rim_h": 0.30,
        "rim_t": 0.16,
        "outset": 0.02,
        "tile": 1.25,
        "simplify": 0.035,
        "outline": {"mask": "Mesh", "step": 0.05, "zband": 0.20, "erode": 1, "ymin": -6.5},
        "clip_big": {"inner": 0.80},   # Faces des grossen Netzes ueber der Dachunterseite im Innenbereich weg
        "items": [
            {"typ": "klima", "pos": (1.0, 3.0), "size": (2.2, 1.4, 0.8)},
            {"typ": "luefter", "pos": (-1.8, -1.0), "r": 0.5, "h": 0.45},
            {"typ": "luefter", "pos": (-1.8, 1.6), "r": 0.5, "h": 0.45},
            {"typ": "mast", "pos": (2.5, 5.6), "h": 2.4},
        ],
    },
}

# ---------------------------------------------------------------- Atlas (Pixel, 256 x 256)
WALL = (150, 146, 130)
ORANGE = (165, 98, 36)
STEEL = (48, 50, 46)
GREY = (118, 118, 106)
TEAL = (40, 86, 88)
RED = (170, 44, 32)
DECK = (120, 114, 99)
SEAM = (52, 49, 42)
ATLAS = 256


def _fill(a, x0, y0, x1, y1, col):
    a[y0:y1, x0:x1, :3] = np.array(col, dtype=np.float32) / 255.0
    a[y0:y1, x0:x1, 3] = 1.0


def make_atlas():
    """Teile: Bruestungsstreifen, Flaechen, Gitter. Pixelzeile 0 = unten (Blender)."""
    a = np.zeros((ATLAS, ATLAS, 4), dtype=np.float32)
    a[..., :3] = np.array(GREY, dtype=np.float32) / 255.0
    a[..., 3] = 1.0
    # Randstreifen (x 0..16, y 0..96): Wand - Orange - Wand
    _fill(a, 0, 0, 16, 96, WALL)
    _fill(a, 0, 38, 16, 62, ORANGE)
    # Flaechen (je 16 x 16)
    _fill(a, 16, 0, 32, 16, WALL)
    _fill(a, 32, 0, 48, 16, STEEL)
    _fill(a, 48, 0, 64, 16, GREY)
    _fill(a, 192, 0, 208, 16, TEAL)
    _fill(a, 208, 0, 224, 16, RED)
    # Lamellen (x 64..128, y 0..64): graue Flaeche mit dunklen waagerechten Schlitzen
    _fill(a, 64, 0, 128, 64, GREY)
    for k in range(6):
        y = 6 + k * 10
        _fill(a, 66, y, 126, y + 4, STEEL)
    # Luefterkappe von oben (x 128..192, y 0..64): Gitter mit Ring
    _fill(a, 128, 0, 192, 64, GREY)
    cx, cy = 160, 32
    yy, xx = np.mgrid[0:64, 0:64]
    r = np.hypot(xx - 32, yy - 32)
    ring = (r > 22) & (r < 26)
    hub = r < 5
    slit = (r <= 22) & ((xx % 8) < 3)
    for m in (ring, hub, slit):
        a[0:64, 128:192, :3][m] = np.array(STEEL, dtype=np.float32) / 255.0
    return a


def make_deck_tile(n=128):
    """Eine Dachplatte: dunkles Grau-Beige, Fugen am Rand, Nieten in den Ecken, leichte Maserung."""
    rng = np.random.default_rng(7)
    a = np.zeros((n, n, 4), dtype=np.float32)
    base = np.array(DECK, dtype=np.float32) / 255.0
    noise = rng.normal(0.0, 0.012, (n, n, 1)).astype(np.float32)
    a[..., :3] = base + noise
    a[..., 3] = 1.0
    seam = np.array(SEAM, dtype=np.float32) / 255.0
    w = 3
    a[:w, :, :3] = seam
    a[-w:, :, :3] = seam
    a[:, :w, :3] = seam
    a[:, -w:, :3] = seam
    # Fugenkante hell darueber (Schattenwurf der Platte)
    light = np.array((104, 100, 88), dtype=np.float32) / 255.0
    a[w:w + 2, w:-w, :3] = light
    a[w:-w, w:w + 2, :3] = light
    # Nieten
    for (cx, cy) in ((12, 12), (n - 13, 12), (12, n - 13), (n - 13, n - 13)):
        yy, xx = np.mgrid[0:n, 0:n]
        m = np.hypot(xx - cx, yy - cy) < 2.5
        a[..., :3][m] = seam
    return a


def make_image(name, arr):
    h, w = arr.shape[0], arr.shape[1]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.colorspace_settings.name = "sRGB"
    # Pixel sind sRGB-codiert gemeint; Blender erwartet fuer 8-Bit-Bilder dieselben Werte.
    img.pixels.foreach_set(arr.reshape(-1))
    img.pack()
    return img


def make_material(name, img, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    tex.extension = "REPEAT"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


# ---------------------------------------------------------------- Geometrie-Hilfen
def hull(points):
    pts = sorted(set((round(p[0], 6), round(p[1], 6)) for p in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo = []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    up = []
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def area(poly):
    return 0.5 * sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))


def simplify(poly, tol):
    """Punkte, die (fast) auf der Verbindung ihrer Nachbarn liegen, entfernen."""
    pts = list(poly)
    changed = True
    while changed and len(pts) > 4:
        changed = False
        for i in range(len(pts)):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
            ab = Vector((c[0] - a[0], c[1] - a[1]))
            if ab.length < 1e-9:
                continue
            d = abs((b[0] - a[0]) * ab.y - (b[1] - a[1]) * ab.x) / ab.length
            if d < tol:
                pts.pop(i)
                changed = True
                break
    return pts


def offset_convex(poly, d):
    """Konvexes Vieleck (gegen den Uhrzeigersinn) um d nach aussen (d<0: nach innen) versetzen."""
    n = len(poly)
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        e1 = (p1 - p0).normalized()
        e2 = (p2 - p1).normalized()
        n1 = Vector((e1.y, -e1.x))
        n2 = Vector((e2.y, -e2.x))
        bis = n1 + n2
        denom = max(0.2, bis.dot(n1))
        v = p1 + bis * (d / denom)
        out.append((v.x, v.y))
    return out


def point_in_poly(p, poly):
    x, y = p
    inside = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y):
            if x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
    return inside


# ---------------------------------------------------------------- Szene
def world_verts(o):
    mw = o.matrix_world
    return [mw @ v.co for v in o.data.vertices]


def outline_from_part(cfg):
    o = bpy.data.objects[cfg["outline"]["part"]]
    pts = [(v.x, v.y) for v in world_verts(o) if v.z > cfg["outline"]["zmin"]]
    return hull(pts)


def outline_from_mask(cfg, big):
    """Oberkante der Wand per Strahl von oben abtasten, duenne Teile abtragen (Tuersturz), Huelle bilden."""
    c = cfg["outline"]
    step = c["step"]
    zc = cfg["zc"]
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    ws = world_verts(big)
    mn = [min(w[i] for w in ws) for i in range(3)]
    mx = [max(w[i] for w in ws) for i in range(3)]
    nx = int((mx[0] - mn[0]) / step) + 1
    ny = int((mx[1] - mn[1]) / step) + 1
    mask = np.zeros((ny, nx), dtype=bool)
    sc = bpy.context.scene
    top = Vector((0, 0, mx[2] + 1.0))
    down = Vector((0, 0, -1.0))
    for j in range(ny):
        y = mn[1] + j * step
        if y < c.get("ymin", -1e9):
            continue
        for i in range(nx):
            x = mn[0] + i * step
            hit, loc, _n, _i, _o, _m = sc.ray_cast(dg, Vector((x, y, top.z)), down)
            if hit and abs(loc.z - zc) <= c["zband"]:
                mask[j, i] = True
    er = mask.copy()
    for _ in range(c["erode"]):
        m = er.copy()
        m[1:, :] &= er[:-1, :]
        m[:-1, :] &= er[1:, :]
        m[:, 1:] &= er[:, :-1]
        m[:, :-1] &= er[:, 1:]
        er = m
    js, is_ = np.nonzero(er)
    pts = []
    for j, i in zip(js, is_):
        x = mn[0] + i * step
        y = mn[1] + j * step
        pts.append((x, y))
    # Ausreisser (Rohre, Tuersturz) abschneiden: Mitte der Seiten = Median der aeussersten Zellen je Zeile/Spalte
    # im mittleren Drittel; die Huelle wird auf dieses Rechteck begrenzt (Ecken-Abschraegungen bleiben)
    xs = np.array([p[0] for p in pts]); ys = np.array([p[1] for p in pts])
    def med_edge(vals_a, vals_b, lo_q, hi_q):
        # vals_a: Gruppierschluessel (gerundet), vals_b: Lage; liefert (Median Minimum, Median Maximum) der mittleren Gruppen
        groups = {}
        for ka, vb in zip(np.round(vals_a / step).astype(int), vals_b):
            groups.setdefault(ka, []).append(vb)
        keys = sorted(groups)
        k0 = keys[int(len(keys) * lo_q)]; k1 = keys[int(len(keys) * hi_q) - 1]
        mins = [min(groups[k]) for k in keys if k0 <= k <= k1]
        maxs = [max(groups[k]) for k in keys if k0 <= k <= k1]
        return float(np.median(mins)), float(np.median(maxs))
    xl, xr = med_edge(ys, xs, 0.35, 0.65)
    yb, yt = med_edge(xs, ys, 0.35, 0.65)
    keep = [(x, y) for x, y in pts]
    H = hull(keep)
    def clip(poly, axis, val, keep_greater):
        out = []
        n = len(poly)
        for i in range(n):
            p, q = poly[i], poly[(i + 1) % n]
            pin = (p[axis] >= val) if keep_greater else (p[axis] <= val)
            qin = (q[axis] >= val) if keep_greater else (q[axis] <= val)
            if pin:
                out.append(p)
            if pin != qin:
                t = (val - p[axis]) / (q[axis] - p[axis])
                out.append((p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1])))
        return out
    H = clip(H, 0, xl, True); H = clip(H, 0, xr, False); H = clip(H, 1, yb, True); H = clip(H, 1, yt, False)
    ded = []
    for p in H:
        if not ded or math.hypot(p[0] - ded[-1][0], p[1] - ded[-1][1]) > 1e-6:
            ded.append(p)
    if math.hypot(ded[0][0] - ded[-1][0], ded[0][1] - ded[-1][1]) <= 1e-6:
        ded.pop()
    return simplify(ded, step * 0.3), c["erode"] * step


def build_roof(cfg, outline, mat_deck, mat_teile, name="Dach"):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    zc = cfg["zc"]
    P = outline
    if area(P) < 0:
        P = list(reversed(P))
    Po = offset_convex(P, cfg["outset"])
    Pi = offset_convex(Po, -cfg["rim_t"])
    z_bot = zc - cfg["rim_h"] * 0.25
    z_deck = zc + cfg["deck"]
    z_rim = zc + cfg["rim_h"]
    rim_v0, rim_v1 = 4.0 / ATLAS, 94.0 / ATLAS
    u_rim = 8.0 / ATLAS
    flat_wall = (24.0 / ATLAS, 8.0 / ATLAS)
    n = len(Po)
    bo = [bm.verts.new((p[0], p[1], z_bot)) for p in Po]
    to = [bm.verts.new((p[0], p[1], z_rim)) for p in Po]
    ti = [bm.verts.new((p[0], p[1], z_rim)) for p in Pi]
    bi = [bm.verts.new((p[0], p[1], z_deck)) for p in Pi]

    def face(vs, mat, uvs):
        f = bm.faces.new(vs)
        f.material_index = mat
        for l, t in zip(f.loops, uvs):
            l[uv].uv = t
        return f

    for i in range(n):
        j = (i + 1) % n
        # Aussenwand mit Streifen (v von unten nach oben)
        face([bo[i], bo[j], to[j], to[i]], 1, [(u_rim, rim_v0), (u_rim, rim_v0), (u_rim, rim_v1), (u_rim, rim_v1)])
        # Oberkante
        face([to[i], to[j], ti[j], ti[i]], 1, [flat_wall] * 4)
        # Innenwand
        face([ti[i], ti[j], bi[j], bi[i]], 1, [flat_wall] * 4)
    # Dachflaeche
    t = cfg["tile"]
    deck_face = bm.faces.new(bi)
    deck_face.material_index = 0
    for l in deck_face.loops:
        l[uv].uv = (l.vert.co.x / t, l.vert.co.y / t)
    return bm, Pi, z_deck, (Po, Pi)


def _uv_region(f, uv, rect, axes, bb):
    """Planar in ein Teilstueck des Atlas: axes=(a,b) Koordinatenachsen, bb=(min, max) je Achse."""
    u0, v0, u1, v1 = rect
    for l in f.loops:
        c = l.vert.co
        a = (c[axes[0]] - bb[0][0]) / max(1e-9, bb[0][1] - bb[0][0])
        b = (c[axes[1]] - bb[1][0]) / max(1e-9, bb[1][1] - bb[1][0])
        l[uv].uv = (u0 + a * (u1 - u0), v0 + b * (v1 - v0))


def _flat(f, uv, px):
    for l in f.loops:
        l[uv].uv = (px[0] / ATLAS, px[1] / ATLAS)


def add_klima(bm, uv, cx, cy, z0, size):
    sx, sy, h = size
    foot = 0.25 * h
    # Sockel (dunkel)
    b = bmesh.ops.create_cube(bm, size=1.0)
    verts = b["verts"]
    for v in verts:
        v.co = Vector((cx + v.co.x * (sx * 0.96), cy + v.co.y * (sy * 0.9), z0 + foot * 0.5 + v.co.z * foot))
    # Gehaeuse (grau, Lamellen an den vier Seiten)
    g = bmesh.ops.create_cube(bm, size=1.0)
    for v in g["verts"]:
        v.co = Vector((cx + v.co.x * sx, cy + v.co.y * sy, z0 + foot + (h - foot) * 0.5 + v.co.z * (h - foot)))
    for grp, kind in ((b, "sockel"), (g, "gehaeuse")):
        vs = set(grp["verts"])
        faces = {f for v in vs for f in v.link_faces}
        for f in faces:
            f.material_index = 1
            if kind == "sockel":
                _flat(f, uv, (40, 8))
            else:
                nrm = f.normal
                if abs(nrm.z) > 0.9:
                    _flat(f, uv, (56, 8))
                elif abs(nrm.x) > 0.9:
                    _uv_region(f, uv, (66 / ATLAS, 6 / ATLAS, 126 / ATLAS, 58 / ATLAS), (1, 2), ((cy - sy / 2, cy + sy / 2), (z0 + foot, z0 + h)))
                else:
                    _uv_region(f, uv, (66 / ATLAS, 6 / ATLAS, 126 / ATLAS, 58 / ATLAS), (0, 2), ((cx - sx / 2, cx + sx / 2), (z0 + foot, z0 + h)))
    # Unterseiten werden nie gesehen, Sockeloberseite liegt unter dem Gehaeuse
    for grp, top in ((b, True), (g, False)):
        for f in list({f for v in grp["verts"] for f in v.link_faces}):
            if f.is_valid and (f.normal.z < -0.9 or (top and f.normal.z > 0.9)):
                bm.faces.remove(f)


def add_luefter(bm, uv, cx, cy, z0, r, h):
    # Rumpf (Zylinder, 10 Seiten) und Kappe (Kegelstumpf mit Gitterdeckel)
    seg = 10
    h1 = h * 0.6
    ring0 = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z0)) for i in range(seg)]
    ring1 = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z0 + h1)) for i in range(seg)]
    ring2 = [bm.verts.new((cx + r * 1.2 * math.cos(2 * math.pi * i / seg), cy + r * 1.2 * math.sin(2 * math.pi * i / seg), z0 + h1)) for i in range(seg)]
    ring3 = [bm.verts.new((cx + r * 0.85 * math.cos(2 * math.pi * i / seg), cy + r * 0.85 * math.sin(2 * math.pi * i / seg), z0 + h)) for i in range(seg)]
    for i in range(seg):
        j = (i + 1) % seg
        for quad, px in (([ring0[i], ring0[j], ring1[j], ring1[i]], (56, 8)),
                         ([ring1[i], ring1[j], ring2[j], ring2[i]], (40, 8)),
                         ([ring2[i], ring2[j], ring3[j], ring3[i]], (56, 8))):
            # Reihenfolge so, dass die Normale nach aussen/oben zeigt
            f = bm.faces.new(quad)
            f.material_index = 1
            _flat(f, uv, px)
    cap = bm.faces.new(ring3)  # gegen den Uhrzeigersinn -> Normale nach oben
    cap.material_index = 1
    box = ((cx - r * 0.85, cx + r * 0.85), (cy - r * 0.85, cy + r * 0.85))
    _uv_region(cap, uv, (130 / ATLAS, 2 / ATLAS, 190 / ATLAS, 62 / ATLAS), (0, 1), box)


def add_mast(bm, uv, cx, cy, z0, h):
    # Fussplatte + Mast (6-Seiten, schmal) + rotes Licht
    bp = bmesh.ops.create_cube(bm, size=1.0)
    for v in bp["verts"]:
        v.co = Vector((cx + v.co.x * 0.5, cy + v.co.y * 0.5, z0 + 0.1 + v.co.z * 0.2))
    seg = 6
    r = 0.07
    r0 = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z0 + 0.2)) for i in range(seg)]
    r1 = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z0 + h)) for i in range(seg)]
    for i in range(seg):
        j = (i + 1) % seg
        f = bm.faces.new([r0[i], r0[j], r1[j], r1[i]])
        f.material_index = 1
        _flat(f, uv, (56, 8))
    # Querstab und Licht
    arm = bmesh.ops.create_cube(bm, size=1.0)
    for v in arm["verts"]:
        v.co = Vector((cx + v.co.x * 1.0, cy + v.co.y * 0.07, z0 + h * 0.8 + v.co.z * 0.07))
    lamp = bmesh.ops.create_cube(bm, size=1.0)
    for v in lamp["verts"]:
        v.co = Vector((cx + v.co.x * 0.1, cy + v.co.y * 0.1, z0 + h + 0.05 + v.co.z * 0.1))
    for grp, px in ((bp, (56, 8)), (arm, (56, 8)), (lamp, (216, 8))):
        for f in list({f for v in grp["verts"] for f in v.link_faces}):
            f.material_index = 1
            _flat(f, uv, px)
    for grp in (bp, arm, lamp):
        for f in list({f for v in grp["verts"] for f in v.link_faces}):
            if f.is_valid and f.normal.z < -0.9:
                bm.faces.remove(f)


def make_cap(cfg_v, name, mat_deck, mat_teile, poly):
    """Eigenes, niedrigeres Dach (Vorbau): gleiches Bauprinzip wie das Hauptdach."""
    sub = {"zc": cfg_v["zbase"], "deck": cfg_v["deck"], "rim_h": cfg_v["rim_h"], "rim_t": cfg_v["rim_t"],
           "outset": cfg_v["outset"], "tile": cfg_v.get("tile", 0.157)}
    return build_roof(sub, poly, mat_deck, mat_teile)


def clip_faces(o, zc, inner_poly=None):
    """Faces mit einem Punkt ueber zc (und, wenn gegeben, im Innenbereich) loeschen."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    mw = o.matrix_world
    kill = []
    for f in bm.faces:
        ws = [mw @ v.co for v in f.verts]
        if max(w.z for w in ws) <= zc:
            continue
        if inner_poly is not None:
            cx = sum(w.x for w in ws) / len(ws)
            cy = sum(w.y for w in ws) / len(ws)
            if not point_in_poly((cx, cy), inner_poly):
                continue
        kill.append(f)
    n = len(kill)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    # lose Punkte und Kanten aufraeumen
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    return n


def stats(o):
    me = o.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def main():
    a = sys.argv[sys.argv.index("--") + 1:]
    which, src, dst = a[0], a[1], a[2]
    report_path = a[3] if len(a) > 3 else None
    cfg = CFG[which]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    for o in list(bpy.data.objects):
        if o.name == "Dach" or o.name.startswith("Dach."):
            bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)
    bpy.context.view_layer.update()
    rep = {"gebaeude": which, "quelle": os.path.basename(src)}

    # Umriss
    if "part" in cfg["outline"]:
        outline = outline_from_part(cfg)
    else:
        big = [o for o in bpy.data.objects if o.type == "MESH"][0]
        clipped_hull, erode = outline_from_mask(cfg, big)
        outline = offset_convex(clipped_hull, erode + 0.25 * cfg["outline"]["step"])
    outline = simplify(outline, cfg["simplify"])
    if area(outline) < 0:
        outline = list(reversed(outline))
    rep["umriss_punkte"] = len(outline)
    rep["umriss_min_max"] = [min(p[0] for p in outline), max(p[0] for p in outline), min(p[1] for p in outline), max(p[1] for p in outline)]

    # Materialien
    img_deck = make_image("dach_deck_tex", make_deck_tile())
    img_teile = make_image("dach_teile_tex", make_atlas())
    mat_deck = make_material("dach_deck", img_deck)
    mat_teile = make_material("dach_teile", img_teile)

    bm, Pi, z_deck, (Po, Pi2) = build_roof(cfg, outline, mat_deck, mat_teile)
    uv = bm.loops.layers.uv["UVMap"]
    for it in cfg["items"]:
        x, y = it["pos"]
        if not point_in_poly((x, y), Pi):
            raise SystemExit("Aufbau ausserhalb der Dachflaeche: %s" % it)
        if it["typ"] == "klima":
            add_klima(bm, uv, x, y, z_deck, it["size"])
        elif it["typ"] == "luefter":
            add_luefter(bm, uv, x, y, z_deck, it["r"], it["h"])
        elif it["typ"] == "mast":
            add_mast(bm, uv, x, y, z_deck, it["h"])
    # Vorbau
    if "vorbau" in cfg:
        v = cfg["vorbau"]
        bm2, _pi, _zd, _ = make_cap(v, "Vorbau", mat_deck, mat_teile, v["poly"])
        tmp = bpy.data.meshes.new("tmp")
        bm2.to_mesh(tmp)
        bm2.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new("Dach")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat_deck)
    me.materials.append(mat_teile)
    dach = bpy.data.objects.new("Dach", me)
    bpy.context.scene.collection.objects.link(dach)
    me.calc_loop_triangles()
    rep["dach_dreiecke"] = len(me.loop_triangles)
    ws = [dach.matrix_world @ v.co for v in me.vertices]
    rep["dach_z"] = [min(w.z for w in ws), max(w.z for w in ws)]
    rep["dach_xy"] = [min(w.x for w in ws), max(w.x for w in ws), min(w.y for w in ws), max(w.y for w in ws)]

    # Innenteile, die durchragen: im Dachbereich kuerzen
    zc = cfg["zc"]
    clipped = {}
    for nm in cfg.get("clip", []):
        clipped[nm] = clip_faces(bpy.data.objects[nm], zc - 0.002)
    if "clip_big" in cfg:
        big = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Dach"][0]
        inner = offset_convex(outline, -cfg["clip_big"]["inner"])
        clipped[big.name] = clip_faces(big, zc - 0.02, inner)
    rep["gekuerzt_faces"] = clipped

    # Tank (Aufbau aus dem Original) nach innen ruecken
    if "move" in cfg:
        d = Vector(cfg["move"]["delta"])
        for nm in cfg["move"]["parts"]:
            o = bpy.data.objects[nm]
            o.matrix_world = Matrix.Translation(d) @ o.matrix_world
    bpy.context.view_layer.update()

    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_yup=True, export_image_format="AUTO",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    rep["ausgabe_bytes"] = os.path.getsize(dst)
    if report_path:
        with open(report_path, "w", encoding="utf-8") as f:
            json.dump(rep, f, indent=1)
    print("DACH_BERICHT", json.dumps(rep))


main()
