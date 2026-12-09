"""Export original street furniture to portable GLB and refresh the Godot catalog."""
import argparse
import json
import math
from pathlib import Path
import re
import runpy
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent))
from architecture.bake import ArchitectureGltf
from architecture.geometry import Model
from gltf_binary import embedded_textures, library_lock, read_gltf, replace_if_changed

DEST = ROOT / "assets" / "streetscape"
LIBRARY = ROOT / "scripts" / "streetscape" / "street_library.gd"


def bake(model_id):
    if not re.fullmatch(r"[a-z0-9_]+", model_id):
        raise ValueError(f"Invalid design id {model_id!r}")
    design = runpy.run_path(str(HERE / "designs" / f"{model_id}.py"))
    model = Model()
    design["build"](model)
    asset = ArchitectureGltf(model_id, design["TITLE"], design["CATEGORY"], model)
    asset.doc["asset"]["generator"] = "Luma Bay streetscape"
    if design.get("LIGHTS"):
        extension = "KHR_lights_punctual"
        lights = []
        asset.doc.setdefault("extensionsUsed", []).append(extension)
        asset.doc.setdefault("extensions", {})[extension] = {"lights": lights}
        root = asset.doc["nodes"][asset.doc["scenes"][0]["nodes"][0]]
        for node, light in design["LIGHTS"]:
            index = len(lights)
            lights.append(light)
            child = asset.node(**node, extensions={extension: {"light": index}})
            root.setdefault("children", []).append(child)
    extras = asset.doc["scenes"][0]["extras"]
    for center, size, yaw in design["COLLIDERS"]:
        if (len(center) != 3 or len(size) != 3 or min(size) <= 0
                or not all(math.isfinite(v) for v in (*center, *size, yaw))):
            raise ValueError(f"Invalid collision box in {model_id}")
    extras["colliders"] = design["COLLIDERS"]
    if "SNAP_X" in design:
        step = design["SNAP_X"]
        if not math.isfinite(step) or step <= 0:
            raise ValueError(f"Invalid modular step in {model_id}")
        extras["snap_x"] = step
    bounds = [a for a in asset.doc["accessors"] if "min" in a]
    if abs(min(a["min"][1] for a in bounds)) > .025:
        raise ValueError(f"Origin must be on the ground in {model_id}")
    path = DEST / f"{model_id}.glb"
    embedded_textures(path, basis_universal=True, import_script="res://tools/streetscape/import_prop.gd")
    replace_if_changed(path, asset.bytes())
    print(f"{model_id}: {sum(len(s.indices)//3 for s in model.surfaces.values())} triangles")


def write_library():
    lines = ["extends RefCounted", "", "## Generated from the street furniture GLBs by tools/streetscape/bake.py.",
             "const MODELS := {"]
    for path in sorted(DEST.glob("*.glb")):
        doc = read_gltf(path)
        row = dict(doc["scenes"][doc["scene"]]["extras"])
        row["collision_boxes"] = len(row.pop("colliders"))
        model_id = row.pop("id")
        lines.append(f'\t"{model_id}": ' + json.dumps(row, ensure_ascii=False) + ",")
    replace_if_changed(LIBRARY, ("\n".join(lines) + "\n}\n").encode("utf-8"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="*", help="model IDs, defaults to all published designs")
    args = parser.parse_args()
    with library_lock(ROOT / ".godot" / "street-bake.lock"):
        for model_id in args.models or sorted(path.stem for path in (HERE / "designs").glob("*.py")):
            bake(model_id)
        write_library()
