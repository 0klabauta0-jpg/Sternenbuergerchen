"""Spurbild zum Laufweg-Prüfer (laufweg_glatt_verifier.gd, --spur=<datei>): Draufsicht je Weg.

Grau: Regelweg (Hexzellen der Simulation), farbig: gezeichnete Figur, Pfeile: Blickrichtung alle 0,25 s.
Darunter der Gierwinkel über die Zeit. Aufruf:
    python tools/laufweg_spur_bild.py <spur_vorher.txt> <spur_nachher.txt> <ausgabe.png>
"""
import math
import sys

from PIL import Image, ImageDraw, ImageFont


def read(path):
    routes = {}
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            parts = line.split()
            if len(parts) != 9 or parts[0] != "SPUR":
                continue
            name = parts[1]
            frame = int(parts[2])
            lx, lz, px, pz, yaw = map(float, parts[3:8])
            routes.setdefault(name, []).append((frame, lx, lz, px, pz, yaw, parts[8] == "1"))
    return routes


def main():
    before, after, out = read(sys.argv[1]), read(sys.argv[2]), sys.argv[3]
    names = [n for n in before if n in after]
    panel_w, map_h, chart_h = 620, 520, 200
    image = Image.new("RGB", (panel_w * 2, (map_h + chart_h + 40) * len(names) + 20), (24, 26, 30))
    draw = ImageDraw.Draw(image)
    try:
        font = ImageFont.truetype("arial.ttf", 16)
    except OSError:
        font = ImageFont.load_default()
    for row, name in enumerate(names):
        y0 = 20 + row * (map_h + chart_h + 40)
        rows_all = before[name] + after[name]
        xs = [r[1] for r in rows_all] + [r[3] for r in rows_all]
        zs = [r[2] for r in rows_all] + [r[4] for r in rows_all]
        minx, maxx, minz, maxz = min(xs) - 0.6, max(xs) + 0.6, min(zs) - 0.6, max(zs) + 0.6
        scale = min((panel_w - 40) / (maxx - minx), (map_h - 40) / (maxz - minz))

        for col, (label, data, color) in enumerate((("vorher", before[name], (235, 90, 80)), ("nachher", after[name], (90, 210, 120)))):
            x0 = col * panel_w

            def to_px(x, z):
                return (x0 + 20 + (x - minx) * scale, y0 + 30 + (z - minz) * scale)

            turn = sum(abs((b[5] - a[5] + 180) % 360 - 180) for a, b in zip(data, data[1:]) if b[6])
            draw.text((x0 + 20, y0 + 4), f"{name} {label}: Drehung unterwegs {turn:.0f} Grad", fill=(230, 230, 230), font=font)
            draw.line([to_px(r[1], r[2]) for r in data], fill=(130, 130, 140), width=3)
            for frame, lx, lz, px, pz, yaw, moving in data[::15]:
                cx, cy = to_px(lx, lz)
                draw.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(150, 150, 160))
            draw.line([to_px(r[3], r[4]) for r in data], fill=color, width=3)
            for frame, lx, lz, px, pz, yaw, moving in data[::15]:
                if not moving:
                    continue
                # Vertrag der Einsatzkarte: Drehung 0 blickt nach -X; Gierwinkel um +Y (x, z) -> (-cos, sin).
                fx, fz = -math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
                sx, sy = to_px(px, pz)
                ex, ey = sx + fx * 22, sy + fz * 22
                draw.line([(sx, sy), (ex, ey)], fill=(250, 220, 90), width=2)
                draw.ellipse([ex - 2, ey - 2, ex + 2, ey + 2], fill=(250, 220, 90))
            # Gierwinkel über die Zeit
            cy0 = y0 + map_h + 10
            draw.rectangle([x0 + 20, cy0, x0 + panel_w - 20, cy0 + chart_h], outline=(80, 80, 90))
            frames = [r[0] for r in data]
            yaws = [r[5] for r in data]
            fmax = max(frames)
            lo, hi = min(yaws) - 10, max(yaws) + 10
            pts = [(x0 + 20 + (f / fmax) * (panel_w - 40), cy0 + chart_h - (yv - lo) / (hi - lo) * chart_h) for f, yv in zip(frames, yaws)]
            draw.line(pts, fill=color, width=2)
            draw.text((x0 + 24, cy0 + 4), f"Gierwinkel {lo:.0f}..{hi:.0f} Grad ueber {fmax / 60:.1f} s", fill=(200, 200, 200), font=font)
    image.save(out)
    print("geschrieben", out)


if __name__ == "__main__":
    main()
