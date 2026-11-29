"""Paket A1 (Schaukasten): Bildtafeln "Runde davor - diese Runde - Zielbild-Ausschnitt" mit der A0-Zeile darunter.

Aufruf (Python mit Pillow und NumPy):
    python -I tools/schaukasten_tafel.py <runde_ordner> [<runde_davor_ordner>] [--ziel <gelaende_stufe4_ziel.png>]
Erwartet im Rundenordner die Aufnahmen der Probe scripts/tests/schaukasten_capture_probe.gd: z9.png, z34.png, z120.png.
Schreibt tafel_z9.png, tafel_z34.png, tafel_z120.png und a0_zeilen.txt (je Zoom eine Zeile, wird bei jedem Lauf neu geschrieben)
in den Rundenordner. Ohne Ordner "Runde davor" (Runde 0) bleibt die linke Spalte leer.

Zielbild-Ausschnitte (EINMAL festgelegt, Pixelrechtecke x0,y0,x1,y1 im Zielbild 1672 x 941, 16 zu 9):
    Z9   Massiv   freistehender Tafelberg unten links
    Z34  Mitte    Landefeld, Gebaeude und Satellit in der Bildmitte (474 x 267 = Zielbild bei Zoom 34, nach Zoomverhaeltnis)
    Z120 Uebersicht  das ganze Bild
Diese Konstanten nicht pro Runde aendern, sonst sind die Messwerte der Runden nicht vergleichbar.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bildvergleich  # noqa: E402

ZIEL_STANDARD = r"C:\dev\SternenBuergerchen\Referenzbilder_Bestaetigt\gelaende_stufe4_ziel.png"
ZIEL_AUSSCHNITTE = {
    "z9": (0, 425, 560, 740),
    "z34": (773, 267, 1247, 534),
    "z120": None,  # ganzes Bild
}
TITEL = {
    "z9": "Massiv, Kameragroesse 14 (bis Runde 3: Zoom 9, Ausschnitt) (Zielbild: freistehender Tafelberg unten links)",
    "z34": "Zoom 34 - Mitte mit Landefeld und Gebaeude (Zielbild: Mitte mit Pad und Satellit)",
    "z120": "Zoom 120 - Uebersicht (Zielbild: ganzes Bild)",
}
NAMEN = ["Runde davor", "diese Runde"]   # Spaltenkoepfe; Aufruf-Option --namen "A2 Runde 8,A4-1" (A4 Schritt 1)
ZELLE = (640, 360)
RAND = 8
KOPF = 66
SCHRIFT = ImageFont.load_default(size=20)
KLEIN = ImageFont.load_default(size=15)


def zelle(pfad, text_fehlt):
    if pfad is not None and os.path.isfile(pfad):
        return Image.open(pfad).convert("RGB").resize(ZELLE, Image.LANCZOS)
    bild = Image.new("RGB", ZELLE, (58, 58, 58))
    ImageDraw.Draw(bild).text((14, 14), text_fehlt, fill=(230, 230, 230), font=KLEIN)
    return bild


def ziel_zelle(ziel, box):
    return (ziel if box is None else ziel.crop(box)).convert("RGB").resize(ZELLE, Image.LANCZOS)


def umbrechen(text, breite_zeichen=150):
    zeilen = []
    for stueck in text.split(" | "):
        if zeilen and len(zeilen[-1]) + len(stueck) + 3 <= breite_zeichen:
            zeilen[-1] += " | " + stueck
        else:
            zeilen.append(stueck)
    return zeilen


def baue_tafel(name, runde_ordner, davor_ordner, ziel):
    box = ZIEL_AUSSCHNITTE[name]
    diese = os.path.join(runde_ordner, name + ".png")
    davor = os.path.join(davor_ordner, name + ".png") if davor_ordner else None
    ziel_crop = ziel if box is None else ziel.crop(box)
    z_diese = bildvergleich.zeile(diese, ziel_crop) if os.path.isfile(diese) else "(Aufnahme fehlt)"
    z_davor = bildvergleich.zeile(davor, ziel_crop) if davor and os.path.isfile(davor) else None
    zeilen = ["diese Runde (Spiel/Ziel): " + z_diese]
    if z_davor:
        zeilen.append("Runde davor (Spiel/Ziel): " + z_davor)
    text = []
    for z in zeilen:
        text += umbrechen(z)
    breite = RAND + 3 * (ZELLE[0] + RAND)
    hoehe = KOPF + RAND + ZELLE[1] + RAND + 22 * len(text) + 14
    bild = Image.new("RGB", (breite, hoehe), (24, 24, 24))
    d = ImageDraw.Draw(bild)
    d.text((RAND, 6), TITEL[name], fill=(255, 255, 255), font=SCHRIFT)
    spalten = [(NAMEN[0], zelle(davor, "keine Runde davor (Runde 0)")),
               (NAMEN[1], zelle(diese, "Aufnahme fehlt: " + name + ".png")),
               ("Zielbild-Ausschnitt", ziel_zelle(ziel, box))]
    for i, (kopf, img) in enumerate(spalten):
        x = RAND + i * (ZELLE[0] + RAND)
        d.text((x + 4, KOPF - 22), kopf, fill=(255, 220, 160), font=KLEIN)
        bild.paste(img, (x, KOPF))
    y = KOPF + ZELLE[1] + RAND + 4
    for z in text:
        d.text((RAND, y), z, fill=(220, 220, 220), font=KLEIN)
        y += 22
    return bild, z_diese


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    if "--namen" in argv:
        wert = argv[argv.index("--namen") + 1]
        NAMEN[:] = wert.split(",")[:2]
        args = [a for a in args if a != wert]
    ziel_pfad = ZIEL_STANDARD
    if "--ziel" in argv:
        ziel_pfad = argv[argv.index("--ziel") + 1]
        args = [a for a in args if a != ziel_pfad]
    if not args:
        print(__doc__)
        return 2
    runde = args[0]
    davor = args[1] if len(args) > 1 else None
    ziel = Image.open(ziel_pfad).convert("RGB")
    zeilen = []
    for name in ("z9", "z34", "z120"):
        bild, a0 = baue_tafel(name, runde, davor, ziel)
        bild.save(os.path.join(runde, "tafel_%s.png" % name))
        zeilen.append("%s | %s" % (name, a0))
        print("tafel_%s.png" % name, "|", a0)
    with open(os.path.join(runde, "a0_zeilen.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(zeilen) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
