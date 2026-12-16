"""Pacific. A right-hand signal standard with a detachable second lane span.

The foundation is the origin. Drivers approach from -Z, with the pole to their
right. The two overhead faces are 3.40 m apart on a Northspan avenue.
"""
from math import cos, pi, sin, tau


TITLE = "Автомобильный светофор Pacific"
CATEGORY = "Дорога и парковка"

SIDE_Y = 3.24
SIDE_SCALE = .82
OUTER_X = 2.70
INNER_X = 6.10
SOCKET = 3.17
# As on the boulevard lantern, leave the space above traffic clear for the
# chase camera and for picking vehicles underneath the overhead fittings.
COLLIDERS = [
    ((0, .036, 0), (.50, .072, .50), 0),
    ((0, .23, 0), (.353, .32, .353), 0),
    ((0, 1.49, 0), (.264, 2.20, .264), 0),
    ((0, 4.60, 0), (.217, 4.02, .217), 0),
    ((0, SIDE_Y, -.344), (.562, 1.234, .269), 0),
]


def _palette(m):
    return {
        "post": m.mat("Pacific hot dip zinc", "#98a6a4", .51, .55),
        "alloy": m.mat("Pacific saddle castings", "#637579", .54, .49),
        "steel": m.mat("Pacific stainless hardware", "#c3cac1", .38, .68),
        "paint": m.mat("Pacific marigold housings", "#d89430", .42, .24),
        "edge": m.mat("Pacific reflective perimeter", "#ffd459", .42, emission=.26),
        "enamel": m.mat("Pacific dark sea green enamel", "#304041", .44, .23),
        "shade": m.mat("Pacific anti-glare lining", "#151d20", .83),
        "red": m.mat("Pacific red", "#ff251c", .29, emission=.96),
        "amber": m.mat("Pacific amber", "#573818", .33),
        "green": m.mat("Pacific green", "#0f4138", .33),
    }


def _rounded(w, h, r):
    points = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(4):
            angle = pi * (i + j / 3) * .5
            points.append((sx * (w * .5 - r) + r * cos(angle),
                           sy * (h * .5 - r) + r * sin(angle)))
    return points


def _cap(m, mat, points):
    for j in range(2, len(points)):
        m.tri(mat, points[0], points[j - 1], points[j])


def _sweep(m, sections):
    """Consecutive XY or YZ rings, viewed from the back or the tip."""
    last = None
    for mat, ring in sections:
        if last is None:
            _cap(m, mat, ring[::-1])
        else:
            for i, p in enumerate(last):
                m.quad(mat, last[i - 1], p, ring[i], ring[i - 1])
        last = ring
    _cap(m, mat, last)


def _standard(m, p):
    zinc, alloy, steel = p["post"], p["alloy"], p["steel"]
    m.prism(alloy, _rounded(.50, .50, .063), 0, .042)
    m.prism(zinc, _rounded(.492, .492, .06), .042, .072)
    for x in (-.177, .177):
        for z in (-.177, .177):
            m.cyl(alloy, (x, .078, z), .041, .012, 12)
            m.cyl(steel, (x, .102, z), .033, .036, 6)
            m.cyl(zinc, (x, .128, z), .018, .016, 10, .016)
    # Flared cast boot and an overlapping swaged joint below the mast head.
    stations = [(0.072, .198), (.102, .198), (.122, .192), (.199, .16),
                (.348, .16), (.381, .145), (.40, .145), (.414, .135)]
    for (a, r), (b, s) in zip(stations, stations[1:]):
        m.cyl(alloy, (0, (a + b) * .5, 0), r, b - a, 16, s)
    m.cyl(zinc, (0, 3.49, 0), .135, 6.16, 20, .089)
    m.cyl(steel, (0, .427, 0), .141, .025, 20)
    m.cyl(alloy, (0, 6.555, 0), .110, .048, 16)
    m.cyl(zinc, (0, 6.60, 0), .109, .042, 16, .075)
    # Access cover with raised lip, hex bolts, vents and a small asset tag.
    for mat, w, h, z in ((p["shade"], .173, .362, -.141), (alloy, .153, .339, -.152)):
        m.profile(mat, [(x, y + .801) for x, y in _rounded(w, h, .060)], z, -.089)
    for y in (.675, .927):
        m.profile(steel, [(.012 * cos(i * tau / 6), y + .012 * sin(i * tau / 6))
                          for i in range(6)], -.16, -.151)
    for i in range(3):
        m.box(p["shade"], (0, .778 + .023 * i, -.154), (.093, .011, .005))
    m.box(p["enamel"], (0, 1.356, -.126), (.146, .092, .049))
    m.box(p["edge"], (0, 1.379, -.151), (.126, .017, .003))
    m.sign("LB  PACIFIC", (0, 1.339, -.152), .128, .031)
    # Bolted split flange joins the cantilever to the vertical tapered tube.
    for y in (5.804, 6.152):
        m.cyl(alloy, (0, y, 0), .126, .108, 16)
    m.box(alloy, (.122, 5.978, 0), (.126, .492, .254))
    m.box(steel, (.20, 5.978, 0), (.032, .468, .294))
    m.box(alloy, (.234, 5.978, 0), (.039, .468, .294))
    for z in (-.096, .096):
        m.profile(alloy, [(.248, 5.756), (.721, 5.922), (.248, 6.002)], z - .012, z + .012)
        for y in (5.796, 6.16):
            m.box(steel, (.271, y, z), (.045, .046, .046))


def _height(x):
    return 5.98 + x * .044


def _arm(m, p, steps):
    circle = [(cos(i * tau / 14), sin(i * tau / 14)) for i in range(14)]
    _sweep(m, [(p[mat], [(x, _height(x) + r * u, r * v) for u, v in circle])
               for mat, x, r in steps])


def _visor(m, p, point):
    # Open lower sector and swept cheeks keep the face visible from the stop
    # line. The narrow rolled lip catches a sliver of light against the lining.
    previous = None
    for i in range(17):
        angle = pi * (-.16 + 1.32 * i / 16)
        co, si = cos(angle), sin(angle)
        tip = -.178 - .274 * ((si + .49) / 1.49) ** .68
        section = [point(r * co, r * si, z)
                   for r, z in ((.167, -.148), (.167, tip + .004),
                                (.172, tip), (.178, tip + .008), (.174, -.148))]
        if previous is None:
            _cap(m, p["enamel"], section)
        else:
            for k, key in enumerate(("shade", "enamel", "enamel", "enamel", "enamel")):
                j = (k + 1) % len(section)
                m.quad(p[key], previous[k], section[k], section[j], previous[j])
        previous = section
    _cap(m, p["enamel"], previous[::-1])


def _cell(m, p, point, color, size):
    # The cast pocket narrows towards the rear, with a gasket behind the door.
    _sweep(m, [(p[key], [point(x, y, z) for x, y in _rounded(w, h, r)])
               for key, z, w, h, r in (
                   ("enamel", -.160, .383, .389, .049),
                   ("enamel", -.147, .405, .406, .055),
                   ("shade", -.119, .403, .404, .052),
                   ("paint", -.111, .407, .406, .054),
                   ("paint", .089, .391, .38, .062),
                   ("paint", .127, .331, .32, .075))])
    # Convex optical window, retaining ring and recessed rubber seat.
    circle = [(cos(i * tau / 24), sin(i * tau / 24)) for i in range(24)]
    _sweep(m, [(p[key], [point(r * x, r * y, z) for x, y in circle])
               for key, r, z in ((color, .071, -.203), (color, .127, -.195),
                                 (color, .156, -.178), ("shade", .160, -.183),
                                 ("enamel", .167, -.183), ("shade", .179, -.168),
                                 ("shade", .179, -.154))])
    _visor(m, p, point)
    for y in (-.112, .112):
        m.cyl(p["enamel"], point(-.205, y, -.12), .016 * size, .091 * size, 8)
        m.box(p["steel"], point(.205, y, -.119), (.014 * size, .039 * size, .081 * size))
        m.box(p["paint"], point(0, y, .13), (.27 * size, .017 * size, .014 * size))


def _head(m, p, x, y, size=1.0):
    def at(u, v, w):
        return x + size * u, y + size * v, -.341 + size * w

    # Reflective golden border inset into a continuous, dark backplate.
    _sweep(m, [(p[key], [at(u, v, w) for u, v in _rounded(width, height, radius)])
               for key, width, height, radius, w in (
                   ("shade", .568, 1.384, .067, .016),
                   ("edge", .578, 1.394, .069, .012),
                   ("edge", .658, 1.474, .098, .012),
                   ("enamel", .681, 1.497, .108, .018),
                   ("enamel", .686, 1.502, .110, .034),
                   ("enamel", .674, 1.49, .106, .048))])
    for color, offset in (("red", .417), ("amber", 0), ("green", -.417)):
        def place(u, v, w):
            return at(u, offset + v, w)
        _cell(m, p, place, color, size)
    # An adjustable rear rail couples the three sections and carries the wiring.
    m.cyl(p["alloy"], (x, y, -.158), .033, 1.19 * size, 10)
    for side in (-1, 1):
        level = y + side * .49 * size
        m.box(p["alloy"], (x, level, -.224), (.142 * size, .065, .151))
        m.cyl(p["steel"], (x, level, -.158), .046, .084, 10)
        if x == 0:
            m.cyl(p["steel"], (x, level, 0), .128, .069, 16)
            m.box(p["alloy"], (x, level, -.116), (.086, .088, .102))
    if x > 0:
        m.box(p["alloy"], (x, y, -.093), (.139, .203, .163))
        for side in (-1, 1):
            m.box(p["steel"], (x + .057 * side, y, .00), (.028, .223, .207))


def build(m):
    p = _palette(m)
    _standard(m, p)
    _arm(m, p, [("post", .245, .132), ("post", 3.042, .094), ("alloy", 3.042, .106),
                ("alloy", 3.124, .106), ("steel", 3.124, .108), ("steel", SOCKET, .108)])
    _head(m, p, 0, SIDE_Y, SIDE_SCALE)
    _head(m, p, OUTER_X, _height(OUTER_X))


def build_extension(m):
    p = _palette(m)
    _arm(m, p, [("alloy", SOCKET, .108), ("alloy", 3.211, .108),
                ("post", 3.211, .091), ("post", 6.436, .062),
                ("alloy", 6.436, .071), ("alloy", 6.493, .071), ("steel", 6.51, .055)])
    _head(m, p, INNER_X, _height(INNER_X))
