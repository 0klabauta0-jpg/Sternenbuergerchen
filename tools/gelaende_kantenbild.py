"""Paket N2.0: Kantenbild der Karte von oben (Hoehe als Graustufe, Hoehenkanten gruen = begehbar, rot = gesperrt).

Aufruf: python -I tools/gelaende_kantenbild.py <daten-ordner> <ausgabe-ordner> [l3-aufnahme-zoom34.png]
Liest nur die CSV-Dateien der Proben scripts/tests/gelaende_n2_kanten_probe.gd (kanten_*.csv, kantenliste_*.csv) und
gelaende_n2_kamera_probe.gd (kamera_34_0.txt / .csv). Kartendateien werden nicht angefasst.
Schreibt: kanten_ganz.png, kanten_ausschnitt_34.png (Draufsicht, Bildausschnitt als Umriss), kanten_ausschnitt_34_bildraum.png
(auf die Bildansicht entzerrt, direkt neben die Tafel zu legen), kanten_auf_l3_34.png (Kanten ueber der L3-Aufnahme).
"""
import csv
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

KARTE = "satellite_crash_site"
ROW = 0.8660254037844386
RADIUS = 0.5773502691896258
DIRS = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)]
GRUEN = (40, 230, 60)
ROT = (240, 30, 30)
FONT = ImageFont.load_default(size=18)


def plane(q, r):
    return q + 0.5 * r, ROW * r


def lade_felder(daten):
    felder = {}
    with open(os.path.join(daten, "kanten_%s.csv" % KARTE), encoding="utf-8") as f:
        for z in csv.DictReader(f):
            felder[(int(z["q"]), int(z["r"]))] = z
    return felder


def lade_kanten(daten):
    kanten = []
    with open(os.path.join(daten, "kantenliste_%s.csv" % KARTE), encoding="utf-8") as f:
        for z in csv.DictReader(f):
            kanten.append((int(z["q"]), int(z["r"]), int(z["d"]), float(z["delta"]), z["begehbar"] == "1"))
    return kanten


def kanten_linie(q, r, d):
    """Endpunkte der gemeinsamen Hexkante in Ebenen-Koordinaten."""
    ax, az = plane(q, r)
    bx, bz = plane(q + DIRS[d][0], r + DIRS[d][1])
    mx, mz = (ax + bx) / 2, (az + bz) / 2
    dx, dz = bx - ax, bz - az
    n = math.hypot(dx, dz)
    tx, tz = -dz / n, dx / n
    h = RADIUS / 2
    return (mx + tx * h, mz + tz * h), (mx - tx * h, mz - tz * h)


def zeichne(felder, kanten, s, lo, hi, breite_linie):
    w = int(math.ceil((hi[0] - lo[0]) * s))
    h = int(math.ceil((hi[1] - lo[1]) * s))
    bild = Image.new("RGB", (w, h), (18, 18, 18))
    d = ImageDraw.Draw(bild)
    hoch = max(float(z["stand"]) for z in felder.values()) or 1.0

    def px(p):
        return ((p[0] - lo[0]) * s, (p[1] - lo[1]) * s)

    for (q, r), z in felder.items():
        cx, cz = plane(q, r)
        if cx < lo[0] - 1 or cx > hi[0] + 1 or cz < lo[1] - 1 or cz > hi[1] + 1:
            continue
        g = int(40 + 190 * float(z["stand"]) / hoch)
        farbe = (g, g, g)
        if z["unwalk"] == "1":
            farbe = (int(g * 0.55), int(g * 0.55), int(g * 0.6))
        if z["pad"] == "1":
            farbe = (200, 60, 200)          # Gebaeude / Pad-Feld
        elif z["flat"] == "1":
            farbe = (60, 110, 230)          # Strasse / Bruecke
        if z["objekt"] == "resource_wreck_solid":
            farbe = (230, 200, 40)
        if int(z["rampe"]) >= 0:
            farbe = (0, 230, 230)           # Rampenfeld (Stufe + 0,5)
        ecken = [px((cx + math.cos(math.radians(30 + 60 * i)) * RADIUS, cz + math.sin(math.radians(30 + 60 * i)) * RADIUS)) for i in range(6)]
        d.polygon(ecken, fill=farbe)
    for q, r, dd, delta, ok in kanten:
        cx, cz = plane(q, r)
        if cx < lo[0] - 1 or cx > hi[0] + 1 or cz < lo[1] - 1 or cz > hi[1] + 1:
            continue
        a, b = kanten_linie(q, r, dd)
        d.line([px(a), px(b)], fill=GRUEN if ok else ROT, width=breite_linie)
    return bild


def legende(bild, zahlen):
    d = ImageDraw.Draw(bild)
    zeilen = [("gruen: begehbare Hoehenkante (Rampenuebergang)", GRUEN), ("rot: gesperrte Hoehenkante", ROT),
              ("cyan: Rampenfeld", (0, 230, 230)), ("magenta: Gebaeude/Pad", (200, 60, 200)),
              ("blau: Strasse/Bruecke", (60, 110, 230)), ("gelb: Wrack", (230, 200, 40)),
              ("grau: Hoehe (hell = hoch), dunkler Ton = nicht begehbar", (200, 200, 200))] + [(z, (255, 255, 255)) for z in zahlen]
    hoehe = 24 * len(zeilen) + 12
    d.rectangle([8, 8, 640, 8 + hoehe], fill=(0, 0, 0))
    for i, (t, c) in enumerate(zeilen):
        d.text((16, 14 + 24 * i), t, fill=c, font=FONT)


def zahlen_aus(kanten):
    z = {}
    for _, _, _, delta, ok in kanten:
        z[(ok, delta)] = z.get((ok, delta), 0) + 1
    gb = sum(n for (ok, _), n in z.items() if ok)
    gs = sum(n for (ok, _), n in z.items() if not ok)
    d1 = z.get((False, 1.0), 0)
    return ["Kanten: %d begehbar, %d gesperrt" % (gb, gs), "darunter gesperrt, eine Stufe (1,0): %d" % d1,
            "begehbar nur als Rampenuebergang (0,5): %d" % z.get((True, 0.5), 0)]


def lade_kamera(daten):
    quad = {}
    with open(os.path.join(daten, "kamera_34_0.txt"), encoding="utf-8") as f:
        for zeile in f:
            if zeile.startswith("boden y=3.0"):
                t = zeile.split()
                bild = tuple(int(v) for v in t[2].split("=")[1].split(","))
                pl = tuple(float(v) for v in t[3].split("=")[1].split(","))
                quad[bild] = pl
    return quad


def perspektive(quell_pts, ziel_pts):
    """Koeffizienten fuer Image.transform(PERSPECTIVE): Zielpixel -> Quellpixel."""
    a = []
    b = []
    for (x, y), (u, v) in zip(ziel_pts, quell_pts):
        a.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        a.append([0, 0, 0, x, y, 1, -v * x, -v * y])
        b += [u, v]
    n = 8
    m = [row[:] + [b[i]] for i, row in enumerate(a)]
    for i in range(n):
        p = max(range(i, n), key=lambda k: abs(m[k][i]))
        m[i], m[p] = m[p], m[i]
        for k in range(n):
            if k != i:
                f = m[k][i] / m[i][i]
                m[k] = [x - f * y for x, y in zip(m[k], m[i])]
    return [m[i][n] / m[i][i] for i in range(n)]


def main():
    daten, aus = sys.argv[1], sys.argv[2]
    l3 = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(aus, exist_ok=True)
    felder = lade_felder(daten)
    kanten = lade_kanten(daten)
    zahlen = zahlen_aus(kanten)
    ebenen = [plane(q, r) for q, r in felder]
    lo = (min(p[0] for p in ebenen) - 1, min(p[1] for p in ebenen) - 1)
    hi = (max(p[0] for p in ebenen) + 1, max(p[1] for p in ebenen) + 1)
    ganz = zeichne(felder, kanten, 6, lo, hi, 2)
    quad = lade_kamera(daten)
    umriss = [quad[k] for k in [(0, 0), (1280, 0), (1280, 720), (0, 720)]]
    dg = ImageDraw.Draw(ganz)
    dg.polygon([((x - lo[0]) * 6, (z - lo[1]) * 6) for x, z in umriss], outline=(255, 255, 0), width=4)
    legende(ganz, zahlen)
    ganz.save(os.path.join(aus, "kanten_ganz.png"))
    # Ausschnitt Zoom 34, Draufsicht (Begrenzung der Bildflaeche in gelb)
    xs = [p[0] for p in umriss]
    zs = [p[1] for p in umriss]
    alo = (min(xs) - 2, min(zs) - 2)
    ahi = (max(xs) + 2, max(zs) + 2)
    s = 22
    aus_bild = zeichne(felder, kanten, s, alo, ahi, 4)
    da = ImageDraw.Draw(aus_bild)
    da.polygon([((x - alo[0]) * s, (z - alo[1]) * s) for x, z in umriss], outline=(255, 255, 0), width=5)
    legende(aus_bild, zahlen)
    aus_bild.save(os.path.join(aus, "kanten_ausschnitt_34.png"))
    # Auf die Bildansicht entzerrt (Boden bei y = 3): Zielpixel (1280 x 720) -> Quellpixel in aus_bild
    quell = [((x - alo[0]) * s, (z - alo[1]) * s) for x, z in umriss]
    ziel = [(0, 0), (1280, 0), (1280, 720), (0, 720)]
    koeff = perspektive(quell, ziel)
    bildraum = aus_bild.transform((1280, 720), Image.PERSPECTIVE, koeff, Image.BILINEAR)
    legende(bildraum, zahlen)
    bildraum.save(os.path.join(aus, "kanten_ausschnitt_34_bildraum.png"))
    # Kanten ueber die L3-Aufnahme (Bildpunkte aus der Kamera-Probe, an der Oberkante der hoeheren Seite)
    kam = os.path.join(daten, "kamera_34_0.csv")
    if l3 and os.path.isfile(l3) and os.path.isfile(kam):
        foto = Image.open(l3).convert("RGB").resize((1280, 720))
        dd = ImageDraw.Draw(foto)
        with open(kam, encoding="utf-8") as f:
            for z in csv.DictReader(f):
                p = (float(z["x1"]), float(z["y1"]), float(z["x2"]), float(z["y2"]))
                dd.line(p, fill=GRUEN if z["begehbar"] == "1" else ROT, width=3)
        legende(foto, zahlen[:2])
        foto.save(os.path.join(aus, "kanten_auf_l3_34.png"))
    print("KANTENBILD OK", zahlen)


if __name__ == "__main__":
    main()
