"""Baut die Warp-Effekttexturen der Sternkarte aus der Zielvorlage.

Eingabe: docs/art/warp_20261202/warp_ziel.png (eigene 2D-Zielvorlage).
Ausgabe: art/starmap_warp_20261205/*.png (gerade Alpha, fuer normale Canvas-Mischung).

- warp_huelle.png: Energiehuelle samt Schweif und Triebwerksglut aus der Vorlage,
  in Flugrichtung nach rechts gedreht, Schiff entfernt, Hintergrund abgezogen.
- warp_schweif_cyan.png / warp_schweif_gold.png: waagrecht kachelbare Stroemungslinien
  (prozedural in den Vorlagenfarben), werden in Godot per UV nach hinten verschoben.
- warp_glut.png: weicher Lichtpunkt fuer Triebwerk, Funken und Ankunftsblitz.

Aufruf aus dem Projektstamm: python tools/build_starmap_warp_textures.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs/art/warp_20261202/warp_ziel.png"
OUT = ROOT / "art/starmap_warp_20261205"

# Wake-Achse in der Vorlage: Schweifende links unten, Huellenspitze rechts oben.
NOSE = (1435.0, 132.0)
TAIL = (0.0, 840.0)
BACKGROUND = np.array([0.0, 16.0, 33.0], dtype=np.float32)


def rotated_wake() -> tuple[np.ndarray, dict]:
	image = Image.open(SOURCE).convert("RGB")
	angle = math.degrees(math.atan2(NOSE[1] - TAIL[1], NOSE[0] - TAIL[0]))
	cx, cy = (NOSE[0] + TAIL[0]) * 0.5, (NOSE[1] + TAIL[1]) * 0.5
	rotated = image.rotate(angle, resample=Image.BICUBIC, center=(cx, cy), fillcolor=tuple(int(v) for v in BACKGROUND))
	length = math.hypot(NOSE[0] - TAIL[0], NOSE[1] - TAIL[1])
	x0 = int(cx - length * 0.5 - 10) + 100
	y_axis = int(cy - 150)
	# Schiffsmitte im gedrehten Ausschnitt (gemessen): x 1181, y 195 relativ zu (x0, y_axis).
	ship_y = y_axis + 195
	half = 170
	box = (x0, ship_y - half, x0 + 1539, ship_y + half)
	crop = np.asarray(rotated.crop(box)).astype(np.float32)
	meta = {"ship": [1181.0, float(half)], "engine": [1120.0, float(half + 2)], "size": [crop.shape[1], crop.shape[0]]}
	return crop, meta


def remove_ship(rgb: np.ndarray, meta: dict) -> np.ndarray:
	"""Fuellt die Schiffsflaeche mit dem umgebenden Gluehen (normierte Faltung)."""
	h, w, _ = rgb.shape
	sx, sy = meta["ship"]
	mask = Image.new("L", (w, h), 0)
	ImageDraw.Draw(mask).rounded_rectangle((sx - 84, sy - 46, sx + 76, sy + 46), radius=30, fill=255)
	hole = np.asarray(mask).astype(np.float32) / 255.0
	keep = 1.0 - hole
	filled = rgb.copy()
	for radius in (6, 12, 24):
		weight = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255.0
		for channel in range(3):
			layer = Image.fromarray(np.clip(rgb[:, :, channel] * keep, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
			value = np.asarray(layer).astype(np.float32) / np.maximum(weight, 1e-3)
			filled[:, :, channel] = np.where((hole > 0.5) & (weight > 0.05), value, filled[:, :, channel])
	soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(5))).astype(np.float32)[:, :, None] / 255.0
	return rgb * (1.0 - soft) + filled * soft


def to_straight_alpha(rgb: np.ndarray, gain: float, floor: float) -> np.ndarray:
	excess = np.clip(rgb - BACKGROUND - floor, 0.0, 255.0)
	peak = excess.max(axis=2)
	alpha = np.clip(peak / gain, 0.0, 1.0) ** 0.8
	color = np.clip(excess / np.maximum(peak[:, :, None], 1.0) * 255.0, 0.0, 255.0)
	# Dunkle Restfarben aufhellen: die Farbe traegt den Ton, Alpha die Helligkeit.
	color = np.clip(color * 0.55 + 115.0 * (color / 255.0) + 40.0, 0.0, 255.0)
	return np.dstack([color, alpha * 255.0])


def edge_fade(rgba: np.ndarray, left: float, right: float, vertical: float) -> np.ndarray:
	h, w, _ = rgba.shape
	x = np.linspace(0.0, 1.0, w)[None, :]
	y = np.linspace(0.0, 1.0, h)[:, None]
	fade = np.clip(x / left, 0, 1) * np.clip((1.0 - x) / right, 0, 1)
	fade = fade * np.clip(y / vertical, 0, 1) * np.clip((1.0 - y) / vertical, 0, 1)
	rgba[:, :, 3] *= fade ** 1.2
	return rgba


def remove_specks(rgba: np.ndarray) -> np.ndarray:
	"""Einzelne Sterne/Gitterpunkte ausserhalb der zusammenhaengenden Huelle entfernen."""
	alpha = Image.fromarray(rgba[:, :, 3].astype(np.uint8))
	body = np.asarray(alpha.filter(ImageFilter.GaussianBlur(9))).astype(np.float32)
	rgba[:, :, 3] *= np.clip((body - 4.0) / 18.0, 0.0, 1.0)
	return rgba


def tile_streaks(width: int, height: int, color: tuple[int, int, int], lines: int, seed: int, thickness: float, dash: bool) -> np.ndarray:
	"""Kachelbare, leicht geschwungene Linien; jede Periode passt ganzzahlig in die Breite."""
	rng = np.random.default_rng(seed)
	x = np.arange(width, dtype=np.float32)[None, :]
	y = np.arange(height, dtype=np.float32)[:, None]
	alpha = np.zeros((height, width), dtype=np.float32)
	for _ in range(lines):
		base = rng.uniform(0.12, 0.88) * height
		amp = rng.uniform(0.04, 0.16) * height
		cycles = int(rng.integers(1, 3))
		phase = rng.uniform(0, math.tau)
		center = base + amp * np.sin(x / width * math.tau * cycles + phase)
		width_px = thickness * rng.uniform(0.7, 1.4)
		core = np.exp(-((y - center) ** 2) / (2.0 * width_px ** 2))
		halo = 0.35 * np.exp(-((y - center) ** 2) / (2.0 * (width_px * 4.0) ** 2))
		strength = rng.uniform(0.45, 1.0)
		if dash:
			cycles_dash = int(rng.integers(2, 5))
			gate = 0.5 + 0.5 * np.sin(x / width * math.tau * cycles_dash + rng.uniform(0, math.tau))
			strength = strength * gate ** 2.2
		alpha = np.maximum(alpha, (core + halo) * strength)
	rgb = np.ones((height, width, 3), dtype=np.float32) * np.array(color, dtype=np.float32)
	whiten = np.clip(alpha - 0.75, 0, 1)[:, :, None] * 1.6
	rgb = rgb * (1.0 - whiten) + 255.0 * whiten
	return np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 1) * 255.0])


def glow(size: int) -> np.ndarray:
	r = np.hypot(*np.meshgrid(np.linspace(-1, 1, size), np.linspace(-1, 1, size)))
	alpha = np.clip(np.exp(-(r ** 2) * 5.5) - 0.004, 0, 1) + 0.6 * np.clip(1.0 - r * 2.8, 0, 1) ** 2
	return np.dstack([np.full((size, size, 3), 255.0), np.clip(alpha, 0, 1) * 255.0])


def save(rgba: np.ndarray, name: str) -> None:
	Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA").save(OUT / name, optimize=True)


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	crop, meta = rotated_wake()
	clean = remove_ship(crop, meta)
	hull = remove_specks(edge_fade(to_straight_alpha(clean, gain=150.0, floor=9.0), 0.22, 0.02, 0.08))
	# Auf 1024 Breite verkleinern; Anker mitskalieren.
	scale = 1024.0 / hull.shape[1]
	size = (1024, int(round(hull.shape[0] * scale)))
	hull_image = Image.fromarray(np.clip(hull, 0, 255).astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)
	hull_image.save(OUT / "warp_huelle.png", optimize=True)
	save(tile_streaks(512, 96, (85, 219, 220), 7, 20261205, 1.3, False), "warp_schweif_cyan.png")
	save(tile_streaks(512, 96, (233, 164, 60), 3, 7205, 1.1, True), "warp_schweif_gold.png")
	save(glow(128), "warp_glut.png")
	anchor = {
		"source": "docs/art/warp_20261202/warp_ziel.png",
		"hull_size": list(size),
		"ship_uv": [meta["ship"][0] / meta["size"][0], meta["ship"][1] / meta["size"][1]],
		"engine_uv": [meta["engine"][0] / meta["size"][0], meta["engine"][1] / meta["size"][1]],
		"nose_u": 1510.0 / meta["size"][0],
	}
	(OUT / "warp_anker.json").write_text(json.dumps(anchor, indent=2) + "\n", encoding="utf-8", newline="\n")
	print(json.dumps(anchor))


if __name__ == "__main__":
	main()
