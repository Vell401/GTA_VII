"""Surfside Microbus, a split-screen beach coach with a rear-mounted engine."""
from math import hypot, sqrt

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, samples, smooth


SPEC = dict(
    id="surfside", name="Surfside Microbus", category="van",
    length=4.57, width=1.81, height=2.14, radius=.326, tire=.183,
    axles=(-1.235, 1.220), track=1.532, rim=(10, .567, "steel"),
    paint="#299c96", accent="#f1dfb2", trim="#a66c49", rim_color="#e8d6b1",
    clearance=.254, arch_radius=.365, plate_text="SURF63",
    front_plate_y=.556, rear_plate_y=.813, wipers=False,
    seats=(-1.380, -.284, .877), doors=(-1.875, -1.055), pillars=(),
    windshield_end=-1.795, rear_glass_start=1.879, side_glass_end=1.948,
    body=[
        (-2.192, .757, 1.224, 1.266), (-2.142, .805, 1.242, 1.276),
        (-2.011, .861, 1.259, 1.287), (-1.805, .892, 1.269, 1.295),
        (-1.235, .905, 1.267, 1.294), (-.610, .896, 1.261, 1.288),
        (.238, .894, 1.261, 1.288), (1.220, .905, 1.268, 1.295),
        (1.779, .897, 1.268, 1.294), (2.035, .863, 1.260, 1.287),
        (2.140, .818, 1.246, 1.277), (2.194, .770, 1.231, 1.270),
    ],
    cabin=[
        (-2.012, 1.266, 1.276, .800, .793), (-1.963, 1.270, 1.463, .820, .804),
        (-1.897, 1.272, 1.698, .832, .807), (-1.795, 1.273, 1.890, .839, .805),
        (-1.671, 1.274, 1.934, .845, .809), (-1.236, 1.272, 1.954, .850, .817),
        (-.524, 1.268, 1.961, .842, .819), (.450, 1.268, 1.963, .842, .820),
        (1.240, 1.273, 1.958, .850, .818), (1.677, 1.273, 1.946, .844, .813),
        (1.879, 1.270, 1.905, .831, .802), (1.979, 1.269, 1.718, .818, .790),
        (2.062, 1.263, 1.438, .788, .763), (2.102, 1.259, 1.270, .765, .754),
    ],
)

# The tip and the two swept arms of the paint break meet the belt on either flank.
NOSE_LINE = Profile([(0, .665), (.09, .684), (.32, .814), (.62, 1.003),
                     (.84, 1.094), (1, 1.111)])
POSTS = (-1.055, -.458, .113, .681, 1.245)


def _belt(z):
    return 1.111 + .008 * smooth(-2.192, -1.70, z) - .014 * smooth(1.43, 2.194, z)


def _two_tone(g):
    for end, z in ((-1, g.front), (1, g.rear)):
        width, shoulder, _ = g.body(z)

        def face(u, v):
            low = NOSE_LINE(abs(u))[0] if end < 0 else _belt(z)
            y = lerp(low, shoulder, v)
            x = u * g.side_point(z, y)[0]
            rise = g.deck_point(z, u * width * .94)[1] - shoulder
            return g.end_point(end, x, y + rise * v, .0045)

        us = divisions([-1, -.84, -.62, -.32, -.09, 0, .09, .32, .62, .84, 1], .10)
        parametric(g, "accent", us, [0, .18, .46, .74, 1], face, (0, 0, end))
        line = [face(u, 0)[:2] for u in us]
        stripe(g, "chrome", line, .012, end_surface(g, end), .010, (0, 0, end))

    for side in (-1, 1):
        flank = side_surface(g, side)
        zs = divisions(g.body.z, .13)
        parametric(g, "accent", zs, [0, .37, .72, 1],
                   lambda z, t: flank(z, lerp(_belt(z), g.body(z)[1], t), .005),
                   (side, 0, 0))
        stripe(g, "chrome", [(z, _belt(z)) for z in zs], .012, flank, .009, (side, 0, 0))
        for a, b, under_cabin in ((g.front, g.cowl, False), (g.cowl, g.tailglass, True),
                                  (g.tailglass, g.rear, False)):
            zs = divisions([a, b] + [z for z in g.cabin.z + g.body.z if a < z < b], .16)

            def deck(z, t):
                outer = .94 * g.body(z)[0]
                base, _, inner, _ = g.cabin(z)
                inner = min(outer - .004, inner) if under_cabin else 0
                x, y, zz = g.deck_point(z, side * lerp(inner, outer, t))
                if under_cabin:
                    y += (base - g.deck_point(z, inner)[1]) * (1 - smooth(0, 1, t))
                return x, y + .005, zz

            parametric(g, "accent", zs, [0, .35, .70, 1], deck, (0, 1, 0))
    for z, end in ((g.cowl, -1), (g.tailglass, 1)):
        def rail(u, v):
            lo = g.deck_point(z, u * g.cabin(z)[2], .005)
            hi = g.cabin_top(z, u, .005)
            return tuple(lerp(a, b, v) for a, b in zip(lo, hi))
        parametric(g, "accent", samples(-1, 1, .10), [0, 1], rail, (0, 1, end))


def _roof(g, z, u):
    x, y, zz = g.cabin_top(z, u)
    rise = .053 * smooth(g.header, -1.47, z) * (1 - smooth(1.55, g.backlight, z))
    return x, y + .006 + rise * (1 - u ** 4), zz


def _glasshouse(g):
    roof_stations = divisions([g.header, g.backlight] +
                              [z for z in g.cabin.z if g.header < z < g.backlight], .15)
    parametric(g, "accent", roof_stations, samples(-1, 1, .11),
               lambda z, u: _roof(g, z, u), (0, 1, 0))
    for start, finish, end in ((g.cowl, g.header, -1), (g.backlight, g.tailglass, 1)):
        zs = divisions([start, finish] + [z for z in g.cabin.z if start < z < finish], .023)

        def pane(z, u, d=.006):
            x, y, zz = g.cabin_top(z, u)
            return x, y + d * .45, zz + end * d

        for a, b in ((-1, -.945), (.945, 1)):
            parametric(g, "accent", zs, [a, b], pane, (0, .3, end))
        if end < 0:
            for a, b, mat, gap in ((-.034, -.021, "rubber", .009),
                                   (-.021, .021, "accent", .013),
                                   (.021, .034, "rubber", .009)):
                parametric(g, mat, zs, [a, b], lambda z, u: pane(z, u, gap), (0, .3, -1))
            for side in (-1, 1):
                def mount(u, t):
                    return pane(lerp(start, finish, t), side * u, .019)
                g.beam("metal", mount(.775, .065), mount(.530, .206), .008)
                g.beam("rubber", mount(.207, .252), mount(.815, .159), .009)

    for side in (-1, 1):
        def side_glass(z, t, gap=.008):
            return g.cabin_side(z, t, side, gap)

        previous = None
        for z in roof_stations:
            x, y, zz = g.cabin_top(z, side)
            gutter = [(x + side * dx, y + dy, zz) for dx, dy in
                      ((.006, -.018), (.016, -.014), (.018, -.003), (.012, .004), (0, .006))]
            if previous:
                for i, material in enumerate(("accent", "metal", "accent", "accent")):
                    g.quad(material, previous[i], gutter[i], gutter[i + 1], previous[i + 1],
                           (side, .35, 0))
            previous = gutter

        zs = divisions(g.cabin.z, .094)
        for low, high, mat in ((0, .085, "accent"), (.085, .101, "rubber"),
                               (.870, .887, "rubber"), (.887, 1, "accent")):
            parametric(g, mat, zs, [low, high], side_glass, (side, 0, 0))

        # A pressed window opening has a finite draw radius at all four corners.
        # The end posts spread at the windscreen and the curved rear hatch.
        spans = (.085, .101, .112, .133, .162, .205, .49, .767, .810, .839, .860, .870, .887)
        for j in range(len(POSTS) + 2):
            for mat, band in (("accent", (0, 1)), ("rubber", (-1, 0)), ("rubber", (1, 2))):
                if (j == 0 and band[0] == -1) or (j == len(POSTS) + 1 and band[0] == 1):
                    continue

                def post(t, q):
                    corner = max(0, 1 - min(t - .085, .887 - t) / .12)
                    flare = .072 * (1 - sqrt(max(0, 1 - corner * corner)))
                    if j == 0:
                        left, right = g.cowl, lerp(-1.899, -1.709, t) + flare
                    elif j == len(POSTS) + 1:
                        left, right = lerp(1.920, 1.807, t) - flare, g.tailglass
                    else:
                        center = POSTS[j - 1] + .022 * t
                        left, right = center - .030 - flare, center + .030 + flare
                    limits = {-1: left - .010, 0: left, 1: right, 2: right + .010}
                    return side_glass(lerp(limits[band[0]], limits[band[1]], q), t, .0105)

                across = [0, .25, .50, .75, 1] if j in (0, len(POSTS) + 1) else [0, .5, 1]
                parametric(g, mat, spans, across, post, (side, 0, 0))


def _round_lamp(g, end, side, x, y, radius, lens):
    depth = min(.052, radius * .53)
    end_inset(g, end, side, x, y, ellipse(radius, radius, 24),
              [(.99, .99, depth * .34, "rubber"), (.93, .93, depth * .83, "chrome"),
               (.84, .84, depth * .96, "chrome"), (.805, .805, depth * .74, "dark"),
               (.71, .71, depth * 1.02, lens), (.43, .43, depth * 1.16, lens)],
              lens, base_gap=.005)
    if radius > .060:
        face = end_surface(g, end, side)
        for offset in (-.37, 0, .37):
            rx = x + radius * offset
            for a, b, da, db in ((-.50, 0, 1.06, 1.19), (0, .50, 1.19, 1.06)):
                g.beam(lens, face(rx, y + a * radius, da * depth),
                       face(rx, y + b * radius, db * depth), .0025)


def _bumper(g, end, side):
    z = g.front if end < 0 else g.rear
    front = end_surface(g, end, side)
    y = .410
    edge = g.side_point(z, y)[0]
    points = [front(edge * f, y, .064) for f in (0, .27, .57, .81, .95, 1)]
    for dz, gap in ((.027, .031), (.076, .042), (.144, .044), (.225, .036)):
        points.append(g.side_point(z - end * dz, y, side, gap))
    # Rolled ends turn back onto the corners, below the headlamps and the engine lid.
    section = [(-.024, -.049), (.009, -.054), (.027, -.039), (.033, -.011),
               (.034, .009), (.031, .031), (.013, .050), (-.024, .053),
               (-.035, .030), (-.035, -.030)]
    previous = None
    for i, (x, _, zz) in enumerate(points):
        a = points[max(0, i - 1)]
        b = points[min(len(points) - 1, i + 1)]
        dx, dz = b[0] - a[0], b[2] - a[2]
        length = hypot(dx, dz)
        nx, nz = -side * end * dz / length, side * end * dx / length
        row = [(x + nx * d, y + h, zz + nz * d) for d, h in section]
        if previous:
            for k, (depth, h) in enumerate(section):
                n = (k + 1) % len(section)
                d = depth + section[n][0]
                g.quad("rubber" if k == 3 else "accent", previous[k], row[k], row[n],
                       previous[n], (nx * d, h + section[n][1], nz * d))
        if i == len(points) - 1:
            for k in range(1, len(row) - 1):
                g.tri("accent", row[0], row[k], row[k + 1], (dx, 0, dz))
        previous = row
    g.box("metal", front(.453, .415, .023), (.064, .052, .110), .011)
    g.box("chrome", front(.453, .447, .087), (.060, .178, .052), .019)


def _ends(g):
    for side in (-1, 1):
        _round_lamp(g, -1, side, .557, .794, .112, "lamp")
        _round_lamp(g, -1, side, .566, 1.147, .040, "amber")
        _round_lamp(g, 1, side, .627, .786, .071, "brake")
        _round_lamp(g, 1, side, .628, .942, .041, "amber")
        _bumper(g, -1, side)
        _bumper(g, 1, side)
    front, back = end_surface(g, -1), end_surface(g, 1)
    for y, w in ((.964, .083), (.989, .112)):
        stripe(g, "chrome", [(-w, y + .016), (-.025, y), (.025, y), (w, y + .016)],
               .012, front, .012, (0, 0, -1))
    lid = [(-.501, .503), (.501, .503), (.531, .537), (.531, .971), (.506, 1.007),
           (.448, 1.023), (-.448, 1.023), (-.506, 1.007), (-.531, .971), (-.531, .537)]
    stripe(g, "dark", lid, .011, back, .008, (0, 0, 1), closed=True)
    g.box("chrome", back(0, .943, .018), (.110, .032, .044), .009)
    for x in (-.337, .337):
        for y in (.644, .686, .728):
            stripe(g, "dark", [(x - .101, y), (x + .101, y)], .013,
                   back, .008, (0, 0, 1))


def _saloon(g):
    # Bridge the two upholstered sections into continuous benches, with a grip
    # bolted to the back of each row for passengers using the double side door.
    for z in g.spec["seats"][1:]:
        sill = g.cabin_side(z, 0)[1]
        g.box(g.spec["trim"], (0, sill - .292, z), (.395, .077, .393), .032)
        rows = [(sill - .309, z + .147, .066), (sill + .062, z + .194, .059),
                (sill + .175, z + .222, .052), (sill + .202, z + .238, .037)]
        previous = None
        for y, center, half in rows:
            row = [(x, y, center + d) for x, d in
                   ((-.245, -half), (.245, -half), (.245, half), (-.245, half))]
            if previous:
                for j, outward in enumerate(((0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0))):
                    k = (j + 1) % 4
                    g.quad(g.spec["trim"], previous[j], row[j], row[k], previous[k], outward)
            previous = row
        g.quad(g.spec["trim"], *previous, (0, 1, 0))
        for side in (-1, 1):
            g.beam("metal", (side * .546, sill + .130, z + .259),
                   (side * .546, sill + .156, z + .324), .011)
        g.beam("chrome", (-.546, sill + .156, z + .324), (.546, sill + .156, z + .324), .011)

    side = side_surface(g, 1)
    for z in (-.458, .113):
        stripe(g, "dark", [(z, .334), (z, .990), (z, 1.14), (z, 1.26)], .010,
               side, .012, (1, 0, 0))
    threshold = [(-1.055, .653), (-.978, .581), (-.899, .474), (-.848, .334),
                 (-.790, .320), (.072, .320), (.113, .334)]
    stripe(g, "dark", threshold, .010, side, .008, (1, 0, 0))
    for z in (-.539, -.381):
        g.beam("chrome", side(z - .036, 1.019, .025), side(z + .035, 1.023, .025), .010)
        g.cylinder("metal", side(z, 1.020, .003), side(z, 1.020, .026), .015, 10)
    for z in (-1.014, .137):
        for y in (.762, 1.044):
            g.cylinder("metal", side(z, y - .025, .009), side(z, y + .025, .009), .015, 10)
    g.box("rubber", (.860, .288, -.353), (.143, .037, .913), .013)
    g.box("metal", (.918, .307, -.353), (.014, .008, .875), .003)


def _engine_vents(g, side):
    face = side_surface(g, side)
    for i in range(9):
        z = 1.388 + .055 * i
        low = .884 + .017 * ((i - 4) / 4) ** 2
        outline = [(z - .011, low), (z + .013, low + .008), (z + .040, 1.052),
                   (z + .032, 1.065), (z + .009, 1.058), (z - .016, low + .014)]
        patch(g, "dark", outline, face, .006, (side, 0, 0))
        a, b, c, d = (face(z - .017, low + .012, .004), face(z - .003, low + .014, .024),
                      face(z + .027, 1.055, .024), face(z + .007, 1.060, .004))
        g.quad("paint", a, b, c, d, (side, 0, 0))
        g.quad("metal", b, face(z + .002, low + .018, .013),
               face(z + .032, 1.052, .013), c, (side, 0, 1))


def _rack(g):
    z0, z1 = -.012, 1.355
    bed = max(_roof(g, z, 0)[1] for z in (z0, .62, z1)) + .040
    for z in (z0 + .073, z1 - .073):
        for side in (-1, 1):
            foot = _roof(g, z, side * .807)
            x, y, zz = foot
            g.box("rubber", (x, y + .004, zz), (.066, .017, .103), .005)
            g.beam("metal", (x, y + .010, zz), (side * .606, bed, z), .014)
        g.beam("metal", (-.621, bed, z), (.621, bed, z), .014)
    for i, x in enumerate((-.482, -.322, -.161, 0, .161, .322, .482)):
        g.box(("#aa754d", "#be8b59")[i % 2], (x, bed + .020, (z0 + z1) * .5),
              (.077, .022, z1 - z0), .007)
    for side in (-1, 1):
        for z, turn in ((z0, 1), (z1, -1)):
            g.beam("metal", (side * .606, bed, z + turn * .073),
                   (side * .606, bed + .068, z + turn * .025), .011)
            g.beam("metal", (side * .606, bed + .068, z + turn * .025),
                   (side * .581, bed + .068, z), .010)
        g.beam("metal", (side * .606, bed + .068, z0 + .025),
               (side * .606, bed + .068, z1 - .025), .010)
    for z in (z0, z1):
        g.beam("metal", (-.581, bed + .068, z), (.581, bed + .068, z), .010)


def detail(g):
    _two_tone(g)
    _glasshouse(g)
    _ends(g)
    _saloon(g)
    for side in (-1, 1):
        _engine_vents(g, side)
    _rack(g)
