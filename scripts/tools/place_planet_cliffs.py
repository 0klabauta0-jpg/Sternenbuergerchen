"""Apply the approved relief height to the three active regional map sources."""

import argparse
import json
from pathlib import Path

from place_aschental_reference import tile_key, write_json
from place_field_scale_regional_assets import grid_of


REGIONAL_MAPS = ("Ground_Mission02_128x128.json", "trade_outpost.json", "windbruch_outpost.json")
RELIEF_SCALE = 1.5


def revise(path, output):
    data = json.loads(path.read_bytes())
    presentation = data["place_presentation"]
    step = data["regional_height_step"]
    if step != 0.75 or "terrain_relief_scale" in presentation or "aschental_reference" in presentation:
        raise ValueError(f"{path} is not an unscaled regional source")
    presentation["terrain_relief_scale"] = RELIEF_SCALE
    tiles = {tile_key(tile): tile for tile in data["tiles"]}
    for pad in presentation["pads"]:
        tile = tiles[grid_of(pad["center"])]
        if tile["height_level"] != 0 or tile.get("ramp_direction", -1) != -1:
            raise ValueError(f"{path} has an elevated pad that needs individual review: {pad['id']}")
    moved = 0
    for prop in presentation["props"]:
        tile = tiles[grid_of(prop["center"])]
        if tile.get("ramp_direction", -1) != -1:
            raise ValueError(f"{path} has a model on a ramp that needs individual review: {prop['path']}")
        rise = tile["height_level"] * step * (RELIEF_SCALE - 1.0)
        if rise == 0:
            continue
        # Preserve the contact offset, including models stacked on other props.
        prop["elevation"] = round(prop.get("elevation", 0.0) + rise, 6)
        moved += 1
    write_json(output / path.name, data)
    print(path.name, "support offsets updated", moved, "flat decks", len(presentation["pads"]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Folder with the three reviewed unscaled map JSONs")
    parser.add_argument("output", type=Path, help="Destination map folder")
    options = parser.parse_args()
    for name in REGIONAL_MAPS:
        revise(options.source / name, options.output)


if __name__ == "__main__":
    main()
