"""Bildtafeln Paket L4: "heute - L3 - L4 - Zielbild" (Zoom 5,5 / 34 / 120 und Gebaeudestelle Zoom 9) sowie Landmarken und Kartenrand.

Aufruf: python -I tools/gelaende_tafel_l4.py <l4-Ordner> <Zielbild.png> [<Ordner mit log_l2.txt fuer die Gebaeudemitte im Zielbild>]
Erwartet im l4-Ordner die Aufnahmen von scripts/tests/gelaende_l4_capture_probe.gd mit den Marken
"heute" (Schalter Landschaft aus), "l3" (Landschaft an, SB_L4_KULISSE=0) und "l4" (alles an), Dateiname <stelle>_<zoom>_<marke>.png.
"""
import importlib.util
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("gelaende_tafel", os.path.join(HIER, "gelaende_tafel.py"))
T2 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(T2)

ZELLE = (640, 360)
RAND = 6
KOPF = 62
SCHRIFT = ImageFont.load_default(size=20)
KLEIN = ImageFont.load_default(size=15)


def lade(pfad, groesse=ZELLE):
    if not os.path.isfile(pfad):
        bild = Image.new("RGB", groesse, (60, 60, 60))
        ImageDraw.Draw(bild).text((10, 10), "fehlt: " + os.path.basename(pfad), fill=(255, 255, 255), font=KLEIN)
        return bild
    return Image.open(pfad).convert("RGB").resize(groesse, Image.LANCZOS)


def tafel(zeilen, spalten, titel, zellen, zelle=ZELLE):
    breite = RAND + len(spalten) * (zelle[0] + RAND) + 150
    hoehe = KOPF + RAND + len(zeilen) * (zelle[1] + RAND) + 10
    bild = Image.new("RGB", (breite, hoehe), (24, 24, 24))
    d = ImageDraw.Draw(bild)
    d.text((RAND, 6), titel, fill=(255, 255, 255), font=SCHRIFT)
    for ci, name in enumerate(spalten):
        x = 150 + RAND + ci * (zelle[0] + RAND)
        d.text((x + 4, KOPF - 30), name, fill=(255, 220, 160), font=SCHRIFT)
    for ri, name in enumerate(zeilen):
        y = KOPF + RAND + ri * (zelle[1] + RAND)
        for ti, t in enumerate(name.split("|")):
            d.text((RAND, y + 4 + 18 * ti), t, fill=(255, 220, 160), font=KLEIN)
        for ci in range(len(spalten)):
            bild.paste(zellen[ri][ci], (150 + RAND + ci * (zelle[0] + RAND), y))
    return bild


def main():
    ordner = sys.argv[1]
    ziel = Image.open(sys.argv[2]).convert("RGB")
    log_ordner = sys.argv[3] if len(sys.argv) > 3 else ordner
    log = os.path.join(log_ordner, "log_l2.txt")
    mitten = {"gebaeude_9_0": T2.gebaeude_mitte(log, ziel)}
    mitte = (ziel.width / 2, ziel.height / 2)
    shots = [("satellite_5_5", "Zoom 5,5", 5.5), ("satellite_34_0", "Zoom 34", 34.0), ("satellite_120_0", "Zoom 120|(Uebersicht)", 120.0),
             ("gebaeude_9_0", "Gebaeudestelle|Zoom 9", 9.0)]
    zeilen, zellen = [], []
    for datei, name, zoom in shots:
        zeilen.append(name)
        zellen.append([
            lade(os.path.join(ordner, "%s_heute.png" % datei)),
            lade(os.path.join(ordner, "%s_l3.png" % datei)),
            lade(os.path.join(ordner, "%s_l4.png" % datei)),
            T2.ziel_ausschnitt(ziel, zoom, mitten.get(datei, mitte), ZELLE),
        ])
    spalten = ["heute", "L3", "L4", "Zielbild"]
    tafel(zeilen, spalten, "Gelaende L4: heute - L3 - L4 - Zielbild", zellen).save(os.path.join(ordner, "tafel_l4_alle.png"))
    tafel(zeilen[:3], spalten, "Gelaende L4: Zoom 5,5 / 34 / 120", zellen[:3]).save(os.path.join(ordner, "tafel_l4_zoom.png"))
    # Landmarken und Kartenrand (ohne Zielbild-Spalte)
    extra = [("landmarken_34_0", "Landmarken|Zoom 34"), ("landmarken_120_0", "Landmarken|Zoom 120"), ("rand_34_0", "Kartenrand|Zoom 34"),
             ("rand_120_0", "Kartenrand|Zoom 120"), ("ecke_120_0", "Ecke|Zoom 120")]
    zeilen2, zellen2 = [], []
    for datei, name in extra:
        zeilen2.append(name)
        zellen2.append([lade(os.path.join(ordner, "%s_%s.png" % (datei, marke))) for marke in ("heute", "l3", "l4")])
    tafel(zeilen2, ["heute", "L3", "L4"], "Gelaende L4: Landmarken und Kartenrand", zellen2).save(os.path.join(ordner, "tafel_l4_landmarken_rand.png"))
    print("TAFELN OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
