"""Upland Rollback, a short-nosed city wrecker with a beavertail steel carrier."""
from copy import copy
from math import cos, exp, pi, sin, tau

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from fittings import _plate
from geometry import lerp, smooth


FRONT_AXLE, REAR_AXLE = -2.52, 1.84
STEEL = "#647477"
RUNNER = "#778484"
FRAME = "#303f47"
INK = "#263e4d"
REAR_FACE = 3.44

SPEC = dict(
    id="upland_recovery", name="Upland Rollback", category="service",
    length=7.28, width=2.19, height=2.418, radius=.414, tire=.250,
    axles=(FRONT_AXLE, REAR_AXLE), track=1.856, clearance=.336, arch_radius=.484,
    paint="#c85a31", accent="#f1dfae", trim="#52626a",
    rim=(8, .618, "steel"), rim_color="#a2aaa8", arch_material=FRAME,
    seats=(-2.115,), doors=(-3.089, -1.545), pillars=(),
    windshield_end=-2.864, rear_glass_start=-1.569, side_glass_end=-1.656,
    plates=False, plate_text="UPL042",
    # The standard shell ends at the rear wall of the cab. The separate carrier
    # only touches its sliding subframe and crossmembers.
    body=[
        (-3.576, .977, 1.323, 1.351), (-3.481, 1.028, 1.369, 1.402),
        (-3.231, 1.049, 1.419, 1.452), (FRONT_AXLE, 1.065, 1.444, 1.467),
        (-1.773, 1.037, 1.439, 1.459), (-1.454, 1.031, 1.434, 1.451),
        (-1.245, 1.008, 1.394, 1.423),
    ],
    cabin=[
        (-3.258, 1.427, 1.449, .977, .970), (-3.171, 1.434, 1.658, .988, .959),
        (-3.016, 1.439, 1.981, .992, .945), (-2.864, 1.440, 2.191, .993, .925),
        (-2.733, 1.439, 2.234, .992, .924), (-2.256, 1.439, 2.254, .989, .925),
        (-1.713, 1.435, 2.244, .985, .925), (-1.569, 1.432, 2.217, .981, .928),
        (-1.499, 1.430, 2.022, .979, .935), (-1.437, 1.427, 1.683, .975, .956),
        (-1.386, 1.425, 1.443, .973, .968),
    ],
)

# Z, half width, running surface, folded side-channel depth. The last three
# stations press down into the loading lip and clip its vulnerable corners.
CARRIER = (
    (-1.035, 1.034, 1.192, .142), (-.919, 1.095, 1.188, .165),
    (1.42, 1.095, 1.081, .150), (2.31, 1.095, 1.020, .143),
    (2.59, 1.091, .987, .129), (3.20, 1.079, .825, .098),
    (3.55, 1.071, .728, .073), (3.640, .974, .696, .047),
)
POCKETS = (-.51, .20, .92, 1.64, 2.33, 2.91, 3.36)


def flank(z, t):
    over_wheel = 1 - smooth(.28, .83, abs(z - FRONT_AXLE))
    return (.031 * over_wheel * exp(-((t - .61) / .16) ** 2)
            - .021 * exp(-((t - .33) / .13) ** 2))


def _bed(z):
    for left, right in zip(CARRIER, CARRIER[1:]):
        if z <= right[0]:
            t = max(0, (z - left[0]) / (right[0] - left[0]))
            return tuple(lerp(a, b, t) for a, b in zip(left[1:], right[1:]))
    return CARRIER[-1][1:]


def _pocket(z):
    offset = min(abs(z - center) for center in POCKETS)
    if offset < .054:
        return .027
    return .027 * max(0, 1 - (offset - .054) / .026)


def _deck_section(z, side):
    width, height, depth = _bed(z)
    opening = _pocket(z)
    points = ((0, 0), (.366, 0), (.378, .005), (.795, .005), (.807, 0),
              (width - .125 - opening, 0), (width - .125 + opening, 0),
              (width - .024, 0), (width, -.015), (width, -depth + .027),
              (width - .019, -depth), (width - .110, -depth))
    return [(side * x, height + y, z) for x, y in points]


def _platform(g):
    stations = {section[0] for section in CARRIER}
    for center in POCKETS:
        stations.update(center + dz for dz in (-.080, -.054, .054, .080))
    stations = sorted(stations)
    materials = (STEEL, "metal", RUNNER, "metal", STEEL, None,
                 STEEL, "metal", FRAME, STEEL, FRAME)
    for side in (-1, 1):
        last = None
        for z in stations:
            row = _deck_section(z, side)
            bottom = [(x, y - .030, zz) for x, y, zz in row[:8]]
            if last:
                prev, below = last
                for j, mat in enumerate(materials):
                    if mat is None:
                        continue
                    outward = (0, 1, 0) if j < 8 else (side, 0, 0) if j < 10 else (0, -1, 0)
                    g.quad(mat, prev[j], row[j], row[j + 1], prev[j + 1], outward)
                    if j < 7:
                        g.quad(FRAME, below[j], bottom[j], bottom[j + 1], below[j + 1], (0, -1, 0))
                if _pocket(z) > .00001 or _pocket(prev[0][2]) > .00001:
                    for j, normal in ((5, side), (6, -side)):
                        g.quad("dark", prev[j], row[j], bottom[j], below[j], (normal, 0, 0))
            if z in (stations[0], stations[-1]):
                outward = (0, 0, -1 if z == stations[0] else 1)
                for j in (0, 1, 2, 3, 4, 6):
                    g.quad(STEEL, row[j], row[j + 1], bottom[j + 1], bottom[j], outward)
                g.quad(FRAME, row[7], row[8], row[9], row[10], outward)
                g.quad(FRAME, row[7], row[10], row[11], bottom[7], outward)
            last = row, bottom
        # Retroreflective tape follows every change of pitch in the side rub rail.
        def rub_rail(z, drop, gap):
            w, y, _ = _bed(z)
            return side * (w + gap), y - drop, z
        for i in range(12):
            start = -.845 + i * .350
            for dx, mat in ((0, "plate"), (.153, "#bb4a39")):
                a = start + dx
                b = a + .142
                cuts = [a, *(z for z, *_ in CARRIER if a < z < b), b]
                for za, zb in zip(cuts, cuts[1:]):
                    g.quad(mat, rub_rail(za, .035, .003), rub_rail(zb, .035, .003),
                           rub_rail(zb, .070, .003), rub_rail(za, .070, .003), (side, 0, 0))


def _rail(g, mat, x, width, sections):
    last = None
    for z, low, high in sections:
        row = [(x - width / 2, low, z), (x + width / 2, low, z),
               (x + width / 2, high, z), (x - width / 2, high, z)]
        if last:
            for j, normal in enumerate(((0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0))):
                k = (j + 1) % 4
                g.quad(mat, last[j], row[j], row[k], last[k], normal)
        if z == sections[0][0] or z == sections[-1][0]:
            g.quad(mat, *row, (0, 0, -1 if last is None else 1))
        last = row


def _mudguard(g, side):
    center_y = SPEC["radius"]
    profile = ((.749, .455), (.749, .486), (.768, .498), (1.034, .498),
               (1.073, .488), (1.079, .467), (1.061, .452))
    last = None
    for j in range(17):
        a = pi * j / 16
        row = [(side * x, center_y + r * sin(a), REAR_AXLE - r * cos(a)) for x, r in profile]
        if last:
            for i, (mat, lateral) in enumerate(((FRAME, -1), (STEEL, -.5), (FRAME, 0),
                                                 (STEEL, .4), (FRAME, 1), ("metal", 1))):
                normal = (side * lateral, sin(a), -cos(a))
                g.quad(mat, last[i], row[i], row[i + 1], last[i + 1], normal)
        last = row
    z = REAR_AXLE + .487
    g.box("rubber", (side * .918, .320, z), (.309, .348, .027), .007)
    g.box(STEEL, (side * .918, .450, z + .018), (.301, .043, .020), .004)


def _chassis(g):
    for side in (-1, 1):
        _rail(g, FRAME, side * .482, .113,
              ((-1.715, .466, .644), (-.85, .472, .673), (1.18, .488, .705),
               (1.74, .558, .733), (2.22, .555, .727), (3.22, .516, .679)))
        _rail(g, "dark", side * .642, .111,
              [(z, y - depth - .096, y - .033) for z, _, y, depth in CARRIER[1:-1]])
        _mudguard(g, side)
    for z in (-.77, .44, 1.37, 2.52, 3.16):
        w, y, depth = _bed(z)
        g.box(FRAME, (0, y - depth + .041, z), (2 * w - .079, .078, .079))
    # Rollback carriage ram and polished rod between chassis and pivot.
    g.cylinder("dark", (0, .635, -.91), (0, .786, .514), .104, 14)
    g.cylinder("metal", (0, .786, .496), (0, .960, 1.860), .047, 12)
    g.cylinder(FRAME, (-.812, .414, REAR_AXLE), (.812, .414, REAR_AXLE), .074)
    g.ellipsoid(FRAME, (0, .421, REAR_AXLE), (.186, .155, .172), 12, 6)
    # The road-side locker has a folded door with a recessed paddle latch.
    g.box(FRAME, (-.795, .700, -.024), (.469, .412, 1.185), .032)
    g.box(STEEL, (-1.032, .704, -.024), (.023, .350, 1.091), .008)
    g.box("dark", (-1.045, .747, -.022), (.010, .071, .151), .006)
    g.box("metal", (-1.053, .751, -.022), (.011, .026, .095), .004)
    g.box(FRAME, (.803, .721, -.128), (.429, .360, .963), .045)
    for z in (-.446, .186):
        g.box(STEEL, (.805, .722, z), (.436, .367, .040), .014)
    for side in (-1, 1):
        g.box("dark", (side * .981, .353, -1.691), (.205, .082, .552), .019)
        for x in (.994, 1.047):
            g.box("metal", (side * x, .395, -1.691), (.014, .009, .456))


def _cheek(g, mat, x, thickness, outline):
    """Convex side plate, specified in the same Z/Y coordinates as the carrier."""
    z0 = sum(z for z, y in outline) / len(outline)
    y0 = sum(y for z, y in outline) / len(outline)
    rings = [[(x + side * thickness / 2, y, z) for z, y in outline] for side in (-1, 1)]
    for j, (z, y) in enumerate(outline):
        k = (j + 1) % len(outline)
        for side, ring in zip((-1, 1), rings):
            g.tri(mat, (ring[0][0], y0, z0), ring[j], ring[k], (side, 0, 0))
        g.quad(mat, rings[0][j], rings[0][k], rings[1][k], rings[1][j],
               (0, (y + outline[k][1]) / 2 - y0, (z + outline[k][0]) / 2 - z0))


def _winch(g):
    cy, cz = 1.439, -.712
    for side in (-1, 1):
        _cheek(g, FRAME, side * .974, .049,
               [(-1.00, 1.149), (-.506, 1.149), (-.570, 1.262),
                (-.895, 1.842), (-.995, 1.842)])
    # Clear corners and open slats preserve the driver's sightline through the guard.
    guard = [(-.976, 1.824, -.954), (-.801, 2.020, -.954), (.801, 2.020, -.954),
             (.976, 1.824, -.954)]
    for a, b in zip(guard, guard[1:]):
        g.beam(FRAME, a, b, .036)
    for y in (1.693, 1.823):
        g.box(FRAME, (0, y, -.956), (1.927, .038, .046), .007)
    for x in (-.450, .450):
        g.box(FRAME, (x, 1.849, -.957), (.040, .344, .044), .006)

    g.box(FRAME, (0, 1.213, -.680), (1.267, .083, .532), .019)
    for side in (-1, 1):
        _cheek(g, FRAME, side * .404, .040,
               [(-.903, 1.234), (-.486, 1.234), (-.538, 1.396),
                (-.647, 1.542), (-.803, 1.542)])
        g.cylinder("metal", (side * .341, cy, cz), (side * .367, cy, cz), .192, 22)
    g.cylinder("#586667", (-.341, cy, cz), (.341, cy, cz), .140, 24)
    # A continuous helical ribbon lies just above the wound steel cable.
    previous = None
    turns = 13
    for j in range(turns * 16 + 1):
        t = j / (turns * 16)
        a = t * tau * turns
        x = lerp(-.321, .321, t)
        y, z = cy + .143 * cos(a), cz + .143 * sin(a)
        row = [(x - .010, y, z), (x + .010, y, z)]
        if previous:
            g.quad("metal", *previous, row[1], row[0], (0, cos(a), sin(a)))
        previous = row
    g.cylinder(INK, (.419, cy, cz), (.603, cy, cz), .131, 16)
    g.cylinder(FRAME, (-.574, cy, cz), (-.421, cy, cz), .169, 16)
    g.cylinder("metal", (-.588, cy, cz), (-.573, cy, cz), .086, 12)
    # Four fairlead rollers and the short hook secured to its stowage eye.
    for side in (-1, 1):
        g.box(FRAME, (side * .229, 1.287, -.377), (.047, .157, .092), .012)
        g.cylinder("metal", (side * .188, 1.275, -.377), (side * .188, 1.408, -.377), .024)
    for y in (1.266, 1.404):
        g.cylinder("metal", (-.215, y, -.379), (.215, y, -.379), .022)
    line = [(.134, 1.326, -.623), (.110, 1.309, -.366), (.116, 1.233, -.169)]
    for a, b in zip(line, line[1:]):
        g.beam("metal", a, b, .011)
    hook = [line[-1], (.118, 1.195, -.104), (.116, 1.230, -.067), (.116, 1.254, -.091)]
    for a, b in zip(hook, hook[1:]):
        g.beam("accent", a, b, .016)


def _front(g):
    fore = (0, 0, -1)
    face = end_surface(g, -1)
    grille = [(-.585, .161), (.585, .161), (.616, .107), (.574, -.089),
              (.493, -.158), (-.493, -.158), (-.574, -.089), (-.616, .107)]
    end_inset(g, -1, 1, 0, 1.105, grille, [(.990, .951, .031, FRAME),
              (.967, .865, .049, "metal"), (.942, .776, .024, "dark")], "dark", max_step=.18)
    for i, y in enumerate((1.012, 1.094, 1.174)):
        w = .479 + i * .032
        stripe(g, STEEL, [(-w, y + .015), (-.18, y), (.18, y), (w, y + .015)],
               .029, face, .042, fore)
    badge = [(-.075, 1.130), (-.032, 1.121), (0, 1.086), (.040, 1.130),
             (.077, 1.136), (.013, 1.056), (-.014, 1.056)]
    patch(g, "accent", badge, face, .053, fore)
    head = [(-.171, -.100), (.135, -.100), (.170, -.067), (.167, .060),
            (.116, .111), (-.138, .111), (-.172, .075)]
    for side in (-1, 1):
        local = end_surface(g, -1, side)
        end_inset(g, -1, side, .792, 1.115, head,
                  [(.980, .960, .036, FRAME), (.928, .844, .046, "metal"),
                   (.888, .746, .030, "dark")], "dark")
        for x, w in ((.727, .069), (.849, .044)):
            end_inset(g, -1, side, x, 1.119, ellipse(w, .050, 14),
                      [(.98, .96, .041, "chrome"), (.72, .68, .052, "lamp")],
                      "lamp", base_gap=.031)
        stripe(g, "lamp", [(.662, 1.178), (.875, 1.178), (.910, 1.149)], .012, local, .048, fore)
        stripe(g, "amber", [(.700, 1.047), (.882, 1.047), (.916, 1.072)], .022, local, .047, fore)
    bumper = [(-.966, .795), (-.879, .864), (-.500, .852), (-.390, .805), (.390, .805),
              (.500, .852), (.879, .864), (.966, .795), (.950, .542), (.826, .490),
              (-.826, .490), (-.950, .542)]
    patch(g, FRAME, bumper, face, .012, fore, max_step=.15)
    for side in (-1, 1):
        local = end_surface(g, -1, side)
        stripe(g, "metal", [(.521, .784), (.853, .784), (.914, .746)], .028, local, .019, fore)
        end_inset(g, -1, side, .700, .626, ellipse(.110, .037, 12),
                  [(.92, .86, .030, "dark"), (.80, .68, .035, STEEL)], "dark", base_gap=.014)
    _plate(g, SPEC, -1, .660)


def _cab(g):
    for side in (-1, 1):
        face, normal = side_surface(g, side), (side, 0, 0)
        start, step = -3.237, .108
        for j in range(16):
            a, b = start + j * step, start + (j + 1) * step
            rise0 = .051 * smooth(-2.11, -1.49, a)
            rise1 = .051 * smooth(-2.11, -1.49, b)
            for k in range(2):
                y = 1.087 + k * .086
                tile = [(a, y + rise0), (b, y + rise1),
                        (b, y + rise1 + .086), (a, y + rise0 + .086)]
                patch(g, "accent" if (k + j) % 2 == 0 else INK, tile, face, .005, normal)
        stripe(g, INK, [(-3.252, 1.059), (-2.13, 1.059), (-1.505, 1.110)],
               .013, face, .006, normal)
        stripe(g, "amber", [(-3.436, .926), (-3.332, .926)],
               .040, face, .007, normal)

    bar_z = -2.222
    for side in (-1, 1):
        x, y, z = g.cabin_top(bar_z, side * .674)
        g.box("rubber", (x, (2.299 + y) / 2, z), (.150, 2.299 - y, .122), .008)
    g.box(FRAME, (0, 2.301, bar_z), (1.574, .048, .210), .018)
    g.box("metal", (0, 2.346, bar_z), (1.403, .068, .186), .021)
    for side in (-1, 1):
        for i, width in enumerate((.184, .218, .171)):
            x = (.276, .490, .697)[i]
            g.box("amber", (side * x, 2.360, bar_z), (width, .108, .229), .032)
    g.box(FRAME, (0, 2.410, bar_z), (1.46, .016, .137), .005)


def _tail(g):
    g.box(FRAME, (0, .570, REAR_FACE - .075), (1.994, .210, .150), .022)
    for side in (-1, 1):
        _rail(g, FRAME, side * .590, .077,
              ((3.099, .548, .670), (3.276, .526, .657), (3.373, .519, .636)))
        def face(x, y, gap):
            return side * x, y, REAR_FACE + gap
        cluster = [(.476, .504), (.916, .504), (.945, .535), (.945, .625),
                   (.911, .648), (.476, .648), (.454, .622), (.454, .532)]
        patch(g, "dark", cluster, face, .004, (0, 0, 1), max_step=.18)
        for x, mat, size in ((.547, "reverse_lens", .048), (.695, "brake", .061), (.850, "brake", .061)):
            g.cylinder("metal", face(x, .575, .002), face(x, .575, .013), size + .009, 16)
            g.cylinder(mat, face(x, .575, .012), face(x, .575, .024), size, 16)
            stripe(g, "plate" if mat == "reverse_lens" else "#8f2633",
                   [(x - size * .72, .575), (x + size * .72, .575)], .006, face, .025, (0, 0, 1))
        rear_width, rear_y, _ = _bed(3.163)
        g.box("brake", (side * rear_width, rear_y - .055, 3.163), (.025, .038, .097), .005)
    for x in (-.317, 0, .317):
        g.box("brake", (x, .661, REAR_FACE + .008), (.061, .020, .018), .004)
    plate_face = copy(g)
    plate_face.rear = REAR_FACE
    _plate(plate_face, SPEC, 1, .561)


def detail(g):
    _platform(g)
    _chassis(g)
    _winch(g)
    _front(g)
    _cab(g)
    _tail(g)
