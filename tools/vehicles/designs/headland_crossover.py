"""Headland Crossover. A compact coastal five-door with a rising quarter light."""

from math import cos, exp, pi, sin, sqrt

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, samples


SPEC = dict(
    external_fenders=True,
    id="headland_crossover", name="Headland Crossover", category="suv",
    length=4.38, width=1.89, height=1.71, radius=.354, tire=.225,
    axles=(-1.361, 1.359), track=1.610, clearance=.211, arch_radius=.402,
    rim=(5, .664, "blade"), rim_color="#aab3ae", arch_material="rubber",
    paint="#477e59", accent="#e6dfc9", trim="#927b60",
    seats=(-.220, .705), doors=(-.916, .195, 1.206), pillars=(.195, 1.182),
    pillar_halfwidth=.034, side_glass_end=1.486,
    windshield_end=-.402, rear_glass_start=1.475,
    front_plate_y=.635, rear_plate_y=.755, plate_text="HDL263",
    body=[
        (-2.142, .803, .843, .878), (-2.063, .862, .900, .904),
        (-1.900, .904, .954, .928), (-1.636, .925, 1.005, .954),
        (-1.361, .931, 1.027, .978), (-1.160, .919, 1.013, .994),
        (-.964, .904, .994, 1.010), (-.622, .896, .981, 1.004),
        (-.195, .895, .977, .999), (.241, .899, .985, 1.000),
        (.679, .911, 1.008, 1.015), (.930, .923, 1.046, 1.043),
        (1.145, .933, 1.099, 1.095), (1.359, .938, 1.137, 1.127),
        (1.620, .929, 1.145, 1.141), (1.870, .906, 1.123, 1.131),
        (2.027, .879, 1.081, 1.106), (2.128, .839, 1.046, 1.072),
    ],
    cabin=[
        (-1.073, 1.001, 1.013, .821, .809), (-.923, .997, 1.167, .836, .790),
        (-.691, .987, 1.403, .842, .744), (-.508, .982, 1.542, .841, .719),
        (-.402, .983, 1.591, .841, .719), (-.188, .985, 1.636, .839, .727),
        (.265, .990, 1.652, .843, .738), (.683, 1.016, 1.656, .851, .745),
        (.882, 1.040, 1.653, .855, .746), (1.051, 1.106, 1.646, .856, .744),
        (1.256, 1.169, 1.636, .857, .739), (1.475, 1.189, 1.608, .851, .730),
        (1.635, 1.186, 1.547, .843, .725), (1.786, 1.174, 1.432, .823, .733),
        (1.914, 1.140, 1.244, .796, .761), (1.969, 1.111, 1.125, .784, .778),
    ],
)


def flank(z, t):
    shoulder = .75 + .07 * sin(1.55 * z)
    hollow = exp(-((z + .09) / 1.04) ** 4 - ((t - (shoulder - .20)) / .24) ** 2)
    belt = exp(-((z - .27) / 1.53) ** 4 - ((t - shoulder) / .070) ** 2)
    haunch = sum(exp(-((z - axle) / .38) ** 2 - ((t - .70) / .26) ** 2)
                 for axle in SPEC["axles"])
    return .031 * haunch - .047 * hollow + .018 * belt


def _bumpers(g, end):
    z = g.front if end < 0 else g.rear
    front = end < 0

    def skin(u, t):
        edge = abs(u)
        upper = (.520 + .067 * edge ** 3) if front else (.579 + .051 * edge ** 3)
        y = lerp(g.sill + .004, upper, t)
        width = g.side_point(z, y)[0]
        relief = .008 + .029 * sin(pi * t) + .008 * sin(pi * t) ** 4
        x = u * (width + relief * edge ** 7 * .50)
        return g.end_point(end, x, y, relief * (1 - .75 * edge ** 5))

    us = samples(-1, 1, .10)
    for a, b, mat in ((0, .14, "dark"), (.14, .84, "rubber"),
                      (.84, .965, "rubber"), (.965, 1, "dark")):
        parametric(g, mat, us, [a, (a + b) * .5, b], skin, (0, 0, end))

    # A stone guard turns up into the valance, away from the contact plane.
    half = .534 if front else .492
    guard = [(-half, .055), (-half + .034, .078), (-.322, .045), (0, .041),
             (.322, .045), (half - .034, .078), (half, .055), (half - .058, -.005),
             (.322, -.030), (0, -.035), (-.322, -.030), (-half + .058, -.005)]
    end_inset(g, end, 1, 0, .256, guard,
              [(.993, .94, .054, "dark"), (.972, .85, .061, "metal")],
              "#88948d", base_gap=.031)
    for x in (-.29, 0, .29):
        stripe(g, "metal", [(x - .017, .235), (x - .014, .258), (x + .005, .283)],
               .006, end_surface(g, end), .064, (0, 0, end))


def _headlamp(g, side):
    # Each housing falls around the outer corner. The two projectors sit
    # beneath a single brow, followed by a separate amber return at the tip.
    cx, cy = .545, .758
    outline = [(.284, .773), (.311, .808), (.486, .821), (.656, .819),
               (.713, .807), (.766, .771), (.790, .735), (.778, .669),
               (.751, .614), (.726, .610), (.713, .628), (.724, .695),
               (.683, .733), (.510, .737), (.326, .729), (.289, .742)]
    end_inset(g, -1, side, cx, cy, [(x - cx, y - cy) for x, y in outline],
              [(.974, .979, .036, "paint"), (.953, .935, .036, "rubber"),
               (.933, .903, .019, "#64716a")], "#293536")
    face = end_surface(g, -1, side)
    brow = [(.325, .793), (.491, .804), (.647, .802), (.704, .790),
            (.748, .758), (.761, .738), (.753, .701)]
    stripe(g, "metal", brow, .022, face, .036, (0, 0, -1))
    stripe(g, "lamp", brow, .013, face, .039, (0, 0, -1))
    stripe(g, "amber", [(.753, .687), (.747, .664), (.737, .644)], .015,
           face, .037, (0, 0, -1))
    for x, y, width in ((.429, .762, .058), (.591, .770, .053)):
        end_inset(g, -1, side, x, y, ellipse(width, .020, 14),
                  [(.94, .94, .036, "dark"), (.81, .80, .042, "metal"),
                   (.68, .68, .034, "dark"), (.56, .57, .040, "#789089")],
                  "#bfcdc4", base_gap=.021)
        stripe(g, "lamp", [(x - width * .39, y + .001), (x + width * .36, y + .004)],
               .005, face, .041, (0, 0, -1))


def _nose(g):
    _bumpers(g, -1)
    grille = [(-.578, .055), (-.531, .087), (-.339, .101), (0, .102),
              (.339, .101), (.531, .087), (.578, .055), (.523, -.051),
              (.457, -.090), (.260, -.098), (-.260, -.098), (-.457, -.090),
              (-.523, -.051)]
    end_inset(g, -1, 1, 0, .416, grille,
              [(.990, .96, .075, "rubber"), (.965, .86, .077, "dark"),
               (.916, .72, .049, "carbon")], "#1c2526", base_gap=.043)
    face = end_surface(g, -1)
    for y, half in ((.363, .388), (.394, .436), (.425, .469), (.456, .474), (.477, .416)):
        for a, b in zip(samples(-half, half, .115), samples(-half, half, .115)[1:]):
            def fin(x, dy, depth):
                return face(x, y - .010 * (x / half) ** 2 + dy, depth)
            g.quad("dark", fin(a, -.002, .053), fin(b, -.002, .053),
                   fin(b, .005, .064), fin(a, .005, .064), (0, .3, -1))
            g.quad("#68736c", fin(a, .005, .064), fin(b, .005, .064),
                   fin(b, .009, .060), fin(a, .009, .060), (0, 1, -1))
    for side in (-1, 1):
        _headlamp(g, side)
        face = end_surface(g, -1, side)
        pod = [(-.075, .027), (-.053, .049), (.033, .045), (.070, .022),
               (.067, -.019), (.037, -.043), (-.050, -.038), (-.076, -.016)]
        end_inset(g, -1, side, .698, .446, pod,
                  [(.94, .90, .052, "rubber"), (.84, .70, .056, "dark"),
                   (.76, .55, .045, "metal")], "#384740", base_gap=.030)
        stripe(g, "lamp", [(.650, .445), (.689, .448), (.735, .446)], .011,
               face, .054, (0, 0, -1))


def _hood(g):
    stations = Profile([(-2.082, .455, .003), (-1.982, .537, .011),
                        (-1.764, .596, .023), (-1.515, .640, .031),
                        (-1.284, .683, .025), (-1.136, .709, .008),
                        (-1.106, .704, .003)])
    shape = Profile([(0, .45), (.41, .32), (.65, .38), (.795, 1),
                     (.849, .87), (.922, .14), (1, 0)])

    def bonnet(z, u):
        width, swell = stations(z)
        y = .006 + swell * shape(abs(u))[0]
        return g.deck_point(z, width * u, y)

    zs = divisions(stations.z, .110)
    us = sorted({side * u for u in shape.z for side in (-1, 1)})
    parametric(g, "paint", zs, us, bonnet, (0, 1, 0))
    for side in (-1, 1):
        for a, b in zip(zs, zs[1:]):
            pa, pb = bonnet(a, side), bonnet(b, side)
            g.quad("dark", pa, pb, g.deck_point(b, side * stations(b)[0], .001),
                   g.deck_point(a, side * stations(a)[0], .001), (side, 0, 0))
    for z, facing in ((zs[0], -1), (zs[-1], 1)):
        for a, b in zip(us, us[1:]):
            g.quad("dark", bonnet(z, a), bonnet(z, b), g.deck_point(z, b * stations(z)[0], .001),
                   g.deck_point(z, a * stations(z)[0], .001), (0, 0, facing))


def _cladding(g, side):
    r, arch = g.spec["radius"], g.arch
    lip = [(-.540, .412), (-.510, .448), (-.461, .535), (-.382, .642),
           (-.275, .743), (-.154, .806), (-.055, .825), (.055, .825),
           (.154, .806), (.275, .743), (.382, .642), (.461, .535),
           (.510, .448), (.540, .412)]
    front, rear = g.spec["axles"]
    profile = Profile([(g.front, .587), (g.front + .104, .543)] +
                      [(front + z, h) for z, h in lip] +
                      [(-.630, .394), (-.29, .385), (.29, .390), (.624, .400)] +
                      [(rear + z, h) for z, h in lip] +
                      [(g.rear - .105, .528), (g.rear, .630)])
    limits = [g.front, front - arch, front + arch, rear - arch, rear + arch, g.rear]
    for index, (a, b) in enumerate(zip(limits, limits[1:])):
        axle = front if index == 1 else rear if index == 3 else None
        keys = [a, b] + [z for z in profile.z + g.body.z if a < z < b]
        if axle is not None:
            keys.extend(axle - arch * cos(pi * j / 24) for j in range(1, 24))
        zs = divisions(keys, .095)

        def skin(z, t):
            low = g.sill + .003 if axle is None else r + sqrt(max(0, arch * arch - (z - axle) ** 2))
            y = lerp(low, profile(z)[0], t)
            gap = .008 + .016 * sin(pi * t) + .006 * (1 - t)
            return g.side_point(z, y, side, gap)

        for t0, t1, mat in ((0, .115, "dark"), (.115, .34, "rubber"),
                            (.34, .82, "rubber"), (.82, .946, "rubber"),
                            (.946, 1, "dark")):
            parametric(g, mat, zs, [t0, t1], skin, (side, 0, 0))
        for p, q in zip(zs, zs[1:]):
            g.quad("rubber", skin(p, 1), skin(q, 1), g.side_point(q, profile(q)[0], side),
                   g.side_point(p, profile(p)[0], side), (side, 1, 0))
    # A brushed inset is protected between the two wheel-arch mouldings.
    sill = [(-.802, .323), (-.750, .341), (-.631, .339), (-.427, .313),
            (.383, .313), (.662, .329), (.783, .359), (.808, .356),
            (.767, .315), (.437, .283), (-.412, .281), (-.685, .297)]
    surface = side_surface(g, side)
    patch(g, "#617269", sill, surface, .033, (side, 0, 0))
    stripe(g, "metal", [(-.740, .315), (-.423, .299), (.419, .300), (.727, .324)],
           .006, surface, .035, (side, 0, 0))


def _roof(g):
    extra = .144
    us = [-1, -.94, -.80, -.60, -.33, 0, .33, .60, .80, .94, 1]
    zs = divisions([g.header, *(z for z in g.cabin.z if g.header < z < g.backlight),
                    g.backlight, g.backlight + extra], .110)

    def skin(z, u):
        reach = max(0, (z - g.backlight) / extra)
        x, y, pz = g.cabin_top(min(z, g.backlight), u, .009 + .004 * (1 - u * u))
        return (x * (1 - .037 * reach), y + .009 * sin(pi * reach) - .008 * reach,
                pz + extra * reach * (1 - .28 * u ** 4))

    parametric(g, "accent", zs, us, skin, (0, 1, 0))
    for a, b in zip(us, us[1:]):
        g.quad("accent", skin(g.header, a), skin(g.header, b), g.cabin_top(g.header, b),
               g.cabin_top(g.header, a), (0, 0, -1))
    for side in (-1, 1):
        for a, b in zip(zs, zs[1:]):
            if a >= g.backlight:
                continue
            crown0, crown1 = skin(a, side), skin(b, side)
            rail0, rail1 = g.cabin_side(a, .990, side, .006), g.cabin_side(b, .990, side, .006)
            lip0, lip1 = g.cabin_side(a, .947, side, .004), g.cabin_side(b, .947, side, .004)
            g.quad("accent", crown0, crown1, rail1, rail0, (side, .32, 0))
            g.quad("accent", rail0, rail1, lip1, lip0, (side, 0, 0))

    def underside(z, u):
        x, y, pz = skin(z, u)
        return x, y - .035, pz - .004

    # The ivory cap continues past the upper hatch seal to shelter the glass.
    tip = g.backlight + extra
    spans = samples(g.backlight, tip, .060)
    parametric(g, "dark", spans, us, underside, (0, -1, 0))
    for a, b in zip(us, us[1:]):
        g.quad("accent", skin(tip, a), skin(tip, b), underside(tip, b),
               underside(tip, a), (0, 0, 1))
    for side in (-1, 1):
        for a, b in zip(spans, spans[1:]):
            g.quad("accent", skin(a, side), skin(b, side), underside(b, side),
                   underside(a, side), (side, 0, 0))
    for a, b in zip((-.23, -.12, 0, .12), (-.12, 0, .12, .23)):
        corners = []
        for u, down in ((a, .011), (b, .011), (b, .025), (a, .025)):
            x, y, z = skin(tip, u)
            corners.append((x, y - down, z + .001))
        g.quad("brake", *corners, (0, 0, 1))


def _bridge_rail(g, side):
    # Width and the two heights are measured above the ivory stamping. The
    # lower rail rises between its feet, leaving a usable tie-down opening.
    rail = Profile([(-.359, .805, .014, .007, .019), (-.316, .815, .032, .007, .047),
                    (-.238, .823, .037, .008, .070), (-.155, .826, .033, .024, .082),
                    (-.050, .827, .027, .053, .089), (.270, .830, .027, .060, .094),
                    (.927, .832, .027, .060, .094), (1.116, .832, .028, .054, .090),
                    (1.224, .831, .033, .027, .081), (1.305, .827, .037, .008, .067),
                    (1.400, .812, .031, .007, .043), (1.454, .803, .014, .007, .019)])
    outline = [(-.72, 0), (-1, .27), (-.96, .70), (-.65, 1),
               (.64, 1), (.96, .79), (1, .32), (.67, .04)]
    stations = divisions(rail.z, .135)

    def ring(z):
        u, half, lo, hi = rail(z)
        w = g.cabin(z)[3]
        return [g.cabin_top(z, side * (u + offset * half / w), lerp(lo, hi, t))
                for offset, t in outline]

    rings = [ring(z) for z in stations]
    for z, a, b in zip(stations, rings, rings[1:]):
        shoe = z < -.155 or z >= 1.224
        for i, (x, y) in enumerate(outline):
            j = (i + 1) % len(a)
            material = "rubber" if i == 7 else "dark"
            if not shoe and i in (3, 4):
                material = "#9ca9a0"
            g.quad(material, a[i], b[i], b[j], a[j],
                   (side * (x + outline[j][0]), y + outline[j][1] - 1, 0))
    for row, facing in ((rings[0], -1), (rings[-1], 1)):
        for i in range(1, len(row) - 1):
            g.tri("dark", row[0], row[i], row[i + 1], (0, 0, facing))


def _ridge_badge(g, surface, cx, cy, outward, scale, gap):
    # A cast sail-panel medallion bearing the two peaks of the headland.
    outline = [(-.059, .019), (-.044, .034), (.042, .034), (.059, .018),
               (.051, -.012), (0, -.040), (-.049, -.013)]
    def placed(path, size=1):
        return [(cx + x * scale * size, cy + y * scale * size) for x, y in path]
    patch(g, "metal", placed(outline), surface, gap, outward)
    patch(g, "#284d3d", placed(outline, .83), surface, gap + .0017, outward)
    stripe(g, "accent", placed([(-.036, -.003), (-.014, .017), (.003, 0),
                                (.018, .011), (.034, -.004)]),
           .005 * scale, surface, gap + .003, outward)


def _quarter(g, side):
    def sail(z, y, gap):
        base = g.cabin_side(z, 0, side)[1]
        rail = g.cabin_side(z, 1, side)[1]
        return g.cabin_side(z, (y - base) / (rail - base), side, gap)
    _ridge_badge(g, sail, 1.759, 1.294, (side, 0, 0), 1, .008)
    if side == -1:
        seam = [(1.464, .961), (1.469, 1.004), (1.484, 1.017), (1.598, 1.022),
                (1.616, 1.009), (1.622, .957), (1.610, .938), (1.488, .934)]
        stripe(g, "dark", seam, .005, side_surface(g, side), .0055, (side, 0, 0),
               closed=True)


def _tail(g):
    _bumpers(g, 1)
    face = end_surface(g, 1)
    handle_pan = [(-.234, .079), (-.214, .102), (.214, .102), (.234, .079),
                  (.214, -.077), (.191, -.098), (-.191, -.098), (-.214, -.077)]
    end_inset(g, 1, 1, 0, .755, handle_pan, [(.98, .95, .010, "paint"),
              (.87, .83, .003, "dark")], "#515f54", base_gap=.003)
    patch(g, "dark", [(-.081, .846), (-.071, .861), (.070, .861), (.081, .846),
                      (.059, .833), (-.053, .833)], face, .016, (0, 0, 1))
    _ridge_badge(g, face, 0, .972, (0, 0, 1), 1.10, .010)
    edge = [(-.746, .855), (-.742, .746), (-.703, .646), (-.629, .610),
            (-.341, .602), (0, .600), (.341, .602), (.629, .610),
            (.703, .646), (.742, .746), (.746, .855)]
    stripe(g, "dark", edge, .007, face, .008, (0, 0, 1))

    for side in (-1, 1):
        face = end_surface(g, 1, side)
        cx, cy = .579, .954
        case = [(.314, .979), (.377, 1.006), (.592, 1.011), (.711, 1.003),
                (.817, .979), (.828, .910), (.788, .849), (.744, .851),
                (.712, .921), (.639, .932), (.452, .933), (.336, .944)]
        end_inset(g, 1, side, cx, cy, [(x - cx, y - cy) for x, y in case],
                  [(.984, .95, .038, "paint"), (.959, .91, .038, "rubber"),
                   (.937, .82, .025, "#7c3c39")], "#522a2e")
        for height, width, end_x in ((.986, .018, .781), (.958, .013, .762)):
            line = [(.369, height - .009), (.461, height + .003), (.604, height + .006),
                    (.710, height), (end_x, height - .014)]
            stripe(g, "brake", line, width, face, .040, (0, 0, 1))
        stripe(g, "amber", [(.748, .927), (.766, .897), (.780, .893), (.798, .916)],
               .010, face, .038, (0, 0, 1))
        stripe(g, "reverse_lens", [(.363, .952), (.402, .954)], .009, face, .040, (0, 0, 1))
        # The dark-red side lens tapers into the high rear shoulder.
        side_lens = [(1.762, 1.052), (1.801, 1.066), (1.934, 1.060), (2.053, 1.016),
                     (g.rear, .987), (g.rear, .917), (2.051, .956), (1.925, 1.008),
                     (1.814, 1.028)]
        wing = side_surface(g, side)
        patch(g, "#542b2e", side_lens, wing, .009, (side, 0, 0), max_step=.065)
        stripe(g, "brake", [(1.795, 1.050), (1.924, 1.047), (2.054, .999),
                            (g.rear, .968)], .014, wing, .012, (side, 0, 0))
        catseye = [(-.083, -.003), (-.043, .020), (.064, .028), (.087, .016),
                   (.068, -.009), (-.057, -.025), (-.081, -.018)]
        end_inset(g, 1, side, .682, .462, catseye,
                  [(.95, .91, .052, "dark"), (.80, .66, .053, "rubber")],
                  "#a83c39", base_gap=.032)

    pivot = g.cabin_top(1.886, -.13, .015)
    mid = g.cabin_top(1.820, .12, .025)
    g.cylinder("dark", pivot, mid, .009, 8)
    for a, b in ((-.17, .12), (.12, .49)):
        g.cylinder("rubber", g.cabin_top(1.820, a, .024), g.cabin_top(1.820, b, .024),
                   .008, 8)


def detail(g):
    _nose(g)
    _hood(g)
    _roof(g)
    for side in (-1, 1):
        _cladding(g, side)
        _bridge_rail(g, side)
        _quarter(g, side)
    _tail(g)
