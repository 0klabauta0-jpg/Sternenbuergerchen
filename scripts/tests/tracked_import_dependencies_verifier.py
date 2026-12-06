"""Prüfer: Ein frischer Checkout enthält alles, was Import und Export brauchen.

Hintergrund (06.12.2026): Ein Export aus einem frischen Checkout hatte 408 fehlende
Abhängigkeiten. GLBs mit `gltf/embedded_image_handling=1` lösen ihre Texturen beim
Import heraus (`<glb>_<bild>.jpg/png`). Diese Dateien lagen nur ungetrackt im
Hauptcheckout. Dazu kamen Assets ohne getrackte `.import` (UI-Zeichen, `satellit_01.glb`).

Der Prüfer liest nur, was git kennt (`git ls-files`), und braucht weder Godot noch einen
Import-Cache. Geprüft wird alles, was der Export mitnimmt: Ordner mit `.gdignore` und die
Ausschlussmuster aus `data/export_runtime_package_contract.json` gehören nicht dazu.

A  Jede getrackte Asset-Datei, die Godot importiert, hat eine getrackte `.import`.
B  Zu jeder getrackten `.import` ist die Quelldatei getrackt.
C  Jeder `res://`-Verweis in einer getrackten `.import` (außer `.godot/`) ist getrackt.
D  GLB/GLTF mit herausgelösten Texturen (`embedded_image_handling=1`, Godot-Vorgabe):
   jede eingebettete Textur liegt als `<glb>_<bildname>.<ext>` samt `.import` in git.
E  Jede `ext_resource` in getrackten `.tscn`/`.tres` zeigt auf eine getrackte Datei.

Aufruf: python scripts/tests/tracked_import_dependencies_verifier.py [--root PFAD] [--list N]
Ausgabe: PASS/FAIL-Zeilen und `=== RESULTS: N passed, M failed ===`; Exit 1 bei FAIL.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import re
import struct
import subprocess
import sys
from pathlib import Path, PurePosixPath

# Endungen, für die Godot 4.6 im Projekt eine .import-Datei anlegt.
IMPORTED_EXTENSIONS = {
    "png", "jpg", "jpeg", "webp", "svg", "bmp", "tga", "exr", "hdr", "dds", "ktx",
    "glb", "gltf", "fbx", "obj", "blend",
    "wav", "ogg", "mp3",
    "ttf", "otf", "woff", "woff2", "pfb", "pfm",
}
SCENE_EXTENSIONS = {"glb", "gltf"}
RES_RX = re.compile(r'"(res://[^"]*)"')
EXT_RESOURCE_RX = re.compile(r'^\[ext_resource\b[^\]]*\bpath="(res://[^"]+)"', re.M)

passed = 0
failed = 0


def check(ok: bool, text: str, details: list[str], limit: int) -> None:
    global passed, failed
    if ok:
        passed += 1
        print("PASS:", text)
        return
    failed += 1
    print("FAIL:", text, f"({len(details)} Fälle)")
    for line in details[:limit]:
        print("   -", line)
    if len(details) > limit:
        print(f"   … und {len(details) - limit} weitere")


def tracked_files(root: Path) -> list[str]:
    out = subprocess.run(["git", "-C", str(root), "ls-files", "-z"], capture_output=True, check=True).stdout
    return [f for f in out.decode("utf-8").split("\0") if f]


def load_exclude_patterns(root: Path) -> list[str]:
    contract = root / "data/export_runtime_package_contract.json"
    data = json.loads(contract.read_text(encoding="utf-8"))
    return [str(p) for p in data.get("exclude_filter_patterns", [])]


def excluded_by_pattern(path: str, patterns: list[str]) -> bool:
    for pattern in patterns:
        if pattern.endswith("/**"):
            if path.startswith(pattern[:-2]):
                return True
        elif fnmatch.fnmatchcase(path, pattern):
            return True
    return False


def gdignored_dirs(files: list[str]) -> list[str]:
    return sorted(str(PurePosixPath(f).parent) + "/" for f in files if PurePosixPath(f).name == ".gdignore")


def in_dirs(path: str, dirs: list[str]) -> bool:
    return any(path.startswith(d) for d in dirs)


def extension(path: str) -> str:
    name = PurePosixPath(path).name
    return name.rsplit(".", 1)[-1].lower() if "." in name else ""


def read_text(root: Path, path: str) -> str:
    return (root / path).read_text(encoding="utf-8", errors="replace")


def gltf_json(root: Path, path: str) -> dict | None:
    data = (root / path).read_bytes()
    if path.lower().endswith(".gltf"):
        return json.loads(data.decode("utf-8", errors="replace"))
    if len(data) < 20 or data[:4] != b"glTF":
        return None
    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    if chunk_type != 0x4E4F534A:  # "JSON"
        return None
    return json.loads(data[20:20 + chunk_len].decode("utf-8", errors="replace"))


def import_param(text: str, key: str) -> str | None:
    match = re.search(rf"^{re.escape(key)}=(.*)$", text, re.M)
    return match.group(1).strip() if match else None


def extracted_image_names(doc: dict, base: str) -> list[tuple[str, list[str]]]:
    """Erwartete Dateinamen der herausgelösten Bilder: (Stamm, mögliche Endungen).

    Godot 4.6 (GLTFDocument::_parse_image_save_image) speichert eingebettete Bilder als
    `<glb-stamm>_<bildname>` mit der Endung des Originalformats; ohne Namen dient der Index.
    """
    result = []
    for index, image in enumerate(doc.get("images", [])):
        uri = image.get("uri", "")
        if uri and not uri.startswith("data:"):
            continue  # externe Bilddatei, wird über Prüfung C/E bzw. das Bild selbst erfasst
        # Wie Godot: name.get_file().get_basename().validate_filename(); ohne Namen der Index.
        name = str(image.get("name") or "").replace("\\", "/").rsplit("/", 1)[-1]
        if "." in name:
            name = name.rsplit(".", 1)[0]
        name = re.sub(r'[:/\\?*"|%<>]', "_", name) or str(index)
        mime = image.get("mimeType", "")
        if not mime and uri.startswith("data:"):
            mime = uri[5:].split(";", 1)[0]
        exts = ["jpg", "jpeg"] if "jpeg" in mime else ["png"] if "png" in mime else ["png", "jpg", "webp"]
        result.append((f"{base}_{name}", exts))
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=str(Path(__file__).resolve().parents[2]))
    parser.add_argument("--list", type=int, default=25, help="höchstens so viele Fälle je FAIL ausgeben")
    args = parser.parse_args()
    root = Path(args.root)
    sys.stdout.reconfigure(encoding="utf-8")

    files = tracked_files(root)
    tracked = set(files)
    tracked_lower = {f.lower(): f for f in files}
    ignored = gdignored_dirs(files)
    patterns = load_exclude_patterns(root)

    def exported(path: str) -> bool:
        return not in_dirs(path, ignored) and not excluded_by_pattern(path, patterns) and not path.startswith(".godot/")

    assets = [f for f in files if extension(f) in IMPORTED_EXTENSIONS and exported(f)]
    imports = [f for f in files if f.endswith(".import") and exported(f)]
    print(f"Bestand: {len(files)} getrackte Dateien, {len(assets)} importierte Assets im Export, "
          f"{len(imports)} .import, {len(ignored)} .gdignore-Ordner, {len(patterns)} Ausschlussmuster")
    check(len(assets) > 1000 and len(imports) > 1000, "Bestand plausibel (je über 1000 Assets und .import)", [], args.list)

    # A
    missing_import = [a for a in assets if a + ".import" not in tracked]
    check(not missing_import, "A: jede importierte Asset-Datei hat eine getrackte .import", missing_import, args.list)

    # B
    orphan = [i for i in imports if i[:-7] not in tracked]
    check(not orphan, "B: zu jeder getrackten .import ist die Quelldatei getrackt", orphan, args.list)

    # C
    bad_refs = []
    for imp in imports:
        for ref in RES_RX.findall(read_text(root, imp)):
            rel = ref[6:].split("::", 1)[0]
            if not rel or rel.startswith(".godot/") or rel.endswith("/"):
                continue
            if rel not in tracked:
                bad_refs.append(f"{imp} -> {rel}")
    check(not bad_refs, "C: jeder res://-Verweis einer .import ist getrackt", bad_refs, args.list)

    # D
    missing_extracted = []
    extracting = 0
    for imp in imports:
        source = imp[:-7]
        if extension(source) not in SCENE_EXTENSIONS or source not in tracked:
            continue
        text = read_text(root, imp)
        if import_param(text, "importer") not in (None, '"scene"'):
            continue
        handling = import_param(text, "gltf/embedded_image_handling") or "1"
        if handling != "1":
            continue
        try:
            doc = gltf_json(root, source)
        except (OSError, ValueError) as error:
            missing_extracted.append(f"{source}: GLB unlesbar ({error})")
            continue
        if not doc:
            continue
        folder = str(PurePosixPath(source).parent)
        folder = "" if folder == "." else folder + "/"
        base = PurePosixPath(source).stem
        names = extracted_image_names(doc, base)
        if names:
            extracting += 1
        for stem, exts in names:
            hit = next((tracked_lower.get((folder + stem + "." + e).lower()) for e in exts
                        if (folder + stem + "." + e).lower() in tracked_lower), None)
            if hit is None:
                missing_extracted.append(f"{folder}{stem}.{exts[0]}  (aus {source})")
            elif hit + ".import" not in tracked:
                missing_extracted.append(f"{hit}.import  (aus {source})")
    print(f"   GLB/GLTF mit herausgelösten Texturen: {extracting}")
    check(not missing_extracted, "D: herausgelöste GLB-Texturen samt .import sind getrackt", missing_extracted, args.list)

    # E
    bad_ext = []
    for scene in files:
        if extension(scene) not in ("tscn", "tres") or not exported(scene):
            continue
        for ref in EXT_RESOURCE_RX.findall(read_text(root, scene)):
            rel = ref[6:]
            if rel not in tracked:
                bad_ext.append(f"{scene} -> {rel}")
    check(not bad_ext, "E: jede ext_resource in .tscn/.tres zeigt auf eine getrackte Datei", bad_ext, args.list)

    print(f"=== RESULTS: {passed} passed, {failed} failed ===")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
