"""Belltower Landau, a black-cherry chauffeur saloon with rear-hinged coach doors."""

from math import cos, exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, smooth


SPEC = dict(
    id="belltower", name="Belltower Landau", category="classic",
    length=5.88, width=2.00, height=1.64, radius=.366, tire=.232, track=1.714,
    axles=(-1.795, 1.795), clearance=.209, arch_radius=.417,
    paint="#512733", trim="#b3987e", accent="#ae9a77",
    rim=(18, .604, "classic"), rim_color="chrome",
    seats=(-.48, .96), doors=(), pillars=(-.060,), pillar_halfwidth=.042,
    windshield_end=-.859, rear_glass_start=1.408, side_glass_end=1.529,
    front_plate_y=.326, rear_plate_y=.722, plate_text="BLT032",
    body=[
        (-2.885, .924, .947, 1.031), (-2.794, .961, .980, 1.065),
        (-2.551, .982, 1.002, 1.078), (-2.168, .990, 1.016, 1.081),
        (-1.795, .996, 1.038, 1.088), (-1.423, .982, 1.034, 1.093),
        (-1.172, .972, 1.015, 1.077), (-.516, .968, 1.003, 1.060),
        (.14, .970, 1.004, 1.062), (.787, .976, 1.014, 1.071),
        (1.269, .988, 1.044, 1.080), (1.795, 1.000, 1.066, 1.088),
        (2.172, .989, 1.056, 1.069), (2.592, .977, 1.030, 1.043),
        (2.799, .962, 1.011, 1.027), (2.905, .928, .982, 1.006),
    ],
    cabin=[
        (-1.425, 1.052, 1.089, .871, .852), (-1.220, 1.035, 1.302, .883, .845),
        (-.998, 1.026, 1.516, .886, .814), (-.859, 1.024, 1.595, .887, .807),
        (-.628, 1.017, 1.614, .886, .810), (-.267, 1.013, 1.622, .885, .812),
        (.30, 1.016, 1.625, .887, .813), (.84, 1.028, 1.623, .892, .812),
        (1.192, 1.042, 1.617, .893, .809), (1.356, 1.051, 1.603, .892, .805),
        (1.408, 1.055, 1.583, .892, .803), (1.493, 1.058, 1.531, .889, .805),
        (1.620, 1.065, 1.351, .879, .825), (1.753, 1.069, 1.136, .866, .849),
        (1.797, 1.068, 1.086, .851, .843),
    ],
)


def flank(z, t):
    door = exp(-((z + .02) / 1.51) ** 6)
    coving = .014 * exp(-((t - .76) / .102) ** 2) - .027 * exp(-((t - .43) / .17) ** 2)
    wing = sum(exp(-((z - axle) / .54) ** 4) for axle in SPEC["axles"])
    return door * coving + wing * .020 * exp(-((t - .79) / .19) ** 2)


def _deck_lid(g, rings, bevel):
    profile = Profile(rings)
    across = sorted({0, -1, 1, -.50, .50, -bevel, bevel, -(.5 + bevel / 2), .5 + bevel / 2})

    def skin(z, u):
        half, rise = profile(z)
        crown = (1 - smooth(bevel, 1, abs(u))) * (1 - .11 * u * u)
        return g.deck_point(z, half * u, .004 + rise * crown)

    parametric(g, "paint", divisions(profile.z, .105), across, skin, (0, 1, 0))
    for z, facing in ((profile.z[0], -1), (profile.z[-1], 1)):
        half = profile(z)[0]
        for u, v in zip(across, across[1:]):
            g.quad("paint", skin(z, u), skin(z, v), g.deck_point(z, v * half),
                   g.deck_point(z, u * half), (0, 0, facing))
    seam = [(z, half) for z, half, _ in rings]
    for side in (-1, 1):
        stripe(g, "dark", seam, .010, deck_surface(g, side), .005, (0, 1, 0))


def _radiator(g):
    end = end_surface(g, -1)
    grille = [(-.287, -.259), (-.318, -.245), (-.345, .208), (-.331, .235),
              (0, .262), (.331, .235), (.345, .208), (.318, -.245), (.287, -.259)]
    end_inset(g, -1, 1, 0, .758, grille,
              [(.995, .989, .034, "metal"), (.969, .951, .055, "chrome"),
               (.943, .928, .055, "metal"), (.912, .895, .012, "#272d30")], "#101416")
    for y, half in ((.641, .300), (.856, .309)):
        stripe(g, "#353c3e", [(-half, y), (half, y)], .011, end, .022, (0, 0, -1))

    # Blackened fin sides frame the brushed leading edges even at an oblique angle.
    section = [(-.004, .021), (-.007, .046), (-.0045, .050),
               (.0045, .050), (.007, .046), (.004, .021)]
    faces = [("#232a2d", (-1, 0, 0)), ("chrome", (-1, 0, -1)), ("metal", (0, 0, -1)),
             ("chrome", (1, 0, -1)), ("#232a2d", (1, 0, 0)), ("dark", (0, 0, 1))]
    for i in range(-5, 6):
        x = i * .054
        edge = abs(i) / 5
        rows = [[end(x + dx, y, gap) for dx, gap in section]
                for y in (.525 + .005 * edge ** 4, .758, .996 - .021 * edge)]
        for a, b in zip(rows, rows[1:]):
            for j, (mat, normal) in enumerate(faces):
                k = (j + 1) % len(section)
                g.quad(mat, a[j], a[k], b[k], b[j], normal)
        for row, up in ((rows[0], -1), (rows[-1], 1)):
            for j in range(1, len(row) - 1):
                g.tri("dark", row[0], row[j], row[j + 1], (0, up, 0))

    for side in (-1, 1):
        face = end_surface(g, -1, side)
        case = [(-.125, -.152), (-.128, .123), (-.103, .160), (-.054, .182),
                (.049, .180), (.101, .153), (.119, .114), (.113, -.135),
                (.078, -.169), (-.076, -.174)]
        end_inset(g, -1, side, .731, .780, case,
                  [(.99, .98, .032, "paint"), (.946, .939, .042, "chrome"),
                   (.861, .888, .019, "metal")], "dark")
        for y in (.699, .858):
            end_inset(g, -1, side, .730, y, ellipse(.086, .077),
                      [(.975, .97, .041, "metal"), (.90, .90, .052, "chrome"),
                       (.86, .86, .044, "metal")], "lamp", base_gap=.020)
            glass = [face(.730 + x, y + dy, .046) for x, dy in ellipse(.073, .065)]
            focus = face(.728, y + .003, .064)
            for i, p in enumerate(glass):
                mat = "#c1d0ce" if i in (0, 1, 9, 10, 11) else "lamp"
                g.tri(mat, p, glass[(i + 1) % len(glass)], focus, (0, 0, -1))
        signal = [(-.111, -.022), (.094, -.022), (.112, -.009), (.110, .019),
                  (-.095, .024), (-.114, .012)]
        end_inset(g, -1, side, .735, .557, signal,
                  [(.994, .98, .022, "metal"), (.934, .73, .025, "chrome")], "amber")


def _bumper(g, end):
    z = g.front if end < 0 else g.rear
    center_y = .453 if end < 0 else .469
    band = ((.044, .003), (.044, .026), (.030, .045), (.009, .050),
            (-.009, .052), (-.034, .042), (-.044, .007))
    materials = ("metal", "chrome", "chrome", "rubber", "chrome", "metal")
    for side in (-1, 1):
        rows = []
        for u in (0, .30, .65, .88, 1):
            row = []
            for dy, depth in band:
                y = center_y + dy + .014 * u * u
                x = g.side_point(z, y, side)[0] * u
                row.append(g.end_point(end, x, y, depth))
            rows.append(row)
        for angle in (pi / 6, pi / 3, pi / 2):
            row = []
            for dy, depth in band:
                x, y, zz = g.side_point(z, center_y + dy + .014, side)
                row.append((x + side * depth * sin(angle), y, zz + end * depth * cos(angle)))
            rows.append(row)
        for run, scale in ((.10, .96), (.227, .64), (.298, .20), (.308, .03)):
            rows.append([g.side_point(z - run * end, center_y + .014 + dy * scale,
                                      side, depth * scale) for dy, depth in band])
        for a, b in zip(rows, rows[1:]):
            for j, mat in enumerate(materials):
                up = 1 if j < 2 else -1 if j > 3 else 0
                g.quad(mat, a[j], b[j], b[j + 1], a[j + 1], (side, up, end))


def _landau(g):
    roof = g.cabin_top
    forward, rear = .510, 1.420
    across = [-1, -.82, -.67, -.40, 0, .40, .67, .82, 1]
    stations = divisions([forward, .84, 1.192, 1.356, 1.408, rear], .12)

    def padded(z, u):
        return roof(z, u, .012 - .004 * abs(u) ** 5)

    parametric(g, "rubber", stations, across, padded, (0, 1, 0))
    stripe(g, "chrome", [(forward, u) for u in across], .019, roof, .014, (0, 1, 0))
    for side in (-1, 1):
        def sail(z, t, gap):
            return g.cabin_side(z, t, side, gap)

        normal = (side, .12, 0)
        leading = [(1.255, .018), (1.255, .12), (1.210, .55), (1.177, .86), (1.159, 1)]
        # Two cut edges surround a narrow pane of the actual side glazing.
        opening = [(.018, 0), (.262, 0), (.282, .020), (.329, .042), (.385, .054),
                   (.625, .054), (.680, .043), (.725, .021), (.744, 0), (1, 0)]
        left = [(1.366 + .050 * t - w, t) for t, w in opening]
        right = [(1.366 + .050 * t + w, t) for t, w in opening]
        patch(g, "rubber", leading + left[::-1], sail, .012, normal, max_step=.10)
        patch(g, "rubber", right + [(1.793, 1), (1.793, .018)], sail, .012, normal, max_step=.073)
        bezel = left[1:-1] + right[-3:1:-1]
        stripe(g, "dark", bezel, .026, sail, .013, normal, max_step=.075, closed=True)
        stripe(g, "chrome", bezel, .012, sail, .018, normal, max_step=.075, closed=True)
        stripe(g, "metal", leading, .015, sail, .015, normal)
        stripe(g, "chrome", [(1.255, .020), (1.49, .020), (1.70, .020), (1.793, .020)],
               .019, sail, .015, normal)

        # The lit sliver is set into its own escutcheon immediately aft of the opera window.
        escutcheon = [(1.492, .366), (1.512, .341), (1.533, .366), (1.533, .640),
                      (1.512, .668), (1.492, .643)]
        patch(g, "chrome", escutcheon, sail, .017, normal)
        stripe(g, "lamp", [(1.513, .388), (1.513, .620)], .019, sail, .021, normal)

        def roof_side(z, u, gap):
            return roof(z, side * u, gap)

        back_trim = [(rear, .756), (1.449, .783), (1.500, .808), (1.620, .821),
                     (1.711, .806), (1.750, .789), (1.774, .757)]
        patch(g, "rubber", back_trim + [(1.797, .757), (1.797, 1), (rear, 1)],
              roof_side, .010, (0, .6, .6), max_step=.075)
        stripe(g, "chrome", back_trim, .014, roof_side, .015, (0, .5, .7))
        stripe(g, "leather", [(forward + .015, .675), (.853, .672), (1.192, .670),
                              (rear - .014, .678)], .010, roof_side, .015, (0, 1, 0))
        # The rolled edge joins the top skin to the sail as the roof turns down.
        rail = sorted(set(stations + [1.159, 1.493, 1.553, 1.620, 1.685, 1.753, 1.793]))
        for a, b in zip(rail, rail[1:]):
            g.quad("rubber", roof(a, side, .009), roof(b, side, .009),
                   sail(b, 1, .013), sail(a, 1, .013), (side, 1, 0))
        stripe(g, "rubber", [(forward, .984), (1.159, .984)], .029, sail, .009, normal)
    stripe(g, "chrome", [(rear, u) for u in (-.756, -.45, 0, .45, .756)],
           .016, roof, .015, (0, 1, .3))


def _coach_doors(g, side):
    wing = side_surface(g, side)
    normal = (side, 0, 0)
    # Both leaves latch on the B-post. Their lower hems clear the wheel housings.
    shuts = [[(-1.193, .303), (-1.231, .333), (-1.254, .496), (-1.285, .994)],
             [(-.068, .303), (-.061, .473), (-.052, .745), (-.060, .987)],
             [(1.262, .303), (1.317, .350), (1.341, .495), (1.327, .640),
              (1.293, .855), (1.255, 1.015)]]
    for path in shuts:
        z, y = path[-1]
        stripe(g, "dark", path + [(z, g.body(z)[1])], .009, wing, .005, normal, max_step=.07)
        g.beam("dark", wing(z, g.body(z)[1], .004), g.cabin_side(z, 0, side), .004)
    stripe(g, "dark", [(-1.193, .303), (-.068, .303), (1.262, .303)],
           .009, wing, .005, normal)
    for direction in (-1, 1):
        z = -.060 + direction * .145
        pad = [(z - .090, .907), (z - .069, .926), (z + .065, .926), (z + .090, .913),
               (z + .074, .893), (z - .060, .892)]
        patch(g, "#35262b", pad, wing, .008, normal)
        grip = [wing(z + direction * dz, y, gap) for dz, y, gap in
                [(-.071, .910, .011), (-.055, .916, .031), (.034, .923, .038),
                 (.062, .917, .024), (.069, .912, .009)]]
        for a, b in zip(grip, grip[1:]):
            g.cylinder("chrome", a, b, .009, 8)
    for z, y in ((1.335, .536), (1.300, .803)):
        g.cylinder("metal", wing(z, y - .025, .009), wing(z, y + .025, .009), .009, 8)
    waist = [(-2.847, .805), (-2.47, .842), (-1.795, .866), (-1.25, .848),
             (-.42, .832), (.28, .832), (.87, .846), (1.795, .878), (2.47, .865), (2.856, .841)]
    stripe(g, "dark", waist, .023, wing, .008, normal)
    stripe(g, "chrome", waist, .012, wing, .012, normal)
    stripe(g, "metal", [(-1.230, .279), (-1.075, .272), (1.129, .272), (1.310, .281)],
           .021, wing, .007, normal)


def _division(g):
    # The partition follows the roof lining behind the driver's seat.
    z = .058
    rim = [g.cabin_side(z, .10, -1, -.052), g.cabin_side(z, .10, 1, -.052),
           g.cabin_side(z, .929, 1, -.044), g.cabin_side(z, .929, -1, -.044)]
    g.quad("glass", *rim, (0, 0, 1))
    for a, b in zip(rim, rim[1:] + rim[:1]):
        g.beam("metal", a, b, .011)
    g.box("#563c35", (0, rim[0][1] - .083, z), (1.668, .174, .058), bevel=.019)
    g.beam("metal", (0, rim[0][1], z), (0, rim[2][1], z), .006)


def _tail(g):
    face = end_surface(g, 1)
    normal = (0, 0, 1)
    shut = [(-.718, .998), (-.712, .892), (-.688, .638), (-.650, .600),
            (.650, .600), (.688, .638), (.712, .892), (.718, .998)]
    stripe(g, "dark", shut, .010, face, .006, normal)
    latch = [(-.090, .014), (-.072, .029), (.074, .029), (.090, .014),
             (.043, -.017), (0, -.032), (-.047, -.017)]
    end_inset(g, 1, 1, 0, .902, latch,
              [(.98, .96, .025, "chrome"), (.80, .72, .027, "metal")], "accent")
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        frame = [(-.078, -.148), (-.080, .145), (-.063, .177), (.014, .189),
                 (.066, .169), (.080, .136), (.074, -.133), (.045, -.173), (-.047, -.171)]
        end_inset(g, 1, side, .819, .767, frame,
                  [(.99, .988, .025, "metal"), (.89, .941, .039, "chrome"),
                   (.80, .89, .020, "dark")], "#682d38")
        sections = [(.686, .038), (.699, .053), (.850, .056), (.898, .053), (.917, .034)]
        old = None
        for y, w in sections:
            row = [face(.819 - w, y, .026), face(.819 - w * .18, y, .044),
                   face(.819 + w * .52, y, .041), face(.819 + w, y, .029)]
            if old:
                for j, mat in enumerate(("brake", "brake", "#a33949")):
                    g.quad(mat, old[j], old[j + 1], row[j + 1], row[j], normal)
            old = row
        stripe(g, "metal", [(.766, .810), (.808, .809), (.870, .811)], .007, face, .046, normal)
        stripe(g, "reverse_lens", [(.782, .649), (.849, .649)], .026, face, .031, normal)
        wing = side_surface(g, side)
        stripe(g, "brake", [(2.685, .777), (2.802, .775), (2.881, .771)],
               .019, wing, .011, (side, 0, 0))


def detail(g):
    _deck_lid(g, [(-2.885, .353, .028), (-2.695, .394, .038), (-2.15, .479, .042),
                  (-1.737, .569, .027), (-1.453, .651, .003)], .64)
    _deck_lid(g, [(1.878, .696, .003), (1.921, .741, .045), (2.005, .770, .095),
                  (2.366, .770, .098), (2.711, .756, .102), (2.839, .734, .097),
                  (2.905, .714, .085)], .924)
    _radiator(g)
    _landau(g)
    _division(g)
    _tail(g)
    for side in (-1, 1):
        _coach_doors(g, side)
    for end in (-1, 1):
        _bumper(g, end)
