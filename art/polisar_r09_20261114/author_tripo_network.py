"""Lay out the Polisar window corridors from the published Tripo station facts."""

import json
from pathlib import Path

ART = Path(__file__).resolve().parent
PUBLISHED = ART / "layout_tripo_production.json"
NETWORK = ART / "layout_tripo_network.json"
REVISION = "polisar_tripo_network"
HEIGHT = 2.10 * 1.1632
JUNCTION_SIZE = 6.4
CONCOURSE_CENTER = 24.23205
CONCOURSE_EDGE = 27.4641
CONCOURSE_SPAN = 40.2


def shifted(rect, dz):
    return [rect[0], rect[1] + dz, rect[2], rect[3] + dz]


def move_shops(layout):
    for room in layout["rooms"]:
        name = room["id"]
        shop = layout["shop_modules"][name]
        if name in ("infantry", "armor", "engineering"):
            dz = -7.0
            shop["center"][1] += dz
            shop["door"][1] += dz
            room["rect"] = shifted(room["rect"], dz)
            room["service_anchor"][1] += dz
            if name == "infantry":
                room["title"] = shop["title"] = "WAFFEN"
        else:
            x = -26.0 if name == "supplies" else 26.0
            depth_to_door = abs(shop["door"][0] - shop["center"][0])
            shop["center"] = [x, 18.0 - depth_to_door]
            shop["door"] = [x, 18.0]
            shop["yaw"] = 0
            room["service_anchor"] = [x, 15.0]
        room["door"] = shop["door"].copy()
        room["door_side"] = "front"
        for deck in layout["decks"]:
            if deck["id"] == name:
                deck["rect"] = room["rect"].copy()
        for passage in layout["passages"]:
            if passage["id"] == "original_shop_" + name:
                passage["center"] = shop["door"].copy()
                passage.pop("cross_along_x", None)


def add_network(layout):
    modules = []

    def cross(name, x, z, width=JUNCTION_SIZE):
        item = {"id": name, "kind": "crossing", "center": [x, z], "size": [width, JUNCTION_SIZE]}
        modules.append(item)
        return x - width / 2, x + width / 2

    def corridor(name, start, end, width, length_axis, axis="z", service=False):
        if end - start < 1.65:
            return  # Adjacent module thresholds already meet over the deck.
        mid = (start + end) / 2
        length = end - start
        x, z = (mid, length_axis) if axis == "x" else (length_axis, mid)
        # Every mesh has its length along local +Z; east/west turns 90 degrees.
        asset = "service_west" if service and x < 0 else "service_east" if service else "straight"
        modules.append({"id": name, "kind": "corridor", "asset": asset, "center": [x, z],
                        "size": [width, length], "yaw": 90 if axis == "x" else 0})

    rear_z = -5.8
    rear = [cross("Waffen", -16, rear_z), cross("Ruestung", 0, rear_z), cross("Technik", 16, rear_z)]
    for index, (left, right) in enumerate(zip(rear, rear[1:])):
        corridor(f"Ladenreihe_{index + 1}", left[1], right[0], JUNCTION_SIZE, rear_z, axis="x")
    front = [cross("Anleger_01_Verwaltung", -35.75, CONCOURSE_CENTER),
             cross("Versorgung", -26, CONCOURSE_CENTER, 4.6), cross("Anleger_02", -20.5, CONCOURSE_CENTER, 4.6),
             cross("Westlicher_Zugang", -15.5, CONCOURSE_CENTER, 4.0), cross("Anleger_03_Globusraum", 0, CONCOURSE_CENTER),
             cross("Anleger_04_Weststeg", 15, CONCOURSE_CENTER, 7.0),
             cross("Anleger_05_Fracht", 25, CONCOURSE_CENTER, 7.0), cross("Klinik", 37, CONCOURSE_CENTER)]
    for index, (left, right) in enumerate(zip(front, front[1:])):
        corridor(f"Quergang_{index + 1}", left[1], right[0], JUNCTION_SIZE, CONCOURSE_CENTER, axis="x")
    for x, name, door in ((-16, "Westlicher_Fensterflur", "west"), (16, "Oestlicher_Fensterflur", "east")):
        door_x, door_z = layout["production_lobby"]["doors"][door]["center"]
        left, right = cross(name + "_Globusabzweig", x, door_z, 4.0)
        corridor(name + "_Laeden", rear_z + JUNCTION_SIZE / 2, door_z - JUNCTION_SIZE / 2, 4.0, x)
        corridor(name + "_Anleger", door_z + JUNCTION_SIZE / 2, CONCOURSE_CENTER - JUNCTION_SIZE / 2, 4.0, x)
        near = right if x < 0 else left
        corridor(name + "_Globus", min(near, door_x), max(near, door_x), 3.6, door_z, axis="x")
    corridor("Ruestung_Globusraum", rear_z + JUNCTION_SIZE / 2, layout["production_lobby"]["rect"][1], 4.3, 0)
    for x, name in ((-26, "Versorgungsteg"), (26, "Frachtsteg")):
        corridor(name, 18, CONCOURSE_CENTER - JUNCTION_SIZE / 2, 4.5, x)
        layout["decks"].append({"id": name, "kind": "bridge", "rect": [x - 2.25, 18, x + 2.25, 21.1]})
    for name in ("administration_corridor", "medical_corridor"):
        x0, z0, x1, z1 = next(deck["rect"] for deck in layout["decks"] if deck["id"] == name)
        corridor(name, z0, z1, x1 - x0, (x0 + x1) / 2, service=True)
    for x, number in ((14, "06"), (24, "07")):
        deck = next(deck["rect"] for deck in layout["decks"] if deck["id"] == f"small_connector{x}")
        corridor("Anleger_" + number, deck[1], deck[3], deck[2] - deck[0], x)
    layout["network_modules"] = modules
    # Skin between the round lobby and its straight connector walls stays as
    # structural decking. The raster excludes enclosed, unconnected slivers
    # of this skin while leaving every actual doorway and junction on deck.
    hub = next(deck["rect"] for deck in layout["decks"] if deck["id"] == "hub")
    layout["network_enclosed_deck"] = [[-14, hub[1], 14, CONCOURSE_CENTER - JUNCTION_SIZE / 2]]


def trim_concourse(layout):
    concourse = next(deck for deck in layout["decks"] if deck["id"] == "concourse")
    concourse["rect"] = [-CONCOURSE_SPAN, 21, CONCOURSE_SPAN, CONCOURSE_EDGE]
    layout["sectors"][0]["concourse"] = concourse["rect"]
    layout["decks"].append({"id": "rear_crossings", "kind": "bridge", "rect": [-19.2, -9, 19.2, -2]})
    layout["walls"] = [wall for wall in layout["walls"] if wall["room"] not in ("lobby_entry_", "lobby_entry_return",
                        "administration_entrance", "medical_entrance", "concourse_end")]
    for wall in layout["walls"]:
        if wall["room"] == "pad_access_":
            wall["rect"][0] = max(-CONCOURSE_SPAN, wall["rect"][0])
            wall["rect"][2] = min(CONCOURSE_SPAN, wall["rect"][2])
    positions = [(-37, 5.2, "administration_corridor_entry"), (-26, 4.1, "supplies_link"),
                 (-16, 3.4, "west_link"), (0, 3.0, "lobby_entry_0"), (16, 3.4, "east_link"),
                 (26, 4.1, "freight_link"), (37, 5.2, "medical_corridor_entry")]
    identifiers = {item[2] for item in positions}
    layout["passages"] = [entry for entry in layout["passages"] if entry["id"] not in identifiers]
    previous = -CONCOURSE_SPAN
    for x, width, name in positions:
        lo, hi = x - width / 2, x + width / 2
        if lo > previous:
            layout["walls"].append({"rect": [previous, 20.86, lo, 21.14], "height": 1.0, "window": True,
                                    "room": "network_concourse_rear"})
        previous = hi
        layout["passages"].append({"id": name, "width": width, "center": [x, 21], "clear_height": HEIGHT,
                                   "status": "open_geometry", "wall_group": "network_concourse_rear"})
    if previous < CONCOURSE_SPAN:
        layout["walls"].append({"rect": [previous, 20.86, CONCOURSE_SPAN, 21.14], "height": 1.0, "window": True,
                                "room": "network_concourse_rear"})
    for x in (-CONCOURSE_SPAN, CONCOURSE_SPAN):
        layout["walls"].append({"rect": [x-.14, 21, x+.14, CONCOURSE_EDGE], "height": 1.0, "window": True,
                                "room": "concourse_end"})


def write(layout, path=NETWORK):
    path.write_text(json.dumps(layout, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


def main():
    layout = json.loads(PUBLISHED.read_text(encoding="utf-8"))
    layout["revision"] = REVISION
    move_shops(layout)
    trim_concourse(layout)
    add_network(layout)
    write(layout)
    print(f"POLISAR_TRIPO_NETWORK_AUTHORED {len(layout['network_modules'])} connectors")


if __name__ == "__main__":
    main()
