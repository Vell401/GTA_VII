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


class BonnetPressing:
    """A stamped rib in the bonnet skin, with no second layer of paint.

    Rails specify (z, centre, scale, lift) in metres. The section gives
    (lateral offset, lift fraction). Both profiles meet the skin tangentially.
    """
    def __init__(self, rails, section):
        self.rails = Profile(rails)
        self.section = Profile(section)
        for i in (0, -1):
            self.rails.tangents[i] = (*self.rails.tangents[i][:2], 0.)
            self.section.tangents[i] = (0.,)
        self.start, self.end = self.rails.z[0], self.rails.z[-1]
        self.bands = divisions(self.section.z, (self.section.z[-1] - self.section.z[0]) / 12)

    def height(self, z, x):
        if not self.start < z < self.end:
            return 0.
        center, scale, lift = self.rails(z)
        return lift * self.section((abs(x) - center) / scale)[0]

    def columns(self, z, edge):
        center, scale, _ = self.rails(z)
        rib = [(center + scale * u) / edge for u in self.bands]
        if rib[0] < 0 or rib[-1] >= 1:
            raise ValueError(f"Bonnet pressing exceeds deck at {z}")
        return (samples(0, rib[0], .115)[:-1] if rib[0] else []) + rib + samples(rib[-1], 1, .063)[1:]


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
    # Height, ordinary shoulder, shoulder beneath a tall central crown.
    (0.00, .910, .910), (.025, .929, .929), (.055, .944, .944),
    (.105, .954, .954), (.16, .960, .960), (.38, .969, .969),
    (.68, .986, .986), (.80, 1., 1.), (.89, .993, .985),
    (.94, .981, .967), (.972, .966, .953), (.990, .951, .945),
    (1., .940, .940),
])


class Geometry:
    def __init__(self, spec, flank=None):
        self.spec = spec
        self.parts = {}
        self.body = Profile(spec["body"])
        self.bonnet = BonnetPressing(*spec["bonnet"]) if "bonnet" in spec else None
        self.cabin = Profile(spec["cabin"])
        self.flank = flank
        self.sill = spec.get("clearance", spec["radius"] * 0.56)
        self.arch = spec.get("arch_radius", spec["radius"] + 0.045)
        self.track = spec.get("track", spec["width"] - spec["tire"] - 0.06)
        self.front, self.rear = self.body.z[0], self.body.z[-1]
        # A flared wing follows the local section and clears the tyre.
        # Fitted extensions already account for this on their own panels.
        self.external_fenders = spec.get("external_fenders", False)
        tyre = (self.track + spec["tire"]) * .5
        self.fenders = [(a, max(tyre + .020, self.body(a)[0]))
                        for _, _, a in _wells(self, False)]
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
            # At a rolled edge the reference axis can be tangent to the
            # panel. Orient both triangles by the panel's actual normal.
            outward = normal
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
        w, shoulder, deck = self.body(z)
        height = max(.001, shoulder - self.sill)
        t = clamp((y - self.sill) / height)
        # A steep crown needs a more upright return or its cap folds back
        # through the side at the two upper corners.
        x = w * lerp(*FLANK_SECTION(t), smooth(.17, .39, (deck - shoulder) / height))
        if self.flank:
            x += self.flank(z, t) * sin(pi * t)
        for axle, crown in self.fenders:
            dz, dy = z - axle, y - self.spec["radius"]
            distance = sqrt(dz * dz + max(0, dy) ** 2) - self.arch
            if self.external_fenders:
                x += .016 * exp(-((distance - .025) / .078) ** 2) * sin(pi * t)
            elif distance < .35:
                # Fair door scallops into a continuous shoulder over the tyre.
                # The two ends tuck under with the rocker.
                target = crown - .019 * (1 - dy / self.arch) ** 2
                target -= .041 * (1 - smooth(-.025, .097, y - self.sill))
                d = target - x
                lift = .5 * (d + sqrt(d * d + .014 ** 2))
                fade = smooth(0, .088, min(shoulder - y, z - self.front, self.rear - z))
                x += lift * fade * exp(-(max(0, distance) / .119) ** 2)
        depth = self._bumper_z(z, x, y, w, shoulder)
        if depth != z:
            depth = _fender_depth(self, z, y, depth, shoulder)
        return side * (x + gap), y, depth

    def deck_point(self, z, x, gap=0):
        w, shoulder, deck = self.body(z)
        fraction = clamp(abs(x) / max(0.01, w * 0.94))
        y = lerp(deck, shoulder, fraction ** 2.35)
        if self.bonnet:
            y += self.bonnet.height(z, x)
        return x, y + gap, self._bumper_z(z, x, y, w, shoulder)

    def end_point(self, end, x, y, gap=0):
        z = self.front if end < 0 else self.rear
        w, shoulder, _ = self.body(z)
        return x, y, self._bumper_z(z, x, y, w, shoulder) + end * gap

    def _roof_crown(self, base, top):
        return min(0.063, max(0, top - base) * 0.105)

    def _frame(self, z):
        base, top, lower, upper = self.cabin(z)
        rail = top - self._roof_crown(base, top)
        if self.exposed_windscreen or not self.spec["seats"]:
            return base, top, rail, lower, upper, z
        # Reserve a proper return below the glass. Without it a tall shoulder
        # could fold across itself in the last few millimetres of width.
        width, shoulder, _ = self.body(z)
        inset = .008 + min(.060, abs(base - shoulder)) * .65
        lower = min(lower, .94 * width - inset)
        y, depth = self.deck_point(z, lower)[1:]
        # End the sill on the bonnet itself. A few profiles have different
        # stations less than 2 mm apart here, too little run for a vertical step.
        blend = smooth(0, .14, min(z - self.cowl, self.tailglass - z))
        base = lerp(y, base, blend)
        rail = max(rail, base + .004)
        top = max(top, rail + .001)
        upper = min(upper, lower + .06 * (rail - base))
        # Short overhangs bring the glass into the curved part of the fascia.
        # The corner follows the actual plan of the sill, including its sweep.
        return base, top, rail, lower, upper, depth

    def cabin_side(self, z, t, side=1, gap=0):
        base, _, rail, lower, upper, depth = self._frame(z)
        bow = min(.028, max(0, rail - base) * .08)
        bow *= smooth(0, .055, min(z - self.cowl, self.tailglass - z))
        x = lerp(lower, upper, t) + bow * sin(pi * t)
        return side * (x + gap), lerp(base, rail, t), depth

    def cabin_top(self, z, u, gap=0):
        _, top, rail, _, upper, depth = self._frame(z)
        if abs(u) == 1:
            return u * upper, rail + gap, depth
        midpoint = (self.cowl + self.tailglass) * 0.5
        bow = lerp(-0.072, 0, smooth(self.cowl, midpoint, z)) + 0.064 * smooth(midpoint, self.tailglass, z)
        return u * upper, top - (top - rail) * abs(u) ** 2.6 + gap, lerp(z + bow, depth, u * u)


def oriented_normal(a, b, toward):
    n = unit(cross(a, b))
    return mul(n, -1) if dot(n, toward) < 0 else n


def parametric(g, mat, axis0, axis1, point, toward):
    """Tangent-derived normals keep curved highlights continuous across panel edges."""
    # At the foot of a half-round fairing a central difference crosses the
    # rim. Its projection goes through zero and can flip the entire last row.
    lo, hi = min(axis0), max(axis0)
    left, right = min(axis1), max(axis1)

    def vertex(a, b):
        p = point(a, b)
        da = sub(point(min(hi, a + .0007), b), point(max(lo, a - .0007), b))
        db = sub(point(a, min(right, b + .0007)), point(a, max(left, b - .0007)))
        return p, oriented_normal(da, db, toward)
    grid = [[vertex(a, b) for b in axis1] for a in axis0]
    g.sheet(mat, grid, toward)


def _fender_depth(g, z, y, depth, shoulder):
    """Keep the plan-view sweep of very short bumpers out of the tyre."""
    at_front = depth > z
    tip, axle = (g.front, g.spec["axles"][0]) if at_front else (g.rear, g.spec["axles"][-1])
    overhang = abs(axle - tip) - g.arch
    if overhang >= .34 or y >= shoulder or z == tip:
        return depth
    # Preserve the fascia and the deck exactly. Reduce the sweep along the
    # lower wing with a bounded slope so successive stations stay in order.
    r = g.spec["radius"]
    blend = (1 - smooth(.18, .34, overhang)) * (1 - smooth(r + .21, min(shoulder, r + .52), y))
    bow = abs(g.side_point(tip, y)[2] - tip)
    bow = lerp(bow, .108 if at_front else .078, smooth(0, .085, abs(z - tip)))
    remaining = bow - .89 * abs(z - tip)
    if abs(remaining) < .024:
        remaining = (remaining + .024) ** 2 / .096
    corrected = z + (1 if at_front else -1) * max(0, remaining)
    return lerp(depth, corrected, blend)


def _wells(g, distant):
    # The outer edge of the rolled flange is also the boundary of the skin.
    # A truck's second axle can be well behind the cab, under a separate bed.
    radius = g.arch if distant else g.arch + .038
    return [(round(a - radius, 10), round(a + radius, 10), a) for a in g.spec["axles"]
            if g.front < a - radius and a + radius < g.rear]


def body_stations(g, distant=False):
    """One exact longitudinal seam for the deck, wings and door skins."""
    from math import acos
    wells = _wells(g, distant)
    keys = {g.front, g.rear, g.cowl, g.tailglass, *g.cabin.z}
    if not g.exposed_windscreen:
        keys.update(edge[0] for edge, _ in _window_edges(g))
        keys.update(z for z in _roof_stations(g, distant)
                    if z < g.cowl + .084 or z > g.tailglass - .084)
    for a, b, _ in g.spec.get("deck_open", []):
        keys.update((a, b))
    # A full-width station too close to a cutout can make a coarse chord
    # cross the next row on a swept nose. Keep the actual cutout boundary.
    for z in g.body.z:
        if not distant or all(abs(z - k) >= .012 for k in keys):
            keys.add(z)
    if not distant:
        keys.update((g.front + .015, g.rear - .015))
        if g.bonnet:
            keys.update(divisions(g.bonnet.rails.z, .069))
    for a, b, axle in wells:
        keys.update((a, b, round(axle - g.arch, 10), round(axle + g.arch, 10)))
        if not distant:
            keys.update((round(a - .045, 10), round(b + .045, 10)))
            # Support the concave return where the front or rear door
            # seam crosses it. A long chord can bury the panel line.
            z = b + .116 if axle < 0 else a - .116
            doors = g.spec.get("doors", ())
            if (not g.external_fenders and doors and doors[0] - .18 < z < doors[-1] + .18
                    and all(abs(z - key) > .025 for key in keys)):
                keys.add(round(z, 10))
    keys = sorted(z for z in keys if g.front <= z <= g.rear)
    stations = [g.front]
    for a, b in zip(keys, keys[1:]):
        well = next((w for w in wells if w[0] <= a and b <= w[1]), None)
        if well:
            # Subdivide in angle so spacing stays uniform even at the two
            # almost vertical tangencies of each arch.
            left, right, axle = well
            radius = (right - left) * .5
            lo, hi = (acos(clamp((axle - z) / radius, -1, 1)) for z in (a, b))
            pieces = 6 if distant else 11
            # With high ground clearance the arch starts inside the rounded
            # rocker. Sample its short turn at the same scale as the return.
            if not distant and g.spec["radius"] - g.sill < .04 and (a == left or b == right):
                pieces = 48
            angles = samples(lo, hi, pi / pieces)
            stations.extend(axle - radius * cos(t) for t in angles[1:-1])
        else:
            step = .073 if a < g.front + .3 or b > g.rear - .3 else .117
            # Low bus steps and exposed chassis have short, steep transitions.
            span = max(b - a, *(abs(x - y) for x, y in zip(g.body(a), g.body(b))))
            count = ceil(span / (.50 if distant else step))
            stations.extend(lerp(a, b, i / count) for i in range(1, count))
        stations.append(b)
    return stations


def _side_normal(g, z, t, side):
    def point(z, t):
        return g.side_point(z, lerp(g.sill, g.body(z)[1], t), side)

    dz = sub(point(min(g.rear, z + .0007), t), point(max(g.front, z - .0007), t))
    dy = sub(point(z, min(1., t + .0007)), point(z, max(0., t - .0007)))
    return oriented_normal(dz, dy, (side, 0, 0))


def _end_normal(g, end, p):
    x, y, _ = p
    dx = sub(g.end_point(end, x + .0007, y), g.end_point(end, x - .0007, y))
    dy = sub(g.end_point(end, x, y + .0007), g.end_point(end, x, y - .0007))
    return oriented_normal(dx, dy, (0, 0, end))


def _deck_normal(g, z, u):
    def point(z, u):
        return g.deck_point(z, .94 * g.body(z)[0] * u)

    dz = sub(point(min(g.rear, z + .0007), u), point(max(g.front, z - .0007), u))
    dx = sub(point(z, min(1., u + .0007)), point(z, max(-1., u - .0007)))
    return oriented_normal(dz, dx, (0, 1, 0))


def shoulder_normal(g, z, side):
    n = add(_side_normal(g, z, 1., side), _deck_normal(g, z, side))
    if z == g.front or z == g.rear:
        end = -1 if z == g.front else 1
        n = add(n, _end_normal(g, end, g.side_point(z, g.body(z)[1], side)))
    return unit(n)


def deck_end_normal(g, end, u):
    z = g.front if end < 0 else g.rear
    if abs(u) == 1:
        return shoulder_normal(g, z, u)
    p = g.deck_point(z, u * .94 * g.body(z)[0])
    return unit(add(_deck_normal(g, z, u), _end_normal(g, end, p)))


def _flank_bands(g, z, low, distant):
    """Keep the original height of a crease when a wheel interrupts it."""
    top = g.body(z)[1]
    start = (low - g.sill) / (top - g.sill)
    keys = (.025, .055, .105, .16, .29, .41, .5, .61, .68, .745, .8, .85, .89, .94, .972, .99)
    if distant:
        short = ((z - g.front < .38 and g.spec["axles"][0] - g.arch - g.front < .25) or
                 (g.rear - z < .38 and g.rear - g.spec["axles"][-1] - g.arch < .25))
        keys = (.16, .34, .50, .68, .83) if short else (.16, .80)
    # At a dropped boarding sill the shoulder turns almost vertically.
    # Give its rounded crest support on both sides of the tangent.
    if abs(g.body(z + .035)[1] - g.body(z - .035)[1]) > .12:
        keys = sorted((*keys, .78, .79, .795, .81, .825))
    bands = [start, *(t for t in keys if t > start + (.035 if distant else .012)), 1.]
    if distant:
        return bands

    # Resolve each design's shoulder lines and concave door pressings to a
    # chord error in metres. Flat parts of a van don't need sports-car rows.
    def width(t):
        return g.side_point(z, lerp(g.sill, top, t))[0]

    result = [start]

    def refine(a, b, x0, x1):
        if b - a > .03:
            mid = (a + b) * .5
            xm = width(mid)
            if abs(xm - (x0 + x1) * .5) > .00135:
                refine(a, mid, x0, xm)
                refine(mid, b, xm, x1)
                return
        result.append(b)

    x0 = width(start)
    for a, b in zip(bands, bands[1:]):
        x1 = width(b)
        refine(a, b, x0, x1)
        x0 = x1
    return result


def _side_vertex(g, z, t, side):
    if t == 1.:
        return g.side_point(z, g.body(z)[1], side), shoulder_normal(g, z, side)
    p = g.side_point(z, lerp(g.sill, g.body(z)[1], t), side)
    n = _side_normal(g, z, t, side)
    if z == g.front or z == g.rear:
        n = unit(add(n, _end_normal(g, -1 if z == g.front else 1, p)))
    return p, n


def stitch_rows(g, mat, outward, a, b):
    """Join two ordered (parameter, point, normal) strips by band midpoint."""
    i = j = 0
    while i + 1 < len(a) or j + 1 < len(b):
        va, vb = a[i], b[j]
        if j + 1 == len(b) or (i + 1 < len(a) and va[0] + a[i + 1][0] <= vb[0] + b[j + 1][0]):
            i += 1
            vc = a[i]
        else:
            j += 1
            vc = b[j]
        g.tri(mat, va[1], vb[1], vc[1], outward, (va[2], vb[2], vc[2]))


def _arch_lip(g, side, axle, path):
    """Stamp the lip on a uniform arc, independent of roof and door stations."""
    from math import atan2
    r = g.spec["radius"]
    facing = (side, 0, 0)
    # A shallow brow over the tread. Leave separately fitted flares at
    # their specified radius and the opening full width at hub height.
    drop = 0 if g.external_fenders else min(.015, .30 * (g.arch - r))
    # Radial width and stand-off from the turned edge back onto the wing.
    section = ((0, -.007), (.0008, -.002), (.0035, .001), (.007, .0035),
               (.0175, .0045), (.024, 0))

    # Order the outer seam and inner lip by angle, extending the arc
    # length down each upright to share the rocker's support rows.
    skin = []
    for z, vertex in path:
        h = vertex[0][1] - r
        if h < -1e-8:
            t = h / g.arch if z < axle else pi - h / g.arch
        else:
            t = atan2(max(0, h), axle - z)
        skin.append((t, *vertex))
    # A very short leg must turn through the whole rocker roll.
    pieces = 48 if r - g.sill < .025 else 32
    angles = ([t for t, *_ in skin if t < 0] + samples(0, pi, pi / pieces) +
              [t for t, *_ in skin if t > pi])
    rings, lip, lining = [], [], []
    for t in angles:
        a = clamp(t, 0, pi)
        dz, dy = -cos(a), sin(a)
        y = r - abs(t - a) * g.arch
        brow = drop * dy * dy
        ring = []
        for width, gap in section:
            z = axle + (g.arch + width) * dz
            h = y + (g.arch + width) * dy - (brow if width <= .007 else 0)
            ring.append(g.side_point(z, h, side, gap))
        rings.append(ring)
        f = (h - g.sill) / (g.body(z)[1] - g.sill)
        lip.append((t, ring[-1], _side_normal(g, z, f, side)))
        lining.append((ring[0], y + g.arch * dy))

    stitch_rows(g, "paint", facing, lip, skin)
    grid = []
    for i, ring in enumerate(rings):
        before, after = rings[max(0, i - 1)], rings[min(len(rings) - 1, i + 1)]
        row = []
        for j, p in enumerate(ring[:-1]):
            along = sub(after[j], before[j])
            across = unit(sub(ring[j + 1], p))
            if j:
                across = add(across, unit(sub(p, ring[j - 1])))
            row.append((p, oriented_normal(along, across, facing)))
        grid.append(row + [lip[i][1:]])
    # Carry the matte liner round the tight inner turn. Gloss on this
    # grazing edge breaks into bright specks as the wheel passes the camera.
    g.sheet("rubber", [row[:3] for row in grid], facing)
    g.sheet(g.spec.get("arch_material", "paint"), [row[2:] for row in grid], facing)
    return lining, [path[0][1][0], *reversed(rings[0])], [*rings[-1], path[-1][1][0]]


def _tub_roof(g, z):
    """Keep the pocket below the shoulder roll and the low side of the bonnet."""
    shoulder = g.track * .5 - .325 * g.spec["tire"]
    return min(g.body(z)[1] - .027, g.deck_point(z, shoulder)[1] - .012)


def wheel_travel(g):
    """Visual bump stops in metres, front straight, front steered and rear."""
    if "wheel_travel" in g.spec:
        return g.spec["wheel_travel"]
    r = g.spec["radius"]
    gap = g.arch - r
    lock = min(.27 * r, gap - (.009 if g.external_fenders else .002))

    def upright(axle):
        if not any(z == axle for z, _ in g.fenders):
            return lock  # Bolt-on wings under a separate cargo bed.
        limit = min(.27 * r, _tub_roof(g, axle) - 2 * r - .012)
        if g.external_fenders:
            # A recessed quarter behind an add-on flare can cover the tread
            # even with the wheels straight. Sample the hidden inner edge.
            tyre = g.track * .5 + .515 * g.spec["tire"]
            for i in range(-10, 11):
                dz = g.arch * sin(i * pi / 32)
                dy = g.arch * cos(i * pi / 32)
                if abs(dz) < r and g.side_point(axle + dz, r + dy)[0] < tyre + .018:
                    limit = min(limit, dy - sqrt(r * r - dz * dz) - .008)
        return limit

    front, rear = map(upright, g.spec["axles"])
    return tuple(round(v, 5) for v in (front, min(front, lock), rear))


def _wheel_well(g, side, axle, path, distant):
    """Turn the lip into a lined wheel housing and continue the undertray."""
    r, half = g.spec["radius"], g.spec["tire"] * .5
    rear_wall = g.track * .5 - half - .048
    # Reserve the projected tread and sidewall at full steering lock.
    # Distant wheels are fixed in the straight-ahead position.
    front = axle < 0 and not distant
    inner = g.track * .5 - (.75 * r + .67 * half + .012) if front else rear_wall
    if distant:
        lining = [(v[0], v[0][1]) for _, v in path]
        start, end = [lining[0][0]], [lining[-1][0]]
    else:
        lining, start, end = _arch_lip(g, side, axle, path)

    tub = []
    for i, (p, y) in enumerate(lining):
        tangent = sub(lining[min(len(lining) - 1, i + 1)][0], lining[max(0, i - 1)][0])
        n = unit((0, -tangent[2], tangent[1]))
        # On low sports cars the inboard edge of the bonnet can dip below
        # the crown of the tyre. Taper only that part of the steering pocket.
        x = inner
        if front and y > g.deck_point(p[2], x)[1] - .015:
            lo, x = inner, rear_wall
            for _ in range(7):
                mid = .5 * (lo + x)
                if y > g.deck_point(p[2], mid)[1] - .015:
                    lo = mid
                else:
                    x = mid
        # Turn the liner upwards immediately behind the rolled flange. The
        # tread can tuck inside it in bump without enlarging the visible arch.
        fold = p
        crown = wall = (side * x, y, lerp(p[2], axle, .007))
        if not distant and y > r + .14 * g.arch:
            rise = smooth(.14, .66, (y - r) / g.arch)
            lift = max(0., 1.27 * r + .011 - g.arch)
            top = max(y, min(y + rise * lift, _tub_roof(g, p[2])))
            ceiling = max(y, min(top, g.deck_point(p[2], x)[1] - .015))
            wall = (side * x, ceiling, wall[2])
            # A sloping return beneath low sports-car bonnets leaves the
            # pocket deep across the tread while clearing the bonnet skin.
            crown = (side * (g.track * .5 - .65 * half), top, p[2]) if ceiling < top else wall
            outside = min(abs(p[0]) - .006 * rise, g.side_point(p[2], top)[0] - .008)
            fold = (side * outside, top, p[2])
        tub.append((p, fold, crown, wall, n))

    center = (side * inner, r, axle)
    facing = (side, 0, 0)
    for (p, a, v, b, n), (q, c, w, d, m) in zip(tub, tub[1:]):
        if p != a or q != c:
            g.quad("rubber", p, a, c, q, (-side, -.01, 0))
        g.quad("rubber", a, v, w, c, add(n, m), (n, n, m, m))
        if v != b or w != d:
            g.quad("rubber", v, b, d, w, add(n, m), (n, n, m, m))
        g.tri("dark", b, d, center, facing)
    g.tri("dark", tub[-1][3], tub[0][3], center, facing)
    return start + [tub[0][3], tub[-1][3]] + end


def build_fenders(g, distant=False):
    zs = body_stations(g, distant)
    r = g.spec["radius"]
    wells = _wells(g, distant)
    for side in (-1, 1):
        previous = None
        sill = []
        for index, z in enumerate(zs):
            well = next((w for w in wells if w[0] <= z <= w[1]), None)
            low = g.sill
            if well:
                left, right, axle = well
                low = r + sqrt((z - left) * (right - z))

            bands = _flank_bands(g, z, low, distant)
            row = [(t, *_side_vertex(g, z, t, side)) for t in bands]
            before = after = row
            if well:
                # The upright leg shares every vertex with the surrounding
                # rocker. The circular portion starts exactly at axle height.
                if z == left or z == right:
                    stem = [t for t in _flank_bands(g, z, g.sill, distant)
                            if t == 0. or t < bands[0] - (.07 if distant else .012)]
                    leg = [(t, *_side_vertex(g, z, t, side)) for t in stem]
                    # Hand the near-vertical first arc segment to the wider
                    # outside bay. Otherwise the upright gets a tall sliver
                    # where the first angular step barely advances in Z.
                    direction = 1 if z == left else -1
                    adjacent = zs[index + direction]
                    h = r + sqrt((adjacent - left) * (right - adjacent))
                    t = (h - g.sill) / (g.body(adjacent)[1] - g.sill)
                    upper = [v for v in row if v[1][1] > h + .006]
                    if not distant and upper and abs(zs[index - direction] - z) > abs(adjacent - z):
                        outer = leg + [row[0], (t, *_side_vertex(g, adjacent, t, side))] + upper
                    else:
                        upper = row
                        outer = leg + row
                if z == left:
                    path = [(z, vertex[1:]) for vertex in leg]
                    before, after = outer, upper
                path.append((z, row[0][1:]))
                if z == right:
                    before, after = upper, outer
                    path.extend((z, vertex[1:]) for vertex in reversed(leg))
                    sill.extend(_wheel_well(g, side, axle, path, distant))
            else:
                sill.append(row[0][1])
            if previous:
                stitch_rows(g, "paint", (side, 0, 0), previous, before)
            previous = after

        # A continuous floor follows the actual rocker, both wheel wells
        # and the bowed lower edge of each fascia.
        for a, b in zip(sill, sill[1:]):
            g.quad("dark", a, (0, g.sill, a[2]), (0, g.sill, b[2]), b, (0, -1, 0))


def build_ends(g, distant=False):
    for end, z in ((-1, g.front), (1, g.rear)):
        edge, shoulder, _ = g.body(z)
        vs = _flank_bands(g, z, g.sill, distant)
        for side in (-1, 1):
            grid = []
            for band in deck_bands(distant):
                u = side * band
                top = g.deck_point(z, u * .94 * edge)
                row = []
                for v in vs:
                    if band == 1.:
                        row.append(_side_vertex(g, z, v, side))
                    elif v == 1.:
                        row.append((top, deck_end_normal(g, end, u)))
                    else:
                        y = lerp(g.sill, shoulder, v)
                        width = g.side_point(z, y)[0]
                        p = g.end_point(end, u * width, y + (top[1] - shoulder) * v * v)
                        row.append((p, _end_normal(g, end, p)))
                grid.append(row)
            g.sheet("paint", grid, (0, 0, end))
            center = (0, g.sill, grid[-1][0][0][2])
            for a, b in zip(grid, grid[1:]):
                g.tri("dark", center, a[0][0], b[0][0], (0, -1, 0))


def passenger_lining(g, zs, lip, side):
    """Close one half of the passenger tub, including the front and rear bulkheads."""
    floor = max(g.sill + .055, min(g.cabin(z)[0] for z in g.spec["seats"]) - .60)
    well_x = g.track * .5 - g.spec["tire"] * .5 - .065
    r = g.spec["radius"]
    front = g.spec["axles"][0]
    pocket = g.track * .5 - .75 * r - .335 * g.spec["tire"] - .020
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
            # Cut the footwell around the turning shoulder. Near the axle,
            # the steering limit (about 48 degrees at the inside wheel)
            # leaves more room for the floor beneath high cab seats.
            swept = (z - front) ** 2 + max(0., y - 1.18 * r) ** 2
            reach = sqrt(max(0., (1.075 * r) ** 2 - swept))
            if reach:
                reach = min(reach, (.515 * g.spec["tire"] + .75 * abs(z - front) + .020) / .66)
                width = min(width, max(pocket, g.track * .5 - reach))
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
        previous = None
        for u in _glass_bands(False):
            cross_section = [_apron(g, z, sill, u)]
            cross_section.extend((p[0] * u, p[1], lerp(z, p[2], u)) for p in ring[1:])
            if previous:
                for i in range(len(ring) - 1):
                    g.quad("leather" if i < 4 else "rubber", previous[i], cross_section[i],
                           cross_section[i + 1], previous[i + 1], (0, 0, facing))
            previous = cross_section


def deck_bands(distant=False):
    """Half a bonnet, including the narrow outer shoulder shared by both caps."""
    if distant:
        return (0., .4, .75, 1.)
    return (0., .11, .215, .315, .41, .50, .585, .665, .74, .81, .87, .92, .96, .987, 1.)


def _deck_skin(g, z, t, side, cabin, cut):
    edge = g.body(z)[0] * .94
    sill = g.cabin_side(z, 0, side) if cabin else None
    inner = min(edge - .004, max(cut, abs(sill[0]) if cabin else 0))
    x = side * lerp(inner, edge, t)
    p = g.deck_point(z, x)
    if cabin and abs(sill[0]) >= cut and t < 1:
        if t == 0:
            return sill
        foot = g.deck_point(z, side * inner)
        return add(p, mul(sub(sill, foot), 1 - smooth(0, 1, t)))
    return p


def _deck_row(g, z, side, cabin, cut, distant):
    """Match the shoulder and end caps even where the width of the deck changes."""
    edge = g.body(z)[0] * .94
    end = -1 if z == g.front else 1 if z == g.rear else 0

    def point(z, t):
        return _deck_skin(g, z, t, side, cabin, cut)

    span = edge - abs(point(z, 0)[0])
    bands = deck_bands(distant)
    if not end and cabin:
        count = (1 if distant else 3) + int(span / (.26 if distant else .085))
        bands = [i / count for i in range(count + 1)]
    elif not end and cut:
        bands = [t for t in bands if t > 1 - span / edge]
        bands = [0] + [(t - 1) * edge / span + 1 for t in bands]
    elif not distant and g.bonnet and g.bonnet.start <= z <= g.bonnet.end:
        bands = g.bonnet.columns(z, edge)

    row = []
    for t in bands:
        p = point(z, t)
        u = p[0] / edge
        if t == 1:
            normal = shoulder_normal(g, z, side)
        elif end:
            normal = deck_end_normal(g, end, side * t)
        elif cabin:
            dz = sub(point(min(g.tailglass, z + .0007), t), point(max(g.cowl, z - .0007), t))
            dx = sub(point(z, min(1., t + .0007)), point(z, max(0., t - .0007)))
            normal = oriented_normal(dz, dx, (0, 1, 0))
        else:
            normal = _deck_normal(g, z, u)
        row.append((abs(u), p, normal))
    return row


def _apron(g, z, lip, u):
    x, y, depth = g.deck_point(z, lip[0] * u)
    edge = g.deck_point(z, lip[0])
    return x, y + (lip[1] - edge[1]) * u * u, depth + (lip[2] - edge[2]) * u * u


def _window_heights(distant):
    if distant:
        return (0., .91, 1.)
    return (0., .045, .23, .42, .60, .77, .91, .947, 1.)


def _join_screen(g, z, side, lip, bands, distant):
    """Close the swept foot of the screen and both ends of a passenger tub."""
    facing = -1 if z == g.cowl else 1
    open_end = g.spec.get("roof") == "open" and facing > 0
    prev = None
    for u in bands:
        low = _apron(g, z, lip, u)
        high = (lip[0] * u, lip[1], lip[2]) if open_end else g.cabin_top(z, side * u)
        if prev:
            a, b = prev
            # The seal turns down under the swept lower lip. Keep a single
            # winding through the turn even as its upward projection vanishes.
            edge = [low, high]
            if u == 1 and not g.exposed_windscreen and not open_end:
                edge = [g.cabin_side(z, t, side) for t in _window_heights(distant)]
            for q, r in zip(edge, edge[1:] + [b]):
                p = a
                outward = mul(cross(sub(q, p), sub(r, p)), facing * side)
                g.tri("dark", p, q, r, outward)
        prev = low, high


def build_deck(g, distant=False):
    holes = g.spec.get("deck_open", [])
    all_z = body_stations(g, distant)
    bounds = {g.front, g.rear, g.cowl, g.tailglass}
    for a, b, _ in holes:
        bounds.update((max(g.front, a), min(g.rear, b)))
    bounds = sorted(z for z in bounds if g.front <= z <= g.rear)
    for start, end in zip(bounds, bounds[1:]):
        if end - start < .0001:
            continue
        mid = (start + end) / 2
        cabin = g.cowl <= mid <= g.tailglass
        cut = max((hw for a, b, hw in holes if a <= mid <= b), default=0.)
        zs = [z for z in all_z if start <= z <= end]
        for side in (-1, 1):
            prev = None
            lip = []
            for z in zs:
                # The last full row uses exactly the same outer vertices as
                # the first partial row. The centre meets the swept cowl.
                screen = z == g.cowl or z == g.tailglass
                opening = max((hw for a, b, hw in holes if a <= z <= b), default=0.)
                row = _deck_row(g, z, side, cabin or screen, opening, distant)
                rim = row[0][1]
                lip.append(rim)
                if not cabin and not cut and (screen or opening):
                    bands = _glass_bands(distant)
                    if screen:
                        _join_screen(g, z, side, rim, bands, distant)
                    edge = g.body(z)[0] * .94
                    inner = []
                    for t in bands[:-1]:
                        p = _apron(g, z, rim, t)
                        u = p[0] / edge
                        inner.append((abs(u), p, _deck_normal(g, z, u)))
                    row = inner + row
                if prev:
                    stitch_rows(g, "paint", (0, 1, 0), prev, row)
                prev = row
            if cabin and not cut and not distant and g.spec["seats"]:
                passenger_lining(g, zs, lip, side)
            elif cut or (cabin and not g.spec["seats"]):
                # Artist-finished pickup beds, cockpits and intakes get a hem.
                def hem(p):
                    x, y, z = p
                    depth = .11 if cabin else .18
                    r = g.spec["radius"]
                    if not distant and abs(x) > g.track * .5 - r:
                        dz = min(abs(z - axle) for axle in g.spec["axles"])
                        if dz < g.arch:
                            top = 1.27 * r + sqrt(max(0., (r + .015) ** 2 - dz * dz))
                            depth = min(depth, max(.010, y - top))
                    return x - side * .024, y - depth, z

                for a, b in zip(lip, lip[1:]):
                    g.quad("dark", a, b, hem(b), hem(a), (-side, 0, 0))


def _window_edges(g):
    open_top = g.spec.get("roof") == "open"
    z1 = g.header if open_top else g.tailglass
    z0 = g.cowl
    if z1 - z0 < 0.01:
        return []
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
        # A raked post must stop before the sharp drop of a van's backlight.
        stop = z1 - .035
        if z1 - g.backlight < .18:
            stop = min(stop, max(side_cut, g.backlight - .025))
        post = min(stop, side_cut + .17)
        ribbon(side_cut, post, "glass")
        ribbon(side_cut + .020, post + .020, "dark")
        ribbon(z1, z1, "paint")
    else:
        ribbon(z1, z1, "glass")
    return edges


def _roof_stations(g, distant):
    """Include the ends of raked pillars and the exact edges of both seals."""
    open_top = g.spec.get("roof") == "open"
    end = g.header if open_top else g.tailglass
    keys = {g.cowl, g.header, end, *(z for z in g.cabin.z if z < end)}
    keys.update(edge[1] for edge, _ in _window_edges(g))
    panes = [(g.cowl, g.header)]
    if not open_top:
        keys.add(g.backlight)
        panes.append((g.backlight, g.tailglass))
    for a, b in panes:
        rim = min(.030, (b - a) * .09)
        keys.update((a + rim, b - rim))

    # A nearly vertical van screen can change height by more than half a
    # metre in 5 cm of run. Bound chord error instead of assuming constant rake.
    def subdivide(a, b):
        mid = (a + b) * .5
        if b - a > .006:
            left, middle, right = g.cabin(a), g.cabin(mid), g.cabin(b)
            error = max(abs(m - (l + r) * .5) for l, m, r in zip(left, middle, right))
            if (error > (.025 if distant else .0012) or b - a > (.45 if distant else .155)
                    or abs(right[1] - left[1]) > (.22 if distant else .16)):
                subdivide(a, mid)
                subdivide(mid, b)
                return
        zs.append(b)

    zs = [g.cowl]
    keys = sorted(keys)
    for a, b in zip(keys, keys[1:]):
        subdivide(a, b)
    return zs


def _glass_bands(distant):
    if distant:
        return (0., .5, 1.)
    return (0., .153, .306, .459, .612, .765, .855, .918, .944, .98, 1.)


def _roof_facing(g, z):
    a = max(g.cowl, z - .0007)
    b = min(g.tailglass, z + .0007)
    return 0, b - a, g.cabin(a)[1] - g.cabin(b)[1]


def _roof_normal(g, z, u):
    dz = sub(g.cabin_top(min(g.tailglass, z + .0007), u),
             g.cabin_top(max(g.cowl, z - .0007), u))
    dx = sub(g.cabin_top(z, min(1., u + .0007)), g.cabin_top(z, max(-1., u - .0007)))
    n = oriented_normal(dz, dx, _roof_facing(g, z))
    if abs(u) == 1:
        n = unit(add(n, _window_normal(g, z, 1., u)))
    return n


def _window_normal(g, z, t, side):
    dz = sub(g.cabin_side(min(g.tailglass, z + .0007), t, side),
             g.cabin_side(max(g.cowl, z - .0007), t, side))
    dy = sub(g.cabin_side(z, min(1., t + .0007), side),
             g.cabin_side(z, max(0., t - .0007), side))
    return oriented_normal(dz, dy, (side, 0, 0))


def canopy_top(g, zs, distant):
    us = _glass_bands(distant)
    us = [-u for u in us[:0:-1]] + list(us)
    prev = None
    for z in zs:
        row = [(g.cabin_top(z, u), _roof_normal(g, z, u)) for u in us]
        if prev:
            mid = (last + z) * .5
            a, b = (g.cowl, g.header) if mid < g.header else (g.backlight, g.tailglass)
            rim = min(.030, (b - a) * .09)
            facing = _roof_facing(g, mid)
            for i, (l, r) in enumerate(zip(us, us[1:])):
                outside = abs((l + r) * .5)
                # Carry a contrasting roof on the structural sheet. Two
                # overlaid skins can cross when their LODs change separately.
                mat = g.spec.get("roof_material", "paint") if g.header <= mid <= g.backlight else "paint"
                if a < mid < b and outside < .944:
                    mat = "glass" if a + rim < mid < b - rim and outside < .918 else "dark"
                points, normals = zip(prev[i], row[i], row[i+1], prev[i+1])
                g.quad(mat, *points, facing, normals)
        prev, last = row, z


def canopy_flank(g, side, zs, distant):
    # Clip horizontal rows at the pillar lines. The first and last rows
    # use the exact deck and roof vertices, even through abrupt rake changes.
    edges = _window_edges(g)
    lower = body_stations(g, distant)
    heights = _window_heights(distant)
    for (start, _), (end, material) in zip(edges, edges[1:]):
        prev = None
        for t in heights:
            if g.spec.get("roof") == "open" and material == "glass" and t < .91:
                continue
            left, right = lerp(*start, t), lerp(*end, t)
            axis = lower if t <= .045 else zs
            stations = [left] + [z for z in axis if left + 1e-8 < z < right - 1e-8]
            if right > left + 1e-8:
                stations.append(right)
            row = []
            for z in stations:
                normal = _roof_normal(g, z, side) if t == 1 else _window_normal(g, z, t, side)
                row.append((z, g.cabin_side(z, t, side), normal))
            if prev:
                mat = material
                if material == "glass":
                    if t == 1:
                        mat = "paint"
                    elif t <= .045 or t > .91:
                        mat = "dark"
                stitch_rows(g, mat, (side, 0, 0), prev, row)
            prev = row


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
    zs = _roof_stations(g, distant)
    canopy_top(g, zs, distant)
    for side in (-1, 1):
        canopy_flank(g, side, zs, distant)


def build_body(g, distant=False):
    build_fenders(g, distant)
    build_ends(g, distant)
    build_deck(g, distant)
    build_canopy(g, distant)
