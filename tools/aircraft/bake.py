"""Bake original aircraft with parked landing gear and independently pivoted parts."""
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
from vehicle_motion import bake_motion

DEST = ROOT / "assets" / "aircraft"
LIBRARY = ROOT / "scripts" / "aircraft" / "aircraft_library.gd"


def vector(value):
    return len(value) == 3 and all(math.isfinite(x) for x in value)


def valid_collider(box):
    """A local box has a center, size, yaw and optional roll for sloping surfaces."""
    if len(box) not in (3, 4):
        return False
    center, size, *angles = box
    return vector(center) and vector(size) and min(size) > 0 and all(map(math.isfinite, angles))


class Aircraft(Model):
    def __init__(self):
        super().__init__()
        self.parts = {}
        self.instances = {}

    def part(self, name, pivot):
        """Author vertices in aircraft coordinates. Export around the real hinge or hub."""
        pivot = tuple(pivot)
        if not name or name == "Airframe" or name in self.instances or not vector(pivot):
            raise ValueError(f"Invalid part {name!r} at {pivot}")
        if name in self.parts:
            previous, part = self.parts[name]
            if previous != pivot:
                raise ValueError(f"Conflicting pivots for {name}")
            return part
        part = Model()
        part.materials = self.materials
        part.lettering = self.lettering
        part.cutouts = self.cutouts
        part.two_sided = self.two_sided
        self.parts[name] = pivot, part
        return part

    def instance(self, name, source, pivot):
        """Place another copy of a named part using the original mesh and orientation."""
        if not name or name == "Airframe" or name in self.parts or name in self.instances:
            raise ValueError(f"Duplicate or empty instance name {name!r}")
        if source not in self.parts or not vector(pivot):
            raise ValueError(f"Invalid mesh or pivot for instance {name}")
        self.instances[name] = source, tuple(pivot)


def assemble(model_id, design, model):
    asset = ArchitectureGltf(model_id, design["TITLE"], design["CATEGORY"], model)
    asset.doc["asset"]["generator"] = "Luma Bay aircraft"
    root = asset.doc["nodes"][0]
    children = [asset.node("Airframe", mesh=root.pop("mesh"))]
    mesh_ids = {}
    for name, (pivot, part) in model.parts.items():
        mesh_ids[name] = asset.add_mesh(name, part, pivot)
        children.append(asset.node(name, mesh=mesh_ids[name], translation=pivot))
    for name, (source, pivot) in model.instances.items():
        children.append(asset.node(name, mesh=mesh_ids[source], translation=pivot))
    root["children"] = children

    low, high = [math.inf] * 3, [-math.inf] * 3
    for index in children:
        node = asset.doc["nodes"][index]
        shift = node.get("translation", (0, 0, 0))
        for surface in asset.doc["meshes"][node["mesh"]]["primitives"]:
            pos = asset.doc["accessors"][surface["attributes"]["POSITION"]]
            for axis in range(3):
                low[axis] = min(low[axis], pos["min"][axis] + shift[axis])
                high[axis] = max(high[axis], pos["max"][axis] + shift[axis])
    if abs(low[1]) > .025:
        raise ValueError(f"{model_id} landing gear must meet the ground at Y=0, got {low[1]}")
    extras = asset.doc["scenes"][0]["extras"]
    extras.update(bounds=[low, high], role=design["ROLE"], seats=design["SEATS"], ground_contacts=design["GROUND_CONTACTS"],
                  colliders=design["COLLIDERS"], detail_view=design["DETAIL_VIEW"])
    if "SEARCHLIGHT" in design:
        origin, direction = design["SEARCHLIGHT"]
        if "SearchLight" not in model.parts or not vector(origin) or not vector(direction) or math.hypot(*direction) < .001:
            raise ValueError(f"Invalid searchlight mount on {model_id}")
        extras["searchlight"] = [origin, direction]
    bake_motion(asset, design)
    return asset


def bake(model_id):
    if not re.fullmatch(r"[a-z0-9_]+", model_id):
        raise ValueError(f"Invalid design ID {model_id!r}")
    design = runpy.run_path(str(HERE / "designs" / f"{model_id}.py"))
    if design["CATEGORY"] not in ("Вертолёты", "Самолёты") or not design["TITLE"].strip() or not design["ROLE"].strip():
        raise ValueError(f"Invalid aircraft name or category for {model_id}")
    if not isinstance(design["SEATS"], int) or design["SEATS"] < 1:
        raise ValueError(f"Invalid seat count for {model_id}")
    contacts = design["GROUND_CONTACTS"]
    boxes = design["COLLIDERS"]
    eye, target = design["DETAIL_VIEW"]
    if len(contacts) < 3 or any(not vector(p) or abs(p[1]) > .025 for p in contacts):
        raise ValueError(f"Invalid ground contacts for {model_id}")
    if not boxes or not all(map(valid_collider, boxes)):
        raise ValueError(f"Invalid collision shapes for {model_id}")
    if not vector(eye) or not vector(target) or math.dist(eye, target) < .02:
        raise ValueError(f"Invalid cockpit camera for {model_id}")
    model = Aircraft()
    design["build"](model)
    asset = assemble(model_id, design, model)
    path = DEST / f"{model_id}.glb"
    embedded_textures(path, basis_universal=True, import_script="res://tools/aircraft/import_aircraft.gd",
                      generate_lods=True)
    replace_if_changed(path, asset.bytes())
    triangles = 0
    for node in asset.doc["nodes"]:
        if "mesh" in node:
            for surface in asset.doc["meshes"][node["mesh"]]["primitives"]:
                triangles += asset.doc["accessors"][surface["indices"]]["count"] // 3
    print(f"{model_id}: {triangles:,} triangles on the assembled aircraft")


def write_library():
    rows = ["extends RefCounted", "", "## Generated from the aircraft GLBs by tools/aircraft/bake.py.",
            "const MODELS := {"]
    for path in sorted(DEST.glob("*.glb")):
        data = read_gltf(path)
        entry = data["scenes"][data["scene"]]["extras"]
        row = {key: entry[key] for key in ("title", "role", "category", "bounds", "seats")}
        row["path"] = f"res://assets/aircraft/{path.name}"
        rows.append(f'\t"{entry["id"]}": ' + json.dumps(row, ensure_ascii=False) + ",")
    replace_if_changed(LIBRARY, ("\n".join(rows) + "\n}\n").encode("utf-8"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="*", help="aircraft IDs, defaults to all designs")
    args = parser.parse_args()
    for model_id in args.models or sorted(p.stem for p in (HERE / "designs").glob("*.py")):
        bake(model_id)
    with library_lock(ROOT / ".godot" / "aircraft-bake.lock"):
        write_library()
