"""Oriole H3, a three-seat sightseeing helicopter for the Luma Bay waterfront."""
from functools import lru_cache
from math import atan2, cos, degrees, hypot, pi, radians, sin, tau

from PIL import ImageFont

from vehicles.geometry import Profile, add, cross, divisions, dot, lerp, mul, samples, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Oriole H3"
CATEGORY = "Вертолёты"
ROLE = "Прогулочный вертолёт"
SEATS = 3
MAIN_HUB = (0, 2.852, -.83)
TAIL_HUB = (.272, 1.815, 5.745)
SKID_X, SKID_R = 1.055, .061
DETAIL_VIEW = ((-1.96, 1.68, -2.36), (.15, 1.30, -1.58))
DOOR_FRONT, DOOR_REAR = (.795, .950), (2.312, 2.233)
GROUND_CONTACTS = [(side * SKID_X, 0, z) for side in (-1, 1) for z in (-1.71, .248)]

# The lower keel, the skids and the entry treads each have their own shapes.
# No full-width hull under the cabin or filled box between the tail spars.
COLLIDERS = [
    ((0, 1.19, -3.02), (.89, .985, .60), 0),
    ((0, 1.37, -2.38), (1.53, 1.343, .96), 0),
    ((0, 1.37, -1.28), (1.88, 1.64, 1.36), 0),
    ((0, 1.345, -.30), (1.32, 1.31, .62), 0),
    ((0, 1.37, .44), (.90, 1.01, 1.08), 0),
    ((0, 2.352, -.785), (.52, .23, .79), 0),
    ((0, 1.046, 2.01), (.135, .23, 1.70), 0),
    ((0, 1.358, 3.60), (.125, .22, 1.48), 0),
    ((0, 1.634, 5.035), (.14, .21, 1.39), 0),
    ((0, 1.835, 5.737), (.33, .29, .46), 0),
    ((0, 2.241, 5.80), (.14, .61, .38), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend((
        ((_side * SKID_X, SKID_R, -.73), (.109, 2 * SKID_R, 2.98), 0),
        ((_side * SKID_X, .154, -2.398), (.10, .152, .355), 0),
        ((_side * .993, .333, -.79), (.336, .072, .733), 0),
        ((_side * .452, 1.742, 4.69), (.87, .091, .318), 0),
    ))

# Height parameter, elevation, half breadth, half length and longitudinal centre.
# A wide belt and a rearward-moving crown form the panoramic bubble.
CABIN = Profile((
    (0., .451, .049, .20, -1.635),
    (.041, .483, .453, .92, -1.650),
    (.125, .584, .746, 1.46, -1.632),
    (.268, .795, .911, 1.74, -1.617),
    (.380, 1.010, .974, 1.826, -1.606),
    (.508, 1.272, 1.019, 1.831, -1.604),
    (.628, 1.568, 1.015, 1.724, -1.581),
    (.743, 1.849, .951, 1.550, -1.515),
    (.855, 2.133, .800, 1.271, -1.410),
    (.922, 2.271, .627, 1.003, -1.304),
    (.975, 2.368, .351, .592, -1.224),
    (1., 2.402, .062, .104, -1.187),
))
AIRFOIL = (
    (0, .002), (.020, .034), (.063, .056), (.136, .072), (.247, .077),
    (.419, .067), (.626, .046), (.820, .025), (.958, .011), (1, .003),
    (1, -.004), (.958, -.009), (.820, -.014), (.626, -.022), (.419, -.030),
    (.247, -.033), (.136, -.031), (.063, -.025), (.020, -.017),
)
UP = (0, 1, 0)
CABIN_ANGLES = divisions((-pi, -2.76, 0, 2.76, pi), .066)
LINER_FOOT = .232


def _materials(m):
    swatches = {
        "ochre": ("Oriole ochre enamel", "#d79a35", .32, .12),
        "gold": ("Warm yellow joint enamel", "#be8330", .43, .22),
        "teal": ("Deep tide enamel", "#11464d", .32, .12),
        "spar": ("Glaucous tail spar enamel", "#356970", .44, .26),
        "cream": ("Ivory pinstripe and markings", "#fff0c8", .49, .03),
        "steel": ("Machined aluminium", "#9ba7a7", .32, .78),
        "darksteel": ("Parkerized hardware", "#435558", .43, .64),
        "boot": ("Charcoal rubber and seals", "#233132", .83, .02),
        "floor": ("Moulded anti-slip flooring", "#454d48", .88, .04),
        "trim": ("Sandy interior lining", "#b3a68e", .79, .04),
        "saddle": ("Light oat seat cloth", "#d8c49c", .83, .0),
        "fabric": ("Lagoon woven bolster cloth", "#397982", .78, .0),
        "belt": ("Paprika restraint webbing", "#ad573a", .83, .01),
        "ceramic": ("Light ceramic exhaust shield", "#c2af93", .58, .25),
        "composite": ("Graphite rotor composite", "#293438", .45, .28),
        "dial": ("Instrument face enamel", "#122528", .29, .13),
        "sea": ("Attitude horizon sky", "#487d90", .54, .03, .25),
        "amber": ("Warm oxide horizon", "#a56b44", .57, .04, .13),
        "data": ("Cockpit display marks", "#c0e1c2", .42, .0, .50),
        "window": ("Curved marine-blue acrylic", "#718e9d", .089, .037, 0, .143),
        "red": ("Port and beacon ruby lens", "#b41f26", .21, .03, .72),
        "green": ("Starboard green lens", "#209950", .21, .03, .66),
        "white": ("Fluted landing light optic", "#ddebe7", .18, .10, .75),
    }
    return {key: m.mat(*values) for key, values in swatches.items()}


def _face(m, mat, points, outward, normals=None, uvs=None):
    if dot(cross(sub(points[1], points[0]), sub(points[2], points[0])), outward) < 0:
        points = points[::-1]
        normals = normals[::-1] if normals is not None else None
        uvs = uvs[::-1] if uvs is not None else None
    m._face(mat, points, uvs=uvs, normals=normals)


def _grid(m, mat, us, vs, vertex, uv=None):
    rows = [[(vertex(u, v), uv(u, v) if uv else None) for v in vs] for u in us]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(vs) - 1):
            corners = (a[i], b[i], b[i+1], a[i+1])
            vertices, coords = zip(*corners)
            points, normals = zip(*vertices)
            _face(m, mat, points, add(normals[0], normals[2]), normals, coords if uv else None)


@lru_cache(maxsize=16384)
def _body(a, h):
    y, width, length, z = CABIN(h)
    s, c = sin(a), cos(a)
    return width * s * (1 + .105 * c*c), y, z - length * c * (1 + .172 * s*s)


@lru_cache(maxsize=16384)
def _normal(a, h):
    around = sub(_body(a + .0003, h), _body(a - .0003, h))
    upright = sub(_body(a, h + .0003), _body(a, h - .0003))
    return unit(cross(upright, around))


def _shell(a, h, offset=0):
    return add(_body(a, h), mul(_normal(a, h), offset))


def _sill(a):
    return .321 + .103 * (1 - cos(a)) * .5 + .075 * sin(a)**2


def _eave(a):
    return .852 + .040 * cos(a) + .022 * sin(a)**2


def _belly_stripe(a):
    return .177 + .059 * (1 - cos(a)) * .5 + .017 * cos(2*a)


def _skin(m, mat, mapping, us, vs, offset=0, inside=False, uv=None):
    def vertex(u, v):
        a, h = mapping(u, v)
        n = _normal(a, h)
        return add(_body(a, h), mul(n, offset)), mul(n, -1 if inside else 1)
    _grid(m, mat, us, vs, vertex, uv)


def _band(m, mat, low, high, angles, offset=0, inside=False):
    _skin(m, mat, lambda a, v: (a, lerp(low(a), high(a), v)), angles,
          samples(0, 1, .125), offset, inside)


def _lettering(m, text, color):
    font = ImageFont.load_default(size=144)
    mat = m.mat("Painted " + text, color, .50)
    m.lettering[mat] = (text, font, font.getbbox(text), 5)
    return mat


def _coast_mark(m, p, side):
    # Two lines of operator lettering and a low sun over the headland.
    def decal(a0, a1, h0, h1, mat):
        def place(u, v):
            along = 1-u if side > 0 else u
            return side * lerp(a0, a1, along), lerp(h1, h0, v)
        _skin(m, mat, place, samples(0, 1, .065), (0, .5, 1), .004, uv=lambda u, v: (u, v))

    decal(.990, 1.762, .310, .381, _lettering(m, "LUMA BAY", "#16464a"))
    decal(1.025, 1.737, .270, .305, _lettering(m, "SCENIC FLIGHTS", "#16464a"))
    a0 = side * (.888 if side < 0 else 1.876)
    h0 = .335
    sun = [(a0 + .086*cos(t), h0 + .047*sin(t)) for t in samples(0, tau, tau/32)[:-1]]
    for (a0_, h0_), (a1, h1) in zip(sun, sun[1:] + sun[:1]):
        corners = (_shell(a0, h0, .004), _shell(a0_, h0_, .004), _shell(a1, h1, .004))
        _face(m, p["teal"], corners, _normal(a0, h0))
    for base in (.318, .338):
        points = [_shell(a0 + .079*t, base + .007 * sin(t*pi), .006)
                  for t in samples(-1, 1, .22)]
        tube(m, p["cream"], points, .00425, 6)


def _pane(side, start, end):
    def at(u, v):
        a = side * lerp(lerp(*start, v), lerp(*end, v), u)
        return a, lerp(_sill(a), _eave(a), v)
    return at


def _door_pins(side):
    at = _pane(side, DOOR_FRONT, DOOR_REAR)
    return [_shell(*at(0, v), .047) for v in (.18, .74)]


def _swing(side, label):
    low, high = _door_pins(side)
    # Approximate the convex glazing with short tangent boxes. A single
    # large box at the hinge would block the approach beside the open door.
    pane = _pane(side, DOOR_FRONT, DOOR_REAR)
    boxes = []
    for a, b in ((.02, .28), (.28, .72), (.72, .98)):
        center = _shell(*pane((a+b)*.5, .44))
        dx, _, dz = sub(_shell(*pane(b, .44)), _shell(*pane(a, .44)))
        boxes.append(len(COLLIDERS))
        COLLIDERS.append((center, (.08, .82, hypot(dx, dz)), degrees(atan2(dx, dz))))
    # The raked post lifts the free end of the door as it swings out.
    return dict(parts=["Door" + label], boxes=boxes,
                steps=[dict(pivot=low, axis=unit(sub(high, low)), angle=side*59)])


DOOR_OPENS = True
MOTION_SECONDS = {"door": .8}
MOTION = {"door": [_swing(-1, "Left"), _swing(1, "Right")]}


def _windows(m, p):
    angles = CABIN_ANGLES
    _band(m, p["teal"], lambda _: 0, _belly_stripe, angles)
    _band(m, p["cream"], _belly_stripe, lambda a: _belly_stripe(a) + .012, angles)
    _band(m, p["ochre"], lambda a: _belly_stripe(a) + .012, _sill, angles)
    _band(m, p["ochre"], _eave, lambda _: 1, angles)
    _band(m, p["trim"], lambda _: LINER_FOOT, _sill, angles, -.033, True)
    _band(m, p["trim"], _eave, lambda _: 1, angles, -.030, True)
    for h, direction, material in ((0, (0, -1, 0), "teal"), (1, UP, "ochre")):
        ring = [_body(a, h) for a in angles[:-1]]
        center = (0, CABIN(h)[0], CABIN(h)[3])
        for a, b in zip(ring, ring[1:] + ring[:1]):
            _face(m, p[material], (center, a, b), direction)
    lining = [_shell(a, 1, -.030) for a in angles[:-1]]
    inner_crown = (0, 2.372, -1.187)
    for a, b in zip(lining, lining[1:] + lining[:1]):
        _face(m, p["trim"], (inner_crown, a, b), (0, -1, 0))
    dome = (0, 2.358, -1.211)
    rounded_box(m, p["teal"], dome, (.172, .043, .246), .019)
    rounded_box(m, p["cream"], add(dome, (0, -.024, 0)), (.104, .012, .178), .005)

    for edge, mat, radius in ((_sill, "teal", .027), (_eave, "ochre", .024)):
        tube(m, p[mat], [_shell(a, edge(a), -.006) for a in angles[:-1]], radius, 10, closed=True)
    tube(m, p["teal"], [_shell(0, h, .006) for h in samples(_sill(0), _eave(0), .024)], .018, 10)

    for side, label in ((-1, "Left"), (1, "Right")):
        rear_post = (2.76, 2.76)
        uh, vh = samples(0, 1, .07), samples(0, 1, .067)
        fixed = m.part("Windscreen" + label, _shell(side * .42, .59))
        _skin(fixed, p["window"], _pane(side, (0., 0.), DOOR_FRONT), uh, vh)
        quarter = m.part("QuarterLight" + label, _shell(side * 2.49, .58))
        _skin(quarter, p["window"], _pane(side, DOOR_REAR, rear_post), uh, vh)
        aft_shell = _pane(side, rear_post, (pi, pi))
        _skin(m, p["ochre"], aft_shell, uh, vh)
        _skin(m, p["trim"], aft_shell, uh, vh, -.026, True)
        tube(m, p["teal"], [_shell(*aft_shell(0, v)) for v in vh], .021, 10)

        low_pin, high_pin = _door_pins(side)
        hinge_axis = unit(sub(high_pin, low_pin))
        door = m.part("Door" + label, mul(add(low_pin, high_pin), .5))
        at = _pane(side, DOOR_FRONT, DOOR_REAR)
        _skin(door, p["window"], at, uh, vh, -.0015)
        rim = [(t, 0) for t in uh[:-1]] + [(1, t) for t in vh[:-1]]
        rim += [(t, 1) for t in reversed(uh[1:])] + [(0, t) for t in reversed(vh[1:])]
        tube(door, p["boot"], [_shell(*at(u, v), .004) for u, v in rim], .029, 10, closed=True)
        for u in (0, 1):
            tube(door, p["ochre"], [_shell(*at(u, v), .018) for v in vh], .022, 10)
        for v, pin in ((.18, low_pin), (.74, high_pin)):
            m.beam(p["darksteel"], _shell(*at(-.015, v), .007), pin, .039, .030)
            door.beam(p["steel"], pin, _shell(*at(.019, v), .015), .029, .028)
            for d in (-.032, .032):
                collar = [add(pin, mul(hinge_axis, d-.011)), add(pin, mul(hinge_axis, d+.011))]
                tube(m, p["darksteel"], collar, .017, 12)
            knuckle = [add(pin, mul(hinge_axis, d)) for d in (-.023, .023)]
            tube(door, p["steel"], knuckle, .021, 14)

        grips = [_shell(*at(u, v), d) for u, v, d in ((.878, .20, .024), (.878, .20, .077),
                                                     (.976, .20, .077), (.976, .20, .024))]
        tube(door, p["steel"], grips, .013, 10)
        inner = [_shell(*at(u, .175), d) for u, d in ((.81, -.018), (.81, -.066), (.95, -.066), (.95, -.018))]
        tube(door, p["teal"], inner, .012, 8)
        _coast_mark(m, p, side)


def _loft(m, bands, rows, centers, cap):
    count = len(rows[0])
    normals = []
    for k, ring in enumerate(rows):
        before, after = rows[max(0, k-1)], rows[min(len(rows)-1, k+1)]
        row = []
        for j, point in enumerate(ring):
            tangent = sub(ring[(j+1) % count], ring[j-1])
            normal = unit(cross(tangent, sub(after[j], before[j])))
            row.append(mul(normal, -1) if dot(normal, sub(point, centers[k])) < 0 else normal)
        normals.append(row)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(count):
            n = (j+1) % count
            ns = (normals[k][j], normals[k][n], normals[k+1][n], normals[k+1][j])
            _face(m, bands[k][j], (a[j], a[n], b[n], b[j]), add(ns[0], ns[2]), ns)
    if cap is not None:
        for k, adjacent in ((0, 1), (-1, -2)):
            outward = unit(sub(centers[k], centers[adjacent]))
            for j in range(count):
                _face(m, cap, (centers[k], rows[k][j-1], rows[k][j]), outward)


def _panel(m, mat, origin, right, up, width, height, depth, corner=.17):
    """Beveled solid with rounded rectangular edges in the supplied plane."""
    axis = cross(right, up)
    outline = []
    radius = min(width, height) * corner
    for sx, sy, angle in ((1, 1, 0), (-1, 1, pi/2), (-1, -1, pi), (1, -1, 1.5*pi)):
        for a in samples(angle, angle + pi/2, pi/8):
            outline.append((sx*(width/2-radius) + radius*cos(a), sy*(height/2-radius) + radius*sin(a)))
    rows, centers = [], []
    for h, s in ((0, .94), (.25, 1), (.75, 1), (1, .94)):
        center = add(origin, mul(axis, depth * h))
        centers.append(center)
        rows.append([add(center, add(mul(right, x*s), mul(up, y*s))) for x, y in outline])
    _loft(m, [[mat]*len(outline)]*3, rows, centers, mat)


def _floor(m, p):
    lip = [_shell(a, LINER_FOOT, -.033) for a in CABIN_ANGLES[:-1]]
    footprint = [(x*.965, lerp(-1.61, z, .969)) for x, _, z in lip]
    m.prism(p["floor"], footprint, .705, .748)
    for i, a in enumerate(lip):
        j = (i+1) % len(lip)
        x, z = footprint[i]
        u, v = footprint[j]
        _face(m, p["boot"], (a, lip[j], (u, .748, v), (x, .748, z)), UP)
    for x, z, w, length in ((0, -2.34, .68, 1.02), (-.41, -1.185, .37, .69), (.41, -1.185, .37, .69)):
        rounded_box(m, p["boot"], (x, .756, z), (w, .019, length), .008)
        for j in range(7):
            m.box(p["floor"], (x, .766, z + length*(j/7-.435)), (w*.86, .004, .011))


def _seat(m, p, x, z, raise_by, pilot=False):
    w, y = (.496 if pilot else .427), .948 + raise_by
    front, back = z - .207, z + .185
    for hand in (-1, 1):
        mount = x + hand*w*.325
        rounded_box(m, p["darksteel"], (mount, .766, z), (.065, .038, .43), .013)
        tube(m, p["darksteel"], [(mount, .777, front+.04), (mount, y-.055, front+.071),
                                   (mount, y-.055, back-.041), (mount, .777, back-.012)], .017, 8)
    rounded_box(m, p["teal"], (x, y-.02, z), (w+.017, .080, .447), .032)
    rounded_box(m, p["saddle"], (x, y+.032, z-.018), (w*.79, .113, .412), .045)
    for hand in (-1, 1):
        ellipsoid(m, p["fabric"], (x + hand*w*.411, y+.047, z-.009), (.063, .066, .211), 18, 8)
    back_up = unit((0, 1, .225))
    axis = cross((-1, 0, 0), back_up)
    base = (x, y+.328, back+.061)
    _panel(m, p["teal"], base, (-1, 0, 0), back_up, w, .637, .095, .23)
    _panel(m, p["saddle"], add(base, mul(axis, .086)), (-1, 0, 0), back_up, .74*w, .580, .059, .24)
    for row in (-.117, .011, .139):
        seam = [add(add(base, mul(axis, .1452)), (u, back_up[1]*row, back_up[2]*row))
                for u in (-w*.285, w*.285)]
        tube(m, p["trim"], seam, .00165, 6)
    for hand in (-1, 1):
        ellipsoid(m, p["fabric"], (x+hand*w*.40, y+.34, back-.014), (.057, .272, .085), 16, 8)
    for dx in (-.093, .093):
        tube(m, p["steel"], [(x+dx, y+.573, back+.114), (x+dx, y+.706, back+.147)], .013, 8)
    rounded_box(m, p["fabric"], (x, y+.748, back+.132), (w*.61, .185, .149), .062)
    rounded_box(m, p["saddle"], (x, y+.744, back+.051), (w*.47, .123, .027), .012)

    for hand in (-1, 1):
        path = ((x+hand*.124, y+.575, back+.113), (x+hand*.127, y+.625, back+.026),
                (x+hand*.126, y+.557, back-.075), (x+hand*.091, y+.248, back-.139),
                (x+hand*.042, y+.104, z-.060))
        for a, b in zip(path, path[1:]):
            m.beam(p["belt"], a, b, .037, .008)
        a = (x+hand*w*.52, y+.035, back-.04)
        b = (x+hand*.027, y+.098, z-.066)
        m.beam(p["belt"], a, b, .036, .008)
    rounded_box(m, p["darksteel"], (x, y+.109, z-.064), (.108, .024, .061), .009)
    rounded_box(m, p["belt"], (x, y+.125, z-.067), (.043, .011, .032), .005)


def _instrument_console(m, p):
    right, up = (1, 0, 0), unit((0, 1, -.185))
    facing = cross(right, up)
    center = (0, 1.292, -2.638)

    def at(x, y, d):
        return add(center, add(mul(right, x), add(mul(up, y), mul(facing, d))))

    def panel(mat, x, y, w, h, depth, d):
        _panel(m, p[mat], at(x, y, d), right, up, w, h, depth)

    def flat(mat, points, depth):
        _face(m, p[mat], [at(x, y, depth) for x, y in points], facing)

    def label(text, x, y, w, h, depth=.050):
        mat = _lettering(m, text, "#dee6d1")
        points = tuple(at(x+w*u, y+h*v, depth) for u, v in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)))
        _face(m, mat, points, facing, uvs=((0, 1), (1, 1), (1, 0), (0, 0)))

    rounded_box(m, p["teal"], (0, .990, -2.828), (.229, .485, .263), .079)
    rounded_box(m, p["darksteel"], (0, .771, -2.824), (.271, .048, .294), .022)
    panel("teal", 0, .010, .856, .404, .139, -.148)
    panel("boot", 0, 0, .794, .342, .042, -.012)
    panel("dial", 0, 0, .744, .305, .008, .030)
    panel("darksteel", 0, .035, .296, .211, .011, .037)
    flat("sea", [(-.130, .035), (.130, .015), (.130, .119), (-.130, .119)], .050)
    flat("amber", [(-.130, -.049), (.130, -.049), (.130, .015), (-.130, .035)], .050)
    for y, w in ((.029, .146), (.054, .061), (.005, .068), (-.021, .051), (.080, .042)):
        flat("data", [(-w/2, y-.002), (w/2, y-.002), (w/2, y+.002), (-w/2, y+.002)], .052)
    flat("cream", [(-.021, .043), (0, .025), (.021, .043)], .053)
    label("075", .092, .099, .040, .023, .054)
    label("1240", -.091, .096, .046, .022, .054)
    for x, y, r, value, title in ((-.254, .049, .074, 1.45, "IAS"), (.255, .048, .073, .60, "RPM"),
                                    (.254, -.091, .045, 2.84, "FUEL")):
        tube(m, p["steel"], [at(x, y, .040), at(x, y, .059)], r, 30)
        tube(m, p["dial"], [at(x, y, .059), at(x, y, .062)], r*.91, 28)
        for i in range(13):
            angle = radians(220 - 260*i/12)
            q = (cos(angle), sin(angle))
            a = at(x+r*.86*q[0], y+r*.86*q[1], .064)
            b = at(x+r*(.66 if i%3 == 0 else .76)*q[0], y+r*(.66 if i%3 == 0 else .76)*q[1], .064)
            tube(m, p["amber" if i >= 11 else "cream"], [a, b], .00175, 5)
        flat("belt", [(x-.008, y-.005), (x+r*.75*cos(value), y+r*.75*sin(value)), (x+.007, y+.006)], .067)
        tube(m, p["darksteel"], [at(x, y, .066), at(x, y, .071)], .006, 10)
        label(title, x, y-r*.47, r*.86, r*.28, .066)
    for i, title in enumerate(("NAV", "COM", "LAND", "TRIM", "AUX")):
        x = -.225 + .080*i
        panel("boot", x, -.095, .049, .033, .010, .041)
        tube(m, p["steel"], [at(x, -.093, .052), at(x, -.086, .070)], .005, 8)
        label(title, x, -.131, .053, .013)

    for x in (-.162, .162):
        a, b = (x, .776, -2.633), (x, .909, -2.711)
        tube(m, p["steel"], [a, b], .018, 10)
        up = unit((0, .78, -.55))
        _panel(m, p["darksteel"], b, right, up, .186, .097, .019)
        for y in (-.024, 0, .024):
            start = add(add(b, mul(up, y)), (-.065, .012, .015))
            tube(m, p["boot"], [start, add(start, (.130, 0, 0))], .004, 7)
    rounded_box(m, p["boot"], (0, .800, -2.073), (.106, .105, .124), .037)
    tube(m, p["darksteel"], [(0, .821, -2.063), (0, 1.048, -2.157), (0, 1.139, -2.135)], .021, 13)
    tube(m, p["boot"], [(0, 1.122, -2.137), (0, 1.259, -2.108)], .035, 13)
    rounded_box(m, p["belt"], (.006, 1.266, -2.106), (.030, .018, .022), .007)
    tube(m, p["darksteel"], [(-.303, .817, -1.677), (-.347, 1.058, -1.823), (-.347, 1.115, -2.046)], .019, 12)
    tube(m, p["boot"], [(-.347, 1.089, -1.962), (-.347, 1.124, -2.118)], .030, 12)
    for z in (-2.016, -2.043, -2.069):
        y = lerp(1.089, 1.124, (z+1.962)/-.156)
        tube(m, p["darksteel"], [(-.347, y, z), (-.347, y+.0018, z-.008)], .031, 12)


def _skids(m, p):
    rail = Profile(((-2.828, .306), (-2.765, .258), (-2.624, .173), (-2.465, .097),
                    (-2.234, SKID_R), (.752, SKID_R), (.932, .073), (1.086, .104)))
    rail_knots = divisions(rail.z, .095)
    rail_points = [(SKID_X, rail(z)[0], z) for z in rail_knots]
    mesh = m.part("SkidRight", (SKID_X, 0, 0))
    tube(mesh, p["teal"], rail_points, SKID_R, 20)
    toes = unit(sub(rail_points[1], rail_points[0]))
    tube(mesh, p["steel"], [add(rail_points[0], mul(toes, s)) for s in (-.015, .048)], .068, 20)
    rounded_box(mesh, p["darksteel"], (SKID_X, .035, -.779), (.069, .067, 2.61), .012)
    m.instance("SkidLeft", "SkidRight", (-SKID_X, 0, 0))

    arch = Profile(((-SKID_X, .075), (-.938, .205), (-.755, .423), (-.536, .518),
                    (0, .564), (.536, .518), (.755, .423), (.938, .205), (SKID_X, .075)))
    for z in (-1.983, .176):
        path = [(x, arch(x)[0], z + .032*(x/SKID_X)**2) for x in divisions(arch.z, .086)]
        tube(m, p["darksteel"], path, .052, 16)
        for side in (-1, 1):
            rounded_box(m, p["steel"], (side*SKID_X, .111, z+.029), (.174, .119, .206), .035)
            rounded_box(m, p["teal"], (side*.488, .545, z), (.218, .147, .314), .029)
            for dz in (-.086, .086):
                m.cyl(p["steel"], (side*(SKID_X-.049), .162, z+.030+dz), .017, .022, 8)
    for side in (-1, 1):
        x = side*.993
        rounded_box(m, p["steel"], (x, .333, -.79), (.336, .072, .733), .032)
        rounded_box(m, p["boot"], (x, .370, -.79), (.288, .012, .654), .006)
        for i in range(11):
            m.box(p["darksteel"], (x, .379, -.79 + .052*(i-5)), (.242, .007, .014))
        for z in (-1.058, -.522):
            tube(m, p["steel"], [(side*1.025, .102, z), (side*.988, .224, z), (side*.905, .317, z)], .026, 12)
            tube(m, p["darksteel"], [(side*.891, .322, z), (side*.680, .395, z),
                                       (side*.424, .553, z)], .024, 12)
            rounded_box(m, p["teal"], (side*.422, .548, z), (.152, .061, .148), .025)


def _roof_height(x, z):
    """Invert the upper shell in plan so the mast pedestal meets the roof skin."""
    low, high = .75, 1.
    for _ in range(18):
        h = (low+high)*.5
        _, width, length, center = CABIN(h)
        chord = (center-z)/length
        if abs(chord) > 1:
            high = h
            continue
        before, after = -1., 1.
        for _ in range(14):
            c = (before+after)*.5
            if c*(1+.172*(1-c*c)) < chord:
                before = c
            else:
                after = c
        c = (before+after)*.5
        half = width * (1-c*c)**.5 * (1+.105*c*c)
        if abs(x) > half:
            high = h
        else:
            low = h
    return CABIN(low)[0]


def _mast_pedestal(m, p):
    angles = samples(0, tau, tau/32)[:-1]
    rows, centers = [], []
    stations = ((-.999, .464, .762, 0.), (-.987, .452, .740, .058),
                (-.961, .420, .688, .297), (-.895, .338, .541, .687),
                (-.837, .252, .324, .958), (-.830, .196, .180, 1.))
    for z, width, length, rise in stations:
        xz = [(width*sin(a), z+length*cos(a)) for a in angles]
        row = [(x, lerp(_roof_height(x, d)-.004, 2.507, rise), d) for x, d in xz]
        rows.append(row)
        centers.append((0, sum(y for _, y, _ in row)/len(row), z))
    bands = [[p["gold" if i == 0 else "ochre"]]*len(angles) for i in range(len(rows)-1)]
    _loft(m, bands, rows, centers, None)
    for a, b in zip(rows[-1], rows[-1][1:] + rows[-1][:1]):
        _face(m, p["ochre"], (centers[-1], a, b), UP)
    for i in range(0, len(angles), 4):
        x, y, z = rows[1][i]
        m.cyl(p["gold"], (x*.987, y+.005, z), .011, .010, 10)


def _cowl(m, p, color, profile, seam_at):
    angles = samples(0, tau, tau/36)[:-1]

    def ring(z, gap=0):
        y, w, h = profile(z)
        return [((w+gap)*cos(t), y+(h+gap)*sin(t), z) for t in angles]

    zs = divisions(profile.z + [seam_at], .09)
    rows = [ring(z) for z in zs]
    centers = [(0, profile(z)[0], z) for z in zs]
    _loft(m, [[p[color]]*len(angles)]*(len(rows)-1), rows, centers, p[color])
    tube(m, p["gold" if color == "ochre" else "boot"], ring(seam_at, .003), .008, 8, closed=True)


def _engine_and_mast(m, p):
    rounded_box(m, p["darksteel"], (0, 1.402, .569), (.856, .751, .881), .141)
    hood = Profile(((.038, 1.906, .259, .079), (.152, 1.899, .453, .146),
                    (.393, 1.862, .555, .202), (.745, 1.808, .530, .209),
                    (.959, 1.735, .437, .173), (1.092, 1.690, .311, .108)))
    lower = Profile(((.121, .988, .331, .160), (.287, .953, .478, .193),
                     (.563, .961, .544, .197), (.859, 1.008, .444, .158), (1.059, 1.084, .294, .105)))
    _cowl(m, p, "ochre", hood, .757)
    _cowl(m, p, "teal", lower, .716)
    housing_z = .840
    y, _, h = hood(housing_z)
    ellipsoid(m, p["darksteel"], (0, y+h+.013, housing_z), (.081, .034, .081), 18, 8)
    ellipsoid(m, p["red"], (0, y+h+.044, housing_z), (.062, .046, .062), 20, 10)
    rounded_box(m, p["gold"], (0, 1.392, .871), (.878, .660, .251), .080)
    for side in (-1, 1):
        x = side*.47
        rounded_box(m, p["boot"], (side*.432, 1.484, .438), (.114, .352, .668), .036)
        tube(m, p["darksteel"], [(x, 1.582, .131), (x, 1.582, .664)], .104, 16)
        for z in (.164, .212, .260, .308, .356, .404, .452, .500, .548, .596):
            tube(m, p["steel"], [(x, 1.577, z-.008), (x, 1.577, z+.008)], .110, 16)
        for y in (1.373, 1.429):
            tube(m, p["ceramic"], [(side*.533, y, .147), (side*.552, y, .262), (side*.562, y, .540),
                                    (side*.481, y, .711)], .019, 12)
        inlet = (side*.40, 1.371, .622)
        outlet = (side*.514, 1.353, 1.045)
        pipe = [inlet, (side*.488, 1.348, .751), (side*.514, 1.353, .961), outlet]
        tube(m, p["darksteel"], pipe[:-1], .075, 18)
        _exhaust(m, p, pipe[-2], outlet)
        for z in (.151, .271, .391, .511, .631):
            m.beam(p["gold"], (side*.489, 1.273, z), (side*.583, 1.682, z+.05), .017, .029)
        tank = (side*.344, 1.176, .758)
        tube(m, p["ceramic"], [(tank[0], tank[1], .373), tank], .111, 18)
        for z in (.44, .673):
            tube(m, p["darksteel"], [(tank[0], tank[1], z-.018), (tank[0], tank[1], z+.018)], .114, 18)

    x, y, z = MAIN_HUB
    _mast_pedestal(m, p)
    m.cyl(p["teal"], (x, 2.522, z), .225, .121, 24, .179)
    m.cyl(p["darksteel"], (x, 2.614, z), .146, .132, 24)
    m.cyl(p["steel"], (x, 2.684, z), .165, .042, 24, .132)
    m.cyl(p["darksteel"], (x, 2.761, z), .065, .175, 20)
    for hand in (-1, 1):
        tube(m, p["steel"], [(hand*.205, 2.432, z+.105), (hand*.143, 2.674, z+.015)], .017, 12)
        ellipsoid(m, p["darksteel"], (hand*.143, 2.674, z+.015), (.029, .029, .029), 12, 6)


def _exhaust(m, p, rear, front):
    angles = samples(0, tau, tau/28)[:-1]
    rings = [(rear, .075), (add(front, (0, 0, -.010)), .075), (front, .068),
             (front, .052), (add(front, (0, 0, -.053)), .052)]
    rows = [[add(center, (r*cos(a), r*sin(a), 0)) for a in angles] for center, r in rings]
    materials = ("darksteel", "steel", "steel", "boot")
    for k, mat in enumerate(materials):
        for i in range(len(angles)):
            j = (i+1) % len(angles)
            a = (angles[i] + (angles[j] or tau))*.5
            normals = ((cos(a), sin(a), 0), (cos(a), sin(a), 1), (0, 0, 1), (-cos(a), -sin(a), 0))
            _face(m, p[mat], (rows[k][i], rows[k][j], rows[k+1][j], rows[k+1][i]), normals[k])
    m._face(p["boot"], rows[-1])


def _foil(m, p, origin, span, chord, lift, stations, leading=None):
    rows, centers, bands = [], [], []
    for s, w, shift, bend, pitch, mat in stations:
        c, t = cos(radians(pitch)), sin(radians(pitch))
        center = add(origin, add(mul(span, s), add(mul(chord, shift), mul(lift, bend))))
        ring = []
        for u, v in AIRFOIL:
            x, y = w*(u-.31), w*v
            ring.append(add(center, add(mul(chord, x*c-y*t), mul(lift, y*c+x*t))))
        rows.append(ring)
        centers.append(center)
        bands.append([p[leading if leading and mat == "composite" and max(u, AIRFOIL[(j+1) % len(AIRFOIL)][0]) < .145 else mat]
                      for j, (u, _) in enumerate(AIRFOIL)])
    _loft(m, bands, rows, centers, p[stations[-1][-1]])


def _rotor(m, p):
    rotor = m.part("MainRotor", MAIN_HUB)
    x, y, z = MAIN_HUB
    yaw = 21
    c, s = cos(radians(yaw)), sin(radians(yaw))
    radial = (c, 0, -s)
    axis = cross(radial, UP)
    rounded_box(rotor, p["darksteel"], MAIN_HUB, (.68, .156, .217), .044, yaw)
    hinge_from, hinge_to = [add(MAIN_HUB, mul(axis, d)) for d in (-.129, .129)]
    tube(rotor, p["steel"], [hinge_from, hinge_to], .061, 22)
    for d in (-.152, .152):
        a, b = [add(MAIN_HUB, mul(axis, d+h)) for h in (-.018, .018)]
        tube(rotor, p["gold"], [a, b], .049, 10)
    rotor.cyl(p["steel"], (x, y-.123, z), .105, .052, 23)
    rotor.cyl(p["gold"], (x, y+.088, z), .095, .038, 18, .064)
    for side in (-1, 1):
        span, chord = mul(radial, side), mul(axis, side)
        root = add(MAIN_HUB, mul(span, .465))
        rounded_box(rotor, p["steel"], root, (.421, .125, .246), .027, yaw)
        for s in (.420, .546):
            bolt = add(add(MAIN_HUB, mul(span, s)), (0, .076, 0))
            rotor.cyl(p["darksteel"], bolt, .028, .031, 10)
        ball = add(add(MAIN_HUB, mul(span, .241)), mul(chord, -.107))
        foot = add(add(ball, mul(span, -.102)), (0, -.178, .026))
        tube(rotor, p["steel"], [ball, foot], .013, 10)
        for pos in (ball, foot):
            ellipsoid(rotor, p["darksteel"], pos, (.023, .023, .023), 12, 6)
        _foil(rotor, p, MAIN_HUB, span, chord, UP, (
            (.543, .220, 0., -.012, 7, "steel"), (.707, .279, 0., -.010, 9, "composite"),
            (1.088, .304, 0., -.018, 8, "composite"), (2.34, .299, -.007, -.035, 6, "composite"),
            (3.918, .281, -.012, -.063, 5, "composite"), (4.414, .270, -.010, -.084, 4, "cream"),
            (4.525, .268, -.008, -.090, 4, "ochre"), (4.656, .265, -.005, -.096, 4, "composite"),
            (4.752, .262, 0., -.101, 4, "ochre"), (4.939, .244, .018, -.110, 4, "ochre"),
            (4.988, .199, .036, -.111, 4, "gold"), (5.000, .148, .043, -.110, 4, "gold"),
        ), "darksteel")


def _tail(m, p):
    # The upper two chords and the lower keel form a true triangular space frame.
    stations = ((.878, .405, 1.641, .879), (1.958, .342, 1.684, 1.013),
                (2.943, .290, 1.729, 1.203), (3.908, .227, 1.775, 1.395),
                (4.836, .161, 1.819, 1.570), (5.718, .083, 1.859, 1.733))
    rings = [((-x, upper, z), (x, upper, z), (0, lower, z)) for z, x, upper, lower in stations]
    for j in range(3):
        tube(m, p["ochre" if j < 2 else "spar"], [row[j] for row in rings], .040, 14)
    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in (0, 1):
            diagonal = (a[j], b[2]) if k % 2 == 0 else (a[2], b[j])
            tube(m, p["spar"], list(diagonal), .028, 12)
        tube(m, p["spar"], [a[k % 2], b[(k+1) % 2]], .025, 10)
    for a, b, c in rings:
        tube(m, p["gold"], [a, b, c], .026, 12, closed=True)
        for x, y, z in (a, b, c):
            tube(m, p["darksteel"], [(x, y, z-.047), (x, y, z+.047)], .045, 14)
            if x:
                side = -1 if x < 0 else 1
                tube(m, p["steel"], [(x, y, z), (x+side*.052, y, z)], .018, 9)
    route = [(0, y-.035, z) for z, _, y, _ in stations]
    tube(m, p["darksteel"], route, .027, 14)
    for x in (-.036, .036):
        tube(m, p["steel"], [(x, lower+.066, z) for z, _, _, lower in stations], .009, 7)

    origin = (0, 1.804, 4.673)
    for side in (-1, 1):
        _foil(m, p, origin, (side, 0, 0), (0, 0, 1), UP, (
            (.029, .486, 0, 0, 0, "teal"), (.282, .464, .023, .014, -2, "teal"),
            (.702, .351, .065, .055, -3, "cream"), (.750, .333, .082, .062, -3, "ochre"),
            (.883, .275, .113, .083, -3, "ochre"), (.926, .194, .140, .091, -2, "ochre"),
        ))
        mount = (side*.884, 1.894, 4.701)
        ellipsoid(m, p["steel"], mount, (.081, .047, .084), 16, 8)
        ellipsoid(m, p["red" if side < 0 else "green"], add(mount, (side*.025, .020, -.019)),
                  (.063, .040, .056), 20, 10)

    _foil(m, p, (0, 1.720, 5.614), UP, (0, 0, 1), (1, 0, 0), (
        (0., .615, .023, 0., 0, "gold"), (.151, .722, .008, 0., 0, "ochre"),
        (.319, .800, .010, 0., 0, "ochre"), (.752, .689, .113, 0., 0, "cream"),
        (.790, .661, .124, 0., 0, "teal"), (.966, .506, .190, 0., 0, "teal"),
        (1.004, .433, .217, 0., 0, "teal"),
    ))
    tail_id = _lettering(m, "LB-73H", "#23454a")
    for side in (-1, 1):
        # A flush nameplate carries the local registration ahead of the tail rotor axis.
        at = (side*.055, 2.22, 5.708)
        right = (0, 0, -side)
        _panel(m, p["ochre"], at, right, UP, .661, .194, .017, .13)
        corners = [add(at, (side*.018, dy*.126, -side*dz*.568))
                   for dz, dy in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))]
        _face(m, tail_id, corners, (side, 0, 0), uvs=((0, 1), (1, 1), (1, 0), (0, 0)))

    tube(m, p["darksteel"], [(0, 1.638, 5.42), (0, 1.174, 5.73), (0, 1.067, 5.88),
                            (0, 1.149, 5.954)], .026, 14)
    ellipsoid(m, p["teal"], (0, 1.107, 5.849), (.083, .051, .114), 18, 8)
    ellipsoid(m, p["teal"], (0, 1.804, 6.038), (.105, .077, .141), 18, 8)
    ellipsoid(m, p["white"], (0, 1.807, 6.145), (.062, .054, .064), 18, 8)

    x, y, z = TAIL_HUB
    tube(m, p["darksteel"], [(-.146, y, z), (x-.026, y, z)], .125, 22)
    tube(m, p["steel"], [(x-.075, y, z), (x+.023, y, z)], .093, 22)
    tail = m.part("TailRotor", TAIL_HUB)
    tube(tail, p["steel"], [(x-.026, y, z), (x+.100, y, z)], .081, 22)
    ellipsoid(tail, p["gold"], (x+.103, y, z), (.040, .064, .064), 20, 10)
    radial = unit((0, .852, .517))
    for side in (-1, 1):
        span = mul(radial, side)
        center = add(TAIL_HUB, (.058, 0, 0))
        chord = cross(span, (1, 0, 0))
        tube(tail, p["darksteel"], [add(center, mul(span, s)) for s in (.055, .251)], .044, 13)
        _foil(tail, p, center, span, chord, (1, 0, 0), (
            (.186, .112, 0, 0, 9, "steel"), (.262, .155, 0, .005, 10, "composite"),
            (.551, .146, -.006, .008, 7, "cream"), (.615, .143, -.003, .011, 7, "ochre"),
            (.696, .135, .001, .013, 6, "ochre"), (.730, .091, .013, .014, 5, "ochre"),
        ), "darksteel")
        add_link = add(center, (.034, 0, -.045))
        tube(tail, p["gold"], [add_link, add(add_link, mul(span, .182))], .009, 9)


def _nose_lamps(m, p):
    for side in (-1, 1):
        a, h = side*.258, .284
        center = _shell(a, h, .009)
        axis = unit((side*.104, -.224, -.969))
        right = unit(cross(UP, axis))
        up = cross(axis, right)
        _panel(m, p["teal"], center, right, up, .230, .144, .049, .22)
        _panel(m, p["steel"], add(center, mul(axis, .046)), right, up, .187, .111, .012, .22)
        for t in (-.047, 0, .047):
            at = add(add(center, mul(right, t)), mul(axis, .057))
            tube(m, p["white"], [at, add(at, mul(axis, .013))], .029, 16)


def build(m):
    p = _materials(m)
    _windows(m, p)
    _floor(m, p)
    _seat(m, p, 0, -1.891, 0, True)
    for x in (-.433, .433):
        _seat(m, p, x, -.716, .072)
    _instrument_console(m, p)
    _skids(m, p)
    _engine_and_mast(m, p)
    _rotor(m, p)
    _tail(m, p)
    _nose_lamps(m, p)
