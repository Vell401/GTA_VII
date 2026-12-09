"""Rounded, metre-scale marine fittings for architecture.geometry.Model."""
from math import atan2, cos, dist, pi, radians, sin, tan, tau

from architecture.geometry import cross, normalized, subtract


def _dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def _transport(normal, before, after):
    """Carry a radial direction by the shortest rotation between two tangents."""
    axis = cross(before, after)
    cosine = _dot(before, after)
    if cosine > -1 + 1e-8:
        first = cross(axis, normal)
        second = cross(axis, first)
        normal = tuple(n + a + b / (1 + cosine) for n, a, b in zip(normal, first, second))
    # At a hairpin the old normal also supplies a consistent half-turn axis.
    error = _dot(normal, after)
    return normalized(tuple(n - error * t for n, t in zip(normal, after)))


def tube(m, mat, points, radius, sides=12, closed=False):
    """Sweep a circular rail, hose or wire along a 3D polyline and cap open ends."""
    if radius <= 0 or sides < 3:
        raise ValueError("A tube needs a positive radius and at least three sides")
    path = []
    for point in points:
        if not path or dist(path[-1], point) > 1e-8:
            path.append(tuple(point))
    if closed and len(path) > 1 and dist(path[0], path[-1]) <= 1e-8:
        path.pop()
    if len(path) < (3 if closed else 2):
        return

    count = len(path)
    spans = count if closed else count - 1
    along = [normalized(subtract(path[(i+1) % count], path[i])) for i in range(spans)]
    tangents = []
    for i in range(count):
        if not closed and i in (0, count - 1):
            tangents.append(along[0] if i == 0 else along[-1])
        else:
            bisector = normalized(tuple(a + b for a, b in zip(along[i-1], along[i])))
            tangents.append(bisector or along[i])

    first = tangents[0]
    reference = (0, 1, 0) if abs(first[1]) < .9 else (0, 0, 1)
    axes = [normalized(cross(first, reference))]
    for i in range(1, count):
        span_normal = _transport(axes[-1], tangents[i-1], along[i-1])
        axes.append(_transport(span_normal, along[i-1], tangents[i]))
    distances = [0.0]
    for i in range(1, count):
        distances.append(distances[-1] + dist(path[i-1], path[i]))
    twist_per_metre = 0.0
    if closed:
        span_normal = _transport(axes[-1], tangents[-1], along[-1])
        returned = _transport(span_normal, along[-1], first)
        angle = atan2(_dot(first, cross(returned, axes[0])), _dot(returned, axes[0]))
        twist_per_metre = angle / (distances[-1] + dist(path[-1], path[0]))

    rings = []
    normals = []
    for point, tangent, axis, distance in zip(path, tangents, axes, distances):
        other = cross(tangent, axis)
        phase = twist_per_metre * distance
        angles = [tau * j / sides + phase for j in range(sides)]
        radial = [tuple(a*cos(t) + b*sin(t) for a, b in zip(axis, other)) for t in angles]
        normals.append(radial)
        rings.append([tuple(x + radius * n for x, n in zip(point, direction)) for direction in radial])
    for i in range(spans):
        k = (i+1) % count
        for j in range(sides):
            h = (j+1) % sides
            m._face(mat, (rings[i][j], rings[i][h], rings[k][h], rings[k][j]),
                    normals=(normals[i][j], normals[i][h], normals[k][h], normals[k][j]))
    if not closed:
        for j in range(sides):
            h = (j+1) % sides
            m.tri(mat, path[0], rings[0][h], rings[0][j])
            m.tri(mat, path[-1], rings[-1][j], rings[-1][h])


def ellipsoid(m, mat, center, radii, segments=24, rings=12):
    """Ellipsoid with analytic surface normals and single vertices at the poles."""
    if min(radii) <= 0 or segments < 3 or rings < 2:
        raise ValueError("Invalid ellipsoid dimensions or subdivision count")
    parallels = []
    for i in range(1, rings):
        latitude = pi * (i / rings - .5)
        row = []
        for j in range(segments):
            azimuth = tau * j / segments
            unit = (cos(latitude)*cos(azimuth), sin(latitude), cos(latitude)*sin(azimuth))
            point = tuple(c + r * n for c, r, n in zip(center, radii, unit))
            normal = normalized(tuple(n / r for n, r in zip(unit, radii)))
            row.append((point, normal))
        parallels.append(row)
    x, y, z = center
    bottom = ((x, y-radii[1], z), (0, -1, 0))
    top = ((x, y+radii[1], z), (0, 1, 0))
    for j in range(segments):
        h = (j+1) % segments
        faces = [(bottom, parallels[0][j], parallels[0][h]),
                 (parallels[-1][j], top, parallels[-1][h])]
        for low, high in zip(parallels, parallels[1:]):
            faces.append((low[j], high[j], high[h], low[h]))
        for face in faces:
            positions, normals = zip(*face)
            m._face(mat, positions, normals=normals)


def rounded_box(m, mat, center, size, radius, yaw=0.0):
    """Solid flat-sided box with cylindrical edge fillets and spherical corners."""
    if min(size) <= 0 or radius < 0:
        raise ValueError("Invalid rounded box dimensions")
    if radius == 0:
        m.box(mat, center, size, yaw)
        return
    half = tuple(span * .5 for span in size)
    radius = min(radius, min(half))
    core = tuple(h - radius for h in half)
    angle = radians(yaw)
    c, s = cos(angle), sin(angle)

    def rotate(vector):
        x, y, z = vector
        return x*c + z*s, y, z*c - x*s

    def fillet(local):
        closest = tuple(max(-k, min(k, p)) for p, k in zip(local, core))
        normal = normalized(subtract(local, closest))
        turned = rotate(tuple(p + radius * n for p, n in zip(closest, normal)))
        return tuple(v + d for v, d in zip(center, turned)), rotate(normal)

    grids = []
    for h, k in zip(half, core):
        stops = {h, k, -h, -k}
        if radius >= .025:
            shoulder = k + radius * tan(pi/8)
            stops.update((shoulder, -shoulder))
        grids.append(sorted(stops))
    for axis in range(3):
        u, v = (axis+1) % 3, (axis+2) % 3
        for sign in (-1, 1):
            rows = []
            for a in grids[u]:
                row = []
                for b in grids[v]:
                    local = [0.0, 0.0, 0.0]
                    local[axis], local[u], local[v] = sign*half[axis], a, b
                    row.append(fillet(local))
                rows.append(row)
            for low, high in zip(rows, rows[1:]):
                for j in range(len(low)-1):
                    face = (low[j], high[j], high[j+1], low[j+1])
                    positions, normals = zip(*(face if sign > 0 else reversed(face)))
                    m._face(mat, positions, normals=normals)
