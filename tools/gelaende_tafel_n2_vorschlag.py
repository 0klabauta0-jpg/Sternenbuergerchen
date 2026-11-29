"""Tafel "L3 - Vorschlag - Zielbild" (Paket N2.1), Zoom 34 und 120, gleiche Stelle wie L3.

Aufruf: python -I tools/gelaende_tafel_n2_vorschlag.py <ordner> <Zielbild.png> <ausgabe.png>
Erwartet im Ordner die Aufnahmen von scripts/tests/gelaende_l3_capture_probe.gd (Stelle "satellite", Zoom 34 und 120):
satellite_34_0_l3.png / satellite_120_0_l3.png (Repo-Karte) und satellite_34_0_vorschlag.png / satellite_120_0_vorschlag.png
(Kartenkopie mit dem Vorschlag, SB_N2_KARTE_DATEI). Zielbild-Ausschnitt nach Zoomverhaeltnis um die Bildmitte (wie L2/L3).
"""
import importlib.util
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("gelaende_tafel_l3", os.path.join(HIER, "gelaende_tafel_l3.py"))
T3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(T3)


def main():
    ordner, ziel_pfad, aus = sys.argv[1], sys.argv[2], sys.argv[3]
    ziel = Image.open(ziel_pfad).convert("RGB")
    mitte = (ziel.width / 2, ziel.height / 2)
    zeilen, zellen = [], []
    for zoom, name in ((34.0, "Zoom 34"), (120.0, "Zoom 120|(Uebersicht)")):
        datei = "satellite_%s" % str(zoom).replace(".", "_")
        zeilen.append(name)
        zellen.append([
            T3.lade(os.path.join(ordner, datei + "_l3.png")),
            T3.lade(os.path.join(ordner, datei + "_vorschlag.png")),
            T3.T2.ziel_ausschnitt(ziel, zoom, mitte, T3.ZELLE),
        ])
    T3.tafel(zeilen, ["L3 (Repo-Karte)", "Vorschlag (Kopie)", "Zielbild"], "L3 - Vorschlag (entstuft) - Zielbild", zellen).save(aus)
    print("TAFEL OK", aus)


if __name__ == "__main__":
    main()
