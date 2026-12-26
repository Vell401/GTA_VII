"""Bake original architectural models. Run python tools/architecture/bake.py [model ...]."""
import argparse
from functools import lru_cache
from io import BytesIO
from itertools import chain
import json
from pathlib import Path
import re
import runpy
import sys

from PIL import Image, ImageDraw, ImageOps

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent))
from gltf_binary import (BinaryGltf, embedded_textures, library_lock, linear_color,
                         pack_values, read_gltf, replace_if_changed)
from architecture.geometry import Model

DEST = ROOT / "assets" / "architecture"
LIBRARY = ROOT / "scripts" / "buildings" / "architecture_library.gd"
TEXTURES = {"plaster": "plaster", "wood": "dock_wood", "brick": "town_brick", "concrete": "quay_concrete"}


@lru_cache(maxsize=None)
def finish_image(finish, normal):
    if finish == "cypress":
        from streetscape.foliage import cypress_tile
        return cypress_tile(normal)
    kind = "normal" if normal else "albedo"
    path = ROOT / "assets" / "surfaces" / f"{TEXTURES[finish]}_{kind}.jpg"
    with Image.open(path) as source:
        image = source.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    if not normal:
        # Preserve the artist's paint colour and retain the scanned surface variation.
        relief = ImageOps.autocontrast(ImageOps.grayscale(image), cutoff=1)
        image = ImageOps.colorize(relief, (199, 199, 199), (255, 255, 255))
    data = BytesIO()
    image.save(data, format="JPEG", quality=86, subsampling=0)
    return data.getvalue()


def _draw_sign(alpha, origin, text, font):
    """Keep the original UV rectangles even with Pillow's Latin subset."""
    draw = ImageDraw.Draw(alpha)
    paint = dict(fill=255, font=font, stroke_width=1, stroke_fill=255)
    if text.isascii():
        draw.text(origin, text, **paint)
        return
    # ImageFont.load_default lacks these Spanish capitals and the round
    # separator. Build them in the same face without a system font dependency.
    letters = str.maketrans("ÁÉÍÓÚÑ•", "AEIOUN ")
    stride = (draw.textbbox((0, 0), "A\nA", font=font, stroke_width=1)[3]
              - font.getbbox("A", stroke_width=1)[3])
    for n, line in enumerate(text.split("\n")):
        x, y = origin[0], origin[1] + n * stride
        plain = line.translate(letters)
        if plain == line:
            draw.text((x, y), line, **paint)
            continue
        left, top, right, bottom = font.getbbox(line, stroke_width=1)
        a, b, c, d = font.getbbox(plain, stroke_width=1)
        cap = font.getbbox("H")[1]
        h = font.getbbox("H")[3] - cap
        extra = round(.34 * h) if any(ch in "ÁÉÍÓÚÑ" for ch in line) else 0
        mask = Image.new("L", (c - a, d - b + extra))
        pen = ImageDraw.Draw(mask)
        pen.text((-a, extra - b), plain, **paint)
        for i, ch in enumerate(line):
            if ch == plain[i]:
                continue
            center = font.getlength(plain[:i]) + font.getlength(plain[i]) / 2 - a
            baseline = cap - b + extra
            if ch == "•":
                pen.ellipse((center - .1*h, baseline + .4*h, center + .1*h, baseline + .6*h), fill=255)
            elif ch == "Ñ":
                wave = [(-.24, -.16), (-.18, -.25), (-.1, -.26), (.09, -.16), (.17, -.17), (.24, -.26)]
                pen.line([(center + u*h, baseline + v*h) for u, v in wave], fill=255,
                         width=max(2, round(.08*h)), joint="curve")
            else:
                acute = [(-.13, -.12), (.01, -.30), (.18, -.30), (-.02, -.12)]
                pen.polygon([(center + u*h, baseline + v*h) for u, v in acute], fill=255)
        alpha.paste(mask.resize((right - left, bottom - top), Image.Resampling.LANCZOS), (x + left, y + top))


def sign_image(lettering):
    text, font, (left, top, right, bottom), pad = lettering
    alpha = Image.new("L", (right-left+2*pad, bottom-top+2*pad))
    _draw_sign(alpha, (pad-left, pad-top), text, font)
    image = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    image.putalpha(alpha)
    # Keep each mip level portable on both desktop renderers. The sign plane
    # already carries the original aspect ratio, so full-range UVs restore it.
    size = tuple(1 << (span-1).bit_length() for span in image.size)
    image = image.resize(size, Image.Resampling.LANCZOS)
    data = BytesIO()
    image.save(data, format="PNG", optimize=True)
    return data.getvalue()


class ArchitectureGltf(BinaryGltf):
    def __init__(self, model_id, title, category, model):
        self.binary = bytearray()
        self.textures = {}
        self.doc = {
            "asset": {"version": "2.0", "generator": "Luma Bay architecture"},
            "scene": 0, "nodes": [], "meshes": [], "materials": [], "bufferViews": [], "accessors": [],
        }
        self._material_indices = {}
        root = self.node(model_id, mesh=self.add_mesh(model_id, model))
        self.doc["scenes"] = [{"name": model_id, "nodes": [root], "extras": {
            "id": model_id, "title": title, "category": category}}]

    def add_mesh(self, mesh_name, model, pivot=None):
        """Store a mesh in local coordinates, sharing the model's material palette."""
        primitives = []
        for name, surface in model.surfaces.items():
            if name not in self._material_indices:
                self._material_indices[name] = len(self.doc["materials"])
                self.doc["materials"].append(self.material(model, name))
            mat_index = self._material_indices[name]
            positions, normals, uv = zip(*surface.vertices)
            if pivot is not None:
                x, y, z = pivot
                positions = [(px - x, py - y, pz - z) for px, py, pz in positions]
            attributes = {"POSITION": self.vectors(positions, 3, bounds=True), "NORMAL": self.vectors(normals, 3)}
            if model.materials[name][-1] or name in model.lettering or name in model.cutouts:
                attributes["TEXCOORD_0"] = self.vectors(uv, 2)
            small = len(positions) <= 65535
            indices = self.accessor(pack_values("H" if small else "I", surface.indices),
                                    5123 if small else 5125, "SCALAR", len(surface.indices), 34963)
            primitives.append({"attributes": attributes, "indices": indices, "material": mat_index})
        if not primitives:
            raise ValueError(f"{mesh_name} has no geometry")
        self.doc["meshes"].append({"name": mesh_name, "primitives": primitives})
        return len(self.doc["meshes"]) - 1

    def add_lights(self, fixtures):
        if not fixtures:
            return
        extension = "KHR_lights_punctual"
        lights = []
        self.doc.setdefault("extensionsUsed", []).append(extension)
        self.doc.setdefault("extensions", {})[extension] = {"lights": lights}
        root = self.doc["nodes"][self.doc["scenes"][0]["nodes"][0]]
        for node, light in fixtures:
            index = len(lights)
            lights.append(light)
            child = self.node(**node, extensions={extension: {"light": index}})
            root.setdefault("children", []).append(child)

    def vectors(self, vectors, count, bounds=False):
        limits = ([min(col) for col in zip(*vectors)], [max(col) for col in zip(*vectors)]) if bounds else None
        return self.accessor(pack_values("f", chain.from_iterable(vectors)), 5126, f"VEC{count}",
                             len(vectors), 34962, limits)

    def texture(self, name, mime, data):
        if name not in self.textures:
            images = self.doc.setdefault("images", [])
            index = len(images)
            images.append({"name": name, "mimeType": mime, "bufferView": self.view(data)})
            self.doc.setdefault("textures", []).append({"source": index})
            self.textures[name] = index
        return {"index": self.textures[name]}

    def material(self, model, name):
        color, roughness, metal, emission, alpha, finish = model.materials[name]
        linear = linear_color(color)
        pbr = {"baseColorFactor": [*linear, alpha], "roughnessFactor": roughness, "metallicFactor": metal}
        material = {"name": name, "pbrMetallicRoughness": pbr}
        if finish:
            pbr["baseColorTexture"] = self.texture(finish, "image/jpeg", finish_image(finish, False))
            normal = self.texture(finish + "_normal", "image/jpeg", finish_image(finish, True))
            material["normalTexture"] = {**normal, "scale": .28}
        if alpha < 1:
            material.update(alphaMode="BLEND", doubleSided=True)
        if emission:
            material["emissiveFactor"] = [c * emission for c in linear]
        if name in model.lettering:
            pbr["baseColorTexture"] = self.texture(name, "image/png", sign_image(model.lettering[name]))
            # Averaged alpha keeps narrow letter strokes legible in distant mip levels.
            material["alphaMode"] = "BLEND"
        if name in model.cutouts:
            source = model.cutouts[name]
            pbr["baseColorTexture"] = self.texture(source.as_posix(), "image/png", (ROOT / source).read_bytes())
            material.update(alphaMode="MASK", alphaCutoff=.40, doubleSided=True)
        if name in model.two_sided:
            material["doubleSided"] = True
        return material


def bake(model_id):
    if not re.fullmatch(r"[a-z0-9_]+", model_id):
        raise ValueError(f"Invalid design id {model_id!r}")
    design = runpy.run_path(str(HERE / "designs" / f"{model_id}.py"))
    model = Model()
    design["build"](model)
    asset = ArchitectureGltf(model_id, design["TITLE"], design["CATEGORY"], model)
    asset.add_lights(design.get("LIGHTS"))
    path = DEST / f"{model_id}.glb"
    embedded_textures(path, basis_universal=True, import_script="res://tools/architecture/import_building.gd",
                      generate_lods=False if model_id == "northspan_crossing" else None)
    replace_if_changed(path, asset.bytes())
    print(f"{model_id}: {sum(len(s.indices)//3 for s in model.surfaces.values()):,} triangles")


def write_library():
    rows = []
    for path in sorted(DEST.glob("*.glb")):
        doc = read_gltf(path)
        rows.append(doc["scenes"][doc["scene"]]["extras"])
    lines = ["extends RefCounted", "", "## Generated from the baked architectural scenes by tools/architecture/bake.py.",
             "const MODELS := ["]
    lines.extend("\t" + json.dumps(row, ensure_ascii=False) + "," for row in rows)
    lines += ["]", ""]
    replace_if_changed(LIBRARY, "\n".join(lines).encode("utf-8"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("models", nargs="*", help="model IDs; defaults to all designs")
    args = parser.parse_args()
    for design_id in args.models or sorted(path.stem for path in (HERE / "designs").glob("*.py")):
        bake(design_id)
    with library_lock(ROOT / ".godot" / "architecture-bake.lock"):
        write_library()
