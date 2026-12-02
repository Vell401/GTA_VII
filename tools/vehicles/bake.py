"""Bake original vehicle designs to portable glTF 2.0. Usage: python tools/vehicles/bake.py [id ...]"""
import argparse
from array import array
from contextlib import contextmanager
from itertools import chain
import json
import math
import os
from pathlib import Path
import re
import runpy
import struct
import sys
import tempfile
import zlib

sys.dont_write_bytecode = True
from fittings import build_fittings, build_wheel
from geometry import Geometry, add, build_body, dot, mul, unit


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
}
KEYS = ("id", "name", "category", "length", "width", "height", "radius", "tire", "axles", "paint")


def rgb_bytes(s):
    return bytes.fromhex(s.removeprefix("#"))


def linear_color(s):
    values = (v / 255 for v in rgb_bytes(s))
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in values)


def finish(name, spec, distant):
    if name.startswith("#"):
        slot, _, metal, rough, _ = FINISHES["colour"]
        return slot, linear_color(name), metal, rough
    if name == "driver":
        name = "driver_cloth"
    if name == "glass" and distant:
        name = "distant_glass"
    slot, hex_color, metal, rough, _ = FINISHES[name]
    if name in ("accent", "paint"):
        hex_color = spec.get(name, hex_color)
    return slot, linear_color(hex_color), metal, rough


def pack_values(fmt, values):
    result = array(fmt, values)
    if sys.byteorder != "little":
        result.byteswap()
    return result.tobytes()


def png_line(rgb):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    header = struct.pack(">2I5B", len(rgb), 1, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
            chunk(b"IDAT", zlib.compress(b"\x00" + b"".join(rgb), 9)) + chunk(b"IEND", b""))


class GLB:
    def __init__(self, spec):
        self.spec = spec
        self.binary = bytearray()
        self.doc = {
            "asset": {"version": "2.0", "generator": "Luma Bay coachworks"},
            "scene": 0, "scenes": [], "nodes": [], "meshes": [], "materials": [],
            "buffers": [], "bufferViews": [], "accessors": [], "images": [], "textures": [],
            "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}],
            "extensionsUsed": ["KHR_materials_clearcoat"],
        }
        self.materials()

    def view(self, data, target=None):
        self.binary.extend(b"\x00" * (-len(self.binary) % 4))
        value = {"buffer": 0, "byteOffset": len(self.binary), "byteLength": len(data)}
        if target is not None:
            value["target"] = target
        self.binary.extend(data)
        views = self.doc["bufferViews"]
        views.append(value)
        return len(views) - 1

    def texture(self, name, pixels):
        images = self.doc["images"]
        images.append({"name": name, "mimeType": "image/png", "bufferView": self.view(png_line(pixels))})
        textures = self.doc["textures"]
        textures.append({"sampler": 0, "source": len(images) - 1})
        return {"index": len(textures) - 1}

    def materials(self):
        props = [bytes((255, 120, 0))] * 32
        emit = [bytes(3)] * 32
        for slot, _, metal, rough, light in FINISHES.values():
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

    def accessor(self, data, component, shape, count, target, limits=None, normalized=False):
        acc = {"bufferView": self.view(data, target), "componentType": component, "count": count, "type": shape}
        if limits:
            acc["min"], acc["max"] = limits
        if normalized:
            acc["normalized"] = True
        self.doc["accessors"].append(acc)
        return len(self.doc["accessors"]) - 1

    def mesh(self, name, geometries, compact=False):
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
                positions.extend(surface.positions)
                normals.extend(surface.normals)
                indices.extend(base + i for i in surface.indices)
                if group == 1:
                    slot, color, metal, rough = finish(mat, self.spec, name == "Distant")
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

    def node(self, name, **kwargs):
        self.doc["nodes"].append(dict(name=name, **kwargs))
        return len(self.doc["nodes"]) - 1

    def assemble(self, body, detail, wheel, distant):
        b = self.mesh("Body", [body, detail])
        w = self.mesh("Wheel", [wheel], compact=True)
        low = self.mesh("Distant", [distant], compact=True)
        spec = self.spec
        metrics = {k: spec[k] for k in KEYS}
        metrics["track"] = body.track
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
        root = self.node(spec["name"], children=children, extras=metrics)
        self.doc["scenes"] = [{"name": spec["name"], "nodes": [root], "extras": metrics}]

    def bytes(self):
        self.doc["buffers"] = [{"byteLength": len(self.binary)}]
        payload = json.dumps(self.doc, ensure_ascii=False, separators=(",", ":"), allow_nan=False).encode("utf-8")
        payload += b" " * (-len(payload) % 4)
        binary = bytes(self.binary) + b"\x00" * (-len(self.binary) % 4)
        return (struct.pack("<4sII", b"glTF", 2, 28 + len(payload) + len(binary)) +
                struct.pack("<I4s", len(payload), b"JSON") + payload +
                struct.pack("<I4s", len(binary), b"BIN\x00") + binary)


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
    spec, r = g.spec, g.spec["radius"]
    h = spec["tire"] * 0.5
    for z in spec["axles"]:
        for side in (-1, 1):
            outer = side * (g.track * .5 + h)
            inner = side * (g.track * .5 - h)
            g.cylinder("rubber", (inner, r, z), (outer, r, z), r, 14)
            for j in range(14):
                def v(index, radius, depth):
                    a = index * math.tau / 14
                    return outer + side * depth, r + radius * math.cos(a), z + radius * math.sin(a)
                rim = spec["rim"][1] * r
                g.quad("metal", v(j, rim, .002), v(j + 1, rim, .002), v(j + 1, rim * .77, .003),
                       v(j, rim * .77, .003), (side, 0, 0))
                if j % 2 == 0:
                    g.tri("metal", v(j, rim * .20, .003), v(j, rim * .80, .003),
                          v(j + 1, rim * .80, .003), (side, 0, 0))


def replace_if_changed(path, data):
    if path.exists() and path.read_bytes() == data:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=path.stem + ".", suffix=".tmp", delete=False) as out:
        temp = Path(out.name)
        out.write(data)
    try:
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def embedded_textures(asset_path):
    # Godot otherwise extracts both embedded 32-pixel lookup strips beside
    # *every* imported GLB. Keep artist files portable and the source tree clean.
    path = asset_path.with_suffix(".glb.import")
    key = "gltf/embedded_image_handling"
    if path.exists():
        settings = path.read_text(encoding="utf-8")
        option = re.compile(r"(?m)^gltf/embedded_image_handling=\d+$")
        if option.search(settings):
            settings = option.sub(key + "=3", settings)
        else:
            settings = settings.rstrip() + "\n" + key + "=3\n"
    else:
        settings = '[remap]\n\nimporter="scene"\n\n[params]\n\n' + key + '=3\n'
    replace_if_changed(path, settings.encode("utf-8"))


def bake(model):
    if not re.fullmatch(r"[a-z0-9_]+", model):
        raise ValueError(f"Invalid design id {model!r}")
    design = runpy.run_path(str(DESIGNS / (model + ".py")))
    spec = design["SPEC"]
    if spec["id"] != model or spec["axles"][0] >= spec["axles"][1]:
        raise ValueError(f"Invalid id or axle order in {model}")
    body, detail, wheel, proxy = [Geometry(spec, design.get("flank")) for _ in range(4)]
    build_body(body)
    build_fittings(body, spec)
    design["detail"](detail)
    build_wheel(wheel, spec)
    build_body(proxy, distant=True)
    distant_detail(proxy, detail)
    distant_wheels(proxy)
    asset = GLB(spec)
    asset.assemble(body, detail, wheel, proxy)
    data = asset.bytes()
    path = DEST / (model + ".glb")
    embedded_textures(path)
    replace_if_changed(path, data)
    counts = [sum(len(s.indices) // 3 for g in group for s in g.parts.values())
              for group in ((body, detail), (wheel,), (proxy,))]
    print(f"{model}: body {counts[0]:,}, wheel {counts[1]:,}, distant {counts[2]:,} triangles; {len(data):,} bytes")


@contextmanager
def library_lock():
    lock = ROOT / ".godot" / "vehicle-bake.lock"
    lock.parent.mkdir(parents=True, exist_ok=True)
    with lock.open("a+b") as handle:
        if os.name == "nt":
            import msvcrt
            handle.seek(0)
            msvcrt.locking(handle.fileno(), msvcrt.LK_LOCK, 1)
        else:
            import fcntl
            fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def write_library():
    with library_lock():
        lines = ["extends RefCounted", "", "## Baked by tools/vehicles/bake.py from the completed vehicle assets.",
                 "const MODELS := ["]
        for path in sorted(DEST.glob("*.glb")):
            with path.open("rb") as file:
                header = file.read(20)
                if len(header) != 20 or header[:4] != b"glTF" or header[16:] != b"JSON":
                    raise ValueError(f"Invalid GLB: {path}")
                block = json.loads(file.read(struct.unpack_from("<I", header, 12)[0]))
            spec = block["scenes"][block["scene"]]["extras"]
            lines.append("\t{")
            lines.append(f'\t\t"scene": preload("res://assets/vehicles/{path.name}"),')
            for k in (*KEYS[:-2], "track"):
                lines.append(f'\t\t"{k}": {json.dumps(spec[k], ensure_ascii=False)},')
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
