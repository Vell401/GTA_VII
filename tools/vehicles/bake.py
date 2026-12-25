"""Bake original vehicle designs to portable glTF 2.0. Usage: python tools/vehicles/bake.py [id ...]"""
import argparse
from itertools import chain
import json
import math
from pathlib import Path
import re
import runpy
import struct
import sys
import zlib

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from gltf_binary import (BinaryGltf, embedded_textures, library_lock, linear_color,
                         pack_values, read_gltf, replace_if_changed, rgb_bytes)
from fittings import build_fittings, build_wheel
from geometry import Geometry, add, build_body, dot, mul, sub, unit, wheel_travel
from vehicle_motion import bake_motion


ROOT = Path(__file__).resolve().parents[2]
DESIGNS = Path(__file__).resolve().parent / "designs"
DEST = ROOT / "assets" / "vehicles"
LIBRARY = ROOT / "scripts" / "vehicles" / "vehicle_library.gd"

# Stable shader slots; the same roughness, metalness and light colour work in
# ordinary glTF viewers via a 32-texel PBR lookup. Trim uses one draw surface.
#                         slot   sRGB       metal  rough   emissive (sRGB)
FINISHES = {
    "paint":             (0,  "#ffffff",  .39, .25, "#000000"),
    "dark":              (1,  "#252b32",  .12, .46, "#000000"),
    "rubber":            (2,  "#26292c",  .01, .79, "#000000"),
    "metal":             (3,  "#a7adb3",  .84, .34, "#000000"),
    "chrome":            (4,  "#d5dbe0",  .94, .16, "#000000"),
    "carbon":            (5,  "#373c43",  .33, .39, "#000000"),
    "glass":             (6,  "#8cabb7",  .07, .11, "#000000"),
    "lamp":              (7,  "#e9f4f4",  .39, .19, "#8faaa9"),
    "brake":             (8,  "#b51f33",  .26, .21, "#820c18"),
    "amber":             (9,  "#ed912a",  .24, .24, "#875321"),
    "leather":           (10, "#34373a",  .01, .65, "#000000"),
    "accent":            (11, "#d4c184",  .33, .31, "#000000"),
    "plate":             (12, "#e4e6d9",  .23, .42, "#000000"),
    "colour":            (13, "#ffffff",  .17, .42, "#000000"),
    "driver_skin":       (14, "#a07860",  .00, .61, "#000000"),
    "driver_hair":       (15, "#3b3230",  .01, .74, "#000000"),
    "driver_cloth":      (16, "#50636a",  .00, .77, "#000000"),
    "distant_glass":     (17, "#425c66",  .28, .23, "#000000"),
    "reverse_lens":      (18, "#bac2c2",  .39, .21, "#000000"),
    "caliper":           (23, "#bd7843",  .17, .42, "#000000"),
}
# Only coaches with a furnished cabin need the extra columns in the palette.
CABIN_FINISHES = {
    "oak":               (19, "#a3643e",  .02, .50, "#000000"),
    "plaid":             (20, "#bc864f",  .00, .87, "#000000"),
    "linen":             (21, "#e4d4b8",  .00, .92, "#000000"),
    "bulb":              (22, "#ffdfa3",  .03, .31, "#ffca80"),
}
KEYS = ("id", "name", "category", "length", "width", "height", "radius", "tire", "axles", "paint")

# The same three trim slots hide an unoccupied seat and stay visible on
# moving vehicles. Bake the same driver colours into both mesh levels.
DRIVER_COLOURS = {
    "driver_skin": ("#b98263", "#956349", "#704630", "#c99372", "#a46d52", "#d59e7c"),
    "driver_hair": ("#382924", "#282429", "#251f22", "#48342b", "#30282a", "#493328"),
    "driver_cloth": ("#395775", "#94705b", "#577770", "#83434a", "#596074", "#465569"),
}


def finish(name, spec, distant, finishes=FINISHES):
    if name.startswith("#"):
        slot, _, metal, rough, _ = FINISHES["colour"]
        return slot, linear_color(name), metal, rough
    if name == "driver":
        name = "driver_cloth"
    if name == "glass" and distant:
        name = "distant_glass"
    slot, hex_color, metal, rough, _ = finishes[name]
    if name in ("accent", "paint"):
        hex_color = spec.get(name, hex_color)
    elif name == "caliper":
        hex_color = spec.get("caliper", hex_color if spec["height"] < 1.40 else "dark")
        if hex_color in finishes:
            _, hex_color, metal, rough, _ = finishes[hex_color]
    elif name in DRIVER_COLOURS:
        palette = DRIVER_COLOURS[name]
        hex_color = palette[zlib.crc32(spec["id"].encode("ascii")) % len(palette)]
    return slot, linear_color(hex_color), metal, rough


def png_line(rgb):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    header = struct.pack(">2I5B", len(rgb), 1, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
            chunk(b"IDAT", zlib.compress(b"\x00" + b"".join(rgb), 9)) + chunk(b"IEND", b""))


class GLB(BinaryGltf):
    def __init__(self, spec, furnished=False):
        self.spec = spec
        self.finishes = (FINISHES | CABIN_FINISHES) if furnished else FINISHES
        self.binary = bytearray()
        self.doc = {
            "asset": {"version": "2.0", "generator": "Luma Bay coachworks"},
            "scene": 0, "scenes": [], "nodes": [], "meshes": [], "materials": [],
            "buffers": [], "bufferViews": [], "accessors": [], "images": [], "textures": [],
            "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}],
            "extensionsUsed": ["KHR_materials_clearcoat"],
        }
        self.materials()

    def texture(self, name, pixels):
        images = self.doc["images"]
        images.append({"name": name, "mimeType": "image/png", "bufferView": self.view(png_line(pixels))})
        textures = self.doc["textures"]
        textures.append({"sampler": 0, "source": len(images) - 1})
        return {"index": len(textures) - 1}

    def materials(self):
        props = [bytes((255, 120, 0))] * 32
        emit = [bytes(3)] * 32
        for slot, _, metal, rough, light in self.finishes.values():
            props[slot] = bytes((255, round(255 * rough), round(255 * metal)))
            emit[slot] = rgb_bytes(light)
        self.doc["materials"] = [
            {"name": "Paint", "pbrMetallicRoughness": {
                "baseColorFactor": [*linear_color(self.spec["paint"]), 1], "metallicFactor": .39,
                "roughnessFactor": .25}, "extensions": {"KHR_materials_clearcoat": {
                    "clearcoatFactor": .85, "clearcoatRoughnessFactor": .17}}},
            {"name": "Trim", "pbrMetallicRoughness": {
                "metallicFactor": 1.0, "roughnessFactor": 1.0,
                "metallicRoughnessTexture": self.texture("CoachworkProperties", props)},
                "emissiveFactor": [1, 1, 1], "emissiveTexture": self.texture("CoachworkLights", emit)},
            {"name": "Glass", "alphaMode": "BLEND", "doubleSided": True, "pbrMetallicRoughness": {
                "baseColorFactor": [*linear_color("#799aa8"), .28], "metallicFactor": .08, "roughnessFactor": .115},
                "extensions": {"KHR_materials_clearcoat": {"clearcoatFactor": .90, "clearcoatRoughnessFactor": .11}}},
        ]

    def mesh(self, name, geometries, compact=False, pivot=None):
        groups = [[], [], []]
        for g in geometries:
            for mat, surface in g.parts.items():
                group = 1 if compact else (0 if mat == "paint" else 2 if mat == "glass" else 1)
                groups[group].append((mat, surface))
        primitives = []
        for group, parts in enumerate(groups):
            if not parts:
                continue
            positions, normals, colors, uv, pbr, indices = [], [], [], [], [], []
            for mat, surface in parts:
                n = len(surface.positions)
                base = len(positions)
                if pivot is None:
                    positions.extend(surface.positions)
                else:
                    positions.extend(sub(p, pivot) for p in surface.positions)
                normals.extend(surface.normals)
                indices.extend(base + i for i in surface.indices)
                if group == 1:
                    slot, color, metal, rough = finish(mat, self.spec, name == "Distant", self.finishes)
                    colors.extend([tuple(round(65535 * x) for x in color) + (65535,)] * n)
                    uv.extend([((slot + .5) / 32, .5)] * n)
                    pbr.extend([(metal, rough)] * n)
            n = len(positions)
            limits = ([min(c) for c in zip(*positions)], [max(c) for c in zip(*positions)])
            attributes = {
                "POSITION": self.accessor(pack_values("f", chain.from_iterable(positions)), 5126, "VEC3", n, 34962, limits),
                "NORMAL": self.accessor(pack_values("f", chain.from_iterable(normals)), 5126, "VEC3", n, 34962),
            }
            if group == 1:
                attributes["COLOR_0"] = self.accessor(pack_values("H", chain.from_iterable(colors)), 5123,
                                                       "VEC4", n, 34962, normalized=True)
                for key, values in (("TEXCOORD_0", uv), ("TEXCOORD_1", pbr)):
                    attributes[key] = self.accessor(pack_values("f", chain.from_iterable(values)), 5126, "VEC2", n, 34962)
            fmt, component = ("H", 5123) if n < 65536 else ("I", 5125)
            index = self.accessor(pack_values(fmt, indices), component, "SCALAR", len(indices), 34963)
            primitives.append({"attributes": attributes, "indices": index, "material": group, "mode": 4})
        self.doc["meshes"].append({"name": name, "primitives": primitives})
        return len(self.doc["meshes"]) - 1

    def cabin(self, design):
        # Parts and box centres are drawn in the vehicle frame. Convert both to
        # hinge space here, so rotating a part also rotates its physical shape.
        parts, anchors = [], []
        boxes = design.get("PART_COLLIDERS", {})
        for name, pivot, build in design["PARTS"]:
            part = Geometry(self.spec)
            build(part)
            mesh = self.mesh(name, [part], pivot=pivot)
            local = [local_box(box, pivot) for box in boxes.get(name, ())]
            parts.append(self.node(name, mesh=mesh, translation=pivot, extras={"boxes": local}))
        for name, (point, yaw) in design["ANCHORS"].items():
            angle = math.radians(yaw) * .5
            anchors.append(self.node(name, translation=point, rotation=[0, math.sin(angle), 0, math.cos(angle)]))
        return [self.node("Parts", children=parts), self.node("Anchors", children=anchors)]

    def assemble(self, body, detail, wheel, distant, design=None):
        b = self.mesh("Body", [body, detail])
        w = self.mesh("Wheel", [wheel], compact=True)
        low = self.mesh("Distant", [distant], compact=True)
        spec = self.spec
        metrics = {k: spec[k] for k in KEYS}
        metrics["track"] = body.track
        metrics["wheel_travel"] = wheel_travel(body)
        if body.exposed_windscreen:
            metrics["exposed_windscreen"] = True
        children = [self.node("Body", mesh=b)]
        for i, z in enumerate(spec["axles"]):
            for j, side in enumerate((-1, 1)):
                mount = [side * body.track / 2, spec["radius"], z]
                if not i and not j:
                    source = self.node("Wheel", mesh=w)
                    children.append(self.node("LeftFrontMount", children=[source], translation=mount))
                else:
                    label = ("Left", "Right")[j] + ("Front", "Rear")[i] + "Wheel"
                    children.append(self.node(label, mesh=w, translation=mount))
        # A tiny carrier inside the chassis keeps the reusable LOD accessible to
        # Godot and lets an ordinary glTF viewer display one complete four-wheel car.
        proxy = self.node("Distant", mesh=low)
        children.append(self.node("LevelOfDetail", children=[proxy], scale=[.0001] * 3,
                                  translation=[0, spec["radius"], spec["axles"][0]]))
        extras = metrics
        if design is not None:
            children.extend(self.cabin(design))
            extras = dict(metrics, boxes=[local_box(box) for box in design["COLLIDERS"]],
                          lights=design.get("LIGHTS", ()))
        root = self.node(spec["name"], children=children, extras=extras)
        self.doc["scenes"] = [{"name": spec["name"], "nodes": [root], "extras": metrics}]


def local_box(box, origin=(0, 0, 0)):
    center, size, *angles = box
    if len(angles) not in (1, 2) or len(center) != 3 or len(size) != 3 or min(size) <= 0:
        raise ValueError(f"Invalid vehicle collider: {box!r}")
    return [sub(center, origin), size, *angles]


def distant_detail(target, source):
    """Cluster only the artist's additional surfaces, preserving large cargo bodies and light graphics."""
    for mat, surf in source.parts.items():
        cell = 0.070 if mat in ("brake", "lamp", "amber", "reverse_lens") else 0.135
        bins, ids = {}, []
        for p, n in zip(surf.positions, surf.normals):
            key = tuple(round(v / cell) for v in p)
            if key not in bins:
                bins[key] = [p, 1]
            else:
                bins[key][0] = add(bins[key][0], p)
                bins[key][1] += 1
            ids.append(key)
        vertices = {k: mul(total, 1 / count) for k, (total, count) in bins.items()}
        done = set()
        for i in range(0, len(surf.indices), 3):
            original = surf.indices[i:i + 3]
            triangle = tuple(ids[j] for j in original)
            key = tuple(sorted(triangle))
            if len(set(key)) < 3 or key in done:
                continue
            done.add(key)
            normal = unit(add(add(surf.normals[original[0]], surf.normals[original[1]]), surf.normals[original[2]]))
            target.tri(mat, *(vertices[k] for k in triangle), normal)

    # The opaque distance mesh uses the single-sided trim material. Give its
    # exposed glass a rear face as well, including separately authored flyscreens.
    pane = target.parts.get("glass") if target.exposed_windscreen else None
    if pane is not None:
        for i in range(0, len(pane.indices), 3):
            ids = pane.indices[i:i + 3]
            normals = [mul(pane.normals[j], -1) for j in ids]
            target.tri("distant_glass", *(pane.positions[j] for j in ids),
                       add(add(normals[0], normals[1]), normals[2]), normals)


def distant_wheels(g):
    from geometry import stitch_rows

    spec, r = g.spec, g.spec["radius"]
    h = spec["tire"] * 0.5
    count, ratio, style = spec["rim"]
    rim = r * ratio
    metal = spec.get("rim_color", "metal")
    # A fine mesh or split pair reads as one broader spoke at this distance.
    spokes = count if count < 10 else count // 2
    fill = {"steel": .70, "turbine": .58, "blade": .45, "mesh": .39,
            "split": .38, "classic": .32}[style]

    for z in spec["axles"]:
        for side in (-1, 1):
            def at(depth, radius=0, turn=0):
                angle = math.tau * (turn % 1)
                return (side * (g.track * .5 + h * depth),
                        r + radius * math.cos(angle), z + radius * math.sin(angle))

            # Share the tyre, lip and spoke edges. A solid rubber disc just
            # behind the spokes can hide the entire alloy after simplification.
            out = (side, 0, 0)
            lip, window = [], []
            for i in range(15):
                t = i / 14
                edge, shoulder, bead = at(-.93, r, t), at(.90, r, t), at(1.01, rim, t)
                radial = unit(sub(edge, at(-.93)))
                lip.append((t, bead, unit(sub(out, mul(radial, .36)))))
                if i:
                    g.tri("rubber", at(-.93), inner, edge, (-side, 0, 0))
                    g.quad("rubber", inner, outer, shoulder, edge, radial,
                           (last, last, radial, radial))
                    g.quad("rubber", outer, lip[i - 1][1], bead, shoulder, out)
                inner, outer, last = edge, shoulder, radial
            for i in range(spokes):
                for t in (i / spokes, (i + fill) / spokes):
                    point = at(.85, rim * .80, t)
                    radial = unit(sub(point, at(.85)))
                    window.append((t, point, unit(sub(out, mul(radial, .36)))))
            window.append((1., *window[0][1:]))
            stitch_rows(g, metal, out, lip, window)
            for i, (a, b) in enumerate(zip(window, window[1:])):
                g.tri(metal if i % 2 == 0 else "dark", at(.96), a[1], b[1], out)


def bake(model):
    if not re.fullmatch(r"[a-z0-9_]+", model):
        raise ValueError(f"Invalid design id {model!r}")
    design = runpy.run_path(str(DESIGNS / (model + ".py")))
    spec = design["SPEC"]
    if spec["id"] != model or spec["axles"][0] >= spec["axles"][1]:
        raise ValueError(f"Invalid id or axle order in {model}")
    body, detail, wheel, proxy = [Geometry(spec, design.get("flank")) for _ in range(4)]
    if "coach" in design:
        design["coach"](body)
        design["coach"](proxy, distant=True)
    else:
        build_body(body)
        build_fittings(body, spec)
        build_body(proxy, distant=True)
        build_fittings(proxy, spec, distant=True)
    design["detail"](detail)
    build_wheel(wheel, spec)
    if "distant" in design:
        # A continuous window band cannot be clustered separately from
        # its gaskets. Let the designer supply the shell over the chassis.
        design["distant"](proxy)
    elif "coach" not in design:
        distant_detail(proxy, detail)
    distant_wheels(proxy)
    cabin = design if "PARTS" in design else None
    asset = GLB(spec, furnished=cabin is not None)
    asset.assemble(body, detail, wheel, proxy, cabin)
    bake_motion(asset, design)
    data = asset.bytes()
    path = DEST / (model + ".glb")
    embedded_textures(path, import_script="res://tools/vehicles/import_coach.gd")
    replace_if_changed(path, data)
    counts = [sum(len(s.indices) // 3 for g in group for s in g.parts.values())
              for group in ((body, detail), (wheel,), (proxy,))]
    print(f"{model}: body {counts[0]:,}, wheel {counts[1]:,}, distant {counts[2]:,} triangles; {len(data):,} bytes")


def write_library():
    with library_lock(ROOT / ".godot" / "vehicle-bake.lock"):
        lines = ["extends RefCounted", "", "## Baked by tools/vehicles/bake.py from the completed vehicle assets.",
                 "const MODELS := ["]
        for path in sorted(DEST.glob("*.glb")):
            block = read_gltf(path)
            spec = block["scenes"][block["scene"]]["extras"]
            lines.append("\t{")
            lines.append(f'\t\t"source": "res://assets/vehicles/{path.name}",')
            for k in (*KEYS[:-2], "track"):
                lines.append(f'\t\t"{k}": {json.dumps(spec[k], ensure_ascii=False)},')
            if "wheel_travel" in spec:
                up, lock, rear = spec["wheel_travel"]
                lines.append(f'\t\t"wheel_travel": Vector3({up}, {lock}, {rear}),')
            if spec.get("exposed_windscreen", False):
                lines.append('\t\t"exposed_windscreen": true,')
            z0, z1 = spec["axles"]
            lines.extend([f'\t\t"axles": Vector2({z0}, {z1}),', f'\t\t"paint": Color("{spec["paint"]}"),', "\t},"])
        lines.append("]")
        replace_if_changed(LIBRARY, ("\n".join(lines) + "\n").encode("utf-8"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="*", help="design IDs; omit to rebuild the whole fleet")
    args = parser.parse_args()
    for name in args.models or sorted(path.stem for path in DESIGNS.glob("*.py") if not path.stem.startswith("_")):
        bake(name)
    write_library()
