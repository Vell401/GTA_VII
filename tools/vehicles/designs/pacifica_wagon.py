"""Pacifica Estate, a long-roof family wagon in slate blue."""

from math import atan2, cos, exp, pi, sin

from coachwork import deck_surface, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, add, divisions, lerp, mul, oriented_normal, parametric, smooth, sub, unit


SPEC = dict(
    id="pacifica_wagon", name="Pacifica Estate", category="wagon",
    length=5.015, width=1.86, height=1.526, radius=.338, tire=.218,
    axles=(-1.475, 1.445), track=1.599, clearance=.163, arch_radius=.379,
    rim=(7, .675, "split"), rim_color="#aab4bb", paint="#577888", trim="#927b64",
    seats=(-.315, .625), doors=(-1.081, .135, 1.096), pillars=(.135, 1.096),
    pillar_halfwidth=.042, windshield_end=-.565, rear_glass_start=1.981,
    side_glass_end=2.068, front_plate_y=.505, rear_plate_y=.697, plate_text="PCF219",
    body=[
        (-2.448, .817, .790, .803), (-2.341, .870, .834, .821),
        (-2.055, .910, .876, .851), (-1.667, .927, .923, .881),
        (-1.475, .930, .933, .898), (-1.198, .916, .926, .925),
        (-.760, .902, .921, .933), (-.178, .895, .924, .937),
        (.511, .900, .936, .947), (.963, .915, .959, .962),
        (1.445, .930, .990, .990), (1.865, .924, .995, .998),
        (2.219, .896, .988, .992), (2.469, .850, .974, .991),
    ],
    cabin=[
        (-1.218, .925, .931, .829, .821), (-1.042, .924, 1.091, .832, .802),
        (-.810, .924, 1.300, .834, .761), (-.565, .923, 1.434, .834, .731),
        (-.339, .925, 1.477, .834, .726), (.120, .930, 1.489, .835, .729),
        (.791, .944, 1.489, .842, .734), (1.374, .968, 1.480, .854, .740),
        (1.796, .981, 1.466, .853, .743), (1.981, .987, 1.449, .852, .744),
        (2.101, .988, 1.411, .845, .742), (2.211, .988, 1.298, .828, .741),
        (2.321, .985, 1.128, .795, .739), (2.383, .982, .990, .747, .737),
    ],
)


def flank(z, t):
    shoulder = .76 + .034 * z
    door = exp(-((z + .06) / 1.43) ** 4)
    return door * (.025 * exp(-((t - shoulder) / .068) ** 2) -
                   .038 * exp(-((t - shoulder + .19) / .18) ** 2))


def _front(g):
    face = end_surface(g, -1)
    grille = [(-.442, .080), (-.398, .093), (.398, .093), (.442, .080),
              (.434, .048), (.353, -.072), (.307, -.089), (-.307, -.089),
              (-.353, -.072), (-.434, .048)]
    end_inset(g, -1, 1, 0, .679, grille,
              [(.985, .93, .031, "paint"), (.951, .84, .030, "metal"),
               (.926, .76, .011, "dark")], "#263237")
    # Opposed, swept vanes meet at a short bridge under the leading edge of the bonnet.
    for side in (-1, 1):
        half = end_surface(g, -1, side)
        for x in (.035, .097, .159, .221, .283, .345):
            low = .620 + .027 * (x / .345) ** 4
            path = [(x - .018, low), (x - .012, .671), (x + .017, .741)]
            stripe(g, "dark", path, .018, half, .023, (0, 0, -1))
            stripe(g, "metal", path, .006, half, .025, (0, 0, -1))
        lens = [(-.171, .038), (-.055, .063), (.119, .061), (.166, .046),
                (.169, .009), (.136, -.046), (.084, -.056), (-.132, -.033),
                (-.170, -.009)]
        end_inset(g, -1, side, .618, .709, lens,
                  [(.983, .96, .031, "paint"), (.951, .87, .033, "dark"),
                   (.918, .78, .016, "metal")], "#38474d")
        brow = [(.464, .736), (.563, .756), (.727, .754), (.768, .743), (.761, .718)]
        stripe(g, "lamp", brow, .014, half, .035, (0, 0, -1))
        for x, y in ((.547, .712), (.675, .704)):
            optic = [(-.039, .017), (.028, .018), (.043, .007), (.035, -.012),
                     (-.029, -.016), (-.043, -.004)]
            end_inset(g, -1, side, x, y, optic,
                      [(.90, .85, .031, "chrome"), (.69, .65, .025, "dark")],
                      "lamp", base_gap=.018)
        stripe(g, "amber", [(.716, .679), (.746, .681), (.762, .698)], .011,
               half, .030, (0, 0, -1))
        crease = [(-2.362, .477), (-2.055, .567), (-1.667, .639), (-1.246, .708)]
        stripe(g, "dark", crease, .006, deck_surface(g, side), .003, (0, 1, 0))

    lower = [(-.659, .062), (-.570, .073), (.570, .073), (.659, .062),
             (.602, -.041), (.561, -.057), (-.561, -.057), (-.602, -.041)]
    end_inset(g, -1, 1, 0, .310, lower,
              [(.988, .92, .033, "paint"), (.951, .75, .018, "dark")], "#293338")
    for y, w in ((.291, .551), (.330, .577)):
        stripe(g, "dark", [(-w, y + .005), (-.30, y), (.30, y), (w, y + .005)],
               .014, face, .027, (0, 0, -1))


def _roof_rail(g, side):
    # A hollow-ground extrusion stands clear of the roof between its three cast feet.
    stations = [(-.492, .000, .012, .017), (-.427, .000, .039, .027),
                (-.299, .000, .063, .033), (-.172, .039, .070, .029),
                (.491, .046, .075, .029), (.587, .026, .075, .031),
                (.626, .000, .074, .032), (.681, .000, .074, .032),
                (.732, .042, .074, .029), (1.575, .039, .069, .029),
                (1.724, .000, .061, .033), (1.837, .000, .033, .027),
                (1.891, .000, .012, .015)]
    section = [(-.82, .17), (-.70, .83), (-.40, 1), (.57, 1), (.96, .76),
               (1, .32), (.73, .10), (.56, 0), (-.52, 0)]
    previous = None
    for z, low, high, width in stations:
        x, y, pz = g.cabin_top(z, side * .831)
        row = [(x + side * u * width, y + lerp(low, high, v) - .002, pz) for u, v in section]
        if previous:
            for i, (u, v) in enumerate(section):
                j = (i + 1) % len(section)
                g.quad("metal" if i < 5 else "rubber", previous[i], row[i], row[j],
                       previous[j], (side * (u + section[j][0]), v + section[j][1] - 1, 0))
        if z in (stations[0][0], stations[-1][0]):
            for i in range(1, len(row) - 1):
                g.tri("dark", row[0], row[i], row[i + 1], (0, 0, -1 if previous is None else 1))
        previous = row


def _surround(g, side):
    def line(z, t):
        return z, g.cabin_side(z, t, side)[1]

    def surface(z, y, gap):
        sill, rail = g.cabin_side(z, 0)[1], g.cabin_side(z, 1)[1]
        return g.cabin_side(z, (y - sill) / (rail - sill), side, gap)

    lower_tail = SPEC["side_glass_end"] + .009
    upper_tail = SPEC["side_glass_end"] + .164
    nose = g.cowl + .108
    def edge(tail, t):
        stations = divisions([nose, *(z for z in g.cabin.z if nose < z < tail), tail], .10)
        return [line(z, t) for z in stations]

    lower = edge(lower_tail, .034)
    upper = edge(upper_tail, .937)
    path = lower + [line(lerp(lower_tail, upper_tail, t), t) for t in (.28, .65)] + upper[::-1]
    stripe(g, "metal", path, .010, surface, .008, (side, 0, 0), closed=True, max_step=.065)


def _tail_lamp(g, side):
    def glass_depth(x, y):
        lo, hi = g.backlight, g.tailglass
        for _ in range(18):
            z = (lo + hi) / 2
            width = g.cabin_top(z, 1)[0]
            if g.cabin_top(z, x / width)[1] > y:
                lo = z
            else:
                hi = z
        z = (lo + hi) / 2
        return g.cabin_top(z, x / g.cabin_top(z, 1)[0])[2]

    # The glazing ends several centimetres forward of the hatch skin beside
    # the D-post. Bend the lens over that shelf, tangent to each pressed panel.
    waist, pillar = .971, 1.035
    hem_width = g.cabin_top(g.tailglass, 1)[0]

    def surface(x, v, gap):
        low = g.deck_point(g.rear, x)[1] - .006
        if v <= waist:
            y = v + (low - waist) * smooth(.943, waist, v)
            return g.end_point(1, side * x, y, gap)
        high = g.cabin_top(g.tailglass, x / hem_width)[1] + .022
        if v >= pillar:
            y = v + (high - pillar) * (1 - smooth(pillar, 1.14, v))
            return side * x, y, glass_depth(x, y) + gap
        t = (v - waist) / (pillar - waist)
        a = (1 - t) ** 3
        b, c, d = 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
        y = a * low + b * (low + .022) + c * (high - .013) + d * high
        z = (a * g.end_point(1, x, low)[2] + b * g.end_point(1, x, low + .022)[2] +
             c * glass_depth(x, high - .013) + d * glass_depth(x, high))
        crown = 16 * t ** 2 * (1 - t) ** 2
        return side * x, y + gap * crown, z + gap * (1 - .70 * crown)

    edges = Profile([(.852, .437, .701), (.857, .390, .737), (.866, .369, .766),
                     (.890, .359, .796), (.902, .367, .801), (.921, .390, .799),
                     (.936, .618, .796), (.946, .639, .795), (.958, .652, .771),
                     (waist, .658, .753), (pillar, .663, .734), (1.142, .661, .728),
                     (1.200, .655, .722), (1.327, .643, .704), (1.352, .648, .700),
                     (1.366, .663, .691), (1.372, .675, .682)])
    levels = divisions([*edges.z, .987, 1.003, 1.019], .058)

    def cover(v, t):
        x = lerp(*edges(v), t)
        return surface(x, v, .008 + .002 * sin(pi * t))

    for left, right, mat in ((0, .025, "dark"), (.025, .975, "#702b37"), (.975, 1, "dark")):
        spans = [left, .5, right] if mat != "dark" else [left, right]
        parametric(g, mat, levels, spans, cover, (0, .4, 1))
    for edge, facing in ((0, -side), (1, side)):
        parametric(g, "dark", levels, [-.007, .008],
                   lambda v, gap: surface(edges(v)[edge], v, gap), (facing, 0, 0))
    for v, facing in ((levels[0], -1), (levels[-1], 1)):
        parametric(g, "dark", [0, .5, 1], [-.007, .010],
                   lambda t, h: surface(lerp(*edges(v), t), v, h - .002 * (1 - sin(pi * t))),
                   (0, facing, 0))

    for path, width in (([(.391, .893), (.622, .900), (.666, .918), (.688, .963),
                           (.689, waist), (.689, .988), (.689, 1.003), (.689, 1.019),
                           (.689, pillar), (.687, 1.151), (.663, 1.336)], .022),
                        ([(.529, .871), (.705, .878), (.743, .899), (.751, .926)], .014)):
        stripe(g, "brake", path, width, surface, .013, (0, .3, 1), max_step=.032)
    stripe(g, "reverse_lens", [(.400, .870), (.491, .871)], .010, surface, .013, (0, 0, 1))
    quarter = side_surface(g, side)
    tongue = [(2.132, .961), (2.294, .968), (g.rear, .946),
              (g.rear, .899), (2.274, .924), (2.122, .950)]
    patch(g, "#702b37", tongue, quarter, .008, (side, 0, 0))
    stripe(g, "brake", [(2.155, .954), (2.297, .952), (g.rear, .927)],
           .012, quarter, .013, (side, 0, 0))
    # Carry the quarter lens around the roll at the end of the fender.
    corner = [(.786, .938), (g.side_point(g.rear, .946)[0], .946),
              (g.side_point(g.rear, .899)[0], .899), (.792, .901)]
    face = end_surface(g, 1, side)
    patch(g, "#702b37", corner, face, .008, (0, 0, 1))
    stripe(g, "brake", [(.751, .926), (.779, .921), (g.side_point(g.rear, .927)[0], .927)],
           .012, face, .013, (0, 0, 1))
    for lower, upper, depth, mat in ((.899, .946, .008, "#702b37"), (.921, .933, .013, "brake")):
        def rolled(angle, y):
            x, _, z = g.side_point(g.rear, y)
            return side * (x + depth * sin(angle)), y, z + depth * cos(angle)

        parametric(g, mat, [0, pi / 4, pi / 2], [lower, upper], rolled, (side, 0, 1))


def _rear_bumper(g):
    # Moulding section from the diffuser up to the loading sill. Depth eases
    # down on the quarter, where the moulding ends behind the wheel opening.
    relief = Profile([(0, .004, .004), (.07, .015, .011), (.21, .026, .016),
                      (.28, .035, .024), (.52, .055, .036), (.70, .065, .041),
                      (.82, .062, .040), (.90, .051, .036), (.96, .031, .024),
                      (1, .004, .004)])
    corner_end, quarter_end = 1.10, 1.56

    def heights(s):
        rise = smooth(0, 1, s)
        taper = smooth(corner_end + .15, quarter_end, s)
        return lerp(.208 + .023 * rise, .323, taper), lerp(.544 + .046 * rise, .404, taper)

    def skin(s, t, side, proud=0):
        y = lerp(*heights(s), t)
        width = g.side_point(g.rear, y)[0]
        x = min(s, 1) * width
        # Sweep around the actual wing corner on an arc normal to both skins.
        dz = g.end_point(1, x + .001, y)[2] - g.end_point(1, x - .001, y)[2]
        angle = atan2(-dz, .002)
        x, _, z = g.end_point(1, x, y)
        if s > 1:
            station = g.rear - max(0, s - corner_end)
            a = g.side_point(station - .001, y)
            b = g.side_point(min(g.rear, station + .001), y)
            side_angle = atan2(b[2] - a[2], a[0] - b[0])
            angle = lerp(angle, side_angle, min(1, (s - 1) / (corner_end - 1)))
            x, _, z = g.side_point(station, y)
        aft, corner = relief(t)
        depth = lerp(aft, corner, smooth(.14, 1, s))
        depth = lerp(depth, .003, smooth(corner_end + .075, quarter_end, s)) + proud
        return side * (x + depth * sin(angle)), y, z + depth * cos(angle)

    across = (0, .16, .32, .48, .64, .79, .91, 1, 1.025, 1.05, 1.075, corner_end,
              1.19, 1.29, 1.40, 1.48, quarter_end)
    for side in (-1, 1):
        def panel(s, t):
            return skin(s, t, side)

        for low, high, mat in ((0, .21, "rubber"), (.21, .90, "paint"), (.90, 1, "#485258")):
            levels = [t for t in relief.z if low <= t <= high]
            parametric(g, mat, across, levels, panel, (side, 0, 1))
        # Turn the rims into the body so the loading pad and sill have closed edges.
        for t, facing in ((0, -1), (1, 1)):
            parametric(g, "dark", across, [-.007, 0], lambda s, d: skin(s, t, side, d),
                       (0, facing, 0))
        parametric(g, "dark", relief.z, [-.006, 0], lambda t, d: skin(quarter_end, t, side, d),
                   (0, 0, -1))

        def lens(x, y, gap):
            s = x / g.side_point(g.rear, y)[0]
            low, high = heights(s)
            return skin(s, (y - low) / (high - low), side, gap)

        shape = [(.573, .322), (.582, .339), (.728, .347), (.743, .339),
                 (.735, .321), (.601, .311)]
        patch(g, "brake", shape, lens, .004, (side * .2, 0, 1))
        stripe(g, "dark", shape, .005, lens, .0045, (side * .2, 0, 1), closed=True)


def _spoiler(g):
    root = 1.924
    across = divisions([-.975, -.68, -.26, 0, .26, .68, .975], .135)
    chord_stations = (0, .22, .40, .60, .80, 1)

    def foil(u, t, lower=False):
        span = abs(u)
        chord = .177 - .049 * span ** 4
        _, root_y, _ = g.cabin_top(root, u)
        slope = (g.cabin_top(root + .005, u)[1] - g.cabin_top(root - .005, u)[1]) / .010
        x, _, z = g.cabin_top(root + chord * t, u)
        y = root_y + .002 + slope * chord * t + .005 * smooth(0, .75, t)
        thickness = (.002 + .019 * smooth(0, .67, t)) * (1 - .39 * span ** 4)
        return x, y - (thickness if lower else 0), z

    def rim(u, angle):
        edge = foil(u, 1)
        tangent = unit(sub(edge, foil(u, .999)))
        half = (edge[1] - foil(u, 1, True)[1]) * .5
        x, y, z = add(edge, mul(tangent, half * sin(angle)))
        return x, y - half * (1 - cos(angle)), z

    parametric(g, "paint", across, chord_stations, foil, (0, 1, 0))
    parametric(g, "dark", across, chord_stations, lambda u, t: foil(u, t, True), (0, -1, 0))
    angles = (0, pi / 6, pi / 3, pi / 2, 2 * pi / 3, 5 * pi / 6, pi)
    for low, high in ((-.975, -.26), (-.26, .26), (.26, .975)):
        us = [u for u in across if low <= u <= high]
        for a, b, mat in ((0, angles[1], "paint"),
                          (angles[1], angles[-2], "brake" if low == -.26 else "paint"),
                          (angles[-2], pi, "dark")):
            middle = (a + b) * .5
            parametric(g, mat, us, [v for v in angles if a <= v <= b], rim,
                       (0, cos(middle), sin(middle)))
    for u in (across[0], across[-1]):
        for a, b in zip(chord_stations, chord_stations[1:]):
            g.quad("paint", foil(u, a), foil(u, b), foil(u, b, True), foil(u, a, True), (u, 0, 0))
        mid = tuple(lerp(a, b, .5) for a, b in zip(foil(u, 1), foil(u, 1, True)))
        for a, b in zip(angles, angles[1:]):
            g.tri("paint", mid, rim(u, a), rim(u, b), (u, 0, 0))


def _hatch(g):
    face = end_surface(g, 1)
    # The rain lip above the plate is also the concealed tailgate release.
    recess = [(-.304, .084), (-.269, .108), (.269, .108), (.304, .084),
              (.257, -.093), (.224, -.107), (-.224, -.107), (-.257, -.093)]
    end_inset(g, 1, 1, 0, .695, recess,
              [(.979, .90, .018, "paint"), (.929, .80, .004, "#485f69")], "paint")
    stripe(g, "dark", [(-.178, .794), (0, .797), (.178, .794)], .015, face, .022, (0, 0, 1))
    for side in (-1, 1):
        _tail_lamp(g, side)
        shut = [(.778, .974), (.793, .795), (.778, .683), (.757, .626), (.730, .607),
                (.666, .593), (.50, .581), (.33, .567), (.16, .555), (0, .552)]
        stripe(g, "dark", shut, .0065, end_surface(g, 1, side), .004, (0, 0, 1))
    _rear_bumper(g)
    _spoiler(g)

    def glass(z, u, gap):
        along = sub(g.cabin_top(z + .001, u), g.cabin_top(z - .001, u))
        across = sub(g.cabin_top(z, u + .001), g.cabin_top(z, u - .001))
        normal = oriented_normal(along, across, (0, 1, 1))
        return add(g.cabin_top(z, u), mul(normal, gap))

    pivot = glass(2.351, .40, .019)
    joint = glass(2.315, .12, .016)
    g.cylinder("dark", glass(2.351, .40, -.002), pivot, .023, 10)
    g.beam("dark", pivot, joint, .009)
    blade = [glass(lerp(2.301, 2.325, t), lerp(-.28, .41, t), .009)
             for t in (0, .28, .58, .80, 1)]
    for a, b in zip(blade, blade[1:]):
        g.beam("rubber", a, b, .0065)


def detail(g):
    _front(g)
    for side in (-1, 1):
        _roof_rail(g, side)
        _surround(g, side)
    g.loft("leather", [(1.025, .670, .914, .941), (1.087, .798, .916, .947),
                       (1.889, .802, .911, .940), (2.153, .759, .899, .929)])
    g.box("dark", (0, .935, 2.084), (.142, .010, .041), bevel=.004)
    _hatch(g)
