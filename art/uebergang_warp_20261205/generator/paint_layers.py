# Malt die zwei Ebenen fuer den Warp-Uebergang (E5):
#  1) Hintergrund: Sternfeld mit Nebel in Petrol/Graphit/Knochenweiss, gemalte Pinselstruktur
#  2) Vordergrund: Blender-Render des Entermessers, gemalt gefiltert, mit Duesenschein
# Aufruf: python -I paint_layers.py <ship_raw.png> <out_dir>
#   (<ship_raw.png>.nozzles.json aus render_ship.py wird mitgelesen)
import sys, json, numpy as np
from PIL import Image, ImageFilter

ship_raw, out_dir = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(20261205)

def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32) / 255.0

GRAPHIT = hexc("#293539"); PETROL = hexc("#365C62"); KNOCHEN = hexc("#DBCAAA")
SAND = hexc("#E5B77D"); PFLAUME = hexc("#655965"); NACHT = hexc("#111A1D")

W, H = 2304, 1296

def noise(scale, w=W, h=H):
    gw, gh = max(2, w // scale + 2), max(2, h // scale + 2)
    g = rng.random((gh, gw)).astype(np.float32)
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0

def fbm(base, octaves=5):
    acc = np.zeros((H, W), np.float32); amp = 1.0; tot = 0.0; s = base
    for _ in range(octaves):
        acc += noise(max(4, s)) * amp; tot += amp; amp *= 0.5; s //= 2
    return acc / tot


def kuwahara(rgb, radius):
    """Kuwahara-Filter: je Pixel die Farbe des ruhigsten der vier Nachbarquadranten -> flaechige Pinselbloecke mit Kanten."""
    h, w, _ = rgb.shape
    lum = rgb.mean(axis=2)
    def integral(x):
        return np.pad(x, ((1, 0), (1, 0)) + ((0, 0),) * (x.ndim - 2)).cumsum(0).cumsum(1)
    I = integral(rgb); I2 = integral(lum ** 2); IL = integral(lum)
    r = radius; n = float((r + 1) ** 2)
    ys = np.arange(h)[:, None]; xs = np.arange(w)[None, :]
    best_var = np.full((h, w), np.inf, np.float32); out = np.zeros_like(rgb)
    for dy0, dy1 in ((-r, 0), (0, r)):
        for dx0, dx1 in ((-r, 0), (0, r)):
            y0 = np.clip(ys + dy0, 0, h - 1); y1 = np.clip(ys + dy1, 0, h - 1) + 1
            x0 = np.clip(xs + dx0, 0, w - 1); x1 = np.clip(xs + dx1, 0, w - 1) + 1
            area = ((y1 - y0) * (x1 - x0)).astype(np.float32)
            def box(T):
                return T[y1, x1] - T[y0, x1] - T[y1, x0] + T[y0, x0]
            m = box(IL) / area; v = box(I2) / area - m * m
            mean = box(I) / area[..., None]
            better = v < best_var
            best_var = np.where(better, v, best_var); out = np.where(better[..., None], mean, out)
    return out

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
# Warppunkt (Ziel des Schiffs) rechts der Mitte, leicht oben
wx, wy = W * 0.60, H * 0.40
r = np.sqrt(((xx - wx) / W) ** 2 + ((yy - wy) / H) ** 2)

# Grundverlauf: Graphit-Nacht aussen, Petrol zur Mitte
t = np.clip(1.0 - r * 1.6, 0, 1)[..., None]
img = NACHT * (1 - t) + PETROL * 0.75 * t

# Nebelbaender (diagonal gestreckt, wie breite Pinselzuege)
n1 = fbm(420); n2 = fbm(260)
band = np.clip((n1 - 0.45) * 2.6, 0, 1)
band *= np.clip(1.2 - np.abs((yy - (H * 0.62 - xx * 0.28)) / (H * 0.55)), 0, 1)
img = img * (1 - band[..., None] * 0.7) + PETROL * 1.35 * band[..., None] * 0.7
warm = np.clip((n2 - 0.55) * 3.0, 0, 1) * np.clip(1.0 - r * 2.4, 0, 1)
img = img * (1 - warm[..., None] * 0.6) + SAND * 0.7 * warm[..., None] * 0.6
cool = np.clip((noise(300) - 0.6) * 3.0, 0, 1) * np.clip(r * 1.8 - 0.3, 0, 1)
img = img * (1 - cool[..., None] * 0.35) + PFLAUME * 0.7 * cool[..., None] * 0.35

# leiser Kernschein am Warppunkt (der Blitz selbst kommt in Godot)
core = np.exp(-(r * 9.0) ** 2)[..., None]
img = img + KNOCHEN * core * 0.22

# Pinselstruktur: grobe Farbschollen (Posterisierung + gerichtete Weichzeichnung)
img = kuwahara(np.clip(img, 0, 1).astype(np.float32), 7)
img8 = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
img8 = img8.filter(ImageFilter.ModeFilter(9))
k = [0.0] * 25
for i in range(5):
    k[i * 5 + (4 - i)] = 0.2  # diagonaler Pinselstrich (zweimal = 9 px)
img8 = img8.filter(ImageFilter.Kernel((5, 5), k, 1)).filter(ImageFilter.Kernel((5, 5), k, 1)).filter(ImageFilter.ModeFilter(5))
arr = np.asarray(img8, dtype=np.float32) / 255.0
stroke = noise(6, W, H) * 0.6 + noise(18, W, H) * 0.4
arr = arr * (0.93 + stroke[..., None] * 0.12)

# Sterne: wenige, warm-weiss, groesser nahe dem Warppunkt nicht (ruhig halten)
stars = np.zeros((H, W), np.float32)
count = 900
sx = rng.integers(0, W, count); sy = rng.integers(0, H, count)
bright = rng.random(count) ** 3
stars[sy, sx] = 0.35 + bright * 0.65
st = Image.fromarray((stars * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.9))
st = np.asarray(st, dtype=np.float32) / 255.0 * 2.2
big = rng.choice(count, 40, replace=False)
for i in big:
    st[max(0, sy[i] - 2):sy[i] + 3, max(0, sx[i] - 2):sx[i] + 3] = np.maximum(st[max(0, sy[i] - 2):sy[i] + 3, max(0, sx[i] - 2):sx[i] + 3], 0.55 + bright[i] * 0.45)
arr = arr + KNOCHEN * np.clip(st, 0, 1)[..., None] * 0.9
Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(out_dir + "/warp_hintergrund.png", optimize=True)

# ---- Schiff (Mal-Filter: Kuwahara, Farbstufen in Richtung Stilguide-Palette, Pinselstruktur, weiche Kanten)
s = Image.open(ship_raw).convert("RGBA")
nozzles = json.load(open(ship_raw + ".nozzles.json"))
box = s.getbbox()
padding = 40
box = (box[0] - padding, box[1] - padding, box[2] + padding, box[3] + padding)
s = s.crop(box)
src = np.asarray(s, dtype=np.float32) / 255.0
a = src[..., 3]
c = src[..., :3]
# Hintergrund unter dem Alpha mit Schiffsfarbe auffuellen, damit der Filter keine schwarzen Raender zieht
c = np.where(a[..., None] > 0.02, c, np.array([0.25, 0.30, 0.31], np.float32))
c = kuwahara(c, 5)
c = kuwahara(c, 3)
# Farbstufen: Helligkeit in 5 Stufen, Farbton zur Palette ziehen
lum = c.mean(axis=2, keepdims=True)
steps = np.round(lum * 5.0) / 5.0
c = c * (0.55 + 0.45 * np.clip(steps / np.maximum(lum, 1e-3), 0.6, 1.4))
warm = SAND * 0.5 + KNOCHEN * 0.5
shade = GRAPHIT * 0.6 + PETROL * 0.4
c = c * 0.7 + (shade * (1 - lum) + warm * lum) * 0.3
# warmes Abendlicht von rechts oben, kuehle Petrolschatten unten links (wie Stilreferenz)
hh, ww = a.shape
gy, gx = np.mgrid[0:hh, 0:ww].astype(np.float32)
light = np.clip((gx / ww) * 0.6 + (1 - gy / hh) * 0.4, 0, 1)[..., None]
c = c * (0.88 + 0.22 * light) + np.array([0.06, 0.03, -0.02], np.float32) * light
# Pinselstruktur: kurze diagonale Zuege
stroke = noise(4, ww, hh) * 0.5 + noise(9, ww, hh) * 0.5
st = Image.fromarray((stroke * 255).astype(np.uint8))
k = [0.0] * 25
for i in range(5):
    k[i * 5 + (4 - i)] = 0.2
st = st.filter(ImageFilter.Kernel((5, 5), k, 1)).filter(ImageFilter.Kernel((5, 5), k, 1))
stroke = np.asarray(st, dtype=np.float32) / 255.0
c = c * (0.92 + stroke[..., None] * 0.16)
# Kante: Alpha leicht aufweichen und ausfransen
al = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))
a2 = np.asarray(al, dtype=np.float32) / 255.0
a2 = np.clip((a2 - 0.5) * 1.6 + 0.5 + (stroke - 0.5) * 0.25, 0, 1)
res = np.dstack([np.clip(c, 0, 1), a2])
im = Image.fromarray((res * 255).astype(np.uint8), "RGBA")
full_w, full_h = im.size
im.thumbnail((1100, 1100), Image.LANCZOS)
im.save(out_dir + "/warp_schiff_entermesser.png", optimize=True)
uv = [{"uv": [round((n["px"] - box[0]) / full_w, 4), round((n["py"] - box[1]) / full_h, 4)],
       "radius": round(n["r_px"] / full_w, 4), "main": n["main"]} for n in nozzles]
json.dump(uv, open(out_dir + "/warp_schiff_entermesser_duesen.json", "w"), indent=1)
print("ok", im.size, uv)
