"""Side B's open master-tape case on the Coastlight steps. Pick up from -Z."""

from math import cos, radians, sin, tau

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Концертный кейс с катушкой Side B"
CATEGORY = "Реквизит"

# Only the road cases are solid. Taking the reel leaves the empty cradle behind.
COLLIDERS = [
    ((0, .150, -.047), (.754, .300, .446), 0),
    ((0, .396, -.043), (.710, .192, .408), 0),
    ((0, .590, .188), (.710, .196, .074), 0),
    ((0, .795, .216), (.710, .214, .078), 0),
]


def _palette(m):
    return {
        "carbon": m.mat("Side B midnight laminate", "#263748", .44, .12),
        "teal": m.mat("Side B petrol enamel", "#25606a", .41, .15),
        "foam": m.mat("Side B charcoal foam", "#17232f", .94),
        "rubber": m.mat("Side B cable rubber", "#10161e", .64),
        "steel": m.mat("Side B folded steel", "#819399", .42, .61),
        "trim": m.mat("Side B aluminium edge", "#c5d3d0", .30, .68),
        "reel": m.mat("Side B champagne alloy", "#f7e4c0", .32, .46),
        "tape": m.mat("Side B oxide tape", "#522e28", .38, .08),
        "paper": m.mat("Side B poster stock", "#ffedc8", .82),
        "gold": m.mat("Side B marigold", "#ffbc37", .55),
        "red": m.mat("Side B persimmon", "#f45538", .53),
    }


def _plane(x, y, z, tilt=0):
    # u runs to the player's right, v up the lid and d out towards the player.
    c, s = cos(radians(tilt)), sin(radians(tilt))

    def at(u, v, d):
        return x-u, y+c*v+s*d, z+s*v-c*d

    return at


def _rect(at, u, v, w, h, cut, d):
    a, b, low, high = u-w/2, u+w/2, v-h/2, v+h/2
    return [at(x, y, d) for x, y in ((a+cut, low), (b-cut, low), (b, low+cut), (b, high-cut),
                                     (b-cut, high), (a+cut, high), (a, high-cut), (a, low+cut))]


def _circle(at, u, v, radius, d, n=16):
    return [at(u+radius*cos(i*tau/n), v+radius*sin(i*tau/n), d) for i in range(n)]


def _join(m, mat, a, b):
    for i in range(len(a)):
        m.quad(mat, a[i-1], a[i], b[i], b[i-1])


def _panel(m, mat, at, u, v, w, h, d0, d1, cut=.005, bevel=.002):
    edge = _rect(at, u, v, w, h, cut, d0)
    cut = min(cut-bevel/2, .4*(min(w, h)-2*bevel))
    face = _rect(at, u, v, w-2*bevel, h-2*bevel, cut, d1)
    _join(m, mat, edge, face)
    m._face(mat, face)


def _print(m, mat, at, points):
    ring, faces = polygon(points)
    for a, b, c in faces:
        m.tri(mat, at(*ring[a]), at(*ring[b]), at(*ring[c]))


def _rod(m, mat, start, end, radius, n=10):
    axis = normalized(subtract(end, start))
    a = normalized(cross(axis, (0, 1, 0) if abs(axis[1]) < .99 else (1, 0, 0)))
    b = cross(axis, a)
    offsets = [tuple(radius*(x*cos(tau*i/n)+y*sin(tau*i/n)) for x, y in zip(a, b)) for i in range(n)]
    base, tip = ([tuple(x+y for x, y in zip(c, off)) for off in offsets] for c in (start, end))
    _join(m, mat, base, tip)
    m._face(mat, base[::-1])
    m._face(mat, tip)


def _shell(m, p, at, w, h, rows, back="carbon"):
    """A clipped plywood shell, folded edge channels and a recessed field."""
    rings = [_rect(at, 0, 0, w-2*inset, h-2*inset, cut, d) for _, d, inset, cut in rows]
    m._face(p[back], rings[0][::-1])
    for row, a, b in zip(rows, rings, rings[1:]):
        _join(m, p[row[0]], a, b)
    m._face(p[rows[-1][0]], rings[-1])


def _cases(m, p):
    _shell(m, p, _plane(0, 0, -.047, 90), .754, .446, (
        ("steel", .025, .004, .011), ("trim", .029, 0, .013),
        ("steel", .047, 0, .013), ("carbon", .050, .005, .012),
        ("steel", .198, .005, .012), ("trim", .201, 0, .013),
        ("rubber", .213, 0, .013), ("trim", .219, 0, .013),
        ("steel", .231, 0, .013), ("teal", .234, .005, .012),
        ("steel", .277, .005, .012), ("trim", .280, 0, .013),
        ("trim", .296, 0, .013), ("carbon", .300, .004, .011)))
    _shell(m, p, _plane(0, 0, -.043, 90), .710, .408, (
        ("steel", .322, .004, .011), ("trim", .326, 0, .013),
        ("steel", .341, 0, .013), ("teal", .344, .005, .012),
        ("steel", .467, .005, .012), ("trim", .470, 0, .013),
        ("trim", .490, 0, .013), ("trim", .492, .002, .012),
        ("red", .492, .012, .012), ("foam", .492, .021, .011),
        ("foam", .486, .028, .009), ("foam", .436, .028, .009)))

    # Rubber stacking feet, corner extrusions and rolled steel caps.
    for x, half_z, z, bottom, top in ((.377, .223, -.047, .025, .300),
                                      (.355, .204, -.043, .322, .492)):
        for side in (-1, 1):
            for end in (-1, 1):
                cx, cz = side*(x-.013), z+end*(half_z-.013)
                foot = .025 if bottom < .1 else .022
                m.cyl(p["rubber"], (side*(x-.060), bottom-foot/2, z+end*(half_z-.056)),
                      .021, foot, 12, top_radius=.025)
                m.prism(p["steel"], [(cx+side*u, cz+end*v) for u, v in
                                    ((-.010, -.010), (.014, -.010), (.014, .001),
                                     (.001, .014), (-.010, .014))], bottom+.010, top-.010)
                for y, direction in ((bottom, 1), (top, -1)):
                    at = _plane(cx-side*.008, y, cz-end*.008, 90)
                    lo, hi = sorted((-.002*direction, .037*direction))
                    _shell(m, p, at, .052, .052, (("steel", lo, .004, .009),
                                ("trim", lo+.004, 0, .012), ("trim", hi-.004, 0, .012),
                                ("trim", hi, .004, .009)), back="trim")
                    for dx, dz in ((side*.018, 0), (0, end*.018)):
                        _rod(m, p["steel"], (cx, y+.018*direction, cz),
                             (cx+dx*1.10, y+.018*direction, cz+dz*1.10), .0045, 8)


def _handle(m, p, at, y):
    _panel(m, p["steel"], at, 0, y, .207, .108, 0, .005, .014)
    _panel(m, p["rubber"], at, 0, y, .185, .091, .005, .008, .012)
    for side in (-1, 1):
        u = side*.079
        _panel(m, p["trim"], at, u, y+.011, .026, .057, .008, .016)
        _rod(m, p["steel"], at(u, y+.021, .013), at(u, y-.028, .026), .007)
        _rod(m, p["trim"], at(u, y+.021, .012), at(u, y+.021, .023), .009)
    _rod(m, p["trim"], at(-.080, y-.028, .026), at(.080, y-.028, .026), .008)
    _rod(m, p["foam"], at(-.060, y-.028, .026), at(.060, y-.028, .026), .014, 14)


def _fittings(m, p):
    _handle(m, p, _plane(0, 0, -.265), .126)
    for side in (-1, 1):
        _handle(m, p, lambda u, v, d: (side*(.372+d), v, -.047-side*u), .126)
    for front, y, offset in ((-.265, .216, .264), (-.242, .484, .242)):
        at = _plane(0, y, front)
        for side in (-1, 1):
            u = side*offset
            _panel(m, p["steel"], at, u, -.039, .077, .080, 0, .009, .009)
            _panel(m, p["rubber"], at, u, -.038, .064, .067, .009, .011)
            _panel(m, p["steel"], at, u, -.027, .025, .056, .011, .016)
            _rod(m, p["trim"], at(u, -.041, .014), at(u, -.041, .020), .016, 12)
            _panel(m, p["steel"], at, u, -.041, .043, .014, .020, .025)
            _panel(m, p["trim"], at, u, -.002, .043, .012, .009, .020)
            if y < .3:
                _panel(m, p["steel"], at, u, .020, .070, .035, 0, .009)
                _panel(m, p["trim"], at, u, .009, .030, .018, .009, .016)
                m.box(p["steel"], (u, y, .176), (.089, .071, .010))
                _rod(m, p["trim"], (u-.042, y, .183), (u+.042, y, .183), .009)


def _lid(m, p):
    lid = _plane(0, .490, .151, 8)

    def rear(u, v, d):
        return lid(-u, v, -.054-d)

    _shell(m, p, lambda u, v, d: lid(u, v+.204, d), .710, .408, (
        ("steel", -.054, .005, .009), ("trim", -.050, 0, .013),
        ("teal", -.038, 0, .013), ("trim", -.018, 0, .013),
        ("trim", -.002, 0, .013), ("trim", 0, .002, .012),
        ("rubber", 0, .012, .012), ("red", 0, .017, .011),
        ("red", -.004, .027, .009), ("foam", -.010, .032, .008)))
    for side in (-1, 1):
        x = side*.319
        _panel(m, p["steel"], lid, side*.242, .398, .067, .025, 0, .004)
        _panel(m, p["trim"], lid, side*.242, .395, .040, .012, .004, .011)
        hinge = side*.242
        _panel(m, p["steel"], rear, hinge, .026, .078, .050, 0, .006)
        m.box(p["steel"], (hinge, .461, .159), (.078, .048, .012))
        m.beam(p["steel"], (hinge, .474, .161), (hinge, .484, .205), .069, .006)
        _rod(m, p["trim"], (hinge-.041, .485, .209), (hinge+.041, .485, .209), .010)
        _panel(m, p["steel"], rear, side*.336, .204, .018, .348, 0, .005)
        _panel(m, p["rubber"], rear, side*.259, .237, .024, .242, 0, .008)
        a, b, c = (x, .458, -.083), (x, .577, .035), lid(-x, .221, .002)
        _rod(m, p["steel"], (x-.017, a[1], a[2]), (x+.017, a[1], a[2]), .012)
        m.beam(p["steel"], a, b, .010, .021)
        m.beam(p["trim"], b, c, .010, .021)
        _rod(m, p["steel"], (x-.010, b[1], b[2]), (x+.010, b[1], b[2]), .014)
        _panel(m, p["steel"], lid, -x, .220, .031, .060, -.010, .009)
        _panel(m, p["carbon"], lid, side*.345, .204, .012, .327, 0, .002)
    m._face(p["gold"], _circle(rear, 0, .204, .103, .001, 32))
    _letter_b(m, lambda x, y, d: rear((x-8)*.006, .204+(y-10)*.006, .002+d),
              p["carbon"], p["gold"])
    return lid


def _insert(m, p):
    # The rear flange rests in a scalloped foam saddle, even when viewed edge-on.
    arc = [(x, .620-.906*(.175**2-x*x)**.5) for x in
           (.158, .147, .130, .110, .080, .044, 0, -.044, -.080, -.110, -.130, -.147, -.158)]
    m.profile(p["carbon"], [(-.036, .436), (.290, .436),
                            *((.127+x, y) for x, y in arc)], -.078, .080)
    m.box(p["foam"], (-.048, .459, -.042), (.018, .046, .347))
    for x in (.017, .237):
        m.box(p["red"], (x, .469, -.088), (.036, .066, .020))
    # Three turns of mic cable in the second compartment, held by a tape wrap.
    previous = None
    for i in range(73):
        t = i*tau/24
        ring = [(-.186+(.102+.006*cos(a))*cos(t), .442+.011*i/24+.006*sin(a),
                 -.040+(.114+.006*cos(a))*sin(t)) for a in (k*tau/6 for k in range(6))]
        if previous:
            _join(m, p["rubber"], previous, ring)
        previous = ring
    m.box(p["red"], (-.084, .459, -.040), (.017, .047, .026))
    _rod(m, p["rubber"], (-.082, .445, -.042), (-.086, .447, -.178), .006)
    _rod(m, p["steel"], (-.086, .447, -.178), (-.086, .447, -.199), .011)
    _rod(m, p["gold"], (-.086, .447, -.199), (-.086, .447, -.214), .004)

    # Tapered stage microphone lying across the coil, with a bright grille seam.
    last = None
    for mat, t, radius in (("rubber", 0, .009), ("steel", .010, .013),
            ("carbon", .019, .013), ("foam", .136, .020), ("gold", .147, .021),
            ("rubber", .154, .021), ("steel", .164, .025), ("trim", .174, .031),
            ("steel", .186, .033), ("trim", .189, .035), ("steel", .193, .035),
            ("steel", .198, .032), ("steel", .211, .029), ("steel", .219, .020)):
        ring = [(-.272+.72*t+.694*radius*cos(a), .494+radius*sin(a),
                 -.136+.694*t-.72*radius*cos(a)) for a in (k*tau/12 for k in range(12))]
        if last:
            _join(m, p[mat], last, ring)
        else:
            m._face(p[mat], ring[::-1])
        last = ring
    m._face(p["steel"], last)


def _letter_b(m, at, ink, field):
    _print(m, ink, lambda x, y: at(x, y, 0),
           [(0, 0), (12, 0), (16, 3), (16, 8), (13, 10), (15, 12), (15, 17),
            (12, 20), (0, 20)])
    for y in (4, 12):
        _print(m, field, lambda x, v: at(x, v, .0005),
               [(5, y), (10, y), (11, y+1), (11, y+3), (10, y+4), (5, y+4)])


def _poster(m, p, lid):
    # A sunset over Luma Bay on the band's taped-up show print.
    def art(u, v, d=0):
        return lid(.042+u-.035*v, .066+v+.035*u, -.006+d)

    _panel(m, p["paper"], art, .126, .141, .252, .282, -.004, 0, .003, .001)
    _print(m, p["red"], lambda u, v: art(u, v, .0006),
           [(.010, .010), (.242, .010), (.242, .181), (.010, .181)])
    m._face(p["gold"], _circle(art, .147, .112, .055, .0011, 32))
    _print(m, p["teal"], lambda u, v: art(u, v, .0016),
           [(.010, .010), (.242, .010), (.242, .111), (.196, .090),
            (.160, .095), (.106, .065), (.074, .089), (.010, .127)])
    for i, (start, width) in enumerate(((.065, .135), (.097, .082), (.139, .040))):
        y = .059-.014*i
        _print(m, p["gold"], lambda u, v: art(u, v, .0021),
               [(start, y), (start+width, y), (start+width-.023, y+.005), (start+.012, y+.005)])

    # Condensed, slanted capitals cut directly into the print.
    def lettering(x, y, d=.0007):
        return art(.017+.00248*(x+.10*y), .201+.00277*y, d)

    for shape in (
        [(0, 0), (13, 0), (16, 3), (16, 9), (13, 12), (5, 12), (5, 16), (16, 16),
         (16, 20), (3, 20), (0, 17), (0, 10), (3, 8), (11, 8), (11, 4), (0, 4)],
        [(19, 0), (24, 0), (24, 20), (19, 20)],
        [(27, 0), (39, 0), (43, 4), (43, 16), (39, 20), (27, 20)],
        [(46, 0), (61, 0), (61, 4), (51, 4), (51, 8), (60, 8), (60, 12),
         (51, 12), (51, 16), (61, 16), (61, 20), (46, 20)]):
        _print(m, p["carbon"], lettering, shape)
    _print(m, p["paper"], lambda x, y: lettering(x, y, .0012),
           [(32, 4), (37, 4), (38, 5), (38, 15), (37, 16), (32, 16)])
    _letter_b(m, lambda x, y, d: lettering(x+70, y, .0007+d), p["red"], p["paper"])
    for x, y in ((.019, .274), (.231, .012)):
        _print(m, p["gold"], lambda u, v: art(x+u, y+v, .003),
               [(-.045, -.012), (.033, .027), (.045, .008), (-.036, -.030)])


def _labels(m, p):
    # The shop's yellow record-centre mark, plus the tour colour code.
    at = _plane(.165, .125, -.266)
    m._face(p["gold"], _circle(at, 0, 0, .048, 0, 24))
    _letter_b(m, lambda x, y, d: at((x-8)*.0029, (y-10)*.0029, .0008+d),
              p["carbon"], p["gold"])
    for i, mat in enumerate(("red", "gold", "teal")):
        _print(m, p[mat], lambda x, y: (-.111-.026*i-x, .088+y, -.266),
               [(0, 0), (.020, 0), (.050, .075), (.030, .075)])

    # Torn gaffer tape with Lea's signature and a drawn heart.
    at = _plane(0, .403, -.244)
    _print(m, p["gold"], lambda u, v: at(u, v+.07*u, 0),
           [(-.124, -.033), (.120, -.033), (.112, -.021), (.123, -.016),
            (.118, .033), (-.118, .033), (-.114, .014), (-.122, .007)])
    for stroke in (
        [(-.092, -.021), (-.065, .018), (-.053, .013), (-.091, -.021), (-.049, -.017)],
        [(-.056, -.013), (-.025, -.003), (-.033, .004), (-.046, -.002),
         (-.049, -.013), (-.040, -.018), (-.017, -.009)],
        [(.012, .003), (.002, .008), (-.011, -.002), (-.014, -.013), (-.006, -.015),
         (.014, .006), (.008, -.012), (.033, -.003)]):
        for a, b in zip(stroke, stroke[1:]):
            m.beam(p["carbon"], at(*a, .001), at(*b, .001), .002, .0035)
    _print(m, p["red"], lambda u, v: at(u, v, .001),
           [(.070, -.016), (.050, .009), (.053, .018), (.063, .021), (.071, .012),
            (.082, .023), (.093, .020), (.095, .009)])


def build(m):
    p = _palette(m)
    _cases(m, p)
    _fittings(m, p)
    _insert(m, p)
    _poster(m, p, _lid(m, p))
    _labels(m, p)


def _flange(m, p, reel, back, front):
    """Three radiused windows cut right through each spun aluminium cheek."""
    def circle(r, d):
        return _circle(reel, 0, 0, r, d, 48)

    _join(m, p["steel"], circle(.175, back), circle(.175, front-.002))
    _join(m, p["reel"], circle(.175, front-.002), circle(.173, front))
    _join(m, p["trim"], circle(.060, front), circle(.060, back))
    for k in range(3):
        mid = tau*(13+16*k)/48

        def point(r, angle, d):
            return reel(r*cos(mid+angle), r*sin(mid+angle), d)

        def sector(d, rim):
            half = tau/6
            return ([point(rim, (i-8)*half/8, d) for i in range(17)] +
                    [point(.112, half, d)] +
                    [point(.060, (8-i)*half/8, d) for i in range(17)] +
                    [point(.112, -half, d)])

        def window(d, inset):
            outer, inner = [], []
            for i in range(-8, 9):
                turn = (-1 if i < 0 else 1)*(1-inset*12)
                r = (.011, .002, 0)[min(8-abs(i), 2)]
                outer.append(point(.151-r-inset, turn*min(abs(i)*.111, .803 + .037*(abs(i)-7)), d))
                inner.append(point(.076+r+inset, turn*min(abs(i)*.084, .605), d))
            return outer+[point(.112, .744-inset*9, d)]+inner[::-1]+[point(.112, -.744+inset*9, d)]

        mouth = window(front, 0)
        throat = window(front-.0015, .0017)
        opening = window(back, .0017)
        _join(m, p["reel"], sector(front, .173), mouth)
        _join(m, p["trim"], mouth, throat)
        _join(m, p["steel"], throat, opening)
        _join(m, p["reel"], opening, sector(back, .175))


def build_extension(m):
    # Removable 14-inch master. The case and both cheeks share a single pivot.
    p = _palette(m)
    reel = _plane(.127, .632, .061, 25)
    _flange(m, p, reel, -.030, -.025)
    _flange(m, p, reel, .025, .030)

    def circle(r, d):
        return _circle(reel, 0, 0, r, d, 48)

    # The oxide pack sits between the flanges. A short red leader wraps its rim.
    _join(m, p["tape"], circle(.060, -.024), circle(.140, -.024))
    _join(m, p["tape"], circle(.140, -.024), circle(.140, .024))
    _join(m, p["tape"], circle(.136, .024), circle(.060, .024))
    _join(m, p["red"], circle(.140, .024), circle(.136, .024))
    for r in (.090, .104, .120, .128):
        a, b = circle(r, .0243), circle(r+.0013, .0243)
        for i in range(48):
            if (i-6) % 16 < 11:
                m.quad(p["rubber"], a[i], b[i], b[(i+1) % 48], a[(i+1) % 48])

    # Keyed NAB hub with a real open bore and a pressed two-colour label.
    def bore(d):
        return [reel(r*cos(i*tau/48), r*sin(i*tau/48), d)
                for i in range(48) for r in [.033 if i % 16 in (0, 1, 15) else .027]]

    _join(m, p["steel"], bore(-.030), circle(.060, -.030))
    _join(m, p["steel"], circle(.060, -.030), circle(.060, .030))
    _join(m, p["trim"], circle(.060, .030), circle(.058, .033))
    _join(m, p["red"], circle(.058, .033), circle(.053, .033))
    _join(m, p["gold"], circle(.053, .033), circle(.036, .033))
    _join(m, p["trim"], circle(.036, .033), bore(.033))
    _join(m, p["steel"], bore(.033), bore(-.030))
    for k in range(3):
        angle = tau*(k/3+5/48)
        u, v = .068*cos(angle), .068*sin(angle)
        m._face(p["steel"], _circle(reel, u, v, .0057, .0305, 10))
        m._face(p["trim"], _circle(reel, u, v, .0036, .0310, 8))
