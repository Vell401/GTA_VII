"""Ocean Line shelter. The arched eave drains to the middle rear stanchion."""

from math import ceil, cos, hypot, pi, sin, tau


TITLE = "Остановка Ocean Line"
CATEGORY = "Транспорт и навигация"

POSTS = (-2.34, -.24, 1.78)
POST_Z = .738
GLASS_Z = .738
GLASS_LOW = .19
GLASS_HIGH = 2.14
SEAT_ENDS = (-2.276, -.055)
SEAT_BRACKETS = (-2.209, -.24)
CANOPY_X = (-2.72, -2.64, -2.47, -2.34, -1.79, -1.27, -.75, -.24,
            .28, .81, 1.31, 1.78, 1.94, 2.02)
# Fraction of the eave-to-gutter span, top offset, folded skin thickness.
CANOPY_ROWS = ((0, .112, .054), (.024, .149, .068), (.075, .154, .071),
               (.34, .111, .078), (.72, .041, .081), (1, 0, .076))


def _crown(x):
    return 2.49 + .045 * (x + .24) ** 2


def _edges(x):
    shoulder = max(0, .27 - min(x - CANOPY_X[0], CANOPY_X[-1] - x))
    return -1.015 + 2.6 * shoulder ** 2, .887 - .9 * shoulder ** 2


def _roof_point(x, row, underside=False):
    t, height, thickness = row
    front, rear = _edges(x)
    return (x, _crown(x) + height - (thickness if underside else 0),
            front + t * (rear - front))


COLLIDERS = [
    ((-2.34, 1.15, .057), (.036, 1.89, 1.22), 0),
    ((-2.34, 1.02, -.575), (.072, 2.04, .068), 0),
    ((sum(SEAT_ENDS) / 2, .451, .266), (SEAT_ENDS[1] - SEAT_ENDS[0], .061, .483), 0),
    ((sum(SEAT_ENDS) / 2, .741, .566), (SEAT_ENDS[1] - SEAT_ENDS[0], .267, .063), 0),
    ((1.14, 1.48, .625), (1.14, .82, .08), 0),
    ((2.17, 1.38, -.675), (.103, 2.76, .103), 0),
    ((2.385, 3.02, -.675), (.67, .85, .082), 0),
]
for _x in POSTS:
    _post_height = _crown(_x) - .17
    COLLIDERS.append(((_x, _post_height / 2, POST_Z), (.115, _post_height, .153), 0))
for _a, _b in zip(POSTS, POSTS[1:]):
    COLLIDERS.append((((_a + _b) / 2, (GLASS_LOW + GLASS_HIGH) / 2, GLASS_Z),
                      (_b - _a - .13, GLASS_HIGH - GLASS_LOW, .028), 0))
for _a, _b in ((-2.72, -1.67), (-1.67, -.24), (-.24, .99), (.99, 2.02)):
    _x = (_a + _b) / 2
    _front, _rear = _edges(_x)
    for _start, _end, _rise in ((_front, -.10, .086), (-.10, _rear, 0)):
        COLLIDERS.append(((_x, _crown(_x) + _rise, (_start + _end) / 2),
                          (_b - _a, .115, _end - _start), 0))


def _section(m, mat, x0, x1, rows):
    """Closed extrusion with a varying upper and lower edge in the Z/Y section."""
    for (z0, lo0, hi0), (z1, lo1, hi1) in zip(rows, rows[1:]):
        a, b = (x0, lo0, z0), (x0, hi0, z0)
        c, d = (x1, lo0, z0), (x1, hi0, z0)
        e, f = (x0, lo1, z1), (x0, hi1, z1)
        g, h = (x1, lo1, z1), (x1, hi1, z1)
        m.quad(mat, a, e, f, b)
        m.quad(mat, c, d, h, g)
        m.quad(mat, b, f, h, d)
        m.quad(mat, a, c, g, e)
    z, low, high = rows[0]
    m.quad(mat, (x0, low, z), (x0, high, z), (x1, high, z), (x1, low, z))
    z, low, high = rows[-1]
    m.quad(mat, (x0, low, z), (x1, low, z), (x1, high, z), (x0, high, z))


def _canopy(m, sea, cream, tide, metal, lamp):
    for left, right in zip(CANOPY_X, CANOPY_X[1:]):
        for near, far in zip(CANOPY_ROWS, CANOPY_ROWS[1:]):
            top = [_roof_point(x, row) for x, row in
                   ((left, near), (left, far), (right, far), (right, near))]
            bottom = [_roof_point(x, row, True) for x, row in
                      ((left, near), (left, far), (right, far), (right, near))]
            m.quad(sea, *top)
            m.quad(cream, *reversed(bottom))
            if left == CANOPY_X[0]:
                m.quad(tide, bottom[0], bottom[1], top[1], top[0])
            if right == CANOPY_X[-1]:
                m.quad(tide, bottom[3], top[3], top[2], bottom[2])
            if near == CANOPY_ROWS[0]:
                m.quad(tide, bottom[0], top[0], top[3], bottom[3])
            if far == CANOPY_ROWS[-1]:
                m.quad(tide, bottom[1], bottom[2], top[2], top[1])

    # Raised seams stop short of the rolled nose. Each sends water into the rear channel.
    for x in (-2.34, -1.27, -.24, .81, 1.78):
        points = [_roof_point(x, row) for row in CANOPY_ROWS[2:]]
        for (u, y, z), (v, h, s) in zip(points, points[1:]):
            m.beam(sea, (u, y + .009, z), (v, h + .009, s), .024, .020)

    for x in POSTS:
        base = _crown(x)
        arm = [(-.87, .036, .081), (-.72, .024, .084), (-.24, -.040, .053),
               (.32, -.115, -.006), (.52, -.172, -.027), (.68, -.259, -.045),
               (.797, -.235, -.056)]
        _section(m, tide, x - .048, x + .048,
                 [(z, base + low, base + high) for z, low, high in arm])
    for start, end in ((-2.20, -.39), (-.07, 1.63)):
        # Two-piece light channels follow the same camber as the headliner.
        middle = (start + end) / 2
        for a, b in ((start, middle), (middle, end)):
            m.beam(tide, (a, _crown(a) + .022, -.43),
                   (b, _crown(b) + .022, -.43), .067, .038)
            m.beam(lamp, (a, _crown(a) + .001, -.43),
                   (b, _crown(b) + .001, -.43), .043, .014)

    channel = CANOPY_X[1:-1]
    for a, b in zip(channel, channel[1:]):
        ya, yb = _crown(a), _crown(b)
        za, zb = _edges(a)[1] + .033, _edges(b)[1] + .033
        m.beam(metal, (a, ya - .068, za), (b, yb - .068, zb), .093, .015)
        m.beam(tide, (a, ya - .041, za + .043), (b, yb - .041, zb + .043), .015, .068)
    for x in (channel[0], channel[-1]):
        m.box(metal, (x, _crown(x) - .040, _edges(x)[1] + .034), (.014, .070, .091))

    x = POSTS[1]
    m.box(tide, (x, 2.398, .912), (.135, .111, .111))
    m.box(metal, (x, 1.316, .907), (.075, 2.074, .059))
    for y in (.63, 1.69, 2.28):
        m.box(tide, (x, y, .861), (.10, .033, .115))
        m.box(tide, (x, y, .914), (.092, .035, .066))
    m.beam(metal, (x, .292, .907), (x, .188, .986), .075, .059)
    m.box(metal, (x, .148, .986), (.077, .088, .061))
    m.box(tide, (x, .103, .986), (.058, .004, .044))


def _feet(m, x, z, width, depth, tide, metal):
    m.box(metal, (x, .014, z), (width, .028, depth))
    for dx in (-.37 * width, .37 * width):
        for dz in (-.35 * depth, .35 * depth):
            m.cyl(metal, (x + dx, .035, z + dz), .012, .015, 6)
    m.box(tide, (x, .087, z), (width * .58, .12, depth * .67))


def _frit(m, cream, start, end, side=False):
    def point(u, y):
        return (POSTS[0] + .0075, y, u) if side else (u, y, GLASS_Z - .0075)

    count = max(2, ceil((end - start) / .123))
    step = (end - start) / count
    for i in range(count):
        for row, y in enumerate((.925, 1.474)):
            u = start + (i + .5) * step
            width = (.025 if row else .016) + (.017 if (i + row) % 4 == 0 else 0)
            height = .014 if row else .011
            face = [point(u - width, y - height), point(u - width + .012, y + height),
                    point(u + width, y + height), point(u + width - .012, y - height)]
            m.quad(cream, *face)
            m.quad(cream, *reversed(face))


def _glazing(m, tide, metal, glass, cream):
    for x in POSTS:
        _feet(m, x, POST_Z, .238, .253, tide, metal)
        top = _crown(x) - .166
        m.box(tide, (x, (top + .09) / 2, POST_Z), (.113, top - .09, .148))
    for a, b in zip(POSTS, POSTS[1:]):
        left, right = a + .071, b - .071
        m.box(glass, ((a + b) / 2, (GLASS_HIGH + GLASS_LOW) / 2, GLASS_Z),
              (right - left, GLASS_HIGH - GLASS_LOW, .012))
        _frit(m, cream, left + .035, right - .035)
        for x in (left, right):
            for y in (.36, 1.89):
                m.box(tide, (x, y, GLASS_Z), (.092, .065, .030))
                m.box(metal, (x, y, GLASS_Z - .017), (.068, .045, .012))
                m.box(metal, (x, y, GLASS_Z + .017), (.068, .045, .012))

    x, nose = POSTS[0], -.575
    _feet(m, x, nose, .143, .143, tide, metal)
    m.box(tide, (x, 1.038, nose), (.056, 1.99, .060))
    m.box(metal, (x, 2.039, nose), (.060, .020, .064))
    _section(m, glass, x - .006, x + .006,
             [(-.546, .264, 1.923), (-.502, .206, 1.994),
              (-.363, .197, 2.062), (.658, .197, 2.14)])
    _frit(m, cream, -.524, .64, True)
    for z in (-.535, .673):
        for y in (.356, 1.833):
            m.box(tide, (x, y, z), (.030, .065, .102))
            for dx in (-.017, .017):
                m.box(metal, (x + dx, y, z), (.012, .046, .078))


def _bench(m, tide, metal, timber):
    # The end bracket turns inward around the return pane.
    m.box(tide, (-2.272, .323, .700), (.158, .175, .073))
    for x in SEAT_BRACKETS:
        m.box(tide, (x, .325, .634), (.111, .272, .080))
        m.box(tide, (x, .395, .339), (.074, .056, .623))
        m.beam(tide, (x, .202, .626), (x, .382, .083), .057, .044)
        m.beam(tide, (x, .394, .503), (x, .880, .607), .058, .044)
    m.box(tide, (-1.225, .398, .123), (2.05, .042, .046))
    for index in range(5):
        z = .076 + index * .095
        _section(m, timber, *SEAT_ENDS,
                 [(z - .043, .441, .459), (z - .036, .429, .474),
                  (z + .035, .429, .474), (z + .043, .439, .466)])
        for x in SEAT_BRACKETS:
            m.cyl(metal, (x, .475, z), .008, .003, 8)
    for y in (.656, .795):
        z = .502 + (y - .60) * .19
        _section(m, timber, *SEAT_ENDS,
                 [(z, y - .048, y - .026), (z + .014, y - .061, y + .050),
                  (z + .026, y - .061, y + .062), (z + .064, y + .029, y + .053)])
    for x in (-2.201, -1.24):
        m.beam(metal, (x, .424, .147), (x, .611, .118), .040, .043)
        m.beam(metal, (x, .610, .118), (x, .672, .452), .042, .046)
        m.beam(metal, (x, .671, .452), (x, .429, .478), .040, .042)
        m.beam(timber, (x, .634, .138), (x, .688, .429), .062, .034)


def _ink_line(m, mat, a, b, width, z):
    dx, dy = b[0] - a[0], b[1] - a[1]
    scale = width / (2 * hypot(dx, dy))
    u, v = -dy * scale, dx * scale
    m.quad(mat, (a[0] + u, a[1] + v, z), (b[0] + u, b[1] + v, z),
           (b[0] - u, b[1] - v, z), (a[0] - u, a[1] - v, z))


def _ink_dot(m, mat, x, y, z, radius):
    for i in range(12):
        a, b = i * tau / 12, (i + 1) * tau / 12
        m.tri(mat, (x, y, z), (x + radius * cos(b), y + radius * sin(b), z),
              (x + radius * cos(a), y + radius * sin(a), z))


def _timetable(m, tide, sea, cream, metal, amber):
    for y in (1.19, 1.78):
        m.box(metal, (1.625, y, .666), (.32, .054, .081))
    m.box(metal, (1.14, 1.48, .625), (1.14, .82, .080))
    m.box(tide, (1.14, 1.48, .582), (1.093, .776, .016))
    m.box(amber, (1.14, 1.723, .571), (.997, .015, .006))
    m.sign("DEPARTURES / AM", (1.14, 1.797, .572), 1.01, .083)
    m.sign("27   FERRY PIER     06:10   06:30   06:50", (1.14, 1.632, .572), 1.00, .071)
    m.sign("64   HILL PARK     06:05   06:35   07:05", (1.14, 1.507, .572), 1.00, .071)
    m.box(metal, (1.14, 1.427, .572), (.997, .008, .004))
    for mat, route in ((amber, ((.70, 1.335), (.94, 1.335), (1.05, 1.240), (1.56, 1.240))),
                       (sea, ((.70, 1.176), (1.01, 1.176), (1.11, 1.240), (1.56, 1.240)))):
        z = .565 if mat == amber else .562
        for a, b in zip(route, route[1:]):
            _ink_line(m, mat, a, b, .017, z)
        for x, y in route[:2]:
            _ink_dot(m, mat, x, y, z - .001, .021)
    for x in (1.18, 1.37, 1.56):
        _ink_dot(m, cream, x, 1.240, .560, .025)
        _ink_dot(m, tide, x, 1.240, .558, .012)
    for y in (1.20, 1.75):
        m.box(metal, (.588, y, .578), (.030, .084, .023))
    m.box(metal, (1.680, 1.48, .578), (.032, .077, .025))

    # A fired enamel badge faces the clear boarding bay beside the cantilever seat.
    x, y, z = .276, 1.233, GLASS_Z - .012
    ring = [(x + .116 * cos(tau * i / 20), y + .116 * sin(tau * i / 20)) for i in range(20)]
    m.profile(tide, ring, z - .002, z + .004)
    z -= .004
    _ink_dot(m, cream, x + .016, y + .067, z, .016)
    for a, b in (((.017, .042), (.004, -.003)), ((.004, -.003), (-.043, -.003)),
                 ((-.041, -.002), (-.059, -.043)), ((-.059, -.043), (-.077, -.037))):
        _ink_line(m, cream, (x + a[0], y + a[1]), (x + b[0], y + b[1]), .016, z)
    arc = [(x + .020 + .046 * cos(t * pi / 180), y - .024 + .046 * sin(t * pi / 180))
           for t in (64, 36, 8, -20, -48, -76, -104, -132, -160)]
    for a, b in zip(arc, arc[1:]):
        _ink_line(m, cream, a, b, .012, z)


def _flag(m, tide, cream, metal, amber):
    x, z = 2.17, -.675
    _feet(m, x, z, .208, .208, tide, metal)
    m.cyl(tide, (x, 1.475, z), .050, 2.74, 12)
    for y in (.285, 2.475, 2.547):
        m.cyl(metal, (x, y, z), .054, .023, 12)
    outline = [(2.050, 2.689), (2.128, 2.596), (2.536, 2.596), (2.720, 2.770),
               (2.720, 3.363), (2.631, 3.446), (2.116, 3.446), (2.050, 3.373)]
    m.profile(metal, outline, z - .041, z + .041)
    cx, cy = 2.385, 3.021
    inset = [(cx + (u - cx) * .951, cy + (v - cy) * .963) for u, v in outline]
    for direction, yaw in ((-1, 0), (1, 180)):
        skin = z + direction * .045
        m.profile(tide, inset, skin - .005, skin + .005)
        face = skin + direction * .008
        # Pictogram with its own windshield, running lights and two feet.
        m.box(cream, (cx, 3.257, face), (.196, .162, .007))
        m.box(tide, (cx, 3.276, face + direction * .005), (.161, .079, .006))
        for dx in (-.064, .064):
            m.box(cream, (cx + dx, 3.162, face), (.030, .034, .007))
            m.box(amber, (cx + dx, 3.211, face + direction * .005), (.023, .017, .006))
        m.sign("OCEAN LINE", (cx, 3.057, face), .552, .078, yaw)
        m.box(amber, (cx, 2.977, face), (.546, .025, .007))
        m.sign("27   64", (cx, 2.820, face), .548, .173, yaw)


def build(m):
    tide = m.mat("Deep tide powder coat", "#214d57", .45, .34)
    sea = m.mat("Sea glass enamel", "#79bcb1", .38, .37)
    cream = m.mat("Porcelain white", "#eee9d9", .57, .15)
    metal = m.mat("Satin marine aluminum", "#a9b5b2", .38, .70)
    amber = m.mat("Marigold enamel", "#e7a540", .46, .22)
    timber = m.mat("Oiled cypress", "#a97146", .62, finish="wood")
    glass = m.mat("Laminated windscreen", "#a0d4d0", .17, .06, alpha=.17)
    lamp = m.mat("Warm opal diffuser", "#fff1ce", .38, emission=.48)
    _canopy(m, sea, cream, tide, metal, lamp)
    _glazing(m, tide, metal, glass, cream)
    _bench(m, tide, metal, timber)
    _timetable(m, tide, sea, cream, metal, amber)
    _flag(m, tide, cream, metal, amber)
