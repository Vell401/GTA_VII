"""Check rolling tyre envelopes against the near wheel housings.

Run python -B tools/vehicles/check_wheel_clearance.py [model ...].
"""
from math import atan, cos, hypot, radians, sin, tan
import runpy
import sys

from bake import DESIGNS
from fittings import _interior, build_wheel
from geometry import Geometry, build_deck, build_fenders, clamp, dot, lerp, smooth, sub, wheel_travel


MARGIN = .002


def _envelope(spec):
    """Supporting lines of the spinning tyre, including sidewalls and rim."""
    wheel = Geometry(spec)
    build_wheel(wheel, spec)
    radii = {}
    for surface in wheel.parts.values():
        for x, y, z in surface.positions:
            w = round(abs(x), 7)
            radii[w] = max(radii.get(w, 0), hypot(y, z))
    hull = []
    for x, r in sorted(radii.items()):
        while len(hull) >= 2:
            (a, u), (b, v) = hull[-2:]
            if (v - u) * (x - b) > (r - v) * (b - a):
                break
            hull.pop()
        hull.append((x, r))
    planes = []
    for (a, u), (b, v) in zip(hull, hull[1:]):
        scale = hypot(u - v, b - a)
        nx, nr = (u - v) / scale, (b - a) / scale
        planes.append((nx, nr, nx * a + nr * u + MARGIN))
    return max(radii) + MARGIN, planes


def _clear(a, b, c, low, high, width, planes, depth=0):
    """Certify each whole triangle by separation from the swept tyre.

    The centre follows the full vertical suspension segment. If a single
    tangent can't separate the triangle, split only the ambiguous region.
    """
    x0, y0, z0 = a
    x1, y1, z1 = b
    x2, y2, z2 = c
    if min(x0, x1, x2) > width or max(x0, x1, x2) < -width:
        return True
    y = (y0 + y1 + y2) / 3
    base = clamp(y, low, high)
    y, z = y - base, (z0 + z1 + z2) / 3
    length = max(hypot(y, z), 1e-12)
    y, z = y / length, z / length
    r0 = y * (y0 - base) + z * z0
    r1 = y * (y1 - base) + z * z1
    r2 = y * (y2 - base) + z * z2
    sign = 1 if x0 + x1 + x2 >= 0 else -1
    for nx, nr, limit in planes:
        nx *= sign
        if (nx*x0 + nr*r0 > limit and nx*x1 + nr*r1 > limit and nx*x2 + nr*r2 > limit):
            return True
    if depth >= 14:
        return False
    ab, bc, ca = (dot(v, v) for v in (sub(a, b), sub(b, c), sub(c, a)))
    if bc >= max(ab, ca):
        a, b, c = b, c, a
    elif ca >= ab:
        a, b, c = c, a, b
    mid = tuple((u + v) * .5 for u, v in zip(a, b))
    return (_clear(a, mid, c, low, high, width, planes, depth + 1)
            and _clear(mid, b, c, low, high, width, planes, depth + 1))


def _triangles(g, axle):
    # The housings are mirrored. The right front wheel visits both the
    # inside and outside of the turn during a sweep from lock to lock.
    r = g.spec["radius"]
    for mat, surface in g.parts.items():
        verts = [(x - g.track * .5, y - r, z - axle) for x, y, z in surface.positions]
        for i in range(0, len(surface.indices), 3):
            tri = [verts[k] for k in surface.indices[i:i + 3]]
            if (min(p[1] for p in tri) > 1.28*r or max(p[0] for p in tri) < -1.2*r
                    or min(p[2] for p in tri) > 1.2*r or max(p[2] for p in tri) < -1.2*r):
                continue
            # A solid axle through the hub is part of the running gear.
            if all(hypot(y, z) < .20 * r for _, y, z in tri):
                continue
            yield mat, tri


def check(path):
    design = runpy.run_path(str(path))
    g = design.get("_BusShell", Geometry)(design["SPEC"], design.get("flank"))
    if g.spec["id"] == "mesa_suntrail":
        design["_underbody"](g, False)
        design["_floor"](g)
        design["_seats"](g)
    else:
        build_fenders(g)
        build_deck(g)
        _interior(g, g.spec)
    if g.external_fenders or len(g.fenders) < 2:
        design["detail"](g)
    width, planes = _envelope(g.spec)
    r = g.spec["radius"]
    up, lock, rear = wheel_travel(g)
    if not 0 < lock <= up <= .27 * r + 1e-5 or not 0 < rear <= .27 * r + 1e-5:
        raise ValueError(f"{path.stem}: invalid travel {(up, lock, rear)}")
    front, back = g.spec["axles"]
    base = back - front
    # Match handling.gd, wheel.gd and the visual stops in rig.gd.
    steer = radians(clamp(35. + (base - 2.7) * 3., 32., 41.))
    for axle in (front, back):
        triangles = list(_triangles(g, axle))
        if not triangles:
            raise ValueError(f"{path.stem}: no wheel housing at axle {axle}")
        for step in (range(-16, 17) if axle == front else (0,)):
            tangent = tan(steer * step / 16)
            theta = atan(base * tangent / (base - g.track * .5 * tangent))
            u, v = cos(theta), sin(theta)
            top = lerp(up, lock, smooth(0, .174, abs(v))) if axle == front else rear
            for mat, tri in triangles:
                local = [(u*x + v*z, y, u*z - v*x) for x, y, z in tri]
                if not _clear(*local, -.38*r, top, width, planes):
                    raise ValueError(f"{path.stem}: {mat}, axle {axle}, steering {step}/16, {tri}")


if __name__ == "__main__":
    paths = [DESIGNS / (name + ".py") for name in sys.argv[1:]] or sorted(DESIGNS.glob("*.py"))
    tested = 0
    for path in paths:
        if not path.stem.startswith("_"):
            check(path)
            tested += 1
    print(f"WHEEL_CLEARANCE_CHECK {tested} models, 33 steering positions, {MARGIN * 1000:g} mm margin")
