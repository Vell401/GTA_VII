"""Build the three-car Ocean Line set. Run python tools/ocean_line/bake.py."""
import io
from itertools import chain
from pathlib import Path
import sys

sys.dont_write_bytecode = True
TOOLS = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(TOOLS), str(TOOLS / "vehicles")]
from gltf_binary import embedded_textures, pack_values, replace_if_changed
from vehicles.bake import GLB
from geometry import Geometry, cross, dot, sub, unit
from designs import ocean_line_train as design
from signage import atlas


class Part(Geometry):
    """Use the fleet's indexed coachwork surfaces, plus UV-mapped print and LEDs."""

    def __init__(self):
        # Only the surface primitives are needed. Car sections have their own axes.
        self.parts = {}
        self.graphics = {}

    def sign(self, key, surface, outward, cols=1, rows=1):
        # u,v are in [0,1] from the upper left in the viewer's frame.
        verts, indices = self.graphics.setdefault(key, ([], []))
        base = len(verts)
        for j in range(rows + 1):
            for i in range(cols + 1):
                u, v = i / cols, j / rows
                p = surface(u, v)
                a = sub(surface(u + .0001, v), p)
                b = sub(surface(u, v + .0001), p)
                n = unit(cross(a, b))
                verts.append((p, n if dot(n, outward) > 0 else tuple(-x for x in n), (u, v)))
                if i and j:
                    c = base + j * (cols + 1) + i
                    a, b, d = c - cols - 2, c - cols - 1, c - 1
                    order = (a, b, c, a, c, d) if dot(n, outward) > 0 else (a, d, c, a, c, b)
                    indices.extend(order)


class Train(GLB):
    def __init__(self):
        super().__init__(design.SPEC, furnished=True)
        self.doc["asset"]["generator"] = "Luma Bay Ocean Line"
        self.triangles = []

    def materials(self):
        # The vehicle exporter calls this hook before writing any mesh data.
        self.finishes |= {
            "tide": (23, "#118886", .34, .24, "#000000"),
            "petrol": (24, "#154e58", .28, .27, "#000000"),
            "lacquer": (25, "#152b38", .30, .19, "#000000"),
            "gold": (26, "#ffbd4f", .29, .29, "#000000"),
            "opal": (27, "#a9f3dc", .08, .21, "#74dfcc"),
            "seat": (28, "#287d86", .01, .82, "#000000"),
            "priority": (29, "#e29c54", .01, .75, "#000000"),
            "floor": (30, "#596669", .03, .76, "#000000"),
        }
        super().materials()
        self.doc["samplers"].append({"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071})
        self.regions = {}
        for name, image, layout in atlas():
            buffer = io.BytesIO()
            image.save(buffer, "PNG", optimize=True)
            index = len(self.doc["textures"])
            self.doc["images"].append({"name": name, "mimeType": "image/png",
                                       "bufferView": self.view(buffer.getvalue())})
            self.doc["textures"].append({"sampler": 1, "source": index})
            mat = {"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": index},
                                                           "metallicFactor": .02, "roughnessFactor": .48}}
            if name == "Destination":
                mat.update(emissiveFactor=[.95, .95, .95], emissiveTexture={"index": index})
            elif name == "Transfers":
                mat.update(alphaMode="MASK", alphaCutoff=.41)
            slot = len(self.doc["materials"])
            self.doc["materials"].append(mat)
            self.regions.update({key: (slot, bounds) for key, bounds in layout.items()})

    def make(self, name, fn, *args):
        part = Part()
        fn(part, *args)
        if part.parts:
            mesh = self.mesh(name, [part])
        else:
            mesh = len(self.doc["meshes"])
            self.doc["meshes"].append({"name": name, "primitives": []})
        primitives = self.doc["meshes"][mesh]["primitives"]
        by_material = {}
        for key, (verts, local) in part.graphics.items():
            material, (u0, v0, u1, v1) = self.regions[key]
            group = by_material.setdefault(material, ([], [], [], []))
            xyz, normals, uv, indices = group
            offset = len(xyz)
            for p, n, (u, v) in verts:
                xyz.append(p)
                normals.append(n)
                uv.append((u0 + (u1-u0)*u, v0 + (v1-v0)*v))
            indices.extend(offset + i for i in local)
        for material, (xyz, normals, uv, indices) in by_material.items():
            attributes = {}
            limits = ([min(c) for c in zip(*xyz)], [max(c) for c in zip(*xyz)])
            for key, values in (("POSITION", xyz), ("NORMAL", normals), ("TEXCOORD_0", uv)):
                attributes[key] = self.accessor(pack_values("f", chain.from_iterable(values)), 5126,
                                                "VEC2" if key == "TEXCOORD_0" else "VEC3", len(values),
                                                34962, limits if key == "POSITION" else None)
            idx = self.accessor(pack_values("H", indices), 5123, "SCALAR", len(indices), 34963)
            primitives.append({"attributes": attributes, "indices": idx, "material": material, "mode": 4})
        count = sum(self.doc["accessors"][p["indices"]]["count"] // 3 for p in primitives)
        self.triangles.append(count)
        print(f"  {name:<20} {count:6,} triangles, {len(primitives)} surfaces")
        return mesh


def bake():
    glb = Train()
    design.assemble(glb)
    data = glb.bytes()
    path = TOOLS.parent / "locations" / "ocean_line" / (design.SPEC["id"] + ".glb")
    embedded_textures(path, import_script="res://tools/ocean_line/import_train.gd", generate_lods=True)
    replace_if_changed(path, data)
    total = sum(glb.triangles[node["mesh"]] for node in glb.doc["nodes"] if "mesh" in node)
    print(f"{path.stem}: {sum(glb.triangles):,} unique, {total:,} instanced triangles, {len(data):,} bytes")


if __name__ == "__main__":
    bake()
