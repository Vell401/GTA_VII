"""Sunline Taxi, a purpose-built hack with a tall passenger cell and replaceable corner buffers."""
from math import cos, exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, patch, side_surface, stripe


SPEC = dict(
    id="sunline_taxi", name="Sunline Taxi", category="taxi",
    length=4.66, width=1.92, height=2.070, radius=.343, tire=.215,
    axles=(-1.414, 1.466), clearance=.182, arch_radius=.390,
    paint="#f0ad28", accent="#f5d276", trim="#615b4a", rim=(10, .639, "steel"),
    seats=(-.455, .975), doors=(-1.060, .145, 1.407), pillars=(.145, 1.407),
    pillar_halfwidth=.042, windshield_end=-.667, rear_glass_start=1.497,
    side_glass_end=1.704, front_plate_y=.399, rear_plate_y=.708, plate_text="SLN086",
    body=[
        (-2.290, .799, .835, .865), (-2.191, .861, .902, .909),
        (-1.989, .921, .960, .953), (-1.557, .954, 1.015, .995),
        (-1.251, .946, 1.006, 1.028), (-.940, .920, .988, 1.037),
        (-.315, .914, .986, 1.032), (.244, .922, .998, 1.042),
        (.906, .932, 1.016, 1.060), (1.468, .958, 1.045, 1.073),
        (1.777, .946, 1.049, 1.082), (2.051, .912, 1.015, 1.045),
        (2.206, .862, .963, .995), (2.300, .806, .919, .948),
    ],
    cabin=[
        (-1.228, 1.017, 1.030, .832, .824), (-1.130, 1.016, 1.167, .844, .813),
        (-.837, 1.010, 1.574, .857, .758), (-.667, 1.012, 1.714, .858, .731),
        (-.459, 1.015, 1.778, .859, .736), (-.060, 1.019, 1.803, .864, .754),
        (.570, 1.033, 1.810, .875, .764), (1.180, 1.048, 1.797, .878, .756),
        (1.497, 1.061, 1.747, .866, .737), (1.675, 1.067, 1.646, .850, .729),
        (1.853, 1.068, 1.355, .826, .757), (1.954, 1.051, 1.067, .817, .811),
    ],
)


def flank(z, t):
    for front, rear, depth in ((-1.08, .145, .033), (.145, 1.41, .042)):
        if front < z < rear:
            length = (z - front) / (rear - front)
            press = .407 + .054 * length
            return sin(pi * length) * (-depth * exp(-((t - press) / .205) ** 2)
                                       + .016 * exp(-((t - press - .208) / .086) ** 2))
    return 0


def _front(g):
    grille = [(-.470, .071), (-.448, .108), (-.322, .122), (-.155, .130),
              (0, .132), (.155, .130), (.322, .122), (.448, .108), (.470, .071),
              (.439, -.068), (.356, -.133), (.173, -.148), (0, -.151),
              (-.173, -.148), (-.356, -.133), (-.439, -.068)]
    end_inset(g, -1, 1, 0, .668, grille,
           [(.994, .993, .021, "dark"), (.961, .913, .034, "metal"),
            (.923, .812, .016, "carbon")], "#20282b")
    for y, width, rise in ((.587, .345, .013), (.659, .384, .020), (.726, .403, .021)):
        old = None
        for j in range(13):
            u = j / 6 - 1
            x = width * u
            crown = y + rise * (1 - u * u)
            row = [g.end_point(-1, x, crown + h, d) for h, d in
                   ((-.009, .021), (-.002, .035), (.004, .035), (.009, .023))]
            if old:
                for k, mat in enumerate(("dark", "metal", "chrome")):
                    g.quad(mat, old[k], row[k], row[k + 1], old[k + 1], (0, 0, -1))
            old = row
    # A small enamel sun on the centre bridge meets the upper two crossbars.
    end_inset(g, -1, 1, 0, .714, ellipse(.043, .048, 16),
           [(1, 1, .037, "dark"), (.82, .84, .043, "chrome"),
            (.74, .75, .043, "accent")], "paint")

    for s in (-1, 1):
        pod = [(-.135, -.014), (-.130, .037), (-.093, .084), (-.037, .120),
               (.064, .131), (.111, .102), (.140, .039), (.134, -.035),
               (.100, -.074), (.041, -.101), (-.042, -.108), (-.100, -.080)]
        end_inset(g, -1, s, .627, .676, pod,
               [(.986, .982, .026, "rubber"), (.938, .930, .036, "metal"),
                (.904, .884, .022, "dark")], "#3f494b")
        end_inset(g, -1, s, .618, .676, ellipse(.097, .088),
               [(1, 1, .031, "dark"), (.88, .88, .042, "chrome"),
                (.79, .79, .029, "metal"), (.64, .64, .037, "#94a9ae"),
                (.43, .43, .047, "lamp")], "lamp")
        old = None
        for j in range(19):
            angle = -.26 + j * 3.54 / 18
            row = [g.end_point(-1, s * (.618 + rx * cos(angle)),
                               .676 + ry * sin(angle), .044)
                   for rx, ry in ((.098, .089), (.108, .098))]
            if old:
                g.quad("lamp", *old, row[1], row[0], (0, 0, -1))
            old = row
        sliver = [(-.032, -.007), (.012, -.012), (.033, -.003), (.031, .006),
                  (-.008, .015), (-.032, .009)]
        end_inset(g, -1, s, .677, .779, sliver,
               [(.96, .91, .032, "dark"), (.85, .72, .037, "amber")], "amber")

    lower = [(-.382, .011), (-.315, .031), (0, .031), (.315, .031),
             (.382, .011), (.324, -.023), (0, -.031), (-.324, -.023)]
    end_inset(g, -1, 1, 0, .268, lower, [(.98, .87, .012, "rubber"),
                                          (.91, .54, .006, "dark")], "carbon")


def _bonnet(g):
    for side in (-1, 1):
        old = None
        stations = ((-2.258, .333, .004), (-2.197, .380, .015), (-2.083, .436, .028),
                    (-1.913, .506, .034), (-1.729, .562, .031), (-1.528, .613, .024),
                    (-1.354, .660, .016), (-1.241, .675, .003))
        for z, x, h in stations:
            row = [g.deck_point(z, side * (x + dx), .002 + weight * h) for dx, weight in
                   ((-.086, 0), (-.051, .42), (-.014, 1), (.016, .86), (.055, .20), (.079, 0))]
            if old:
                for k in range(len(row) - 1):
                    g.quad("paint", old[k], row[k], row[k + 1], old[k + 1], (0, 1, 0))
            old = row
        stripe(g, "dark", [(z, x + .085) for z, x, _ in stations], .006,
               deck_surface(g, side), .004, (0, 1, 0))


def _buffers(g, end, side):
    """A ribbed rubber pad turns continuously around each replaceable corner."""
    z_end = g.front if end < 0 else g.rear
    low, high = (.365, .577) if end < 0 else (.378, .586)
    tracks = [(False, u) for u in (0, .06, .18, .43, .67, .84, 1)]
    tracks += [(True, u) for u in (.11, .26, .49, .72, .91, 1)]
    section = ((0, .001), (.09, .022), (.22, .039), (.34, .037), (.39, .027),
               (.46, .037), (.62, .037), (.68, .027), (.75, .037), (.89, .031), (1, .001))
    old = None
    for flank_part, u in tracks:
        # A scarf at each longitudinal end disappears into the stamped bumper skin.
        taper = min(1, (1 - u) * 4.1) if flank_part else min(1, u * 4.1)
        turn = min(1, u * 3.2) if flank_part else max(0, (u - .61) / .39)
        nx = (.70 + .30 * turn) if flank_part else .70 * turn
        nz = .70 * (1 - turn) if flank_part else 1 - .30 * turn
        row = []
        for t, depth in section:
            y = low + (high - low) * t + (1 - taper) * (.050 - .097 * t)
            if flank_part:
                base = g.side_point(z_end - end * .360 * u, y, side)
            else:
                edge_x = abs(g.side_point(z_end, y, side)[0])
                base = g.end_point(end, side * (.375 + (edge_x - .375) * u), y)
            relief = .002 + depth * taper
            row.append((base[0] + side * nx * relief, y, base[2] + end * nz * relief))
        if old:
            for k in range(len(row) - 1):
                g.quad("rubber", old[k], row[k], row[k + 1], old[k + 1],
                       (side * nx, 0, end * nz))
        old = row


def _rear(g):
    for s in (-1, 1):
        shield = [(-.077, .137), (.021, .147), (.077, .130), (.090, .090),
                  (.084, -.085), (.051, -.139), (-.056, -.127), (-.079, -.101)]
        end_inset(g, 1, s, .644, .752, shield,
               [(.997, .997, .020, "rubber"), (.939, .961, .027, "metal"),
                (.871, .912, .026, "#612831")], "#632530")
        for y, size, material in ((.836, .041, "brake"), (.764, .032, "brake"),
                                  (.699, .022, "amber"), (.651, .014, "reverse_lens")):
            band = [(-.061, size * .72), (.036, size), (.064, size * .68),
                    (.063, -size * .72), (-.034, -size), (-.061, -size * .65)]
            end_inset(g, 1, s, .645, y, band,
                   [(.97, .94, .030, "dark"), (.89, .76, .036, material)], material)
        # The tail markers return along the corner, just above the replaceable guard.
        old = None
        for z, h in ((2.043, .008), (2.079, .027), (2.145, .032),
                     (2.202, .032), (2.252, .022), (2.279, .009)):
            row = [g.side_point(z, .785 + h * t, s, gap) for t, gap in
                   ((-1, .0035), (-.77, .010), (.77, .011), (1, .0035))]
            if old:
                for k, mat in enumerate(("dark", "brake", "dark")):
                    g.quad(mat, old[k], row[k], row[k + 1], old[k + 1], (s, 0, 0))
            old = row
    plinth = [(-.302, .028), (-.276, .086), (-.196, .103), (0, .108),
              (.196, .103), (.276, .086), (.302, .028), (.273, -.075),
              (.191, -.098), (0, -.098), (-.191, -.098), (-.273, -.075)]
    end_inset(g, 1, 1, 0, .706, plinth,
           [(.974, .97, .009, "paint"), (.919, .86, .005, "dark")], "#765521")
    for x in (-.122, .122):
        g.beam("dark", g.end_point(1, x, .832, .002), g.end_point(1, x, .837, .035), .014)
    g.box("metal", g.end_point(1, 0, .838, .035), (.267, .023, .025), .008)


def _sides(g, side):
    # One continuous checker repeat across four separate pieces of painted metal.
    start, pitch = -1.944, .064
    spans = ((start, -1.080), (-1.040, .125), (.165, 1.387), (1.427, 1.940))
    panel = side_surface(g, side)
    def point(z, row):
        return panel(z, .775 + .012 * z + .057 * row, .006)

    for i in range(61):
        cell = start + i * pitch
        for a, b in spans:
            lo, hi = max(a, cell), min(b, cell + pitch)
            if hi <= lo:
                continue
            for j in (0, 1):
                g.quad("dark" if (i + j) % 2 == 0 else "accent",
                       point(lo, j), point(hi, j), point(hi, j + 1), point(lo, j + 1),
                       (side, 0, 0))

    # A shallow black sill gives the passenger step a sacrificial edge.
    old = None
    for z, reach in ((-.963, 0), (-.918, .021), (-.827, .036), (-.440, .036),
                     (.121, .036), (.591, .038), (.907, .037), (.983, .022), (1.014, 0)):
        row = [g.side_point(z, y, side, .003 + reach * w) for y, w in
               ((.229, 0), (.243, .86), (.270, 1), (.283, .91), (.308, 0))]
        if old:
            for k, mat in enumerate(("rubber", "dark", "metal", "rubber")):
                g.quad(mat, old[k], row[k], row[k + 1], old[k + 1], (side, 0, 0))
        old = row

    # The sliding passenger pane has a bright thin channel set inside its rubber seal.
    contour = ((.017, .139), (.017, .839), (.028, .901), (.054, .920),
               (.943, .920), (.969, .897), (.983, .848), (.983, .132),
               (.971, .084), (.945, .060), (.065, .060), (.032, .084))
    def pane(z, h, gap):
        return g.cabin_side(z, h / .69, side, gap)
    stripe(g, "metal", [(.185 + 1.181 * u + .055 * t, .69 * t) for u, t in contour],
           .009, pane, .005, (side, 0, 0), closed=True)


def _partition(g):
    z = .170
    g.box("leather", (0, .864, z), (1.581, .328, .056), .021)
    # Fixed glazing either side of the sliding payment window. The slot stays open below it.
    for side in (-1, 1):
        low = (side * .786, 1.022, z)
        high = (side * .720, 1.695, z + .020)
        g.quad("glass", low, high, (side * .205, 1.695, z + .020),
               (side * .205, 1.022, z), (0, 0, 1))
        g.beam("metal", low, high, .012)
        g.beam("dark", (side * .205, 1.022, z), (side * .205, 1.695, z + .020), .010)
        g.beam("dark", high, g.cabin_top(z + .026, side * .953), .015)
        # Grab handles are screwed into the headliner just inboard of the door frame.
        grip = []
        for zz, drop in ((.684, .003), (.707, .065), (.740, .087),
                         (.892, .087), (.927, .066), (.948, .003)):
            x, y, pz = g.cabin_top(zz, side * .903)
            grip.append((x, y - drop, pz))
        for a, b in zip(grip, grip[1:]):
            g.beam("dark", a, b, .014)
    g.beam("metal", (-.720, 1.695, z + .020), (.720, 1.695, z + .020), .013)
    g.quad("glass", (-.215, 1.123, z + .015), (.215, 1.123, z + .015),
           (.215, 1.690, z + .031), (-.215, 1.690, z + .031), (0, 0, 1))
    g.beam("metal", (-.215, 1.123, z + .015), (.215, 1.123, z + .015), .008)
    g.box("metal", (0, 1.018, z + .026), (.390, .014, .123), .005)

    dash_y = min(g.cabin(g.cowl)[0] + .025, g.cabin_top(g.cowl + .047, .76)[1] - .018)
    dz = max(g.cowl + .207, SPEC["seats"][0] - .455) - .090
    g.box("dark", (.106, dash_y + .022, dz), (.120, .043, .053), .007)
    g.box("dark", (.106, dash_y + .075, dz), (.177, .084, .074), .012)
    g.box("#2e4a46", (.096, dash_y + .081, dz + .038), (.128, .050, .005), .002)
    for x in (.064, .084, .104, .124):
        g.box("amber", (x, dash_y + .081, dz + .041), (.012, .006, .002))


_SIGN_LETTERS = (
    (.119, (((0, 1), (1, 1), (1, .78), (.63, .78), (.63, 0), (.37, 0),
             (.37, .78), (0, .78)),)),
    (.123, (((0, 0), (.24, 0), (.34, .27), (.10, .27)),
            ((.10, .27), (.90, .27), (.81, .49), (.19, .49)),
            ((.76, 0), (1, 0), (.90, .27), (.66, .27)),
            ((.19, .49), (.43, .49), (.50, .78), (.31, .78)),
            ((.57, .49), (.81, .49), (.69, .78), (.50, .78)),
            ((.31, .78), (.69, .78), (.61, 1), (.39, 1)))),
    (.119, (((0, 0), (.28, 0), (.50, .321), (.72, 0), (1, 0), (.64, .50),
             (1, 1), (.72, 1), (.50, .679), (.28, 1), (0, 1), (.36, .50)),)),
    (.077, (((.05, 0), (.95, 0), (.95, .19), (.67, .19), (.67, .81), (.95, .81),
             (.95, 1), (.05, 1), (.05, .81), (.33, .81), (.33, .19), (.05, .19)),)),
)


def _dispatch(g):
    x0, base, z0 = g.cabin_top(-.044, 0)
    for side in (-1, 1):
        x, y, z = g.cabin_top(-.044, side * .36)
        g.box("rubber", (x, y + .008, z), (.132, .029, .191), .012)
        g.beam("metal", (x, y + .017, z), (x * .88, base + .091, z0), .025)

    low, high = .069, .264
    cy = (low + high) / 2
    outline = [(-.431, .115), (-.425, .084), (-.393, low), (-.160, low),
               (.160, low), (.393, low), (.425, .084), (.431, .115),
               (.369, .234), (.339, .256), (.264, high), (-.264, high),
               (-.339, .256), (-.369, .234)]
    def surface(end, x, y, depth=0):
        return x0 + x, base + y, z0 + end * (.158 - .057 * (y - low) / (high - low) + depth)

    front, back = [[surface(end, x, y) for x, y in outline] for end in (-1, 1)]
    for i, (x, y) in enumerate(outline):
        j = (i + 1) % len(outline)
        xx, yy = outline[j]
        g.quad("dark", front[i], front[j], back[j], back[i], ((x + xx) / 2, (y + yy) / 2 - cy, 0))
    for end in (-1, 1):
        old = [surface(end, x, y) for x, y in outline]
        for sx, sy, depth, mat in ((.987, .960, .010, "rubber"), (.946, .835, .013, "metal"),
                                   (.921, .755, .011, "dark")):
            new = [surface(end, sx * x, cy + (y - cy) * sy, depth) for x, y in outline]
            for i in range(len(new)):
                j = (i + 1) % len(new)
                g.quad(mat, old[i], old[j], new[j], new[i], (0, 0, end))
            old = new
        for i, pt in enumerate(old):
            g.tri("lamp", surface(end, 0, cy, .011), pt, old[(i + 1) % len(old)], (0, 0, end))
        for side in (-1, 1):
            for y in (.153, .180):
                g.quad("amber", surface(end, side * .307, y - .005, .0125),
                       surface(end, side * .349, y - .005, .0125),
                       surface(end, side * .346, y + .006, .0125),
                       surface(end, side * .307, y + .006, .0125), (0, 0, end))
        # Front and rear must read left-to-right from their respective pavements.
        def face(x, y, gap):
            return surface(end, end * x, y, gap)
        spacing = .023
        left = -(sum(width for width, _ in _SIGN_LETTERS) + spacing * 3) / 2
        for width, contours in _SIGN_LETTERS:
            for contour in contours:
                glyph = [(left + u * width, cy + (v - .5) * .116) for u, v in contour]
                patch(g, "dark", glyph, face, .013, (0, 0, end))
            left += width + spacing


def detail(g):
    _front(g)
    _bonnet(g)
    _rear(g)
    for side in (-1, 1):
        _buffers(g, -1, side)
        _buffers(g, 1, side)
        _sides(g, side)
    _partition(g)
    _dispatch(g)
