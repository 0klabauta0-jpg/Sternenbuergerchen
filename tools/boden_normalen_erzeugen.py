"""Paket L2 (Gelaende Stufe 4): Normal-Texturen ("Tiefenbilder") zu den Bodenkacheln aus dem Farbbild.

Aufruf (aus dem Repo-Hauptverzeichnis des Arbeitsbaums):
    python -I tools/boden_normalen_erzeugen.py [Eingabeordner] [Ausgabeordner]
Vorgabe: art/ground_tiles_20261124 (Eingabe und Ausgabe). Kachel 02 gibt es nicht (Bjoern). Kachel 03 (Betonplatten der
Heimatbasis) wird mit erzeugt, der Landschafts-Modus benutzt sie nicht.

Verfahren: Helligkeit gilt als grobe Hoehe. Das Bild wird auf 1024 x 1024 verkleinert (Kastenmittel, kachelbar), dann
Hoehe = Gauss(sigma 1,2) - Gauss(sigma 40): feine Struktur bleibt, grosse Farbflecken (Flecken im Foto, keine Form)
fallen heraus. Gradienten mit zyklischer Differenz (np.roll), darum nahtlos an allen vier Raendern.
Normale = (-dh/du, -dh/dv, 1) auf Gradient-Standardabweichung 0,55 skaliert, RGB = 0,5 + 0,5 * n. u = Welt x, v = Welt z
(v nach unten im Bild). Der Shader liest nur x/y und kippt damit die Weltnormale: vec3(nx, 0, ny).
"""
import os
import sys

import numpy as np
from PIL import Image

KACHELN = [
    "boden_01_fels_dunkelrot.png",
    "boden_03_basis_betonplatten.png",
    "boden_04_canyon_geschichtet.png",
    "boden_05_sandstein_hell.png",
    "boden_06_lehm_rissig_rost.png",
    "boden_07_staub_orange_kiesel.png",
    "boden_08_bodenplatten_graubraun.png",
    "boden_09_fels_rot_geroell.png",
    "boden_10_staub_rot_grauplatten.png",
    "boden_11_fels_rot_ruhig.png",
]
ZIELGROESSE = 1024
SIGMA_FEIN = 1.2
SIGMA_GROB = 40.0
GRADIENT_STD = 0.55


def gauss_zyklisch(bild: np.ndarray, sigma: float) -> np.ndarray:
    """Gauss-Weichzeichner mit zyklischem Rand (Frequenzraum), erhaelt die Kachelbarkeit."""
    h, w = bild.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    kern = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(bild) * kern))


def verkleinern(grau: np.ndarray, ziel: int) -> np.ndarray:
    h, w = grau.shape
    f = h // ziel
    if f <= 1:
        return grau
    return grau[: ziel * f, : ziel * f].reshape(ziel, f, ziel, f).mean(axis=(1, 3))


def normale_aus_bild(pfad: str) -> np.ndarray:
    bild = Image.open(pfad).convert("RGB")
    grau = (np.asarray(bild, dtype=np.float64) @ np.array([0.2126, 0.7152, 0.0722])) / 255.0
    grau = verkleinern(grau, ZIELGROESSE)
    hoehe = gauss_zyklisch(grau, SIGMA_FEIN) - gauss_zyklisch(grau, SIGMA_GROB)
    gx = (np.roll(hoehe, -1, axis=1) - np.roll(hoehe, 1, axis=1)) * 0.5
    gy = (np.roll(hoehe, -1, axis=0) - np.roll(hoehe, 1, axis=0)) * 0.5
    std = float(np.sqrt(np.mean(gx * gx + gy * gy)))
    skala = GRADIENT_STD / max(std, 1e-9)
    nx = -gx * skala
    ny = -gy * skala
    nz = np.ones_like(nx)
    laenge = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / laenge, ny / laenge, nz / laenge], axis=2)
    return np.clip((n * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)


def main() -> int:
    eingang = sys.argv[1] if len(sys.argv) > 1 else "art/ground_tiles_20261124"
    ausgang = sys.argv[2] if len(sys.argv) > 2 else eingang
    os.makedirs(ausgang, exist_ok=True)
    for name in KACHELN:
        quelle = os.path.join(eingang, name)
        if not os.path.isfile(quelle):
            print("FEHLT", quelle)
            return 1
        ziel = os.path.join(ausgang, name.replace(".png", "_normal.png"))
        n = normale_aus_bild(quelle)
        Image.fromarray(n, "RGB").save(ziel, optimize=True)
        # Nahtprobe: Rand gegen Gegenrand (Mittel der Spaltenunterschiede) muss so klein sein wie im Inneren.
        innen = float(np.abs(n[:, 512].astype(int) - n[:, 511].astype(int)).mean())
        rand = float(np.abs(n[:, 0].astype(int) - n[:, -1].astype(int)).mean())
        print("OK %s innen=%.2f rand=%.2f mittel=%s" % (os.path.basename(ziel), innen, rand, n.reshape(-1, 3).mean(axis=0).round(1)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
