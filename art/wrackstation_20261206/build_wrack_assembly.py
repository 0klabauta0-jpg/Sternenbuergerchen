"""Wrackstation (Weltraum P4): cut the matching western section out of the active Polisa assembly.

Source: scenes/terrain/polisa_station_tripo_clinic_assembly.tscn (172 Tripo module nodes).
Output: scenes/terrain/wrackstation_assembly.tscn with the kept modules at their unchanged
transforms, minus deliberate railing gaps, plus the broken open walkway (Steg) built from the same
deck tile and railing GLBs. Missing plates (layout blocked_zones kind missing_plates) get no tile.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = Path(__file__).resolve().parent
SOURCE = ROOT / "scenes/terrain/polisa_station_tripo_clinic_assembly.tscn"
TARGET = ROOT / "scenes/terrain/wrackstation_assembly.tscn"
DECK_TILE = "res://Assets/curated/polisar_r09_20261114/polisar_tripo_deck_tile.glb"
RAILING = "res://Assets/curated/polisar_r09_20261114/polisar_tripo_railing.glb"
# Measured from the Polisa assembly: hub tiles 12.0 apart at scale 2.02 -> 5.94 per unit scale.
DECK_TILE_SIZE = 5.94
RAILING_LENGTH = 6.0

KEEP = {
    "Deck_concourse_0_0", "Deck_concourse_1_0", "Deck_supplies_0_0", "Deck_supplies_0_1", "Deck_supplies_1_0", "Deck_supplies_1_1",
    "Deck_administration_corridor_0_0", "Deck_administration_corridor_0_1", "Deck_administration_corridor_0_2", "Deck_administration_corridor_0_3",
    "Deck_administration_threshold_0_0", "Deck_administration_interior_0_0", "Deck_administration_interior_0_1",
    "Deck_administration_0_0", "Deck_administration_0_1", "Deck_administration_1_0", "Deck_administration_1_1", "Deck_Versorgungsteg_0_0",
    # Railing gaps: Railing_1_1 (between the decks) and Railing_13_0 (broken end) stay out.
    "Railing_0_0", "Railing_1_0", "Railing_2_0", "Railing_10_0", "Railing_11_0", "Railing_11_1", "Railing_12_0", "Railing_12_1", "Railing_18_0", "Railing_18_1",
    "Tripo_polisa_pad_01", "Tripo_polisa_pad_02",
    # The axle ends at the broken ring; Axle_02 and the ring links are gone.
    "Axle_03", "Axle_04", "Axle_05", "DeckSaddle_0", "DeckSaddle_1", "DeckSaddle_2",
    "TripoKreuzung_Anleger_01_Verwaltung", "TripoKreuzung_Versorgung", "TripoKreuzung_Anleger_02", "TripoKreuzung_Westlicher_Zugang",
    "TripoGang_Quergang_1", "TripoGang_Versorgungsteg", "TripoGang_administration_corridor", "TripoServiceFitout",
}
RENAME = {"Tripo_polisa_pad_01": "Tripo_wrack_pad_01", "Tripo_polisa_pad_02": "Tripo_wrack_pad_02"}


def transform(sx, sz, x, y, z):
    return f"Transform3D({sx:.8f}, 0.00000000, 0.00000000, 0.00000000, 1.00000000, 0.00000000, 0.00000000, 0.00000000, {sz:.8f}, {x:.8f}, {y:.8f}, {z:.8f})"


def main():
    layout = json.loads((ART / "layout_wrack.json").read_text(encoding="utf-8"))
    text = SOURCE.read_text(encoding="utf-8")
    resources = dict(re.findall(r'\[ext_resource type="PackedScene" path="([^"]+)" id="(\d+)"\]', text))
    by_id = {v: k for k, v in resources.items()}
    blocks = re.split(r"\n(?=\[node )", text)
    kept = []
    used = []
    found = set()
    for block in blocks[1:]:
        header = block.split("\n", 1)[0]
        name = re.search(r'name="([^"]+)"', header).group(1)
        if name not in KEEP:
            continue
        found.add(name)
        rid = re.search(r'ExtResource\("(\d+)"\)', header).group(1)
        path = by_id[rid]
        if path not in used:
            used.append(path)
        tr = re.search(r"transform = (Transform3D\([^)]*\))", block).group(1)
        kept.append((RENAME.get(name, name), path, tr))
    missing = KEEP - found
    assert not missing, f"Polisa assembly no longer has: {sorted(missing)}"
    # The broken walkway: deck tiles in an 8 x 2 grid, holes stay open.
    steg = next(d for d in layout["decks"] if d["id"] == "wrack_steg")["rect"]
    holes = [z["rect"] for z in layout["blocked_zones"] if z["kind"] == "missing_plates"]
    columns, rows = 8, 2
    width = (steg[2] - steg[0]) / columns
    depth = (steg[3] - steg[1]) / rows
    for path in (DECK_TILE, RAILING):
        if path not in used:
            used.append(path)
    for c in range(columns):
        for r in range(rows):
            x = steg[0] + (c + .5) * width
            z = steg[1] + (r + .5) * depth
            if any(h[0] <= x <= h[2] and h[1] <= z <= h[3] for h in holes):
                continue
            kept.append((f"Deck_wrack_steg_{c}_{r}", DECK_TILE, transform(width / DECK_TILE_SIZE, depth / DECK_TILE_SIZE, x, -.02 if (c + r) % 2 else .02, z)))
    # Railings with gaps: rear (z = 21) misses the western hole, front misses the eastern hole.
    for c in range(columns):
        x = steg[0] + (c + .5) * width
        for z, skip in ((steg[1], {2, 3, 5}), (steg[3], {1, 6, 7})):
            if c in skip:
                continue
            kept.append((f"Railing_wrack_steg_{c}_{'hinten' if z == steg[1] else 'vorn'}", RAILING, transform(width / RAILING_LENGTH, 1.0, x, .01, z)))
    ids = {path: str(i + 1) for i, path in enumerate(used)}
    out = [f"[gd_scene load_steps={len(used) + 1} format=3]", ""]
    out += [f'[ext_resource type="PackedScene" path="{path}" id="{ids[path]}"]' for path in used]
    out += ["", '[node name="WrackstationAssembly" type="Node3D"]', ""]
    for name, path, tr in kept:
        out += [f'[node name="{name}" parent="." instance=ExtResource("{ids[path]}")]', f"transform = {tr}", ""]
    TARGET.write_text("\n".join(out), encoding="utf-8", newline="\n")
    print(f"wrackstation_assembly.tscn: {len(kept)} module nodes from {len(used)} GLBs")


if __name__ == "__main__":
    main()
