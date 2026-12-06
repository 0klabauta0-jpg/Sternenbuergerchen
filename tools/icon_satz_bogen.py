# Icon-Satz Teil 3 (06.12.2026): setzt um gerenderte Icons eine gleich breite Petrol-Kontur aus der Alpha-Maske
# und legt einen Vergleichsbogen an (256 px, Kachel 64 mit Icon 40, Kachel 32 mit Icon 20, Reihe 28 mit Icon 12).
# Aufruf: python tools/icon_satz_bogen.py <ordner> <name> [<name> ...]   (liest <name>_256.png, schreibt <name>_icon.png)
import sys
from PIL import Image, ImageDraw, ImageFilter

PETROL = (24, 46, 50, 255)
TILE = (24, 38, 42, 255)
BACK = (13, 20, 22, 255)


def with_outline(image, width=6):
    # Duenne Petrol-Kontur ohne Halo (UI-Baukasten): bei 256 px etwa 6 px, in der Kachel (40 px) rund 1 px.
    alpha = image.getchannel("A").point(lambda v: 255 if v > 24 else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(width * 2 + 1))
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ring = Image.new("RGBA", image.size, PETROL)
    ring.putalpha(grown)
    out.alpha_composite(ring)
    out.alpha_composite(image)
    return out


def main(folder, names):
    size, pad = 256, 16
    sheet = Image.new("RGBA", (pad + len(names) * (size + pad), pad + size + pad + 64 + pad), BACK)
    draw = ImageDraw.Draw(sheet)
    for i, name in enumerate(names):
        icon = with_outline(Image.open(f"{folder}/{name}_256.png").convert("RGBA"))
        icon.save(f"{folder}/{name}_icon.png")
        x = pad + i * (size + pad)
        draw.rectangle([x, pad, x + size - 1, pad + size - 1], fill=TILE)
        sheet.alpha_composite(icon, (x, pad))
        for tile, inner, dx in ((64, 40, 0), (32, 20, 80), (28, 12, 128)):
            y = pad + size + pad
            draw.rectangle([x + dx, y, x + dx + tile - 1, y + tile - 1], fill=TILE)
            small = icon.resize((inner, inner), Image.LANCZOS)
            sheet.alpha_composite(small, (x + dx + (tile - inner) // 2, y + (tile - inner) // 2))
    sheet.save(f"{folder}/bogen.png")
    print("BOGEN", f"{folder}/bogen.png")


def export(folder, target, names):
    # Spielfassung: 128 px mit Kontur (bei 36 px Anzeige rund 1 px), Name ohne Endung, z. B. bewegen.png.
    for name in names:
        icon = with_outline(Image.open(f"{folder}/{name}_256.png").convert("RGBA"))
        icon.resize((128, 128), Image.LANCZOS).save(f"{target}/{name.split('=')[0]}.png")
        print("EXPORT", name)


if __name__ == "__main__":
    # Bogen:  python -I tools/icon_satz_bogen.py <ordner> <namen...>
    # Export: python -I tools/icon_satz_bogen.py --export <ordner> <zielordner> <namen...>
    if sys.argv[1] == "--export":
        export(sys.argv[2], sys.argv[3], sys.argv[4:])
    else:
        main(sys.argv[1], sys.argv[2:])
