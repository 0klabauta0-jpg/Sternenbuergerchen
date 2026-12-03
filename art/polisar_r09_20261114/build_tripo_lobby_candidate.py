"""Build the isolated original-lobby map without altering any live map.

Run: python art/polisar_r09_20261114/build_tripo_lobby_candidate.py
"""

import argparse
import base64
import gzip
import json
from pathlib import Path


ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
BASE = ROOT / "maps/polisa_station.json"
CLINIC_HISTORY = ROOT / "data/reference/field_scale_legacy/polisa_before_original_modules.json"
OUTPUT = ROOT / "output/native_glut_maps/polisar_r09_20261114/polisa_original_lobby_candidate.json"
FACTS = ART / "layout_original_lobby.json"
VISUAL = "res://scenes/terrain/polisa_station_original_lobby_candidate_visual.tscn"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    output = parser.parse_args().output.resolve()
    if output in (BASE.resolve(), CLINIC_HISTORY.resolve()):
        parser.error("The candidate builder keeps the active Polisar map intact")
    data = json.loads(BASE.read_text(encoding="utf-8-sig"))
    if data["place_world"]["layout_revision"] != "polisar_clinic":
        archive = json.loads(CLINIC_HISTORY.read_text(encoding="utf-8-sig"))
        data = json.loads(gzip.decompress(base64.b64decode(archive["map_gzip_base64"])))
    facts = json.loads(FACTS.read_text(encoding="utf-8"))
    assert data["place_world"]["layout_revision"] == "polisar_clinic"
    assert data["place_world"]["station_origin_plane"] == facts["origin_plane"]
    blocked = {tuple(grid) for grid in facts["blocked_grid_positions"]}
    replaced = 0
    for tile in data["tiles"]:
        grid = tile["grid_position"]
        q, r = grid["x"], grid["y"]
        # Only the retired globe occupied the central rectangle in the clinic map.
        inside_old_globe = not tile["walkable"] and -2.7 < q + r * 0.5 < 2.7 and -72 <= r <= -66
        obstacle = (q, r) in blocked
        if inside_old_globe or obstacle:
            replaced += int((not tile["walkable"]) != obstacle)
            tile.update(walkable=not obstacle, blocks_los=obstacle,
                        cover_value=60 if obstacle else 0, object_height=3 if obstacle else 0)
    assert replaced > 100
    data["place_world"]["layout_revision"] = facts["revision"]
    data["place_presentation"]["props"][0]["path"] = VISUAL
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print(f"Candidate map: {output}, {replaced} changed ground cells")


if __name__ == "__main__":
    main()
