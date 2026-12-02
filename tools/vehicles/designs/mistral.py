"""Mistral — a five-door harbor hatch, with scalloped doors and high sail lamps."""
from math import cos, exp, hypot, pi, sin, tau


SPEC = dict(
    id="mistral", name="Mistral", category="hatchback",
    length=4.06, width=1.77, height=1.515, radius=0.323, tire=0.205,
    axles=(-1.275, 1.255), rim=(4, 0.657, "split"), paint="#669b96",
    accent="#c4b887", trim="#927b69", clearance=0.170,
    seats=(-0.16, 0.74), doors=(-0.875, 0.210, 1.140), pillars=(0.210,),
    windshield_end=-0.36, rear_glass_start=1.245, side_glass_end=1.50,
    front_plate_y=0.470, rear_plate_y=0.633, plate_text="MST427",
    body=[
        (-2.03, .719, .671, .708), (-1.949, .786, .728, .775),
        (-1.70, .850, .848, .827), (-1.31, .884, .910, .873),
        (-1.04, .872, .918, .937), (-.75, .857, .930, .949),
        (-.25, .856, .909, .943), (.22, .860, .917, .943),
        (.76, .873, .950, .966), (1.25, .885, .990, .990),
        (1.635, .858, .993, .998), (1.83, .822, .961, .968),
        (1.961, .776, .902, .935), (2.03, .715, .862, .900),
    ],
    cabin=[
        (-1.042, .927, .938, .785, .778), (-.865, .924, 1.096, .797, .747),
        (-.465, .922, 1.432, .808, .664), (-.286, .927, 1.490, .809, .643),
        (.22, .942, 1.515, .814, .639), (.84, .963, 1.500, .813, .644),
        (1.245, .981, 1.458, .801, .645), (1.475, .990, 1.374, .784, .651),
        (1.725, .987, 1.142, .741, .685), (1.824, .969, .983, .715, .711),
    ],
)


def flank(z, t):
    """Indent each pressed door below its diagonal ridge, lifting into the rear haunch."""
    for front, back, depth in ((-.91, .21, .078), (.21, 1.16, .064)):
        if front < z < back:
            u = (z - front) / (back - front)
            center = .29 + .27 * u
            return (-depth * exp(-((t - center) / .16) ** 2)
                    + .021 * exp(-((t - center - .145) / .070) ** 2)) * sin(pi * u) ** .82
    return 0.0


def _fill(g, mat, outline, surface, gap, outward):
    """A domed fascia inset, triangulated at intervals along its crown."""
    center = tuple(sum(p[i] for p in outline) / len(outline) for i in range(2))
    border = []
    for p, q in zip(outline, outline[1:] + outline[:1]):
        spans = max(1, round(hypot(q[0] - p[0], q[1] - p[1]) / .072))
        for i in range(spans):
            border.append(tuple(a + (b - a) * i / spans for a, b in zip(p, q)))
    last = None
    for t in (.33, .66, 1):
        ring = [surface(*(a + (b - a) * t for a, b in zip(center, p)), gap) for p in border]
        for i, point in enumerate(ring):
            j = (i + 1) % len(ring)
            if last:
                g.quad(mat, last[i], point, ring[j], last[j], outward)
            else:
                g.tri(mat, surface(*center, gap), point, ring[j], outward)
        last = ring


def _ribbon(g, mat, path, width, surface, gap, outward):
    last = None
    for i, (x, y) in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        span = max(.0001, hypot(b[0] - a[0], b[1] - a[1]))
        nx, ny = (a[1] - b[1]) / span * width / 2, (b[0] - a[0]) / span * width / 2
        edge = surface(x - nx, y - ny, gap), surface(x + nx, y + ny, gap)
        if last:
            g.quad(mat, *last, edge[1], edge[0], outward)
        last = edge


def _nose(g):
    def face(x, y, d):
        return g.end_point(-1, x, y, d)

    forward = (0, 0, -1)
    intake = [(-.575, .368), (-.525, .455), (-.430, .484), (.430, .484),
              (.525, .455), (.575, .368), (.555, .298), (.476, .258),
              (-.476, .258), (-.555, .298)]
    _fill(g, "carbon", intake, face, .023, forward)
    inside = [(x * .940, .370 + (y - .370) * .81) for x, y in intake]
    _fill(g, "#191e22", inside, face, .025, forward)
    for row in range(3):
        for col in range(-9, 10):
            x = col * .053 + (row % 2 - .5) * .026
            y = .304 + row * .049
            if abs(x) > .492 - abs(y - .37) * .25:
                continue
            _ribbon(g, "carbon", [(x - .022, y + .009), (x, y - .005), (x + .022, y + .009)],
                    .007, face, .028, forward)
    upper = [(-.573, .644), (-.487, .671), (-.284, .641), (0, .619),
             (.284, .641), (.487, .671), (.573, .644), (.365, .598),
             (.190, .586), (0, .575), (-.190, .586), (-.365, .598)]
    _fill(g, "dark", upper, face, .009, forward)
    for s in (-1, 1):
        def wing(x, y, d):
            return face(s * x, y, d)

        _ribbon(g, "chrome", [(.075, .606), (.246, .617), (.417, .636), (.510, .653)],
                .009, wing, .014, forward)
        housing = [(.408, .652), (.506, .680), (.619, .677), (.684, .658),
                   (.705, .621), (.699, .523), (.676, .484), (.654, .493),
                   (.664, .588), (.617, .603), (.475, .611), (.420, .626)]
        _fill(g, "dark", housing, wing, .022, forward)
        inner = [(.541 + (x - .541) * .93, .610 + (y - .610) * .89) for x, y in housing]
        _fill(g, "#46505b", inner, wing, .026, forward)
        _ribbon(g, "lamp", [(.432, .649), (.504, .665), (.607, .664), (.668, .647),
                           (.685, .621), (.681, .551), (.675, .517)], .013, wing, .036, forward)
        _ribbon(g, "amber", [(.681, .508), (.676, .499), (.667, .497)], .010, wing, .037, forward)
        for x, radius in ((.527, .025), (.601, .030)):
            p = wing(x, .632, .044)
            g.cylinder("chrome", wing(x, .632, .031), p, radius, 16)
            g.ellipsoid("#a4bcc4", p, (radius * .82, radius * .82, .010), 12, 6)
            g.ellipsoid("lamp", wing(x, .637, .054), (.011, .006, .004), 8, 4)
        # Painted lower cheek around a second, vertical cooling duct.
        pocket = [(.599, .456), (.637, .473), (.679, .447), (.687, .337),
                  (.671, .307), (.636, .318), (.617, .357)]
        _fill(g, "carbon", pocket, wing, .008, forward)
        _ribbon(g, "accent", [(.614, .443), (.631, .426), (.637, .367), (.653, .331)],
                .009, wing, .013, forward)
    _ribbon(g, "carbon", [(-.608, .278), (-.464, .237), (-.215, .233), (0, .236),
                          (.215, .233), (.464, .237), (.608, .278)], .027, face, .031, forward)


def _hood(g, side):
    upward = (0, 1, 0)
    def sheet(z, x, gap):
        return g.deck_point(z, side * x, gap)

    ridge = [(-1.967, .412, .001), (-1.820, .480, .010), (-1.61, .545, .018),
             (-1.380, .599, .019), (-1.19, .638, .012), (-1.062, .656, .001)]
    last = None
    for z, x, rise in ridge:
        row = [sheet(z, x + u, .002 + rise * f) for u, f in
               ((-.052, 0), (-.026, .48), (0, 1), (.018, .76), (.049, 0))]
        if last:
            for j in range(len(row) - 1):
                g.quad("paint", last[j], last[j + 1], row[j + 1], row[j], upward)
        last = row
    _ribbon(g, "dark", [(-1.974, .498), (-1.78, .569), (-1.535, .636), (-1.27, .684),
                        (-1.13, .691), (-1.06, .670)], .006, sheet, .0037, upward)


def _flank_trim(g, side):
    lateral = (side, 0, 0)
    def panel(z, y, gap):
        return g.side_point(z, y, side, gap)

    flute = [(-.839, .268), (-.731, .235), (-.537, .220), (.486, .222),
             (.697, .259), (.823, .323), (.751, .301), (.545, .266),
             (-.458, .260), (-.707, .268)]
    _fill(g, "carbon", flute, panel, .006, lateral)
    _ribbon(g, "accent", [(-.702, .246), (-.459, .239), (-.045, .239), (.409, .242),
                          (.602, .257), (.743, .295)], .008, panel, .009, lateral)
    repeater = [(-1.847, .697), (-1.773, .728), (-1.672, .745), (-1.725, .708), (-1.807, .681)]
    _fill(g, "dark", repeater, panel, .007, lateral)
    _ribbon(g, "amber", [(-1.817, .699), (-1.768, .714), (-1.711, .728)],
            .009, panel, .013, lateral)


def _hatch(g):
    def back(x, y, d):
        return g.end_point(1, x, y, d)

    aft = (0, 0, 1)
    plinth = [(-.252, .552), (-.270, .650), (-.231, .716), (-.180, .730),
              (.180, .730), (.231, .716), (.270, .650), (.252, .552)]
    _fill(g, "#505e5e", plinth, back, .004, aft)
    _ribbon(g, "chrome", [(-.124, .710), (-.055, .717), (.055, .717), (.124, .710)],
            .009, back, .014, aft)
    valance = [(-.679, .373), (-.552, .415), (-.397, .361), (.397, .361),
               (.552, .415), (.679, .373), (.623, .252), (.415, .213),
               (-.415, .213), (-.623, .252)]
    _fill(g, "carbon", valance, back, .009, aft)
    for side in (-1, 1):
        def lamp(x, y, d):
            return back(side * x, y, d)
        def sail(u, z, d):
            return g.cabin_top(z, side * u, d)

        outer = [(.881, 1.400), (.950, 1.472), (.965, 1.689), (.943, 1.772),
                 (.848, 1.804), (.507, 1.815), (.473, 1.793), (.742, 1.766),
                 (.835, 1.727), (.844, 1.602), (.847, 1.451)]
        _fill(g, "dark", outer, sail, .009, (0, 1, 1))
        _ribbon(g, "#842333", [(.885, 1.445), (.905, 1.552), (.903, 1.677),
                               (.885, 1.736), (.800, 1.768), (.552, 1.801)],
                .056, sail, .014, (0, 1, 1))
        _ribbon(g, "brake", [(.874, 1.446), (.877, 1.547), (.876, 1.674),
                            (.856, 1.726), (.785, 1.754), (.536, 1.794)],
                .018, sail, .022, (0, 1, 1))
        _ribbon(g, "brake", [(.922, 1.537), (.929, 1.636), (.924, 1.700),
                            (.901, 1.752), (.818, 1.781), (.670, 1.798)],
                .012, sail, .021, (0, 1, 1))
        cats_eye = [(.396, .800), (.591, .825), (.679, .819),
                    (.680, .789), (.566, .781), (.421, .779)]
        _fill(g, "#792a33", cats_eye, lamp, .013, aft)
        _ribbon(g, "brake", [(.422, .792), (.537, .800), (.628, .810), (.672, .806)],
                .008, lamp, .020, aft)
        _ribbon(g, "brake", [(.514, .350), (.552, .368), (.621, .369)],
                .014, lamp, .015, aft)
    base = -0.472
    for j in range(18):
        a, b = j * tau / 18, (j + 1) * tau / 18
        def pipe(t, rx, ry, depth):
            return back(base + rx * cos(t), .284 + ry * sin(t), depth + .009 * sin(t))
        g.quad("chrome", pipe(a, .073, .034, .025), pipe(b, .073, .034, .025),
               pipe(b, .064, .026, .028), pipe(a, .064, .026, .028), aft)
        g.quad("dark", pipe(a, .064, .026, .028), pipe(b, .064, .026, .028),
               pipe(b, .057, .023, .013), pipe(a, .057, .023, .013), aft)
        g.tri("dark", back(base, .284, .012), pipe(a, .057, .023, .013),
              pipe(b, .057, .023, .013), aft)
    _ribbon(g, "rubber", [(-.558, .864), (-.532, .809), (-.476, .763), (-.341, .750)],
            .006, back, .004, aft)
    _ribbon(g, "rubber", [(.558, .864), (.532, .809), (.476, .763), (.341, .750)],
            .006, back, .004, aft)

    # A cantilevered roof cap and its third stop lamp shelter the backlight.
    stations = [-.95, -.79, -.52, -.24, 0, .24, .52, .79, .95]
    last = None
    for u in stations:
        root = g.cabin_top(1.255 + .018 * abs(u), u, .005)
        crown = .013 * (1 - u * u)
        row = [(root[0], root[1], root[2]),
               (root[0] * 1.014, root[1] + .017 + crown, root[2] + .055),
               (root[0] * 1.015, root[1] + .011 + crown, root[2] + .132),
               (root[0] * 1.010, root[1] - .015 + crown, root[2] + .131),
               (root[0], root[1] - .018, root[2] + .018)]
        if last:
            for j, mat in enumerate(("paint", "paint", "paint", "dark")):
                normal = ((0, 1, 0), (0, 1, 0), aft, (0, -1, 0))[j]
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], normal)
        last = row
    def hi_stop(u):
        x, y, z = g.cabin_top(1.255 + .018 * abs(u), u, .005)
        return x * 1.014, y + .005 + .013 * (1 - u * u), z + .134
    for a, b in zip((-.4, -.2, 0, .2), (-.2, 0, .2, .4)):
        g.beam("brake", hi_stop(a), hi_stop(b), .006)
    g.beam("rubber", g.cabin_top(1.754, -.165, .023), g.cabin_top(1.712, .099, .024), .009)
    g.beam("rubber", g.cabin_top(1.711, -.193, .024), g.cabin_top(1.713, .400, .024), .007)


def detail(g):
    _nose(g)
    _hatch(g)
    for side in (-1, 1):
        _hood(g, side)
        _flank_trim(g, side)
