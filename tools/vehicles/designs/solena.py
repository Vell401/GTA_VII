"""Solena De Luxe, a long-wheelbase hardtop with a pearl roof and canted tail fins."""
from math import exp, hypot

from coachwork import deck_surface, ellipse, end_inset, end_surface, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, samples


SPEC = dict(
    id="solena", name="Solena De Luxe", category="classic",
    length=5.38, width=2.014, height=1.526, radius=.356, tire=.211,
    axles=(-1.566, 1.474), track=1.695, rim=(14, .574, "turbine"),
    paint="#74c9bf", accent="#f1e7ce", trim="#d9cdb5", rim_color="chrome",
    clearance=.224, arch_radius=.406, windshield_end=-.503, rear_glass_start=.835,
    side_glass_end=1.204, pillars=[], seat_style="touring",
    seats=(-.031, .823), doors=(-.754, .644), plate_text="SLA057",
    front_plate_y=.324, rear_plate_y=.648,
    body=[
        (-2.565, .849, .922, .950), (-2.465, .912, .975, .999),
        (-2.216, .962, 1.010, 1.042), (-1.805, .987, 1.049, 1.068),
        (-1.494, .985, 1.056, 1.071), (-1.071, .965, 1.034, 1.057),
        (-.756, .954, 1.009, 1.037), (-.235, .943, .969, 1.006),
        (.383, .951, .940, .965), (.856, .976, .949, .970),
        (1.238, .996, .981, .985), (1.541, 1.007, 1.005, .997),
        (1.872, 1.001, 1.024, .989), (2.188, .984, 1.034, .970),
        (2.448, .951, 1.040, .931), (2.566, .921, 1.034, .911),
    ],
    cabin=[
        (-.846, 1.022, 1.033, .820, .814), (-.773, 1.014, 1.132, .831, .807),
        (-.661, 1.006, 1.339, .844, .791), (-.503, .996, 1.478, .851, .766),
        (-.375, .986, 1.502, .857, .758), (-.073, .966, 1.519, .861, .759),
        (.314, .947, 1.521, .858, .758), (.601, .946, 1.510, .852, .751),
        (.835, .951, 1.470, .845, .741), (1.003, .960, 1.369, .833, .737),
        (1.182, .977, 1.174, .813, .758), (1.343, .991, .998, .787, .782),
    ],
)


def flank(z, t):
    shoulder = .059 * exp(-((z + 1.57) / .77) ** 2) + .067 * exp(-((z - 1.52) / .73) ** 2)
    return shoulder * exp(-((t - .77) / .20) ** 2) - .031 * exp(-((t - .37) / .22) ** 2)


SPEAR = Profile([
    (-2.211, .880, .879), (-1.826, .893, .865), (-1.299, .898, .852),
    (-.688, .882, .817), (-.265, .856, .747), (.076, .840, .684),
    (.338, .853, .663), (.593, .885, .684), (.873, .924, .712),
    (1.164, .946, .764), (1.461, .965, .804), (1.827, .982, .838),
    (2.182, .998, .876), (2.490, 1.009, .925),
])


def _side_spear(g, side):
    skin = side_surface(g, side)
    top_edge, lower_edge = [], []
    last = None
    for z in divisions(SPEAR.z, .092):
        high, low = SPEAR(z)
        row = [skin(z, lerp(low, high, t), .009) for t in (0, .35, .68, 1)]
        if last:
            for a, b, c, d in zip(last, last[1:], row[1:], row):
                g.quad("accent", a, b, c, d, (side, 0, 0))
        top_edge.append((z, high))
        lower_edge.append((z, low))
        last = row
    stripe(g, "chrome", top_edge, .017, skin, .014, (side, 0, 0))
    stripe(g, "chrome", lower_edge, .012, skin, .014, (side, 0, 0))
    for z in SPEC["doors"]:
        high, low = SPEAR(z)
        crease = z + (.007 if z > 0 else -.007)
        stripe(g, "dark", [(crease, low), (crease, high)], .007, skin, .017, (side, 0, 0))


def _greenhouse(g):
    roof_stations = divisions([g.header, g.backlight] +
                              [z for z in g.cabin.z if g.header < z < g.backlight], .105)
    parametric(g, "accent", roof_stations, samples(-1, 1, .2),
               lambda z, u: g.cabin_top(z, u, .005), (0, 1, 0))
    for side in (-1, 1):
        # Carry the front glass around the corners to the reverse-raked hardtop pillars.
        stations = divisions([g.cowl + .032, g.header - .030] +
                             [z for z in g.cabin.z if g.cowl + .032 < z < g.header - .030], .078)
        for za, zb in zip(stations, stations[1:]):
            def glass_corner(z):
                return ([g.cabin_top(z, side * u, .005) for u in (.913, .962, 1)] +
                        [g.cabin_side(z, t, side, .005) for t in (.952, .886)])
            old, row = glass_corner(za), glass_corner(zb)
            for j in range(len(row) - 1):
                g.quad("glass", old[j], row[j], row[j + 1], old[j + 1], (side, 1, 0))
        dogleg = [g.cabin_side(z, t, side, .008) for z, t in
                  ((-.363, .017), (-.368, .16), (-.399, .39), (-.459, .75), (g.header, 1))]
        for a, b in zip(dogleg, dogleg[1:]):
            g.beam("chrome", a, b, .015)
        divider = [g.cabin_side(-.168 - .052 * t, t, side, .009) for t in (0, .5, .99)]
        for a, b in zip(divider, divider[1:]):
            g.beam("metal", a, b, .006)
        for path in ([g.cabin_side(z, 1, side, .003) for z in roof_stations],
                     [g.cabin_side(z, 0, side, .005) for z in divisions(g.cabin.z, .13)]):
            for a, b in zip(path, path[1:]):
                g.beam("chrome", a, b, .009)


FENDER = Profile([
    (-2.565, .685, .128, .025), (-2.473, .697, .144, .063),
    (-2.213, .722, .139, .069), (-1.793, .754, .107, .056),
    (-1.382, .777, .066, .027), (-.973, .794, .015, .001),
])


def _bonnet(g, side):
    def stamping(z, t):
        cx, width, rise = FENDER(z)
        return g.deck_point(z, side * (cx + t * width), rise * (1 - t * t) ** 2)
    parametric(g, "paint", divisions(FENDER.z, .12), samples(-1, 1, .25),
               stamping, (0, 1, 0))
    front = FENDER.z[0]
    for a, b in zip(samples(-1, 1, .25), samples(-1, 1, .25)[1:]):
        p, q = stamping(front, a), stamping(front, b)
        g.quad("paint", p, q, g.deck_point(front, q[0]), g.deck_point(front, p[0]), (0, 0, -1))
    stripe(g, "dark", [(-2.488, .364), (-2.398, .496), (-2.125, .530),
                       (-1.623, .539), (-1.114, .568), (-.897, .627)],
           .0065, deck_surface(g, side), .005, (0, 1, 0))


def _bumper(g, end):
    y = .466 if end < 0 else .474
    tip = g.front if end < 0 else g.rear
    w = g.body(tip)[0]
    # The flat centre section rolls into both bumper irons and around each fender.
    section = [(-.017, .045), (.008, .062), (.052, .056), (.078, .030),
               (.080, -.013), (.058, -.048), (.011, -.060), (-.017, -.042)]
    for side in (-1, 1):
        path = [g.end_point(end, side * w * u, y + .021 * u * u, .011)
                for u in (0, .33, .64, .83, .924)]
        path += [g.side_point(tip - end * d, y + h, side, .009) for d, h in
                 ((.010, .025), (.084, .031), (.212, .042), (.365, .059))]
        last = None
        for i, p in enumerate(path):
            a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
            dx, dz = (b[0] - a[0], b[2] - a[2]) if i else (side, 0)
            span = hypot(dx, dz)
            nx, nz = -side * end * dz / span, side * end * dx / span
            scale = (.86, .48, .11)[i - len(path) + 3] if i >= len(path) - 3 else 1
            row = [(p[0] + nx * depth * scale, p[1] + h * scale,
                    p[2] + nz * depth * scale) for depth, h in section]
            if last:
                for j, (d, h) in enumerate(section):
                    k = (j + 1) % len(row)
                    g.quad("chrome", last[j], row[j], row[k], last[k],
                           (nx * (d + section[k][0]), h + section[k][1], nz * (d + section[k][0])))
            last = row
        for j in range(1, len(last) - 1):
            g.tri("metal", last[0], last[j], last[j + 1], (0, 0, -end))


def _nose(g):
    front = (0, 0, -1)
    mouth = [(-.606, .015), (-.592, .068), (-.504, .102), (-.261, .132),
             (0, .137), (.261, .132), (.504, .102), (.592, .068), (.606, .015),
             (.556, -.048), (.417, -.086), (.182, -.116), (0, -.119),
             (-.182, -.116), (-.417, -.086), (-.556, -.048)]
    end_inset(g, -1, 1, 0, .659, mouth, [(1, 1, .024, "metal"),
              (.963, .888, .049, "chrome"), (.929, .806, .018, "metal")], "dark")
    for i in range(-5, 6):
        x = i * .093
        taper = abs(i) / 5
        low, high = .558 + .049 * taper ** 1.6, .778 - .040 * taper ** 2
        rows = []
        for t, w, depth in ((0, .010, .042), (.16, .016, .053),
                            (.77, .029, .067), (1, .026, .043)):
            y = lerp(low, high, t)
            rows.append([g.end_point(-1, x + dx, y, gap) for dx, gap in
                         ((-w, .023), (-w * .57, depth - .005), (w * .19, depth),
                          (w, .028))])
        for a, b in zip(rows, rows[1:]):
            for j in range(3):
                g.quad("chrome", a[j], b[j], b[j + 1], a[j + 1], front)
        for row, up in ((rows[0], -1), (rows[-1], 1)):
            g.quad("metal", *row, (0, up, 0))
    for side in (-1, 1):
        skin = end_surface(g, -1, side)
        cx, cy = .695, .796
        end_inset(g, -1, side, cx, cy, ellipse(.123, .115, 24),
                  [(1, .99, .027, "paint"), (.951, .952, .049, "chrome"),
                   (.865, .865, .051, "chrome"), (.802, .804, .039, "dark"),
                   (.742, .741, .051, "metal")], "lamp")
        for dx in (-.053, -.025, .025, .053):
            h = .073 * (1 - (dx / .084) ** 2) ** .5
            stripe(g, "#c8d6d3", [(cx + dx * .87, cy - h), (cx + dx, cy),
                                  (cx + dx * .87, cy + h)], .0045, skin, .053, front)
        end_inset(g, -1, side, .707, .600, ellipse(.074, .036, 16),
                  [(1, 1, .024, "chrome"), (.80, .69, .031, "metal")], "amber")
        guard = [(-.037, -.146), (.012, -.152), (.048, -.105), (.062, -.004),
                 (.057, .104), (.039, .153), (.009, .174), (-.027, .155),
                 (-.048, .095), (-.058, -.031), (-.053, -.103)]
        end_inset(g, -1, side, .410, .486, guard, [(1, 1, .046, "metal"),
                  (.90, .97, .089, "chrome"), (.615, .869, .137, "chrome"),
                  (.236, .56, .158, "chrome")], "chrome", max_step=.078)
        _bonnet(g, side)
    _bumper(g, -1)


FIN = Profile([
    (.876, .861, .040, .007, .000), (1.115, .868, .079, .044, .002),
    (1.410, .874, .105, .121, .006), (1.731, .864, .122, .222, .014),
    (2.038, .846, .127, .307, .028), (2.304, .829, .125, .374, .047),
    (2.491, .804, .122, .412, .066), (2.566, .787, .115, .421, .080),
])
FIN_SECTION = Profile([
    (0, -1, 1), (.15, -.81, .96), (.46, -.54, .87), (.75, -.29, .75),
    (.91, -.060, .62), (1, .220, .480),
])


def _tail_fin(g, side):
    def point(z, u, t, gap=0):
        cx, half, rise, rake = FIN(z)
        inner, outer = FIN_SECTION(t)
        x = side * (cx + half * lerp(inner, outer, (1 + u) * .5))
        px, y, pz = g.deck_point(z, x)
        return px, y + rise * t - .019 * (1 - t), pz + rake * t + gap

    stations = divisions(FIN.z, .135)
    heights = FIN_SECTION.z
    for u in (-1, 1):
        parametric(g, "paint", stations, heights,
                   lambda z, t: point(z, u, t), (side * u, .22, 0))
    for za, zb in zip(stations, stations[1:]):
        g.quad("chrome", point(za, -1, 1), point(zb, -1, 1),
               point(zb, 1, 1), point(za, 1, 1), (0, 1, 0))
    for z, end in ((stations[0], -1), (stations[-1], 1)):
        for ta, tb in zip(heights, heights[1:]):
            g.quad("paint", point(z, -1, ta), point(z, 1, ta),
                   point(z, 1, tb), point(z, -1, tb), (0, 0, end))

    # The garnet and its bezel follow the blade's canted, swept-back end casting.
    kite = [(-.18, .058), (.34, .093), (.68, .234), (.69, .541), (.57, .763),
            (.20, .927), (-.23, .911), (-.58, .792), (-.71, .592), (-.72, .247)]
    last = None
    for sx, sy, gap, material in ((1, 1, .005, "dark"), (.98, .99, .014, "dark"),
                                 (.91, .958, .030, "chrome"), (.74, .886, .031, "chrome"),
                                 (.72, .865, .023, "#762837")):
        row = [point(g.rear, x * sx, .49 + (t - .49) * sy, gap) for x, t in kite]
        if last:
            for i, a in enumerate(last):
                j = (i + 1) % len(row)
                g.quad(material, a, last[j], row[j], row[i], (0, 0, 1))
        last = row
    apex = point(g.rear, -.105, .557, .082)
    for i, a in enumerate(last):
        j = (i + 1) % len(last)
        finish = "brake" if i in (0, 1, 2, 4, 5, 8) else "#a7283a"
        g.tri(finish, a, last[j], apex, (0, 0, 1))


def detail(g):
    _greenhouse(g)
    _nose(g)
    _bumper(g, 1)
    for side in (-1, 1):
        _side_spear(g, side)
        _tail_fin(g, side)
        back = end_surface(g, 1, side)
        stripe(g, "chrome", [(0, .755), (.181, .800), (.354, .824), (.483, .834)],
               .019, back, .014, (0, 0, 1))
        end_inset(g, 1, side, .715, .711, ellipse(.065, .046, 16),
                  [(1, 1, .016, "dark"), (.92, .92, .034, "chrome"),
                   (.75, .72, .020, "metal")], "plate")
