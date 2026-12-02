"""Metre-scale, right-handed vehicle surfaces. All faces leave this module CCW."""
from bisect import bisect_right
from math import ceil, cos, exp, pi, sin, sqrt, tau


def add(a, b):
    return a[0] + b[0], a[1] + b[1], a[2] + b[2]


def sub(a, b):
    return a[0] - b[0], a[1] - b[1], a[2] - b[2]


def mul(a, k):
    return a[0] * k, a[1] * k, a[2] * k


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def unit(v):
    length = sqrt(dot(v, v))
    return mul(v, 1.0 / length) if length > 1e-14 else (0.0, 1.0, 0.0)


def lerp(a, b, t):
    return a + (b - a) * t


def clamp(x, a=0.0, b=1.0):
    return min(b, max(a, x))


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3.0 - 2.0 * t)


def samples(a, b, step):
    spans = max(1, ceil(abs(b - a) / step))
    return [lerp(a, b, i / spans) for i in range(spans + 1)]


def divisions(values, step):
    keys = sorted(set(round(v, 7) for v in values))
    points = []
    for a, b in zip(keys, keys[1:]):
        points.extend(samples(a, b, step)[:-1])
    return points + keys[-1:]


class Profile:
    """Shape-preserving piecewise cubic over irregular longitudinal stations."""

    def __init__(self, rows):
        self.z = [r[0] for r in rows]
        self.values = [tuple(r[1:]) for r in rows]
        spans = [b - a for a, b in zip(self.z, self.z[1:])]
        if not spans or min(spans) <= 0:
            raise ValueError(f"Profile needs increasing stations: {rows}")
        slopes = [tuple((b - a) / h for a, b in zip(left, right))
                  for left, right, h in zip(self.values, self.values[1:], spans)]
        self.tangents = [slopes[0]]
        for i in range(1, len(slopes)):
            w1, w2 = 2 * spans[i] + spans[i - 1], spans[i] + 2 * spans[i - 1]
            self.tangents.append(tuple((w1 + w2) / (w1 / a + w2 / b) if a * b > 0 else 0
                                       for a, b in zip(slopes[i - 1], slopes[i])))
        self.tangents.append(slopes[-1])

    def __call__(self, z):
        i = min(len(self.z) - 2, max(0, bisect_right(self.z, z) - 1))
        span = self.z[i + 1] - self.z[i]
        t = clamp((z - self.z[i]) / span)
        t2, t3 = t * t, t * t * t
        h0, h1 = 2 * t3 - 3 * t2 + 1, -2 * t3 + 3 * t2
        m0, m1 = span * (t3 - 2 * t2 + t), span * (t3 - t2)
        return tuple(h0 * a + h1 * b + m0 * da + m1 * db for a, b, da, db in
                     zip(self.values[i], self.values[i + 1], self.tangents[i], self.tangents[i + 1]))


class Surface:
    def __init__(self):
        self.positions = []
        self.normals = []
        self.indices = []
        self.vertex_ids = {}

    def vertex(self, point, normal):
        key = (tuple(point), tuple(normal))
        index = self.vertex_ids.get(key)
        if index is None:
            index = len(self.positions)
            self.vertex_ids[key] = index
            self.positions.append(key[0])
            self.normals.append(key[1])
        self.indices.append(index)


FLANK_SECTION = Profile([
    (0.00, 0.910), (0.055, 0.944), (0.16, 0.960), (0.38, 0.969),
    (0.68, 0.986), (0.80, 1.000), (0.91, 0.990), (1.00, 0.940),
])


class Geometry:
    def __init__(self, spec, flank=None):
        self.spec = spec
        self.parts = {}
        self.body = Profile(spec["body"])
        self.cabin = Profile(spec["cabin"])
        self.flank = flank
        self.sill = spec.get("clearance", spec["radius"] * 0.56)
        self.arch = spec.get("arch_radius", spec["radius"] + 0.045)
        self.track = spec.get("track", spec["width"] - spec["tire"] - 0.06)
        self.front, self.rear = self.body.z[0], self.body.z[-1]
        self.cowl, self.tailglass = self.cabin.z[0], self.cabin.z[-1]
        lifts = [r[2] - r[1] for r in spec["cabin"]]
        header_rows = [r[0] for r, h in zip(spec["cabin"], lifts) if h >= max(lifts) * 0.76]
        self.header = spec.get("windshield_end", header_rows[0])
        self.backlight = spec.get("rear_glass_start", header_rows[-1])
        # A coach can request just the front pane while building its own
        # enclosed saloon. Shared seat rows identify the open passenger cars.
        self.exposed_windscreen = spec.get("exposed_windscreen",
                                           spec.get("roof") == "open" and bool(spec["seats"]))

    def tri(self, mat, a, b, c, outward, normals=None):
        face = cross(sub(b, a), sub(c, a))
        if dot(face, face) < 1e-21:
            return
        points = (a, b, c)
        if dot(face, outward) < 0:
            points = (a, c, b)
            face = mul(face, -1)
            if normals is not None:
                normals = normals[0], normals[2], normals[1]
        if normals is None:
            normals = (unit(face),) * 3
        surface = self.parts.get(mat)
        if surface is None:
            surface = self.parts[mat] = Surface()
        for p, n in zip(points, normals):
            surface.vertex(p, n)

    def quad(self, mat, a, b, c, d, outward, normals=None):
        if normals is None:
            aggregate = add(cross(sub(b, a), sub(c, a)), cross(sub(c, a), sub(d, a)))
            normal = unit(mul(aggregate, -1) if dot(aggregate, outward) < 0 else aggregate)
            normals = (normal,) * 4
        self.tri(mat, a, b, c, outward, normals[:3])
        self.tri(mat, a, c, d, outward, (normals[0], normals[2], normals[3]))

    def sheet(self, mat, grid, outward):
        """A rectangular grid of (position, normal) pairs; outward can be a callable."""
        for row0, row1 in zip(grid, grid[1:]):
            for j in range(len(row0) - 1):
                corners = (row0[j], row1[j], row1[j + 1], row0[j + 1])
                points, normals = zip(*corners)
                orient = outward(points[0]) if callable(outward) else outward
                self.quad(mat, *points, orient, normals)

    def box(self, mat, center, size, bevel=0):
        h = tuple(abs(s) * 0.5 for s in size)
        if min(h) <= 0:
            return
        r = min(bevel, min(h) * 0.93)
        core = tuple(v - r for v in h)
        for axis in range(3):
            j, k = (axis + 1) % 3, (axis + 2) % 3
            us = (-h[j], -core[j], core[j], h[j]) if r else (-h[j], h[j])
            vs = (-h[k], -core[k], core[k], h[k]) if r else (-h[k], h[k])
            for side in (-1, 1):
                outward = [0, 0, 0]
                outward[axis] = side
                grid = []
                for u in us:
                    row = []
                    for v in vs:
                        p = [0, 0, 0]
                        p[axis], p[j], p[k] = side * h[axis], u, v
                        n = tuple(outward)
                        if r:
                            nearest = tuple(clamp(x, -c, c) for x, c in zip(p, core))
                            n = unit(sub(p, nearest))
                            p = add(nearest, mul(n, r))
                        row.append((add(p, center), n))
                    grid.append(row)
                self.sheet(mat, grid, outward)

    def cylinder(self, mat, a, b, radius, segments=12):
        if radius <= 0 or a == b:
            return
        axis = unit(sub(b, a))
        ref = (0, 1, 0) if abs(axis[1]) < 0.9 else (0, 0, 1)
        right = unit(cross(axis, ref))
        up = cross(axis, right)
        ring = [add(mul(right, cos(i * tau / segments)), mul(up, sin(i * tau / segments)))
                for i in range(segments)]
        for i, n0 in enumerate(ring):
            n1 = ring[(i + 1) % segments]
            low0, low1 = add(a, mul(n0, radius)), add(a, mul(n1, radius))
            top0, top1 = add(b, mul(n0, radius)), add(b, mul(n1, radius))
            self.quad(mat, low0, low1, top1, top0, n0, (n0, n1, n1, n0))
            self.tri(mat, a, low0, low1, mul(axis, -1), (mul(axis, -1),) * 3)
            self.tri(mat, b, top0, top1, axis, (axis,) * 3)

    def beam(self, mat, a, b, radius):
        self.cylinder(mat, a, b, radius, 8)

    def ellipsoid(self, mat, center, radii, segments=16, rings=8):
        if min(radii) <= 0:
            return
        grid = []
        for i in range(rings + 1):
            lat = -pi / 2 + pi * i / rings
            row = []
            for j in range(segments + 1):
                lon = tau * (j % segments) / segments
                v = (cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
                p = tuple(o + r * d for o, r, d in zip(center, radii, v))
                n = unit(tuple(d / r for d, r in zip(v, radii)))
                row.append((p, n))
            grid.append(row)
        for r0, r1 in zip(grid, grid[1:]):
            for j in range(segments):
                corners = r0[j], r0[j + 1], r1[j + 1], r1[j]
                points, normals = zip(*corners)
                self.quad(mat, *points, add(normals[0], normals[2]), normals)

    def loft(self, mat, rows):
        """Rounded rectangular sections (z, half-width, lower Y, upper Y)."""
        profile = Profile(rows)
        stations = divisions(profile.z, max(0.13, (profile.z[-1] - profile.z[0]) / 12))
        section = [(0.00, 1.00), (0.76, 0.99), (0.94, 0.91), (1.00, 0.70),
                   (1.00, 0.29), (0.94, 0.09), (0.76, 0.01), (0.00, 0.00),
                   (-0.76, 0.01), (-0.94, 0.09), (-1.00, 0.29), (-1.00, 0.70),
                   (-0.94, 0.91), (-0.76, 0.99)]

        def point(z, j):
            w, low, high = profile(z)
            x, t = section[j % len(section)]
            return x * w, lerp(low, high, t), z

        grid = []
        for z in stations:
            row = []
            for j in range(len(section)):
                dz = sub(point(z + 0.001, j), point(z - 0.001, j))
                du = sub(point(z, j + 1), point(z, j - 1))
                n = unit(cross(dz, du))
                row.append((point(z, j), n))
            grid.append(row + row[:1])
        for r0, r1 in zip(grid, grid[1:]):
            for j in range(len(section)):
                points, normals = zip(r0[j], r1[j], r1[j + 1], r0[j + 1])
                self.quad(mat, *points, add(normals[0], normals[2]), normals)
        for side, row in ((-1, grid[0]), (1, grid[-1])):
            ring = [v[0] for v in row]
            center = (0, (ring[0][1] + ring[7][1]) / 2, ring[0][2])
            for a, b in zip(ring, ring[1:]):
                self.tri(mat, center, a, b, (0, 0, side))

    def _bumper_z(self, z, x, y, w, shoulder):
        t = clamp((y - self.sill) / max(0.12, shoulder - self.sill))
        crossfall = min(abs(x) / max(w, 0.1), 1.16) ** 2.3
        fore = 1 - smooth(self.front, self.front + 0.37, z)
        aft = smooth(self.rear - 0.31, self.rear, z)
        return z + fore * (0.12 * crossfall + 0.070 * (t - 0.39) ** 2) - aft * (
            0.088 * crossfall + 0.057 * (t - 0.37) ** 2)

    def side_point(self, z, y, side=1, gap=0):
        w, shoulder, _ = self.body(z)
        t = clamp((y - self.sill) / max(0.1, shoulder - self.sill))
        x = w * FLANK_SECTION(t)[0]
        for axle in self.spec["axles"]:
            dz, dy = z - axle, max(0, y - self.spec["radius"])
            distance = sqrt(dz * dz + dy * dy) - self.arch
            x += 0.016 * exp(-((distance - 0.025) / 0.078) ** 2) * sin(pi * t)
        if self.flank:
            x += self.flank(z, t) * sin(pi * t)
        return side * (x + gap), y, self._bumper_z(z, x, y, w, shoulder)

    def deck_point(self, z, x, gap=0):
        w, shoulder, deck = self.body(z)
        fraction = clamp(abs(x) / max(0.01, w * 0.94))
        y = lerp(deck, shoulder, fraction ** 2.35)
        return x, y + gap, self._bumper_z(z, x, y, w, shoulder)

    def end_point(self, end, x, y, gap=0):
        z = self.front if end < 0 else self.rear
        w, shoulder, _ = self.body(z)
        return x, y, self._bumper_z(z, x, y, w, shoulder) + end * gap

    def _roof_crown(self, base, top):
        return min(0.063, max(0, top - base) * 0.105)

    def cabin_side(self, z, t, side=1, gap=0):
        base, top, lower, upper = self.cabin(z)
        rail = top - self._roof_crown(base, top)
        x = lerp(lower, upper, t) + min(0.028, max(0, rail - base) * 0.08) * sin(pi * t)
        return side * (x + gap), lerp(base, rail, t), z

    def cabin_top(self, z, u, gap=0):
        base, top, _, upper = self.cabin(z)
        crown = self._roof_crown(base, top)
        midpoint = (self.cowl + self.tailglass) * 0.5
        bow = lerp(-0.072, 0, smooth(self.cowl, midpoint, z)) + 0.064 * smooth(midpoint, self.tailglass, z)
        return u * upper, top - crown * abs(u) ** 2.6 + gap, z + bow * (1 - u * u)


def oriented_normal(a, b, toward):
    n = unit(cross(a, b))
    return mul(n, -1) if dot(n, toward) < 0 else n


def parametric(g, mat, axis0, axis1, point, toward):
    """Tangent-derived normals keep curved highlights continuous across panel edges."""
    def vertex(a, b):
        p = point(a, b)
        da = sub(point(a + 0.0007, b), point(a - 0.0007, b))
        db = sub(point(a, b + 0.0007), point(a, b - 0.0007))
        return p, oriented_normal(da, db, toward)
    grid = [[vertex(a, b) for b in axis1] for a in axis0]
    g.sheet(mat, grid, toward)


def build_fenders(g, distant=False):
    """The skin terminates at the arch. Its inward return forms the wheel tub."""
    spec, r, arch = g.spec, g.spec["radius"], g.arch
    bounds = [g.front, g.rear]
    for axle in spec["axles"]:
        bounds.extend((axle - arch, axle + arch))
    bounds.sort()
    lips = spec.get("arch_material", "paint")
    bands = (0, 0.16, 0.68, 0.83, 1) if distant else (0, 0.055, 0.16, 0.29, 0.45, 0.68, 0.80, 0.91, 1)
    for start, finish in zip(bounds, bounds[1:]):
        if start >= finish or start < g.front - 1e-6 or finish > g.rear + 1e-6:
            continue
        middle = (start + finish) * 0.5
        axle = next((a for a in spec["axles"] if abs(a - middle) < arch), None)
        if axle is None:
            zs = divisions([start, finish] + [z for z in g.body.z if start < z < finish],
                           0.64 if distant else 0.17)
        else:
            pieces = 8 if distant else 24
            zs = [axle - arch * cos(pi * j / pieces) for j in range(pieces + 1)]

        def lower(z):
            return g.sill if axle is None else r + sqrt(max(0, arch * arch - (z - axle) ** 2))

        for side in (-1, 1):
            grid = []
            liner = []
            inner = side * (g.track * 0.5 - spec["tire"] * 0.5 - 0.048)
            for z in zs:
                shoulder = g.body(z)[1]
                low = lower(z)
                edge = g.side_point(z, low, side)
                liner.append((edge, (inner, low, edge[2]), (inner, g.sill, edge[2])))
                row = []
                for t in bands:
                    y = max(low, lerp(g.sill, shoulder, t))
                    p = g.side_point(z, y, side)
                    dz = sub(g.side_point(z + 0.001, y, side), g.side_point(z - 0.001, y, side))
                    dy = sub(g.side_point(z, y + 0.001, side), g.side_point(z, y - 0.001, side))
                    row.append((p, oriented_normal(dz, dy, (side, 0, 0))))
                grid.append(row)
            g.sheet("paint", grid, (side, 0, 0))
            for a, b in zip(liner, liner[1:]):
                if axle is not None:
                    toward = (0, r - (a[0][1] + b[0][1]) * 0.5, axle - (a[0][2] + b[0][2]) * 0.5)
                else:
                    toward = (0, -1, 0)
                g.quad("rubber", a[0], a[1], b[1], b[0], toward)
                if axle is not None:
                    g.quad("dark", a[1], a[2], b[2], b[1], (side, 0, 0))
            if axle is not None:
                for j, depth in ((0, 1), (-1, -1)):
                    p, q, floor = liner[j]
                    g.quad("rubber", p, q, floor, g.side_point(zs[j], g.sill, side), (0, 0, depth))
                if not distant:
                    # The turned arch flange catches a continuous line of sky.
                    def lip(theta, width):
                        rad = arch + width
                        z, y = axle - rad * cos(theta), r + rad * sin(theta)
                        return g.side_point(z, y, side, gap=0.003 + 0.005 * sin(pi * width / 0.024))
                    parametric(g, lips, samples(0, pi, pi / 24), [0, 0.012, 0.024], lip, (side, 0, 0))

    inner = g.track * 0.5 - spec["tire"] * 0.5 - 0.048
    g.quad("dark", (-inner, g.sill, g.front + 0.02), (inner, g.sill, g.front + 0.02),
           (inner, g.sill, g.rear - 0.02), (-inner, g.sill, g.rear - 0.02), (0, -1, 0))


def build_ends(g, distant=False):
    for end, z in ((-1, g.front), (1, g.rear)):
        w, shoulder, _ = g.body(z)

        def point(u, v):
            side_y = lerp(g.sill, shoulder, v)
            width = g.side_point(z, side_y)[0]
            rise = g.deck_point(z, u * w * 0.94)[1] - shoulder
            return g.end_point(end, u * width, side_y + rise * v * v)

        us = [-1, -0.75, -0.4, 0, 0.4, 0.75, 1] if distant else samples(-1, 1, 0.125)
        vs = [0, 0.16, 0.68, 0.83, 1] if distant else [0, 0.055, 0.16, 0.29, 0.45, 0.68, 0.80, 0.91, 1]
        parametric(g, "paint", us, vs, point, (0, 0, end))


def passenger_lining(g, zs, lip, side):
    """Close one half of the passenger tub, including the front and rear bulkheads."""
    floor = max(g.sill + .055, min(g.cabin(z)[0] for z in g.spec["seats"]) - .60)
    well_x = g.track * .5 - g.spec["tire"] * .5 - .065
    r = g.spec["radius"]
    # Height above the carpet as a fraction of card depth, then the inset
    # from the glass channel. The shoulder insert sits behind the armrest.
    section = ((.962, .020), (.820, .045), (.650, .060), (.49, .044),
               (.16, .066), (.055, .081), (0, .108))
    fabrics = ("rubber", "leather", g.spec.get("trim", "leather"), "leather",
               "dark", "dark", "rubber")
    rings = []
    for z, rail in zip(zs, lip):
        sill = g.cabin_side(z, 0, side)
        edge = abs(rail[0])
        ring = [sill]
        for t, inset in section:
            y = lerp(floor, rail[1], t)
            # The panels turn inward around longitudinally overlapping wheel
            # tubs and follow any recesses sculpted into the outer door skin.
            width = min(edge - inset, abs(g.side_point(z, y, side)[0]) - .025)
            radial = min(sqrt((z - axle) ** 2 + max(0, y - r) ** 2) for axle in g.spec["axles"])
            blend = smooth(g.arch + .060, g.arch + .175, radial)
            width = lerp(min(width, well_x), width, blend)
            ring.append((side * width, y, rail[2]))
        rings.append(ring)

    for a, b in zip(rings, rings[1:]):
        for i, mat in enumerate(fabrics):
            g.quad(mat, a[i], b[i], b[i + 1], a[i + 1], (-side, .12, 0))
        p, q = a[-1], b[-1]
        g.quad("rubber", p, q, (0, floor, q[2]), (0, floor, p[2]), (0, 1, 0))

    for z, ring, facing in ((zs[0], rings[0], 1), (zs[-1], rings[-1], -1)):
        if abs(z - g.cowl) > .0001 and abs(z - g.tailglass) > .0001:
            continue
        # The upper flange meets the actual cowl or luggage deck. Keep the
        # bulkhead on the cabin side of any separate cargo bed or step opening.
        sill = ring[0]
        outer_deck = g.deck_point(z, sill[0])
        previous = None
        for u in (0, .25, .50, .75, 1):
            x, y, depth = g.deck_point(z, sill[0] * u)
            cross_section = [(x, y + (sill[1] - outer_deck[1]) * u * u,
                              depth + (sill[2] - outer_deck[2]) * u * u)]
            cross_section.extend((p[0] * u, p[1], lerp(z, p[2], u)) for p in ring[1:])
            if previous:
                for i in range(len(ring) - 1):
                    g.quad("leather" if i < 4 else "rubber", previous[i], cross_section[i],
                           cross_section[i + 1], previous[i + 1], (0, 0, facing))
            previous = cross_section


def build_deck(g, distant=False):
    holes = g.spec.get("deck_open", [])
    bounds = {g.front, g.rear, g.cowl, g.tailglass}
    for a, b, _ in holes:
        bounds.update((max(g.front, a), min(g.rear, b)))
    bounds = sorted(z for z in bounds if g.front <= z <= g.rear)
    for start, end in zip(bounds, bounds[1:]):
        mid = (start + end) / 2
        cabin = g.cowl <= mid <= g.tailglass
        cut = max((hw for a, b, hw in holes if a <= mid <= b), default=0.0)
        if end - start < 0.0001:
            continue
        zs = divisions([start, end] + [z for z in g.body.z + g.cabin.z if start < z < end],
                       0.59 if distant else 0.16)
        for side in (-1, 1):
            def deck(z, t):
                edge = g.body(z)[0] * 0.94
                base, _, low_w, _ = g.cabin(z)
                opening = min(edge - 0.004, max(cut, low_w if cabin else 0))
                x = lerp(opening, edge, t)
                p = g.deck_point(z, side * x)
                if cabin and low_w >= cut and t < 1:
                    sill_rise = base - g.deck_point(z, side * opening)[1]
                    return p[0], p[1] + sill_rise * (1 - smooth(0, 1, t)), p[2]
                return p
            ts = [0, 0.5, 1] if distant or cabin else [0, 0.33, 0.62, 0.81, 0.94, 1]
            parametric(g, "paint", zs, ts, deck, (0, 1, 0))
            if cabin or cut:
                lip = [deck(z, 0) for z in zs]
                # An explicit open deck is artist-finished (cockpit, boarding
                # steps, pickup bed or intake). Its opening receives a hem.
                if cabin and not cut and not distant and g.spec["seats"]:
                    passenger_lining(g, zs, lip, side)
                    continue
                for a, b in zip(lip, lip[1:]):
                    depth = 0.11 if cabin else 0.18
                    ai = (a[0] - side * 0.024, a[1] - depth, a[2])
                    bi = (b[0] - side * 0.024, b[1] - depth, b[2])
                    g.quad("dark", a, b, bi, ai, (-side, 0, 0))
    # Windscreen and backlight lower edges are swept in plan. Connect the
    # actual lower rail to the cowl, including the end walls of an open cabin.
    for z, facing in ((g.cowl, -1), (g.tailglass, 1)):
        base, _, low_w, _ = g.cabin(z)
        us = samples(-1, 1, 0.16 if not distant else 0.5)
        for a, b in zip(us, us[1:]):
            pa, pb = g.deck_point(z, a * low_w), g.deck_point(z, b * low_w)
            ca, cb = g.cabin_top(z, a), g.cabin_top(z, b)
            if g.spec.get("roof") == "open" and facing > 0:
                ca, cb = (a * low_w, base, z), (b * low_w, base, z)
            g.quad("dark", pa, pb, cb, ca, (0, 0.7, facing * 0.5))


def canopy_top(g, a, b, glazing, distant):
    if b - a < 0.0001:
        return
    span = b - a
    edge = min(0.030, span * 0.09)
    zb = [a, a + edge, b - edge, b] if glazing else [a, b]
    ub = [-1, -0.944, -0.918, 0.918, 0.944, 1] if glazing and not distant else [-1, 1]
    for i, (start, end) in enumerate(zip(zb, zb[1:])):
        zs = divisions([start, end] + [z for z in g.cabin.z if start < z < end],
                       0.35 if distant else 0.105)
        for left, right in zip(ub, ub[1:]):
            mat = "paint"
            if glazing:
                outer = abs((left + right) * 0.5)
                if outer < 0.944:
                    mat = "dark" if outer > 0.918 or i != 1 else "glass"
            us = samples(left, right, 0.5 if distant else 0.20)
            parametric(g, mat, zs, us, g.cabin_top, (0, 1, 0))


def canopy_flank(g, side, distant):
    open_top = g.spec.get("roof") == "open"
    z1 = g.header if open_top else g.tailglass
    z0 = g.cowl
    if z1 - z0 < 0.01:
        return
    # Each ribbon has a base and a roof station, so a pillar may rake.
    edges = [((z0, z0), None)]

    def ribbon(low, high, material):
        old = edges[-1][0]
        low, high = clamp(low, old[0], z1), clamp(high, old[1], z1)
        if max(low - old[0], high - old[1]) > 0.00001:
            edges.append(((low, high), material))

    ribbon(z0 + 0.080, z0 + 0.046, "paint")
    ribbon(z0 + 0.095, z0 + 0.060, "dark")
    if not open_top:
        pillars = g.spec.get("pillars")
        if pillars is None:
            pillars = [z for z in g.spec.get("doors", [])[1:]
                       if g.header + 0.08 < z < g.backlight + 0.03]
        side_cut = g.spec.get("side_glass_end", z1 - min(0.31, (z1 - z0) * 0.115))
        for p in pillars:
            if p >= side_cut - 0.09:
                continue
            w = g.spec.get("pillar_halfwidth", 0.036)
            ribbon(p - w, p - w + 0.055, "glass")
            ribbon(p + w, p + w + 0.055, "dark")
        ribbon(side_cut, min(z1 - 0.035, side_cut + 0.17), "glass")
        ribbon(side_cut + 0.020, min(z1 - 0.015, side_cut + 0.19), "dark")
        ribbon(z1, z1, "paint")
    else:
        ribbon(z1, z1, "glass")

    for ((start, _), (end, material)) in zip(edges, edges[1:]):
        for t0, t1, border in ((0, 0.045, "dark"), (0.045, 0.91, None),
                               (0.91, 0.947, "dark"), (0.947, 1, "paint")):
            mat = border if material == "glass" and border is not None else material
            if open_top and material == "glass" and t0 < 0.91:
                # Frameless doors have no freestanding vertical triangular pane.
                continue
            def pt(v, t):
                za, zb = lerp(*start, t), lerp(*end, t)
                return g.cabin_side(lerp(za, zb, v), t, side)
            longest = max(end[0] - start[0], end[1] - start[1])
            vs = samples(0, 1, (0.36 if distant else 0.10) / max(0.02, longest))
            ts = [t0, t1] if distant or t1 - t0 < 0.2 else [t0, (t0 + t1) * 0.5, t1]
            parametric(g, mat, vs, ts, pt, (side, 0, 0))


def exposed_windscreen(g, distant):
    """Single laminated pane set into boxed A-pillars and a padded top rail."""
    start, end = g.cowl, g.header
    run = end - start
    if run < .001:
        # A zero-length shared screen leaves the scuttle free for individual panes.
        return
    lower = start + min(.038, run * .095)
    upper = end - min(.066, run * .14)
    bead = min(.012, run * .027)
    zb = [(start, lower - bead, "dark"), (lower - bead, lower, "rubber"),
          (lower, upper, None), (upper, upper + bead, "rubber"), (upper + bead, end, "dark")]
    ub = [(-1, -.943, "paint"), (-.943, -.917, "rubber"), (-.917, .917, None),
          (.917, .943, "rubber"), (.943, 1, "paint")]
    zs = [(divisions([a, b] + [z for z in g.cabin.z if a < z < b], .30 if distant else .085), mat)
          for a, b, mat in zb]
    us = [(samples(a, b, .48 if distant else .18), mat) for a, b, mat in ub]
    front, back = (0, 1, -1), (0, -1, 1)

    def skin(z, u, depth):
        dz = sub(g.cabin_top(min(end, z + .001), u), g.cabin_top(max(start, z - .001), u))
        du = sub(g.cabin_top(z, u + .001), g.cabin_top(z, u - .001))
        return add(g.cabin_top(z, u), mul(oriented_normal(dz, du, front), depth))

    def exterior(z, u):
        return skin(z, u, .007)

    def lining(z, u):
        return skin(z, u, -.043)

    for z_axis, horizontal in zs:
        for u_axis, vertical in us:
            mat = vertical or horizontal
            if mat is None:
                parametric(g, "glass", z_axis, u_axis, g.cabin_top, front)
            else:
                parametric(g, mat, z_axis, u_axis, exterior, front)
                parametric(g, "rubber" if mat == "rubber" else "leather", z_axis, u_axis, lining, back)

    def close_edge(path, facing, outside):
        previous = None
        for z, u in path:
            row = (exterior(z, u), skin(z, u, -.009), lining(z, u))
            if previous:
                g.quad("paint" if outside else "rubber", previous[0], row[0],
                       row[1], previous[1], facing)
                g.quad("dark" if outside else "rubber", previous[1], row[1],
                       row[2], previous[2], facing)
            previous = row

    # Cap both the visible outside edges and the rebate around the glass.
    # Use the same vertices as both skins, including the swept upper corners.
    for axis, _ in us:
        close_edge(((end, u) for u in axis), (0, .6, 1), True)
        close_edge(((start, u) for u in axis), (0, -.6, -1), True)
    for z, facing in ((lower, (0, .6, 1)), (upper, (0, -.6, -1))):
        close_edge(((z, u) for u in us[2][0]), facing, False)
    for side in (-1, 1):
        for axis, _ in zs:
            close_edge(((z, side) for z in axis), (side, 0, 0), True)
        close_edge(((z, side * .917) for z in zs[2][0]), (-side, 0, 0), False)


def build_canopy(g, distant=False):
    if g.exposed_windscreen:
        exposed_windscreen(g, distant)
        return
    canopy_top(g, g.cowl, g.header, True, distant)
    if g.spec.get("roof") != "open":
        canopy_top(g, g.header, g.backlight, False, distant)
        canopy_top(g, g.backlight, g.tailglass, True, distant)
    for side in (-1, 1):
        canopy_flank(g, side, distant)


def build_body(g, distant=False):
    build_fenders(g, distant)
    build_ends(g, distant)
    build_deck(g, distant)
    build_canopy(g, distant)
