"""Clifftop 4×4, a short coast-road utility with a bolt-on glassfibre hardtop."""
from math import cos, exp, pi, sin, sqrt, tau

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import divisions, lerp, parametric, smooth


SPEC = dict(
    id="clifftop_4x4", name="Clifftop 4×4", category="suv",
    length=3.77, width=1.87, height=1.86, radius=.399, tire=.258,
    axles=(-1.113, 1.005), track=1.543, clearance=.383, arch_radius=.464,
    paint="#71764b", accent="#e6dbbd", trim="#927b59",
    rim=(6, .515, "steel"), rim_color="#c5beaa", arch_material="rubber",
    seats=(.105, .935), doors=(-.514, .519), pillars=(.519,),
    windshield_end=-.478, rear_glass_start=1.437, side_glass_end=1.359,
    front_plate_y=.688, rear_plate_y=.687, plate_text="CLF274",
    body=[
        (-1.782, .721, .977, 1.015), (-1.694, .758, 1.001, 1.052),
        (-1.485, .779, 1.007, 1.089), (-1.113, .785, 1.024, 1.118),
        (-.760, .797, 1.055, 1.145), (-.645, .807, 1.111, 1.150),
        (-.539, .825, 1.138, 1.159), (.470, .820, 1.126, 1.149),
        (.681, .831, 1.135, 1.152), (1.005, .837, 1.138, 1.156),
        (1.390, .827, 1.132, 1.151), (1.557, .797, 1.108, 1.137),
    ],
    cabin=[
        (-.649, 1.114, 1.150, .751, .741), (-.608, 1.126, 1.302, .754, .735),
        (-.546, 1.136, 1.542, .759, .725), (-.478, 1.139, 1.796, .763, .712),
        (-.407, 1.139, 1.825, .765, .708), (-.245, 1.137, 1.832, .767, .707),
        (.534, 1.129, 1.837, .771, .714), (1.312, 1.135, 1.832, .772, .710),
        (1.437, 1.132, 1.813, .766, .709), (1.466, 1.127, 1.639, .763, .722),
        (1.502, 1.120, 1.385, .757, .733), (1.538, 1.114, 1.138, .748, .738),
    ],
)


def flank(z, t):
    door = smooth(-.65, -.49, z) * (1 - smooth(.46, .63, z))
    return .014 * exp(-((t - .73) / .12) ** 2) - door * .024 * exp(-((t - .46) / .19) ** 2)


def _clipped(w, h, cut):
    return [(-w + cut, -h), (w - cut, -h), (w, -h + cut), (w, h - cut),
            (w - cut, h), (-w + cut, h), (-w, h - cut), (-w, -h + cut)]


def _hardtop(g):
    start, end = g.header, g.backlight
    zs = divisions([start, -.37, -.11, .65, 1.10, 1.33, end, *(
        z for z in g.cabin.z if start < z < end)], .18)
    us = [-1, -.92, -.74, -.51, -.466, -.42, -.375, 0,
          .375, .42, .466, .51, .74, .92, 1]

    def cap(z, u):
        run = smooth(-.37, -.11, z) * (1 - smooth(1.10, 1.33, z))
        bead = smooth(.375, .42, abs(u)) * (1 - smooth(.466, .51, abs(u)))
        return g.cabin_top(z, u, .011 + .012 * run * bead)

    parametric(g, "accent", zs, us, cap, (0, 1, 0))
    for z, facing in ((start, -1), (end, 1)):
        for u, v in zip(us, us[1:]):
            g.quad("accent", cap(z, u), cap(z, v), g.cabin_top(z, v, -.008),
                   g.cabin_top(z, u, -.008), (0, .1, facing))

    # The roof edge turns down over a rubber bead. The side shell behind the
    # doors has an actual opening onto the shared glass, with radiused corners.
    for side in (-1, 1):
        outward = (side, 0, 0)
        last = None
        for z in zs:
            x, y, zz = cap(z, side)
            row = [(x + side * dx, y + dy, zz) for dx, dy in
                   ((0, 0), (.020, -.002), (.028, -.010), (.028, -.038),
                    (.024, -.046), (.009, -.047), (.004, -.038))]
            if last:
                for j, mat in enumerate(("accent", "accent", "accent", "accent", "rubber", "rubber")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1],
                           (side if j else 0, 1 if j < 2 else (-.4 if j >= 4 else 0), 0))
            last = row

        def wall(z, t, gap):
            return g.cabin_side(z, t, side, gap)

        front, back = .510, 1.340
        outer = [(front, 0), (back, 0), (back, 0), (back, 1),
                 (back, 1), (front, 1), (front, 1), (front, 0)]
        opening = [(.645, .155), (1.242, .155), (1.286, .222), (1.286, .753),
                   (1.235, .826), (.649, .826), (.600, .754), (.600, .224)]
        for i in range(len(opening)):
            j = (i + 1) % len(opening)
            patch(g, "accent", [outer[i], outer[j], opening[j], opening[i]],
                  wall, .011, outward, max_step=.16)
        stripe(g, "rubber", opening, .029, wall, .016, outward, max_step=.095, closed=True)
        parametric(g, "accent", [back, 1.392, 1.437, 1.466, 1.502, g.tailglass],
                   [0, .23, .53, .78, 1], lambda z, t: wall(z, t, .011), outward)
        stripe(g, "dark", [(front, .020), (1.334, .020), (1.468, .020)],
               .019, wall, .015, outward)


def _fender(g, axle, side):
    r, arch = SPEC["radius"], g.arch
    offsets = [-.600, -.570, -.534, -.494, *(-arch * cos(pi * i / 20) for i in range(21)),
               .492, .525, .550, .572]
    rows = []
    for offset in offsets:
        z = axle + offset
        low = r + sqrt(max(0, arch * arch - offset * offset))
        lead = smooth(-.600, -.353, offset)
        trail = 1 - smooth(.323, .572, offset)
        top = max(low + .064, .574 + (.402 if axle < 0 else .415) * lead * trail)
        root = abs(g.side_point(z, top, side)[0])
        wing = smooth(-.600, -.460, offset) * (1 - smooth(.438, .572, offset))
        edge = lerp(root + .023, .933, wing)
        front_z = g.side_point(z, top, side)[2]
        lower_z = g.side_point(z, low, side)[2]
        rows.append([
            (side * (root - .010), top - .003, front_z),
            (side * lerp(root, edge, .26), top + .006, front_z),
            (side * (edge - .017), top + .006, front_z),
            (side * (edge - .002), top - .006, front_z),
            (side * edge, top - .041, front_z),
            (side * (edge + .002), low + .025, lower_z),
            (side * (edge - .005), low + .005, lower_z),
            (side * (edge - .021), low + .002, lower_z),
            g.side_point(z, low + .002, side, -.007),
        ])
    sections = [("paint", (side * .1, 1, 0)), ("paint", (0, 1, 0)), ("paint", (side, .8, 0)),
                ("paint", (side, .2, 0)), ("paint", (side, 0, 0)), ("rubber", (side, -.2, 0)),
                ("rubber", (side, -1, 0)), ("rubber", (0, -1, 0))]
    for a, b in zip(rows, rows[1:]):
        for i, (mat, normal) in enumerate(sections):
            g.quad(mat, a[i], b[i], b[i + 1], a[i + 1], normal)
    for row, facing in ((rows[0], -1), (rows[-1], 1)):
        for i in range(1, len(row) - 1):
            g.tri("paint", row[0], row[i], row[i + 1], (0, 0, facing))


def _bonnet(g):
    # The narrow bonnet lid stands above the fixed wings. A downturned side
    # flange and a rolled nose complete its section on all four sides.
    stations = [(-1.772, .502, .024), (-1.694, .525, .047), (-1.485, .533, .060),
                (-1.11, .550, .056), (-.830, .579, .038), (-.736, .587, .018)]
    last = None
    for z, width, rise in stations:
        section = [(-1, .07), (-.987, .79), (-.939, .97), (-.66, 1), (0, 1),
                   (.66, 1), (.939, .97), (.987, .79), (1, .07)]
        row = [g.deck_point(z, x * width, height * rise + .002) for x, height in section]
        if last:
            for i in range(len(row) - 1):
                g.quad("paint", last[i], row[i], row[i + 1], last[i + 1],
                       (section[i][0] if i in (0, 7) else 0, 1, 0))
        if z in (stations[0][0], stations[-1][0]):
            for a, b in zip(row, row[1:]):
                g.quad("paint", a, b, g.deck_point(z, b[0]), g.deck_point(z, a[0]),
                       (0, 0, -1 if last is None else 1))
        last = row
    for side in (-1, 1):
        skin = deck_surface(g, side)
        stripe(g, "dark", [(z, width + .004) for z, width, _ in stations], .009,
               skin, .003, (0, 1, 0))
        # A flush cowl vent and an over-centre hook hold each side of the bonnet.
        vent = [(-.725, .132), (-.675, .138), (-.680, .532), (-.729, .540)]
        patch(g, "dark", vent, skin, .005, (0, 1, 0))
        for x in (.189, .277, .365, .453):
            stripe(g, "paint", [(-.724, x), (-.679, x + .014)], .013,
                   skin, .011, (0, 1, 0))
        z = -1.040
        a = g.deck_point(z, side * .622, .001)
        b = g.deck_point(z, side * .571, .034)
        c = g.deck_point(z, side * .551, .053)
        g.box("metal", a, (.052, .017, .080), .004)
        g.cylinder("rubber", a, b, .017, 8)
        g.beam("metal", b, c, .009)


def _bumper(g, end):
    rowset = []
    for x in (-.897, -.847, -.690, -.438, 0, .438, .690, .847, .897):
        tuck = smooth(.52, .9, abs(x))
        low, high = .415 + .070 * tuck, .590 + .028 * tuck
        z = g.end_point(end, x, .53, .113 - .061 * tuck)[2]
        rowset.append([(x, y, z + end * depth) for y, depth in
                       ((low + .022, -.131), (low, -.085), (low, -.022), (low + .021, 0),
                        (high - .016, 0), (high, -.019), (high, -.119), (high - .024, -.138))])
    section = [("dark", (0, -1, -end)), ("dark", (0, -1, 0)), ("dark", (0, -.5, end)),
               ("#484b45", (0, 0, end)), ("#5c5f55", (0, .5, end)), ("#5c5f55", (0, 1, 0)),
               ("dark", (0, .4, -end)), ("dark", (0, 0, -end))]
    for a, b in zip(rowset, rowset[1:]):
        for i, (mat, normal) in enumerate(section):
            j = (i + 1) % len(section)
            g.quad(mat, a[i], b[i], b[j], a[j], normal)
    for row, side in ((rowset[0], -1), (rowset[-1], 1)):
        for i in range(1, len(row) - 1):
            g.tri("dark", row[0], row[i], row[i + 1], (side, 0, 0))
    for side in (-1, 1):
        x = side * .457
        _, _, z = g.end_point(end, x, .53, .110)
        g.box("dark", (x, .509, z), (.086, .090, .041), .008)
        # Bent recovery eye has a clear opening and two feet welded to the face.
        path = [(-.024, .509, .012), (-.028, .478, .042), (-.021, .447, .047),
                (.021, .447, .047), (.028, .478, .042), (.024, .509, .012)]
        for a, b in zip(path, path[1:]):
            g.cylinder("#ab8662", (x + a[0], a[1], z + end * a[2]),
                       (x + b[0], b[1], z + end * b[2]), .011, 8)


def _nose(g):
    face, forward = end_surface(g, -1), (0, 0, -1)
    grille = [(-.348, -.066), (-.308, -.107), (.308, -.107), (.348, -.066),
              (.364, .070), (.332, .103), (-.332, .103), (-.364, .070)]
    end_inset(g, -1, 1, 0, .877, grille,
              [(.991, .970, .015, "dark"), (.965, .88, .024, "metal"),
               (.935, .78, .010, "dark")], "rubber", max_step=.14)
    for dy in (-.051, -.017, .017, .051):
        half = .305 + .060 * dy
        stripe(g, "#757b6e", [(-half, .877 + dy), (0, .877 + dy), (half, .877 + dy)],
               .012, face, .023, forward)
    for side in (-1, 1):
        sf = end_surface(g, -1, side)
        end_inset(g, -1, side, .548, .885, ellipse(.110, .108),
                  [(.994, .994, .017, "dark"), (.920, .920, .030, "paint"),
                   (.830, .830, .035, "metal"), (.760, .760, .022, "dark"),
                   (.716, .716, .023, "#acb6af")], "lamp")
        for xoff in (-.034, 0, .034):
            rise = .045 if xoff else .051
            stripe(g, "#c1cec8", [(.548 + xoff, .885 - rise), (.548 + xoff, .885 + rise)],
                   .006, sf, .025, forward)
        end_inset(g, -1, side, .550, .745, _clipped(.080, .024, .009),
                  [(.97, .94, .016, "dark"), (.90, .78, .025, "metal"),
                   (.84, .68, .029, "amber")], "amber")
    crest = [(-.054, .928), (0, .951), (.054, .928), (.049, .890), (0, .871), (-.049, .890)]
    patch(g, "metal", crest, face, .030, forward)
    patch(g, "paint", [(x * .85, .910 + (y - .910) * .81) for x, y in crest], face, .033, forward)
    stripe(g, "accent", [(-.030, .903), (-.005, .925), (.013, .913), (.029, .921)],
           .007, face, .036, forward)


def _door(g, side):
    wall, outward = side_surface(g, side), (side, 0, 0)
    z = SPEC["doors"][0]
    for y in (.668, .969):
        leaves = [[(-.069, -.023), (-.018, -.032), (.001, -.018), (.001, .020), (-.069, .026)],
                  [(.006, -.018), (.038, -.027), (.106, -.015), (.106, .012), (.034, .031), (.006, .020)]]
        for leaf in leaves:
            shape = [(z + u, y + v) for u, v in leaf]
            patch(g, "dark", shape, wall, .011, outward)
            patch(g, "#999782", [(z + u * .94, y + v * .83) for u, v in leaf], wall, .016, outward)
        pin = z + .004
        g.cylinder("metal", wall(pin, y - .047, .020), wall(pin, y + .047, .020), .014, 10)
        for u in (-.049, .083):
            g.cylinder("dark", wall(z + u, y, .014), wall(z + u, y, .019), .008, 6)
    # Bent tubular sill guard, with a perforated tread at the centre of the door.
    for z in (-.356, .355):
        g.beam("dark", wall(z, .431, -.015), (side * .874, .403, z), .019)
    g.box("dark", (side * .865, .422, .017), (.121, .039, .822), .012)
    g.beam("dark", (side * .915, .417, -.383), (side * .915, .417, .422), .018)
    for z in (-.270, -.135, 0, .135, .270):
        g.box("#737467", (side * .863, .444, z), (.080, .006, .038), .002)


def _spare(g):
    # The spare has a shallow pressed rim seen through six scalloped vents,
    # and two staggered rows of lugs carried around both tread shoulders.
    cx, cy, base_z = .077, 1.162, 1.598

    def wheel(r, theta, depth):
        return cx + r * cos(theta), cy + r * sin(theta), base_z + depth

    def bands(profile, mat):
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            for i in range(36):
                a, b = tau * i / 36, tau * (i + 1) / 36
                normal = ((z1 - z0) * cos(a), (z1 - z0) * sin(a), r0 - r1)
                g.quad(mat, wheel(r0, a, z0), wheel(r0, b, z0),
                       wheel(r1, b, z1), wheel(r1, a, z1), normal)

    for x in (-.125, .266):
        g.beam("dark", (x, .991, 1.530), (cx, cy, base_z + .078), .032)
        g.beam("dark", (x, 1.104, 1.513), (cx, cy, base_z + .078), .027)
    bands([(.200, .016), (.312, .012), (.367, .029), (.390, .050),
           (.397, .071), (.397, .182), (.389, .203), (.366, .224),
           (.305, .243), (.243, .249), (.201, .244)], "rubber")
    for row in range(2):
        for i in range(24):
            angle = tau * (i + .43 * row) / 24
            start = .056 + .067 * row
            sweep = .036 if row else -.036
            outline = [(-.066, start), (.055, start), (.055 + sweep, start + .064),
                       (-.066 + sweep, start + .064)]
            top = [wheel(.404, angle + a, z) for a, z in outline]
            foot = [wheel(.392, angle + a, z) for a, z in outline]
            g.quad("rubber", *top, (cos(angle), sin(angle), 0))
            for j, normal in enumerate(((0, 0, -1), (-sin(angle), cos(angle), 0),
                                        (0, 0, 1), (sin(angle), -cos(angle), 0))):
                k = (j + 1) % 4
                g.quad("rubber", top[j], top[k], foot[k], foot[j], normal)
    rim = SPEC["rim_color"]
    bands([(.206, .243), (.202, .252), (.193, .253), (.183, .225), (.174, .221)], rim)
    bands([(.202, .110), (.202, .239)], "dark")
    g.cylinder("dark", (cx, cy, base_z + .106), (cx, cy, base_z + .123), .202, 30)
    for i in range(6):
        ring = []
        for f, inner, outer in ((-.50, .141, .141), (-.28, .141, .141), (-.18, .120, .159),
                                (0, .115, .163), (.18, .120, .159), (.28, .141, .141), (.50, .141, .141)):
            a = tau * (i + f) / 6
            ring.append([wheel(.071, a, .249), wheel(inner, a, .222), wheel(outer, a, .218),
                         wheel(.174, a, .221)])
        for j, (a, b) in enumerate(zip(ring, ring[1:])):
            for k in (0, 2):
                g.quad(rim, a[k], b[k], b[k + 1], a[k + 1], (0, 0, 1))
            if j in (0, 5):
                g.quad(rim, a[1], b[1], b[2], a[2], (0, 0, 1))
        a = tau * i / 6
        g.cylinder("metal", wheel(.082, a, .238), wheel(.082, a, .253), .009, 6)
    g.cylinder(rim, (cx, cy, base_z + .229), (cx, cy, base_z + .249), .073, 24)
    g.cylinder("dark", (cx, cy, base_z + .249), (cx, cy, base_z + .264), .040, 12)


def _tail(g):
    face = end_surface(g, 1)
    gate = [(-.618, 1.104), (-.620, .782), (-.597, .652), (-.563, .623),
            (.560, .623), (.616, .666), (.618, 1.102)]
    stripe(g, "dark", gate, .011, face, .007, (0, 0, 1))
    for y in (.767, 1.047):
        for x in (.565, .642):
            cx, cy, z = face(x, y, .012)
            g.box("#888776", (cx, cy, z), (.080, .048, .021), .005)
        g.cylinder("metal", face(.601, y - .040, .023), face(.601, y + .040, .023), .012, 10)
    cx, cy, z = face(-.498, 1.019, .025)
    g.box("dark", (cx, cy, z), (.106, .047, .027), .008)
    g.beam("metal", face(-.541, 1.030, .039), face(-.455, 1.030, .039), .008)
    for side in (-1, 1):
        end_inset(g, 1, side, .706, .906, _clipped(.065, .132, .016),
                  [(.975, .98, .020, "rubber"), (.875, .943, .033, "metal"),
                   (.825, .909, .034, "dark")], "dark")
        for cy, h, mat in ((.965, .047, "brake"), (.891, .019, "amber"), (.831, .029, "reverse_lens")):
            end_inset(g, 1, side, .706, cy, _clipped(.047, h, .006),
                      [(.975, .970, .037, "dark"), (.916, .867, .047, mat)],
                      mat, base_gap=.034)
    _spare(g)


def detail(g):
    _hardtop(g)
    _bonnet(g)
    _nose(g)
    for side in (-1, 1):
        for axle in SPEC["axles"]:
            _fender(g, axle, side)
        _door(g, side)
    _tail(g)
    for end in (-1, 1):
        _bumper(g, end)
