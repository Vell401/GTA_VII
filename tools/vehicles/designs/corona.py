"""Corona V12. Low-set two-seat berlinetta with a glazed longitudinal engine bay."""

from math import ceil, cos, exp, hypot, sin, tau

from coachwork import deck_surface, end_surface, stripe
from geometry import Profile, add, cross, divisions, mul, oriented_normal, parametric, sub, unit


SPEC = {
    "id": "corona", "name": "Corona V12", "category": "supercar",
    "length": 4.68, "width": 1.99, "height": 1.160,
    "radius": .350, "tire": .294, "axles": (-1.382, 1.371), "clearance": .145,
    "paint": "#207bd1", "accent": "#c4914c", "caliper": "#cb994a",
    "trim": "#8f7464", "rim": (5, .784, "split"), "rim_color": "#727d86",
    "rear_plate_y": .427, "plate_text": "CBA012", "seats": [-.045],
    "doors": [-.829, .381], "pillars": [], "side_glass_end": .463,
    "body": [
        (-2.315, .794, .474, .437), (-2.236, .875, .537, .467),
        (-2.053, .958, .639, .518), (-1.744, .985, .749, .604),
        (-1.400, .993, .801, .666), (-1.070, .964, .741, .707),
        (-.796, .939, .722, .705), (-.396, .920, .701, .704),
        (.030, .903, .687, .699), (.370, .890, .715, .707),
        (.678, .916, .769, .720), (1.018, .968, .832, .733),
        (1.383, .995, .850, .742), (1.715, .993, .818, .731),
        (2.029, .959, .747, .691), (2.216, .923, .699, .662),
        (2.270, .895, .689, .665), (2.321, .850, .679, .682),
    ],
    # The upper wings are pressed into the bonnet above the full width of each wheel tub.
    "bonnet": (
        [(-2.180, .582, .78, 0), (-1.990, .619, .88, .012), (-1.760, .647, .96, .027),
         (-1.570, .662, 1, .044), (-1.420, .673, 1, .055), (-1.280, .682, .99, .047),
         (-1.150, .682, .90, .023), (-1.075, .675, .83, 0)],
        [(-.300, 0), (-.230, .17), (-.140, .65), (-.065, .97), (0, 1),
         (.074, .86), (.144, .46), (.202, .075), (.232, 0)]),
    "cabin": [
        (-1.075, .729, .736, .742, .742),
        (-.721, .715, .973, .784, .662),
        (-.391, .719, 1.145, .792, .577),
        (-.175, .716, 1.160, .791, .565),
        (.137, .711, 1.153, .779, .552),
        (.273, .710, 1.123, .759, .546),
        (.445, .718, .982, .725, .531),
        (.723, .745, .766, .649, .568),
    ],
    "windshield_end": -.391, "rear_glass_start": .187,
    "deck_open": [(.791, 1.874, .453)],
}


def flank(z, t):
    # Form the inlet and the inward door scallop in the actual body sections.
    intake = -.113 * exp(-((z - .615) / .385) ** 4 - ((t - .52) / .248) ** 2)
    door = -.039 * exp(-((z + .131) / .60) ** 4 - ((t - .41) / .205) ** 2)
    return intake + door


def _mix(a, b, t):
    return a + (b - a) * t


def _rounded(path, radius, closed=False, steps=4):
    """Round the control polygon in its drawing plane, before fitting it to the skin."""
    points = []
    for i, corner in enumerate(path):
        if not closed and i in (0, len(path) - 1):
            points.append(corner)
            continue
        ends = []
        for neighbour in (path[i - 1], path[(i + 1) % len(path)]):
            dx, dy = neighbour[0] - corner[0], neighbour[1] - corner[1]
            fraction = min(.43, radius / hypot(dx, dy))
            ends.append((corner[0] + dx * fraction, corner[1] + dy * fraction))
        a, b = ends
        for sample in range(steps + 1):
            t = sample / steps
            points.append(tuple((1 - t) ** 2 * a[k] + 2 * t * (1 - t) * corner[k] +
                                t * t * b[k] for k in (0, 1)))
    return points


def _deck_stripe(g, mat, path, width, gap, closed=False):
    stripe(g, mat, [(z, x) for x, z in path], width, deck_surface(g),
           gap, (0, 1, 0), max_step=.025, closed=closed)


def _skin_fill(g, mat, contour, skin, gap, facing):
    """Fit a single-span panel with short rows across its narrow dimension."""
    edges = list(zip(contour, contour[1:] + contour[:1]))
    spans = []
    for u in divisions([p[0] for p in contour], .085):
        hits = []
        for (u0, v0), (u1, v1) in edges:
            if min(u0, u1) - 1e-7 <= u <= max(u0, u1) + 1e-7:
                if abs(u1 - u0) < 1e-7:
                    hits.extend((v0, v1))
                else:
                    hits.append(_mix(v0, v1, (u - u0) / (u1 - u0)))
        spans.append((u, min(hits), max(hits)))
    count = max(1, ceil(max(b - a for _, a, b in spans) / .083))
    grid = []
    for u, low, high in spans:
        row = []
        for i in range(count + 1):
            v = _mix(low, high, i / count)
            du = sub(skin(u + .0007, v, gap), skin(u - .0007, v, gap))
            dv = sub(skin(u, v + .0007, gap), skin(u, v - .0007, gap))
            row.append((skin(u, v, gap), oriented_normal(du, dv, facing)))
        grid.append(row)
    g.sheet(mat, grid, facing)


def _end_band(g, mat, end, rows, gap):
    profile = Profile(sorted(rows))
    def point(x, t):
        low, high = profile(x)
        return g.end_point(end, x, _mix(low, high, t), gap)
    parametric(g, mat, divisions(profile.z, .055), (0., 1.), point, (0, 0, end))


def _pocket(g, end, outline, depth):
    """Painted lip, rolled carbon return and recessed backing of a brake or radiator duct."""
    xs, ys = zip(*outline)
    w, h = (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2
    x, y = min(xs) + w, min(ys) + h
    contour = _rounded([(px - x, py - y) for px, py in outline], .035, closed=True, steps=2)
    # Subdivide only the long edges that wrap across the curved bumper.
    points = []
    for a, b in zip(contour, contour[1:] + contour[:1]):
        count = max(1, ceil(hypot(a[0] - b[0], a[1] - b[1]) / .094))
        points.extend([(_mix(a[0], b[0], i / count), _mix(a[1], b[1], i / count))
                       for i in range(count)])
    # Independent distances in X and Y keep the rim of the wide central duct even.
    section = ((0., .002, "paint"), (.005, depth * .46, "paint"), (.011, depth * .73, "paint"),
               (.017, depth * .74, "carbon"), (.026, .009, "dark"))
    face = end_surface(g, end)
    rings = []
    for inset, gap, _ in section:
        floor = [(x + u * (1 - inset / w), y + v * (1 - inset / h)) for u, v in points]
        rings.append([face(px, py, gap) for px, py in floor])
    normals = []
    for j, ring in enumerate(rings):
        last, following = rings[max(0, j - 1)], rings[min(j + 1, len(rings) - 1)]
        normals.append([oriented_normal(sub(ring[(i + 1) % len(ring)], ring[i - 1]),
                                        sub(following[i], last[i]), (0, 0, end))
                        for i in range(len(ring))])
    for j, (_, _, mat) in enumerate(section[1:]):
        for i in range(len(points)):
            k = (i + 1) % len(points)
            g.quad(mat, rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], (0, 0, end),
                   (normals[j][i], normals[j][k], normals[j + 1][k], normals[j + 1][i]))
    _skin_fill(g, "dark", floor, face, section[-1][1], (0, 0, end))


def _projector(g, side, x, z, radius):
    x *= side
    dx = sub(g.deck_point(z, x + .001), g.deck_point(z, x - .001))
    dz = sub(g.deck_point(z + .001, x), g.deck_point(z - .001, x))
    normal = oriented_normal(dx, dz, (0, 1, 0))
    across, along = unit(dx), unit(cross(normal, dx))
    section = ((1.09, .007, "dark"), (.99, .014, "dark"), (.85, .013, "chrome"),
               (.72, .010, "dark"), (.56, .012, "#668498"), (.26, .017, "reverse_lens"))
    segments = 18 if radius > .035 else 14
    last = None
    for extent, height, mat in section:
        ring = []
        for j in range(segments):
            a = tau * j / segments
            tangent = add(mul(across, cos(a) * radius * extent), mul(along, sin(a) * radius * extent))
            ring.append(g.deck_point(z + tangent[2], x + tangent[0], height))
        if last:
            for j in range(len(ring)):
                k = (j + 1) % len(ring)
                g.quad(mat, last[j], last[k], ring[k], ring[j], normal)
        last = ring
    center = g.deck_point(z, x, .018)
    for j in range(len(last)):
        g.tri("lamp", center, last[j], last[(j + 1) % len(last)], normal)


def _lights(g, side):
    # The swept smoked pocket contains two projectors and a continuous L light guide.
    stations = [(-2.282, .499, .740), (-2.239, .530, .800), (-2.168, .671, .844),
                (-2.076, .727, .885), (-1.977, .782, .908), (-1.842, .857, .917),
                (-1.792, .890, .910)]
    outline = ([(left, z) for z, left, _ in stations] +
               [(right, z) for z, _, right in reversed(stations)])
    outline = _rounded(outline, .029, closed=True, steps=2)
    _skin_fill(g, "dark", [(z, x) for x, z in outline], deck_surface(g, side), .005, (0, 1, 0))
    _deck_stripe(g, "carbon", [(side * x, z) for x, z in outline], .007, .008, closed=True)
    guide = [(.535, -2.265), (.681, -2.257), (.763, -2.209), (.825, -2.111),
             (.857, -2.011), (.880, -1.930), (.897, -1.832)]
    _deck_stripe(g, "lamp", _rounded([(side * x, z) for x, z in guide], .025), .021, .010)
    _projector(g, side, .773, -2.092, .044)
    _projector(g, side, .829, -1.993, .029)
    _deck_stripe(g, "amber", [(side * .894, -1.955), (side * .904, -1.888)], .009, .010)
    eyebrow = [(.469, .403, .432), (.586, .408, .439), (.683, .413, .447), (.752, .424, .449)]
    _end_band(g, "dark", -1, [(side * x, lo, hi) for x, lo, hi in eyebrow], .007)
    _end_band(g, "lamp", -1, [(side * x, lo + .011, hi - .008) for x, lo, hi in eyebrow], .011)


def _nose(g):
    # One continuous shut line wraps the nose and returns under the swept lower screen.
    half = [(0, -2.282), (.156, -2.277), (.253, -2.255), (.387, -2.182),
            (.488, -1.945), (.564, -1.656), (.642, -1.382), (.690, -1.185),
            (.688, -1.143), (.651, -1.115), (.552, -1.129), (.330, -1.159), (0, -1.176)]
    perimeter = half + [(-x, z) for x, z in reversed(half[1:-1])]
    _deck_stripe(g, "dark", _rounded(perimeter, .070, closed=True), .006, .0035, closed=True)
    _pocket(g, -1, [(-.528, .173), (-.541, .213), (-.437, .305), (-.283, .335),
                    (0, .315), (.283, .335), (.437, .305), (.541, .213), (.528, .173),
                    (.274, .161), (0, .160), (-.274, .161)], .033)
    for i in range(-5, 6):
        x = i * .078
        high = .284 if abs(i) < 5 else .246
        _end_band(g, "carbon", -1, [(x - .004, .186, high), (x + .004, .186, high)], .015)
    for y in (.212, .252):
        rows = [(x, y + .009 * abs(x), y + .009 * abs(x) + .009)
                for x in (-.43, -.32, -.21, 0, .21, .32, .43)]
        _end_band(g, "carbon", -1, rows, .020)
    for side in (-1, 1):
        _lights(g, side)
        contours = [(.542, .202), (.575, .287), (.686, .364), (.766, .362), (.783, .242), (.745, .192)]
        _pocket(g, -1, [(side * x, y) for x, y in contours], .036)
        for high, lo_x, hi_x in ((.236, .597, .746), (.265, .624, .748), (.294, .660, .748)):
            _end_band(g, "carbon", -1, [(side * lo_x, high, high + .009),
                                       (side * hi_x, high + .005, high + .014)], .024)
        # Two shallow pressure relief slots lie wholly in each wing pressing.
        for z in (-1.528, -1.438):
            slot = [(.670, z - .041), (.720, z - .025), (.785, z + .001), (.831, z + .031)]
            _deck_stripe(g, "dark", _rounded([(side * x, zz) for x, zz in slot], .025), .023, .004)
            _deck_stripe(g, "carbon", _rounded([(side * x, zz + .009) for x, zz in slot], .025),
                         .006, .007)
    stations = [(-.858, .168, -.083), (-.791, .149, .005), (-.54, .139, .040),
                (-.27, .140, .041), (0, .144, .034), (.27, .140, .041), (.54, .139, .040),
                (.791, .149, .005), (.858, .168, -.083)]
    splitter = Profile(stations)
    for (dy, dz), (dy1, dz1), outward in (
            ((-.015, .006), (-.010, 0), (0, -.4, -1)),
            ((-.010, 0), (.002, .002), (0, .1, -1)),
            ((.002, .002), (.007, .012), (0, .8, -.2)),
            ((.007, .012), (.012, .104), (0, 1, 0))):
        def surface(x, t):
            y, depth = splitter(x)
            nose = g.end_point(-1, x, y, depth)
            return x, y + _mix(dy, dy1, t), nose[2] + _mix(dz, dz1, t)
        parametric(g, "carbon", divisions(splitter.z, .053), (0., 1.), surface, outward)


def _side_intake(g, side):
    profile = Profile([(-.286, .302, .306, .002), (-.205, .298, .331, .011), (-.075, .313, .370, .021),
                (.102, .333, .425, .034), (.308, .354, .519, .067),
                (.536, .377, .629, .100), (.732, .403, .711, .108),
                (.845, .445, .718, .076), (.919, .533, .687, .026),
                (.962, .640, .660, .003)])
    zs = divisions(profile.z, .090)
    materials = ("paint", "carbon", "dark", "carbon", "paint", "paint")
    for j, material in enumerate(materials):
        def surface(z, t):
            low, high, lip = profile(z)
            roll = min(.023, (high - low) * .19)
            backing = min(.012, .002 + .15 * lip)
            rails = ((low - roll, .002), (low, lip * .56), (low + roll, backing),
                     (high - roll, backing), (high, lip), (high + roll * .64, lip * .67),
                     (high + roll * 1.65, .002))
            y0, x0 = rails[j]
            y1, x1 = rails[j + 1]
            return g.side_point(z, _mix(y0, y1, t), side, _mix(x0, x1, t))
        heights = (0., .23, .47, .72, 1.) if j == 2 else (0., 1.)
        parametric(g, material, zs, heights, surface, (side, 0, -.15))
    # A full-depth, forward-facing throat at the rear of the cove.
    old = None
    for t, depth in ((0, .016), (.15, .076), (.46, .101), (.82, .088), (1, .031)):
        y = _mix(.407, .699, t)
        row = g.side_point(.786, y, side, .012), g.side_point(.825, y, side, depth)
        if old:
            g.quad("dark", old[0], row[0], row[1], old[1], (side * .45, 0, -1))
        old = row
    for t in (.23, .42, .61, .80):
        y = _mix(.407, .699, t)
        g.quad("carbon", g.side_point(.785, y, side, .018), g.side_point(.824, y, side, .078),
               g.side_point(.824, y + .008, side, .080), g.side_point(.784, y + .008, side, .019),
               (side * .35, 1, -1))
    # The footboard section makes a continuous shelf between the wheel housings.
    rocker = Profile([(-.971, .004), (-.818, .038), (-.35, .065), (.11, .073),
                      (.59, .086), (.823, .064), (.971, .004)])
    for j, material in enumerate(("carbon", "carbon", "carbon", "paint")):
        def ledge(z, t):
            lip = rocker(z)[0]
            y = .175 + .017 * z * z
            roll = min(1., lip / .018)
            foot = g.side_point(z, y, side)
            rails = (add(foot, (side * .002, 0, 0)),
                     add(foot, (side * lip * .94, -.015 * roll, 0)),
                     add(foot, (side * lip, -.010 * roll, 0)),
                     add(foot, (side * lip, .006 * roll, 0)),
                     g.side_point(z, y + .050 * roll, side, .002))
            return add(rails[j], mul(sub(rails[j + 1], rails[j]), t))
        parametric(g, material, divisions(rocker.z, .135), (0., 1.), ledge,
                   (0, -1, 0) if j == 0 else (side, .15, 0))


def _buttress(g, side):
    # Cambered, tapered aerofoil. Both ends run into the parent panels.
    spine = Profile([(-.045, .515, 1.093, .029, .012), (.116, .545, 1.106, .054, .031),
                     (.266, .574, 1.095, .066, .050), (.463, .613, 1.065, .072, .053),
                     (.667, .654, 1.025, .078, .049), (.887, .695, .982, .085, .046),
                     (1.108, .728, .934, .091, .043), (1.310, .753, .884, .099, .040),
                     (1.509, .775, .838, .105, .034), (1.676, .784, .805, .093, .022),
                     (1.786, .782, .781, .065, .013), (1.891, .776, .750, .028, .005)])
    def foil(z, angle):
        x, y, w, h = spine(z)
        u, v = cos(angle), sin(angle)
        return side * (x + w * u), y + h * (v - .13 * u), z
    zs = divisions(spine.z, .16)
    for j in range(12):
        a, b = tau * j / 12, tau * (j + 1) / 12
        middle = (a + b) / 2
        material = "carbon" if sin(middle) < -.68 else "paint"
        parametric(g, material, zs, (a, b), foil, (side * cos(middle), sin(middle), 0))
    for z, facing in ((zs[0], -1), (zs[-1], 1)):
        x, y, _, _ = spine(z)
        for j in range(12):
            g.tri("paint", (side * x, y, z), foil(z, tau * j / 12),
                  foil(z, tau * (j + 1) / 12), (0, 0, facing))


def _engine(g):
    g.box("dark", (0, .481, 1.330), (.891, .117, 1.071))
    g.loft("carbon", [(.839, .237, .521, .571), (.913, .313, .501, .644),
                      (1.680, .304, .509, .647), (1.797, .211, .525, .592)])
    for side in (-1, 1):
        # Each bank has six intake runners, a cam cover and a fuel rail.
        g.box("metal", (side * .207, .622, 1.303), (.134, .096, .778), bevel=.027)
        g.box("carbon", (side * .120, .683, 1.312), (.128, .069, .748), bevel=.026)
        g.beam("metal", (side * .252, .672, .961), (side * .252, .672, 1.666), .012)
        for i in range(6):
            z = .988 + i * .127
            g.cylinder("metal", (side * .083, .652, z), (side * .218, .679, z + .018), .025, 8)
            g.quad("accent", (side * .108, .719, z - .018), (side * .150, .719, z - .002),
                   (side * .150, .719, z + .004), (side * .108, .719, z - .012), (0, 1, 0))
    g.beam("metal", (-.381, .700, .921), (.343, .702, 1.759), .013)
    g.beam("metal", (.381, .700, .921), (-.343, .702, 1.759), .013)
    front, rear, edge = SPEC["deck_open"][0]
    cover = Profile([(front, .184, .12), (.821, .242, .56), (.903, .299, .94),
                     (1.055, .319, 1), (1.326, .309, 1), (1.555, .283, .97),
                     (1.755, .229, .80), (1.836, .180, .43), (rear, .157, .12)])
    zs = divisions(cover.z, .12)

    def rails(z):
        w, lift = cover(z)
        return ((w, .005 + .027 * lift), (w + .011, .005 + .022 * lift),
                (w + .020, .005 + .025 * lift), (edge - .009, .004 + .010 * lift),
                (edge, 0.))

    for side in (-1, 1):
        def pane(z, u):
            w, lift = cover(z)
            return g.deck_point(z, side * u * w, .005 + lift * (.045 - .018 * u * u))
        parametric(g, "glass", zs, (0., .33, .67, 1.), pane, (0, 1, 0))
        for j, material in enumerate(("dark", "metal", "carbon", "paint")):
            def rail(z, u):
                (x0, h0), (x1, h1) = rails(z)[j:j + 2]
                return g.deck_point(z, side * _mix(x0, x1, u), _mix(h0, h1, u))
            parametric(g, material, zs, (0., 1.), rail, (0, 1, 0))
        # Turn the complete edge of the service cover down into the aperture.
        for z, facing in ((front, -1), (rear, 1)):
            path = [pane(z, u) for u in (0., .33, .67, 1.)]
            path += [g.deck_point(z, side * x, h) for x, h in rails(z)[1:]]
            for a, b in zip(path, path[1:]):
                g.quad("dark", a, b, g.deck_point(z, b[0], -.003),
                       g.deck_point(z, a[0], -.003), (0, 0, facing))
        for i in range(7):
            z = .961 + i * .111
            def slat(zz, u, lift):
                (x0, h0), (x1, h1) = rails(zz)[2:4]
                x = _mix(x0 + .007, x1 - .007, u)
                h = _mix(h0, h1, (x - x0) / (x1 - x0))
                return g.deck_point(zz, side * x, h + lift)
            a, b = slat(z, 0, .002), slat(z + .016, 1, .002)
            c, d = slat(z + .053, 1, .012), slat(z + .045, 0, .017)
            g.quad("dark", a, b, c, d, (0, 1, -.4))
            g.quad("carbon", d, c, slat(z + .053, 1, .001), slat(z + .045, 0, .001), (0, .2, 1))


def _tailpipe(g, side):
    # A rolled stainless lip and a dark inner bore share each oval contour.
    x, y = side * .506, .312
    section = ((1.02, .014), (1.06, .030), (.99, .040), (.86, .037), (.78, .015))
    angles = [tau * j / 20 for j in range(21)]
    def point(angle, scale, depth):
        return g.end_point(1, x + .097 * scale * cos(angle), y + .048 * scale * sin(angle), depth)
    for j, material in enumerate(("dark", "metal", "chrome", "dark")):
        def surface(angle, t):
            scale = _mix(section[j][0], section[j + 1][0], t)
            depth = _mix(section[j][1], section[j + 1][1], t)
            return point(angle, scale, depth)
        parametric(g, material, angles, (0., 1.), surface, (0, 0, 1))
    core = g.end_point(1, x, y, .014)
    for a, b in zip(angles, angles[1:]):
        g.tri("dark", core, point(a, *section[-1]), point(b, *section[-1]), (0, 0, 1))


def _tail(g):
    # Relief in the rear fascia carries paired broken light bars.
    panel = [(-.810, .479, .586), (-.690, .475, .604), (-.50, .482, .608),
             (-.280, .481, .583), (0, .486, .563), (.280, .481, .583),
             (.50, .482, .608), (.690, .475, .604), (.810, .479, .586)]
    _end_band(g, "carbon", 1, panel, .011)
    for side in (-1, 1):
        lights = [(.055, .532, .543), (.278, .551, .566), (.505, .578, .596),
                  (.676, .575, .595), (.762, .557, .579), (.800, .525, .549)]
        _end_band(g, "brake", 1, [(side * x, lo, hi) for x, lo, hi in lights], .021)
        _end_band(g, "brake", 1, [(side * x, lo - .033, hi - .039) for x, lo, hi in lights[2:]], .022)
        _end_band(g, "reverse_lens", 1, [(side * .294, .497, .508), (side * .429, .501, .512)], .018)
        _pocket(g, 1, [(side * x, y) for x, y in (
            (.288, .356), (.323, .410), (.535, .455), (.774, .466),
            (.792, .401), (.702, .351), (.542, .334))], .028)
        for y in (.393, .416):
            _end_band(g, "carbon", 1, [(side * .483, y, y + .008), (side * .603, y + .012, y + .020),
                                      (side * .727, y + .014, y + .022)], .017)
        _tailpipe(g, side)
    # Continuous diffuser ramp and seven fins with a higher exit under the engine.
    ramp = Profile([(-.830, .248), (-.73, .250), (-.57, .216), (-.36, .262),
                    (0, .279), (.36, .262), (.57, .216), (.73, .250), (.830, .248)])
    for j in range(4):
        def diffuser(x, t):
            h = ramp(x)[0]
            rails = ((.145, -.224), (.148, -.083), (h - .015, .020), (h, .024), (h + .028, .004))
            (y0, d0), (y1, d1) = rails[j:j + 2]
            return g.end_point(1, x, _mix(y0, y1, t), _mix(d0, d1, t))
        parametric(g, "carbon", divisions(ramp.z, .056), (0., 1.), diffuser, (0, -.25 if j < 2 else .2, 1))
    for x in (-.681, -.391, -.182, 0, .182, .391, .681):
        z = g.end_point(1, x, .177, .011)[2]
        outline = [(1.940, .151), (z - .13, .202), (z, .231), (z + .011, .132),
                   (z - .105, .122), (1.967, .133)]
        for side in (-1, 1):
            points = [(x + side * .007, y, zz) for zz, y in outline]
            for j in range(1, len(points) - 1):
                g.tri("carbon", points[0], points[j], points[j + 1], (side, 0, 0))
        for i, (zz, y) in enumerate(outline):
            nz, ny = outline[(i + 1) % len(outline)]
            g.quad("carbon", (x - .007, y, zz), (x + .007, y, zz),
                   (x + .007, ny, nz), (x - .007, ny, nz), (0, 0, 1) if i == 2 else (0, -1, 0))


def detail(g):
    _nose(g)
    for side in (-1, 1):
        _side_intake(g, side)
        _buttress(g, side)
    _engine(g)
    _tail(g)
