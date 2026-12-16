"""Rivet Truck Works, a two-bay diesel shop with its original bridge crane."""

from itertools import pairwise
from math import cos, radians, sin, tau
from random import Random
from types import SimpleNamespace

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Ремонт фур Rivet"
CATEGORY = "Промзона"

WEST, EAST = -11.73, 11.73
FRONT, BACK = -7.58, 11.12
FLOOR = .036
SLAB = (-12.18, 12.18, -11.55, 11.45)
HEAD = 8.44
BAYS = ((1.38, 10.36, FLOOR, 6.28), (-10.31, -1.35, FLOOR, 6.08))
CLERESTORY = ((1.61, 10.22, 7.20, 8.10), (-10.17, -1.57, 7.20, 8.10))
TRUCK = (5.84, -2.04)

FRONT_FACE = (0, FRONT, 1, 0)
BACK_FACE = (0, BACK, -1, 0)
LEFT_FACE = (EAST, 0, 0, 1)
RIGHT_FACE = (WEST, 0, 0, -1)


def spot(name, x, y, z, pitch, strength, reach, cone):
    return ({"name": name, "translation": (x, y, z),
             "rotation": (sin(pitch / 2), 0, 0, cos(pitch / 2))},
            {"type": "spot", "color": (1, .83, .65), "intensity": strength, "range": reach,
             "spot": {"innerConeAngle": .32, "outerConeAngle": cone}})


LIGHTS = [
    spot("Rivet bay 01 high-bay", 5.82, 7.17, -1.22, -tau / 4, 3.3, 14.5, 1.01),
    spot("Rivet bay 02 high-bay", -5.82, 7.17, -1.22, -tau / 4, 3.3, 14.5, 1.01),
    spot("Rivet bay 01 approach", 5.88, 6.95, FRONT - .62, -1.28, 1.18, 10.3, .81),
    spot("Rivet bay 02 approach", -5.88, 6.95, FRONT - .62, -1.28, 1.18, 10.3, .81),
]


def finishes(m):
    return SimpleNamespace(
        slab=m.mat("Hard-trowelled shop concrete", "#a49b88", .89, finish="concrete"),
        apron=m.mat("Sun-bleached forecourt concrete", "#aaa291", .90, finish="concrete"),
        plinth=m.mat("Salt-stained wall footing", "#b2a58d", .87, finish="concrete"),
        joint=m.mat("Concrete scored joints", "#6d675b", .93),
        concrete_dark=m.mat("Damp footing and tyre traces", "#888375", .94, finish="concrete"),
        oil=m.mat("Old oil soaked into the floor", "#766d60", .84, finish="concrete"),
        siding=tuple(m.mat(f"Rivet oxidised turquoise panel {i + 1}", color, .66, .22)
                     for i, color in enumerate(("#66918e", "#6e9691", "#749f98", "#5d8685", "#7ca29a"))),
        zinc=m.mat("Aged galvanised flashing", "#92958c", .51, .49),
        liner=m.mat("Warm grey corrugated shop liner", "#a09b88", .74, .23),
        liner_dark=m.mat("Unpainted roof liner", "#767d74", .71, .34),
        roof=tuple(m.mat(f"Rolled zinc roof sheet {i + 1}", color, .64, .44)
                   for i, color in enumerate(("#7c8b87", "#87918b", "#798982", "#899a94"))),
        teal=m.mat("Petrol blue enamel", "#3d7371", .54, .24),
        salt=m.mat("Chalky salt and failed primer", "#909989", .84, .09),
        rust=(
            m.mat("Subdued red oxide undercoat", "#a27656", .86, .10),
            m.mat("Dark corrosion at folds", "#755343", .91, .08),
            m.mat("Salt turned steel at seams", "#82988c", .81, .10),
        ),
        charcoal=m.mat("Blackened steel frames", "#38403c", .63, .34),
        steel=m.mat("Shop grey structural steel", "#59625d", .58, .38),
        bronze=m.mat("Sealed brown factory sash", "#695946", .54, .32),
        glass=tuple(m.mat(f"Rivet dusty wired pane {i + 1}", color, .28, .18, alpha=.68)
                    for i, color in enumerate(("#647e7c", "#8da39f", "#718984", "#849994"))),
        chrome=m.mat("Brushed aluminium and bright steel", "#b7c3c0", .22, .77),
        dark=m.mat("Oiled black steel", "#302f2b", .61, .26),
        rubber=m.mat("Graphite tyre sidewall", "#353432", .88),
        tyre=m.mat("Black tyre tread and hoses", "#282927", .88),
        yellow=m.mat("Rivet crane yellow", "#dba63e", .46, .22),
        yellow_dark=m.mat("Burnished safety yellow", "#a97926", .68, .21),
        paint=m.mat("Ochre traffic paint", "#e7b848", .74),
        paint_worn=m.mat("Scuffed ochre traffic paint", "#bc9752", .85),
        ivory=m.mat("Dirty ivory walk-lane paint", "#cfc2a1", .77),
        lamp=m.mat("Warm opal lens", "#fff2ce", .28, emission=.98),
        brass=m.mat("Dark brass couplings", "#9f7d4a", .51, .54),
        box=m.mat("Unprinted kraft cartons", "#a78962", .95),
        tape=m.mat("Carton sealing tape", "#c3ae87", .77),
        wood=m.mat("Used Douglas fir worktop", "#a78764", .79, finish="wood"),
        faded=m.mat("Crate stamp paint", "#8e9b90", .79),
        putty=m.mat("Cream enamel cabinets and canisters", "#d2c2a2", .62),
        oil_blue=m.mat("Deep blue tool enamel", "#46676c", .56, .28),
        tool_red=m.mat("Oxide red drawers and equipment", "#a74231", .51, .30),
        red=m.mat("Rivet fleet maroon enamel", "#a3372b", .35, .28),
        red_lip=m.mat("Rivet rubbed red bonnet edges", "#be5140", .43, .22),
        red_dark=m.mat("Rivet dark red chassis panels", "#69352b", .53, .28),
        truck_glass=m.mat("Rivet tractor safety glass", "#526d71", .19, .40),
        truck_dark_glass=m.mat("Tractor glass along roof seal", "#3e5052", .25, .26),
        tail=m.mat("Tail light red lens", "#a72920", .26, emission=.15),
        amber=m.mat("Amber marker lens", "#f0ac43", .30, emission=.25),
    )


def block(m, mat, x0, x1, y0, y1, z0, z1):
    m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
          (x1 - x0, y1 - y0, z1 - z0))


def at(face, u, y, depth=0):
    x, z, tx, tz = face
    return x + tx * u + tz * depth, y, z + tz * u - tx * depth


def wall_box(m, mat, face, a, b, low, high, inner, outer):
    m.box(mat, at(face, (a + b) / 2, (low + high) / 2, (inner + outer) / 2),
          (b - a, high - low, outer - inner), 90 if face[3] else 0)


def wall_quad(m, mat, face, a, b, low, high, da, db=None, inside=False):
    db = da if db is None else db
    corners = (at(face, a, low, da), at(face, a, high, da),
               at(face, b, high, db), at(face, b, low, db))
    m.quad(mat, *(reversed(corners) if inside else corners))


def wall_sign(m, text, face, u, y, depth, width, height, color="#f0ddba"):
    yaw = {(1, 0): 0, (0, 1): -90, (-1, 0): 180, (0, -1): 90}[face[2:]]
    m.sign(text, at(face, u, y, depth), width, height, yaw, color)


def rings(m, center, axis, profile, segments, closed=False):
    """Revolve an axial outline. Each station supplies distance, radius and finish."""
    guide = (0, 1, 0) if abs(axis[1]) < .99 else (1, 0, 0)
    u = normalized(cross(axis, guide))
    v = cross(axis, u)
    angles = [(cos(tau * i / segments), sin(tau * i / segments)) for i in range(segments)]
    radials = [tuple(c * a + s * b for a, b in zip(u, v)) for c, s in angles]
    points = [[tuple(co + t * a + r * d for co, a, d in zip(center, axis, radial))
               for radial in radials] for t, r, _ in profile]
    count = len(profile) if closed else len(profile) - 1
    for k in range(count):
        j = (k + 1) % len(profile)
        t0, r0, mat = profile[k]
        t1, r1, _ = profile[j]
        normals = [normalized(tuple((r0 - r1) * a + (t1 - t0) * d for a, d in zip(axis, radial)))
                   for radial in radials]
        for i in range(segments):
            last = i - 1
            m._face(mat, (points[k][last], points[k][i], points[j][i], points[j][last]),
                    normals=(normals[last], normals[i], normals[i], normals[last]))
    if not closed:
        for i in range(segments):
            t, _, mat = profile[0]
            cap = tuple(co + t * a for co, a in zip(center, axis))
            m.tri(mat, cap, points[0][i], points[0][i - 1])
            t, _, mat = profile[-1]
            cap = tuple(co + t * a for co, a in zip(center, axis))
            m.tri(mat, cap, points[-1][i - 1], points[-1][i])


def tube(m, mat, a, b, radius, segments=12, end_radius=None):
    axis = normalized(subtract(b, a))
    length = sum((x - y) ** 2 for x, y in zip(a, b)) ** .5
    rings(m, a, axis, ((0, radius, mat), (length, radius if end_radius is None else end_radius, mat)), segments)


def pipe_run(m, mat, points, radius, segments=10):
    for a, b in zip(points, points[1:]):
        tube(m, mat, a, b, radius, segments)


def wall_bands(start, end, low, high, holes):
    active = [(a, b, max(low, sill), min(head, high)) for a, b, sill, head in holes
              if sill < high and head > low]
    cuts = sorted({start, end, *(u for a, b, _, _ in active for u in (a, b) if start < u < end)})
    for a, b in pairwise(cuts):
        cursor = low
        occupied = sorted((sill, head) for u, v, sill, head in active if u < b and v > a)
        for sill, head in occupied:
            if cursor < sill:
                yield a, b, cursor, sill
            cursor = max(cursor, head)
        if cursor < high:
            yield a, b, cursor, high


RIB = .288
FOLD = ((0, .009), (.044, .009), (.091, .065), (.196, .065), (.243, .009), (RIB, .009))


def folded_spans(a, b):
    for i in range(int(a // RIB), int(b // RIB) + 1):
        for (u0, da), (u1, db) in zip(FOLD, FOLD[1:]):
            u0, u1 = i * RIB + u0, i * RIB + u1
            left, right = max(a, u0), min(b, u1)
            if right - left > 1e-6:
                pitch = (db - da) / (u1 - u0)
                yield i, left, right, da + pitch * (left - u0), da + pitch * (right - u0)


def oxide_patch(m, mat, face, a, b, y, height, da, db, rng):
    """A paint chip follows the folded steel face at either edge of a sheet."""
    width = b - a
    shape = ((.06, .12), (.25, -.04), (.61, .09), (.95, .19),
             (.73, .40), (.68, .72), (.45, 1), (.37, .49), (.15, .55))
    outline = [(a + u * width, y + v * height * rng.uniform(.72, 1)) for u, v in shape]
    ring, tris = polygon(outline)
    points = [at(face, u, h, da + (db - da) * (u - a) / width + .0021) for u, h in ring]
    for i, j, k in tris:
        m.tri(mat, points[k], points[j], points[i])


def cladding(m, p, face, start, end, holes, seed):
    rng = Random(seed)
    colors = [rng.choice(p.siding) for _ in range(160)]
    for a, b, low, high in wall_bands(start, end, FLOOR, 1.14, holes):
        wall_box(m, p.plinth, face, a, b, low, high, -.24, .047)
        if low == FLOOR:
            wall_quad(m, p.concrete_dark, face, a, b, low + .008, low + .10, .049)
    for a, b, low, high in wall_bands(start, end, 1.14, HEAD, holes):
        for i, u, v, da, db in folded_spans(a, b):
            mat = colors[(i // 3) % len(colors)]
            wall_quad(m, mat, face, u, v, low, high, da, db)
            wall_quad(m, p.liner, face, u, v, low, high, -.219 - da * .55, -.219 - db * .55, True)
            if high - low < .14 or v - u < .024:
                continue
            stretch = min((high - low) * .44, .68)
            if rng.random() < (.24 if low == 1.14 else .10):
                oxide_patch(m, rng.choice(p.rust), face, u, v, low + .02,
                            stretch * rng.uniform(.20, 1), da, db, rng)
            if rng.random() < (.23 if high == HEAD else .15):
                oxide_patch(m, rng.choice(p.rust), face, u, v, high - .025,
                            -stretch * rng.uniform(.21, 1.0), da, db, rng)
            if high - low > 1.3 and rng.random() < .045:
                oxide_patch(m, rng.choice(p.rust), face, u, v, rng.uniform(low + .28, high - .43),
                            rng.uniform(.08, .36), da, db, rng)
    for a, b, _, _ in wall_bands(start, end, 1.13, 1.17, holes):
        wall_box(m, p.zinc, face, a, b, 1.116, 1.165, -.245, .087)
    for a, b, sill, head in holes:
        for u in (a, b):
            wall_box(m, p.zinc, face, u - .034, u + .034, sill, head, -.28, .092)
        if sill > FLOOR + .10:
            wall_box(m, p.zinc, face, a - .04, b + .04, sill - .060, sill + .028, -.29, .135)
        wall_box(m, p.zinc, face, a - .04, b + .04, head - .046, head + .065, -.28, .132)


def sash(m, p, face, aperture, count):
    a, b, sill, head = aperture
    middle = sill + (head - sill) * .59
    for y in (sill + .048, middle, head - .045):
        wall_box(m, p.bronze, face, a, b, y - .034, y + .034, -.255, .018)
    for i in range(count + 1):
        u = a + .046 + (b - a - .092) * i / count
        wall_box(m, p.bronze, face, u - .032, u + .032, sill, head, -.25, .016)
    for i in range(count):
        u0 = a + .078 + (b - a - .092) * i / count
        u1 = a + .014 + (b - a - .092) * (i + 1) / count
        for j, (low, high) in enumerate(((sill + .080, middle - .032), (middle + .032, head - .079))):
            wall_quad(m, p.glass[(i * 3 + j * 2 + i // 4) % 4], face, u0, u1, low, high, -.11)


def personnel_door(m, p, face, opening):
    a, b, sill, head = opening
    wall_box(m, p.charcoal, face, a + .025, b - .025, sill, head, -.26, -.085)
    wall_box(m, p.teal, face, a + .079, b - .079, sill + .021, head - .085, -.273, -.065)
    wall_box(m, p.bronze, face, a + .19, b - .19, head - .68, head - .24, -.282, -.053)
    wall_quad(m, p.glass[1], face, a + .23, b - .23, head - .635, head - .283, -.050)
    wall_box(m, p.zinc, face, a + .11, b - .11, sill + .07, sill + .34, -.292, -.053)
    wall_box(m, p.chrome, face, a + .11, a + .28, sill + .985, sill + 1.035, -.097, .012)


def girder(m, mat, a, b, width, depth):
    web = width * .23
    lip = depth * .15
    m.beam(mat, a, b, web, depth - lip)
    for sign in (-1, 1):
        rise = sign * (depth - lip) / 2
        m.beam(mat, (a[0], a[1] + rise, a[2]), (b[0], b[1] + rise, b[2]), width, lip)


def portal(m, p, aperture):
    a, b, low, head = aperture
    for u, side in ((a, -1), (b, 1)):
        wall_box(m, p.charcoal, FRONT_FACE, u - .078, u + .078, low, head + .055, -.49, .113)
        wall_box(m, p.zinc, FRONT_FACE, u + side * .11 - .028, u + side * .11 + .028,
                 low + .09, head + .11, -.44, .152)
        wall_box(m, p.steel, FRONT_FACE, u - .136, u + .136, low, .67, -.55, .136)
    wall_box(m, p.charcoal, FRONT_FACE, a - .13, b + .13, head - .048, head + .255, -.49, .138)
    for i in range(5):
        y = head + .025 + i * .06
        wall_box(m, p.steel, FRONT_FACE, a + .06, b - .06, y, y + .041, -.518, -.465)
    tube(m, p.zinc, (a - .055, head + .19, FRONT + .48), (b + .055, head + .19, FRONT + .48), .15)


def roof_level(z):
    ridge = 1.64
    return 8.47 + .42 * (1 - abs(z - ridge) / (ridge + 7.85 if z < ridge else 11.4 - ridge))


def roof(m, p):
    x0, x1 = -11.95, 11.95
    z0, ridge, z1 = -7.82, 1.64, 11.35

    def skin(mat, a, b, start, end, rise):
        corners = [(a, roof_level(start) + rise, start), (a, roof_level(end) + rise, end),
                   (b, roof_level(end) + rise, end), (b, roof_level(start) + rise, start)]
        m.quad(mat, *(corners if rise >= 0 else reversed(corners)))

    for index, (a, b) in enumerate(((z0, ridge), (ridge, z1))):
        skin(p.liner_dark, x0, x1, a, b, -.098)
        for i in range(61):
            left, right = x0 + (x1 - x0) * i / 61, x0 + (x1 - x0) * (i + 1) / 61
            skin(p.roof[(i * 3 + i // 4 + index) % 4], left, right, a, b, 0)
            m.beam(p.zinc, (left, roof_level(a) + .008, a), (left, roof_level(b) + .008, b), .021, .051)
        for x in (x0, x1):
            m.beam(p.zinc, (x, roof_level(a) - .07, a), (x, roof_level(b) - .07, b), .095, .235)
    for face, direction in ((LEFT_FACE, 1), (RIGHT_FACE, -1)):
        start, end = sorted((FRONT * direction, BACK * direction))
        for i, u, v, da, db in folded_spans(start, end):
            lo, hi = roof_level(u * direction) - .039, roof_level(v * direction) - .039
            corners = (at(face, u, HEAD, da), at(face, u, lo, da),
                       at(face, v, hi, db), at(face, v, HEAD, db))
            m.quad(p.siding[(i // 3) % len(p.siding)], *corners)
            m.quad(p.liner, *(at(face, h, y, -.225) for h, y in ((v, HEAD), (v, hi), (u, lo), (u, HEAD))))
    for z in (z0, ridge, z1):
        m.box(p.zinc, (0, roof_level(z) - .025, z), (24.00, .145, .184))
    for face in (FRONT_FACE, BACK_FACE):
        wall_box(m, p.teal, face, WEST - .09, EAST + .09, 8.33, 8.59, -.29, .13)
        wall_box(m, p.zinc, face, WEST - .16, EAST + .16, 8.535, 8.635, -.37, .163)
    for x, z, radius in ((5.52, -.86, .24), (-6.77, 4.02, .29), (8.79, 7.44, .18)):
        y = roof_level(z)
        m.box(p.zinc, (x, y - .025, z), (radius * 3.4, .17, radius * 3.4))
        m.cyl(p.zinc, (x, y + .22, z), radius, .54, 18)
        m.cyl(p.charcoal, (x, y + .48, z), radius * 1.39, .13, 18)
        m.cyl(p.zinc, (x, y + .57, z), radius * 1.49, .08, 18, radius * .55)
    m.box(p.steel, (-1.43, roof_level(7.7) + .22, 7.7), (1.42, .53, 1.24))
    m.box(p.zinc, (-1.43, roof_level(7.7) + .52, 7.7), (1.64, .105, 1.46))
    for y in (.16, .25, .34, .43):
        m.box(p.charcoal, (-1.43, roof_level(7.7) + y, 7.075), (1.25, .035, .043))


def shell(m, p):
    block(m, p.slab, SLAB[0], SLAB[1], 0, FLOOR, SLAB[2], SLAB[3])
    cladding(m, p, FRONT_FACE, WEST, EAST, (*BAYS, *CLERESTORY), 141)
    for opening in CLERESTORY:
        sash(m, p, FRONT_FACE, opening, 11)
    for opening in BAYS:
        portal(m, p, opening)
    rear_roller = (1.24, 5.56, FLOOR, 3.90)
    for face, start, end, windows, door, seed in (
        (LEFT_FACE, FRONT + .03, BACK - .03,
         ((-5.73, -.93, 5.72, 6.80), (2.01, 6.83, 5.72, 6.80)), (8.05, 9.38, FLOOR, 2.49), 206),
        (RIGHT_FACE, -BACK + .03, -FRONT - .03,
         ((-5.70, -.96, 5.72, 6.80), (1.67, 5.81, 5.72, 6.80)), (-9.20, -7.92, FLOOR, 2.49), 377),
        (BACK_FACE, WEST, EAST,
         ((-9.85, -4.72, 5.52, 6.65), (-2.53, 3.45, 5.52, 6.65), (6.28, 9.91, 5.52, 6.65)),
         (-1.93, -.60, FLOOR, 2.42), 518),
    ):
        holes = (*windows, door, rear_roller) if face == BACK_FACE else (*windows, door)
        cladding(m, p, face, start, end, holes, seed)
        for opening in windows:
            sash(m, p, face, opening, 6)
        personnel_door(m, p, face, door)
    for i in range(21):
        a, b, sill, _ = rear_roller
        y = sill + .184 * i
        wall_box(m, p.zinc if i % 6 == 3 else p.teal, BACK_FACE, a, b, y, y + .172, -.223, -.058)
    for x in (WEST + .025, EAST - .025):
        for z in (FRONT + .023, BACK - .023):
            m.box(p.zinc, (x, 4.81, z), (.218, 7.27, .218))
            m.box(p.plinth, (x, .59, z), (.265, 1.18, .268))
            for y in (1.34, 3.68, 6.22, 8.28):
                m.box(p.rust[0], (x, y, z), (.225, .063, .227))
    roof(m, p)


def ground_strip(m, mat, a, b, width, y):
    dx, dz = b[0] - a[0], b[1] - a[1]
    distance = (dx * dx + dz * dz) ** .5
    sx, sz = -dz * width / (distance * 2), dx * width / (distance * 2)
    m.quad(mat, (a[0] + sx, y, a[1] + sz), (b[0] + sx, y, b[1] + sz),
           (b[0] - sx, y, b[1] - sz), (a[0] - sx, y, a[1] - sz))


def pavement(m, p):
    x0, x1, z0, _ = SLAB
    m.quad(p.apron, (x0, .037, z0), (x0, .037, FRONT), (x1, .037, FRONT), (x1, .037, z0))
    for z in (-10.23, -8.13, -3.08, 1.37, 5.85, 10.36):
        ground_strip(m, p.joint, (x0 + .04, z), (x1 - .04, z + .018), .015, .038)
    for x in (-7.82, -3.88, 0, 3.91, 7.84):
        ground_strip(m, p.joint, (x, z0 + .04), (x, BACK - .031), .015, .0382)
    rng = Random(666)
    for x, z, width, length in ((5.82, -3.90, 1.17, 1.28), (5.93, .26, .85, 1.58),
                                (4.72, -8.33, .78, 1.48), (-6.22, -9.14, 1.16, 1.64),
                                (-5.85, -.93, 1.22, 1.37), (9.92, 3.51, .48, .42),
                                (-8.57, 6.08, .58, .77), (7.51, -5.69, .27, .32),
                                (-9.8, -2.54, .23, .42)):
        for i in range(3):
            theta = tau / 13
            scale = (1, .73, .42)[i]
            outline = []
            for j in range(13):
                radius = scale * rng.uniform(.72, 1.05)
                outline.append((x + radius * width * cos(j * theta), z + radius * length * sin(j * theta)))
            ring, tris = polygon(outline)
            points = [(a, .0386 + i * .00035, b) for a, b in ring]
            for a, b, c in tris:
                m.tri(p.concrete_dark if i < 2 else p.oil, points[c], points[b], points[a])
    for a, b, _, _ in BAYS:
        x = (a + b) / 2
        for offset in (-1.10, 1.10):
            for i in range(7):
                start = -11.37 + i * .68
                u = x + offset + rng.uniform(-.10, .10)
                ground_strip(m, p.concrete_dark, (u, start), (u + .08, start + rng.uniform(.34, .58)),
                             rng.uniform(.11, .26), .0399)
        # Wear breaks the approach line where tyres cut the paint.
        for side in (-1, 1):
            u = x + side * 3.28
            for j, (z1, z2) in enumerate(((-11.49, -10.58), (-10.54, -9.01), (-8.98, -7.56),
                                           (-7.54, -5.13), (-5.11, -2.85), (-2.82, .35), (.39, 2.39))):
                ground_strip(m, p.paint_worn if j % 4 == 2 else p.paint, (u, z1), (u, z2), .11, .041)
        for offset in (-2.99, -2.56, 1.94, 2.37, 2.8):
            x1 = x + offset
            ground_strip(m, p.paint, (x1 - .26, -11.36), (x1 + .13, -10.74), .095, .0418)
        for offset in (-1.94, .03, 1.97):
            ground_strip(m, p.paint_worn, (x + offset - .76, 2.43), (x + offset + .72, 2.43), .101, .041)
    for x in (2.03, 8.53):
        for i in range(10):
            z = -7.17 + i * 1.08
            ground_strip(m, p.ivory, (x, z), (x, z + .47), .055, .043)
    for i in range(7):
        x = 2.03 + i * 1.08
        ground_strip(m, p.ivory, (x, 4.20), (x + .47, 4.20), .055, .043)


def bollard(m, p, x, z, height=1.14):
    m.box(p.steel, (x, FLOOR + .024, z), (.31, .048, .31))
    for dx, dz in ((-.103, -.103), (.103, -.103), (-.103, .103), (.103, .103)):
        m.cyl(p.zinc, (x + dx, FLOOR + .057, z + dz), .022, .023, 6)
    profile = ((.052, .10, p.yellow_dark), (.25, .102, p.yellow), (.38, .102, p.dark),
               (.50, .102, p.yellow), (.68, .102, p.dark), (.80, .101, p.yellow),
               (height - .058, .101, p.yellow), (height, .061, p.yellow))
    rings(m, (x, FLOOR, z), (0, 1, 0), profile, 14)


def exterior(m, p):
    for x in (10.61, 1.10, -1.08, -10.57):
        bollard(m, p, x, FRONT - .44)
    for i, x in enumerate((5.88, -5.88), 1):
        y = 7.05
        wall_box(m, p.charcoal, FRONT_FACE, x - .119, x + .119, y + .09, y + .33, .073, .16)
        points = [at(FRONT_FACE, x, y + .19, d) for d in (.13, .26, .37)]
        points.extend((at(FRONT_FACE, x, y + .15, .55), at(FRONT_FACE, x, y + .005, .62)))
        pipe_run(m, p.charcoal, points, .039)
        m.cyl(p.charcoal, at(FRONT_FACE, x, y - .017, .62), .283, .104, 20, .102)
        m.cyl(p.lamp, at(FRONT_FACE, x, y - .071, .62), .227, .031, 18)
        u = 10.81 if i == 1 else -10.72
        wall_box(m, p.charcoal, FRONT_FACE, u - .27, u + .27, 2.24, 2.78, .074, .129)
        wall_sign(m, str(i).zfill(2), FRONT_FACE, u, 2.51, .134, .40, .31)
    wall_box(m, p.zinc, FRONT_FACE, 3.08, 8.72, 6.49, 6.90, .064, .134)
    wall_box(m, p.teal, FRONT_FACE, 3.15, 8.65, 6.522, 6.868, .134, .154)
    wall_sign(m, "RIVET TRUCK WORKS", FRONT_FACE, 5.90, 6.695, .158, 5.27, .292)
    wall_box(m, p.charcoal, FRONT_FACE, -.43, .43, 2.71, 3.23, .073, .128)
    wall_sign(m, "CHECK IN", FRONT_FACE, 0, 2.97, .132, .75, .21)
    for x, z, turns in ((11.55, FRONT - .10, -1), (-11.55, FRONT - .10, -1),
                        (11.52, BACK + .10, 1), (-11.52, BACK + .10, 1)):
        pipe_run(m, p.zinc, ((x, 8.34, z), (x, 8.14, z + turns * .071),
                            (x, .38, z + turns * .071), (x, .19, z + turns * .176)), .057, 12)
        for y in (.63, 2.37, 4.11, 6.42):
            m.cyl(p.steel, (x, y, z + turns * .071), .072, .057, 12)
    for face, u in ((LEFT_FACE, -5.96), (RIGHT_FACE, -6.32)):
        wall_box(m, p.zinc, face, u - .33, u + .33, .92, 1.86, .073, .273)
        wall_box(m, p.steel, face, u - .284, u + .284, .976, 1.804, .27, .302)
        wall_box(m, p.charcoal, face, u + .13, u + .249, 1.337, 1.405, .302, .347)
        wall_sign(m, "POWER", face, u, 1.65, .307, .40, .11)
        for j in range(3):
            tap = u - .19 + .18 * j
            path = (at(face, tap, .96, .16), at(face, tap, .51 - j * .065, .16),
                    at(face, tap - .24, .26 - j * .065, .16))
            pipe_run(m, p.charcoal, path, .032)
            for y in (.61, .83):
                wall_box(m, p.zinc, face, tap - .065, tap + .065, y - .022, y + .022, .10, .203)
        feed = (at(face, u + .13, 1.86, .15), at(face, u + .13, 3.2, .15),
                at(face, u + .34, 3.4, .15), at(face, u + 2.96, 3.4, .15))
        pipe_run(m, p.steel, feed, .049)
        wall_box(m, p.rust[0], face, u + 2.6, u + 3.28, 3.09, 3.52, .073, .218)
    for face, u, y in ((LEFT_FACE, 6.31, 4.60), (RIGHT_FACE, 4.47, 3.77), (BACK_FACE, -8.53, 3.04)):
        wall_box(m, p.charcoal, face, u - .75, u + .75, y - .41, y + .41, .063, .183)
        for row in range(7):
            h = y - .31 + row * .10
            wall_box(m, p.zinc, face, u - .69, u + .69, h, h + .027, .166, .225)
            wall_box(m, p.steel, face, u - .68, u + .68, h - .038, h + .011, .165, .20)
        wall_box(m, p.zinc, face, u - .83, u + .83, y + .38, y + .463, .066, .25)
    for u in (-7.21, -6.51):
        wall_box(m, p.steel, BACK_FACE, u - .28, u + .28, .17, 1.52, .061, .261)
        wall_box(m, p.zinc, BACK_FACE, u - .275, u + .275, 1.49, 1.56, .059, .275)
    wall_box(m, p.teal, BACK_FACE, 1.21, 5.58, 4.02, 4.37, .069, .13)
    wall_sign(m, "PARTS RECEIVING", BACK_FACE, 3.40, 4.195, .137, 4.19, .23)
    for face, a, b in ((FRONT_FACE, WEST, EAST), (LEFT_FACE, FRONT, BACK),
                       (RIGHT_FACE, -BACK, -FRONT), (BACK_FACE, WEST, EAST)):
        for i in range(int((b - a) / .86)):
            u = a + .39 + .86 * i
            wall_box(m, p.rust[1] if i % 4 == 1 else p.zinc, face,
                     u - .019, u + .019, 8.392, 8.428, .121, .139)


def steelwork(m, p):
    for z in (-7.26, -3.24, 1.47, 6.11, 10.72):
        for x in (-11.24, 11.24):
            m.box(p.plinth, (x, .35, z), (.60, .63, .73))
            m.box(p.steel, (x, 4.34, z), (.175, 7.60, .43))
            for off in (-.185, .185):
                m.box(p.charcoal, (x + off, 4.34, z), (.079, 7.60, .43))
            m.box(p.zinc, (x, .68, z), (.56, .085, .635))
        girder(m, p.steel, (-11.16, 7.72, z), (11.16, 7.72, z), .272, .29)
        girder(m, p.steel, (-11.20, roof_level(z) - .245, z), (11.20, roof_level(z) - .245, z), .231, .23)
        for i in range(11):
            x0, x1 = -11.05 + i * 2.01, -11.05 + (i + 1) * 2.01
            y0, y1 = 7.82, roof_level(z) - .33
            if i % 2:
                y0, y1 = y1, y0
            m.beam(p.steel, (x0, y0, z), (x1, y1, z), .117)
    for x in (-10.67, -8.47, -5.85, -2.93, 0, 2.93, 5.85, 8.47, 10.67):
        for a, b in ((-7.34, 1.64), (1.64, 10.98)):
            m.beam(p.liner, (x, roof_level(a) - .178, a), (x, roof_level(b) - .178, b), .116, .195)
    for x in (-11.29, 11.29):
        for y in (1.26, 3.29, 5.31, 7.13):
            m.box(p.liner, (x, y, 1.73), (.147, .163, 18.28))
        for z in (-2.64, 5.53):
            m.beam(p.charcoal, (x, 1.22, z), (x, 4.94, z + 2.77), .07)
            m.beam(p.charcoal, (x, 4.94, z), (x, 1.22, z + 2.77), .07)
    for x in (-5.82, 5.82):
        for z in (-5.83, -1.22, 4.43, 8.37):
            for dx in (-.81, .81):
                tube(m, p.charcoal, (x + dx, 7.36, z), (x + dx, roof_level(z) - .30, z), .022, 8)
            m.box(p.steel, (x, 7.305, z), (2.56, .147, .382))
            m.box(p.zinc, (x, 7.235, z), (2.50, .061, .363))
            for dz in (-.080, .080):
                tube(m, p.lamp, (x - 1.19, 7.193, z + dz), (x + 1.19, 7.193, z + dz), .034, 10)
    for x in (-11.11, 11.11):
        pipe_run(m, p.oil_blue, ((x, 3.73, FRONT + .63), (x, 3.73, BACK - .41)), .061)
        for z in (-5.15, .73, 7.09):
            pipe_run(m, p.oil_blue, ((x, 3.73, z), (x, 1.47, z)), .035)
            m.cyl(p.brass, (x, 1.42, z), .063, .101, 10)
            m.box(p.yellow, (x, 1.58, z), (.182, .026, .035))
    pipe_run(m, p.zinc, ((-10.95, 4.13, 10.68), (-10.77, 4.13, 10.87),
                        (10.77, 4.13, 10.87), (10.95, 4.13, 10.68)), .105, 14)
    for x in (-9.1, -3.07, 3.46, 9.41):
        m.box(p.steel, (x, 4.13, 10.91), (.083, .26, .235))


def bridge_crane(m, p):
    for x in (-10.81, 10.81):
        girder(m, p.steel, (x, 6.84, -7.12), (x, 6.84, 9.91), .403, .451)
        m.box(p.charcoal, (x, 7.089, 1.395), (.092, .072, 17.03))
        for z in (-6.62, -3.26, 1.48, 6.09, 9.44):
            m.box(p.steel, (x, 6.556, z), (.76, .23, .29))
    for z in (-4.61, -3.67):
        girder(m, p.yellow, (-10.95, 6.78, z), (10.95, 6.78, z), .423, .523)
        m.box(p.yellow_dark, (0, 6.78, z + .093), (21.66, .353, .071))
        for i in range(15):
            x = -10.25 + 1.465 * i
            m.box(p.yellow, (x, 6.78, z + .17), (.071, .445, .13))
    for x in (-10.80, 10.80):
        m.box(p.yellow_dark, (x, 6.93, -4.14), (.59, .49, 1.66))
        for z in (-4.78, -3.48):
            tube(m, p.dark, (x - .35, 7.095, z), (x + .35, 7.095, z), .135, 14)
        m.box(p.charcoal, (x, 6.89, -4.985), (.43, .31, .18))
    m.sign("RIVET / 10 TON", (5.68, 6.79, -4.828), 2.85, .206, color="#332d21")
    x, z = 3.49, -4.13
    m.box(p.yellow, (x, 6.86, z), (1.22, .252, 1.39))
    m.box(p.charcoal, (x, 6.46, z), (1.08, .492, .74))
    tube(m, p.steel, (x - .77, 6.46, z), (x + .63, 6.46, z), .209, 16)
    for xx in (x - .405, x + .405):
        tube(m, p.yellow, (xx - .049, 6.46, z), (xx + .049, 6.46, z), .244, 16)
        tube(m, p.dark, (xx, 6.33, z - .07), (xx, 3.92, z - .07), .018, 8)
    m.box(p.yellow, (x, 3.84, z - .08), (1.013, .246, .331))
    for i in range(6):
        x0 = x - .50 + i * .166
        m.quad(p.dark, (x0, 3.719, z - .248), (x0 + .10, 3.962, z - .248),
               (x0 + .163, 3.962, z - .248), (x0 + .060, 3.719, z - .248))
    theta = [radians(a) for a in range(12, 286, 21)]
    hook = [(x + .035 + .176 * cos(a), 3.55 - .186 * sin(a), z - .084) for a in theta]
    pipe_run(m, p.charcoal, ((x, 3.734, z - .084), (x, 3.571, z - .084), *hook), .049)
    tube(m, p.dark, (10.63, 6.61, -4.17), (10.63, 2.18, -4.17), .015, 8)
    m.box(p.yellow_dark, (10.63, 2.08, -4.17), (.116, .23, .099))
    for i in range(3):
        tube(m, p.tail if i == 0 else p.dark, (10.63, 2.15 - .072 * i, -4.222),
             (10.63, 2.15 - .072 * i, -4.24), .028, 10)


def tyre(m, p, center, axis, radius, width, segments=22):
    profile = ((-.50, .60, p.rubber), (-.50, .84, p.rubber), (-.45, .94, p.rubber),
               (-.29, 1, p.tyre), (-.10, 1, p.tyre), (.10, 1, p.tyre), (.29, 1, p.rubber),
               (.45, .94, p.rubber), (.50, .84, p.rubber), (.50, .60, p.rubber))
    rings(m, center, axis, [(t * width, r * radius, mat) for t, r, mat in profile], segments, True)


def tyre_rack(m, p):
    x, start, end = -10.86, -4.38, 3.65
    for z in (start, -1.70, .97, end):
        for u in (-.48, .48):
            m.box(p.charcoal, (x + u, 1.94, z), (.108, 3.80, .123))
            m.box(p.steel, (x + u, .067, z), (.20, .061, .212))
            for h in (.48, 1.62, 2.77, 3.53):
                m.box(p.zinc, (x + u, h, z + .064), (.105, .062, .021))
        m.beam(p.steel, (x - .48, .52, z), (x + .48, 1.45, z), .062)
        m.beam(p.steel, (x + .48, 1.67, z), (x - .48, 2.61, z), .062)
        m.beam(p.steel, (x - .48, 2.76, z), (x + .48, 3.65, z), .062)
    for row, y in enumerate((.33, 1.43, 2.54)):
        for u in (-.39, .39):
            m.box(p.oil_blue, (x + u, y - .045, (start + end) / 2), (.118, .15, end - start + .07))
        for j in range(8):
            z = start + .23 + (end - start - .36) * (j + .28) / 8
            m.box(p.steel, (x, y - .07, z), (.99, .085, .087))
        for j in range(21):
            if (j + row * 3) % 8 == 3 or (row == 2 and j in (0, 7, 17, 18, 19, 20)):
                continue
            radius = .451 + ((j * 3 + row) % 5) * .014
            z = start + .27 + .372 * j
            center = (x, y + radius - .031, z)
            tyre(m, p, center, (0, 0, 1), radius, .271 + .007 * (j % 4), 16)
            if (j + 3 * row) % 6 == 2:
                rings(m, center, (0, 0, 1),
                      ((-.112, .23, p.zinc), (.112, .23, p.zinc), (.111, .162, p.dark),
                       (-.109, .162, p.zinc)), 16, True)
    for z in (start + .18, 1.02, end - .18):
        m.box(p.yellow, (x + .561, .25, z), (.105, .42, .24))


def ramp(m, p, x):
    front, crest, rear = 3.24, 4.77, 6.51
    left, right, y = x - .47, x + .47, .421
    m.quad(p.dark, (left, .053, front), (left, y, crest), (right, y, crest), (right, .053, front))
    m.quad(p.steel, (left, y, crest), (left, y, rear), (right, y, rear), (right, y, crest))
    for u in (left - .031, right + .031):
        m.beam(p.yellow, (u, .081, front), (u, y + .021, crest), .081)
        m.beam(p.yellow, (u, y + .021, crest), (u, y + .021, rear), .081)
        m.beam(p.yellow_dark, (u, .089, crest - .48), (u, .089, rear), .081)
        for z in (crest, rear):
            m.beam(p.yellow, (u, .062, z), (u, y + .019, z), .091)
        m.beam(p.yellow, (u, .086, crest + .074), (u, y + .015, rear - .065), .071)
        m.beam(p.yellow_dark, (u, y + .01, crest + .071), (u, .09, rear - .065), .071)
    m.box(p.yellow, (x, y + .072, rear - .078), (1.10, .145, .156))
    for i in range(12):
        a = i / 12
        z = front + (crest - front) * a
        h = .06 + (y - .053) * a
        m.box(p.zinc if i % 4 else p.steel, (x, h, z), (.856, .024, .031))
    for i in range(7):
        m.box(p.zinc, (x, y + .011, crest + .145 + i * .214), (.827, .022, .025))


def tool_chest(m, p, x, z, y, width, depth, color):
    m.box(color, (x, y + .45, z), (width, .82, depth))
    m.box(p.charcoal, (x, y + .891, z), (width + .055, .061, depth + .051))
    for i in range(5):
        h = y + .214 + i * .141
        m.box(color, (x, h, z - depth / 2), (width - .079, .123, .066))
        m.box(p.chrome, (x, h + .028, z - depth / 2 - .045), (width * .67, .022, .025))
    for xx in (x - width * .37, x + width * .37):
        for zz in (z - depth * .31, z + depth * .31):
            tube(m, p.tyre, (xx - .049, y + .052, zz), (xx + .049, y + .052, zz), .054, 10)


def bench(m, p, x, z, width, angle):
    a = radians(angle)

    def point(u, y, v):
        return x + u * cos(a) + v * sin(a), FLOOR + y, z - u * sin(a) + v * cos(a)

    def box(mat, u, y, v, size):
        m.box(mat, point(u, y, v), size, angle)

    box(p.wood, 0, 1.004, 0, (width + .12, .119, 1.015))
    box(p.steel, 0, .899, 0, (width, .087, .86))
    box(p.steel, 0, .245, .07, (width - .078, .067, .736))
    box(p.putty, 0, 1.71, .469, (width - .08, 1.18, .092))
    for u in (-(width / 2 - .12), width / 2 - .12):
        for v in (-.393, .405):
            box(p.charcoal, u, .491, v, (.104, .982, .104))
        box(p.steel, u, 1.71, .401, (.078, 1.221, .103))
    for i in range(int(width / .18) - 1):
        u = -width / 2 + .178 + .18 * i
        for j in range(6):
            y = 1.25 + .16 * j
            m.quad(p.dark, point(u - .009, y - .010, .421), point(u - .009, y + .010, .421),
                   point(u + .009, y + .010, .421), point(u + .009, y - .010, .421))
    for i in range(8):
        u = -width / 2 + .29 + i * (width - .55) / 8
        y = 1.48 + .113 * ((i * 3) % 5)
        m.beam(p.chrome if i % 3 else p.dark, point(u, y - .04, .384),
               point(u + .036, y + .271 - (i % 3) * .035, .384), .035)
        tube(m, p.zinc, point(u + .036, y + .225, .372), point(u + .036, y + .225, .406), .044, 10)
        if i % 3 == 0:
            box(p.tool_red, u - .003, y - .073, .384, (.061, .112, .047))
    vise = width * .32
    box(p.oil_blue, vise, 1.122, -.237, (.255, .115, .291))
    box(p.steel, vise, 1.224, -.220, (.296, .169, .203))
    for u in (vise - .125, vise + .125):
        box(p.chrome, u, 1.311, -.218, (.081, .085, .201))
    tube(m, p.chrome, point(vise - .213, 1.205, -.317), point(vise + .192, 1.205, -.317), .016)
    for u in (vise - .213, vise + .192):
        tube(m, p.charcoal, point(u - .019, 1.205, -.317), point(u + .019, 1.205, -.317), .033, 8)
    for i in range(4):
        u = -width * .36 + i * .184
        box((p.tool_red, p.putty, p.oil_blue, p.zinc)[i], u, 1.153, .15, (.124, .191, .128))
        tube(m, p.dark, point(u, 1.24, .15), point(u, 1.29, .15), .036, 8)
    for i in range(3):
        u = -width * .34 + .29 * i
        box(p.box, u, .391, .048, (.236, .22, .39))
        box(p.tape, u, .505, .048, (.055, .009, .39))
    for i in range(4):
        u = -.51 + .264 * i
        m.beam(p.chrome, point(u, 1.073, -.20), point(u + .116, 1.073, -.30), .032)


def pallet(m, p, x, z):
    for i in range(5):
        xx = x - .54 + .27 * i
        m.box(p.wood, (xx, FLOOR + .134, z), (.22, .087, 1.05))
    for zz in (z - .375, z, z + .375):
        m.box(p.wood, (x, FLOOR + .058, zz), (1.29, .116, .118))
    for dx, dz, w, d, h in ((-.28, -.24, .54, .39, .40), (.31, -.13, .51, .49, .69),
                            (-.27, .241, .48, .44, .54), (-.23, .222, .39, .38, .36)):
        y = .173 + (0.54 if h == .36 else 0)
        m.box(p.box, (x + dx, FLOOR + y + h / 2, z + dz), (w, h, d))
        m.box(p.tape, (x + dx, FLOOR + y + h + .006, z + dz), (.064, .010, d))
        m.box(p.putty, (x + dx - .09, FLOOR + y + h * .69, z + dz - d / 2 - .006), (.11, .069, .010))


def workshop(m, p):
    tyre_rack(m, p)
    for x in (-8.74, -6.69):
        ramp(m, p, x)
    for x, z, width, angle in ((10.71, -.63, 3.90, 90), (6.93, 10.37, 4.74, 0),
                                (-1.71, 10.31, 3.67, 0)):
        bench(m, p, x, z, width, angle)
    for x, z, width, depth, color in ((.33, -5.32, 1.18, .78, p.tool_red),
                                      (10.26, 3.06, 1.02, .65, p.tool_red),
                                      (-9.29, 7.72, .93, .66, p.oil_blue)):
        tool_chest(m, p, x, z, FLOOR, width, depth, color)
    wall_box(m, p.charcoal, FRONT_FACE, -.55, .52, .60, 2.31, -.505, -.22)
    wall_box(m, p.putty, FRONT_FACE, -.50, .47, 1.34, 2.22, -.535, -.50)
    m.sign("SERVICE", (0, 1.93, FRONT + .539), .75, .19, 180, "#3b514d")
    m.box(p.steel, (-.90, .77, -4.44), (.47, 1.42, .58))
    for x, z, h, r, color in ((-.99, -4.53, 1.26, .118, p.oil_blue), (-.69, -4.52, 1.11, .114, p.tool_red)):
        rings(m, (x, FLOOR, z), (0, 1, 0),
              ((.036, r * .79, color), (.085, r, color), (h - .20, r, color),
               (h - .12, r * .69, p.brass), (h - .05, r * .36, p.brass), (h, r * .49, p.zinc)), 14)
    cable = [(-.74 + .202 * cos(i * tau / 18), .68 - .335 * sin(i * tau / 18), -4.11)
             for i in range(21)]
    pipe_run(m, p.tyre, cable, .016, 8)
    for x, z, color in ((10.69, 5.85, p.oil_blue), (10.65, 6.61, p.tool_red),
                         (-10.66, 8.44, p.steel), (-10.15, 8.74, p.oil_blue)):
        profile = ((.006, .292, p.dark), (.042, .295, p.zinc), (.060, .298, color),
                   (.278, .293, color), (.294, .307, p.steel), (.313, .301, color),
                   (.584, .291, color), (.600, .304, p.steel), (.622, .300, color),
                   (.853, .294, color), (.894, .302, p.zinc), (.915, .289, color))
        rings(m, (x, FLOOR, z), (0, 1, 0), profile, 18)
        m.cyl(p.brass, (x + .101, FLOOR + .934, z - .12), .055, .025, 10)
    for x, z in ((1.24, 9.79), (-6.89, 10.08)):
        pallet(m, p, x, z)
    x, z = -9.83, 10.02
    tube(m, p.tool_red, (x - .86, .435, z), (x + .80, .435, z), .313, 22)
    for u in (-.86, .80):
        m.box(p.charcoal, (x + u * .64, .101, z), (.21, .134, .44))
    m.box(p.steel, (x + .02, .796, z), (.69, .109, .47))
    m.box(p.charcoal, (x - .16, 1.015, z), (.285, .381, .30))
    tube(m, p.zinc, (x + .085, 1.019, z), (x + .47, 1.019, z), .155, 16)
    for i in range(5):
        u = x + .14 + .065 * i
        tube(m, p.charcoal, (u, 1.019, z), (u + .026, 1.019, z), .168, 14)
    pipe_run(m, p.brass, ((x + .46, .74, z - .094), (x + .63, 1.26, z - .094),
                         (x + .86, 1.26, z + .15), (x + .86, 2.43, z + .63)), .041)


def truck(m, p):
    """Conventional long-bonnet sleeper tractor parked with its fifth wheel empty."""
    tx, tz = TRUCK

    def at_truck(x, y, z):
        return tx + x, FLOOR + y, tz + z

    def panel(mat, x, y, z, size):
        m.box(mat, at_truck(x, y, z), size)

    def shaft(mat, a, b, radius, sides=14):
        tube(m, mat, at_truck(*a), at_truck(*b), radius, sides)

    def xy_profile(mat, outline, start, end):
        m.profile(mat, [(tx + x, FLOOR + y) for x, y in outline], tz + start, tz + end)

    def coachwork(mat, stations):
        hoops = []
        for z, w, low, high, bevel, tilt in stations:
            outline = [(-w + bevel, low), (w - bevel, low), (w, low + bevel), (w, high - bevel),
                       (w - bevel, high), (-w + bevel, high), (-w, high - bevel), (-w, low + bevel)]
            hoops.append([at_truck(x, y, z + (y - low) * tilt) for x, y in outline])
        for a, b in zip(hoops, hoops[1:]):
            for i in range(len(a)):
                m.quad(mat, a[i - 1], a[i], b[i], b[i - 1])
        for i in range(1, len(hoops[0]) - 1):
            m.tri(mat, hoops[0][0], hoops[0][i + 1], hoops[0][i])
            m.tri(mat, hoops[-1][0], hoops[-1][i], hoops[-1][i + 1])

    for sign in (-1, 1):
        panel(p.dark, sign * .419, .811, -.044, (.122, .254, 7.24))
        panel(p.steel, sign * .419, .923, 1.91, (.156, .063, 3.28))
        panel(p.charcoal, sign * .526, .62, -.812, (.333, .214, 2.11))
    for z in (-2.83, -1.65, .56, 1.59, 2.82, 3.43):
        panel(p.charcoal, 0, .736, z, (.94, .141, .148))
    coachwork(p.red, ((-3.66, .775, 1.085, 2.118, .096, 0),
                      (-3.54, .852, 1.070, 2.196, .123, 0),
                      (-2.79, .859, 1.094, 2.215, .144, 0),
                      (-1.57, .952, 1.193, 2.367, .165, 0)))
    panel(p.red_lip, 0, 2.228, -2.72, (.059, .024, 1.29))
    coachwork(p.red, ((-1.583, 1.12, 1.241, 3.473, .135, .12),
                      (-.358, 1.161, 1.222, 3.51, .141, 0),
                      (-.034, 1.136, 1.222, 3.49, .141, 0)))
    coachwork(p.red, ((-.109, 1.238, 1.334, 3.56, .125, .066),
                      (.145, 1.248, 1.355, 3.824, .162, 0),
                      (1.17, 1.248, 1.355, 3.824, .165, 0),
                      (1.423, 1.192, 1.392, 3.745, .184, 0)))
    for a, b in ((-.963, -.030), (.030, .963)):
        for u, v, lo, hi, mat, recess in ((a - .022, b + .022, 2.505, 3.256, p.charcoal, .012),
                                          (a, b, 2.537, 3.216, p.truck_glass, .018),
                                          (a + .04, b - .037, 3.095, 3.216, p.truck_dark_glass, .023)):
            m.quad(mat, *(at_truck(x, y, -1.583 + .12 * (y - 1.241) - recess)
                          for x, y in ((u, lo), (u, hi), (v, hi), (v, lo))))
        x = (a + b) / 2
        m.beam(p.dark, at_truck(x + .24, 2.548, -1.452), at_truck(x - .18, 2.774, -1.427), .020)
        m.beam(p.dark, at_truck(x - .265, 2.81, -1.416), at_truck(x + .14, 2.694, -1.43), .021)
    panel(p.red_lip, 0, 3.318, -1.427, (2.142, .102, .292))
    for x in (-.81, -.398, 0, .398, .81):
        panel(p.amber, x, 3.494, -1.138, (.113, .064, .129))
    for sign in (-1, 1):
        s = sign
        for x, lo, hi, a, b, mat in (
            (1.167, 2.478, 3.247, -1.342, -.293, p.charcoal),
            (1.170, 2.518, 3.203, -1.294, -.335, p.truck_glass),
            (1.176, 3.108, 3.203, -1.213, -.339, p.truck_dark_glass),
            (1.252, 2.615, 3.087, .296, .933, p.charcoal),
            (1.257, 2.658, 3.052, .337, .887, p.truck_dark_glass),
        ):
            corners = [at_truck(s * x, y, z) for y, z in
                       ((lo, a), (hi, a + .127), (hi, b), (lo, b + .027))]
            m.quad(mat, *(corners if sign > 0 else reversed(corners)))
        panel(p.red_dark, s * 1.164, 1.585, -.300, (.022, .711, .035))
        panel(p.chrome, s * 1.181, 2.301, -.407, (.071, .049, .197))
        panel(p.red_lip, s * 1.253, 2.126, .68, (.039, .077, .89))
        m.sign("RIVET", at_truck(s * 1.179, 2.006, -.699), .64, .163, -s * 90, "#e1c9a0")
        for z in (-.38, -.91):
            shaft(p.chrome, (s * 1.11, 2.459, z), (s * 1.457, 2.682, -.985), .025, 10)
        panel(p.chrome, s * 1.474, 2.731, -.979, (.135, .323, .116))
        panel(p.truck_dark_glass, s * 1.474, 2.73, -.911, (.111, .279, .018))
        panel(p.chrome, s * 1.473, 2.493, -.971, (.117, .123, .111))
        shaft(p.chrome, (s * 1.03, 1.139, -1.367), (s * 1.03, 2.334, -1.367), .156, 20)
        shaft(p.dark, (s * 1.03, 2.32, -1.367), (s * 1.03, 2.398, -1.367), .169, 20)
        shaft(p.chrome, (s * 1.228, .821, .079), (s * 1.228, 3.677, .079), .087, 20)
        shaft(p.zinc, (s * 1.228, 1.387, .079), (s * 1.228, 3.111, .079), .108, 18)
        shaft(p.chrome, (s * 1.228, 3.655, .079), (s * 1.228, 3.914, .171), .089, 20)
        shaft(p.dark, (s * 1.228, 3.904, .165), (s * 1.228, 3.919, .171), .075, 16)
        for i in range(10):
            panel(p.dark, s * 1.333, 1.555 + i * .151, -.007, (.016, .046, .044))
        for y in (1.41, 3.13):
            shaft(p.chrome, (s * 1.228, y, .079), (s * 1.228, y + .083, .079), .129, 18)
        shaft(p.chrome, (s * 1.071, .697, -.854), (s * 1.071, .697, 1.271), .244, 22)
        for z in (-.49, .915):
            shaft(p.dark, (s * 1.071, .697, z), (s * 1.071, .697, z + .078), .257, 22)
        panel(p.chrome, s * 1.113, .476, -1.19, (.521, .077, .524))
        panel(p.zinc, s * 1.091, .813, -1.14, (.423, .067, .453))
        for i in range(5):
            panel(p.dark, s * 1.109, .519, -1.395 + .089 * i, (.432, .018, .022))
        for i in range(6):
            panel(p.red_dark, s * .899, 1.767 + .068 * i, -2.062, (.036, .029, .355))
        sign_limits = sorted((s * .775, s * 1.354))
        for i in range(16):
            theta0, theta1 = -1.37 + i * .17125, -1.37 + (i + 1) * .17125

            def wing(x, r, angle):
                return at_truck(x, .552 + r * cos(angle), -2.75 + r * sin(angle))

            a, b = sign_limits
            m.quad(p.red_lip if i in (0, 15) else p.red, wing(a, .658, theta0), wing(a, .658, theta1),
                   wing(b, .658, theta1), wing(b, .658, theta0))
            m.quad(p.red_dark, wing(b, .616, theta0), wing(b, .616, theta1),
                   wing(a, .616, theta1), wing(a, .616, theta0))
            m.quad(p.red_lip, wing(b, .658, theta0), wing(b, .658, theta1),
                   wing(b, .616, theta1), wing(b, .616, theta0))
            m.quad(p.red, wing(a, .616, theta0), wing(a, .616, theta1),
                   wing(a, .658, theta1), wing(a, .658, theta0))
        for z in (1.68, 2.86):
            tyre(m, p, at_truck(s * .726, .535, z), (1, 0, 0), .535, .262, 24)
        for z, rad, width, x in ((-2.75, .552, .286, 1.099), (1.68, .535, .277, 1.043),
                                 (2.86, .535, .277, 1.043)):
            wheel = at_truck(s * x, rad, z)
            tyre(m, p, wheel, (s, 0, 0), rad, width, 24)
            rings(m, wheel, (s, 0, 0), ((-.103, .287, p.zinc), (.115, .318, p.chrome),
                                         (.169, .321, p.chrome), (.175, .274, p.charcoal),
                                         (.147, .239, p.zinc), (.183, .134, p.chrome)), 22)
            for i in range(10):
                t = i * tau / 10
                y, zz = rad + .174 * cos(t), z + .174 * sin(t)
                shaft(p.chrome, (s * (x + .163), y, zz), (s * (x + .197), y, zz), .023, 6)
            shaft(p.zinc, (s * (x + .159), rad, z), (s * (x + .221), rad, z), .111, 16)
        panel(p.dark, s * .993, .558, 3.459, (.528, .87, .061))
        panel(p.chrome, s * .993, .947, 3.48, (.536, .076, .042))
        panel(p.tail, s * .936, .891, 3.518, (.199, .105, .055))
        panel(p.amber, s * .704, .891, 3.515, (.107, .087, .039))
    bumper = [(-1.296, .61), (1.296, .61), (1.354, .754), (1.229, .893),
              (.603, .922), (-.603, .922), (-1.229, .893), (-1.354, .754)]
    xy_profile(p.chrome, bumper, -3.847, -3.619)
    grille = [(-.742, .914), (.742, .914), (.766, 1.988), (.643, 2.166),
              (-.643, 2.166), (-.766, 1.988)]
    xy_profile(p.chrome, grille, -3.745, -3.570)
    grille = [(-.623, .990), (.623, .990), (.659, 1.965), (.573, 2.065),
              (-.573, 2.065), (-.659, 1.965)]
    xy_profile(p.dark, grille, -3.758, -3.743)
    for i in range(18):
        x = -.575 + .0677 * i
        panel(p.zinc, x, 1.527, -3.771, (.019, 1.068 if i not in (0, 17) else .96, .031))
    for y in (1.18, 1.90):
        panel(p.chrome, 0, y, -3.798, (1.238, .034, .031))
    panel(p.red_lip, 0, 2.098, -3.748, (.193, .065, .032))
    panel(p.putty, 0, .744, -3.865, (.312, .123, .033))
    m.sign("RB 2187", at_truck(0, .741, -3.884), .288, .071, color="#353c3a")
    for x in (-1.045, 1.045):
        panel(p.red_lip, x, 1.035, -3.422, (.438, .295, .372))
        panel(p.chrome, x, 1.054, -3.626, (.411, .198, .076))
        for offset in (-.094, .094):
            panel(p.lamp, x + offset, 1.062, -3.674, (.142, .119, .034))
        panel(p.amber, x, .762, -3.846, (.237, .067, .026))
    panel(p.zinc, 0, 1.016, 1.996, (1.37, .075, 1.167))
    for i in range(12):
        panel(p.steel, 0, 1.06, 1.437 + i * .096, (1.31, .024, .023))
    panel(p.dark, 0, 1.114, 2.40, (1.01, .164, .819))
    coupling = [(-.480, 2.081), (-.564, 2.50), (-.421, 2.822), (-.129, 2.925),
                (-.079, 2.63), (.081, 2.63), (.128, 2.925), (.420, 2.822),
                (.564, 2.50), (.480, 2.081), (.304, 1.973), (-.304, 1.973)]
    m.prism(p.charcoal, [(tx + x, tz + z) for x, z in coupling], FLOOR + 1.185, FLOOR + 1.274)
    panel(p.red_dark, 0, .723, 3.48, (1.506, .206, .138))
    panel(p.putty, 0, .743, 3.561, (.331, .119, .031))
    m.sign("RB 2187", at_truck(0, .741, 3.581), .288, .067, 180, "#353c3a")


def build(m):
    p = finishes(m)
    shell(m, p)
    pavement(m, p)
    exterior(m, p)
    steelwork(m, p)
    bridge_crane(m, p)
    workshop(m, p)
    truck(m, p)
