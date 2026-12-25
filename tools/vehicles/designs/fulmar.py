"""Fulmar LM, a road homologation of a two-seat long-tail endurance prototype."""
from math import exp, sin, pi

from coachwork import (deck_surface, distant_flanks, distant_side_surface, ellipse, end_inset,
                       end_surface, patch, side_surface, stripe)
from geometry import Profile, _deck_skin, divisions, lerp, parametric, samples


SPEC = dict(
    id="fulmar", name="Fulmar LM", category="supercar",
    length=5.13, width=2.04, height=1.115, radius=.338, tire=.288,
    axles=(-1.43, 1.23), track=1.696, clearance=.117, arch_radius=.370,
    paint="#f1e7cc", accent="#155665", trim="#704f44", caliper="#ba714b",
    rim=(7, .725, "blade"), rim_color="#96866c",
    seats=(-.054,), doors=(), pillars=(), windshield_end=-.307,
    rear_glass_start=.266, side_glass_end=.584, rear_plate_y=.393, plate_text="FLM015",
    # One stamped wing on each side of the bonnet. The narrow leading end
    # seats the lamps. Above the tyre the section widens inboard over the tub.
    bonnet=(
        [(-2.517, .668, .058, 0), (-2.431, .680, .117, .053),
         (-2.293, .703, .151, .125), (-2.087, .739, .166, .178),
         (-1.859, .735, .193, .199), (-1.601, .715, .223, .213),
         (-1.430, .714, .228, .208), (-1.285, .719, .220, .185),
         (-1.186, .731, .198, .143), (-.972, .761, .144, .060),
         (-.852, .761, .102, .018), (-.768, .751, .072, 0)],
        [(u, (1 - u * u) ** 1.46) for u in samples(-1, 1, .125)],
    ),
    body=[
        (-2.525, .805, .413, .316), (-2.432, .856, .468, .327),
        (-2.275, .929, .565, .351), (-2.034, .978, .674, .382),
        (-1.771, 1.005, .743, .419), (-1.430, 1.012, .775, .471),
        (-1.210, .999, .746, .518), (-.940, .971, .683, .556),
        (-.638, .948, .631, .578), (-.296, .936, .612, .588),
        (.113, .935, .621, .599), (.452, .955, .662, .620),
        (.765, .988, .734, .643), (1.020, 1.010, .789, .661),
        (1.230, 1.020, .814, .669), (1.520, 1.013, .811, .669),
        (1.813, .994, .783, .658), (2.095, .968, .742, .642),
        (2.321, .929, .696, .618), (2.465, .891, .658, .589),
        (2.535, .850, .623, .565),
    ],
    cabin=[
        (-1.196, .552, .557, .505, .502), (-1.064, .566, .661, .568, .507),
        (-.884, .582, .805, .619, .518), (-.647, .599, .968, .660, .505),
        (-.439, .602, 1.069, .679, .478), (-.307, .604, 1.100, .681, .461),
        (-.078, .609, 1.115, .677, .452), (.120, .617, 1.110, .666, .441),
        (.266, .628, 1.083, .647, .423), (.456, .640, 1.029, .611, .392),
        (.637, .655, .941, .550, .346), (.823, .664, .819, .451, .294),
        (.977, .670, .676, .293, .289),
    ],
)


ORANGE = "#e16b37"
UP = (0, 1, 0)


def flank(z, t):
    door = exp(-((z + .224) / .77) ** 4 - ((t - .48) / .29) ** 2)
    throat = exp(-((z - .441) / .31) ** 2 - ((t - .52) / .33) ** 2)
    return -.048 * door - .085 * throat


# The deck fairings grow into the load-bearing ends of the bridge wing.
TAIL_FAIRING = Profile([
    (.713, .811, .086, .001), (1.014, .826, .118, .031),
    (1.273, .834, .116, .072), (1.571, .836, .104, .075),
    (1.812, .833, .105, .102), (2.022, .822, .099, .173),
    (2.202, .812, .090, .265), (2.352, .797, .080, .301),
    (2.435, .781, .073, .288), (2.485, .768, .069, .236),
    (2.520, .744, .053, .001),
])


def _tail_fairing(g, side):
    def skin(z, u):
        cx, width, lift = TAIL_FAIRING(z)
        crown = max(0, 1 - u * u) ** 1.46
        return g.deck_point(z, side * (cx + width * u), lift * crown - .004)

    parametric(g, "paint", divisions(TAIL_FAIRING.z, .111), samples(-1, 1, .143), skin, UP)


def _front_wing(g, side):
    def surface(z, x, gap=0):
        if z <= g.cowl:
            return g.deck_point(z, side * x, gap)
        # The tail of the graphic passes beside the windscreen. Here the
        # bonnet rolls down to the cabin sill before it meets the glass.
        sill = abs(g.cabin_side(z, 0, side)[0])
        t = (x - sill) / (.94 * g.body(z)[0] - sill)
        px, py, pz = _deck_skin(g, z, t, side, True, 0)
        return px, py + gap, pz

    shield = [(-2.429, .638), (-2.400, .727), (-2.332, .767),
              (-2.179, .798), (-2.071, .785), (-2.097, .733),
              (-2.217, .638), (-2.333, .593), (-2.393, .603)]
    patch(g, "#29434a", shield, surface, .008, UP, max_step=.048)
    stripe(g, "dark", shield, .012, surface, .012, UP, closed=True, max_step=.042)
    # A large dipped beam and a smaller outboard driving lamp share a shield.
    for z, x, rz, rx in ((-2.317, .672, .057, .045), (-2.192, .746, .046, .032)):
        for scale, gap, mat in ((1, .015, "metal"), (.79, .019, "#7398a5"),
                                (.52, .023, "lamp")):
            outline = [(z + dz, x + dx) for dz, dx in ellipse(rz * scale, rx * scale, 16)]
            patch(g, mat, outline, surface, gap, UP, max_step=.046)
    stripe(g, "lamp", [(-2.397, .624), (-2.408, .649), (-2.388, .709),
                       (-2.331, .746)], .014, surface, .019, UP, max_step=.035)
    stripe(g, "amber", [(-2.313, .758), (-2.261, .772)], .012, surface, .018, UP)

    flash = [(-2.058, .710), (-1.962, .740), (-1.671, .807), (-1.422, .839),
             (-1.158, .854), (-.966, .839), (-1.157, .768), (-1.403, .699),
             (-1.706, .677), (-1.901, .679)]
    patch(g, "accent", flash, surface, .006, UP, max_step=.055)
    stripe(g, ORANGE, [(-2.002, .720), (-1.858, .735), (-1.656, .741),
                       (-1.476, .747), (-1.312, .753), (-1.191, .767)],
           .037, surface, .014, UP, max_step=.040)
    for z in (-1.327, -1.237, -1.147):
        stripe(g, "carbon", [(z, .752), (z + .022, .807), (z + .044, .857)],
               .019, surface, .018, UP, max_step=.031)


def _spine(g):
    # A broad cam cover has a much narrower vertical dorsal crest. Its nose is
    # buried in the bubble and its after end disappears under the bridge.
    profile = Profile([(.357, .092, 1.025), (.513, .154, 1.066),
                       (.701, .191, 1.078), (.969, .236, 1.052),
                       (1.248, .257, 1.003), (1.570, .238, .930),
                       (1.867, .193, .829), (2.105, .122, .729),
                       (2.303, .048, .620)])

    def skin(z, u):
        width, crest = profile(z)
        x = width * u
        broad = max(0, 1 - u * u) ** 1.85
        ridge = exp(-(u / .167) ** 2)
        rise = (crest - g.deck_point(z, 0)[1]) * (.36 * broad + .64 * ridge)
        return g.deck_point(z, x, rise - .005)

    zs = divisions(profile.z, .116)
    for us, material in (((-1, -.80, -.54, -.35, -.24, -.165, -.108, -.060), "paint"),
                         ((-.060, 0, .060), "accent"),
                         ((.060, .108, .165, .24, .35, .54, .80, 1), "paint")):
        parametric(g, material, zs, us, skin, UP)


def _bridge(g):
    section = [(0, .004), (.075, .027), (.27, .034), (.61, .029), (.87, .016),
               (1, .010), (1, -.003), (.73, -.008), (.37, -.014), (.09, -.009)]
    stations = (-1, -.954, -.912, -.79, -.54, -.27, 0, .27, .54, .79, .912, .954, 1)

    def point(u, chord, dy):
        sweep = u * u
        z = 2.217 - .046 * sweep + chord * (.304 - .023 * sweep)
        return .827 * u, .892 + .023 * sweep + .034 * chord + dy, z

    for a, b in zip(stations, stations[1:]):
        v = abs((a + b) * .5)
        upper = ORANGE if .912 < v < .954 else "accent" if v > .79 else "paint"
        for i, (p, h) in enumerate(section):
            q, k = section[(i + 1) % len(section)]
            material = upper if i < 5 else "carbon"
            out = UP if i < 5 else (0, 0, 1) if i == 5 else (0, -1, 0)
            g.quad(material, point(a, p, h), point(b, p, h),
                   point(b, q, k), point(a, q, k), out)
    for side in (-1, 1):
        cap = [point(side, p, h) for p, h in section]
        for a, b in zip(cap, cap[1:] + cap[:1]):
            g.tri("accent", point(side, .45, .008), a, b, (side, 0, 0))


def _engine_vents(g, side):
    deck = deck_surface(g, side)
    tray = [(.998, .359), (1.068, .550), (1.199, .594), (1.749, .566),
            (1.923, .411), (1.868, .344), (1.157, .311)]
    patch(g, "dark", tray, deck, .007, UP)
    for i in range(6):
        z = 1.117 + i * .128
        inner = .333 + i * .0035
        outer = .535 + .031 * sin(pi * i / 5)
        nose = [deck(z + .035 * u, lerp(inner, outer, u), .010) for u in (0, .5, 1)]
        lip = [deck(z + .035 * u + .045, lerp(inner, outer, u), .031) for u in (0, .5, 1)]
        edge = [deck(z + .035 * u + .047, lerp(inner, outer, u), .012) for u in (0, .5, 1)]
        for j in (0, 1):
            g.quad("paint", nose[j], nose[j + 1], lip[j + 1], lip[j], UP)
            g.quad("carbon", lip[j], lip[j + 1], edge[j + 1], edge[j], (0, 0, 1))


def _sidepod(g, side, distant=False):
    surface = distant_side_surface(g, side) if distant else side_surface(g, side)
    out = (side, 0, 0)
    flash = [(-.959, .212), (-.750, .241), (-.392, .359), (.141, .513),
             (.556, .568), (.778, .585), (.611, .474), (.153, .411),
             (-.371, .272), (-.712, .195)]
    mouth = [(.058, .328), (.141, .381), (.413, .504), (.640, .548),
             (.707, .521), (.655, .409), (.558, .317), (.342, .282), (.134, .296)]

    def roundel(x, y, gap=0):
        return surface(-.461 - side * x, .414 + y, gap)

    if distant:
        patch(g, "accent", flash, surface, .018, out, max_step=.34)
        patch(g, "#233237", mouth, surface, .038, out, max_step=.27)
        patch(g, "#f5efdf", ellipse(.147, .116, 8), roundel, .035, out, max_step=.30)
        return

    patch(g, "accent", flash, surface, .008, out)
    stripe(g, ORANGE, [(-.817, .206), (-.423, .248), (.060, .371), (.281, .404)],
           .016, surface, .013, out, max_step=.067)
    rings = []
    for k, gap in ((1.10, .010), (1.02, .041), (.90, .015)):
        rings.append([surface(.409 + (z - .409) * k, .401 + (y - .401) * k, gap)
                      for z, y in mouth])
    for a, b, material in zip(rings, rings[1:], ("paint", "carbon")):
        for j in range(len(a)):
            k = (j + 1) % len(a)
            g.quad(material, a[j], a[k], b[k], b[j], out)
    inside = [(.409 + (z - .409) * .90, .401 + (y - .401) * .90) for z, y in mouth]
    patch(g, "#233237", inside, surface, .016, out)
    stripe(g, "carbon", [(.230, .342), (.422, .382), (.625, .448)],
           .016, surface, .026, out)

    # Place number 15 in reading order on both sides of the closed cockpit.
    oval = ellipse(.147, .116, 22)
    patch(g, "#f5efdf", oval, roundel, .018, out, max_step=.060)
    stripe(g, "accent", oval, .008, roundel, .020, out, closed=True)
    for digit in ([(-.076, .036), (-.052, .060), (-.052, -.061)],
                  [(.071, .056), (.002, .056), (.002, .009), (.049, .009),
                   (.070, -.008), (.070, -.043), (.050, -.061), (-.003, -.061)]):
        stripe(g, "accent", digit, .017, roundel, .024, out, max_step=.034)


def _fascias(g):
    g.loft("carbon", [(-2.593, .382, .096, .117), (-2.565, .659, .093, .125),
                      (-2.489, .825, .093, .143), (-2.318, .920, .098, .149),
                      (-2.067, .943, .108, .137), (-1.912, .882, .113, .124)])
    scoop = [(-.445, .057), (-.355, .080), (.355, .080), (.445, .057),
             (.376, -.045), (.199, -.062), (-.199, -.062), (-.376, -.045)]
    end_inset(g, -1, 1, 0, .213, scoop,
              [(.97, .90, .023, "paint"), (.88, .75, .008, "carbon")], "#20292d")
    for side in (-1, 1):
        front = end_surface(g, -1, side)
        for x in (.171, .331):
            stripe(g, "metal", [(x - .020, .178), (x, .266)], .009, front, .016, (0, 0, -1))
        brake_duct = [(-.118, .009), (-.082, .063), (.053, .070),
                      (.101, .038), (.095, -.051), (-.098, -.052)]
        end_inset(g, -1, side, .637, .234, brake_duct,
                  [(.97, .91, .017, "accent"), (.85, .79, .006, "carbon")], "dark")

        aft = end_surface(g, 1, side)
        pod = [(-.235, -.014), (-.205, .037), (-.089, .052), (.103, .052),
               (.194, .068), (.213, .047), (.200, -.030), (.112, -.050), (-.146, -.045)]
        end_inset(g, 1, side, .575, .512, pod, [(.97, .91, .022, "carbon"),
                  (.90, .78, .010, "#78343d")], "#4f2732", max_step=.080)
        for y in (.502, .536):
            stripe(g, "brake", [(.385, y), (.493, y + .006), (.662, y + .006),
                                (.730, y + .017)], .016, aft, .028, (0, 0, 1), max_step=.061)
        stripe(g, "amber", [(.746, .499), (.755, .546)], .013, aft, .025, (0, 0, 1))
        end_inset(g, 1, side, .544, .282, ellipse(.112, .046, 18),
                  [(.96, .91, .026, "carbon"), (.82, .76, .041, "metal"),
                   (.70, .62, .014, "dark")], "#1d2528")


def detail(g, sides=True):
    _fascias(g)
    _spine(g)
    for side in (-1, 1):
        _front_wing(g, side)
        _tail_fairing(g, side)
        _engine_vents(g, side)
        if sides:
            _sidepod(g, side)
    _bridge(g)


def distant(g):
    distant_flanks(g, detail, _sidepod)
