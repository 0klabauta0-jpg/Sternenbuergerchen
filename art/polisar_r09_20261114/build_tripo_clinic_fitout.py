"""Reassemble the original Polisar Tripo furniture in its new clinical layout."""

import json
import sys
from pathlib import Path

import bpy

ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
from author_tripo_clinic import CLINIC
from build_tripo_connections import FITOUT_SOURCES, ROOM_ASSETS, SERVICE_FLOOR_TOP, import_original_fitout

NAME = "polisar_tripo_klinik_fitout"
OUT = ROOM_ASSETS.parent / "polisar_r09_20261114"


def build():
    layout = json.loads(CLINIC.read_text(encoding="utf-8"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    templates = {}
    counts = {}
    for item in layout["fitout"]:
        kind = item["kind"]
        if kind not in FITOUT_SOURCES:
            continue
        _, _, _, height, title = FITOUT_SOURCES[kind]
        if kind not in templates:
            obj = import_original_fitout(kind)
            extents = [(min(v.co[i] for v in obj.data.vertices), max(v.co[i] for v in obj.data.vertices)) for i in range(3)]
            (left, right), (near, far), (bottom, top) = extents
            width, depth = item["size"]
            for vertex in obj.data.vertices:
                vx, vy, vz = vertex.co
                vertex.co = ((vx - (left + right) * .5) * width / (right - left),
                             (vy - (near + far) * .5) * depth / (far - near),
                             (vz - bottom) * height / (top - bottom))
            obj.data.name = f"Tripo_Original_{title}"
            obj.data.update()
            templates[kind] = obj
            counts[kind] = 0
        else:
            obj = templates[kind].copy()
            bpy.context.collection.objects.link(obj)
        counts[kind] += 1
        obj.name = f"Tripo_{title}_{counts[kind]}"
        x, z = item["center"]
        obj.location = (x, -z, SERVICE_FLOOR_TOP)
    if counts != {"terminal": 2, "bed": 5, "cabinet": 3}:
        raise ValueError(f"Unexpected furnished clinic: {counts}")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "blender" / f"{NAME}.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{NAME}.glb"), export_format="GLB", export_yup=True, export_apply=True)


if __name__ == "__main__":
    build()
