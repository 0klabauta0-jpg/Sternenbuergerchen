"""Bake the 2.10 m entrance from the closed Homepod GLB. Requires NumPy and SciPy."""
import json
import struct
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "art/tripo_models_20261124/basis_home_pod_4k_01_geschlossen.glb"
OUTPUT = ROOT / "art/homepod_massprobe/homepod_tuer_210.glb"
DTYPES = {5123: "<u2", 5125: "<u4", 5126: "<f4"}
CHANNELS = {"SCALAR": 1, "VEC3": 3}
DOOR_PARTS = {"tripo_part_" + str(i) for i in [123, 157, 175, 194, 195, 205, 206]} | {"Dach"}


def component_labels(points, faces):
    # UV seams duplicate positions in glTF. Weld only for finding connected islands.
    unique, inverse = np.unique(points.round(6), axis=0, return_inverse=True)
    triangles = inverse[faces]
    a = triangles.ravel()
    b = np.roll(triangles, -1, axis=1).ravel()
    edges = coo_matrix((np.ones(len(a)), (a, b)), shape=(len(unique), len(unique)))
    _, labels = connected_components(edges, directed=False)
    return labels[inverse]


def bake():
    source = SOURCE.read_bytes()
    size = struct.unpack_from("<I", source, 12)[0]
    doc = json.loads(source[20:20 + size])
    payload = bytearray(source[28 + size:])

    def accessor(index):
        acc = doc["accessors"][index]
        view = doc["bufferViews"][acc["bufferView"]]
        assert "byteStride" not in view
        return np.frombuffer(payload, dtype=DTYPES[acc["componentType"]],
                             count=acc["count"] * CHANNELS[acc["type"]],
                             offset=view.get("byteOffset", 0) + acc.get("byteOffset", 0)).reshape(acc["count"], -1)

    units_per_m = 2 / np.sqrt(3)
    model_scale = 3.4 * units_per_m / 0.2908
    target = 0.066 + 2.10 * units_per_m / model_scale
    lintel = 0.18359375  # underside of the inner frame at x=.009, z=.367
    lift = target - lintel
    changed = set()
    for node in doc["nodes"]:
        if node["name"] not in DOOR_PARTS:
            continue
        assert not any(key in node for key in ["matrix", "scale", "rotation"])
        translation = np.asarray(node.get("translation", [0, 0, 0]))
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            index = prim["attributes"]["POSITION"]
            pos = accessor(index)
            faces = accessor(prim["indices"]).reshape(-1, 3)
            world = pos + translation
            labels = component_labels(world, faces)
            for label in np.unique(labels):
                mask = labels == label
                points = world[mask]
                low, high = points.min(axis=0), points.max(axis=0)
                # Isolate the projecting vestibule, its jambs, lamp, handles and canopy.
                # The stair ends at y=.052. The main roof runs outside this X interval.
                if not (-.095 < low[0] and high[0] < .11 and low[2] > .29
                        and high[2] > .34 and high[1] > .075):
                    continue
                y = points[:, 1]
                weight = np.interp(y, [.066, .098, .126, .175], [0, .38, .38, 1])
                pos[mask, 1] += weight * lift
                changed.add(node["name"])
            doc["accessors"][index]["min"] = pos.min(axis=0).tolist()
            doc["accessors"][index]["max"] = pos.max(axis=0).tolist()
    assert changed == DOOR_PARTS, changed
    metadata = json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    metadata += b" " * (-len(metadata) % 4)
    output = struct.pack("<4sII", b"glTF", 2, 28 + len(metadata) + len(payload))
    output += struct.pack("<I4s", len(metadata), b"JSON") + metadata
    output += struct.pack("<I4s", len(payload), b"BIN\0") + payload
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_bytes(output)


if __name__ == "__main__":
    bake()
