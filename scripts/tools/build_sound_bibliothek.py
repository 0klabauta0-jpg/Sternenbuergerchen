"""Baut die lokale Datenliste fuer docs/reports/sound_bibliothek.html.

Durchsucht nur ausgewaehlte Ordner (Bilder, Dokumente, Downloads, Projekt-Audio), misst jede Datei
(Laenge, Lautheit, Helligkeit) und schreibt docs/reports/sound_bibliothek/daten.local.js.
Die Datei enthaelt lokale Pfade und ist per .gitignore ausgeschlossen.

Aufruf (aus dem Projektordner):  python -I scripts/tools/build_sound_bibliothek.py
Braucht ffmpeg im PATH und numpy.
"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np

HOME = os.path.expanduser("~")
PROJECT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(PROJECT, "docs", "reports", "sound_bibliothek", "daten.local.js")
EXT = (".ogg", ".wav", ".mp3", ".flac")
SR = 22050

KENNEY = os.path.join(HOME, "Pictures", "Kenney Game Assets All-in-1 3.4.0")
# (Sammlung, Wurzel, Lizenzhinweis, nur_unterordner_mit)
QUELLEN = [
    ("Im Spiel (Projekt)", os.path.join(PROJECT, "Assets", "used", "audio"), "CC0 (Kenney), bereits im Projekt", None),
    ("Kenney Audio", os.path.join(KENNEY, "Audio"), "CC0", None),
    ("Kenney Desert Shooter", os.path.join(KENNEY, "2D assets", "Desert Shooter Pack", "Sounds"), "CC0", None),
    ("KERCOM (Download)", os.path.join(HOME, "Downloads", "KERCOM-1.0.3.0"), "Lizenz unklar, nur zum Anhoeren", None),
    ("Eigene Funksprueche (Codex)", os.path.join(HOME, "Documents", "Codex"), "eigene Aufnahmen/Erzeugnisse, Herkunft pruefen", None),
]


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-t", "30", "-f", "f32le", "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def measure(path):
    try:
        x = decode(path)
    except Exception:
        x = np.zeros(0, dtype=np.float32)
    if len(x) < 32:
        return {"laenge_s": 0, "rms_dbfs": None, "spitze_dbfs": None, "hell": None, "stille_vorn_ms": None}
    peak = float(np.max(np.abs(x)))
    above = np.nonzero(np.abs(x) > peak * 0.05)[0]
    core = x[above[0]:above[-1] + 1]
    rms = float(np.sqrt(np.mean(core ** 2)))
    seg = core[: SR * 5]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    freqs = np.fft.rfftfreq(len(seg), 1 / SR)
    total = spec.sum() or 1.0
    return {
        "laenge_s": round(len(x) / SR, 2),
        "rms_dbfs": round(20 * np.log10(max(rms, 1e-9)), 1),
        "spitze_dbfs": round(20 * np.log10(max(peak, 1e-9)), 1),
        "hell": round(float(spec[freqs > 4000].sum() / total), 2),
        "stille_vorn_ms": round(above[0] / SR * 1000),
    }


def collect():
    files = []
    seen = set()
    for sammlung, root, lizenz, _ in QUELLEN:
        if not os.path.isdir(root):
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in (".godot", ".git", "node_modules")]
            for name in sorted(filenames):
                if not name.lower().endswith(EXT):
                    continue
                full = os.path.join(dirpath, name)
                key = (sammlung, os.path.getsize(full), name.lower())
                if key in seen:
                    continue  # gleiche Datei mehrfach (z. B. Kopien in Codex-Ordnern)
                seen.add(key)
                rel_dir = os.path.relpath(dirpath, root).replace("\\", "/")
                ordner = rel_dir.replace("/Audio", "").replace("Audio/", "") if rel_dir != "." else ""
                files.append({"sammlung": sammlung, "ordner": ordner, "name": name, "lizenz": lizenz,
                              "url": "file:///" + full.replace("\\", "/")})
    return files


def main():
    files = collect()
    print(f"{len(files)} Dateien, messe ...")
    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(lambda f: measure(f["url"][len("file:///"):]), files))
    for f, m in zip(files, results):
        f.update(m)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write("window.SOUND_BIBLIOTHEK = " + json.dumps({"dateien": files}, ensure_ascii=False) + ";\n")
    print("geschrieben:", OUT)


if __name__ == "__main__":
    sys.exit(main())
