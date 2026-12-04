"""Fit the Polisar clinic and its approach to the established station network."""

import json
from pathlib import Path

from author_tripo_network import NETWORK, write

CLINIC = Path(__file__).with_name("layout_tripo_clinic.json")
REVISION = "polisar_tripo_clinic"
CENTER = (32.7, -31.5)
OLD_CENTER = (37, -32)
WIDTH = 17.0
CORRIDOR_WIDTH = 5.0
CONCOURSE_END = 36.3
RING_X = 56.0


def reshape_clinic(layout):
    clinic = layout["medical"]
    ratio = WIDTH / clinic["width_scale"]
    x, z = CENTER
    shift_z = z - OLD_CENTER[1]

    def reshape_rect(rect):
        x0, z0, x1, z1 = rect
        return [x + (x0 - OLD_CENTER[0]) * ratio, z0 + shift_z,
                x + (x1 - OLD_CENTER[0]) * ratio, z1 + shift_z]

    clinic["center"] = list(CENTER)
    clinic["width_scale"] = WIDTH
    clinic["door"] = [x, clinic["door"][1] + shift_z]
    clinic["door_width"] *= ratio
    clinic["threshold_depth"] = 2.0
    clinic["blockers"] = [reshape_rect(bounds) for bounds in clinic["blockers"]]
    clinic["fitout_floor"] = reshape_rect(clinic["fitout_floor"])
    clinic["treatment"] = [34.5, -31.8]
    clinic["bed_model"] = [36.45, -33.95]
    clinic["entry_label_size"] = .045
    clinic["treatment_label"] = {"position": [32.0, -31.2], "height": 2.2, "pixel_size": .025}
    layout["markers"]["medical_treatment"] = clinic["treatment"]
    layout["passages"].append({"id": "medical_room_door", "width": clinic["door_width"], "center": clinic["door"],
                               "clear_height": clinic["door_height"], "status": "open_geometry", "wall_group": "medical"})
    room = next(deck for deck in layout["decks"] if deck["id"] == "medical")
    room["rect"] = reshape_rect(room["rect"])
    corridor = next(deck for deck in layout["decks"] if deck["id"] == "medical_corridor")
    corridor["rect"] = [x - CORRIDOR_WIDTH / 2, room["rect"][3], x + CORRIDOR_WIDTH / 2, corridor["rect"][3]]

    layout["fitout"] = [item for item in layout["fitout"] if item["kind"] == "terminal"]
    layout["fitout"].append({"kind": "terminal", "center": [28.2, -33.85], "size": [2.05, .91]})
    for bed in ((29.1, -36.45), (32.7, -36.45), (36.35, -36.85), clinic["bed_model"], (35.7, -31.2)):
        layout["fitout"].append({"kind": "bed", "center": list(bed), "size": [1.2, 2.5]})
    for cabinet in ((27.7, -31.6), (27.7, -28.35), (38.2, -37.5)):
        layout["fitout"].append({"kind": "cabinet", "center": list(cabinet), "size": [1.7, .62]})
    layout["fitout"].append({"kind": "monitor", "center": [30.6, -33.65], "size": [.85, .65]})
    # The wall-side strip behind the beds and cabinets is not a passage.
    # Only cells actually cut off by the furnishings are excluded.
    layout["network_enclosed_deck"].append([37.2, -39.0, 39.2, -24.95])
    layout["network_enclosed_deck"].append([26.15, -38.0, 28.25, -35.35])
    return corridor["rect"]


def reshape_approach(layout, rect):
    x0, z0, x1, z1 = rect
    x = CENTER[0]
    width = x1 - x0
    nodes = {module["id"]: module for module in layout["network_modules"]}
    hall = nodes["medical_corridor"]
    hall["center"] = [x, (z0 + z1) * .5]
    hall["size"] = [width, z1 - z0]
    crossing = nodes["Klinik"]
    crossing["center"][0] = x
    crossing["size"][0] = 5.2
    bridge = nodes["Quergang_7"]
    start = nodes["Anleger_05_Fracht"]["center"][0] + nodes["Anleger_05_Fracht"]["size"][0] / 2
    end = x - crossing["size"][0] / 2
    bridge["center"][0] = (start + end) / 2
    bridge["size"][1] = end - start

    entry = next(item for item in layout["passages"] if item["id"] == "medical_corridor_entry")
    entry["center"][0] = x
    entry["width"] = 4.0
    half_entry = entry["width"] / 2
    for wall in layout["walls"]:
        bounds = wall["rect"]
        if wall["room"] == "medical_corridor":
            wall["rect"] = [x0, z0, x0 + .4, z1] if bounds[0] < OLD_CENTER[0] else [x1 - .4, z0, x1, z1]
        elif wall["room"] == "network_concourse_rear" and bounds[0] >= 28:
            if bounds[0] < 35:
                wall["rect"] = [bounds[0], bounds[1], x - half_entry, bounds[3]]
            else:
                wall["rect"] = [x + half_entry, bounds[1], CONCOURSE_END, bounds[3]]
        elif wall["room"] == "concourse_end" and bounds[0] > 0:
            bounds[0], bounds[2] = CONCOURSE_END - .14, CONCOURSE_END + .14
        elif wall["room"] == "pad_access_" and bounds[2] > CONCOURSE_END:
            bounds[2] = CONCOURSE_END
    next(zone for zone in layout["blocked_zones"] if zone["id"] == "right_inner")["rect"][2] = x0
    next(zone for zone in layout["technical_modules"] if zone["id"] == "right_store")["rect"][2] = x0 - .7
    concourse = next(deck for deck in layout["decks"] if deck["id"] == "concourse")
    concourse["rect"][2] = CONCOURSE_END
    layout["sectors"][0]["concourse"] = concourse["rect"]


def main():
    layout = json.loads(NETWORK.read_text(encoding="utf-8"))
    layout["revision"] = REVISION
    layout["engineering"]["ring_x"][1] = RING_X
    layout["engineering"]["outer_ports"][1]["arm_from"][0] = RING_X
    reshape_approach(layout, reshape_clinic(layout))
    write(layout, CLINIC)


if __name__ == "__main__":
    main()
