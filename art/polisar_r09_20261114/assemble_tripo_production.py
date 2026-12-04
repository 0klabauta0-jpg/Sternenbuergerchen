"""Assemble the measured Tripo modules along existing Polisar deck geometry."""

import json
import math
import sys
from pathlib import Path

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
SCENES = ROOT / "scenes" / "terrain"
ASSETS = "res://Assets/curated/polisar_r09_20261114/"
MODULES = {
    "deck": "polisar_tripo_deck_tile.glb",
    "axis": "polisar_tripo_axle.glb",
    "pad": "polisar_tripo_landing_pad.glb",
    "rail": "polisar_tripo_railing.glb",
    "fitout": "polisar_tripo_service_fitout.glb",
}
NETWORK_MODULES = {
    "crossing": ASSETS + "polisar_tripo_kreuzung.glb",
    "straight": "res://Assets/curated/polisa_raeume_20261201/gang_begehbar.glb",
    "service_west": ASSETS + "polisar_tripo_verwaltungsgang.glb",
    "service_east": ASSETS + "polisar_tripo_klinikgang.glb",
}
CLINIC_FURNISHING = ASSETS + "polisar_tripo_klinik_fitout.glb"
CLINIC_MONITOR = ASSETS + "polisar_tripo_klinik_monitorwagen.glb"
CORRIDOR_LENGTHS = {"straight": 12.0, "service_west": 43.0, "service_east": 44.124}
CORRIDOR_WIDTH = 6.396


def intervals(lo, hi, max_extent):
    count = max(1, math.ceil((hi - lo) / max_extent))
    size = (hi - lo) / count
    return [(lo + (index + .5) * size, size) for index in range(count)]


def scaled(scale):
    x, y, z = scale
    return [(x, 0, 0), (0, y, 0), (0, 0, z)]


def normalize(values):
    length = math.hypot(*values)
    return tuple(value / length for value in values)


def scale(vector, factor):
    return tuple(value * factor for value in vector)


def cross(left, right):
    x, y, z = left
    a, b, c = right
    return y * c - z * b, z * a - x * c, x * b - y * a


def axis_basis(start, end, diameter):
    direction = tuple(b - a for a, b in zip(start, end))
    x = normalize(direction)
    up = (0, 0, 1) if abs(x[1]) > .99 else (0, 1, 0)
    z = normalize(cross(x, up))
    y = cross(z, x)
    return [scale(x, math.hypot(*direction) / 12), scale(y, diameter / 3.2), scale(z, diameter / 3.2)]


def assemble(layout):
    placements = []

    def place(node_name, part, center, basis):
        placements.append((node_name, part, center, basis))

    floor_index = 0

    def floor(name, rect, height):
        nonlocal floor_index
        floor_index += 1
        x0, z0, x1, z1 = rect
        for column, (x, width) in enumerate(intervals(x0, x1, 12)):
            for row, (z, length) in enumerate(intervals(z0, z1, 12)):
                # Join the beveled scan edges below the walking surface. Offset
                # neighboring pieces slightly so their overlapping rims don't flicker.
                top = height - .036 * ((column + row) % 2) - .002 * (floor_index % 4)
                basis = scaled(((width + .12) / 6, 1, (length + .12) / 6))
                place(f"Deck_{name}_{column}_{row}", "deck", (x, top, z), basis)

    decks = {deck["id"]: deck["rect"] for deck in layout["decks"] if deck["kind"] not in ("pad", "technical_zone")}
    concourse = decks["concourse"]
    for name, rect in decks.items():
        top = .02
        if name == "hub":
            rect = (*rect[:3], concourse[1])
        if name in layout["shop_modules"]:
            top = .012
        if name in ("administration_corridor", "medical_corridor"):
            # Keep the seam filler below both the original corridor floor and
            # the continuous face of the hall at the join.
            top = -.080
        if name in ("administration", "medical"):
            top = -.2
            room = layout[name]
            x, z = room["door"]
            half_width = room["door_width"] / 2
            floor(name + "_threshold", (x - half_width, z - room.get("threshold_depth", 1.2),
                                        x + half_width, rect[3]), .02)
            walking_floor = room["fitout_floor"]
            if name == "administration":
                walking_floor = (*walking_floor[:3], room["blockers"][3][1] - .02)
            floor(name + "_interior", walking_floor, .017)
        floor(name, rect, top)

    for wall_index, wall in enumerate(layout["walls"]):
        if wall["room"] in ("administration_corridor", "medical_corridor"):
            continue  # These windows are part of the Tripo corridor modules.
        x0, z0, x1, z1 = wall["rect"]
        # The rail panel is six units long in X and half a unit deep in Z.
        along_x = x1 - x0 >= z1 - z0
        for pos, (center, length) in enumerate(intervals(x0, x1, 6) if along_x else intervals(z0, z1, 6)):
            height = wall["height"]
            if along_x:
                point = (center, .012, (z0 + z1) * .5)
                basis = scaled((length / 6, height, (z1 - z0) / .5))
            else:
                point = ((x0 + x1) * .5, .012, center)
                basis = [(0, 0, length / 6), (0, height, 0), (-(x1 - x0) / .5, 0, 0)]
            place(f"Railing_{wall_index}_{pos}", "rail", point, basis)

    for pad in layout["pads"]:
        x, z = pad["center"]
        width, depth = pad["size"]
        place(f"Tripo_{pad['id']}", "pad", (x, .02, z), scaled((width / 16, 1, depth / 19)))

    engineering = layout["engineering"]
    axle_y = engineering["axle_y"]
    axle_z = engineering["axle_z"]
    axle_radius = engineering["axle_radius"]
    for index, (x, length) in enumerate(intervals(-83, 83, 12)):
        place(f"Axle_{index:02d}", "axis", (x, axle_y, axle_z), scaled((length / 12, 1, 1)))

    def mount(name, start, end, diameter):
        midpoint = tuple((a + b) * .5 for a, b in zip(start, end))
        place(name, "axis", midpoint, axis_basis(start, end, diameter))

    ring_diameter = 2 * engineering["ring_radius"]
    for index, x in enumerate(engineering["ring_x"]):
        for rise in (-1, 1):
            for depth in (-1, 1):
                endpoint = (x, axle_y + rise * .176 * ring_diameter, axle_z + depth * .190 * ring_diameter)
                mount(f"RingLink_{index}_{rise + 1}_{depth + 1}", (x, axle_y, axle_z), endpoint, 1.0)
    for index, z in enumerate(sorted({tank["center"][1] for tank in engineering["fuel_tanks"]})):
        tanks = [tank for tank in engineering["fuel_tanks"] if tank["center"][1] == z]
        x = sum(tank["center"][0] for tank in tanks) / len(tanks)
        radius = tanks[0]["radius"]
        side = 1 if z > axle_z else -1
        mount(f"TankLink_{index}", (x, axle_y - .7, axle_z + side * axle_radius * .6),
              (x, axle_y - radius - .28, z), 1.8)
    for index, x in enumerate(range(-40, 41, 10)):
        mount(f"DeckSaddle_{index}", (x - 2, -.51, axle_z), (x + 2, -.51, axle_z), .43)
    place("TripoServiceFitout", "fitout", (0, 0, 0), scaled((1, 1, 1)))
    for item in layout.get("fitout", []):
        if item["kind"] == "monitor":
            x, z = item["center"]
            place("TripoKlinikMonitorwagen", "clinic_monitor", (x, .017, z), scaled((1, 1, 1)))
    for module in layout.get("network_modules", []):
        x, z = module["center"]
        width, length = module["size"]
        if module["kind"] == "crossing":
            place("TripoKreuzung_" + module["id"], "crossing", (x, .04, z), scaled((width / 6.4, 1, length / 6.4)))
        else:
            asset = module["asset"]
            turn = math.radians(module["yaw"])
            c, s = math.cos(turn), math.sin(turn)
            basis = [scale((c, 0, -s), width / CORRIDOR_WIDTH),
                     (0, 1, 0), scale((s, 0, c), length / CORRIDOR_LENGTHS[asset])]
            place("TripoGang_" + module["id"], asset, (x, .045, z), basis)
    return placements


def resources_for(variant):
    resources = {part: ASSETS + file for part, file in MODULES.items()}
    if variant in ("tripo_network", "tripo_clinic"):
        resources.update(NETWORK_MODULES)
    if variant == "tripo_clinic":
        resources["fitout"] = CLINIC_FURNISHING
        resources["clinic_monitor"] = CLINIC_MONITOR
    return resources


def write_scene(placements, variant):
    resources = resources_for(variant)
    ids = {part: str(index + 1) for index, part in enumerate(resources)}
    lines = [f"[gd_scene load_steps={len(resources) + 1} format=3]", ""]
    for part, path in resources.items():
        if not (ROOT / path.removeprefix("res://")).is_file():
            raise FileNotFoundError(f"Missing qualified Tripo resource {path}")
        lines.append(f'[ext_resource type="PackedScene" path="{path}" id="{ids[part]}"]')
    lines += ["", '[node name="PolisarTripoAssembly" type="Node3D"]']
    for name, part, point, basis in placements:
        # Transform3D text resources serialize basis rows, while the placement
        # helpers above return local X/Y/Z columns.
        rows = [*zip(*basis), point]
        transform = ", ".join(f"{value:.8f}" for row in rows for value in row)
        lines += ["", f'[node name="{name}" parent="." instance=ExtResource("{ids[part]}")]', f"transform = Transform3D({transform})"]
    (SCENES / f"polisa_station_{variant}_assembly.tscn").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    variant = "tripo_clinic" if "--clinic" in sys.argv else "tripo_network" if "--network" in sys.argv else "tripo_production"
    layout = json.loads((ART / f"layout_{variant}_compiled.json").read_text(encoding="utf-8"))
    placements = assemble(layout)
    write_scene(placements, variant)
    print(f"POLISAR_TRIPO_ASSEMBLED {len(placements)} source-based placements")


if __name__ == "__main__":
    main()
