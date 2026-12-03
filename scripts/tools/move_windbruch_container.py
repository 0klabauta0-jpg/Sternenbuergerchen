"""Move one Windbruch container; derive collision cells from measured native bounds.

The input and previous map are never modified. Outputs are written to OUTPUT.
Previous map must be the exact 9bbef5ef6^ authored file. The result retains
all unrelated authored properties and produces both checkpoint references.
"""
import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("field_placer", HERE / "place_field_scale_regional_assets.py")
placer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(placer)
SOURCE_SHA = "1fcfdff35ac110fe0c37654f64fc0161d10680dfa70b75535404f8362cbf73c3"
OLD_SHA = "65afea114a198099662a2a7cd6e68b788ed3a4458a365ecc8f3d1192e0dc954c"
MODEL = "res://Assets/curated/frachtcontainer_20261128/frachtcontainer_01.glb"
MODEL_SHA = "e32a7b1bb6873c1be2fab305f02d59583c16836b96b5885622e88b6e647428ad"
PREVIOUS_FINGERPRINT = "f8308d3b5f14785e7209a8502167de90c7f3e13a466d897cebe4a2e6228fdfb7"
FIELDS = ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id"]
DEFAULTS = [True, False, 0, 0, ""]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tile_grid(tile):
    return tile["grid_position"]["x"], tile["grid_position"]["y"]


def footprint(prop, measured, center, degrees):
    q, r = placer.grid_of(center)
    limits = placer.model_limits(measured, prop["scale"])
    return {(q + x, r + y) for x, y in placer.grid_cells((0, 0), limits, math.radians(degrees), 0.44)}


def build(source, old_source, reference, bounds_log, output):
    if digest(source) != SOURCE_SHA or digest(old_source) != OLD_SHA:
        raise ValueError("unexpected map source; refusing to re-author")
    if digest(Path(MODEL.removeprefix("res://"))) != MODEL_SHA:
        raise ValueError("container asset differs from measured model")
    measured = {}
    for line in bounds_log.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("MODEL "):
            record = json.loads(line[6:])
            measured[record["path"]] = record
    data = json.loads(source.read_bytes())
    previous = json.loads(old_source.read_bytes())
    legacy = json.loads(reference.read_bytes())
    if legacy.get("fields") != FIELDS or data.get("map_name") != "windbruch_outpost":
        raise ValueError("unexpected reference or map identity")
    presentation_before = json.loads(json.dumps(data["place_presentation"]))
    candidates = [x for x in data["place_presentation"]["props"] if x.get("asset") == "container_petrol" and x.get("center") == [46.0, 24.2487113] and x.get("rotation_degrees") == 78.0 and x.get("path") == MODEL]
    if len(candidates) != 1 or MODEL not in measured:
        raise ValueError("container or native bounds unavailable")
    item = candidates[0]
    old_cells = footprint(item, measured[MODEL], item["center"], 78.0)
    new_center = [45.5, 23.3826859]
    new_cells = footprint(item, measured[MODEL], new_center, 63.0)
    if len(old_cells) != 33 or len(new_cells) != 37:
        raise ValueError("unexpected bounds or footprint")
    protected = placer.protected_cells(data, data["place_presentation"])
    if new_cells & protected:
        raise ValueError("new footprint touches protected markers, patrols or pads")
    for group in ("structures", "props"):
        for other in data["place_presentation"][group]:
            if other is item:
                continue
            path = other.get("path", other.get("model"))
            if path not in measured:
                raise ValueError("missing measured bounds: " + str(path))
            angle = math.radians(other.get("rotation_degrees", other.get("model_rotation_y_deg", 0)))
            scale = other.get("scale", other.get("model_scale"))
            name = other.get("asset", other.get("id", ""))
            q, r = placer.grid_of(other["center"])
            offsets = placer.grid_cells((0, 0), placer.model_limits(measured[path], scale), angle, 0.22 if name in placer.DECORATION else 0.44)
            other_cells = {(q + x, r + y) for x, y in offsets}
            if (old_cells | new_cells) & other_cells:
                raise ValueError("old or new footprint overlaps another direct object")
    tiles = {tile_grid(t): t for t in data["tiles"]}
    original_tiles = {tile_grid(t): t for t in json.loads(source.read_bytes())["tiles"]}
    old_tiles = {tile_grid(t): t for t in previous["tiles"]}
    for grid in old_cells:
        tile = tiles[grid]
        if tile.get("object_type_id") != "frontier_scene_solid" or tile.get("walkable") is not False:
            raise ValueError("old footprint does not match expected collision")
        prior = old_tiles[grid]
        if prior.get("walkable", True):
            if any(prior.get(f, default) != default for f, default in zip(FIELDS, DEFAULTS)):
                raise ValueError("prior free ground has non-default collision facts")
        elif prior.get("object_type_id") != "frontier_scene_solid":
            raise ValueError("prior blocker is not a cleared authored prop")
        tile.pop("object_type_id")
        tile.update(walkable=True, blocks_los=False, cover_value=0, object_height=0)
    for grid in new_cells:
        tile = tiles[grid]
        if not tile.get("walkable", True) or tile.get("object_type_id") or tile.get("height_level") != 2 or tile.get("ramp_direction", -1) != -1 or tile.get("surface_type") == "water":
            raise ValueError("new footprint is not free, flat and on the same height")
        tile.update(walkable=False, blocks_los=True, cover_value=70, object_height=3, object_type_id="frontier_scene_solid")
    item["center"] = new_center
    item["rotation_degrees"] = 63.0
    changed = sorted(g for g in old_cells | new_cells if tiles[g] != original_tiles[g])
    if len(changed) != 18:
        raise ValueError("unexpected terrain delta")
    records = lambda source_tiles, coords: [[*g] + [source_tiles[g].get(f, default) for f, default in zip(FIELDS, DEFAULTS)] for g in sorted(coords)]
    modern = {"map_id": "windbruch_outpost", "fingerprint": PREVIOUS_FINGERPRINT, "fields": FIELDS, "tiles": records(original_tiles, changed), "presentation": presentation_before}
    existing = {tuple(row[:2]) for row in legacy["tiles"]}
    missing = set(changed) - existing
    if len(missing) != 7:
        raise ValueError("unexpected legacy coverage")
    legacy["tiles"].extend(records(old_tiles, missing))
    output.mkdir(parents=True, exist_ok=True)
    for name, value in [("windbruch_outpost.json", data), ("windbruch_passage_legacy.json", modern), ("windbruch_field_scale_legacy.json", legacy)]:
        (output / name).write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print("old/new/delta", len(old_cells), len(new_cells), len(changed), "legacy additions", len(missing))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("old_source", type=Path)
    parser.add_argument("legacy_reference", type=Path)
    parser.add_argument("bounds_log", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.source, args.old_source, args.legacy_reference, args.bounds_log, args.output)
