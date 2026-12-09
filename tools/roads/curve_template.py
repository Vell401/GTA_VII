"""Add transverse rings to the meshes the workshop bends along a Bézier curve."""
from math import ceil, floor

from architecture.geometry import Surface, cross, normalized, subtract


def split_ring(polygon, station):
    left, right = [], []
    for a, b in zip(polygon, polygon[1:] + polygon[:1]):
        da, db = a[0][0] - station, b[0][0] - station
        if da <= 0:
            left.append(a)
        if da >= 0:
            right.append(a)
        if da * db < 0:
            t = da / (da - db)
            p, n, uv = (tuple(x + (y - x) * t for x, y in zip(va, vb)) for va, vb in zip(a, b))
            cut = ((station, p[1], p[2]), normalized(n) or a[1], uv)
            left.append(cut)
            right.append(cut)
    return left, right


def add_bending_rings(model, step=1.5):
    for name, old in list(model.surfaces.items()):
        surface = Surface()
        for offset in range(0, len(old.indices), 3):
            remaining = [old.vertices[i] for i in old.indices[offset:offset + 3]]
            xs = [v[0][0] for v in remaining]
            rings = []
            for n in range(floor(min(xs) / step) + 1, ceil(max(xs) / step)):
                ring, remaining = split_ring(remaining, n * step)
                rings.append(ring)
            rings.append(remaining)
            for ring in rings:
                for j in range(1, len(ring) - 1):
                    a, b, c = ring[0], ring[j], ring[j + 1]
                    if normalized(cross(subtract(b[0], a[0]), subtract(c[0], a[0]))):
                        surface.indices.extend(surface.index(*v) for v in (a, b, c))
        model.surfaces[name] = surface
