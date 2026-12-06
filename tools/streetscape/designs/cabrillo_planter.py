"""Cabrillo. A pressed-steel trough with a mature blue agave and echeveria offsets."""
from math import cos, hypot, pi, sin, tau
from random import Random


TITLE = "Уличное кашпо Cabrillo"
CATEGORY = "Ограждения и озеленение"

# Two inscribed boxes at each height follow the rounded, tapering trough.
# The lip and individual shoes stop at their physical edges. The planting
# has no collision, including the empty air between the rim and the soil.
COLLIDERS = []
for _lo, _hi, _x, _z in ((.070, .275, .755, .341), (.275, .493, .775, .357)):
    _y = (_lo + _hi) * .5
    COLLIDERS.extend([
        ((0, _y, 0), (2 * (_x - .087), _hi - _lo, 2 * _z), 0),
        ((0, _y, 0), (2 * _x, _hi - _lo, 2 * (_z - .087)), 0),
    ])
for _side in (-1, 1):
    COLLIDERS.extend([
        ((0, .522, _side * .379), (1.370, .058, .015), 0),
        ((_side * .787, .522, 0), (.012, .058, .550), 0),
    ])
    for _end in (-1, 1):
        COLLIDERS.append(((_end * .599, .035, _side * .252), (.128, .070, .080), 0))


CORNER_STEPS = 4
PLANT_X, PLANT_Z = -.191, .018


def _rim(inset, y):
    x, z = .819 - inset, .410 - inset
    r = .134 - .56 * inset
    points = []
    for k, (cx, cz) in enumerate(((x-r, -z+r), (x-r, z-r), (-x+r, z-r), (-x+r, -z+r))):
        for s in range(CORNER_STEPS + 1):
            angle = (k - 1 + s / CORNER_STEPS) * pi / 2
            points.append((cx + r * cos(angle), y, cz + r * sin(angle)))
    return points


def _join(m, mat, a, b):
    for i in range(len(a)):
        m.quad(mat, a[i-1], b[i-1], b[i], a[i])


def _pressed_wall(m, mat, lower, upper):
    # Each flat sheet carries shallow, round-ended drawn ribs. The little
    # apron above and below each pressing is continuous with its side wall.
    for i, lo in enumerate(lower):
        j = (i + 1) % len(lower)
        if i % (CORNER_STEPS + 1) != CORNER_STEPS:
            m.quad(mat, lo, upper[i], upper[j], lower[j])
            continue
        dx, dz = lower[j][0] - lo[0], lower[j][2] - lo[2]
        span = hypot(dx, dz)
        nx, nz = dz / span, -dx / span
        count = 7 if abs(dx) > abs(dz) else 3
        previous = None
        for repeat in range(count):
            for u, relief in ((0, 0), (.22, 0), (.33, .009), (.50, .016),
                              (.67, .009), (.78, 0), (1, 0)):
                if (u == 0 and repeat) or (u == 1 and repeat < count-1):
                    continue
                t = (repeat + u) / count
                column = []
                shape = relief / .016
                bottom = tuple(a + t * (b-a) for a, b in zip(lo, lower[j]))
                top = tuple(a + t * (b-a) for a, b in zip(upper[i], upper[j]))
                for v, depth in ((0, 0), (.17 - .040 * shape, relief),
                                 (.82 + .040 * shape, relief), (1, 0)):
                    x, y, z = (a + v * (b-a) for a, b in zip(bottom, top))
                    column.append((x + nx * depth, y, z + nz * depth))
                if previous:
                    for k in range(len(column) - 1):
                        m.quad(mat, previous[k], previous[k+1], column[k+1], column[k])
                previous = column


def _shoe(m, metal, x, z):
    # Low replaceable feet expose a strip of daylight beneath the steel floor.
    plan = ((-.068, -.055), (.060, -.055), (.081, -.036), (.081, .033),
            (.061, .055), (-.065, .055), (-.081, .037), (-.081, -.036))
    rings = [[(x + u * scale, y, z + v * scale) for u, v in plan]
             for y, scale in ((0, .91), (.012, 1), (.070, .93))]
    for a, b in zip(rings, rings[1:]):
        _join(m, metal, a, b)
    for i in range(1, len(plan)-1):
        m.tri(metal, rings[0][0], rings[0][i], rings[0][i+1])


def _trough(m, enamel, fold, metal):
    for x in (-.599, .599):
        for z in (-.252, .252):
            _shoe(m, metal, x, z)
    bottom = _rim(.061, .070)
    shoulder = _rim(.051, .086)
    waist = _rim(.026, .468)
    for i in range(1, len(bottom)-1):
        m.tri(metal, bottom[0], bottom[i], bottom[i+1])
    _join(m, enamel, bottom, shoulder)
    _pressed_wall(m, enamel, shoulder, waist)
    last = waist
    # Rolled and returned top edge, including the underside of the overhang.
    for inset, level, mat in (
        (.020, .511, enamel), (.006, .511, metal), (0, .519, fold),
        (0, .542, enamel), (.008, .552, fold), (.038, .552, enamel),
        (.046, .545, fold), (.046, .484, metal),
    ):
        ring = _rim(inset, level)
        _join(m, mat, last, ring)
        last = ring


def _soil_height(x, z):
    return .495 + .005 * sin(7*x + 1.2) * cos(11*z - .5) + .003 * cos(4*x + 9*z)


def _soil(m, earth, gravel, rng):
    edge = [(x, _soil_height(x, z), z) for x, _, z in _rim(.046, .495)]
    inner = []
    for x, _, z in edge:
        scale = rng.uniform(.40, .72)
        u, v = x * scale, z * scale
        inner.append((u, _soil_height(u, v), v))
    center = (0, _soil_height(0, 0), 0)
    for i in range(len(edge)):
        m.quad(earth, edge[i-1], inner[i-1], inner[i], edge[i])
        m.tri(earth, inner[i], inner[i-1], center)
    # Irregular chips of locally coloured mineral mulch, gathered in drifts.
    for cx, cz, n in ((-.62, .072, 4), (.590, -.178, 6), (.075, -.224, 5),
                      (.296, .24, 4), (-.408, .225, 3)):
        for _ in range(n):
            x, z = cx + rng.uniform(-.090, .090), cz + rng.uniform(-.058, .058)
            y = _soil_height(x, z)
            size = rng.uniform(.013, .029)
            angle = rng.uniform(0, tau)
            ring = []
            for k in range(5):
                a = angle + (k + rng.uniform(-.17, .17)) * tau / 5
                r = size * rng.uniform(.70, 1.10)
                ring.append((x + cos(a)*r, y - .005, z + .74*sin(a)*r))
            crown = (x + .19*size, y + rng.uniform(.007, .019), z - .12*size)
            mat = rng.choice(gravel)
            for k in range(5):
                m.tri(mat, crown, ring[k], ring[k-1])


def _blade(m, base, angle, reach, height, arch, bend, width, twist, agave, colors):
    """A closed fleshy blade, cupped above and keeled underneath."""
    face, underside, edge = colors
    if agave:
        stations = ((0, .34), (.23, .92), (.48, 1), (.73, .69), (.955, .095))
        if reach < .10:
            stations = ((0, .34), (.38, 1), (.73, .69), (.955, .095))
        # A narrow amber margin follows each edge of the much wider blue blade.
        section = ((-1, .085), (-.944, .122), (0, -.070), (.944, .122),
                   (1, .085), (0, -.41))
        bands = (edge, face, face, edge, underside, underside)
    else:
        # The offsets have shorter, wider, spoon-shaped leaves with a blunt tip.
        stations = ((0, .29), (.39, .79), (.77, 1))
        section = ((-1, .025), (0, .16), (1, .025), (0, -.48))
        bands = (face, face, underside, underside)

    def point(t):
        a = angle + bend * t * t
        r = .006 + reach * (.32*t + .68*t*t)
        return (base[0] + r*cos(a), base[1] + t*height + arch*sin(pi*t),
                base[2] + r*sin(a))

    rings = []
    for t, swell in stations:
        p = point(t)
        a = angle + bend*t*t
        slope = (height + pi*arch*cos(pi*t)) / (reach * (.32 + 1.36*t))
        scale = 1 / hypot(1, slope)
        up = (-cos(a)*slope*scale, scale, -sin(a)*slope*scale)
        lateral = (-sin(a), 0, cos(a))
        roll = twist * t
        across = tuple(u*cos(roll) + v*sin(roll) for u, v in zip(lateral, up))
        normal = tuple(v*cos(roll) - u*sin(roll) for u, v in zip(lateral, up))
        rings.append([tuple(value + width*swell*(q*u + v*n)
                            for value, u, n in zip(p, across, normal)) for q, v in section])
    for a, b in zip(rings, rings[1:]):
        for j, mat in enumerate(bands):
            k = (j + 1) % len(bands)
            m.quad(mat, a[j], a[k], b[k], b[j])
    for j in range(1, len(section)-1):
        m.tri(underside, rings[0][0], rings[0][j+1], rings[0][j])
    tip = point(1)
    for j in range(len(section)):
        m.tri(edge, rings[-1][j], rings[-1][(j+1) % len(section)], tip)


def _agave(m, growth, underside, edge, rng):
    # Leaves alternate around a single crown. The oldest leaves arch almost
    # horizontally, while young central spears keep their tips tightly folded.
    m.cyl(underside, (PLANT_X, .512, PLANT_Z), .043, .070, 8, top_radius=.020)
    m.cyl(growth[1], (PLANT_X, .566, PLANT_Z), .020, .038, 6, top_radius=0)
    for count, phase, radius, height, arch, width, y in (
        (7, -.31, .383, .171, .132, .059, .481),
        (7, .12, .311, .339, .095, .065, .494),
        (5, -.43, .183, .455, .063, .056, .507),
        (3, .92, .076, .535, .032, .034, .527),
    ):
        for i in range(count):
            a = phase + tau * (i + rng.uniform(-.14, .14)) / count
            base = (PLANT_X + .024*cos(a), y, PLANT_Z + .024*sin(a))
            _blade(m, base, a, radius*rng.uniform(.86, 1.13), height*rng.uniform(.87, 1.09),
                   arch*rng.uniform(.86, 1.12), rng.uniform(-.29, .29), width*rng.uniform(.83, 1.14),
                   rng.uniform(-.29, .29), True, (rng.choice(growth), underside, edge))


def _echeveria(m, x, z, radius, phase, sage, underside, blush, rng):
    for count, rotation, spread, h, start in ((6, 0, 1, .40, -.008), (4, .44, .68, .69, .004),
                                               (3, .96, .33, .85, .013)):
        for i in range(count):
            a = phase + rotation + tau * (i + rng.uniform(-.13, .13)) / count
            base = (x + .009*cos(a), _soil_height(x, z) + start, z + .009*sin(a))
            _blade(m, base, a, radius*spread*rng.uniform(.85, 1.12), radius*h*rng.uniform(.82, 1.16),
                   -radius*.02, rng.uniform(-.28, .28), radius*.26*rng.uniform(.86, 1.13),
                   rng.uniform(-.33, .33), False, (sage, underside, blush))


def build(m):
    enamel = m.mat("Cabrillo iron-oxide powder coat", "#bf805f", .58, .22)
    fold = m.mat("Cabrillo rubbed rolled lip", "#bf8e68", .44, .40)
    metal = m.mat("Cabrillo dark bronze liner and shoes", "#56514a", .65, .48)
    earth = m.mat("Cabrillo sandy planting soil", "#71604b", .98, finish="concrete")
    gravel = (m.mat("Cabrillo warm crushed stone", "#93816b", .95),
              m.mat("Cabrillo pale quartz chips", "#ae9e84", .83))
    growth = (m.mat("Cabrillo blue agave bloom", "#789b90", .58),
              m.mat("Cabrillo sheltered blue agave", "#668e80", .62))
    underside = m.mat("Cabrillo shaded succulent keel", "#547568", .72)
    edge = m.mat("Cabrillo amber agave margin", "#b58e65", .65)
    sage = m.mat("Cabrillo pale echeveria", "#99ae98", .63)
    blush = m.mat("Cabrillo sun-blushed tips", "#b39586", .65)
    rng = Random(180411)
    _trough(m, enamel, fold, metal)
    _soil(m, earth, gravel, rng)
    _agave(m, growth, underside, edge, rng)
    for x, z, radius, phase in ((.348, -.107, .173, .41), (.540, .119, .132, .77),
                                (-.581, -.172, .107, -.32)):
        _echeveria(m, x, z, radius, phase, sage, underside, blush, rng)
