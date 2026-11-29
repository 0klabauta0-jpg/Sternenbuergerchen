"""Vorschaubilder fuer die Palette des Karten-Editors (E3 S9), kopflos in Blender.

Aufruf (PowerShell, nicht verschachtelt):
  & "C:\\Program Files\\Blender Foundation\\Blender 5.1\\blender.exe" -b --factory-startup -P tools\\render_editor_vorschau.py -- --repo C:\\dev\\SternenBuergerchen-worktrees\\spielrunde-basis-main --out Assets\\curated\\editor_vorschau_20261128

Liest data/terrain_tile_catalog.json und data/terrain_3d_asset_mapping.json (nur lesen). Gerendert werden sichtbare Eintraege OHNE
texture_path, deren Modell .glb oder .gltf ist. Eintraege ohne eigenes Modell, die laut Ersatzliste ein fremdes Modell zeigen,
nehmen dieses. Uebersprungen werden Modelle anderer Art (.tscn) und Eintraege ohne Modell; der Bericht nennt sie.
Ausgabe: <out>/<type_id>.png, 256 x 256, transparenter Hintergrund, Blick schraeg von oben (Azimut 45, Hoehe 35 Grad).
Neue Katalogeintraege: Skript erneut laufen lassen und die PNG einchecken.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Euler, Vector

SIZE = 256
SAMPLES = 32
AZIMUTH_DEG = 45.0
ELEVATION_DEG = 35.0
MARGIN = 1.12
# Eintraege ohne eigenes Modell, die das Modell eines anderen zeigen (terrain_surface_visual_theme_catalog.json).
SUBSTITUTES = {
    "nature_ground_sand_dirt": "nature_ground_dirt",
    "nature_ground_rock_dirt": "nature_ground_dirt",
}
SKIP_NO_MODEL = {"resource_wreck_solid", "glut_bridge_deck"}


def parse_args():
    argv = sys.argv
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    result = {"repo": os.getcwd(), "out": "Assets/curated/editor_vorschau_20261128"}
    for index in range(0, len(args) - 1, 2):
        if args[index] == "--repo":
            result["repo"] = args[index + 1]
        elif args[index] == "--out":
            result["out"] = args[index + 1]
    return result


def res_to_path(repo, res_path):
    return os.path.join(repo, res_path.replace("res://", "").replace("/", os.sep))


def collect_jobs(repo):
    with open(os.path.join(repo, "data", "terrain_tile_catalog.json"), encoding="utf-8") as handle:
        catalog = json.load(handle)
    with open(os.path.join(repo, "data", "terrain_3d_asset_mapping.json"), encoding="utf-8") as handle:
        models = json.load(handle).get("models", {})
    jobs = []
    skipped = []
    for entry in catalog.get("tile_types", []):
        type_id = entry.get("type_id", "")
        if not entry.get("palette_visible", True) or type_id == "frontier_scene_solid":
            continue
        if entry.get("texture_path"):
            continue
        source_id = SUBSTITUTES.get(type_id, type_id)
        model = models.get(source_id)
        if type_id in SKIP_NO_MODEL or model is None:
            skipped.append((type_id, "kein Modell (gezeichnetes Symbol bleibt)"))
            continue
        model_path = str(model.get("model_path", ""))
        if not (model_path.endswith(".glb") or model_path.endswith(".gltf")):
            skipped.append((type_id, "Modellart nicht unterstuetzt: %s" % model_path))
            continue
        jobs.append((type_id, res_to_path(repo, model_path)))
    return jobs, skipped


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = False
    scene.cycles.device = "CPU"
    scene.render.resolution_x = SIZE
    scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    if background is not None:
        background.inputs[0].default_value = (0.62, 0.64, 0.70, 1.0)
        background.inputs[1].default_value = 0.9
    scene.world = world
    return scene


def mesh_bounds(scene):
    corners = []
    for obj in scene.objects:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            corners.append(obj.matrix_world @ Vector(corner))
    return corners


def render_one(type_id, model_file, out_dir):
    scene = reset_scene()
    bpy.ops.import_scene.gltf(filepath=model_file)
    corners = mesh_bounds(scene)
    if not corners:
        return False, "Modell enthaelt keine Netze"
    low = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
    high = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
    center = (low + high) * 0.5
    radius = max((high - low).length * 0.5, 0.01)
    azimuth = math.radians(AZIMUTH_DEG)
    elevation = math.radians(ELEVATION_DEG)
    direction = Vector((
        math.cos(elevation) * math.sin(azimuth),
        -math.cos(elevation) * math.cos(azimuth),
        math.sin(elevation),
    ))
    camera_data = bpy.data.cameras.new("Kamera")
    camera_data.type = "ORTHO"
    camera = bpy.data.objects.new("Kamera", camera_data)
    scene.collection.objects.link(camera)
    camera.location = center + direction * (radius * 4.0 + 1.0)
    camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    bpy.context.view_layer.update()
    inverse = camera.matrix_world.inverted()
    extent = 0.0
    for corner in corners:
        local = inverse @ corner
        extent = max(extent, abs(local.x), abs(local.y))
    camera_data.ortho_scale = max(extent * 2.0 * MARGIN, 0.05)
    camera_data.clip_start = 0.01
    camera_data.clip_end = radius * 10.0 + 10.0
    sun_data = bpy.data.lights.new("Sonne", "SUN")
    sun_data.energy = 3.2
    sun = bpy.data.objects.new("Sonne", sun_data)
    scene.collection.objects.link(sun)
    sun.rotation_euler = Euler((math.radians(52.0), math.radians(8.0), math.radians(-35.0)), "XYZ")
    scene.render.filepath = os.path.join(out_dir, "%s.png" % type_id)
    bpy.ops.render.render(write_still=True)
    return True, "ok"


def main():
    options = parse_args()
    repo = options["repo"]
    out_dir = options["out"] if os.path.isabs(options["out"]) else os.path.join(repo, options["out"])
    os.makedirs(out_dir, exist_ok=True)
    jobs, skipped = collect_jobs(repo)
    print("VORSCHAU Auftraege: %d, uebersprungen: %d" % (len(jobs), len(skipped)))
    failed = []
    done = 0
    for type_id, model_file in jobs:
        try:
            ok, message = render_one(type_id, model_file, out_dir)
        except Exception as error:  # Ein Modell, das nicht laedt, wird gemeldet und nicht umgangen.
            ok, message = False, "Fehler: %s" % error
        if ok:
            done += 1
            print("VORSCHAU ok: %s" % type_id)
        else:
            failed.append((type_id, message))
            print("VORSCHAU FEHLER: %s: %s" % (type_id, message))
    for type_id, reason in skipped:
        print("VORSCHAU uebersprungen: %s: %s" % (type_id, reason))
    print("VORSCHAU Bericht: %d gerendert, %d Fehler, %d uebersprungen" % (done, len(failed), len(skipped)))


main()
