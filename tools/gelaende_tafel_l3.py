"""Bildtafeln Paket L3: "heute - L2 - L3 - Zielbild" (Gebaeudestelle Zoom 9, Zoom 34, Zoom 5,5) und Nahbilder (heute - L3 - Variante).

Aufruf: python -I tools/gelaende_tafel_l3.py <l3-Ordner> <l2-Ordner> <Zielbild.png>
Erwartet im L3-Ordner die Aufnahmen von scripts/tests/gelaende_l3_capture_probe.gd mit den Marken "heute" (Schalter aus) und
"l3" (Landschaft an); im L2-Ordner die L2-Aufnahmen (heute / l2) fuer die Spalte L2. Das Zielbild wird wie in gelaende_tafel.py
nach Zoomverhaeltnis um die Bildmitte beziehungsweise (Gebaeude) um die projizierte Stelle ausgeschnitten.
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
        # Zeilenbeschriftung in zwei Zeilen
        teile = name.split("|")
        for ti, t in enumerate(teile):
            d.text((RAND, y + 4 + 18 * ti), t, fill=(255, 220, 160), font=KLEIN)
        for ci in range(len(spalten)):
            bild.paste(zellen[ri][ci], (150 + RAND + ci * (zelle[0] + RAND), y))
    return bild


def main():
    l3 = sys.argv[1]
    l2 = sys.argv[2]
    ziel = Image.open(sys.argv[3]).convert("RGB")
    log = os.path.join(l2, "log_l2.txt")
    mitten = {"satellite_5_5": (ziel.width / 2, ziel.height / 2), "satellite_34_0": (ziel.width / 2, ziel.height / 2),
              "gebaeude_9_0": T2.gebaeude_mitte(log, ziel)}
    shots = [("gebaeude_9_0", "Gebaeudestelle|Zoom 9", 9.0), ("satellite_34_0", "Zoom 34", 34.0), ("satellite_5_5", "Zoom 5,5", 5.5)]
    zeilen, zellen = [], []
    for datei, name, zoom in shots:
        zeilen.append(name)
        zellen.append([
            lade(os.path.join(l2, "%s_heute.png" % datei)),
            lade(os.path.join(l2, "%s_l2.png" % datei)),
            lade(os.path.join(l3, "%s_l3.png" % datei)),
            T2.ziel_ausschnitt(ziel, zoom, mitten[datei], ZELLE),
        ])
    spalten = ["heute", "L2", "L3", "Zielbild"]
    tafel(zeilen[:2], spalten, "Gelaende L3: heute - L2 - L3 - Zielbild (Gebaeudestelle Zoom 9, Zoom 34)", zellen[:2]).save(os.path.join(l3, "tafel_l3_gebaeude_34.png"))
    tafel(zeilen, spalten, "Gelaende L3: heute - L2 - L3 - Zielbild", zellen).save(os.path.join(l3, "tafel_l3_alle.png"))

    def zeile(name, heute, l3_bild, extra=None):
        z = [lade(os.path.join(l3, heute + "_heute.png")), lade(os.path.join(l3, l3_bild + "_l3.png"))]
        z.append(lade(os.path.join(l3, extra + "_l3.png")) if extra else Image.new("RGB", ZELLE, (24, 24, 24)))
        return name, z

    nah1 = [
        zeile("Einheit gewaehlt|Gitter, Zoom 6,5", "befehl_6_5", "befehl_6_5", "befehl_weit_20_0"),
        zeile("Ohne Auswahl, 12|(Mitte: unsichtbar,|rechts: Taste H)", "befehl_ohne_12_0", "befehl_ohne_12_0", "taste_12_0"),
    ]
    nah2 = [
        zeile("Requisiten auf Fels|Zoom 6", "requisite_6_0", "requisite_6_0"),
        zeile("Figuren auf Rampe|Zoom 6", "rampe_6_0", "rampe_6_0"),
        zeile("Wandfuss, Geroell|rechts: Taste H, Kanten", "wandfuss_5_5", "wandfuss_5_5", "wandfuss_kanten_5_5"),
    ]
    nah3 = [
        zeile("Nebel des Krieges|Zoom 12 / rechts 6", "nebel_12_0", "nebel_12_0", "nebel_6_0"),
        zeile("Landefeld, Zoom 7|rechts: Gebaeude, Zoom 9|(Staubrand)", "pad_7_0", "pad_7_0", "gebaeude_9_0"),
    ]
    for dateiname, titel, liste in [("tafel_l3_nah_gitter.png", "L3 Nahbilder: Gitter beim Befehlen", nah1),
                                    ("tafel_l3_nah_hoehen.png", "L3 Nahbilder: Requisiten, Rampe, Wandfuss", nah2),
                                    ("tafel_l3_nah_nebel_staub.png", "L3 Nahbilder: Nebel des Krieges, Staubrand", nah3)]:
        tafel([n for n, _ in liste], ["heute", "L3", "L3 Variante"], titel, [z for _, z in liste]).save(os.path.join(l3, dateiname))
    print("TAFELN OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
