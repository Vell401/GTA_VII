"""Vela Spider, a mid-engine two-seater with a twin-cowl engine cover."""
from math import cos, exp, hypot, pi, sin, tau

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, samples, smooth, unit


SPEC = dict(
    id="vela_spider", name="Vela Spider", category="supercar",
    length=4.58, width=1.99, height=1.215, radius=.338, tire=.278,
    axles=(-1.335, 1.325), track=1.655, rim=(5, .754, "split"),
    paint="#e4442c", accent="#b7a593", trim="#b87b4e", caliper="#c48b51",
    clearance=.145, arch_radius=.373, roof="open", windshield_end=-.344,
    seats=(.052,), doors=(-.877, .236), rear_plate_y=.481, plate_text="VLA302",
    body=[
        (-2.290, .825, .591, .536), (-2.220, .875, .633, .552),
        (-2.025, .925, .701, .576), (-1.730, .961, .806, .624),
        (-1.345, .973, .856, .676), (-1.115, .962, .837, .704),
        (-.875, .942, .804, .711), (-.465, .929, .772, .663),
        (-.025, .925, .764, .645), (.239, .932, .778, .652),
        (.453, .950, .810, .680), (.628, .969, .852, .704),
        (.799, .983, .901, .723), (1.020, .992, .936, .738),
        (1.325, .995, .952, .754), (1.632, .986, .920, .773),
        (1.956, .953, .849, .760), (2.158, .910, .793, .739),
        (2.290, .842, .736, .705),
    ],
    cabin=[
        (-1.039, .780, .790, .733, .730), (-.867, .780, .915, .762, .720),
        (-.617, .766, 1.092, .783, .685), (-.418, .751, 1.193, .790, .660),
        (-.344, .747, 1.215, .791, .651), (.052, .745, 1.029, .797, .718),
        (.300, .765, .897, .794, .741), (.615, .814, .817, .767, .763),
    ],
    deck_open=[(-1.039, .615, .724), (.815, 1.814, .166)],
)


def flank(z, t):
    shoulder = .26 + .24 * smooth(-.75, .53, z)
    door = exp(-((z + .09) / .70) ** 4)
    scallop = -.062 * door * exp(-((t - shoulder) / .22) ** 2)
    mouth = exp(-((z - .617) / .270) ** 2 - ((t - .53) / .29) ** 2)
    return scallop - .118 * mouth


def _fairing(g, side):
    # The crest sweeps outboard into the axle crown. The roots intersect the
    # curved skin, leaving the central engine-cover aperture clear.
    form = Profile([
        (.615, .386, .170, .238), (.657, .391, .205, .323),
        (.741, .402, .227, .368), (.867, .419, .232, .350),
        (1.065, .450, .212, .286), (1.271, .481, .182, .201),
        (1.487, .516, .136, .111), (1.680, .546, .085, .043),
        (1.843, .566, .032, .010), (1.898, .570, .008, .002),
    ])

    def skin(z, angle):
        cx, width, rise = form(z)
        x = side * (cx + width * sin(angle))
        return g.deck_point(z, x, -.005 + rise * max(0, cos(angle)) ** .93)

    angles = samples(-pi / 2, pi / 2, pi / 16)
    parametric(g, "paint", divisions(form.z, .10), angles, skin, (0, 1, 0))

    # The forward face is upholstered and nestled inside the painted return.
    z = form.z[0]
    cx, width, _ = form(z)
    last = None
    for angle in angles:
        outer = skin(z, angle)
        x = side * (cx + .86 * width * sin(angle))
        floor = g.deck_point(z, x, -.004)
        inner = (x, floor[1] + .84 * (outer[1] - floor[1]), z - .006)
        row = (outer, inner, floor)
        if last:
            for j, mat in enumerate(("paint", "leather")):
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (0, 0, -1))
        last = row


def _roll_hoop(g, side):
    base, spring = .787, .988
    cx, rx, ry = .385, .162, .178
    path = [(cx - rx, base, -1, 0)]
    for t in samples(0, pi, pi / 16):
        nx, ny, _ = unit((-ry * cos(t), rx * sin(t), 0))
        path.append((cx - rx * cos(t), spring + ry * sin(t), nx, ny))
    path.append((cx + rx, base, 1, 0))

    last = None
    for x, y, nx, ny in path:
        z = .548 + .145 * (y - base)
        ring = []
        for j in range(10):
            c, s = cos(tau * j / 10), sin(tau * j / 10)
            point = (side * (x + .024 * nx * c), y + .024 * ny * c, z + .031 * s)
            normal = unit((side * nx * c / .024, ny * c / .024, s / .031))
            ring.append((point, normal))
        if last:
            for j in range(10):
                k = (j + 1) % 10
                p, n = zip(last[j], last[k], ring[k], ring[j])
                g.quad("metal", *p, n[0], normals=n)
        last = ring
    for foot in (cx - rx, cx + rx):
        g.ellipsoid("rubber", (side * foot, .805, .550), (.041, .016, .047), 12, 4)


def _cockpit(g):
    # The tub closes the footwell, inner door skins and the shelf that carries
    # the hoops. Saddle hides run continuously under the top of each door.
    levels = ((0, .057), (.33, .039), (.70, .040), (.92, .025), (1, .011))
    zs = [-1.035, -.860, -.615, -.344, .052, .300, .480, .613]
    for side in (-1, 1):
        last = None
        for z in zs:
            x, sill, _ = g.cabin_side(z, 0)
            row = [(side * (x - inset), lerp(.298, sill - .007, t), z) for t, inset in levels]
            if last:
                for j, mat in enumerate(("dark", "leather", SPEC["trim"], "leather")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (-side, 0, 0))
                g.quad("rubber", (0, .298, last[0][2]), last[0], row[0],
                       (0, .298, z), (0, 1, 0))
            last = row
    for z, top, toward in ((zs[0], .770, 1), (.480, .799, -1)):
        w = g.cabin_side(z, 0)[0] - .043
        g.quad("leather", (-w, .295, z), (w, .295, z), (w, top, z),
               (-w, top, z), (0, 0, toward))
    for a, b in zip((-.75, -.56, -.38, -.20, 0, .20, .38, .56),
                    (-.56, -.38, -.20, 0, .20, .38, .56, .75)):
        g.quad("leather", (a, .799, .480), (b, .799, .480),
               (b, .814, .615), (a, .814, .615), (0, 1, 0))


def _engine_cover(g):
    # A real opening with a dropped heat shield and seven folded louvres.
    x, za, zb = .166, .815, 1.814
    def skin(z, u, gap):
        return g.deck_point(z, u, gap)
    patch(g, "#171b1c", [(za, -x), (za, x), (zb, x), (zb, -x)], skin,
          -.082, (0, 1, 0))
    for z, inward in ((za, 1), (zb, -1)):
        g.quad("carbon", skin(z, -x, 0), skin(z, x, 0),
               skin(z, x, -.084), skin(z, -x, -.084), (0, 0, inward))
    for i in range(7):
        z = .864 + i * .138
        last = None
        for u in (-x, -.118, 0, .118, x):
            sweep = .026 * (1 - (u / x) ** 2)
            row = [skin(z + sweep + chord, u, gap) for chord, gap in
                   ((0, -.036), (.044, -.008), (.091, .003), (.092, -.010))]
            if last:
                for j, mat in enumerate(("carbon", "dark", "metal")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1],
                           (0, 1, 0) if j < 2 else (0, 0, 1))
            last = row


def _inlet(g, side):
    face = side_surface(g, side)
    outward = (side, 0, 0)
    outline = [(.251, .337), (.350, .403), (.524, .544), (.679, .678),
               (.774, .730), (.855, .735), (.914, .695), (.903, .615),
               (.835, .490), (.733, .386), (.594, .317), (.433, .295), (.313, .303)]
    cx, cy = .658, .488
    perimeter = []
    for a, b in zip(outline, outline[1:] + outline[:1]):
        spans = samples(0, 1, .070 / hypot(b[0] - a[0], b[1] - a[1]))
        perimeter.extend((lerp(a[0], b[0], t), lerp(a[1], b[1], t)) for t in spans[:-1])
    last = [face(z, y, .006) for z, y in perimeter]
    for sx, sy, gap, lip, mat in ((.97, .94, .017, .042, "paint"),
                                  (.91, .86, .017, .042, "carbon"),
                                  (.84, .76, .016, 0, "#272d30")):
        ring = [(cx + (z - cx) * sx, cy + (y - cy) * sy) for z, y in perimeter]
        row = [face(z, y, gap + lip * smooth(.40, .79, z)) for z, y in ring]
        for i in range(len(row)):
            j = (i + 1) % len(row)
            g.quad(mat, last[i], last[j], row[j], row[i], outward)
        last = row
    patch(g, "#141b1d", ring, face, .016, outward, max_step=.065)
    for a, b in [((.563, .412), (.802, .489)), ((.614, .497), (.842, .584))]:
        path = [a, (lerp(a[0], b[0], .51), lerp(a[1], b[1], .45)), b]
        stripe(g, "carbon", path, .019, face, .025, outward, max_step=.05)

    # A folded, outward-flared sill joins the front sill cut to the scoop.
    last = None
    for z, expansion, crest in ((-.953, .008, .205), (-.864, .033, .218),
                                (-.612, .041, .215), (-.237, .044, .218),
                                (.138, .046, .245), (.420, .043, .283),
                                (.690, .033, .303), (.912, .009, .254)):
        row = [face(z, crest, .002), face(z, crest - .040, expansion * .83),
               face(z, .160, expansion), face(z, .139, .002)]
        if last:
            for j, mat in enumerate(("paint", "carbon", "dark")):
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], outward)
        last = row


def _nose(g, side):
    face = end_surface(g, -1, side)
    forward = (0, 0, -1)
    socket = [(-.220, .001), (-.170, .021), (.043, .038), (.157, .051),
              (.205, .047), (.213, .026), (.191, -.015), (.142, -.033),
              (-.076, -.031), (-.179, -.019)]
    end_inset(g, -1, side, .563, .506, socket, [
        (.98, .94, .016, "paint"), (.94, .80, .022, "carbon"),
        (.91, .72, .010, "metal")], "#263138", max_step=.066)
    for x, y, width, rise in ((.419, .510, .085, .004), (.523, .517, .104, .008),
                              (.631, .528, .090, .008), (.717, .536, .062, .004)):
        l, r = x - width / 2, x + width / 2
        blade = [(l, y - .006), (l + .008, y + .008), (r, y + .008 + rise),
                 (r - .010, y - .006 + rise)]
        patch(g, "lamp", blade, face, .025, forward)
    for x, y in ((.627, .501), (.690, .505)):
        end_inset(g, -1, side, x, y, ellipse(.023, .013, 12),
                  [(.86, .83, .029, "chrome"), (.69, .65, .025, "dark")],
                  "#a5c2c7", base_gap=.010)
    stripe(g, "amber", [(.745, .525), (.750, .512), (.745, .501)],
           .012, face, .024, forward)

    duct = [(-.337, -.063), (-.280, -.005), (-.117, .083), (.065, .102),
            (.217, .086), (.265, .051), (.241, -.029), (.173, -.094),
            (.055, -.112), (-.245, -.100)]
    end_inset(g, -1, side, .519, .336, duct, [
        (.98, .95, .033, "paint"), (.95, .86, .040, "carbon"),
        (.86, .70, .009, "#343d41")], "#151c20", max_step=.084)
    for a, b in [((.399, .310), (.719, .315)), ((.459, .358), (.734, .364))]:
        stripe(g, "carbon", [a, b], .013, face, .016, forward, max_step=.08)

    bonnet = deck_surface(g, side)
    seam = [(-2.218, .339), (-2.059, .379), (-1.827, .447), (-1.568, .515),
            (-1.334, .587), (-1.177, .653), (-1.080, .695)]
    stripe(g, "dark", seam, .0065, bonnet, .004, (0, 1, 0), max_step=.055)
    last = None
    for j, (z, x) in enumerate(seam):
        lift = .024 * sin(pi * j / (len(seam) - 1))
        row = [bonnet(z, x + dx, .002 + f * lift) for dx, f in
               ((.010, 0), (.036, .74), (.055, 1), (.087, .52), (.124, 0))]
        if last:
            for k in range(len(row) - 1):
                g.quad("paint", last[k], row[k], row[k + 1], last[k + 1], (0, 1, 0))
        last = row


def _tail(g, side):
    face = end_surface(g, 1, side)
    aft = (0, 0, 1)
    pocket = [(-.309, -.013), (-.268, .015), (-.078, .041), (.150, .055),
              (.247, .052), (.290, .025), (.265, -.030), (.194, -.050),
              (.005, -.038), (-.213, -.038)]
    end_inset(g, 1, side, .515, .640, pocket, [
        (.986, .94, .016, "paint"), (.96, .81, .024, "carbon"),
        (.94, .74, .010, "#622630")], "#4b2229", max_step=.068)
    for x, y, w, rise in ((.291, .632, .098, .010), (.417, .643, .132, .010),
                          (.562, .652, .134, .008), (.696, .656, .108, .002)):
        l, r = x - w / 2, x + w / 2
        patch(g, "brake", [(l, y - .008), (l + .014, y + .011),
                           (r, y + .011 + rise), (r - .017, y - .008 + rise)],
              face, .026, aft)
    stripe(g, "amber", [(.676, .621), (.731, .623), (.758, .626)], .012, face, .024, aft)
    stripe(g, "reverse_lens", [(.487, .622), (.545, .626)], .009, face, .021, aft)
    trim = [(.018, .347), (.173, .362), (.324, .444), (.505, .457),
            (.685, .428), (.760, .366), (.718, .246), (.603, .209),
            (.340, .201), (.131, .223), (.018, .219)]
    patch(g, "carbon", trim, face, .009, aft)
    tip = [(-.107, -.008), (-.090, .037), (-.043, .045), (.081, .045),
           (.109, .023), (.093, -.030), (.049, -.045), (-.072, -.043)]
    end_inset(g, 1, side, .568, .348, tip, [
        (.97, .96, .031, "dark"), (.91, .82, .047, "chrome"),
        (.84, .68, .017, "metal")], "#161b1f", base_gap=.010, max_step=.052)
    for x in (.238, .380):
        root = face(x, .242, .011)
        bottom = face(x, .163, .030)
        a = (x * side, .149, root[2] - .228)
        for offset in (-.009, .009):
            g.tri("carbon", (root[0] + offset, *root[1:]),
                  (bottom[0] + offset, *bottom[1:]), (a[0] + offset, *a[1:]),
                  (-1 if offset < 0 else 1, 0, 0))
        g.quad("dark", (bottom[0] - .009, *bottom[1:]), (bottom[0] + .009, *bottom[1:]),
               (root[0] + .009, *root[1:]), (root[0] - .009, *root[1:]), aft)


def _splitter(g):
    face = end_surface(g, -1)
    last = None
    for x in samples(-.773, .773, .095):
        u = abs(x) / .773
        y = .173 + .024 * u ** 3
        reach = .027 + .042 * u ** 2
        row = [face(x, y + .017, -.009), face(x, y + .005, reach),
               face(x, y - .009, reach - .003), face(x, y - .013, -.004)]
        if last:
            for j, mat in enumerate(("carbon", "dark", "carbon")):
                normal = ((0, 1, 0), (0, 0, -1), (0, -1, 0))[j]
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], normal)
        last = row


def detail(g):
    _cockpit(g)
    _engine_cover(g)
    _splitter(g)
    for side in (-1, 1):
        _fairing(g, side)
        _roll_hoop(g, side)
        _inlet(g, side)
        _nose(g, side)
        _tail(g, side)
