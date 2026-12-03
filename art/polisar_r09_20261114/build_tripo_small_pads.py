"""Build the clinic layout's Pads node using its existing facts and original Tripo decks."""

import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
from zipfile import ZipFile

import bpy
from mathutils import Matrix, Vector


ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
ARCHIVE = ART / "source" / "spacepad_tripo_original.zip"
OUTPUT = ROOT / "Assets/curated/polisar_r09_20261114/polisar_pads_tripo.glb"
PARTS = (1, 15, 17, 18, 19, 20, 26, 30, 31, 32, 35, 36, 38, 39, 40, 72, 82, 83, 89, 92, 93, 95)
SURFACE_Z = 0.06396452  # original white landing-circle plane


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def world_bounds(objects):
    points = [obj.matrix_world @ Vector(corner) for obj in objects for corner in obj.bound_box]
    return tuple(Vector(get(point[axis] for point in points) for axis in range(3)) for get in (min, max))


def extract_source(directory):
    with ZipFile(ARCHIVE) as archive:
        for name in archive.namelist():
            path = Path(name)
            if name != "SpacePad.fbx" and (path.parent != Path("SpacePad.fbm") or path.suffix != ".jpg"):
                raise ValueError(f"Unexpected source archive member {name}")
            archive.extract(name, directory)
    return directory / "SpacePad.fbx"


def build_deck(deck_top, size):
    wanted = {f"tripo_part_{index}" for index in PARTS}
    sources = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name in wanted]
    if {obj.name for obj in sources} != wanted:
        raise ValueError("The SpacePad source parts do not match the reviewed platform")
    low, high = world_bounds(sources)
    origin = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, SURFACE_Z))
    dimensions = high - low
    width_scale = size[0] / dimensions.x
    scale = Matrix.Diagonal((width_scale, size[1] / dimensions.y, width_scale, 1.0))
    normalized = Matrix.Translation((0, 0, deck_top)) @ scale @ Matrix.Translation(-origin)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in sources:
        transform = normalized @ obj.matrix_world
        obj.parent = None
        obj.matrix_world = Matrix.Identity(4)
        obj.data = obj.data.copy()
        obj.data.transform(transform)
        obj.select_set(True)
    deck = bpy.data.objects["tripo_part_1"]
    bpy.context.view_layer.objects.active = deck
    bpy.ops.object.join()
    deck.data.name = "Tripo_SpacePad_Deck"
    for face in deck.data.polygons:
        # Keep the original material assignment, smoothing and UVs.
        if face.area < 1e-10:
            raise ValueError("The selected original platform contains a collapsed polygon")
    return deck


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.environ.update(SB_POLISA_FIELD_SCALE="1", SB_POLISA_ADMINISTRATION="1", SB_POLISA_CLINIC="1")
    sys.path.insert(0, str(ART))
    import build_station as station

    small = [pad for pad in station.L["pads"] if pad["class"] == "S"]
    if [pad["number"] for pad in small] != ["04", "05", "06", "07"] or any(pad["size"] != [8.0, 6.0] for pad in small):
        raise ValueError("The clinic S layout has changed and needs a new review")
    station.L["pads"] = [pad for pad in station.L["pads"] if pad["class"] != "S"]
    medium_large, retained_triangles = station.build_pads().finish()
    medium_large.name = "Polisar_M_L_Connectors"
    with tempfile.TemporaryDirectory(prefix="polisar_spacepad_") as staging:
        source = extract_source(Path(staging))
        source_hash = sha(source)
        bpy.ops.import_scene.fbx(filepath=str(source))
        deck = build_deck(station.DECK_TOP, small[0]["size"])
        deck.data.calc_loop_triangles()
        deck_triangles = len(deck.data.loop_triangles)
        stations = []
        for index, pad in enumerate(small):
            obj = deck if index == 0 else deck.copy()
            if index != 0:
                bpy.context.collection.objects.link(obj)
            obj.name = "Tripo_" + pad["id"]
            obj.location = (pad["center"][0], -pad["center"][1], 0)
            stations.append(obj)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in [medium_large, *stations]:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)

    manifest = {
        "source_fbx_sha256": source_hash,
        "source_archive_sha256": sha(ARCHIVE),
        "clinic_layout_sha256": sha(station.SOURCE),
        "glb_sha256": sha(OUTPUT),
        "blender_version": bpy.app.version_string,
        "source_deck_parts": list(PARTS),
        "deck_triangles": deck_triangles,
        "deck_materials": len(deck.data.materials),
        "retained_m_l_and_connector_triangles": retained_triangles,
        "deck_plane": station.DECK_TOP,
        "pads": small,
    }
    (ART / "model_tripo_small_pads_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(manifest))


if __name__ == "__main__":
    main()
