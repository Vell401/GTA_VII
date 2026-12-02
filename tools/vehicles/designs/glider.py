"""Glider Streamline, a steel-blue, four-place aerodynamic touring coupé."""

from math import cos, exp, hypot, pi, sin, sqrt

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, stripe
from geometry import Profile, clamp, divisions, lerp, parametric, samples


SPEC = dict(
    id="glider", name="Glider Streamline", category="classic",
    length=5.16, width=1.94, height=1.622, radius=.377, tire=.183,
    axles=(-1.528, 1.447), track=1.613, arch_radius=.430, clearance=.220,
    paint="#385a70", accent="#ab9b76", trim="#92745a", rim=(14, .589, "mesh"),
    seats=(-.059, .774), doors=(-.705, .377), pillars=(.377,),
    pillar_halfwidth=.029, windshield_end=-.533, rear_glass_start=1.069,
    side_glass_end=.953, wipers=False, front_plate_y=.326, rear_plate_y=.482,
    plate_text="GLD 38",
    body=[
        (-2.580, .718, .692, .954), (-2.425, .792, .755, 1.015),
        (-2.234, .860, .818, 1.069), (-2.025, .917, .873, 1.104),
        (-1.786, .951, .931, 1.135), (-1.528, .964, .962, 1.148),
        (-1.260, .929, .954, 1.114), (-.979, .875, .943, 1.067),
        (-.689, .844, .926, 1.052), (-.283, .826, .913, 1.041),
        (.134, .840, .926, 1.049), (.498, .867, .944, 1.066),
        (.867, .917, .962, 1.080), (1.175, .956, .980, 1.075),
        (1.447, .968, .995, 1.054), (1.749, .931, .948, 1.000),
        (1.969, .863, .866, .947), (2.183, .769, .770, .879),
        (2.397, .638, .666, .798), (2.580, .482, .572, .718),
    ],
    cabin=[
        (-.978, 1.026, 1.069, .685, .674), (-.899, 1.015, 1.175, .715, .677),
        (-.741, .998, 1.354, .735, .666), (-.533, .978, 1.503, .745, .643),
        (-.350, .967, 1.579, .750, .628), (-.110, .969, 1.613, .752, .627),
        (.156, .979, 1.622, .755, .634), (.424, .989, 1.608, .762, .631),
        (.670, 1.002, 1.579, .765, .622), (.907, 1.013, 1.524, .763, .603),
        (1.069, 1.021, 1.466, .748, .579), (1.292, 1.028, 1.372, .717, .549),
        (1.509, 1.015, 1.266, .682, .514), (1.715, .982, 1.151, .615, .472),
        (1.887, .951, 1.046, .535, .430), (2.029, .921, .933, .440, .410),
    ],
)


def flank(z, t):
    shoulder = exp(-((z + 1.54) / .77) ** 2) + 1.21 * exp(-((z - 1.45) / .68) ** 2)
    waist = exp(-((z + .02) / .76) ** 4)
    return .044 * shoulder * exp(-((t - .54) / .31) ** 2) - .068 * waist * exp(-((t - .39) / .27) ** 2)


# Inner sheet edge as a fraction of the deck, crown height, side return depth.
PONTOONS = [
    Profile([(-2.575, .79, 0, 0), (-2.466, .61, .079, .064),
             (-2.299, .49, .149, .116), (-2.082, .445, .178, .166),
             (-1.839, .448, .184, .194), (-1.578, .475, .160, .210),
             (-1.316, .546, .119, .197), (-1.084, .663, .082, .159),
             (-.850, .798, .043, .115), (-.600, .884, .019, .067),
             (-.438, .956, 0, 0)]),
    Profile([(.452, .933, 0, 0), (.677, .816, .040, .080),
             (.883, .681, .088, .128), (1.155, .574, .125, .179),
             (1.440, .552, .141, .193), (1.702, .567, .134, .180),
             (1.951, .606, .114, .148), (2.165, .658, .095, .124),
             (2.347, .718, .063, .095), (2.484, .813, .027, .048),
             (2.561, .929, 0, 0)]),
]


def _pontoon(g, profile, axle, side):
    def skin(z, u):
        u = clamp(u)
        fraction, rise, drop = profile(z)
        width, shoulder, _ = g.body(z)
        edge = .94 * width
        # Carry the outer return into the existing fender above the open wheel tub.
        dz = z - axle
        bottom = shoulder - drop
        if abs(dz) < g.arch:
            bottom = max(bottom, SPEC["radius"] + sqrt(g.arch ** 2 - dz ** 2) + .043)
        outer = lerp(edge - .008, abs(g.side_point(z, bottom, side)[0]) - .006, clamp(rise / .065))
        x = lerp(edge * fraction, outer, sin(pi * u / 2))
        x += .017 * clamp(rise / .10) * sin(pi * u) * u
        y = rise * sin(pi * u) ** 1.12 - (shoulder - bottom) * u ** 4 - .006
        return g.deck_point(z, side * x, y)

    parametric(g, "paint", divisions(profile.z, .093), samples(0, 1, .10), skin, (side * .64, 1, 0))


BONNET = Profile([(-2.577, .253, 0), (-2.493, .304, .037), (-2.294, .346, .082),
                  (-1.940, .376, .098), (-1.612, .398, .093), (-1.355, .425, .064),
                  (-1.116, .437, .028), (-.995, .411, 0)])


def _bonnet(g):
    def skin(z, u, gap=0):
        width, rise = BONNET(z)
        return g.deck_point(z, width * u, rise * (1 - u * u) ** 2 - .005 + gap)

    stations = divisions(BONNET.z, .105)
    parametric(g, "paint", stations, samples(-1, 1, .17), skin, (0, 1, 0))
    for za, zb in zip(stations, stations[1:]):
        g.quad("chrome", skin(za, -.017, .011), skin(za, .017, .011),
               skin(zb, .017, .011), skin(zb, -.017, .011), (0, 1, 0))
    # Each pressed bonnet louvre has a raised leading lip and a dark open throat.
    for side in (-1, 1):
        for z in (-1.565, -1.475, -1.385, -1.295, -1.205):
            last = None
            for u, lift in ((.53, .002), (.60, .013), (.77, .018), (.89, .004)):
                a = z + .064 * (u - .53)
                row = [skin(a + dz, side * u, gap) for dz, gap in
                       ((-.036, .005), (.003, lift + .006), (.012, lift + .006), (.018, .005))]
                if last:
                    for i, mat in enumerate(("paint", "metal", "dark")):
                        g.quad(mat, last[i], row[i], row[i + 1], last[i + 1], (side * .4, 1, .4))
                last = row
    fin = []
    for z, half, rise in ((-2.534, .004, .011), (-2.494, .010, .066),
                          (-2.432, .014, .080), (-2.364, .015, .048), (-2.258, .005, .006)):
        _, y, zz = skin(z, 0)
        fin.append((zz, half, y + .002, y + rise))
    g.loft("chrome", fin)


def _grille(g):
    front = (0, 0, -1)
    face = end_surface(g, -1)
    half_shell = [(0, .224), (.101, .221), (.190, .198), (.254, .149),
                  (.286, .084), (.295, .013), (.286, -.050), (.253, -.108),
                  (.192, -.166), (.115, -.216), (0, -.251)]
    shell = half_shell + [(-x, y) for x, y in half_shell[-2:0:-1]]
    end_inset(g, -1, 1, 0, .695, shell, [(.990, .990, .025, "paint"),
              (.965, .962, .047, "chrome"), (.912, .921, .051, "chrome"),
              (.894, .894, .014, "dark")], "#19252b")
    # Cast vanes fan out from the chin. Their crests stand proud of the grille floor.
    for side in (-1, 1):
        for x, low, high in ((.039, .485, .884), (.082, .500, .877),
                             (.124, .520, .865), (.164, .548, .850),
                             (.203, .578, .829), (.238, .614, .788)):
            previous = None
            for t in (0, .25, .53, .79, 1):
                cx = side * x * (.68 + .32 * sin(t * pi / 2))
                y = lerp(low, high, t)
                row = [face(cx + dx, y, depth) for dx, depth in
                       ((-.007, .018), (-.004, .034), (0, .043), (.004, .034), (.007, .018))]
                if previous:
                    for i in range(len(row) - 1):
                        g.quad("chrome", previous[i], row[i], row[i + 1], previous[i + 1], front)
                previous = row
    stripe(g, "chrome", [(0, .450), (0, .652), (0, .917)], .019, face, .054, front)


def _headlamp(g, side):
    # A canted fluted lens closes the painted nacelle. Its tapered rear buries into the wing.
    cx, cy, zface = .648, .847, -2.539
    rx, ry = .123, .120
    sections = Profile([(zface + .024, cx, cy, rx * 1.16, ry * 1.16),
                        (-2.437, .664, .862, .150, .150), (-2.299, .690, .891, .149, .148),
                        (-2.160, .720, .934, .123, .124), (-2.022, .744, .974, .045, .052)])

    def shell(z, a):
        x, y, w, h = sections(z)
        dx, dy = w * cos(a), h * sin(a)
        return side * (x + dx), y + dy, z + .13 * dx + .10 * dy

    for i in range(4):
        middle = (i + .5) * pi / 2
        parametric(g, "paint", divisions(sections.z, .082), samples(i * pi / 2, (i + 1) * pi / 2, pi / 12),
                   shell, (side * cos(middle), sin(middle), 0))

    def face(x, y, depth):
        return side * (cx + x), cy + y, zface + .13 * x + .10 * y + depth

    outline = ellipse(rx, ry, 24)
    previous = [face(x * 1.16, y * 1.16, .024) for x, y in outline]
    for scale, depth, mat in ((1.16, .010, "paint"), (1.128, -.007, "chrome"),
                              (1.055, -.015, "chrome"), (1.0, -.008, "rubber")):
        ring = [face(x * scale, y * scale, depth) for x, y in outline]
        for i, (x, y) in enumerate(outline):
            j = (i + 1) % len(ring)
            g.quad(mat, previous[i], previous[j], ring[j], ring[i], (side * x / rx, y / ry, -1))
        previous = ring

    def lens(x, y, gap=0):
        dome = .021 * (1 - (x / rx) ** 2 - (y / ry) ** 2)
        return face(x, y, -.008 - dome - gap)

    front = (side * .13, .10, -1)
    patch(g, "lamp", outline, lens, 0, front, max_step=.056)
    for x in (-.084, -.044, 0, .044, .084):
        half = ry * .83 * sqrt(1 - (x / rx) ** 2)
        stripe(g, "#c7c7b5", [(x * .96, -half), (x, .003), (x * .94, half)],
               .0038, lens, .0017, front, max_step=.039)


def _windscreen(g):
    stations = divisions([g.cowl, g.header] + [z for z in g.cabin.z if g.cowl < z < g.header], .066)
    previous = None
    for z in stations:
        width = g.cabin(z)[3]
        row = [g.cabin_top(z, x / width, rise) for x, rise in
               ((-.023, .008), (-.016, .012), (-.010, .019), (.010, .019), (.016, .012), (.023, .008))]
        if previous:
            for i, mat in enumerate(("rubber", "metal", "chrome", "metal", "rubber")):
                g.quad(mat, previous[i], row[i], row[i + 1], previous[i + 1], (0, 1, -1))
        previous = row
    for side in (-1, 1):
        def at(u, t):
            return g.cabin_top(lerp(g.cowl, g.header, t), side * u, .016)

        g.cylinder("chrome", at(.636, .947), at(.636, .970), .014, 10)
        g.beam("metal", at(.636, .954), at(.437, .475), .006)
        for a, b in zip(((.206, .308), (.397, .448), (.581, .588)),
                        ((.397, .448), (.581, .588), (.730, .709))):
            g.beam("rubber", at(*a), at(*b), .0065)


# Two rounded backlights are let into the sloping roof on either side of the central seam.
BACKLIGHT = Profile([(1.069, .43, .43), (1.184, .43, .43), (1.211, .289, .579),
                     (1.271, .152, .708), (1.367, .104, .759), (1.527, .109, .751),
                     (1.658, .140, .700), (1.761, .216, .594), (1.818, .307, .487),
                     (1.841, .401, .401), (2.029, .401, .401)])


def _tail(g):
    stations = divisions(BACKLIGHT.z, .069)
    for side in (-1, 1):
        for outer in (False, True):
            def surround(z, t):
                inner, far = BACKLIGHT(z)
                u = lerp(far, 1, t) if outer else t * inner
                gap = .008 * clamp((1 - u) / .07)
                return g.cabin_top(z, side * u, gap)

            parametric(g, "paint", stations, samples(0, 1, .19), surround, (0, 1, .7))

            def gasket(z, t):
                inner, far = BACKLIGHT(z)
                half = min(.012, (far - inner) * .22)
                u = (far if outer else inner) + t * half
                return g.cabin_top(z, side * u, .011)

            parametric(g, "rubber", [z for z in stations if 1.184 <= z <= 1.841],
                       [-1, 1], gasket, (0, 1, .7))

        jewel = [(0, .087), (.033, .074), (.055, .048), (.064, .010), (.057, -.030),
                 (.031, -.064), (0, -.081), (-.031, -.064), (-.057, -.030),
                 (-.064, .010), (-.055, .048), (-.033, .074)]
        end_inset(g, 1, side, .351, .518, jewel, [(.98, .99, .015, "paint"),
                  (.88, .92, .033, "chrome"), (.75, .79, .035, "rubber"),
                  (.65, .70, .049, "brake"), (.33, .40, .058, "#963041")], "brake")
        for dy in (-.022, 0, .022):
            stripe(g, "#a53443", [(.328, .518 + dy), (.351, .518 + dy + .002), (.374, .518 + dy)],
                   .004, end_surface(g, 1, side), .061, (0, 0, 1))
        stripe(g, "dark", [(2.040, .407), (2.163, .420), (2.313, .410), (2.445, .333),
                           (2.502, .243), (2.521, .118), (2.524, 0)],
               .008, deck_surface(g, side), .006, (0, 1, 0), max_step=.055)

    # The roof pressing continues down the boot as a shallow stabilising ridge.
    fin = []
    for z, w, h in ((.831, .006, .004), (1.070, .011, .012), (1.362, .015, .022),
                    (1.715, .022, .036), (1.887, .028, .048), (2.029, .032, .052)):
        _, y, zz = g.cabin_top(z, 0)
        fin.append((zz, w, y - .010, y + h))
    for z, w, h in ((2.207, .033, .063), (2.357, .028, .059), (2.485, .018, .034), (2.568, .007, .004)):
        _, y, zz = g.deck_point(z, 0)
        fin.append((zz, w, y - .012, y + h))
    g.loft("paint", fin)
    x, y, z = g.end_point(1, 0, .590, .016)
    g.ellipsoid("chrome", (x, y, z), (.067, .016, .024), 12, 6)


def _running_board(g, side):
    previous = None
    for z, width in ((-1.057, .005), (-.962, .047), (-.721, .090), (-.370, .110),
                     (.005, .112), (.357, .102), (.641, .078), (.868, .042), (.981, .005)):
        y = .266 + .021 * z * z
        row = [g.side_point(z, y + dy, side, gap=width * t - .010) for t, dy in
               ((0, -.034), (0, .006), (.25, .010), (.30, .015), (.38, .010),
                (.61, .010), (.68, .015), (.75, .010), (.97, .007), (1, -.004), (.97, -.031), (0, -.034))]
        if previous:
            for i, mat in enumerate(("dark", "rubber", "rubber", "rubber", "rubber", "rubber",
                                     "rubber", "rubber", "metal", "chrome", "dark")):
                normal = (side, -1 if i == 10 else 1, 0)
                g.quad(mat, previous[i], row[i], row[i + 1], previous[i + 1], normal)
        previous = row


def _bumper(g, end, side):
    path = ([(.206, .354, .048), (.315, .375, .063), (.470, .391, .070),
             (.640, .401, .065), (.749, .414, .045), (.812, .427, -.011),
             (.838, .439, -.101), (.843, .443, -.187)] if end < 0 else
            [(.181, .341, .039), (.305, .351, .055), (.418, .366, .051),
             (.488, .380, .018), (.551, .391, -.049), (.606, .398, -.134), (.639, .399, -.209)])
    centers = [g.end_point(end, x * side, y, gap) for x, y, gap in path]
    section = [(-.026, -.014), (-.031, .002), (-.021, .016), (.020, .016), (.030, .006), (.026, -.014)]
    previous = None
    for i, (x, y, z) in enumerate(centers):
        a, b = centers[max(0, i - 1)], centers[min(len(centers) - 1, i + 1)]
        dx, dz = b[0] - a[0], b[2] - a[2]
        scale = side * end / hypot(dx, dz)
        nx, nz = -scale * dz, scale * dx
        row = [(x + nx * depth, y + dy, z + nz * depth) for dy, depth in section]
        for j, (dy, depth) in enumerate(section):
            k = (j + 1) % len(section)
            if previous:
                d = section[k][0] - dy
                normal = (nx * d, depth - section[k][1], nz * d)
                g.quad("chrome", previous[j], row[j], row[k], previous[k], normal)
            if i == 0 or i == len(centers) - 1:
                sign = -1 if i == 0 else 1
                g.tri("metal", (x, y, z), row[j], row[k], (sign * dx, 0, sign * dz))
        previous = row
    for x, y, gap in (path[1], path[3]):
        g.beam("dark", g.end_point(end, x * side, y - .014, -.030),
               g.end_point(end, x * side, y, gap), .019)


def detail(g):
    _bonnet(g)
    _grille(g)
    _windscreen(g)
    _tail(g)
    for side in (-1, 1):
        for profile, axle in zip(PONTOONS, SPEC["axles"]):
            _pontoon(g, profile, axle, side)
        _headlamp(g, side)
        _running_board(g, side)
        _bumper(g, -1, side)
        _bumper(g, 1, side)
