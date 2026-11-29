"""Baut die Uebersichtstafel der UI-Runde 0 und die 2x-Fassung der Icon-Tafel.
Aufruf: python -I tools/ui_runde0_tafel.py [Ordner]
Vorgabe-Ordner: C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0
Liest <nr>_<name>_<1920|1280>.png, schreibt runde_0_tafel.png (1920er Bilder, verkleinert, mit Beschriftung)
und icons_20px_x2.png (icons_20px.png, Pixel verdoppelt, ohne Glaettung)."""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

folder = sys.argv[1] if len(sys.argv) > 1 else "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0"
THUMB = (480, 270)
COLUMNS = 4
GAP = 12
LABEL_H = 34
BACK = (12, 38, 48)

def font(size):
    for name in ("C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/arial.ttf"):
        if os.path.exists(name):
            return ImageFont.truetype(name, size)
    return ImageFont.load_default()

files = sorted(f for f in os.listdir(folder) if f.endswith("_1920.png"))
cells = []
for name in files:
    small = name.replace("_1920.png", "")
    other = os.path.join(folder, name.replace("_1920", "_1280"))
    cells.append((small, os.path.join(folder, name), os.path.exists(other)))

rows = (len(cells) + COLUMNS - 1) // COLUMNS
width = COLUMNS * THUMB[0] + (COLUMNS + 1) * GAP
height = rows * (THUMB[1] + LABEL_H) + (rows + 1) * GAP + 40
sheet = Image.new("RGB", (width, height), BACK)
draw = ImageDraw.Draw(sheet)
draw.text((GAP, 10), "Runde 0 - heutige Oberflaeche (1920x1080, verkleinert; zu jedem Bild gibt es auch eine 1280x720-Fassung)", font=font(18), fill=(237, 187, 108))
for index, (label, path, has_small) in enumerate(cells):
    col, row = index % COLUMNS, index // COLUMNS
    x = GAP + col * (THUMB[0] + GAP)
    y = 40 + GAP + row * (THUMB[1] + LABEL_H + GAP)
    image = Image.open(path).convert("RGB").resize(THUMB, Image.LANCZOS)
    sheet.paste(image, (x, y + LABEL_H))
    draw.text((x, y + 6), label + ("" if has_small else "  (nur 1920)"), font=font(16), fill=(244, 242, 233))
sheet.save(os.path.join(folder, "runde_0_tafel.png"))
print("Tafel:", len(cells), "Bilder,", sheet.size)

icons = os.path.join(folder, "icons_20px.png")
if os.path.exists(icons):
    base = Image.open(icons)
    base.resize((base.width * 2, base.height * 2), Image.NEAREST).save(os.path.join(folder, "icons_20px_x2.png"))
    print("icons_20px_x2.png", base.width * 2, base.height * 2)
