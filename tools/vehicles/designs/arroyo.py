"""Arroyo Executive, a long-wheelbase four-place saloon in midnight blue."""

from math import exp

from coachwork import end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, parametric, samples


SPEC = dict(
    id="arroyo", name="Arroyo Executive", category="sedan",
    length=5.39, width=1.96, height=1.522, radius=.359, tire=.250,
    axles=(-1.651, 1.655), track=1.648, clearance=.174, arch_radius=.393,
    paint="#192e49", accent="#697780", trim="#a18971", rim_color="#a7adb3",
    rim=(12, .714, "classic"), seats=(-.249, .939), doors=(-1.131, .175, 1.307),
    pillars=(.175, 1.307), pillar_halfwidth=.038, windshield_end=-.510,
    rear_glass_start=1.202, side_glass_end=1.741, front_plate_y=.321,
    rear_plate_y=.669, plate_text="ARY622",
    body=[
        (-2.663, .906, .825, .867), (-2.538, .940, .852, .892),
        (-2.267, .959, .904, .931), (-1.899, .969, .949, .955),
        (-1.651, .973, .965, .972), (-1.328, .957, .968, .980),
        (-.929, .948, .969, .977), (-.318, .937, .973, .984),
        (.300, .938, .989, 1.001), (.874, .948, 1.011, 1.017),
        (1.273, .965, 1.039, 1.041), (1.655, .980, 1.062, 1.057),
        (1.971, .971, 1.058, 1.059), (2.281, .957, 1.032, 1.046),
        (2.497, .942, .991, 1.015), (2.672, .917, .943, .984),
    ],
    cabin=[
        (-1.151, .978, .983, .805, .799), (-1.009, .976, 1.114, .840, .791),
        (-.770, .975, 1.317, .847, .751), (-.510, .975, 1.459, .850, .718),
        (-.301, .980, 1.499, .851, .714), (.121, .990, 1.519, .854, .719),
        (.576, 1.004, 1.522, .859, .728), (.952, 1.020, 1.514, .863, .732),
        (1.202, 1.032, 1.492, .864, .728), (1.419, 1.045, 1.447, .861, .722),
        (1.666, 1.058, 1.313, .842, .723), (1.832, 1.059, 1.167, .811, .738),
        (1.943, 1.058, 1.063, .777, .771),
    ],
)


def flank(z, t):
    shoulder = .790 + .038 * z / 2.67
    door = exp(-((z + .02) / 1.46) ** 4)
    hip = exp(-((z - 1.61) / .64) ** 2)
    return ((.031 + .032 * hip) * exp(-((t - shoulder) / .12) ** 2)
            - .040 * door * exp(-((t - shoulder + .19) / .17) ** 2)
            + .024 * door * exp(-((t - .19) / .070) ** 2))


def _radiator(g):
    grille = [(-.474, .131), (-.444, .178), (-.286, .198), (0, .209),
              (.286, .198), (.444, .178), (.474, .131), (.446, -.133),
              (.383, -.192), (.299, -.204), (0, -.197), (-.299, -.204),
              (-.383, -.192), (-.446, -.133)]
    end_inset(g, -1, 1, 0, .637, grille,
              [(.991, .979, .039, "paint"), (.968, .914, .046, "accent"),
               (.951, .866, .038, "metal"), (.927, .826, .006, "dark")], "#141b21")
    face = end_surface(g, -1)
    for y in (.551, .714):
        stripe(g, "#293239", [(-.402, y), (0, y + .002), (.402, y)], .009,
               face, .013, (0, 0, -1))
    # The dark returns meet the two carrier rails. Only the narrow leading
    # edge is polished, so a three-quarter view retains the open slots.
    for i in range(-5, 6):
        u = i / 5
        low, high = .484 + .017 * u ** 4, .797 - .043 * u ** 4
        rows = []
        for t, depth, width, edge in ((0, .024, .009, .0045), (.26, .030, .011, .0065),
                                     (.79, .033, .011, .0065), (1, .027, .009, .0045)):
            x, y = u * lerp(.363, .405, t), lerp(low, high, t)
            rows.append([face(x - width, y, .011), face(x - edge, y, depth),
                         face(x + edge, y, depth), face(x + width, y, .011)])
        for a, b in zip(rows, rows[1:]):
            g.quad("#2a343c", a[0], a[1], b[1], b[0], (-1, 0, -1))
            g.quad("metal", a[1], a[2], b[2], b[1], (0, 0, -1))
            g.quad("#2a343c", a[2], a[3], b[3], b[2], (1, 0, -1))
        for row, y in ((rows[0], -1), (rows[-1], 1)):
            g.quad("#2a343c", *row, (0, y, 0))


def _front_corner(g, side):
    face = end_surface(g, -1, side)
    out = (0, 0, -1)
    eyebrow = [(-.184, -.010), (-.161, .016), (-.031, .027), (.122, .036),
               (.181, .023), (.170, -.006), (.070, -.016), (-.155, -.032)]
    end_inset(g, -1, side, .675, .756, eyebrow,
              [(.994, .96, .030, "accent"), (.962, .80, .018, "dark")], "#414b56")
    stripe(g, "lamp", [(.510, .746), (.662, .756), (.789, .769), (.837, .771)],
           .016, face, .028, out)

    pod = [(-.174, .020), (-.151, .058), (-.056, .073), (.103, .074),
           (.154, .059), (.172, .034), (.165, -.034), (.121, -.065),
           (-.069, -.063), (-.156, -.045)]
    end_inset(g, -1, side, .688, .620, pod,
              [(.997, .96, .030, "paint"), (.961, .85, .034, "accent"),
               (.898, .72, .011, "dark")], "#26323d")
    optic = [(-.048, .014), (-.038, .032), (.031, .032), (.049, .016),
             (.043, -.019), (.022, -.030), (-.035, -.027), (-.049, -.013)]
    for x, y in ((.614, .617), (.742, .625)):
        end_inset(g, -1, side, x, y, optic,
                  [(.95, .95, .032, "accent"), (.81, .77, .035, "metal"),
                   (.71, .66, .020, "dark")], "#7e9aaa", base_gap=.014)
        patch(g, "lamp", [(x - .029, y + .010), (x + .027, y + .011),
                          (x + .021, y - .004), (x - .024, y - .008)],
              face, .025, out)
    stripe(g, "amber", [(.817, .634), (.824, .646), (.824, .654)], .013, face, .024, out)

    inlet = [(-.269, -.040), (-.243, .030), (-.179, .042), (.168, .053),
             (.255, .035), (.277, -.010), (.241, -.040), (-.186, -.052)]
    end_inset(g, -1, side, .513, .344, inlet,
              [(.99, .95, .020, "paint"), (.949, .77, .023, "accent"),
               (.920, .66, .006, "dark")], "#293036")
    stripe(g, "carbon", [(.284, .337), (.512, .343), (.739, .351)], .012, face, .012, out)


# The bonnet creases land on the two upper corners of the radiator. The boot
# pressing has a wider crown that turns down into the face above the number plate.
BONNET = Profile([(-2.581, .450, .008, .004, -.044), (-2.413, .528, .019, .011, -.029),
                  (-2.075, .610, .027, .019, -.014), (-1.699, .662, .026, .025, 0),
                  (-1.398, .703, .016, .020, -.012), (-1.181, .740, .005, .006, -.056)])
BOOT = Profile([(1.981, .697, .006, .004, .064), (2.109, .723, .018, .013, .041),
                (2.312, .753, .028, .021, .021), (2.488, .757, .044, .014, .012),
                (2.584, .719, .052, .006, .020), (2.609, .695, .026, .003, .028),
                (2.616, .682, .006, .001, .030)])


def _pressing(g, profile):
    def skin(z, u):
        width, crown, crease, sweep = profile(z)
        h = crown * (1 - u * u) + crease * exp(-((abs(u) - .77) / .105) ** 2)
        return g.deck_point(z + sweep * (1 - u * u), width * u, .005 + h)

    zs = divisions(profile.z, .135)
    us = [-1, -.94, -.84, -.77, -.69, -.55, -.28, 0, .28, .55, .69, .77, .84, .94, 1]
    parametric(g, "paint", zs, us, skin, (0, 1, 0))
    for side in (-1, 1):
        for a, b in zip(zs, zs[1:]):
            p, q = skin(a, side), skin(b, side)
            g.quad("dark", p, q, g.deck_point(b, q[0] + side * .005, .001),
                   g.deck_point(a, p[0] + side * .005, .001), (side, 1, 0))
    for z, facing in ((zs[0], -1), (zs[-1], 1)):
        _, _, _, sweep = profile(z)
        for a, b in zip(us, us[1:]):
            p, q = skin(z, a), skin(z, b)
            g.quad("dark", p, q, g.deck_point(z + sweep * (1 - b*b), q[0], .001),
                   g.deck_point(z + sweep * (1 - a*a), p[0], .001), (0, 0, facing))


def _quarter_window(g, side):
    # A coachbuilt sail wraps forward around the fixed quarter light. The
    # factory's continuous outer glass remains exposed inside this aperture.
    pillar = Profile([(0, 1.655), (.055, 1.696), (.14, 1.729), (.24, 1.737),
                      (.44, 1.696), (.70, 1.606), (.93, 1.512), (1, 1.488)])
    def sail(t, u):
        start = pillar(t)[0]
        return g.cabin_side(lerp(start, g.tailglass, u), t, side, .0035)

    ts = divisions(pillar.z, .12)
    parametric(g, "paint", ts, [0, .26, .55, .8, 1], sail, (side, 0, 0))
    for a, b in zip(ts, ts[1:]):
        za, zb = pillar(a)[0], pillar(b)[0]
        g.quad("accent", g.cabin_side(za, a, side, .006), g.cabin_side(zb, b, side, .006),
               g.cabin_side(zb + .017, b, side, .006), g.cabin_side(za + .017, a, side, .006),
               (side, 0, 0))
    for lo, hi in ((.018, .055), (.939, .964)):
        zs = samples(g.cowl + .084, pillar((lo + hi) / 2)[0] + .010, .085)
        for a, b in zip(zs, zs[1:]):
            g.quad("accent", g.cabin_side(a, lo, side, .006), g.cabin_side(b, lo, side, .006),
                   g.cabin_side(b, hi, side, .006), g.cabin_side(a, hi, side, .006), (side, 0, 0))


def _flank_trim(g, side):
    face, out = side_surface(g, side), (side, 0, 0)
    skirt = [(-1.219, .288), (-1.147, .293), (-.671, .267), (.350, .253),
             (.929, .270), (1.178, .290), (1.226, .313), (1.190, .270),
             (.943, .246), (.345, .224), (-.658, .237), (-1.151, .263)]
    patch(g, "accent", skirt, face, .008, out, max_step=.18)
    stripe(g, "metal", [(-1.157, .281), (-.662, .254), (.345, .240), (.937, .258),
                        (1.186, .279)], .007, face, .011, out)
    if side == 1:
        filler = [(1.674, .852), (1.684, .838), (1.847, .840), (1.869, .855),
                  (1.867, .944), (1.850, .957), (1.693, .957), (1.675, .941)]
        stripe(g, "dark", filler, .0065, face, .0045, out, closed=True, max_step=.065)


def _tail(g):
    face = end_surface(g, 1)
    out = (0, 0, 1)
    recess = [(-.303, .048), (-.286, .094), (-.218, .103), (.218, .103),
              (.286, .094), (.303, .048), (.271, -.072), (.224, -.098),
              (-.224, -.098), (-.271, -.072)]
    end_inset(g, 1, 1, 0, .667, recess,
              [(.994, .96, .018, "paint"), (.970, .90, .022, "accent"),
               (.916, .82, .003, "paint")], "paint", base_gap=.002)
    stripe(g, "accent", [(-.449, .837), (-.236, .822), (0, .817),
                        (.236, .822), (.449, .837)], .016, face, .013, out)

    for side in (-1, 1):
        corner = end_surface(g, 1, side)
        cluster = [(-.227, .013), (-.204, .045), (-.072, .057), (.102, .071),
                   (.173, .058), (.226, .026), (.219, -.027), (.185, -.070),
                   (.111, -.083), (-.102, -.047), (-.213, -.026)]
        end_inset(g, 1, side, .654, .844, cluster,
                  [(.997, .966, .027, "paint"), (.972, .87, .033, "rubber"),
                   (.943, .79, .015, "#872d41")], "#611f33")
        stripe(g, "brake", [(.452, .853), (.566, .868), (.748, .883),
                            (.807, .876), (.846, .859), (.831, .818),
                            (.797, .802)], .020, corner, .029, out, max_step=.070)
        stripe(g, "brake", [(.529, .830), (.652, .826), (.775, .810)],
               .014, corner, .026, out)
        stripe(g, "reverse_lens", [(.470, .829), (.514, .831)], .011, corner, .022, out)
        # A lateral ruby marker helps the outer corners read in a side view.
        stripe(g, "#872d41", [(2.421, .880), (2.510, .871), (2.599, .851), (2.663, .846)],
               .035, side_surface(g, side), .007, (side, 0, 0))
        stripe(g, "brake", [(2.492, .874), (2.588, .856), (2.660, .850)],
               .011, side_surface(g, side), .010, (side, 0, 0))
        outlet = [(-.132, .018), (-.108, .044), (.085, .047), (.132, .030),
                  (.125, -.017), (.101, -.039), (-.100, -.042), (-.129, -.019)]
        end_inset(g, 1, side, .644, .282, outlet,
                  [(.974, .91, .037, "accent"), (.926, .77, .042, "metal"),
                   (.856, .62, .009, "carbon")], "dark")
        stripe(g, "brake", [(.620, .443), (.735, .446), (.813, .455)], .016,
               corner, .010, out)


def detail(g):
    _radiator(g)
    for side in (-1, 1):
        _front_corner(g, side)
        _quarter_window(g, side)
        _flank_trim(g, side)
    _pressing(g, BONNET)
    _pressing(g, BOOT)
    _tail(g)
