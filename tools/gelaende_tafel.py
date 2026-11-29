"""Bildtafeln fuer die Gelaende-Pakete (L2): vier Spalten "heute - L1 - L2 - Zielbild" und die Tafel "L2 einzeln".

Aufruf: python -I tools/gelaende_tafel.py <l2-Ordner> <l1-Ordner> <Zielbild.png>
Erwartet im L2-Ordner die Aufnahmen der Messprobe (gelaende_l1_capture_probe.gd) mit den Marken
heute (Schalter aus), l1neu (Landschaft, alle L2-Punkte aus), l2 (alles an), n<k> / o<k> (nur Punkt k / alles ausser k)
und die Log-Datei log_l2.txt (Zeile "PROJECT gebaeude_in_uebersicht x= y= viewport=" fuer den Zielbild-Ausschnitt der
Gebaeudestelle). Zielbild-Ausschnitte: nach Zoomverhaeltnis (Zoom 120 = ganzes Bild) um die Bildmitte; Gebaeude um die
projizierte Stelle. Bei 5,5 und 9 ist der Ausschnitt nur 80 bis 130 Pixel breit und deshalb unscharf.
"""
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFont

ZELLE = (480, 270)
RAND = 6
KOPF = 34
SCHRIFT = ImageFont.load_default(size=20)
KLEIN = ImageFont.load_default(size=15)

SHOTS = [
    ("satellite_5_5", "Zoom 5,5", 5.5),
    ("satellite_34_0", "Zoom 34", 34.0),
    ("satellite_120_0", "Zoom 120 (Uebersicht)", 120.0),
    ("gebaeude_9_0", "Gebaeude, Zoom 9", 9.0),
]
PUNKTE = [
    (1, "1 Tiefenbilder"),
    (2, "2 Sonne 38 Grad"),
    (3, "3 Hoehe in der Farbe"),
    (4, "4 Saum + Farbbaender"),
    (5, "5 Wolkenschatten"),
    (6, "6 Uebersicht ruhig (Zoom 120)"),
    (7, "7 Wege als Erdspuren"),
]


def lade(pfad: str, groesse=ZELLE) -> Image.Image:
    if not os.path.isfile(pfad):
        bild = Image.new("RGB", groesse, (60, 60, 60))
        ImageDraw.Draw(bild).text((10, 10), "fehlt: " + os.path.basename(pfad), fill=(255, 255, 255), font=KLEIN)
        return bild
    return Image.open(pfad).convert("RGB").resize(groesse, Image.LANCZOS)


def ziel_ausschnitt(ziel: Image.Image, zoom: float, mitte, groesse=ZELLE) -> Image.Image:
    breite = ziel.width * zoom / 120.0
    hoehe = breite * 9.0 / 16.0
    if breite >= ziel.width:
        return ziel.resize(groesse, Image.LANCZOS)
    cx = min(max(mitte[0], breite / 2), ziel.width - breite / 2)
    cy = min(max(mitte[1], hoehe / 2), ziel.height - hoehe / 2)
    box = (int(cx - breite / 2), int(cy - hoehe / 2), int(cx + breite / 2), int(cy + hoehe / 2))
    return ziel.crop(box).resize(groesse, Image.LANCZOS)


def gebaeude_mitte(log: str, ziel: Image.Image):
    if os.path.isfile(log):
        with open(log, encoding="utf-8", errors="replace") as f:
            m = re.search(r"PROJECT gebaeude_in_uebersicht x=([\d.\-]+) y=([\d.\-]+) viewport=\((\d+), (\d+)\)", f.read())
        if m:
            x, y, w, h = float(m.group(1)), float(m.group(2)), float(m.group(3)), float(m.group(4))
            return (x / w * ziel.width, y / h * ziel.height)
    return (ziel.width / 2, ziel.height / 2)


def tafel(zeilen, spalten, titel, zellen) -> Image.Image:
    """zellen[zeile][spalte] = Bild; zeilen/spalten = Beschriftungen."""
    breite = RAND + len(spalten) * (ZELLE[0] + RAND) + 150
    hoehe = KOPF + RAND + len(zeilen) * (ZELLE[1] + RAND) + 10
    bild = Image.new("RGB", (breite, hoehe), (24, 24, 24))
    d = ImageDraw.Draw(bild)
    d.text((RAND, 6), titel, fill=(255, 255, 255), font=SCHRIFT)
    for ci, name in enumerate(spalten):
        x = 150 + RAND + ci * (ZELLE[0] + RAND)
        d.text((x + 4, KOPF - 8), name, fill=(255, 220, 160), font=SCHRIFT)
    for ri, name in enumerate(zeilen):
        y = KOPF + RAND + ri * (ZELLE[1] + RAND)
        d.text((RAND, y + 4), name, fill=(255, 220, 160), font=KLEIN)
        for ci in range(len(spalten)):
            bild.paste(zellen[ri][ci], (150 + RAND + ci * (ZELLE[0] + RAND), y))
    return bild


def main() -> int:
    l2 = sys.argv[1]
    l1 = sys.argv[2]
    ziel = Image.open(sys.argv[3]).convert("RGB")
    log = os.path.join(l2, "log_l2.txt")
    mitten = {"satellite_5_5": (ziel.width / 2, ziel.height / 2), "satellite_34_0": (ziel.width / 2, ziel.height / 2),
              "satellite_120_0": (ziel.width / 2, ziel.height / 2), "gebaeude_9_0": gebaeude_mitte(log, ziel)}
    zeilen, zellen = [], []
    for datei, name, zoom in SHOTS:
        zeilen.append(name)
        zellen.append([
            lade(os.path.join(l2, "%s_heute.png" % datei)),
            lade(os.path.join(l1, "%s_landschaft.png" % datei)),
            lade(os.path.join(l2, "%s_l2.png" % datei)),
            ziel_ausschnitt(ziel, zoom, mitten[datei]),
        ])
    spalten = ["heute", "L1", "L2", "Zielbild"]
    tafel(zeilen, spalten, "Gelaende L2: heute - L1 - L2 - Zielbild", zellen).save(os.path.join(l2, "tafel_l2_alle.png"))
    tafel(zeilen[:2], spalten, "L2 nah und Standard (Zoom 5,5 und 34)", zellen[:2]).save(os.path.join(l2, "tafel_l2_nah_standard.png"))
    tafel(zeilen[2:], spalten, "L2 Uebersicht und Gebaeudestelle", zellen[2:]).save(os.path.join(l2, "tafel_l2_uebersicht_gebaeude.png"))
    # L2 einzeln: L1 (alle L2-Punkte aus) - nur dieser Punkt an - alles ausser diesem - L2 komplett
    zeilen2, zellen2 = [], []
    for k, name in PUNKTE:
        zoom = "120_0" if k == 6 else "34_0"
        zeilen2.append(name)
        zellen2.append([
            lade(os.path.join(l2, "satellite_%s_l1neu.png" % zoom)),
            lade(os.path.join(l2, "satellite_%s_n%d.png" % (zoom, k))),
            lade(os.path.join(l2, "satellite_%s_o%d.png" % (zoom, k))),
            lade(os.path.join(l2, "satellite_%s_l2.png" % zoom)),
        ])
    tafel(zeilen2, ["L1 (alle L2 aus)", "nur dieser Punkt", "L2 ohne diesen Punkt", "L2 komplett"],
          "L2 einzeln (Zoom 34, Punkt 6 bei Zoom 120)", zellen2).save(os.path.join(l2, "tafel_l2_einzeln.png"))
    print("TAFELN OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
