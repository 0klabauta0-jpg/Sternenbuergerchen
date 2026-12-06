"""Porträts aus einem Guss (06.12.2026): drei neue Viererbögen einbauen.

Kopiert die Codex-Originale bytegleich nach Assets/curated/portraits/frontier_20261206/sheets,
schreibt AtlasTexture-Ressourcen 049-060, ergänzt Katalog und Figurenpalette und
entfernt die gezeichnete Revision 045-048 sowie alle Assets/Char-Aliasse aus beiden Dateien.
Pillow liest Bilder nur (Größe). Erneut ausführbar.

Aufruf aus dem Projektstamm: python art/portraits_20261206/build_portraits_20261206.py <ordner_mit_bögen>
Der Ordner enthält probe_sheet_01.png, sheet_02.png, sheet_03.png (Codex-Ausgaben).
"""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = Path(__file__).resolve().parent
ASSET = ROOT / "Assets/curated/portraits/frontier_20261206"
CATALOG = ROOT / "data/portrait_identity_catalog.json"
PALETTE = ROOT / "data/personnel_appearance_palette.json"
QUAD = ("upper_left", "upper_right", "lower_left", "lower_right")
REMOVED_IDS = ("char_portrait_045", "char_portrait_046", "char_portrait_047", "char_portrait_048")

# Bogen -> (Codex-Datei, Originalpfad unter ~/.codex/generated_images, Prompt)
SHEETS = {
    "m": ("probe_sheet_01.png", r"C:\Users\bjoer\.codex\generated_images\01a24a8c-aca9-7933-9b6f-f42fd81b3d98\exec-0862ad0e-bed7-4c23-b471-4973d54a2e92.png", "atlas_m_prompt.txt"),
    "n": ("sheet_02.png", r"C:\Users\bjoer\.codex\generated_images\01a24a91-3582-7243-8c20-6f8b6217dd2c\exec-832b2fe9-397f-4475-9787-32f8fbc2eeef.png", "atlas_n_prompt.txt"),
    "o": ("sheet_03.png", r"C:\Users\bjoer\.codex\generated_images\01a24a91-3528-7eb0-9c40-cb2d50f31fd9\exec-ab8cbca3-8694-43ad-83fd-748e993adb5f.png", "atlas_o_prompt.txt"),
}
# id, Bogen, Quadrant, Gruppe, Tags, Kandidat (benannte Startfiguren sind keine Rekruten), Beschreibung
FACES = [
    ("char_portrait_049", "m", 0, "female", ["leader"], False, "Anja Voss: kupferrot, Sommersprossen, Truppführer-Winkel, Petrol"),
    ("char_portrait_050", "m", 1, "male", ["pilot"], False, "Tomas Ibarra: hager, blond, Headset, Fliegerjacke, Hangar"),
    ("char_portrait_051", "m", 2, "male", ["medic"], True, "Sanitäter, weiße Schulter, rostroter Kragenstreifen, Blaugrau"),
    ("char_portrait_052", "m", 3, "female", ["engineer"], True, "Technikerin, graue Kurzhaare, Graphitweste, Rostsand"),
    ("char_portrait_053", "n", 0, "male", ["shooter"], True, "Schütze, Bürstenschnitt, Petrol-Schulterband, Petrol"),
    ("char_portrait_054", "n", 1, "female", ["scout_sniper"], True, "Späherin, blonder Zopf, Olivhaube, Graugrün"),
    ("char_portrait_055", "n", 2, "male", ["heavy_support"], True, "Schwerer Schütze, Glatze, Graphitkragen, Rostsand"),
    ("char_portrait_056", "n", 3, "female", ["pilot"], True, "Pilotin, Pferdeschwanz, Headset, Fliegerjacke, Hangar"),
    ("char_portrait_057", "o", 0, "female", ["medic"], True, "Sanitäterin, grauer Bob, Brille, Blaugrau"),
    ("char_portrait_058", "o", 1, "male", ["engineer"], True, "Techniker, Schnauzbart, Graphitweste, Petrol"),
    ("char_portrait_059", "o", 2, "female", ["shooter"], True, "Schützin, Twists, Zahnlücke, Rostsand"),
    ("char_portrait_060", "o", 3, "male", ["scout_sniper"], True, "Späher, langes Haar, Olivhaube, Graugrün"),
]
# Von Hand aus den geöffneten Bögen gewählte Figurenfarben (wie personnel_visual_palette.v1: Haut, Haar, Unteranzug, Platte)
COLORS = {
    "char_portrait_049": ("#e0a882", "#b8401e", "#2e494a", "#d6c7a6"),
    "char_portrait_050": ("#d9a07a", "#b79457", "#4c5a58", "#d1c4a6"),
    "char_portrait_051": ("#9b6440", "#1c1612", "#2e494a", "#d6c7a6"),
    "char_portrait_052": ("#a8704c", "#8e8a84", "#34332f", "#d1c4a6"),
    "char_portrait_053": ("#c48a63", "#1a1715", "#2e494a", "#d6c7a6"),
    "char_portrait_054": ("#e0b08e", "#cdb27c", "#6c6a4e", "#d1c4a6"),
    "char_portrait_055": ("#4a2c1e", "#1a120e", "#3a3835", "#d1c4a6"),
    "char_portrait_056": ("#b97a55", "#2e1f17", "#4c5a58", "#d1c4a6"),
    "char_portrait_057": ("#d9a586", "#9c958c", "#2e494a", "#d6c7a6"),
    "char_portrait_058": ("#a86a45", "#8d8780", "#34332f", "#d1c4a6"),
    "char_portrait_059": ("#4e2e1f", "#1a120e", "#2e494a", "#d6c7a6"),
    "char_portrait_060": ("#9c6440", "#14110f", "#6c6a4e", "#d1c4a6"),
}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def res(path: Path) -> str:
    return "res://" + path.relative_to(ROOT).as_posix()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def main(source_dir: Path) -> None:
    (ASSET / "sheets").mkdir(parents=True, exist_ok=True)
    (ASSET / "portraits").mkdir(parents=True, exist_ok=True)
    sheets: dict[str, dict] = {}
    for label, (name, original, prompt) in SHEETS.items():
        target = ASSET / f"sheets/crew_{label}.png"
        shutil.copyfile(source_dir / name, target)
        with Image.open(target) as image:
            assert image.size == (1254, 1254), image.size
        sheets[label] = {"sheet": label, "path": res(target), "sha256": sha(target), "bytes": target.stat().st_size,
                         "width": 1254, "height": 1254, "prompt_path": res(ART / prompt), "prompt_sha256": sha(ART / prompt),
                         "tool": "codex-cli 0.174.0 built-in image_gen", "generated_original": original,
                         "style_reference": "res://Assets/curated/portraits/frontier_20261105/sheets/crew_a.png"}
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    palette = json.loads(PALETTE.read_text(encoding="utf-8"))
    new_ids = {face[0] for face in FACES}
    entries = [e for e in catalog["entries"] if e["id"] not in REMOVED_IDS and e["id"] not in new_ids]
    for entry in entries:
        entry["legacy_paths"] = []
    for rid in REMOVED_IDS:
        palette["entries"].pop(rid, None)
    half = 627
    regions = [(0, 0), (half, 0), (0, half), (half, half)]
    for pid, label, q, group, tags, candidate, note in FACES:
        sheet = ASSET / f"sheets/crew_{label}.png"
        x, y = regions[q]
        tres = ASSET / f"portraits/{pid}.tres"
        tres.write_text(
            "[gd_resource type=\"AtlasTexture\" load_steps=2 format=3]\n\n"
            f"[ext_resource type=\"Texture2D\" path=\"{res(sheet)}\" id=\"1\"]\n\n"
            "[resource]\natlas = ExtResource(\"1\")\n"
            f"region = Rect2({x}, {y}, {half}, {half})\nfilter_clip = true\n", encoding="utf-8", newline="\n")
        entries.append({
            "id": pid, "path": res(tres), "file_name": tres.name, "width": half, "height": half,
            "bytes": tres.stat().st_size, "candidate": candidate, "duplicate_group": "", "tags": tags,
            "diagnostics": ["shared_source_atlas_exact_quadrant_use_scaled_texture_rect"], "legacy_paths": [],
            "sheet_path": res(sheet), "sheet_sha256": sha(sheet), "region": [x, y, half, half],
            "presentation_group": group,
            "presentation_source": {"prompt_path": res(ART / SHEETS[label][2]), "quadrant": QUAD[q],
                                    "policy": "authored_synthetic_character_intent", "note": note},
        })
        colors = dict(zip(("skin", "hair", "cloth", "plate"), COLORS[pid]))
        palette["entries"][pid] = {**colors, "reference": {"path": res(sheet), "sha256": sha(sheet), "region": [x, y, half, half]}}
    entries.sort(key=lambda e: e["id"])
    catalog["entries"] = entries
    catalog["art_revision"] = "frontier_20261105+frontier_20261206"
    catalog["legacy_source_inventory"] = {"removed": "Assets/Char (99 PNG) am 06.12.2026 entfernt, siehe docs/tasks/PORTRAETS_EINHEITLICH_2026_12_06.md"}
    inv = catalog["source_inventory"]
    inv["scanned_png_count"] = 14
    inv["dimension_distribution"] = {"1254x1254": 14}
    inv["atlas_region_count"] = len(entries) + 2
    inv["assigned_identity_count"] = len(entries)
    write_json(CATALOG, catalog)
    write_json(PALETTE, palette)
    write_json(ART / "manifest.json", {"schema_version": 1, "package_id": "portrait_frontier_20261206",
                                       "task": "res://docs/tasks/PORTRAETS_EINHEITLICH_2026_12_06.md",
                                       "raster_processing": "none_original_pngs_copied_byte_identically",
                                       "quadrant_order": list(QUAD), "sheets": list(sheets.values()),
                                       "faces": [{"id": f[0], "sheet": f[1], "quadrant": QUAD[f[2]], "presentation_group": f[3],
                                                  "tags": f[4], "candidate": f[5], "note": f[6]} for f in FACES]})
    print(len(entries), "Katalogeinträge;", len(palette["entries"]), "Paletteneinträge")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
