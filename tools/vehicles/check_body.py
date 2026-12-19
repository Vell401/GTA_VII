"""Check shared car body seams and panel orientation before Godot import.

Run python -B tools/vehicles/check_body.py [model ...] from the project root.
"""
from collections import Counter
import runpy
from struct import Struct
import sys

from bake import DESIGNS
from geometry import Geometry, add, build_canopy, build_deck, build_ends, build_fenders, cross, dot, sub


def _edges(g, *builders, distant):
    """Match actual float32 GLB positions across material and normal splits."""
    g.parts = {}
    for build in builders:
        build(g, distant)
    edges = Counter()
    vec = Struct("<fff")
    for name, surface in g.parts.items():
        vertices = [vec.unpack(vec.pack(*point)) for point in surface.positions]
        indices, points, normals = surface.indices, surface.positions, surface.normals
        for offset in range(0, len(indices), 3):
            i, j, k = indices[offset:offset + 3]
            a, b, c = vertices[i], vertices[j], vertices[k]
            edges[a, b] += 1
            edges[b, c] += 1
            edges[c, a] += 1
            if name in ("paint", "glass"):
                face = cross(sub(points[j], points[i]), sub(points[k], points[i]))
                normal = add(add(normals[i], normals[j]), normals[k])
                if dot(face, face) > 1e-14 and dot(face, normal) < 0:
                    raise ValueError(f"{name} triangle faces away from its normals at {points[i]}")
    return edges


def _check_border(part, deck, label):
    for (a, b), count in part.items():
        if count != 1 or not (part[b, a] or deck[b, a]):
            raise ValueError(f"unmatched {label} edge at {a}")


def check(path):
    design = runpy.run_path(str(path))
    if "coach" in design:
        return False  # These designs supply an independent shell and window layout.
    g = Geometry(design["SPEC"], design.get("flank"))
    for distant in (False, True):
        try:
            deck = _edges(g, build_deck, distant=distant)
            wings = _edges(g, build_fenders, build_ends, distant=distant)
            _check_border(wings, deck, "wing")
            canopy = _edges(g, build_canopy, distant=distant)
            if g.spec.get("roof") != "open":
                _check_border(canopy, deck, "window")
        except ValueError as exc:
            level = "distant" if distant else "near"
            raise ValueError(f"{path.stem} {level}: {exc}") from exc
    return True


if __name__ == "__main__":
    paths = [DESIGNS / (name + ".py") for name in sys.argv[1:]] or sorted(DESIGNS.glob("*.py"))
    count = sum(check(path) for path in paths if not path.stem.startswith("_"))
    print(f"BODY_CHECK {count} shared shells, {count * 2} meshes")
