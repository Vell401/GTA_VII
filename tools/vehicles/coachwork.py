"""Surface-conforming geometry for artist-authored panels, trim and fascia recesses.

Contours use metres in their sampler's local coordinates. +gap moves out of the
body. Artwork owns its materials, fit, outline and section, including light optics.
"""
from math import ceil, cos, hypot, sin, tau

from geometry import Geometry, _flank_bands, cross, lerp, oriented_normal, sub


def end_surface(g, end, side=1):
    """Sample (x, y, gap) on the face. side=-1 mirrors the designer's X coordinates."""
    def sample(x, y, gap=0):
        return g.end_point(end, side * x, y, gap)
    return sample


def side_surface(g, side):
    """Sample (z, y, gap) on a body flank."""
    def sample(z, y, gap=0):
        return g.side_point(z, y, side, gap)
    return sample


def distant_side_surface(g, side):
    """Sample the reduced door skin between the arches.

    The proxy joins its rocker and shoulder bands with straight chords.
    A graphic on the deep pressing of the original door would be buried.
    """
    def sample(z, y, gap=0):
        top = g.body(z)[1]
        bands = _flank_bands(g, z, g.sill, True)
        t = (y - g.sill) / (top - g.sill)
        for a, b in zip(bands, bands[1:]):
            if t <= b:
                break
        x0 = g.side_point(z, lerp(g.sill, top, a))[0]
        x1 = g.side_point(z, lerp(g.sill, top, b))[0]
        return side * (lerp(x0, x1, (t - a) / (b - a)) + gap), y, z
    return sample


def distant_flanks(g, detail, panel):
    """Cluster the other fittings, then fit each side to the reduced skin."""
    from bake import distant_detail
    fittings = Geometry(g.spec, g.flank)
    detail(fittings, sides=False)
    distant_detail(g, fittings)
    for side in (-1, 1):
        panel(g, side, distant=True)


def deck_surface(g, side=1):
    """Sample (z, x, gap) on the bonnet or rear deck."""
    def sample(z, x, gap=0):
        return g.deck_point(z, side * x, gap)
    return sample


def ellipse(rx, ry, count=20):
    """A local XY outline for a circular or oval lens, socket or cutout."""
    if rx <= 0 or ry <= 0 or count < 3:
        raise ValueError("An ellipse requires positive radii and at least three vertices")
    return [(rx * cos(tau * i / count), ry * sin(tau * i / count)) for i in range(count)]


def _turn(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def _area2(points):
    return sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(points, points[1:] + points[:1]))


def _points(path):
    points = []
    for p in path:
        p = tuple(p)
        if not points or p != points[-1]:
            points.append(p)
    return points


def _edges(points, closed=True):
    return zip(points, points[1:] + (points[:1] if closed else []))


def _triangulate(outline):
    # Ear clipping keeps a concave lamp or grille inside its silhouette.
    points = _points(outline)
    if len(points) > 1 and points[0] == points[-1]:
        points.pop()
    epsilon = 1e-13
    if len(points) < 3 or abs(_area2(points)) < epsilon:
        return
    if _area2(points) < 0:
        points.reverse()
    if all(_turn(points[i - 1], p, points[(i + 1) % len(points)]) >= -epsilon
           for i, p in enumerate(points)):
        middle = tuple(sum(p[axis] for p in points) / len(points) for axis in (0, 1))
        for a, b in _edges(points):
            yield middle, a, b
        return
    while len(points) > 3:
        for i, b in enumerate(points):
            j, k = (i - 1) % len(points), (i + 1) % len(points)
            a, c = points[j], points[k]
            if _turn(a, b, c) <= epsilon:
                continue
            blocked = any(_turn(a, b, p) >= -epsilon and _turn(b, c, p) >= -epsilon
                          and _turn(c, a, p) >= -epsilon
                          for n, p in enumerate(points) if n not in (j, i, k))
            if not blocked:
                yield a, b, c
                points.pop(i)
                break
        else:
            raise ValueError("A panel outline must be a simple polygon")
    yield tuple(points)


def _skin_normal(surface, p, gap, outward):
    a, b = p
    da = sub(surface(a + .0007, b, gap), surface(a - .0007, b, gap))
    db = sub(surface(a, b + .0007, gap), surface(a, b - .0007, gap))
    return oriented_normal(da, db, outward)


def patch(g, mat, outline, surface, gap, outward, *, max_step=.12):
    """Fill a simple local contour, sampling the skin throughout its interior.

    Longest-edge subdivision also fits long narrow graphics across changing
    curvature. Adjacent triangles sample shared edges at the same midpoints.
    """
    if max_step <= 0:
        raise ValueError("max_step must be positive")
    pending = list(_triangulate(outline))
    vertices = {}
    normals = {}
    smooth = mat in ("paint", "accent", "metal", "carbon", "chrome")
    while pending:
        tri = pending.pop()
        lengths = [hypot(a[0] - b[0], a[1] - b[1]) for a, b in
                   ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0]))]
        i = lengths.index(max(lengths))
        if lengths[i] > max_step:
            a, b, c = tri[i], tri[(i + 1) % 3], tri[(i + 2) % 3]
            midpoint = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            pending.extend(((a, midpoint, c), (midpoint, b, c)))
            continue
        for p in tri:
            if p not in vertices:
                vertices[p] = surface(*p, gap)
                if smooth:
                    normals[p] = _skin_normal(surface, p, gap, outward)
        g.tri(mat, *(vertices[p] for p in tri), outward,
              tuple(normals[p] for p in tri) if smooth else None)


def _mix(a, b, t):
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def stripe(g, mat, path, width, surface, gap, outward, *, max_step=.12, closed=False):
    """A continuous ribbon of total local width, with shared mitered corners."""
    if max_step <= 0:
        raise ValueError("max_step must be positive")
    points = _points(path)
    if closed and len(points) > 1 and points[0] == points[-1]:
        points.pop()
    if len(points) < (3 if closed else 2) or width <= 0:
        return
    # Long chords of narrow shut lines can sink under a curved panel.
    if 0 < gap <= .008 and width <= .022 and max_step <= .12:
        max_step = min(max_step, .037)
    normals = []
    for a, b in _edges(points, closed):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dy)
        normals.append((-dy / length, dx / length))
    edges = []
    for i, (x, y) in enumerate(points):
        a = normals[(i - 1) % len(normals)] if closed or i > 0 else normals[0]
        b = normals[i % len(normals)] if closed or i < len(normals) else normals[-1]
        # Bound the miter at a sharp reversal so a narrow seal keeps its footprint.
        scale = width * .5 / max(.30, 1 + a[0] * b[0] + a[1] * b[1])
        ox, oy = (a[0] + b[0]) * scale, (a[1] + b[1]) * scale
        edges.append(((x - ox, y - oy), (x + ox, y + oy)))
    for a, b in _edges(edges, closed):
        length = max(hypot(p[0] - q[0], p[1] - q[1]) for p, q in zip(a, b))
        count = max(1, ceil(length / max_step))
        old = [surface(*p, gap) for p in a]
        for i in range(1, count + 1):
            row = [surface(*_mix(p, q, i / count), gap) for p, q in zip(a, b)]
            g.quad(mat, old[0], old[1], row[1], row[0], outward)
            old = row


def end_inset(g, end, side, cx, cy, outline, layers, ground, *, base_gap=.003, max_step=.12):
    """Sweep a lamp bezel, duct return or other custom section into an end face.

    The local XY outline surrounds (0, 0). Each layer supplies (x_scale, y_scale,
    gap, material) for the next rim and the strip leading to it. The last rim
    encloses the ground material. Both the contour and interior follow the body.
    """
    if not layers or max_step <= 0:
        raise ValueError("An inset needs at least one layer and a positive max_step")
    points = _points(outline)
    if len(points) > 1 and points[-1] == points[0]:
        points.pop()
    if len(points) < 3:
        return
    if _area2(points) * side * end < 0:
        points.reverse()
    sampled = []
    scale = max(1, max(max(abs(sx), abs(sy)) for sx, sy, _, _ in layers))
    for a, b in _edges(points):
        count = max(1, ceil(scale * hypot(a[0] - b[0], a[1] - b[1]) / max_step))
        sampled.extend(_mix(a, b, i / count) for i in range(count))
    face = end_surface(g, end, side)
    outer = [face(cx + x, cy + y, base_gap) for x, y in sampled]
    for sx, sy, gap, material in layers:
        inner = [face(cx + sx * x, cy + sy * y, gap) for x, y in sampled]
        for i in range(len(sampled)):
            j = (i + 1) % len(sampled)
            # Winding also orients purely axial walls when two scales coincide.
            normal = cross(sub(outer[j], outer[i]), sub(inner[i], outer[i]))
            g.quad(material, outer[i], outer[j], inner[j], inner[i], normal)
        outer = inner
    # Keep every vertex shared with the last rim, including collinear local
    # samples that lie on a curve after the contour is mapped onto the car.
    floor = [(cx + sx * x, cy + sy * y) for x, y in sampled]
    patch(g, ground, floor, face, gap, (0, 0, end), max_step=max_step)
