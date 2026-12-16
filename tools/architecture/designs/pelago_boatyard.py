"""Pelago Marine Service with a mobile boat lift and the Alba workboat."""

from math import ceil, cos, dist, sin, sqrt, tau
from random import Random
from types import SimpleNamespace

from architecture.geometry import cross, normalized, subtract


TITLE = "Судоверфь Pelago"
CATEGORY = "Промзона"

GRADE = .032
TRUCK_X = 5.72
TRUCK_Z = 7.38
WALK_Y = 11.02
SLING_STATIONS = (-3.30, 3.20)
WORK_LIGHTS = ((-4.92, 9.79, -6.73), (4.92, 9.79, -6.73), (4.92, 9.79, 6.73))
LIGHTS = [({"name": f"Pelago floodlight {index}", "translation": (x, y - .12, z),
            "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
           {"type": "spot", "color": (1, .87, .70), "intensity": 3.0, "range": 13,
            "spot": {"innerConeAngle": .39, "outerConeAngle": .90}})
          for index, (x, y, z) in enumerate(WORK_LIGHTS, start=1)]


def materials(m):
    return SimpleNamespace(
        quay=m.mat("Salt-stained apron joints", "#847d70", .93, finish="concrete"),
        panels=tuple(m.mat(f"Pelago poured apron {i + 1}", color, .90, finish="concrete")
                     for i, color in enumerate(("#b1a590", "#aea694", "#a69d8c", "#b4aa97"))),
        repair=m.mat("Damp repairs and tire traces", "#918a77", .94, finish="concrete"),
        ochre=m.mat("Apron ochre line paint", "#d8ad5a", .88),
        ivory_line=m.mat("Apron pale line paint", "#ded6bf", .91),
        blue=m.mat("Marine blue lift enamel", "#2e678e", .56, .28),
        edge=m.mat("Faded marine blue flange enamel", "#4f81a0", .59, .25),
        dark_blue=m.mat("Blue steering and winch housings", "#244860", .59, .33),
        primer=m.mat("Lift oxide and failed primer", "#816456", .84, .10),
        yellow=m.mat("Safety yellow railing and brackets", "#e2b64c", .57, .19),
        iron=m.mat("Graphite oily fittings", "#343b3c", .67, .42),
        zinc=m.mat("Dull galvanized and machined steel", "#919994", .49, .57),
        tire=m.mat("Vulcanised tire and fender sidewalls", "#272c2e", .94),
        tread=m.mat("Rubber running surface", "#393b39", .88),
        cable=m.mat("Greased wire rope", "#53595a", .77, .31),
        webbing=m.mat("Charcoal woven lifting slings", "#302e2c", .91),
        selvedge=m.mat("Chafed sling edges", "#4b4038", .92),
        wood=m.mat("Oiled blocking timbers", "#9b7955", .83, finish="wood"),
        worn_wood=m.mat("End grain and dark blocking timbers", "#70573e", .87, finish="wood"),
        enamel_red=m.mat("Vermilion maintenance equipment", "#a95039", .64, .24),
        enamel_green=m.mat("Sea green marine hardware", "#52716a", .58, .26),
        warm_lens=m.mat("Ivory overhead floodlight lenses", "#ffe9b7", .32, .12, .55),
        amber_lens=m.mat("Amber revolving beacon glass", "#e9a43c", .31, .12, .38),
        red_lens=m.mat("Port navigation red glass", "#be4835", .25, .10, .45),
        green_lens=m.mat("Starboard navigation green glass", "#5ba78c", .25, .10, .45),
        topsides=m.mat("Alba ivory hull paint", "#e0d1b3", .65, .12),
        bulkhead=m.mat("Alba warm off-white superstructure", "#eee5d0", .54, .12),
        roof_edge=m.mat("Alba sea-green saloon trim", "#68827b", .57, .24),
        antifoul=m.mat("Alba iron-red antifouling paint", "#a34f3c", .77, .09),
        keel=m.mat("Alba shaded iron-red running gear", "#824135", .79, .14),
        boot=m.mat("Alba dark boot-topping stripe", "#4c4540", .77, .14),
        deck=m.mat("Alba weathered grey non-skid", "#77827a", .86, .10),
        glass=m.mat("Alba blue-green bridge glazing", "#6e9397", .17, .18, alpha=.49),
        bronze=m.mat("Alba satin propeller bronze", "#ac9564", .45, .57),
        stain=m.mat("Alba scupper runs and rusted rivets", "#9b745c", .84, .08),
    )


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def mirror(p, side):
    return side * p[0], p[1], p[2]


def octagon(x0, x1, z0, z1, bevel):
    """A box outline with enough corner thickness to catch the light."""
    return [(x0 + bevel, z0), (x1 - bevel, z0), (x1, z0 + bevel), (x1, z1 - bevel),
            (x1 - bevel, z1), (x0 + bevel, z1), (x0, z1 - bevel), (x0, z0 + bevel)]


def turned(m, mat, center, axis, profile, segments=16):
    """Lathe a sequence of (axial offset, radius) pairs about X or Z."""
    def at(axial, u, v):
        return (axial, u, v) if axis == "x" else (u, v, axial)

    angles = [(cos(tau * i / segments), sin(tau * i / segments)) for i in range(segments)]
    points = [[tuple(c + p for c, p in zip(center, at(s, r * u, r * v))) for u, v in angles]
              for s, r in profile]
    for band, ((s0, r0), (s1, r1)) in enumerate(zip(profile, profile[1:])):
        normal = [normalized(at(r0 - r1, (s1 - s0) * u, (s1 - s0) * v)) for u, v in angles]
        low, high = points[band:band + 2]
        for j in range(segments):
            i = j - 1
            if not r0:
                m.tri(mat, low[i], high[j], high[i])
            elif not r1:
                m.tri(mat, low[i], low[j], high[j])
            else:
                m._face(mat, (low[i], low[j], high[j], high[i]),
                        normals=(normal[i], normal[j], normal[j], normal[i]))


def drum(m, mat, center, axis, radius, length, segments=16):
    half = length / 2
    turned(m, mat, center, axis, ((-half, 0), (-half, radius), (half, radius), (half, 0)), segments)


def ring(m, mat, center, axis, radius, tube_radius):
    profile = [(tube_radius * sin(tau * i / 8), radius + tube_radius * cos(tau * i / 8))
               for i in range(9)]
    turned(m, mat, center, axis, profile, 18)


def guard(m, q, a, b, height=1.04, spacing=1.55):
    def top(p, rise):
        return p[0], p[1] + rise, p[2]

    m.beam(q.yellow, top(a, height), top(b, height), .057)
    m.beam(q.yellow, top(a, height * .50), top(b, height * .50), .039)
    posts = max(1, ceil(dist(a, b) / spacing))
    for i in range(posts + 1):
        p = mix(a, b, i / posts)
        m.beam(q.yellow, p, top(p, height), .053)


def apron(m, q):
    rng = Random(107)
    xs = (-10.80, -7.87, -4.15, -.17, 3.80, 7.72, 10.80)
    zs = (-12.10, -8.73, -4.84, -.91, 3.16, 7.61, 12.10)
    m.box(q.quay, (0, .011, 0), (21.60, .022, 24.20))
    for i, (left, right) in enumerate(zip(xs, xs[1:])):
        for j, (front, back) in enumerate(zip(zs, zs[1:])):
            tone = rng.choice(q.panels)
            joints = .027 if (i + j) % 4 else .035
            m.box(tone, ((left + right) / 2, (.022 + GRADE) / 2, (front + back) / 2),
                  (right - left - joints, GRADE - .022, back - front - joints))

    def painted(a, b, mat, width=.088):
        m.beam(mat, (a[0], GRADE + .002, a[1]), (b[0], GRADE + .002, b[1]), width, .0015)

    # Wheel lanes and the clear walking approaches along the outside edge.
    for x in (-7.03, -4.52, 4.52, 7.03):
        for z in (-11.55, -8.10, -4.65, -1.20, 2.25, 5.70, 9.15):
            painted((x, z), (x, z + 1.80), q.ochre)
    for x in (-9.58, 9.58):
        for z in (-10.74, -7.90, -5.06, -2.22, .62, 3.46, 6.30, 9.14):
            painted((x, z), (x, z + 1.33), q.ivory_line, .069)
    for x in (-4.2, 4.2):
        for n in range(5):
            z = -11.54 + n * .36
            painted((x - .37, z), (x + .42, z + .59), q.ochre, .091)
    for z in (-10.38, 9.69):
        for side in (-1, 1):
            painted((side * .95, z), (side * 2.31, z), q.ivory_line, .094)
            painted((side * 2.31, z), (side * 2.31, z + 1.26), q.ivory_line, .094)

    for x, z in ((-8.52, -7.95), (6.20, -7.52), (-5.97, 8.11), (8.15, -3.49), (-3.59, -.30)):
        outline = [(x + cos(tau * i / 11) * rng.uniform(.26, .61),
                    z + sin(tau * i / 11) * rng.uniform(.35, .91)) for i in range(11)]
        for i, (ax, az) in enumerate(outline):
            bx, bz = outline[i - 1]
            m.tri(q.repair, (x, GRADE + .001, z), (ax, GRADE + .001, az), (bx, GRADE + .001, bz))

    for x in (-8.65, 8.65):
        for z in (-9.95, -.05, 8.85):
            m.box(q.iron, (x, GRADE + .002, z), (.41, .008, .71))
            for n in range(9):
                m.box(q.zinc, (x, GRADE + .006, z + (n - 4) * .075), (.37, .004, .032))


def wheel(m, q, x, z, side):
    y = GRADE + 1.017
    center = x, y, z
    tire = ((-.273, .61), (-.291, .73), (-.280, .88), (-.241, .969), (-.163, 1.012),
            (.163, 1.012), (.241, .969), (.280, .88), (.291, .73), (.273, .61))
    turned(m, q.tire, center, "x", tire, 28)
    for row in (-1, 1):
        for i in range(28):
            angle = tau * (i + row * .22) / 28
            c, s = cos(angle), sin(angle)
            m._block(q.tread, (x + row * .102, y + 1.011 * c, z + 1.011 * s), (.215, .027, .108),
                     ((1, 0, 0), (0, c, s), (0, -s, c)))
    drum(m, q.iron, center, "x", .651, .558, 24)
    rim = x + side * .287
    turned(m, q.zinc, (rim, y, z), "x",
           ((-.052, 0), (-.052, .55), (-.027, .639), (.027, .639), (.052, .55), (.052, 0)), 24)
    drum(m, q.dark_blue, (x + side * .341, y, z), "x", .475, .091, 24)
    drum(m, q.iron, (x + side * .431, y, z), "x", .252, .178, 18)
    drum(m, q.zinc, (x + side * .528, y, z), "x", .171, .038, 14)
    for i in range(8):
        angle = tau * i / 8
        drum(m, q.zinc, (x + side * .410, y + .365 * cos(angle), z + .365 * sin(angle)),
             "x", .041, .049, 6)


def lift_leg(m, q, x, z):
    side = 1 if x > 0 else -1
    for offset in (-1, 1):
        wheel(m, q, x + offset * .405, z, offset)
    drum(m, q.iron, (x, GRADE + 1.017, z), "x", .28, 1.35)
    m.box(q.dark_blue, (x, 1.79, z), (1.43, .48, 1.46))
    m.cyl(q.iron, (x, 2.04, z), .54, .44, 18)
    m.cyl(q.zinc, (x, 2.19, z), .59, .13, 18)
    m.box(q.edge, (x, 2.33, z), (1.37, .26, 1.44))

    # The square column flares at the steering yoke and around the end casting.
    levels = ((2.42, 1.13, 1.16), (3.15, .95, .96), (8.97, .94, .94),
              (9.67, 1.18, 1.19), (10.68, 1.18, 1.19))
    rings = [[(u, y, v) for u, v in octagon(x - w/2, x + w/2, z - d/2, z + d/2, .09)]
             for y, w, d in levels]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(8):
            m.quad(q.edge if j % 2 == 0 else q.blue, a[j - 1], b[j - 1], b[j], a[j])
    for i in range(1, 7):
        m.tri(q.blue, rings[0][0], rings[0][i], rings[0][i + 1])
        m.tri(q.blue, rings[-1][0], rings[-1][i + 1], rings[-1][i])

    for y, width, depth in ((2.46, 1.26, 1.34), (3.09, 1.08, 1.12), (9.67, 1.26, 1.29),
                             (10.61, 1.31, 1.35)):
        m.box(q.dark_blue if y < 4 else q.edge, (x, y, z), (width, .13, depth))
    for y in (2.54, 2.92, 9.83, 10.50):
        for dz in (-.38, .38):
            drum(m, q.zinc, (x + side * (.55 if y < 4 else .605), y, z + dz), "x", .041, .065, 6)
    m.box(q.dark_blue, (x + side * .63, 2.82, z + .42), (.35, .56, .54))
    for dz in (-.08, .27):
        m.beam(q.cable, (x + side * .54, 3.77, z + dz), (x + side * .61, 2.45, z + dz - .11), .051)
    # Scuffs and gravity streaks are concentrated below seams and covers.
    for y, zz, length in ((3.83, -.24, .38), (5.43, .26, .18), (8.20, .31, .41), (8.42, -.14, .23)):
        xx = x + side * .475
        points = ((xx, y - length, z + zz - .022), (xx, y, z + zz - .044),
                  (xx, y + .027, z + zz + .036), (xx, y - length * .46, z + zz + .019))
        m.quad(q.primer, *(points if side > 0 else points[::-1]))


def bridge(m, q):
    for side in (-1, 1):
        x = side * TRUCK_X
        for z in (-TRUCK_Z, TRUCK_Z):
            lift_leg(m, q, x, z)
        m.profile(q.blue, octagon(x - .53, x + .53, 9.78, 10.96, .09), -7.94, 7.94)
        for y in (9.88, 10.88):
            m.box(q.edge, (x, y, 0), (1.18, .155, 15.92))
        for z in (-7.41, -5.62, -1.20, 1.19, 5.59, 7.43):
            m.box(q.edge, (x + side * .545, 10.38, z), (.065, .91, .158))
        m.box(q.edge, (x - side * .53, 10.45, 0), (.24, .11, 14.19))
        m.box(q.zinc, (x - side * .69, 10.51, 0), (.14, .076, 14.22))
        m.box(q.iron, (x - side * .33, 9.71, 0), (.15, .09, 14.86))
        for z in (-7.42, 7.42):
            m.box(q.dark_blue, (x, 10.37, z), (1.28, 1.26, 1.18))
            m.box(q.edge, (x, 10.99, z), (1.36, .12, 1.31))
            m.cyl(q.iron, (x, 11.15, z), .14, .23, 12)
            m.cyl(q.amber_lens, (x, 11.32, z), .111, .14, 14, .087)
            for dz in (-.39, .39):
                for y in (10.02, 10.69):
                    drum(m, q.zinc, (x + side * .653, y, z + dz), "x", .055, .061, 6)
        m.box(q.dark_blue, (x + side * .29, 10.38, -1.49), (.56, .65, 2.51))
        m.sign("PELAGO  04", (x + side * .578, 10.39, -1.49), 2.20, .39,
               yaw=-90 * side, color="#f0e2c5")

    for side in (-1, 1):
        z = side * TRUCK_Z
        m.box(q.blue, (0, 10.43, z), (11.52, .78, .82))
        for y in (10.03, 10.85):
            m.box(q.edge, (0, y, z), (11.71, .15, .96))
        for x in (-4.96, 4.96):
            m.beam(q.blue, (x * 1.149, 8.63, z), (x * .79, 10.09, z), .36, .57)
        for x in (-3.69, -1.28, 1.28, 3.69):
            m.box(q.edge, (x, 10.43, z), (.13, .78, .923))
    m.box(q.dark_blue, (0, 10.43, -7.81), (3.94, .67, .096))
    m.sign("PELAGO MARINE", (0, 10.44, -7.868), 3.68, .47, color="#f2e7ca")

    for x, y, z in WORK_LIGHTS:
        m.box(q.dark_blue, (x, y + .015, z), (.48, .23, .36))
        m.box(q.warm_lens, (x, y - .106, z), (.37, .031, .253))


def service_access(m, q):
    # Integrated access stair and caged ladder on the outer face of the driving corner.
    stair_x, foot, deck_front, step_count = 7.11, -10.58, -8.14, 11
    landing = 2.46
    for side in (-1, 1):
        x = stair_x + side * .48
        m.beam(q.dark_blue, (x, .21, foot), (x, landing - .09, deck_front), .13, .19)
        guard(m, q, (x, .27, foot), (x, landing, deck_front), .96, 1.14)
    for i in range(step_count):
        z = foot + (deck_front - foot) * (i + .5) / step_count
        y = .24 + (landing - .24) * (i + 1) / step_count
        m.box(q.zinc, (stair_x, y - .041, z), (.96, .081, .247))
        m.box(q.yellow, (stair_x, y - .027, z - .112), (.97, .052, .026))
    m.box(q.dark_blue, (6.92, landing - .073, -7.43), (1.51, .146, 1.43))
    m.box(q.zinc, (6.98, landing - .010, -7.43), (1.38, .025, 1.33))
    guard(m, q, (7.60, landing, -8.12), (7.60, landing, -6.74), .96)
    guard(m, q, (7.60, landing, -6.74), (6.27, landing, -6.74), .96)
    m.beam(q.blue, (6.04, 1.96, -6.94), (7.33, landing - .17, -6.94), .16, .20)

    ladder_x = 6.48
    for dz in (-.295, .295):
        z = -TRUCK_Z + dz
        m.beam(q.yellow, (ladder_x, landing, z), (ladder_x, WALK_Y + .98, z), .072)
        for y in (3.09, 5.68, 8.24, 10.40):
            m.beam(q.dark_blue, (6.16, y, z), (ladder_x, y, z), .093)
    for i in range(29):
        y = landing + .19 + i * .30
        m.beam(q.yellow, (ladder_x, y, -TRUCK_Z - .295), (ladder_x, y, -TRUCK_Z + .295), .047)
    cage = [(ladder_x + .61 * cos(tau * i / 16), -TRUCK_Z + .40 * sin(tau * i / 16))
            for i in range(-4, 5)]
    for y in (4.57, 6.68, 8.80, 10.87):
        for (ax, az), (bx, bz) in zip(cage, cage[1:]):
            m.beam(q.yellow, (ax, y, az), (bx, y, bz), .046)
    for x, z in cage[::2]:
        m.beam(q.yellow, (x, 4.57, z), (x, 10.87, z), .038)

    # Upper grating connects the ladder to the hoist service points.
    m.box(q.dark_blue, (6.35, WALK_Y - .068, -.05), (.96, .136, 15.25))
    for z0, z1 in ((-7.60, -7.13), (-6.89, -.01), (.08, 7.51)):
        count = ceil((z1 - z0) / .145)
        for i in range(count):
            z = z0 + (z1 - z0) * (i + .5) / count
            m.box(q.zinc, (6.43, WALK_Y + .007, z), (.71, .021, .061))
    for a, b in ((-6.92, 7.56), (-7.66, -7.80)):
        guard(m, q, (6.80, WALK_Y, a), (6.80, WALK_Y, b))
    guard(m, q, (6.80, WALK_Y, 7.56), (5.95, WALK_Y, 7.56))
    guard(m, q, (6.80, WALK_Y, -7.80), (-6.16, WALK_Y, -7.80))
    m.box(q.dark_blue, (.28, WALK_Y - .055, -7.46), (12.50, .11, .83))
    m.box(q.dark_blue, (-5.87, WALK_Y - .049, 0), (.74, .098, 15.58))
    guard(m, q, (-6.16, WALK_Y, 7.43), (-6.16, WALK_Y, -7.45))
    guard(m, q, (-6.16, WALK_Y, 7.43), (-5.52, WALK_Y, 7.43))

    m.box(q.dark_blue, (6.05, 2.89, 6.31), (1.13, 1.05, 1.80))
    m.box(q.edge, (6.05, 3.44, 6.26), (1.17, .12, 1.95))
    m.box(q.iron, (6.63, 2.96, 6.36), (.069, .70, 1.30))
    for n in range(6):
        m.box(q.zinc, (6.69, 2.70 + .105 * n, 6.36), (.071, .044, 1.22))
    m.box(q.dark_blue, (6.74, 3.47, -7.69), (.36, .61, .45))
    m.box(q.edge, (6.94, 3.49, -7.69), (.066, .48, .35))
    for dz, mat in ((-.09, q.green_lens), (.08, q.red_lens)):
        drum(m, mat, (6.988, 3.54, -7.69 + dz), "x", .044, .049, 10)
    m.box(q.yellow, (6.96, 3.37, -7.69), (.062, .07, .19))


# Station Z, sheer height/half-breadth, boot-top breadth, chine height/breadth,
# keel height/breadth and the rake from sheer to keel. The aft station closes
# at a full transom so the working deck retains space for the towing gear.
HULL_STATIONS = (
    (-6.62, 5.94, .041, .030, 3.98, .023, 3.90, .015, .77),
    (-6.28, 5.89, .47, .24, 3.93, .12, 3.77, .032, .57),
    (-5.81, 5.78, 1.01, .62, 3.84, .29, 3.57, .052, .33),
    (-5.24, 5.68, 1.56, 1.15, 3.66, .64, 3.17, .071, .14),
    (-4.45, 5.55, 1.98, 1.64, 3.49, 1.12, 2.72, .104, 0),
    (-3.30, 5.43, 2.24, 2.05, 3.34, 1.57, 2.49, .128, 0),
    (-1.84, 5.35, 2.38, 2.24, 3.17, 1.78, 2.42, .143, 0),
    (-.14, 5.32, 2.43, 2.29, 3.11, 1.85, 2.41, .149, 0),
    (1.50, 5.28, 2.41, 2.30, 3.15, 1.87, 2.43, .154, 0),
    (3.20, 5.26, 2.35, 2.25, 3.20, 1.83, 2.50, .174, 0),
    (4.47, 5.26, 2.25, 2.17, 3.28, 1.72, 2.65, .225, 0),
    (5.53, 5.26, 2.15, 2.04, 3.38, 1.60, 2.91, .491, 0),
    (6.19, 5.27, 2.06, 1.95, 3.49, 1.50, 3.16, .790, 0),
    (6.46, 5.28, 1.99, 1.88, 3.58, 1.45, 3.32, 1.020, 0),
)


def hull_sections():
    sections = []
    for z, sheer, breadth, boot, chine, bilge, keel, beam, rake in HULL_STATIONS:
        bands = ((beam, keel), (beam + (bilge - beam) * .55, keel + (chine - keel) * .34),
                 (bilge, chine), (bilge + (boot - bilge) * .54, chine + (4.06 - chine) * .58),
                 (boot, 4.06), (boot + (breadth - boot) * .12, 4.19),
                 (boot + (breadth - boot) * .70, 4.19 + (sheer - 4.19) * .57), (breadth, sheer))
        sections.append([(x, y, z + rake * (sheer - y) / (sheer - keel)) for x, y in bands])
    return sections


def section_at(sections, z):
    """Interpolate a main-body section where the station planes are upright."""
    for a, b in zip(sections, sections[1:]):
        za, zb = a[-1][2], b[-1][2]
        if za <= z <= zb:
            return [mix(p, q, (z - za) / (zb - za)) for p, q in zip(a, b)]
    raise ValueError(f"Station outside Alba's hull: {z}")


def gunwale(point):
    x, y, z = point
    return x + .039, y + .42 + max(0, -z - 3.25) * .057, z


def workboat_shell(m, q, sections):
    finishes = (q.keel, q.antifoul, q.antifoul, q.antifoul, q.boot, q.topsides, q.topsides)
    upper = [section[-1] for section in sections]
    normals = []
    for i, section in enumerate(sections):
        ahead = sections[max(0, i - 1)]
        behind = sections[min(i + 1, len(sections) - 1)]
        normals.append([normalized(cross(subtract(section[min(j + 1, 7)], section[max(0, j - 1)]),
                                         subtract(behind[j], ahead[j]))) for j in range(len(section))])
    for i, (a, b) in enumerate(zip(sections, sections[1:])):
        for j, mat in enumerate(finishes):
            for side in (-1, 1):
                points = [mirror(p, side) for p in (a[j], a[j + 1], b[j + 1], b[j])]
                facing = [mirror(p, side) for p in (normals[i][j], normals[i][j + 1],
                                                   normals[i + 1][j + 1], normals[i + 1][j])]
                if side < 0:
                    points.reverse()
                    facing.reverse()
                m._face(mat, points, normals=facing)
        m.quad(q.deck, a[-1], mirror(a[-1], -1), mirror(b[-1], -1), b[-1])
        m.quad(q.keel, mirror(a[0], -1), a[0], b[0], mirror(b[0], -1))

    for section, stern in ((sections[0], False), (sections[-1], True)):
        for j, mat in enumerate(finishes):
            points = mirror(section[j], -1), mirror(section[j + 1], -1), section[j + 1], section[j]
            m.quad(mat, *(points[::-1] if stern else points))

    # The bulwark has an inside face, a capped edge, scuppers and a steel rub rail.
    for a, b in zip(upper, upper[1:]):
        for side in (-1, 1):
            outer = [(p[0] + .018, p[1] - .037, p[2]) for p in (a, b)]
            top = [gunwale(p) for p in (a, b)]
            inside = [(max(.014, p[0] - .059), p[1] - .037, p[2]) for p in (a, b)]
            inner_top = [(max(.014, p[0] - .077), p[1] - .013, p[2]) for p in top]
            panels = ((q.topsides, (outer[0], top[0], top[1], outer[1])),
                      (q.bulkhead, (inside[0], inside[1], inner_top[1], inner_top[0])),
                      (q.roof_edge, (top[0], inner_top[0], inner_top[1], top[1])))
            for mat, panel in panels:
                points = tuple(mirror(p, side) for p in panel)
                m.quad(mat, *(points if side > 0 else points[::-1]))
            rail_a, rail_b = [(side * (p[0] + .054), p[1] - .025, p[2]) for p in (a, b)]
            m.beam(q.boot, rail_a, rail_b, .106, .103)
            m.beam(q.roof_edge, (rail_a[0], rail_a[1] + .071, rail_a[2]),
                   (rail_b[0], rail_b[1] + .071, rail_b[2]), .067, .055)
    for end, toward in ((upper[0], -1), (upper[-1], 1)):
        x, y, z = gunwale(end)
        m.box(q.topsides, (0, (end[1] + y) / 2, z), (2 * x, y - end[1] + .041, .093))
        m.box(q.roof_edge, (0, y, z + toward * .007), (2 * x + .011, .055, .115))

    for side in (-1, 1):
        for z0, z1 in ((-6.40, -3.76), (-2.85, 2.74), (3.71, 6.36)):
            count = ceil((z1 - z0) / 1.03)
            points = []
            for i in range(count + 1):
                x, y, z = gunwale(section_at(sections, z0 + (z1 - z0) * i / count)[-1])
                p = side * (x - .087), y, z
                points.append(p)
            for a, b in zip(points, points[1:]):
                m.beam(q.zinc, (a[0], a[1] + .50, a[2]), (b[0], b[1] + .50, b[2]), .044)
            for x, y, z in points:
                m.beam(q.roof_edge, (x, y - .09, z), (x, y + .53, z), .043)
        for z in (-4.80, -1.68, .69, 2.36, 4.73, 5.77):
            x, y, z = section_at(sections, z)[-1]
            m.box(q.boot, (side * (x + .038), y + .085, z), (.043, .115, .193))
            m.box(q.iron, (side * (x + .064), y + .088, z), (.016, .071, .149))
            stains = ((side * (x + .028), y - .147, z + .032),
                      (side * (x + .041), y + .022, z - .026),
                      (side * (x + .041), y + .023, z + .061))
            m.tri(q.stain, *(stains if side > 0 else stains[::-1]))

        m.box(q.topsides, (side * 2.376, 4.96, -.58), (.083, .339, 1.60))
        m.sign("ALBA 17", (side * 2.424, 4.96, -.58), 1.39, .246,
               yaw=-90 * side, color="#304d54")
        for z in (-1.50, 1.67, 4.42):
            x, y, _ = section_at(sections, z)[-1]
            ring(m, q.tire, (side * (x + .076), y - .40, z), "x", .266, .061)
            for dz in (-.11, .13):
                m.beam(q.cable, (side * (x + .082), y - .13, z + dz * .56),
                       (side * (x - .04), y + .46, z + dz), .027)
    m.sign("ALBA 17", (0, 4.89, 6.473), 1.77, .27, yaw=180, color="#304d54")


def pilothouse(m, q):
    lower = [(-1.07, -2.57), (1.07, -2.57), (1.48, -2.13), (1.51, -.18),
             (1.26, .37), (-1.26, .37), (-1.51, -.18), (-1.48, -2.13)]
    upper = [(-1.02, -2.31), (1.02, -2.31), (1.40, -1.99), (1.47, -.16),
             (1.23, .35), (-1.23, .35), (-1.47, -.16), (-1.40, -1.99)]
    sill, lintel = 6.42, 7.43
    m.prism(q.roof_edge, [(x * 1.06, z * 1.035) for x, z in lower], 5.31, 5.48)
    m.prism(q.bulkhead, lower, 5.45, sill)
    low = [(x, sill, z) for x, z in lower]
    high = [(x, lintel, z) for x, z in upper]
    for j in range(len(lower)):
        i = j - 1
        a, b, c, d = low[i], low[j], high[j], high[i]
        if j == 5:
            m.quad(q.bulkhead, a, d, c, b)
            continue
        m.quad(q.glass, mix(a, b, .021), mix(d, c, .021), mix(d, c, .979), mix(a, b, .979))
        m.beam(q.bulkhead, a, d, .107)
        m.beam(q.bulkhead, a, b, .106, .105)
        m.beam(q.bulkhead, d, c, .092)
        divisions = (1/3, 2/3) if j == 1 else ((.48,) if j in (3, 7) else ())
        for u in divisions:
            m.beam(q.bulkhead, mix(a, b, u), mix(d, c, u), .076)
    # Door and step on the after deck. The windshield looks into a fitted bridge.
    m.box(q.roof_edge, (.24, 6.36, .409), (.83, 1.86, .087))
    m.box(q.bulkhead, (.24, 6.36, .462), (.729, 1.76, .046))
    m.box(q.iron, (.24, 6.80, .491), (.593, .61, .043))
    m.box(q.glass, (.24, 6.80, .521), (.521, .54, .017))
    m.box(q.zinc, (.50, 6.28, .53), (.124, .055, .081))
    m.box(q.zinc, (.24, 5.46, .572), (.83, .106, .29))
    m.box(q.iron, (0, 6.26, -1.89), (2.18, .37, .56))
    m.box(q.deck, (0, 6.463, -1.89), (2.21, .061, .58))
    for x in (-.45, .11, .67):
        m.box(q.roof_edge, (x, 6.52, -1.93), (.31, .128, .18))
        m.box(q.warm_lens, (x, 6.578, -1.861), (.238, .024, .106))
    ring(m, q.iron, (.67, 6.47, -1.57), "z", .163, .023)
    for x in (-.70, .70):
        m.cyl(q.zinc, (x, 5.79, -1.06), .104, .59, 12)
        m.box(q.iron, (x, 6.11, -1.06), (.50, .136, .46))
        m.box(q.iron, (x, 6.30, -.83), (.50, .49, .12))
    for x in (-.67, 0, .66):
        m.beam(q.iron, (x - .15, 6.47, -2.565), (x + .19, 6.83, -2.483), .028)
        m.beam(q.iron, (x + .071, 6.73, -2.510), (x + .33, 6.94, -2.443), .024)

    roof = [(x * 1.11, (z + 1) * 1.11 - 1) for x, z in upper]
    m.prism(q.roof_edge, roof, 7.39, 7.49)
    m.prism(q.bulkhead, [(x * .985, z) for x, z in roof], 7.49, 7.61)
    for x in (-1.21, 1.21):
        m.box(q.iron, (x, 7.62, -2.03), (.29, .165, .20))
        m.box(q.warm_lens, (x, 7.62, -2.142), (.231, .103, .030))
    m.box(q.zinc, (.15, 7.66, -1.03), (.68, .11, .61))
    for x in (-.19, .48):
        m.beam(q.bulkhead, (x, 7.66, -1.19), (.15, 8.78, -.99), .091)
    m.beam(q.zinc, (.15, 7.68, -.71), (.15, 9.16, -.99), .088)
    m.beam(q.roof_edge, (-.77, 8.40, -1.01), (.90, 8.40, -1.01), .076)
    for x, mat in ((-.72, q.red_lens), (.87, q.green_lens)):
        m.cyl(q.iron, (x, 8.45, -1.01), .113, .091, 12)
        m.cyl(mat, (x, 8.54, -1.01), .074, .13, 12)
    m.box(q.bulkhead, (.13, 8.77, -.99), (.65, .13, .22))
    m.cyl(q.warm_lens, (.15, 9.20, -.99), .092, .15, 14)
    m.beam(q.iron, (-.81, 7.61, -.52), (-.92, 9.40, -.43), .025)
    m.beam(q.iron, (.77, 7.61, -.43), (.87, 8.97, -.30), .024)
    ring(m, q.enamel_red, (-.75, 6.63, .494), "z", .202, .053)
    m.beam(q.cable, (-.89, 6.79, .503), (-.77, 6.94, .491), .025)


def deck_gear(m, q):
    for z, y, x in ((-5.56, 5.73, .52), (-4.65, 5.59, 1.48), (5.66, 5.26, 1.42)):
        for side in (-1, 1):
            m.box(q.roof_edge, (side * x, y + .031, z), (.35, .074, .26))
            m.cyl(q.iron, (side * x, y + .176, z), .087, .271, 12)
            drum(m, q.zinc, (side * x, y + .291, z), "x", .066, .302, 12)

    m.box(q.roof_edge, (0, 5.77, -4.87), (1.11, .26, .68))
    drum(m, q.iron, (0, 6.02, -4.87), "x", .202, .77, 18)
    for x in (-.41, -.18, .18, .41):
        drum(m, q.zinc, (x, 6.02, -4.87), "x", .235, .053, 16)
    for i in range(10):
        z = -5.08 - .106 * i
        m.box(q.cable, (.13 - .012 * i, 5.97 - .004 * i, z), (.066, .035, .096), 9 * (-1) ** i)
    m.box(q.roof_edge, (.08, 5.61, -3.72), (1.34, .18, 1.05))
    m.box(q.deck, (.08, 5.711, -3.72), (1.26, .04, .98))
    for x in (-.45, .60):
        m.beam(q.zinc, (x, 5.73, -3.88), (x, 5.73, -3.55), .046)

    m.beam(q.iron, (1.62, 5.48, -5.23), (1.31, 4.93, -5.47), .106)
    m.beam(q.zinc, (1.14, 5.37, -5.34), (1.73, 5.33, -5.33), .059)
    m.profile(q.iron, [(1.27, 4.94), (1.48, 4.93), (1.72, 5.15), (1.64, 4.88),
                      (1.40, 4.78), (1.20, 4.86)], -5.51, -5.41)

    m.box(q.enamel_green, (-.50, 5.56, 1.86), (1.48, .57, 1.46))
    m.box(q.roof_edge, (-.50, 5.865, 1.86), (1.54, .08, 1.52))
    for z in (1.43, 2.32):
        m.beam(q.zinc, (-.72, 5.929, z), (-.30, 5.929, z), .047)
    m.box(q.iron, (.68, 5.37, 3.77), (.97, .102, .66))
    for i in range(9):
        m.box(q.zinc, (.68, 5.435, 3.48 + i * .073), (.86, .041, .033))
    m.box(q.wood, (-1.09, 5.49, 4.16), (.68, .46, .78))
    m.box(q.worn_wood, (-1.09, 5.71, 4.16), (.73, .085, .82))
    for x in (-1.34, -.83):
        m.box(q.iron, (x, 5.761, 4.16), (.065, .027, .79))
    m.box(q.iron, (1.45, 5.36, 4.85), (.48, .17, .50))
    m.cyl(q.enamel_red, (1.45, 5.98, 4.85), .096, 1.22, 12)
    m.beam(q.enamel_red, (1.45, 6.54, 4.85), (1.82, 6.91, 4.96), .128)
    m.beam(q.zinc, (1.45, 6.13, 4.85), (1.72, 6.78, 4.94), .053)
    drum(m, q.iron, (1.83, 6.86, 5.01), "z", .095, .14, 12)
    m.beam(q.cable, (1.88, 6.86, 5.01), (1.88, 6.16, 5.01), .026)
    m.cyl(q.iron, (1.88, 6.10, 5.01), .077, .14, 12)

    m.cyl(q.roof_edge, (-1.05, 6.42, .69), .153, 2.14, 16)
    m.cyl(q.zinc, (-1.05, 7.54, .69), .172, .39, 16)
    m.cyl(q.iron, (-1.05, 7.75, .69), .138, .10, 16)
    m.beam(q.iron, (0, 3.10, 5.07), (0, 2.93, 6.12), .180)
    drum(m, q.bronze, (0, 2.93, 5.99), "z", .122, .29, 18)
    blade = ((.06, -.036), (.29, -.14), (.46, -.043), (.43, .105), (.19, .135), (.081, .070))
    for i in range(3):
        a = tau * i / 3
        m.profile(q.bronze, [(x * cos(a) - y * sin(a), 2.93 + x * sin(a) + y * cos(a)) for x, y in blade],
                  5.93, 6.007)
    m.prism(q.keel, [(-.08, 6.23), (.10, 6.23), (.115, 6.66), (-.104, 6.67)], 2.54, 3.47)
    m.cyl(q.iron, (0, 3.47, 6.28), .093, .24, 12)


def hoist(m, q, side, z):
    x = side * 4.82
    m.box(q.dark_blue, (x, 10.25, z), (.88, .37, 1.31))
    m.box(q.blue, (x, 10.64, z), (.69, .36, 1.28))
    for dz in (-.46, .46):
        drum(m, q.iron, (side * 5.12, 10.696, z + dz), "x", .172, .157, 16)
        drum(m, q.zinc, (side * 4.998, 10.696, z + dz), "x", .078, .105, 12)
        m.box(q.edge, (x, 10.27, z + dz), (.95, .17, .126))
    center = side * 4.68, 10.005
    drum(m, q.cable, (*center, z), "z", .246, .676, 20)
    for dz in (-.391, .391):
        drum(m, q.dark_blue, (*center, z + dz), "z", .324, .112, 20)
    for i in range(8):
        drum(m, q.iron, (*center, z + (i - 3.5) * .083), "z", .252, .019, 18)
    drum(m, q.edge, (side * 4.68, 9.99, z + .59), "z", .206, .32, 16)
    m.beam(q.dark_blue, (side * 5.13, 10.48, z + .73), (side * 4.69, 10.27, z + .74), .133)

    for dz in (-.197, .197):
        head = (side * 4.475, 9.861, z + dz)
        fall = (side * 3.58, 6.81, z + dz)
        m.beam(q.cable, head, fall, .043)
    m.box(q.iron, (side * 3.60, 6.745, z), (.26, .266, .665))
    for dz in (-.318, .318):
        drum(m, q.yellow, (side * 3.60, 6.745, z + dz), "z", .155, .087, 16)
    drum(m, q.zinc, (side * 3.60, 6.67, z), "z", .081, .681, 14)


def sling(m, q, sections, z):
    def wrap(at):
        section = section_at(sections, at)
        x, y, _ = gunwale(section[-1])
        path = [(3.60, 6.67, at), (x + .081, y + .036, at), (x + .103, y - .20, at)]
        path.extend((x + (.129 if i == 7 else .064), y - .064, at)
                    for i, (x, y, _) in reversed(list(enumerate(section))))
        return path + [mirror(p, -1) for p in reversed(path)]

    # Full-width slings with a separate selvedge lie around the bilge and keel.
    widths = (-.280, -.227, .226, .280)
    paths = [wrap(z + dz) for dz in widths]
    for i, mat in enumerate((q.selvedge, q.webbing, q.selvedge)):
        a, b = paths[i:i + 2]
        for j in range(len(a) - 1):
            m.quad(mat, a[j], b[j], b[j + 1], a[j + 1])

    def lining(p, i):
        a, b = p[max(0, i - 1)], p[min(len(p) - 1, i + 1)]
        dx, dy, _ = subtract(b, a)
        inward = normalized((dy, -dx, 0))
        return tuple(v + .038 * d for v, d in zip(p[i], inward))

    a, b = paths[0], paths[-1]
    inside_a = [lining(a, i) for i in range(len(a))]
    inside_b = [lining(b, i) for i in range(len(b))]
    for i in range(len(a) - 1):
        m.quad(q.webbing, inside_a[i], inside_a[i + 1], inside_b[i + 1], inside_b[i])
        m.quad(q.selvedge, a[i], a[i + 1], inside_a[i + 1], inside_a[i])
        m.quad(q.selvedge, b[i], inside_b[i], inside_b[i + 1], b[i + 1])
    for i in (0, -1):
        points = a[i], inside_a[i], inside_b[i], b[i]
        m.quad(q.selvedge, *(points if i == 0 else points[::-1]))


def trestle(m, q, x, z, width):
    for side in (-1, 1):
        xx = x + side * width * .39
        for dz in (-.45, .45):
            m.beam(q.yellow, (xx, GRADE + .05, z + dz), (xx, 1.00, z + dz * .21), .097)
            m.box(q.iron, (xx, GRADE + .033, z + dz), (.25, .067, .17))
        m.beam(q.yellow, (xx, .44, z - .29), (xx, .44, z + .29), .078)
    m.beam(q.yellow, (x - width * .39, .44, z + .24), (x + width * .39, .86, z + .12), .065)
    m.box(q.wood, (x, 1.017, z), (width, .163, .27))
    m.box(q.worn_wood, (x, 1.101, z), (width * .973, .024, .242))


def scaffold(m, q):
    xa, xb, za, zb = 7.57, 9.15, 2.98, 4.85
    work_y = 2.59
    for x in (xa, xb):
        for z in (za, zb):
            drum(m, q.tire, (x, GRADE + .133, z), "x", .14, .11, 12)
            drum(m, q.zinc, (x + .065, GRADE + .133, z), "x", .063, .040, 12)
            m.box(q.yellow, (x, 1.49, z), (.076, 2.56, .076))
        m.beam(q.yellow, (x, .35, za), (x, 2.44, zb), .059)
        m.beam(q.yellow, (x, .35, zb), (x, 2.44, za), .059)
        guard(m, q, (x, work_y, za), (x, work_y, zb), .99)
    for z in (za, zb):
        for y in (.39, 1.30, 2.46):
            m.beam(q.yellow, (xa, y, z), (xb, y, z), .067)
    for i in range(9):
        y = .37 + i * .26
        m.beam(q.zinc, (xa, y, za - .041), (xa + .54, y, za - .041), .049)
    m.beam(q.yellow, (xa + .54, .25, za - .041), (xa + .54, work_y + .98, za - .041), .065)
    guard(m, q, (xa + .57, work_y, za), (xb, work_y, za), .99)
    guard(m, q, (xa, work_y, zb), (xb, work_y, zb), .99)
    for n in range(6):
        x = xa + (n + .5) * (xb - xa) / 6
        m.box(q.wood, (x, work_y - .028, (za + zb) / 2), (.253, .096, zb - za + .12))


def staging(m, q):
    for x, z, mat in ((-8.67, -8.19, q.enamel_red), (-8.17, -7.52, q.dark_blue),
                      (-8.87, -7.35, q.dark_blue), (2.91, -7.55, q.enamel_green)):
        m.cyl(mat, (x, GRADE + .444, z), .307, .888, 22)
        for y in (.072, .35, .61, .874):
            m.cyl(q.iron if y < .12 else mat, (x, GRADE + y, z), .322, .054, 22)
        m.cyl(q.iron, (x + .118, GRADE + .908, z - .076), .062, .045, 12)
    trestle(m, q, -3.10, -8.17, 1.86)
    trestle(m, q, 3.44, -9.49, 1.75)
    for z, n in ((-3.98, 2), (.47, 3), (3.84, 2)):
        for i in range(n):
            size = (1.55, .19, .45) if i % 2 == 0 else (.86, .19, .72)
            m.box(q.wood if i % 2 else q.worn_wood, (0, GRADE + .095 + i * .19, z), size)
    for x, z in ((-3.02, .96), (3.10, 1.51)):
        m.box(q.enamel_red, (x, GRADE + .07, z), (.67, .14, .61))
        m.cyl(q.iron, (x, GRADE + .41, z), .181, .62, 16, .085)
        m.cyl(q.zinc, (x, GRADE + .77, z), .065, .22, 12)
        m.box(q.wood, (x, GRADE + .91, z), (.42, .15, .41), 11)
    scaffold(m, q)

    for x in (-8.73, -8.08, -7.43):
        m.box(q.worn_wood, (x, GRADE + .072, 6.52), (.13, .145, 1.51))
    for i in range(7):
        m.box(q.wood, (-8.08, GRADE + .168, 5.86 + .211 * i), (1.74, .074, .17))
    m.box(q.enamel_green, (-8.18, GRADE + .61, 6.42), (1.25, .86, .97))
    m.box(q.iron, (-8.18, GRADE + 1.06, 6.42), (1.28, .096, 1.02))
    for x in (-8.54, -7.82):
        m.box(q.zinc, (x, GRADE + .89, 5.910), (.12, .16, .064))

    m.box(q.enamel_red, (8.25, GRADE + .63, -3.62), (1.01, .86, .57))
    m.box(q.iron, (8.25, GRADE + 1.10, -3.62), (1.07, .090, .64))
    for x in (7.94, 8.56):
        for z in (-3.82, -3.41):
            drum(m, q.tire, (x, GRADE + .108, z), "x", .104, .095, 12)
            m.box(q.iron, (x, GRADE + .225, z), (.095, .116, .085))
    for i in range(4):
        y = GRADE + .40 + i * .178
        m.box(q.iron, (8.25, y, -3.918), (.88, .028, .039))
        m.box(q.zinc, (8.25, y + .078, -3.947), (.49, .034, .065))
    ring(m, q.cable, (8.23, .95, -2.91), "x", .261, .026)
    ring(m, q.cable, (8.19, .95, -2.91), "x", .263, .026)
    m.beam(q.iron, (8.23, 1.21, -2.91), (8.23, 1.05, -3.33), .039)


def build(m):
    q = materials(m)
    apron(m, q)
    bridge(m, q)
    service_access(m, q)
    sections = hull_sections()
    workboat_shell(m, q, sections)
    pilothouse(m, q)
    deck_gear(m, q)
    for z in SLING_STATIONS:
        for side in (-1, 1):
            hoist(m, q, side, z)
        sling(m, q, sections, z)
    staging(m, q)


