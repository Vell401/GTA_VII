"""Arroyo Ready Mix, from aggregate stockpiles to the truck loading chute."""

from itertools import pairwise
from math import ceil, cos, dist, sin, sqrt, tau
from random import Random
from types import SimpleNamespace

from architecture.geometry import cross, normalized, subtract


TITLE = "Бетонный узел Arroyo"
CATEGORY = "Промзона"

GRADE = .046
DECK = 5.70
DECK_X = (-7.36, .96)
DECK_Z = (-3.82, 6.32)
HOUSE_X = (-6.14, -.36)
HOUSE_Z = (-1.84, 5.87)
MIXER_X, MIXER_Z = -3.27, .98
DIVIDERS = (5.30, 9.79, 14.28, 18.77)
BELT_Z = 4.65
BELT_START, BELT_END = 18.04, -.44
SILOS = ((-10.59, 2.58, 2.13, 14.75), (-16.06, 2.58, 2.06, 14.93))


def _spot(name, center, intensity, reach, cone):
    down = sqrt(.5)
    return ({"name": name, "translation": center, "rotation": (-down, 0, 0, down)},
            {"type": "spot", "color": (1.0, .84, .64), "intensity": intensity, "range": reach,
             "spot": {"innerConeAngle": .32, "outerConeAngle": cone}})


LIGHTS = [
    _spot("Arroyo loading bay", (-5.58, 5.30, -2.80), 2.5, 9.5, .96),
    _spot("Arroyo truck approach", (-.91, 5.30, -2.80), 2.0, 8.5, .93),
    _spot("Arroyo scale deck", (-1.56, 8.23, -2.23), 1.15, 5.5, .85),
]


def _materials(m):
    return SimpleNamespace(
        yard=tuple(m.mat(f"Apron concrete {i + 1}", color, .90, finish="concrete")
                   for i, color in enumerate(("#a7a28e", "#aaa591", "#b0a994", "#b3aa97"))),
        joint=m.mat("Concrete slab edges", "#888173", .95, finish="concrete"),
        wall=m.mat("Aggregate bunker precast", "#a9a798", .88, finish="concrete"),
        scar=m.mat("Scuffed concrete bunker edges", "#c5bca4", .86, finish="concrete"),
        tire=m.mat("Rubber on concrete", "#817e71", .95, finish="concrete"),
        lane=m.mat("Worn loading lane paint", "#c99b4c", .86),
        navy=m.mat("Mixer structural blue", "#325865", .64, .29),
        navy_light=m.mat("Blue splices and built-up steel flanges", "#507481", .62, .32),
        blue=tuple(m.mat(f"Mixer wall enamel {i + 1}", color, .68, .21)
                   for i, color in enumerate(("#547f91", "#618d9e", "#6a95a3", "#5a8494"))),
        blue_roof=m.mat("Dull blue roof steel", "#526773", .68, .43),
        cover=tuple(m.mat(f"Conveyor folded sheet {i + 1}", color, .70, .29)
                    for i, color in enumerate(("#aaa99c", "#b6b2a1", "#9c9e91", "#a6a396"))),
        teal=tuple(m.mat(f"Chalked silo paint {i + 1}", color, .68, .18)
                   for i, color in enumerate(("#6b9691", "#7ca49a", "#85ab9e", "#729b94"))),
        patina=m.mat("Cement dust on silo paint", "#8d9f90", .78, .09),
        oxide=m.mat("Orange oxide frame primer", "#a65836", .74, .22),
        oxide_light=m.mat("Oxide painted joints and conical skirts", "#b9774d", .69, .25),
        rust=m.mat("Old rust under seams and fasteners", "#7e5946", .82, .17),
        rust_light=m.mat("Abraded and dusty paint streaks", "#997d61", .85, .11),
        rail=m.mat("Ochre yellow access rails", "#d9aa46", .63, .22),
        zinc=m.mat("Galvanized tread plate and pipe flanges", "#939b92", .61, .46),
        iron=m.mat("Cast iron and conveyor gaskets", "#414847", .71, .35),
        rubber=m.mat("Loading sock and conveyor belt", "#343b39", .92),
        glass=m.mat("Dusty industrial glazing", "#537175", .30, .30),
        pane=m.mat("Faded inspection glass", "#758a89", .34, .27),
        light=m.mat("Low bay luminaire glass", "#ffe4a8", .33, .05, .72),
    )


def _point(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def _tube(m, mat, a, b, radius, sides=14):
    """A closed cylindrical pipe between two fittings."""
    along = normalized(subtract(b, a))
    reference = (0, 1, 0) if abs(along[1]) < .99 else (0, 0, 1)
    right = normalized(cross(along, reference))
    across = cross(right, along)
    normals = [tuple(u * cos(tau * i / sides) + v * sin(tau * i / sides)
                     for u, v in zip(right, across)) for i in range(sides)]
    low, high = [tuple(tuple(v + radius * n for v, n in zip(end, normal))
                       for normal in normals) for end in (a, b)]
    for j in range(sides):
        i = j - 1
        m._face(mat, (low[i], high[i], high[j], low[j]),
                normals=(normals[i], normals[i], normals[j], normals[j]))
        m.tri(mat, a, low[i], low[j])
        m.tri(mat, b, high[j], high[i])


def _guard(m, mat, a, b, toe=None, spacing=1.46):
    def raised(point, level):
        return point[0], point[1] + level, point[2]

    for level, width in ((.53, .048), (1.06, .066)):
        m.beam(mat, raised(a, level), raised(b, level), width)
    if toe:
        m.beam(toe, raised(a, .072), raised(b, .072), .047, .144)
    intervals = max(1, ceil(dist(a, b) / spacing))
    for i in range(intervals + 1):
        foot = _point(a, b, i / intervals)
        m.beam(mat, foot, raised(foot, 1.06), .057)


def _column(m, mat, x, z, low, high, width):
    height, y = high - low, (low + high) / 2
    flange = .16 * width
    m.box(mat, (x, y, z), (.27 * width, height, width - .9 * flange))
    for side in (-1, 1):
        m.box(mat, (x, y, z + side * (width - flange) / 2), (width, height, flange))


def _shoe(m, a, x, z, mat, size=.67, height=.28):
    m.box(a.wall, (x, GRADE + height / 2, z), (size, height, size))
    level = GRADE + height
    m.box(mat, (x, level + .018, z), (size * .82, .036, size * .82))
    for dx in (-.31, .31):
        for dz in (-.31, .31):
            m.cyl(a.zinc, (x + dx * size, level + .058, z + dz * size), .032, .046, 6)
    return level + .036


def _bollard(m, a, x, z, height=.86):
    m.cyl(a.iron, (x, GRADE + .025, z), .137, .05, 12)
    m.cyl(a.rail, (x, GRADE + height / 2 + .029, z), .085, height, 12)
    m.cyl(a.rust, (x, GRADE + .11, z), .087, .13, 12)
    m.cyl(a.rail, (x, GRADE + height + .045, z), .085, .037, 12, .067)


def _yard(m, a, rng):
    xmin, xmax, zmin, zmax = -19.38, 19.38, -9.60, 9.60
    m.prism(a.joint, ((xmin, zmin + .34), (xmin + .34, zmin), (xmax - .34, zmin),
                      (xmax, zmin + .34), (xmax, zmax - .34), (xmax - .34, zmax),
                      (xmin + .34, zmax), (xmin, zmax - .34)), 0, GRADE - .014)
    xs = (-19.15, -15.6, -11.65, -7.46, -3.36, .93, 5.28, 9.68, 14.24, 19.15)
    zs = (-9.34, -5.36, -.61, 4.24, 9.34)
    for row, (front, back) in enumerate(pairwise(zs)):
        for left, right in pairwise(xs):
            tint = a.yard[rng.choice((0, 1, 1, 2) if row < 3 and left < 1 else (1, 2, 2, 3))]
            m.box(tint, ((left + right) / 2, GRADE - .009, (front + back) / 2),
                  (right - left - .021, .018, back - front - .021))

    # Tire arcs lead into the scale and run through the two loading gate posts.
    for offset in (-1.22, 1.22):
        for track in (-.074, .059):
            points = []
            for i in range(27):
                z = -8.97 + .41 * i
                x = MIXER_X + offset + track + .014 * min(0, z + 4.4) ** 2
                points.append((x, z))
            for (x0, z0), (x1, z1) in pairwise(points):
                if rng.random() < .18:
                    continue
                half = rng.uniform(.020, .054)
                m.quad(a.tire, (x0 - half, GRADE + .0016, z0), (x1 - half, GRADE + .0016, z1),
                       (x1 + half, GRADE + .0016, z1), (x0 + half, GRADE + .0016, z0))
    for x in (-5.68, -.90):
        for i in range(11):
            z = -8.72 + i * .38
            span = rng.uniform(.25, .374)
            m.box(a.lane, (x + rng.uniform(-.011, .011), GRADE + .0013, z), (.082, .002, span))
    for i in range(12):
        x = MIXER_X - 1.76 + .32 * i
        m.box(a.lane, (x, GRADE + .0013, -4.18), (rng.uniform(.22, .316), .002, .094))

    # The shallow drainage bar follows the mixer curb and its hose-down point.
    m.box(a.iron, (-6.91, GRADE + .005, -.94), (.31, .018, 2.73))
    for i in range(29):
        m.box(a.zinc, (-6.91, GRADE + .018, -2.23 + i * .092), (.27, .021, .039))
    for x, z in ((-6.49, -3.40), (.31, -3.40), (3.98, -3.48), (-8.74, -.12), (-17.68, .26)):
        _bollard(m, a, x, z)


def _rubble(m, mat, rng, x, y, z, radius):
    count = 5
    twist = rng.uniform(0, tau)
    bottom, top = [], []
    for i in range(count):
        ang = twist + tau * i / count
        width = radius * rng.uniform(.69, 1.25)
        u, v = cos(ang) * width, sin(ang) * width
        bottom.append((x + u, y - radius * .15, z + v))
        top.append((x + .58 * u - radius * .15, y + radius * rng.uniform(.29, .75), z + .59 * v))
    for i in range(count):
        j = i - 1
        m.tri(mat, bottom[j], top[j], top[i])
        m.tri(mat, bottom[j], top[i], bottom[i])
    for i in range(1, count - 1):
        m.tri(mat, top[0], top[i + 1], top[i])
        m.tri(mat, bottom[0], bottom[i], bottom[i + 1])


def _pile(m, rng, x, height, colors, pieces, radius_range, offset):
    stone = tuple(m.mat(f"Aggregate {colors[0]} {i + 1}", col, .93, finish="concrete")
                  for i, col in enumerate(colors[1:]))
    sides = 36
    summit = (x + offset, GRADE + height, .67)
    outline = []
    for i in range(sides):
        t = i * tau / sides
        spread = 1 + .037 * cos(5 * t + offset) + .014 * sin(11 * t) + rng.uniform(-.017, .017)
        outline.append((x + 1.96 * cos(t) * spread, -1.04 + 3.78 * sin(t) * spread))
    rings = []
    for f in (.13, .27, .43, .60, .75, .88, 1.0):
        ring = []
        for i, (edge_x, edge_z) in enumerate(outline):
            ang = i * tau / sides
            noise = sin(6 * ang + 3.6 * f) + .47 * cos(11 * ang - 2 * f)
            y = height * (1 - f) ** 1.08 + noise * min(f, 1 - f) * height * .083
            ring.append((summit[0] + f * (edge_x - summit[0]),
                         GRADE + .008 + y, summit[2] + f * (edge_z - summit[2])))
        rings.append(ring)

    facets = [(summit, rings[0][i], rings[0][i - 1]) for i in range(sides)]
    for inner, outer in pairwise(rings):
        for i in range(sides):
            facets.extend(((inner[i - 1], inner[i], outer[i - 1]),
                           (inner[i], outer[i], outer[i - 1])))
    for facet in facets:
        m.tri(stone[rng.choice((0, 0, 0, 0, 1, 2))], *facet)
    toe = [(u, GRADE - .009, v) for u, _, v in rings[-1]]
    for i in range(sides):
        m.quad(stone[0], toe[i - 1], rings[-1][i - 1], rings[-1][i], toe[i])
    areas = [dist((0, 0, 0), cross(subtract(b, a), subtract(c, a))) for a, b, c in facets]
    chips = tuple(m.mat(f"Chips of {colors[0]} {i + 1}", col, .94, finish="concrete")
                  for i, col in enumerate(colors[2:]))
    for p, q, r in rng.choices(facets, weights=areas, k=pieces):
        u, v = sorted((rng.random(), rng.random()))
        cx, y, z = (i * u + j * (v - u) + k * (1 - v) for i, j, k in zip(p, q, r))
        radius = radius_range[0] + (radius_range[1] - radius_range[0]) * rng.random() ** 2
        _rubble(m, rng.choice(chips), rng, cx, y + radius * .13, z, radius)


def _retaining_wall(m, a, x):
    # A cast panel with a sloped coping at the loader approach.
    profile = ((-5.38, GRADE), (-5.38, .39), (-2.03, 2.48),
               (2.99, 2.48), (2.99, GRADE))
    for side in (-1, 1):
        ring = [(x + side * .175, y, z) for z, y in profile]
        if side < 0:
            ring.reverse()
        for i in range(1, len(ring) - 1):
            m.tri(a.wall, ring[0], ring[i], ring[i + 1])
        for z, high in ((-3.49, 1.42), (-1.91, 2.41), (.39, 2.41), (2.16, 2.41)):
            m.box(a.joint, (x + side * .1765, (GRADE + high) / 2, z), (.003, high - GRADE, .017))
            for y in (.63, 1.65):
                if y < high:
                    _tube(m, a.joint, (x + side * .177, y, z + .32),
                          (x + side * .185, y, z + .32), .035, 8)
    for (z0, y0), (z1, y1) in pairwise((*profile, profile[0])):
        m.quad(a.scar if y0 > .35 and y1 > .35 else a.wall,
               (x - .175, y1, z1), (x + .175, y1, z1), (x + .175, y0, z0), (x - .175, y0, z0))
    m.box(a.oxide, (x, .35, -5.403), (.253, .47, .046))
    m.box(a.iron, (x, .32, -5.431), (.17, .24, .013))
    for i in range(3):
        y = .245 + i * .071
        m.beam(a.rail, (x + .078, y, -5.440), (x - .078, y + .048, -5.440), .026)


def _stocks(m, a, rng):
    for x in DIVIDERS:
        _retaining_wall(m, a, x)
    m.box(a.wall, (12.035, 1.11, 3.08), (13.81, 2.13, .30))
    m.box(a.scar, (12.035, 2.214, 3.08), (13.81, .085, .33))
    profiles = (
        (2.22, ("washed gravel", "#867765", "#968775", "#7c7065"), 570, (.035, .147), -.22),
        (2.30, ("washed sand", "#c8ac7c", "#c1a477", "#d1b587"), 80, (.022, .069), .24),
        (2.42, ("crushed drain stone", "#7d8280", "#969a92", "#666e6a"), 720, (.040, .164), .08),
    )
    for (left, right), (height, colors, pieces, rock_sizes, crest) in zip(pairwise(DIVIDERS), profiles):
        x = (left + right) / 2
        _pile(m, rng, x, height, colors, pieces, rock_sizes, crest)
        shade = m.mat(f"Spilled {colors[0]}", colors[2], .93, finish="concrete")
        for i in range(24):
            z = rng.uniform(-5.64, -4.31)
            dx = rng.uniform(-1.48, 1.48) * (z + 6.3) / 1.99
            _rubble(m, shade, rng, x + dx, GRADE + .014, z, rng.uniform(.024, .088))


def _deck(m, a, x0, x1, z0, z1, y):
    m.box(a.navy, ((x0 + x1) / 2, y - .089, (z0 + z1) / 2), (x1 - x0, .114, z1 - z0))
    for z in (z0 + .07, z1 - .07):
        m.beam(a.navy_light, (x0, y - .132, z), (x1, y - .132, z), .14, .198)
    m.box(a.zinc, ((x0 + x1) / 2, y - .016, (z0 + z1) / 2),
          (x1 - x0 - .075, .032, z1 - z0 - .075))


def _tread(m, a, x, y, z, run, width):
    # The nosing presents a low initial riser and a 40.5-degree bevel to the capsule.
    direction = 1 if run > 0 else -1
    cross_section = ((z, y - .11), (z, y - .082), (z + direction * .096, y),
                     (z + run + direction * .006, y), (z + run + direction * .006, y - .11))
    for side in (-1, 1):
        rim = [(x + side * width / 2, h, v) for v, h in cross_section]
        if side != direction:
            rim.reverse()
        for i in range(1, len(rim) - 1):
            m.tri(a.zinc, rim[0], rim[i], rim[i + 1])
    for i, ((z0, y0), (z1, y1)) in enumerate(pairwise((*cross_section, cross_section[0]))):
        corners = ((x - width / 2, y1, z1), (x + width / 2, y1, z1),
                   (x + width / 2, y0, z0), (x - width / 2, y0, z0))
        m.quad(a.navy_light if i == 1 else a.zinc, *(corners if direction > 0 else corners[::-1]))


def _stairs(m, a):
    turn, entry = 2.12, -2.37
    half = (GRADE + DECK) / 2
    left, right = 1.96, 3.30
    landing_z = 3.43
    width = 1.26
    _deck(m, a, 1.32, 3.95, turn, landing_z, half)
    _deck(m, a, DECK_X[1], 2.62, -3.72, entry, DECK)
    _guard(m, a.rail, (1.32, half, landing_z - .035), (3.95, half, landing_z - .035), a.navy)
    for x in (1.34, 3.94):
        _guard(m, a.rail, (x, half, turn), (x, half, landing_z - .035), a.navy)
        z = landing_z - .09
        low = _shoe(m, a, x, z, a.navy, .39, .16)
        _column(m, a.navy, x, z, low, half - .12, .17)
    m.beam(a.navy, (1.34, 1.0, landing_z - .09), (3.94, half - .19, landing_z - .09), .10)
    for x, y0, y1, z0, z1 in ((right, GRADE, half, entry, turn), (left, half, DECK, turn, entry)):
        for side in (-1, 1):
            edge = x + side * width / 2
            start, end = (edge, y0, z0), (edge, y1, z1)
            _guard(m, a.rail, start, end, spacing=1.18)
            m.beam(a.navy, (edge, y0 + .085, z0), (edge, y1 - .065, z1), .125, .222)
        steps = 16
        for i in range(steps):
            z = z0 + (z1 - z0) * i / steps
            y = y0 + (y1 - y0) * (i + 1) / steps
            _tread(m, a, x, y, z, (z1 - z0) / steps, width)
    _guard(m, a.rail, (DECK_X[1], DECK, -3.70), (2.61, DECK, -3.70), a.navy)
    _guard(m, a.rail, (2.61, DECK, -3.70), (2.61, DECK, entry), a.navy)
    _guard(m, a.rail, (DECK_X[1], DECK, entry), (1.33, DECK, entry), a.navy)


def _roof_height(x):
    return 13.10 + .174 * (x - HOUSE_X[0])


def _cladding(m, a, rng, x, z, ux, uz, span, openings):
    """Run folded sheet between the framed openings, following the mono-pitch roof."""
    def at(u, y, out=0):
        return x + ux * u - uz * out, y, z + uz * u + ux * out

    def rectangle(mat, left, right, bottom, top, out=0):
        m.quad(mat, at(left, bottom, out), at(right, bottom, out),
               at(right, top, out), at(left, top, out))

    breaks = {0, span, *(i * .235 for i in range(1, ceil(span / .235)))}
    for _, low, high, _, _ in openings:
        breaks.update((low, high))
    for i, (low, high) in enumerate(pairwise(sorted(breaks))):
        near = (low + high) / 2
        top = min(_roof_height(at(t, 0)[0]) for t in (low, high))
        gaps = [(y0, y1) for _, a0, a1, y0, y1 in openings if a0 < near < a1]
        start = DECK + .013
        segments = []
        for y0, y1 in sorted(gaps):
            if y0 > start + .024:
                segments.append((start, y0, False))
            start = y1
        segments.append((start, top, True))
        for y0, y1, eave in segments:
            left_y = _roof_height(at(low, 0)[0]) if eave else y1
            right_y = _roof_height(at(high, 0)[0]) if eave else y1
            panel = a.blue[(int(near / .94) + i // 8) % len(a.blue)]
            m.quad(panel, at(low, y0), at(high, y0), at(high, right_y), at(low, left_y))
            if high - low > .093:
                ridge = low + .039
                rib_y = _roof_height(at(ridge, 0)[0]) - .025 if eave else y1 - .020
                m.beam(a.blue[(i + 1) % len(a.blue)], at(ridge, y0 + .007, .016), at(ridge, rib_y, .016),
                       .036, .042)
            if i % 3 == 1 and high - low > .11:
                stain = near + rng.uniform(-.041, .030)
                end = y0 + min((y1 - y0) * .79, rng.uniform(.18, .62))
                m.tri(a.rust_light, at(stain - .037, y0 + .015, .007),
                      at(stain + .037, y0 + .015, .007), at(stain - .02, end, .007))
            if i % 7 == 1 and eave and high - low > .16:
                start = _roof_height(at(near, 0)[0]) - .039
                m.tri(a.rust_light, at(near - .024, start - rng.uniform(.17, .49), .007),
                      at(near + .048, start, .007), at(near - .014, start, .007))

    m.beam(a.navy_light, at(0, DECK + .10, .021), at(span, DECK + .10, .021), .079, .183)
    for u in (0, span):
        m.beam(a.navy_light, at(u, DECK, .019), at(u, _roof_height(at(u, 0)[0]), .019), .123, .135)

    for kind, l, r, b, t in openings:
        for u in (l, r):
            m.beam(a.navy_light, at(u, b, .007), at(u, t, .007), .067, .094)
        for y in (b, t):
            m.beam(a.zinc, at(l, y, .043), at(r, y, .043), .102, .067)
        if kind == "belt":
            continue
        rectangle(a.iron, l, r, b, t, -.066)
        if kind == "door":
            rectangle(a.blue[3], l + .055, r - .055, b + .06, t - .055, -.018)
            rectangle(a.zinc, l + .06, r - .06, b + .061, b + .26, -.006)
            rectangle(a.iron, l + .29, r - .29, t - .77, t - .26, -.007)
            rectangle(a.glass, l + .325, r - .325, t - .735, t - .295, -.002)
            m.beam(a.zinc, at(r - .18, b + .94, .031), at(r - .18, b + 1.10, .031), .039)
            continue
        if kind == "vent":
            for i in range(6):
                y = b + .093 + i * .093
                m.beam(a.zinc, at(l + .042, y, .011), at(r - .042, y, .011), .062, .046)
            continue
        for i in range(4):
            l0, r0 = l + (r - l) * i / 4, l + (r - l) * (i + 1) / 4
            rectangle((a.glass, a.pane, a.glass, a.glass)[i], l0 + .037, r0 - .037, b + .052, t - .047, -.038)
            if i:
                m.beam(a.zinc, at(l0, b, .018), at(l0, t, .018), .055)


def _mixing_tower(m, a, rng):
    x0, x1 = -6.55, .14
    z0, z1 = -2.80, 5.60
    for x in (x0, x1):
        for z in (z0, z1):
            foot = _shoe(m, a, x, z, a.navy, .78, .36)
            _column(m, a.navy, x, z, foot, DECK - .15, .41)
            m.box(a.navy_light, (x, 5.19, z), (.48, .27, .48))
        for y in (2.97, 5.24):
            m.beam(a.navy, (x, y, z0), (x, y, z1), .25, .26)
        for start, finish in ((z0, z1), (z1, z0)):
            m.beam(a.navy_light, (x, .61, start), (x, 5.21, finish), .148, .185)
    for z in (z0, z1):
        m.beam(a.navy, (x0, 5.42, z), (x1, 5.42, z), .47, .43)
        for x, direction in ((x0, 1), (x1, -1)):
            m.beam(a.navy, (x, 4.07, z), (x + direction * 1.62, 5.40, z), .19, .23)
            for i in range(3):
                _tube(m, a.zinc, (x + direction * .21, 5.08 + i * .09, z - .249),
                      (x + direction * .21, 5.08 + i * .09, z - .278), .034, 6)
    _deck(m, a, *DECK_X, *DECK_Z, DECK)
    for z in (DECK_Z[0] + .04, DECK_Z[1] - .04):
        _guard(m, a.rail, (DECK_X[0] + .04, DECK, z), (DECK_X[1] - .04, DECK, z), a.navy)
    for a0, b0 in ((DECK_Z[0] + .04, -3.70), (-2.37, DECK_Z[1] - .04)):
        _guard(m, a.rail, (DECK_X[1] - .034, DECK, a0), (DECK_X[1] - .034, DECK, b0), a.navy)
    for a0, b0 in ((DECK_Z[0] + .04, -.77), (.66, DECK_Z[1] - .04)):
        _guard(m, a.rail, (DECK_X[0] + .034, DECK, a0), (DECK_X[0] + .034, DECK, b0), a.navy)
    _stairs(m, a)

    x0, x1 = HOUSE_X
    z0, z1 = HOUSE_Z
    front = (("door", .70, 1.79, DECK + .04, 7.84), ("glass", 2.37, 5.02, 9.22, 10.02))
    east = (("belt", .05, 2.37, 11.01, 12.71), ("glass", 3.10, 5.56, 9.54, 10.35))
    west = (("door", .64, 1.72, DECK + .04, 7.84), ("vent", 3.15, 5.29, 10.72, 11.36))
    back = (("vent", 1.16, 3.64, 8.44, 9.11),)
    _cladding(m, a, rng, x1, z0, -1, 0, x1 - x0, front)
    _cladding(m, a, rng, x1, z1, 0, -1, z1 - z0, east)
    _cladding(m, a, rng, x0, z0, 0, 1, z1 - z0, west)
    _cladding(m, a, rng, x0, z1, 1, 0, x1 - x0, back)
    plane = [((x0 - .28, _roof_height(x0 - .28), z), (x1 + .26, _roof_height(x1 + .26), z))
             for z in (z0 - .29, z1 + .27)]
    (p, q), (r, s) = plane
    m.quad(a.blue_roof, p, r, s, q)
    m.quad(a.blue_roof, (q[0], q[1] - .11, q[2]), (s[0], s[1] - .11, s[2]),
           (r[0], r[1] - .11, r[2]), (p[0], p[1] - .11, p[2]))
    for first, last in ((p, q), (r, s), (p, r), (q, s)):
        m.beam(a.navy_light, first, last, .086, .17)
    for i in range(1, 18):
        z = z0 - .24 + i * .45
        m.beam(a.zinc, (p[0] + .055, p[1] + .032, z), (q[0] - .053, q[1] + .013, z), .035)
    for x, z in ((-4.92, 3.96), (-2.49, 4.72)):
        y = _roof_height(x)
        m.cyl(a.blue_roof, (x, y + .14, z), .32, .38, 16)
        m.cyl(a.zinc, (x, y + .36, z), .42, .14, 16, .28)
    m.box(a.navy, (-3.57, 11.48, z0 - .032), (3.62, .83, .078))
    m.sign("ARROYO READY MIX", (-3.57, 11.48, z0 - .081), 3.21, .53, color="#e5ddc1")

    # The weigh cone and telescoping sock leave a straight loading lane below.
    for bottom, top, r0, r1, mat in (
        (5.20, 5.54, 1.39, 1.42, a.iron), (4.11, 5.20, .43, 1.39, a.zinc),
        (3.94, 4.11, .38, .43, a.iron), (3.67, 3.94, .33, .38, a.rubber),
    ):
        m.cyl(mat, (MIXER_X, (bottom + top) / 2, MIXER_Z), r0, top - bottom, 36, r1)
    for i in range(6):
        m.cyl(a.rubber, (MIXER_X, 3.69 + .037 * i, MIXER_Z), .359 + .005 * i, .025, 28)
    for h, radius in ((4.38, .67), (4.79, 1.03), (5.19, 1.40)):
        m.cyl(a.oxide_light, (MIXER_X, h, MIXER_Z), radius + .035, .064, 36)
    for side in (-1, 1):
        x = MIXER_X + side * 1.07
        m.beam(a.zinc, (x, 5.55, MIXER_Z - .89), (MIXER_X + side * .43, 4.19, MIXER_Z - .26), .094)
        _tube(m, a.iron, (MIXER_X + side * .67, 4.92, MIXER_Z - 1.18),
              (MIXER_X + side * 1.30, 4.92, MIXER_Z - 1.18), .245, 20)
    for x, y, z in ((-5.58, 5.41, -2.80), (-.91, 5.41, -2.80), (-1.56, 8.34, -2.23)):
        m.box(a.iron, (x, y, z), (.54, .16, .34))
        m.box(a.light, (x, y - .084, z), (.44, .029, .267))
    m.beam(a.navy_light, (-1.56, 8.34, -2.23), (-1.56, 8.45, HOUSE_Z[0]), .088)

    # Operator isolator, water metering cabinet and exposed conduit.
    m.box(a.wall, (-6.94, GRADE + .10, -2.68), (.96, .20, .79))
    m.box(a.navy_light, (-6.94, .89, -2.68), (.78, 1.35, .58))
    m.box(a.zinc, (-6.94, 1.58, -2.69), (.87, .077, .663))
    m.box(a.iron, (-6.94, 1.14, -2.981), (.47, .39, .027))
    m.box(a.glass, (-6.94, 1.16, -3.001), (.33, .196, .016))
    m.box(a.rail, (-7.15, .83, -3.000), (.159, .106, .014))
    m.sign("MIXER", (-6.93, 1.44, -2.989), .49, .113, color="#e9dfc9")
    for x in (-7.08, -6.83):
        m.beam(a.zinc, (x, 1.49, -2.37), (x, 4.97, -2.37), .042)


def _belt_height(x):
    return 2.77 + (BELT_START - x) * (11.26 - 2.77) / (BELT_START - BELT_END)


def _gallery(m, a, rng):
    """A covered belt on an open web girder, with bolted inspection panels."""
    stations = [BELT_START + (BELT_END - BELT_START) * i / 12 for i in range(13)]

    def at(x, y, z):
        return x, _belt_height(x) + y, BELT_Z + z

    def sheet(mat, start, end, lower, upper, side, depth=1.10):
        corners = (at(start, lower, side * depth), at(end, lower, side * depth),
                   at(end, upper, side * depth), at(start, upper, side * depth))
        m.quad(mat, *(corners if side < 0 else corners[::-1]))

    for side in (-1, 1):
        z = side * 1.08
        for y, width, depth in ((-.78, .174, .184), (-.055, .185, .19), (.99, .113, .16)):
            m.beam(a.navy, at(BELT_START, y, z), at(BELT_END, y, z), width, depth)
        m.beam(a.zinc, at(BELT_START + .17, 1.045, side * 1.29),
               at(BELT_END - .05, 1.045, side * 1.29), .10, .088)
        for n, (start, end) in enumerate(pairwise(stations)):
            left = at(start, -.77 if n % 2 else -.06, z)
            right = at(end, -.06 if n % 2 else -.77, z)
            m.beam(a.navy_light, left, right, .114, .131)
            m.beam(a.navy, at(start, -.80, z), at(start, 1.03, z), .115, .145)
            window = n in (1, 3, 5, 8, 10)
            high, low = (.87, .30) if window else (.98, .04)
            if window:
                sheet(a.cover[1], start, end, .00, low, side)
                sheet(a.cover[0], start, end, high, 1.006, side)
                sheet(a.iron, start - .18, end + .16, low, high, side, 1.068)
                for i in range(3):
                    c0 = start - .18 + (end - start + .34) * i / 3
                    c1 = start - .18 + (end - start + .34) * (i + 1) / 3
                    sheet(a.pane if (i + n) % 4 == 0 else a.glass, c0 - .029, c1 + .029,
                          low + .057, high - .052, side, 1.077)
                    m.beam(a.zinc, at(c0, low, side * 1.112), at(c0, high, side * 1.112), .063)
                for y in (low, high):
                    m.beam(a.zinc, at(start, y, side * 1.13), at(end, y, side * 1.13), .056)
                sheet(a.cover[2], start, start - .18, low, high, side)
                sheet(a.cover[3], end + .16, end, low, high, side)
            else:
                sheet(a.cover[(n * 3 + side) % len(a.cover)], start, end, .00, 1.005, side)
            for i in range(1, 7):
                x = start + (end - start) * i / 7
                bands = ((.034, low - .021), (high + .019, 1.005)) if window else ((.034, 1.005),)
                for y0, y1 in bands:
                    m.beam(a.cover[(n + i // 2) % len(a.cover)], at(x, y0, side * 1.111),
                           at(x, y1, side * 1.111), .033, .045)
                if i % 2 and rng.random() < .72:
                    length = rng.uniform(.066, .184)
                    sheet(a.rust_light, x - .025, x - .076, .023, .023 + length, side, 1.107)
            if n in (0, 4, 7, 11):
                cut_x = start + (end - start) * .57
                m.beam(a.rust, at(cut_x, -.18, side * 1.20), at(cut_x, .088, side * 1.20), .083)

    for i, (start, end) in enumerate(pairwise(stations)):
        for side in (-1, 1):
            roof = (at(start, 1.405, 0), at(end, 1.405, 0),
                    at(end, 1.062, side * 1.27), at(start, 1.062, side * 1.27))
            m.quad(a.cover[(i + 2 * side) % len(a.cover)], *(roof if side > 0 else roof[::-1]))
            edge = at(start, 1.076, side * 1.271)
            m.beam(a.cover[2], edge, at(start, 1.424, 0), .043, .048)
        m.beam(a.navy, at(start, -.77, -1.08), at(start, -.77, 1.08), .154)
        m.beam(a.iron, at(start, .08, -1.00), at(start, .08, 1.00), .139)
        cover = (at(start, .017, -1.02), at(end, .017, -1.02), at(end, .017, 1.02), at(start, .017, 1.02))
        m.quad(a.rubber, *cover)
        m.quad(a.iron, *((x, y - .021, z) for x, y, z in reversed(cover)))
    m.beam(a.zinc, at(BELT_START + .15, 1.415, 0), at(BELT_END, 1.415, 0), .088)
    for x in (8.22, 17.27):
        floor = _belt_height(x) - .78
        for z in (BELT_Z - 1.14, BELT_Z + 1.14):
            base = _shoe(m, a, x, z, a.navy, .59, .24)
            _column(m, a.navy, x, z, base, floor, .261)
            m.box(a.navy_light, (x, floor - .09, z), (.48, .24, .33))
        for side in (-1, 1):
            m.beam(a.navy_light, (x, .47, BELT_Z + side * 1.14),
                   (x, floor - .13, BELT_Z - side * 1.14), .107, .132)
        m.beam(a.navy, (x, floor - .14, BELT_Z - 1.30), (x, floor - .14, BELT_Z + 1.30), .21, .24)

    # Tail pulley, enclosed skirt and the outlet into the mixer house.
    _tube(m, a.rubber, at(18.14, .19, -.93), at(18.14, .19, .93), .33, 18)
    _tube(m, a.zinc, at(18.14, .19, -.99), at(18.14, .19, .99), .144, 14)
    for side in (-1, 1):
        m.beam(a.iron, at(18.64, -.20, side * .94), at(17.24, .00, side * .94), .119, .34)
        m.beam(a.zinc, at(18.51, .49, side * .93), at(17.89, .69, side * .93), .111)
    m.box(a.oxide, (18.34, 3.12, BELT_Z + .60), (.91, .57, .81))
    m.box(a.iron, (18.40, 3.16, BELT_Z + .65), (.76, .23, .79))
    m.box(a.navy_light, (BELT_END - .03, 11.09, BELT_Z), (.245, .30, 2.47))


def _collectors(m, a):
    feed_z = 7.07
    for left, right in pairwise(DIVIDERS):
        x = (left + right) / 2
        # A welded inverted hopper with its interior face and open grizzly.
        def rectangle(y, width, depth):
            return [(x - width, y, feed_z - depth), (x + width, y, feed_z - depth),
                    (x + width, y, feed_z + depth), (x - width, y, feed_z + depth)]

        rim = rectangle(3.21, 1.57, .99)
        cone = rectangle(1.47, .39, .38)
        well = rectangle(3.21, 1.53, .95)
        throat = rectangle(1.55, .35, .34)
        for i in range(4):
            j = i - 1
            m.quad(a.oxide_light, cone[j], rim[j], rim[i], cone[i])
            m.quad(a.rust, throat[i], well[i], well[j], throat[j])
            m.quad(a.zinc, rim[i], rim[j], well[j], well[i])
            m.beam(a.oxide, rim[j], rim[i], .097, .12)
        m.box(a.iron, (x, 1.49, feed_z), (.74, .087, .704))
        for i in range(12):
            u = x - 1.49 + i * .27
            m.beam(a.rust, (u, 3.205, feed_z - .94), (u, 3.205, feed_z + .94), .072, .077)
        for dx in (-1.35, 1.35):
            for z in (feed_z - .76, feed_z + .76):
                plinth = _shoe(m, a, x + dx, z, a.oxide, .37, .13)
                _column(m, a.oxide, x + dx, z, plinth, 3.17, .157)
            m.beam(a.oxide, (x + dx, 1.03, feed_z - .77), (x + dx, 2.37, feed_z + .77), .071)
    m.box(a.iron, (12.50, 1.14, feed_z), (12.15, .41, 1.04))
    m.box(a.zinc, (12.50, 1.38, feed_z), (12.13, .13, 1.00))
    for i in range(10):
        x = 6.72 + i * 1.26
        m.box(a.navy, (x, .55, feed_z), (.16, 1.01, .82))
    m.beam(a.iron, (17.81, 1.30, feed_z), (18.34, 2.59, BELT_Z + .55), .66, .57)
    _tube(m, a.navy, (18.33, 1.15, feed_z - .56), (18.33, 1.15, feed_z + .64), .19)


def _silo_shell(m, a, rng, x, z, radius, high, index):
    def at(angle, y, extra=0):
        return x + (radius + extra) * cos(angle), y, z + (radius + extra) * sin(angle)

    def normal(angle):
        return cos(angle), 0, sin(angle)

    def strip(mat, t0, t1, low, top, extra=0):
        m._face(mat, (at(t0, low, extra), at(t0, top, extra), at(t1, top, extra), at(t1, low, extra)),
                normals=(normal(t0), normal(t0), normal(t1), normal(t1)))

    seams = (7.94, 9.56, 11.30, 13.10, high)
    segments = 72
    for band, (low, top) in enumerate(pairwise(seams)):
        for i in range(segments):
            t0, t1 = i * tau / segments, (i + 1) * tau / segments
            wash = sin(t0 + index * 1.42) + .43 * cos(3 * t0 - band)
            shade = min(3, max(0, round(1.38 + .93 * wash + .26 * (band - 1))))
            strip(a.teal[shade], t0, t1, low, top)
            strip(a.oxide_light if i % 11 in (3, 4) else a.rust, t0, t1,
                  low - .022, low + .025, .017)
            if (i - 3 * band - 2 * index) % 18 == 0:
                strip(a.patina, t0 + .022, t0 + .034, low + .032, top - .015, .006)
        for j in range(22):
            angle = (j + rng.uniform(.14, .87)) * tau / 22
            width = rng.uniform(.008, .041)
            length = rng.uniform(.13, .52) * (1.34 if band == 0 else 1.0)
            tint = a.rust_light if j % 4 == 2 else a.patina
            points = (at(angle - width, low + .035 + length, .010),
                      at(angle + width * .23, low + .035 + .52 * length, .010),
                      at(angle + width, low + .034, .010), at(angle - width, low + .035, .010))
            m._face(tint, points, normals=tuple(normal(angle) for _ in points))
        for j in range(17):
            angle = (j + rng.uniform(.17, .83)) * tau / 17
            width = rng.uniform(.009, .034)
            length = rng.uniform(.18, .66)
            m._face(a.rust_light, (at(angle - width, top - .027, .011), at(angle + width, top - .039, .011),
                                  at(angle + width * .43, top - length, .011)),
                    normals=(normal(angle),) * 3)

    m.cyl(a.teal[2], (x, high + .174, z), radius + .028, .348, segments, radius * .74)
    m.cyl(a.oxide_light, (x, high + .022, z), radius + .042, .081, segments)
    m.cyl(a.iron, (x, high + .47, z + .30), .382, .26, 18)
    m.cyl(a.zinc, (x, high + .65, z + .30), .46, .14, 18, .31)
    m.box(a.teal[0], (x - .63, high + .54, z - .36), (.52, .43, .58))
    for i in range(5):
        m.box(a.zinc, (x - .63, high + .429 + i * .052, z - .667), (.46, .024, .044))

    walk_y = high + .22
    rail_radius = radius * .89
    n = 16
    for i in range(n):
        angle, next_angle = i * tau / n, (i + 1) * tau / n
        outer, inner = radius * .936, radius * .776
        m.quad(a.zinc, at(angle, walk_y, outer - radius), at(angle, walk_y, inner - radius),
               at(next_angle, walk_y, inner - radius), at(next_angle, walk_y, outer - radius))
        if i not in (11, 12):
            _guard(m, a.rail, at(angle, walk_y, rail_radius - radius),
                   at(next_angle, walk_y, rail_radius - radius), a.oxide_light)
    # This plate follows the curve of the shell closely enough for a readable ID.
    m.box(a.teal[0], (x, high - 2.25, z - radius - .015), (.57, .41, .033))
    m.sign(f"C{index + 1}", (x, high - 2.25, z - radius - .036), .44, .29, color="#eae1c9")


def _ladder(m, a, x, z, bottom, top, roof_bridge):
    half = .28
    for side in (-1, 1):
        sx = x + side * half
        m.beam(a.oxide, (sx, bottom, z), (sx, top + .94, z), .062)
        for i in range(ceil((top - bottom) / 1.34)):
            y = bottom + i * 1.34 + .45
            m.beam(a.zinc, (sx, y, z), (sx, y, z + .31), .044)
    for i in range(ceil((top - bottom) / .263)):
        y = bottom + i * .263 + .16
        if y < top + .07:
            m.beam(a.zinc, (x - half, y, z), (x + half, y, z), .045)
    cage_bottom = bottom + 2.22
    cage_top = top + .90
    angles = [(i / 10 - .5) * tau for i in range(6)]

    def arc(angle, y):
        return x + .453 * cos(angle), y, z + .453 * sin(angle)

    for y in [cage_bottom + .94 * i for i in range(ceil((cage_top - cage_bottom) / .94))] + [cage_top]:
        for t0, t1 in pairwise(angles):
            m.beam(a.zinc, arc(t0, y), arc(t1, y), .049, .041)
    for t in angles:
        m.beam(a.zinc, arc(t, cage_bottom), arc(t, cage_top), .032)
    m.box(a.zinc, (x, top - .039, (z + roof_bridge) / 2), (.89, .078, roof_bridge - z))


def _silos(m, a, rng):
    collar = 7.94
    for i, (x, z, radius, cap) in enumerate(SILOS):
        leg = radius * .776
        for dx in (-leg, leg):
            for dz in (-leg, leg):
                low = _shoe(m, a, x + dx, z + dz, a.oxide, .66, .36)
                _column(m, a.oxide, x + dx, z + dz, low, collar + .05, .318)
                for y in (2.58, 5.08, 7.62):
                    m.box(a.oxide_light, (x + dx, y, z + dz), (.369, .172, .36))
        for side in (-1, 1):
            xside, zside = x + side * leg, z + side * leg
            for low, high in ((.54, 2.63), (2.63, 5.12), (5.12, 7.67)):
                for d in (-leg, leg):
                    m.beam(a.oxide, (xside, low, z + d), (xside, high, z - d), .111, .126)
                    if side == 1 or i == 1 or low >= 2.60:
                        m.beam(a.oxide_light, (x + d, low, zside), (x - d, high, zside), .113, .13)
            for y in (2.57, 5.08, 7.71):
                m.beam(a.oxide, (x - leg, y, zside), (x + leg, y, zside), .173, .183)
                m.beam(a.oxide, (xside, y, z - leg), (xside, y, z + leg), .173, .183)

        m.cyl(a.oxide_light, (x, (4.11 + collar) / 2, z), .36, collar - 4.11, 60, radius - .02)
        for y, r in ((4.13, .37), (5.41, .98), (7.89, radius - .014)):
            m.cyl(a.oxide, (x, y, z), r + .042, .093, 48)
        for i0 in range(12):
            angle = i0 * tau / 12
            m.beam(a.oxide, (x + .41 * cos(angle), 4.18, z + .41 * sin(angle)),
                   (x + radius * cos(angle), 7.89, z + radius * sin(angle)), .045, .048)
        m.cyl(a.iron, (x, 3.99, z), .28, .31, 24)
        m.box(a.oxide, (x, 3.79, z), (.76, .35, .63))
        _silo_shell(m, a, rng, x, z, radius, cap, i)

        access_x, access_z = x + .42, z - radius - .25
        _ladder(m, a, access_x, access_z, DECK if i == 0 else GRADE, cap + .234,
                z - radius * .68)
        pipe_x, pipe_z = x - 1.05, z - radius - .22
        m.cyl(a.zinc, (pipe_x, (1.01 + cap + .31) / 2, pipe_z), .087, cap + .31 - 1.01, 16)
        for y in (1.21, 3.55, 6.05, 8.44, 10.77, 13.35):
            m.cyl(a.oxide, (pipe_x, y, pipe_z), .116, .079, 14)
            m.beam(a.zinc, (pipe_x, y, pipe_z), (pipe_x, y, pipe_z + (.98 if y < collar else .61)), .052)
        _tube(m, a.iron, (pipe_x, 1.02, pipe_z - .27), (pipe_x, 1.02, pipe_z + .06), .128)
        _tube(m, a.zinc, (pipe_x, cap + .29, pipe_z), (pipe_x, cap + .53, pipe_z + .26), .087)
        _tube(m, a.zinc, (pipe_x, cap + .53, pipe_z + .26), (x, cap + .53, z + .21), .087)
        for x_guard in (x - 1.77, x + 1.53):
            _bollard(m, a, x_guard, pipe_z - .34, .69)

    bridge_x0, bridge_x1 = -11.06, DECK_X[0]
    bridge_z0, bridge_z1 = -.77, .66
    _deck(m, a, bridge_x0, bridge_x1, bridge_z0, bridge_z1, DECK)
    for z in (bridge_z0 + .034, bridge_z1 - .034):
        _guard(m, a.rail, (bridge_x0 + .037, DECK, z), (bridge_x1, DECK, z), a.navy)
    _guard(m, a.rail, (bridge_x0 + .037, DECK, bridge_z0 + .034),
           (bridge_x0 + .037, DECK, bridge_z1 - .034), a.navy)
    m.beam(a.navy, (-8.96, 4.20, .96), (-10.37, 5.55, .50), .17, .19)

    # Two independent screw conveyors carry powder from the rotary gates.
    for low, top in (((-10.59, 3.98, 2.60), (-6.08, 7.25, 2.81)),
                     ((-16.06, 3.90, 3.56), (-6.06, 8.44, 5.10))):
        _tube(m, a.zinc, low, top, .224, 18)
        for t in (.05, .38, .68, .93):
            _tube(m, a.iron, _point(low, top, t), _point(low, top, t + .021), .264, 18)
        _tube(m, a.navy, (low[0] - .40, low[1] - .25, low[2]), low, .286, 16)
        _tube(m, a.oxide_light, (low[0] - .43, low[1] - .27, low[2]), low, .13, 14)
    _tube(m, a.iron, (-16.06, 3.88, 2.55), (-16.06, 3.88, 3.75), .252, 18)


def build(m):
    a = _materials(m)
    rng = Random(54071)
    _yard(m, a, rng)
    _stocks(m, a, rng)
    _collectors(m, a)
    _gallery(m, a, rng)
    _mixing_tower(m, a, rng)
    _silos(m, a, rng)
