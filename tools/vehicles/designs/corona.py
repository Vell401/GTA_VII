"""Corona V12. Low-set two-seat berlinetta with a glazed longitudinal engine bay."""

from math import cos, exp, hypot, sin, tau


SPEC = {
    "id": "corona", "name": "Corona V12", "category": "supercar",
    "length": 4.68, "width": 1.99, "height": 1.160,
    "radius": .350, "tire": .294, "axles": (-1.382, 1.371), "clearance": .145,
    "paint": "#207bd1", "accent": "#c4914c", "caliper": "#cb994a",
    "trim": "#8f7464", "rim": (5, .784, "split"), "rim_color": "#727d86",
    "rear_plate_y": .427, "plate_text": "CBA012", "seats": [-.045],
    "doors": [-.829, .381], "pillars": [], "side_glass_end": .463,
    "body": [
        (-2.315, .794, .474, .437), (-2.236, .875, .537, .465),
        (-2.053, .958, .639, .492), (-1.744, .985, .749, .544),
        (-1.400, .993, .801, .597), (-1.070, .964, .741, .661),
        (-.796, .939, .722, .698), (-.396, .920, .701, .704),
        (.030, .903, .687, .699), (.370, .890, .715, .707),
        (.678, .916, .769, .720), (1.018, .968, .832, .733),
        (1.383, .995, .850, .742), (1.715, .993, .818, .731),
        (2.029, .959, .747, .691), (2.245, .913, .683, .656),
        (2.321, .850, .645, .644),
    ],
    "cabin": [
        (-1.075, .701, .709, .742, .741),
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


def _deck_stripe(g, mat, path, width, gap):
    """Ribbon follows the bonnet curvature, including the wrap around the nose."""
    previous = None
    for i, (x, z) in enumerate(path):
        x0, z0 = path[max(0, i - 1)]
        x1, z1 = path[min(len(path) - 1, i + 1)]
        scale = width / (2 * max(.0001, hypot(x1 - x0, z1 - z0)))
        dx, dz = -(z1 - z0) * scale, (x1 - x0) * scale
        row = g.deck_point(z + dz, x + dx, gap), g.deck_point(z - dz, x - dx, gap)
        if previous:
            g.quad(mat, previous[0], row[0], row[1], previous[1], (0, 1, -.2))
        previous = row


def _end_band(g, mat, end, rows, gap):
    previous = None
    for x, low, high in rows:
        pair = (g.end_point(end, x, low, gap), g.end_point(end, x, high, gap))
        if previous:
            g.quad(mat, previous[0], previous[1], pair[1], pair[0], (0, 0, end))
        previous = pair


def _pocket(g, end, outline, depth):
    """Painted lip, rolled carbon return and recessed backing of a brake or radiator duct."""
    x = sum(p[0] for p in outline) / len(outline)
    y = sum(p[1] for p in outline) / len(outline)

    def ring(scale, gap):
        return [g.end_point(end, _mix(x, px, scale), _mix(y, py, scale), gap) for px, py in outline]

    outer = ring(1.055, .004)
    lip = ring(1, depth)
    reveal = ring(.906, depth + .003)
    inner = ring(.808, .009)
    for j in range(len(outer)):
        k = (j + 1) % len(outer)
        out = (0, 0, end)
        g.quad("paint", outer[j], outer[k], lip[k], lip[j], out)
        g.quad("carbon", lip[j], lip[k], reveal[k], reveal[j], out)
        g.quad("dark", reveal[j], reveal[k], inner[k], inner[j], out)
    center = g.end_point(end, x, y, .009)
    for scale in (.54, .27):
        small = ring(scale, .009)
        for j in range(len(small)):
            k = (j + 1) % len(small)
            g.quad("dark", small[j], small[k], inner[k], inner[j], (0, 0, end))
        inner = small
    for j in range(len(inner)):
        g.tri("dark", center, inner[j], inner[(j + 1) % len(inner)], (0, 0, end))


def _projector(g, side, x, z, radius):
    center = g.deck_point(z, side * x, .019)
    normal = (side * .085, .765, -.638)
    def position(d):
        return tuple(v + d * n for v, n in zip(center, normal))
    for mat, start, end, r in (
            ("dark", -.011, .005, radius * 1.12), ("chrome", .004, .011, radius),
            ("dark", .010, .013, radius * .85), ("lamp", .012, .016, radius * .59)):
        g.cylinder(mat, position(start), position(end), r, 16)


def _lights(g, side):
    # The swept smoked pocket contains two projectors and a continuous L light guide.
    stations = [(-2.282, .499, .740), (-2.239, .530, .800), (-2.168, .671, .844),
                (-2.076, .727, .885), (-1.977, .782, .908), (-1.842, .857, .917),
                (-1.792, .890, .910)]
    previous = None
    for z, left, right in stations:
        pair = (g.deck_point(z, side * left, .012), g.deck_point(z, side * right, .012))
        if previous:
            g.quad("dark", previous[0], pair[0], pair[1], previous[1], (0, 1, -.2))
        previous = pair
    _deck_stripe(g, "metal", [(side * outer, z) for z, _, outer in stations], .010, .018)
    guide = [(.535, -2.265), (.681, -2.257), (.763, -2.209), (.825, -2.111),
             (.857, -2.011), (.880, -1.930), (.897, -1.832)]
    _deck_stripe(g, "lamp", [(side * x, z) for x, z in guide], .024, .022)
    _projector(g, side, .773, -2.092, .044)
    _projector(g, side, .829, -1.993, .029)
    _deck_stripe(g, "amber", [(side * .894, -1.955), (side * .904, -1.888)], .009, .021)
    eyebrow = [(.469, .403, .432), (.586, .408, .439), (.683, .413, .447), (.752, .424, .449)]
    _end_band(g, "dark", -1, [(side * x, lo, hi) for x, lo, hi in eyebrow], .007)
    _end_band(g, "lamp", -1, [(side * x, lo + .011, hi - .008) for x, lo, hi in eyebrow], .011)


def _nose(g):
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
        hood = [(.218, -2.273), (.391, -2.183), (.49, -1.942), (.564, -1.656),
                (.643, -1.382), (.690, -1.173), (.674, -1.105), (.492, -1.128)]
        _deck_stripe(g, "dark", [(side * x, z) for x, z in hood], .0065, .0045)
        # Two shallow, rear-facing pressure relief slots beneath each front fender ridge.
        for z in (-1.528, -1.438):
            slot = [(.608, z - .047), (.666, z - .024), (.758, z + .016), (.794, z + .043)]
            _deck_stripe(g, "carbon", [(side * x, zz) for x, zz in slot], .033, .010)
            _deck_stripe(g, "metal", [(side * x, zz + .014) for x, zz in slot], .005, .012)
    stations = [(-.858, .168, -.083), (-.791, .149, .005), (-.54, .139, .040),
                (-.27, .140, .041), (0, .144, .034), (.27, .140, .041), (.54, .139, .040),
                (.791, .149, .005), (.858, .168, -.083)]
    old = None
    for x, y, depth in stations:
        nose = g.end_point(-1, x, y, depth)
        row = [(x, y - .018, nose[2]), (x, y + .004, nose[2] + .003),
               (x, y + .011, nose[2] + .103)]
        if old:
            g.quad("carbon", old[0], row[0], row[1], old[1], (0, 0, -1))
            g.quad("carbon", old[1], row[1], row[2], old[2], (0, 1, 0))
        old = row


def _side_intake(g, side):
    stations = [(-.273, .298, .320, .012), (-.075, .313, .370, .021),
                (.102, .333, .425, .034), (.308, .354, .519, .067),
                (.536, .377, .629, .100), (.732, .403, .711, .108),
                (.845, .445, .718, .076), (.919, .519, .698, .027)]
    old = None
    for z, low, high, lip in stations:
        row = [g.side_point(z, low - .025, side, .004),
               g.side_point(z, low, side, lip * .56),
               g.side_point(z, low + .025, side, .009),
               g.side_point(z, high - .025, side, .010),
               g.side_point(z, high, side, lip),
               g.side_point(z, high + .019, side, lip * .55),
               g.side_point(z, high + .044, side, .008)]
        if old:
            for j, mat in enumerate(("paint", "carbon", "dark", "carbon", "paint", "paint")):
                g.quad(mat, old[j], row[j], row[j + 1], old[j + 1], (side, 0, -.2))
        old = row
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
    previous = None
    for z, lip in ((-.956, .016), (-.818, .038), (-.35, .065), (.11, .073),
                   (.59, .086), (.823, .064), (.966, .021)):
        y = .175 + .017 * abs(z)
        row = (g.side_point(z, y, side, .006), g.side_point(z, y - .021, side, lip),
               g.side_point(z, y + .008, side, lip), g.side_point(z, y + .054, side, .005))
        if previous:
            for j in range(3):
                g.quad("carbon" if j < 2 else "paint", previous[j], row[j],
                       row[j + 1], previous[j + 1], (side, .25 if j > 0 else -.65, 0))
        previous = row


def _buttress(g, side):
    # Closed, tapered aerofoil sections leave the engine-side tunnel open at both ends.
    stations = [(.116, .548, 1.106, .057, .045), (.266, .574, 1.098, .066, .059),
                (.463, .613, 1.065, .072, .057), (.667, .654, 1.025, .078, .049),
                (.887, .695, .982, .085, .046), (1.108, .728, .934, .091, .043),
                (1.310, .753, .884, .099, .040), (1.509, .775, .838, .113, .035),
                (1.676, .784, .809, .103, .024), (1.783, .778, .787, .062, .015)]
    contour = ((-1, -.20), (-.81, .39), (-.28, .82), (.43, .69),
               (1, .14), (.75, -.58), (.12, -.87), (-.59, -.64))
    old = None
    for z, x, y, w, h in stations:
        row = [(side * (x + u * w), y + v * h, z) for u, v in contour]
        if old:
            for j, (u, v) in enumerate(contour):
                k = (j + 1) % len(row)
                nu, nv = contour[k]
                mat = "carbon" if j in (5, 6) else "paint"
                g.quad(mat, old[j], old[k], row[k], row[j], (side * (u + nu), v + nv, 0))
        old = row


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
            g.cylinder("metal", (side * .083, .652, z), (side * .218, .679, z + .018), .025, 9)
            g.beam("accent", (side * .108, .719, z - .015), (side * .150, .719, z + .001), .004)
    g.beam("metal", (-.381, .700, .921), (.343, .702, 1.759), .013)
    g.beam("metal", (.381, .700, .921), (-.343, .702, 1.759), .013)
    stations = [(.780, .184), (.816, .258), (.891, .306), (1.055, .319),
                (1.326, .309), (1.555, .283), (1.755, .229), (1.836, .179), (1.883, .138)]
    for side in (-1, 1):
        old = None
        for z, w in stations:
            row = [g.deck_point(z, 0, .055), g.deck_point(z, side * w * .60, .051),
                   g.deck_point(z, side * w, .040), g.deck_point(z, side * (w + .015), .039),
                   g.deck_point(z, side * (w + .033), .042),
                   g.deck_point(z, side * .465, .021), g.deck_point(z, side * .478, .003)]
            if old:
                for j, material in enumerate(("glass", "glass", "dark", "metal", "carbon", "paint")):
                    g.quad(material, old[j], row[j], row[j + 1], old[j + 1], (0, 1, 0))
            old = row
        for i in range(7):
            z = .961 + i * .111
            l = .355 if i < 4 else .322
            a = g.deck_point(z, side * l, .045)
            b = g.deck_point(z + .016, side * .442, .032)
            c = g.deck_point(z + .055, side * .442, .047)
            d = g.deck_point(z + .049, side * l, .062)
            g.quad("dark", a, b, c, d, (0, 1, -.4))
            g.quad("metal", d, c, (c[0], c[1] - .008, c[2]),
                   (d[0], d[1] - .008, d[2]), (0, .25, 1))
    for z, facing, w in ((.780, -1, .184), (1.883, 1, .138)):
        g.quad("dark", g.deck_point(z, -w, .005), g.deck_point(z, w, .005),
               g.deck_point(z, w, .041), g.deck_point(z, -w, .041), (0, 0, facing))


def _tailpipe(g, side):
    # A turned stainless reveal around a flattened hexagonal opening.
    x, y = side * .506, .312
    outline = [(-.93, -.51), (-.91, .50), (-.57, .93), (.63, .93),
               (1, .44), (.94, -.54), (.58, -.90), (-.61, -.90)]
    def ring(scale, protrusion):
        return [g.end_point(1, x + u * .099 * scale, y + v * .048 * scale, protrusion)
                for u, v in outline]
    outer, collar, inner = ring(1.10, .032), ring(1, .044), ring(.79, .017)
    core = g.end_point(1, x, y, .014)
    for i in range(len(outer)):
        j = (i + 1) % len(outer)
        g.quad("metal", outer[i], outer[j], collar[j], collar[i], (0, 0, 1))
        g.quad("chrome", collar[i], collar[j], inner[j], inner[i], (0, 0, 1))
        g.tri("dark", core, inner[i], inner[j], (0, 0, 1))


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
    old = None
    for x, exit_y in ((-.830, .248), (-.73, .250), (-.57, .216), (-.36, .262),
                      (0, .279), (.36, .262), (.57, .216), (.73, .250), (.830, .248)):
        row = [g.end_point(1, x, .145, -.224), g.end_point(1, x, .148, -.083),
               g.end_point(1, x, exit_y - .017, .023), g.end_point(1, x, exit_y, .023),
               g.end_point(1, x, exit_y + .032, .005)]
        if old:
            for j in range(4):
                g.quad("carbon", old[j], row[j], row[j + 1], old[j + 1], (0, -.25 if j < 2 else .2, 1))
        old = row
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
    # The ducktail's trailing edge follows the plan curve of the bumper.
    old = None
    for x in (-.803, -.731, -.513, -.25, 0, .25, .513, .731, .803):
        edge = 1 - abs(x / .814) ** 6
        row = [g.deck_point(2.144, x, .001), g.deck_point(2.248, x, .012 + .027 * edge),
               g.deck_point(2.312, x, .023 + .025 * edge), g.deck_point(2.312, x, .004)]
        if old:
            for j in range(3):
                g.quad("carbon" if j == 2 else "paint", old[j], row[j], row[j + 1], old[j + 1],
                       (0, 1, .2) if j < 2 else (0, 0, 1))
        old = row


def detail(g):
    _nose(g)
    for side in (-1, 1):
        _side_intake(g, side)
        _buttress(g, side)
    _engine(g)
    _tail(g)
