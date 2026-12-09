"""Bake Luma Bay vessels and refresh their catalog. Run python -B tools/vessels/bake.py [ID ...]."""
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

DEST = ROOT / "assets" / "vessels"
LIBRARY = ROOT / "scripts" / "vessels" / "vessel_library.gd"


def vector3(value):
    return len(value) == 3 and all(math.isfinite(x) for x in value)


def bake(model_id):
    if not re.fullmatch(r"[a-z0-9_]+", model_id):
        raise ValueError(f"Invalid vessel ID {model_id!r}")
    design = runpy.run_path(str(HERE / "designs" / f"{model_id}.py"))
    if design["CATEGORY"] not in ("Катера", "Яхты") or not design["TITLE"].strip():
        raise ValueError(f"Missing vessel title or category in {model_id}")
    boxes = design["COLLIDERS"]
    if not boxes or any(not vector3(c) or not vector3(s) or min(s) <= 0 or not math.isfinite(yaw)
                        for c, s, yaw in boxes):
        raise ValueError(f"Invalid hull or deck collision box in {model_id}")
    probe = design["DECK_PROBE"]
    eye, target = design["DETAIL_VIEW"]
    if not vector3(probe) or not vector3(eye) or not vector3(target) or math.dist(eye, target) < .01:
        raise ValueError(f"Invalid deck probe or detail camera in {model_id}")

    model = Model()
    design["build"](model)
    asset = ArchitectureGltf(model_id, design["TITLE"], design["CATEGORY"], model)
    asset.doc["asset"]["generator"] = "Luma Bay vessels"
    primitives = asset.doc["meshes"][0]["primitives"]
    positions = [asset.doc["accessors"][p["attributes"]["POSITION"]] for p in primitives]
    low = [min(pos["min"][i] for pos in positions) for i in range(3)]
    high = [max(pos["max"][i] for pos in positions) for i in range(3)]
    if not low[1] < 0 < high[1] or not all(a <= p <= b for a, p, b in zip(low, probe, high)):
        raise ValueError(f"Vessel must span the waterline and contain its deck probe: {model_id}")
    asset.doc["scenes"][0]["extras"].update(
        bounds=[low, high], waterline_y=0.0, colliders=boxes, deck_probe=probe, detail_view=[eye, target])
    path = DEST / f"{model_id}.glb"
    # Godot simplifies distant hulls and rigging while retaining the close-up mesh.
    embedded_textures(path, basis_universal=True, import_script="res://tools/vessels/import_vessel.gd",
                      generate_lods=True)
    replace_if_changed(path, asset.bytes())
    print(f"{model_id}: {sum(len(s.indices)//3 for s in model.surfaces.values()):,} triangles")


def write_library():
    lines = ["extends RefCounted", "", "## Generated from the vessel GLBs by tools/vessels/bake.py.",
             "const MODELS := {"]
    for path in sorted(DEST.glob("*.glb")):
        doc = read_gltf(path)
        extras = doc["scenes"][doc["scene"]]["extras"]
        row = {key: extras[key] for key in ("title", "category", "bounds")}
        row["path"] = f"res://assets/vessels/{path.name}"
        lines.append(f'\t"{extras["id"]}": ' + json.dumps(row, ensure_ascii=False) + ",")
    replace_if_changed(LIBRARY, ("\n".join(lines) + "\n}\n").encode("utf-8"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="*", help="vessel IDs, defaults to all designs")
    args = parser.parse_args()
    for design_id in args.models or sorted(path.stem for path in (HERE / "designs").glob("*.py")):
        bake(design_id)
    with library_lock(ROOT / ".godot" / "vessel-bake.lock"):
        write_library()
