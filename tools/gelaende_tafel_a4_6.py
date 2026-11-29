"""A4 Schritt 6: Tafeln "heute - neu - Zielbild" der Satelliten-Karte bei Zoom 34 und 120, mit A0-Zeile (bildvergleich.py).

Aufruf: python -I tools/gelaende_tafel_a4_6.py <Ordner mit z34_heute/z34_neu/z120_heute/z120_neu.png> <Zielbild.png> [--mitte34 x,y]
Zielbild-Ausschnitt: Zoom 120 = ganzes Bild, Zoom 34 = Ausschnitt 34/120 der Breite um --mitte34 (Pixel im Zielbild, Vorgabe die
Basis um das Landepad bei (990, 430)). Schreibt tafel_z34.png, tafel_z120.png und messwerte.txt in den Ordner.
"""
import importlib.util
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))


def _modul(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HIER, name + ".py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


T2 = _modul("gelaende_tafel")
A0 = _modul("bildvergleich")
ZELLE = (640, 360)
RAND = 6
KOPF = 58
FUSS = 130
SCHRIFT = ImageFont.load_default(size=20)
KLEIN = ImageFont.load_default(size=14)


def ziel_box(ziel, zoom, mitte):
    breite = ziel.width * zoom / 120.0
    hoehe = breite * 9.0 / 16.0
    if breite >= ziel.width:
        return (0, 0, ziel.width, ziel.height)
    cx = min(max(mitte[0], breite / 2), ziel.width - breite / 2)
    cy = min(max(mitte[1], hoehe / 2), ziel.height - hoehe / 2)
    return (int(cx - breite / 2), int(cy - hoehe / 2), int(cx + breite / 2), int(cy + hoehe / 2))


def umbruch(text, n):
    zeilen, rest = [], text
    while len(rest) > n:
        k = rest.rfind(" ", 0, n)
        k = k if k > 0 else n
        zeilen.append(rest[:k])
        rest = rest[k:].strip()
    zeilen.append(rest)
    return zeilen


def main():
    ordner = sys.argv[1]
    ziel = Image.open(sys.argv[2]).convert("RGB")
    mitte = (990, 430)
    if "--mitte34" in sys.argv:
        a = sys.argv[sys.argv.index("--mitte34") + 1].split(",")
        mitte = (float(a[0]), float(a[1]))
    messwerte = []
    for zoom, name in ((34, "z34"), (120, "z120")):
        box = ziel_box(ziel, float(zoom), mitte)
        ausschnitt = ziel.crop(box).resize(ZELLE, Image.LANCZOS)
        bilder = [("heute (main, Hexmodus)", os.path.join(ordner, "%s_heute.png" % name)),
                  ("neu (Landschaft an)", os.path.join(ordner, "%s_neu.png" % name))]
        breite = RAND + 3 * (ZELLE[0] + RAND)
        tafel = Image.new("RGB", (breite, KOPF + ZELLE[1] + RAND + FUSS), (24, 24, 24))
        d = ImageDraw.Draw(tafel)
        d.text((RAND, 8), "Satelliten-Karte, Zoom %d: heute - neu - Zielbild" % zoom, fill=(255, 255, 255), font=SCHRIFT)
        zellen = []
        for kopf, pfad in bilder:
            zellen.append(T2.lade(pfad, ZELLE))
        zellen.append(ausschnitt)
        for i, (kopf, z) in enumerate([(b[0], None) for b in bilder] + [("Zielbild", None)]):
            x = RAND + i * (ZELLE[0] + RAND)
            d.text((x + 4, KOPF - 20), kopf, fill=(255, 220, 160), font=KLEIN)
            tafel.paste(zellen[i], (x, KOPF))
        # A0 je Spielbild gegen den Zielbild-Ausschnitt
        y = KOPF + ZELLE[1] + RAND + 4
        for kopf, pfad in bilder:
            if not os.path.isfile(pfad):
                continue
            zeile = "A0 %s Zoom %d: %s" % (kopf.split(" (")[0], zoom, A0.zeile(pfad, ziel.crop(box)))
            messwerte.append(zeile)
            for t in umbruch(zeile, 215)[:3]:
                d.text((RAND, y), t, fill=(200, 200, 200), font=KLEIN)
                y += 16
        tafel.save(os.path.join(ordner, "tafel_%s.png" % name))
    with open(os.path.join(ordner, "messwerte.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(messwerte) + "\n")
    print("\n".join(messwerte))
    return 0


if __name__ == "__main__":
    sys.exit(main())
