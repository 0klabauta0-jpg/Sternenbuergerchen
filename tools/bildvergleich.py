"""Paket A0 (Schaukasten, 29.11.2026): Messskript Spielbild gegen Zielbild-Ausschnitt.

Hilfslinie, KEIN Abnahmekriterium: ein Bild kann die Zahlen treffen und trotzdem falsch aussehen.

Aufruf (Python mit Pillow und NumPy, am besten mit -I):
    python -I tools/bildvergleich.py <spielbild.png> <zielbild-ausschnitt.png> [--groesse 480x270]
    python -I tools/bildvergleich.py <spielbild.png> <ziel.png> --box x0,y0,x1,y1   (Ausschnitt aus einem groesseren Zielbild)
Beide Bilder werden vor dem Messen auf dieselbe Messgroesse gebracht (Vorgabe 480x270 wie die Zellen der Bildtafeln),
damit die Zahlen zwischen Laeufen vergleichbar bleiben (Kantenschaerfe haengt sonst an der Aufloesung).

Werte (Definition laut Auftrag):
  Saettigung   Mittel von (max - min) / max der Farbkanaele                       in %
  Helligkeit   Mittel von 0,2126 R + 0,7152 G + 0,0722 B                           in %
  Dunkel/Hell  Anteil der Bildpunkte mit Helligkeit < 25 % / > 65 %                in %
  Kante        mittlerer Betrag des Helligkeitsunterschieds waagerecht benachbarter Punkte, mal 100
  Grob/Fein    Streuung der Helligkeit nach Weichzeichnen mit Radius 12 / Streuung des Rests, je mal 100
  Farben       fuenf Hauptfarben als Hex (Median-Cut-Quantisierung, nach Anteil sortiert)
"""
import argparse
import sys

import numpy as np
from PIL import Image, ImageFilter

MESSGROESSE = (480, 270)
WEICH_RADIUS = 12


def lade(bild, groesse=MESSGROESSE, box=None) -> Image.Image:
    """Pfad oder Image -> RGB in Messgroesse. box = (x0, y0, x1, y1) schneidet zuerst aus."""
    if not isinstance(bild, Image.Image):
        bild = Image.open(bild)
    bild = bild.convert("RGB")
    if box is not None:
        bild = bild.crop(tuple(int(v) for v in box))
    if groesse is not None and bild.size != tuple(groesse):
        bild = bild.resize(tuple(groesse), Image.LANCZOS)
    return bild


def hauptfarben(bild: Image.Image, anzahl: int = 5):
    """Fuenf Hauptfarben als Hex, haeufigste zuerst."""
    klein = bild.resize((160, 90), Image.LANCZOS)
    pal = klein.quantize(colors=anzahl, method=Image.Quantize.MEDIANCUT)
    farben = pal.getpalette()[: 3 * anzahl]
    zaehler = sorted(pal.getcolors(), reverse=True)
    ergebnis = []
    for _n, index in zaehler:
        r, g, b = farben[3 * index: 3 * index + 3]
        ergebnis.append("#%02x%02x%02x" % (r, g, b))
    return ergebnis[:anzahl]


def messen(bild, groesse=MESSGROESSE, box=None) -> dict:
    img = lade(bild, groesse, box)
    rgb = np.asarray(img, dtype=np.float64) / 255.0
    hoch = rgb.max(axis=2)
    tief = rgb.min(axis=2)
    saett = np.where(hoch > 0.0, (hoch - tief) / np.maximum(hoch, 1e-9), 0.0)
    hell = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    kante = np.abs(np.diff(hell, axis=1)).mean() * 100.0
    # Weichzeichnen auf der Helligkeit (PIL: Radius = Sigma), 8 Bit reichen fuer die Streuung
    grau = Image.fromarray(np.uint8(np.clip(hell * 255.0 + 0.5, 0, 255)), "L")
    weich = np.asarray(grau.filter(ImageFilter.GaussianBlur(WEICH_RADIUS)), dtype=np.float64) / 255.0
    grob = weich.std() * 100.0
    fein = (hell - weich).std() * 100.0
    return {
        "saettigung": float(saett.mean() * 100.0),
        "helligkeit": float(hell.mean() * 100.0),
        "dunkel": float((hell < 0.25).mean() * 100.0),
        "hell": float((hell > 0.65).mean() * 100.0),
        "kante": float(kante),
        "grob": float(grob),
        "fein": float(fein),
        "farben": hauptfarben(img),
    }


def zeile_einzeln(werte: dict) -> str:
    return "Saett %.0f%% Hell %.0f%% Dunkel %.1f%% Hellanteil %.1f%% Kante %.1f Grob %.1f Fein %.1f Farben %s" % (
        werte["saettigung"], werte["helligkeit"], werte["dunkel"], werte["hell"], werte["kante"], werte["grob"],
        werte["fein"], " ".join(werte["farben"]))


def zeile(spiel, ziel, groesse=MESSGROESSE, ziel_box=None) -> str:
    """Eine Zeile: Spielbild gegen Zielbild-Ausschnitt (Spiel / Ziel je Wert)."""
    s = messen(spiel, groesse)
    z = messen(ziel, groesse, ziel_box)
    return ("Saett %.0f/%.0f%% | Hell %.0f/%.0f%% | Dunkel %.1f/%.1f%% | Hellanteil %.1f/%.1f%% | Kante %.1f/%.1f | "
            "Grob %.1f/%.1f | Fein %.1f/%.1f | Farben Spiel %s | Ziel %s") % (
        s["saettigung"], z["saettigung"], s["helligkeit"], z["helligkeit"], s["dunkel"], z["dunkel"], s["hell"], z["hell"],
        s["kante"], z["kante"], s["grob"], z["grob"], s["fein"], z["fein"], " ".join(s["farben"]), " ".join(z["farben"]))


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Spielbild gegen Zielbild-Ausschnitt messen (Hilfslinie, kein Abnahmekriterium)")
    ap.add_argument("spiel")
    ap.add_argument("ziel")
    ap.add_argument("--groesse", default="%dx%d" % MESSGROESSE, help="Messgroesse, Vorgabe 480x270")
    ap.add_argument("--box", default="", help="Ausschnitt x0,y0,x1,y1 aus dem Zielbild (Pixel)")
    args = ap.parse_args(argv)
    breite, hoehe = (int(v) for v in args.groesse.lower().split("x"))
    box = tuple(int(v) for v in args.box.split(",")) if args.box else None
    print(zeile(args.spiel, args.ziel, (breite, hoehe), box))
    return 0


if __name__ == "__main__":
    sys.exit(main())
