"""Polisa-Laeden als einzelne Editor-Bausteine (Editor S5, 01.12.2026).

Baut die Innenstruktur der Station mit derselben Funktion wie das Stationsmodell
(art/polisar_r09_20261114/build_station.py, build_structure: Deck, Waende, Tueren,
Schilderbalken, Moebel) und schneidet je Laden den Raum aus layout.json heraus:
Raumrechteck plus 0,3 Rand (damit die Aussenwaende auf der Raumkante ganz drin sind),
Hoehe ab Unterkante der Deckplatte (der Druckkoerper darunter bleibt weg).
Jeder Laden wird um seine Raummitte zentriert und als GLB exportiert.

Einheiten wie das Stationsmodell: 1 Blender-Einheit = 1 Kartenebeneneinheit (Hexfeldabstand),
Achsen layout (x, z, oben) -> Blender (x, -z, oben); glTF-Export Y oben -> Godot (x, oben, z).

Aufruf: blender -b --factory-startup --python art/polisa_bausteine_20261201/export_laeden.py
Schreibt Assets/curated/polisa_bausteine_20261201/laden_<id>.glb und manifest.json hier.
"""
import hashlib
import importlib.util
import json
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
STATION = ROOT / "art" / "polisar_r09_20261114" / "build_station.py"
OUT = ROOT / "Assets" / "curated" / "polisa_bausteine_20261201"
MARGIN = 0.3

spec = importlib.util.spec_from_file_location("build_station", STATION)
bs = importlib.util.module_from_spec(spec)
sys.modules["build_station"] = bs
spec.loader.exec_module(bs)


def cut(bm: bmesh.types.BMesh, co, no) -> None:
    """Behaelt die Seite, in die die Normale zeigt."""
    geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector(co), plane_no=Vector(no), clear_inner=True)


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(parents=True, exist_ok=True)
    source, _tris = bs.build_structure().finish()
    report = {"schema": "polisa_bausteine_manifest.v1", "quelle": "art/polisar_r09_20261114/build_station.py#build_structure",
              "layout_sha256": hashlib.sha256((bs.ART / "layout.json").read_bytes()).hexdigest(),
              "einheiten": "1 Einheit = 1 Kartenebeneneinheit (Hexfeldabstand), wie polisar_station.glb",
              "rand": MARGIN, "laeden": {}}
    floor = bs.DECK_TOP - 0.5 - 0.001
    for room in bs.L["rooms"]:
        x0, z0, x1, z1 = [float(v) for v in room["rect"]]
        cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        bm = bmesh.new()
        bm.from_mesh(source.data)
        # Blender-y = -layout-z
        cut(bm, (x0 - MARGIN, 0, 0), (1, 0, 0))
        cut(bm, (x1 + MARGIN, 0, 0), (-1, 0, 0))
        cut(bm, (0, -(z1 + MARGIN), 0), (0, 1, 0))
        cut(bm, (0, -(z0 - MARGIN), 0), (0, -1, 0))
        cut(bm, (0, 0, floor), (0, 0, 1))
        bmesh.ops.translate(bm, vec=Vector((-cx, cz, 0.0)), verts=bm.verts)
        mesh = bpy.data.meshes.new("laden_" + room["id"])
        bm.to_mesh(mesh)
        bm.free()
        for mat in source.data.materials:
            mesh.materials.append(mat)
        obj = bpy.data.objects.new("Laden_" + room["id"], mesh)
        bpy.context.scene.collection.objects.link(obj)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        glb = OUT / ("laden_%s.glb" % room["id"])
        bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
        xs = [v.co.x for v in mesh.vertices]
        ys = [v.co.y for v in mesh.vertices]
        zs = [v.co.z for v in mesh.vertices]
        tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
        report["laeden"][room["id"]] = {
            "titel": room["title"], "raum_rect": room["rect"], "mitte_layout": [cx, cz], "tuer_seite": room["door_side"],
            # Godot-Huelle (x, oben, z) relativ zur Raummitte; Godot z = layout z = -Blender y
            "min": [round(min(xs), 4), round(min(zs), 4), round(-max(ys), 4)],
            "max": [round(max(xs), 4), round(max(zs), 4), round(-min(ys), 4)],
            "dreiecke": tris, "glb": str(glb.relative_to(ROOT)).replace("\\", "/"),
            "sha256": hashlib.sha256(glb.read_bytes()).hexdigest()}
    (HERE / "manifest.json").write_text(json.dumps(report, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({k: {"min": v["min"], "max": v["max"], "dreiecke": v["dreiecke"]} for k, v in report["laeden"].items()}, indent=1))


main()
