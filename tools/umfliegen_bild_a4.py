"""A4 Schritt 5: Bild "gerade Linie gegen Umflugweg" auf der Satelliten-Karte, von oben.

Liest die Beispielwege aus der JSON-Datei, die scripts/tests/air_defense_massif_route_verifier.gd schreibt
(Umgebungsvariable SB_A4_5_DUMP=<Datei>), und zeichnet sie (Python Pillow):
  python -I tools/umfliegen_bild_a4.py <dump.json> <ausgabe.png>
Grau = Massive (Halde dunkel, Oberseite hell), rot gestrichelt = gerade Linie, gruen = Weg des Tieflugs,
weisse Punkte = Messpunkte (alle 4 Felder), gelb = Start, blau = Landezone.
"""
import json
import math
import sys

from PIL import Image, ImageDraw

SQRT3 = 1.7320508075688772
PANEL = 560
MARGIN_FIELDS = 14.0


def to_plane(q, r):
    return (q + 0.5 * r, 0.5 * SQRT3 * r)


def panel(example, cells, title):
    pts = [example["start"], example["lz"]] + example["waypoints"] + example["samples"]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, x1 = min(xs) - MARGIN_FIELDS, max(xs) + MARGIN_FIELDS
    y0, y1 = min(ys) - MARGIN_FIELDS, max(ys) + MARGIN_FIELDS
    size = max(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    scale = (PANEL - 30) / size

    def px(p):
        return ((p[0] - cx) * scale + PANEL / 2.0, (p[1] - cy) * scale + PANEL / 2.0 + 14)

    img = Image.new("RGB", (PANEL, PANEL + 14), (28, 32, 36))
    d = ImageDraw.Draw(img)
    half = max(scale * 0.55, 1.0)
    for q, r, massif, kind in cells:
        p = to_plane(q, r)
        if abs(p[0] - cx) > size / 2 + 2 or abs(p[1] - cy) > size / 2 + 2:
            continue
        x, y = px(p)
        colour = (84, 88, 94) if kind in (1, 2, 3, 4) else (150, 140, 120)
        if massif == example["massif"]:
            colour = (110, 100, 86) if kind in (1, 2, 3, 4) else (196, 176, 130)
        d.ellipse([x - half, y - half, x + half, y + half], fill=colour)
    # gerade Linie, gestrichelt
    a, b = px(example["start"]), px(example["lz"])
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    count = max(int(length // 10), 1)
    for i in range(count):
        if i % 2 == 0:
            t0, t1 = i / count, (i + 1) / count
            d.line([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0), (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], fill=(230, 80, 70), width=2)
    # Weg
    way = [px(p) for p in example["waypoints"]]
    d.line(way, fill=(90, 220, 120), width=3)
    for p in example["samples"]:
        x, y = px(p)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(245, 245, 245))
    x, y = px(example["start"])
    d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(250, 210, 60))
    x, y = px(example["lz"])
    d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(70, 150, 255))
    d.text((6, 2), title.replace("ü", "ue"), fill=(235, 235, 235))  # Standardschrift von Pillow kennt keine Umlaute
    return img


def main():
    data = json.load(open(sys.argv[1], encoding="utf-8"))
    cells = data["cells"]
    chosen = []
    for kind in ("umflogen", "umflogen", "umflogen", "lz_oben"):
        for example in data["examples"]:
            if example["kind"] == kind and example not in [c[0] for c in chosen]:
                chosen.append((example, kind))
                break
    panels = []
    for example, kind in chosen:
        if kind == "umflogen":
            title = "Massiv %d: gerade Linie (rot) gegen Weg (gruen), %s" % (example["massif"], example["label"])
        else:
            title = "LZ oben auf Massiv %d (Stufe %d): %s" % (example["massif"], example.get("level", 0), example["label"])
        panels.append(panel(example, cells, title))
    cols = 2
    rows = (len(panels) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * PANEL, rows * (PANEL + 14)), (18, 20, 22))
    for i, img in enumerate(panels):
        sheet.paste(img, ((i % cols) * PANEL, (i // cols) * (PANEL + 14)))
    sheet.save(sys.argv[2])
    print("geschrieben", sys.argv[2], sheet.size)


if __name__ == "__main__":
    main()
