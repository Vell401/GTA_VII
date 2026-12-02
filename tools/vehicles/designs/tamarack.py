"""Tamarack. Wide-track, front-engined 1990s twin-turbo 2+2."""

from math import atan2, cos, exp, pi, sin, tau


SPEC = {
    "id": "tamarack", "name": "Tamarack", "category": "sport",
    "length": 4.59, "width": 1.94, "height": 1.305,
    "radius": .328, "tire": .246, "track": 1.644, "arch_radius": .368,
    "clearance": .171, "axles": (-1.316, 1.322),
    "paint": "#20519c", "rim": (5, .744, "classic"), "rim_color": "#a5adb5",
    "accent": "#687789", "caliper": "#982e36", "trim": "#4b5364",
    "plate_text": "TMK296", "rear_plate_y": .574,
    "seats": [-.039, .681], "doors": [-.631, .690], "pillars": [.690],
    "pillar_halfwidth": .027, "windshield_end": -.348,
    "rear_glass_start": .573, "side_glass_end": 1.183,
    "deck_open": [(-1.760, -1.155, .495)],
    "body": [
        (-2.246, .823, .560, .541), (-2.150, .864, .611, .555),
        (-1.989, .913, .683, .588), (-1.710, .945, .765, .639),
        (-1.316, .949, .803, .696), (-1.062, .925, .774, .732),
        (-.914, .897, .758, .750), (-.780, .888, .756, .756),
        (-.633, .879, .755, .760), (-.217, .872, .751, .755),
        (.238, .875, .753, .755), (.532, .889, .770, .766),
        (.844, .922, .817, .790), (1.110, .950, .849, .813),
        (1.322, .957, .861, .826), (1.594, .948, .849, .823),
        (1.899, .929, .824, .807), (2.095, .903, .800, .790),
        (2.226, .854, .765, .781),
    ],
    "cabin": [
        (-.943, .751, .763, .741, .736),
        (-.722, .755, .981, .770, .696),
        (-.495, .758, 1.178, .784, .636),
        (-.348, .758, 1.266, .790, .616),
        (-.156, .759, 1.296, .791, .612),
        (.145, .763, 1.305, .793, .611),
        (.387, .772, 1.297, .795, .606),
        (.573, .786, 1.266, .789, .600),
        (.788, .803, 1.202, .783, .593),
        (1.063, .825, 1.073, .764, .598),
        (1.331, .842, .917, .722, .634),
        (1.465, .841, .852, .695, .669),
    ],
}


def flank(z, t):
    door = exp(-((z + .09) / .77) ** 4 - ((t - .47 - .048 * z) / .25) ** 2)
    outlet = exp(-((z + .763) / .165) ** 2 - ((t - .49) / .28) ** 2)
    hips = sum(exp(-((z - axle) / .43) ** 2 - ((t - .76) / .24) ** 2)
               for axle in SPEC["axles"])
    return .025 * hips - .056 * door - .057 * outlet


def _band(g, mat, a, b, normal):
    for i, p in enumerate(a):
        j = (i + 1) % len(a)
        g.quad(mat, p, a[j], b[j], b[i], normal)


def _end_outline(g, end, outline, scale, gap):
    cx = sum(x for x, _ in outline) / len(outline)
    cy = sum(y for _, y in outline) / len(outline)
    return [g.end_point(end, cx + (x - cx) * scale, cy + (y - cy) * scale, gap)
            for x, y in outline]


def _end_fill(g, mat, end, outline, gap):
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    core = g.end_point(end, cx, cy, gap)
    middle = [g.end_point(end, (cx + x) * .5, (cy + y) * .5, gap)
              for x, y in outline]
    outer = [g.end_point(end, x, y, gap) for x, y in outline]
    _band(g, mat, middle, outer, (0, 0, end))
    for i, p in enumerate(middle):
        g.tri(mat, core, p, middle[(i + 1) % len(middle)], (0, 0, end))


def _nose_duct(g, outline):
    lip = _end_outline(g, -1, outline, 1, .049)
    edge = _end_outline(g, -1, outline, .945, .050)
    floor = _end_outline(g, -1, outline, .833, .013)
    _band(g, "paint", _end_outline(g, -1, outline, 1.105, .004), lip, (0, 0, -1))
    _band(g, "carbon", lip, edge, (0, 0, -1))
    _band(g, "dark", edge, floor, (0, 0, -1))
    _end_fill(g, "dark", -1, [(x, y) for x, y, _ in floor], .013)


def _front_optic(g, side):
    shape = [(side * x, y) for x, y in (
        (.327, .447), (.353, .474), (.428, .503), (.542, .529), (.676, .550),
        (.750, .548), (.789, .530), (.796, .511), (.770, .463), (.708, .436),
        (.564, .416), (.415, .418), (.351, .428))]
    seal = _end_outline(g, -1, shape, 1.056, .005)
    lip = _end_outline(g, -1, shape, 1, .037)
    pan = _end_outline(g, -1, shape, .944, .022)
    _band(g, "paint", seal, lip, (0, 0, -1))
    _band(g, "rubber", lip, pan, (0, 0, -1))
    _end_fill(g, "#263544", -1, [(x, y) for x, y, _ in pan], .022)

    for x, y, r in ((.493, .467, .037), (.655, .482, .049)):
        def ring(factor, gap):
            return [g.end_point(-1, side * (x + r * factor * cos(i * tau / 22)),
                                y + r * factor * sin(i * tau / 22), gap)
                    for i in range(22)]
        old = ring(1.09, .024)
        for material, radius, depth in (("dark", 1.00, .038), ("metal", .86, .049),
                                        ("carbon", .73, .041), ("#658496", .56, .051),
                                        ("lamp", .32, .058)):
            new = ring(radius, depth)
            _band(g, material, old, new, (0, 0, -1))
            old = new
        center = g.end_point(-1, side * x, y, .060)
        for i, p in enumerate(old):
            g.tri("lamp", center, p, old[(i + 1) % len(old)], (0, 0, -1))

    marker = [(side * x, y) for x, y in (
        (.729, .465), (.754, .472), (.779, .507), (.770, .518), (.752, .511))]
    _end_fill(g, "amber", -1, marker, .038)

    # The smoked corner lens rolls onto the wing behind the two projector barrels.
    old = None
    for z, inner, outer in ((-2.246, .523, .752), (-2.201, .568, .782),
                            (-2.147, .631, .802), (-2.090, .714, .813),
                            (-2.067, .768, .801)):
        row = [g.deck_point(z, side * x, h) for x, h in (
            (inner - .009, .004), (inner, .011), ((inner + outer) * .5, .014),
            (outer, .009), (outer + .007, .003))]
        if old is not None:
            for j, mat in enumerate(("rubber", "#354456", "#354456", "rubber")):
                g.quad(mat, old[j], row[j], row[j + 1], old[j + 1], (0, 1, -.3))
        old = row


def _nose(g):
    # Two brake feeds flank a deeper central opening for the charge-air cooler.
    mouth = [(-.442, .395), (-.414, .422), (-.320, .427), (0, .424),
             (.320, .427), (.414, .422), (.442, .395), (.395, .265), (.350, .244),
             (0, .240), (-.350, .244), (-.395, .265)]
    _nose_duct(g, mouth)
    for i in range(6):
        y = .278 + i * .021
        old = None
        for x in (-.310, -.210, 0, .210, .310):
            row = [g.end_point(-1, x, y + dy, d) for dy, d in (
                (0, .022), (.005, .029), (.009, .027))]
            if old is not None:
                g.quad("#6b7981", old[0], row[0], row[1], old[1], (0, 0, -1))
                g.quad("metal", old[1], row[1], row[2], old[2], (0, 1, -1))
            old = row
    for side in (-1, 1):
        tank = [(side * x, y) for x, y in (
            (.299, .274), (.334, .274), (.359, .357), (.354, .389), (.299, .391))]
        _end_fill(g, "#697781", -1, tank, .031)
        outline = [(side * x, y) for x, y in (
            (.500, .397), (.540, .409), (.737, .416), (.773, .390),
            (.744, .292), (.704, .269), (.570, .267), (.541, .282))]
        _nose_duct(g, outline)
        for y in (.313, .349):
            a = g.end_point(-1, side * .566, y, .029)
            b = g.end_point(-1, side * .722, y + .011, .030)
            c = g.end_point(-1, side * .722, y + .021, .023)
            d = g.end_point(-1, side * .566, y + .012, .023)
            g.quad("carbon", a, b, c, d, (0, 1, -1))
        _front_optic(g, side)

    old = None
    for x in (-.790, -.743, -.632, -.450, -.225, 0, .225, .450, .632, .743, .790):
        end = abs(x) / .790
        y = .167 + .032 * end ** 4
        reach = .068 - .037 * end ** 4
        row = [g.end_point(-1, x, y + .047, .004),
               g.end_point(-1, x, y + .021, .031),
               g.end_point(-1, x, y + .013, reach),
               g.end_point(-1, x, y, reach - .003),
               g.end_point(-1, x, y - .001, -.017)]
        if old is not None:
            for k, mat in enumerate(("paint", "carbon", "carbon", "dark")):
                g.quad(mat, old[k], row[k], row[k + 1], old[k + 1],
                       (0, -1 if k == 3 else .4, -1))
        if abs(x) == .790:
            for j in range(1, len(row) - 1):
                g.tri("carbon", row[0], row[j], row[j + 1], (x, 0, 0))
        old = row


# Width and relief of the rolled carbon panel. The paired extractors pierce the hood.
_HOOD = [
    (-2.170, .305, .008), (-2.111, .459, .014), (-2.010, .543, .025),
    (-1.886, .602, .036), (-1.750, .644, .045), (-1.662, .660, .054),
    (-1.562, .673, .062), (-1.461, .685, .065), (-1.360, .693, .059),
    (-1.258, .699, .052), (-1.146, .704, .040), (-1.034, .699, .020),
    (-.997, .681, .009),
]
_HOOD_RIBS = [(0, .57), (.18, .37), (.32, .53), (.38, .82), (.64, 1.00),
              (.70, .83), (.78, .35), (.91, .095), (.987, .021), (1, 0)]


def _hood(g, side):
    rows = []
    for z, w, relief in _HOOD:
        rows.append([g.deck_point(z, side * w * u, .008 + relief * h)
                     for u, h in _HOOD_RIBS])
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(a) - 1):
            if 5 <= i < 9 and j == 3:
                continue
            g.quad("carbon", a[j], b[j], b[j + 1], a[j + 1], (0, 1, 0))
        z, width, _ = _HOOD[i]
        nz, nw, _ = _HOOD[i + 1]
        g.quad("dark", a[-1], b[-1], g.deck_point(nz, side * nw, .001),
               g.deck_point(z, side * width, .001), (side, 0, 0))
    for i, facing in ((0, -1), (-1, 1)):
        z, width, _ = _HOOD[i]
        for j, ((u, _), (v, _)) in enumerate(zip(_HOOD_RIBS, _HOOD_RIBS[1:])):
            g.quad("dark", rows[i][j], rows[i][j + 1], g.deck_point(z, side * width * v),
                   g.deck_point(z, side * width * u), (0, 0, facing))

    # Fold all four cut edges into the plenum. Each louver has a rolled leading edge.
    trough = []
    for i in range(5, 10):
        z, w, _ = _HOOD[i]
        trough.append([g.deck_point(z, side * w * u, -.037) for u in (.38, .64)])
    for k in range(4):
        a, b = rows[k + 5], rows[k + 6]
        p, q = trough[k], trough[k + 1]
        g.quad("dark", p[0], q[0], q[1], p[1], (0, 1, 0))
        g.quad("carbon", a[3], b[3], q[0], p[0], (side, 0, 0))
        g.quad("carbon", a[4], b[4], q[1], p[1], (-side, 0, 0))
        z, w, h = _HOOD[k + 5]
        nz, nw, nh = _HOOD[k + 6]
        blade = []
        for t, lift in ((.18, -.030), (.57, -.005), (.59, -.015)):
            zz, width = z + (nz - z) * t, w + (nw - w) * t
            height = h + (nh - h) * t
            blade.append([g.deck_point(zz, side * width * u, .008 + height * v + lift)
                          for u, v in ((.381, .82), (.639, 1))])
        for j, mat in enumerate(("carbon", "accent")):
            g.quad(mat, *blade[j], blade[j + 1][1], blade[j + 1][0], (0, 1, .4))
    for i, k, direction in ((5, 0, 1), (9, -1, -1)):
        g.quad("dark", rows[i][3], rows[i][4], trough[k][1], trough[k][0], (0, 0, direction))


def _side(g, side):
    # A scallop behind the front arch exhausts along the depressed door skin.
    outline = [(-.908, .557), (-.875, .573), (-.737, .566), (-.655, .536),
               (-.681, .502), (-.779, .444), (-.845, .410), (-.864, .430)]
    cz, cy = -.790, .512
    def ring(scale, gap):
        return [g.side_point(cz + (z - cz) * scale, cy + (y - cy) * scale, side, gap)
                for z, y in outline]
    perimeter, lip, recess = ring(1.10, .009), ring(1, .032), ring(.83, .016)
    _band(g, "paint", perimeter, lip, (side, 0, 0))
    _band(g, "carbon", lip, recess, (side, 0, 0))
    center = g.side_point(cz, cy, side, .020)
    for i, p in enumerate(recess):
        g.tri("dark", center, p, recess[(i + 1) % len(recess)], (side, 0, 0))
    for z0, z1, y in ((-.855, -.750, .495), (-.873, -.699, .531)):
        g.quad("carbon", g.side_point(z0, y, side, .032), g.side_point(z1, y + .008, side, .030),
               g.side_point(z1, y + .015, side, .024), g.side_point(z0, y + .010, side, .025),
               (side, .6, 0))

    old = None
    for z, extension, lift in ((-.923, .010, .017), (-.822, .040, .002),
                               (-.527, .055, 0), (.04, .058, 0), (.530, .063, .004),
                               (.761, .081, .025), (.876, .051, .059), (.929, .017, .083)):
        row = [g.side_point(z, h + lift, side, gap) for h, gap in (
            (.271, .002), (.226, .012), (.193, extension), (.164, extension + .004),
            (.158, -.019))]
        if old is None:
            start = row
        else:
            for j, mat in enumerate(("paint", "paint", "carbon", "dark")):
                g.quad(mat, old[j], row[j], row[j + 1], old[j + 1],
                       (side, -1 if j == 3 else .2, 0))
        old = row
    for ring_points, direction in ((start, -1), (old, 1)):
        for j in range(1, len(ring_points) - 1):
            g.tri("paint", ring_points[0], ring_points[j], ring_points[j + 1], (0, 0, direction))

    if side == 1:
        cz, cy = 1.661, .695
        def flap(scale):
            return [g.side_point(cz + .078 * scale * cos(i * tau / 18),
                                 cy + .071 * scale * sin(i * tau / 18), side, .003)
                    for i in range(18)]
        _band(g, "dark", flap(1), flap(.925), (side, 0, 0))


def _rear_socket(g, side, center, radius, perimeter):
    # The rounded cells meet at their shared edge. The blue fascia turns into
    # each machined well and leaves the lens below the height of its bezel.
    cx, cy = center
    outline = []
    for i, (x, y) in enumerate(perimeter):
        nx, ny = perimeter[(i + 1) % len(perimeter)]
        for j in range(3):
            outline.append((x + (nx - x) * j / 3, y + (ny - y) * j / 3))
    angles = [atan2(y - cy, x - cx) for x, y in outline]
    old = [g.end_point(1, side * x, y, .006) for x, y in outline]
    for mat, radial, depth in (("paint", 1.175, .050), ("paint", 1.086, .055),
                               ("rubber", .984, .021), ("#481d29", .949, .020),
                               ("brake", .856, .035), ("#832539", .652, .037),
                               ("brake", .521, .033), ("#722233", .420, .036),
                               ("brake", .257, .038)):
        ring = [g.end_point(1, side * (cx + radius * radial * cos(a)),
                            cy + radius * radial * sin(a), depth) for a in angles]
        _band(g, mat, old, ring, (0, 0, 1))
        old = ring
    button = g.end_point(1, side * cx, cy, .041)
    for i, p in enumerate(old):
        g.tri("brake", button, p, old[(i + 1) % len(old)], (0, 0, 1))


def _exhaust(g, side):
    def ring(radius, vertical, gap):
        return [g.end_point(1, side * (.575 + radius * cos(a * tau / 24)),
                            .268 + vertical * sin(a * tau / 24), gap) for a in range(24)]
    surround, well = ring(.111, .084, .046), ring(.096, .073, .025)
    _band(g, "carbon", surround, well, (0, 0, 1))
    wide, mounting = ring(.066, .062, .027), ring(.067, .063, .034)
    _band(g, "dark", well, wide, (0, 0, 1))
    _band(g, "metal", wide, mounting, (0, 0, 1))
    lip = ring(.064, .060, .082)
    inner = ring(.055, .052, .080)
    throat = ring(.049, .046, .028)
    for mat, a, b in (("metal", mounting, lip), ("chrome", lip, inner), ("carbon", inner, throat)):
        _band(g, mat, a, b, (0, 0, 1))
    center = g.end_point(1, side * .575, .268, .027)
    for i, p in enumerate(throat):
        g.tri("dark", center, p, throat[(i + 1) % len(throat)], (0, 0, 1))


def _ducktail(g):
    us = (-1, -.95, -.82, -.64, -.42, -.20, 0, .20, .42, .64, .82, .95, 1)
    def at(z, w, lift, u):
        edge = abs(u)
        return g.deck_point(z - .057 * edge ** 4, u * w, .004 + lift * (1 - .86 * edge ** 5))
    sections = [(1.760, .669, 0), (1.855, .738, .009), (1.978, .783, .032),
                (2.091, .806, .068), (2.174, .809, .103), (2.208, .799, .110),
                (2.220, .795, .100), (2.219, .794, .081), (2.213, .794, .002)]
    rows = [[at(z, w, lift, u) for u in us] for z, w, lift in sections]
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(us) - 1):
            g.quad("carbon" if k == 6 else "paint", a[j], a[j + 1], b[j + 1], b[j],
                   (0, .2 if k >= 6 else 1, 1))
    for j in (0, -1):
        for k, (a, b) in enumerate(zip(rows, rows[1:])):
            za, wa, _ = sections[k]
            zb, wb, _ = sections[k + 1]
            g.quad("paint", a[j], b[j], at(zb, wb, 0, us[j]), at(za, wa, 0, us[j]),
                   (us[j], 0, 0))
    # Third stop lamp follows the back face below the turned lip.
    for a, b in zip((-.26, -.13, 0, .13), (-.13, 0, .13, .26)):
        points = [at(2.220, .795, lift, u) for u, lift in (
            (a, .047), (b, .047), (b, .061), (a, .061))]
        g.quad("brake", *[(x, y, z + .003) for x, y, z in points], (0, 0, 1))


def _tail(g):
    inner = [(.566, .530), (.566, .759), (.459, .749), (.351, .734),
             (.309, .708), (.303, .577), (.337, .549), (.442, .539)]
    outer = [(.566, .530), (.685, .526), (.778, .543), (.817, .568),
             (.827, .691), (.807, .738), (.752, .762), (.666, .768), (.566, .759)]
    old = None
    for x in (-.813, -.747, -.623, -.495, -.346, -.185, 0, .185, .346, .495, .623, .747, .813):
        edge = abs(x) / .813
        h = .327 + .046 * sin(pi * edge) + .032 * edge
        row = [g.end_point(1, x, h + .028, .003), g.end_point(1, x, h, .034),
               g.end_point(1, x, h - .022, .035), g.end_point(1, x, .192 + .010 * edge, .014),
               g.end_point(1, x, .165 + .014 * edge, -.071)]
        if old is not None:
            for j, mat in enumerate(("paint", "carbon", "carbon", "dark")):
                g.quad(mat, old[j], row[j], row[j + 1], old[j + 1],
                       (0, -1 if j == 3 else .14, 1))
        if abs(x) == .813:
            for j in range(1, len(row) - 1):
                g.tri("carbon", row[0], row[j], row[j + 1], (x, 0, 0))
        old = row
    for side in (-1, 1):
        _rear_socket(g, side, (.445, .642), .078, inner)
        _rear_socket(g, side, (.694, .646), .096, outer)
        _exhaust(g, side)
        reverse = [(side * x, y) for x, y in (
            (.211, .582), (.257, .584), (.283, .612), (.275, .627),
            (.228, .624), (.207, .608))]
        _end_fill(g, "dark", 1, [(x, y) for x, y, _ in _end_outline(g, 1, reverse, 1.15, .005)], .005)
        _end_fill(g, "reverse_lens", 1, reverse, .012)
    _ducktail(g)


def detail(g):
    _nose(g)
    for side in (-1, 1):
        _hood(g, side)
        _side(g, side)
    _tail(g)
