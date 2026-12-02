"""Meridian GT, a two-seat V12 grand tourer in oxblood and satin bronze."""

from math import exp

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, parametric, samples


SPEC = dict(
    id="meridian_gt", name="Meridian GT", category="supercar",
    length=4.94, width=1.98, height=1.316, radius=.354, tire=.275,
    axles=(-1.51, 1.41), track=1.672, arch_radius=.393, clearance=.147,
    paint="#803c39", accent="#b68e64", trim="#a56f50", caliper="#975e3c",
    rim=(10, .744, "split"), rim_color="#a79782",
    seats=(.487,), doors=(-.362, .954), pillars=(.949,), pillar_halfwidth=.022,
    windshield_end=.278, rear_glass_start=.972, side_glass_end=1.390,
    rear_plate_y=.484, plate_text="MRD012",
    body=[
        (-2.47, .861, .655, .623), (-2.38, .893, .682, .638),
        (-2.16, .929, .754, .671), (-1.84, .963, .861, .711),
        (-1.51, .980, .918, .758), (-1.19, .967, .889, .800),
        (-.82, .950, .854, .827), (-.41, .942, .844, .851),
        (.08, .933, .833, .849), (.57, .943, .855, .844),
        (.93, .967, .909, .858), (1.24, .987, .956, .883),
        (1.48, .990, .962, .887), (1.78, .974, .921, .872),
        (2.03, .954, .854, .834), (2.28, .925, .790, .782),
        (2.47, .865, .747, .749),
    ],
    cabin=[
        (-.416, .846, .855, .782, .774), (-.267, .843, .948, .796, .763),
        (-.052, .839, 1.106, .806, .728), (.156, .837, 1.233, .810, .692),
        (.278, .839, 1.282, .812, .673), (.596, .850, 1.316, .809, .665),
        (.836, .865, 1.308, .802, .653), (.972, .878, 1.285, .799, .644),
        (1.232, .899, 1.205, .789, .638), (1.514, .909, 1.062, .771, .659),
        (1.800, .897, .904, .746, .735),
    ],
)


def flank(z, t):
    outlet = exp(-((z + .876) / .34) ** 2 - ((t - .65) / .22) ** 2)
    door = exp(-((z - .17) / .87) ** 4 - ((t - .39) / .21) ** 2)
    return -.049 * outlet - .029 * door


def _bonnet(g):
    # The plenum grows from a narrow nose into a broad dome over the rear
    # cylinders. The outer edge of the pressing rolls back into the bonnet.
    form = Profile([(-2.307, .046, .003), (-2.178, .172, .026),
                    (-1.916, .268, .061), (-1.558, .319, .091),
                    (-1.166, .344, .100), (-.846, .355, .079),
                    (-.633, .330, .038), (-.500, .253, .004)])

    def skin(z, u):
        half, rise = form(z)
        crown = max(0, 1 - u * u) ** 1.65
        return g.deck_point(z, half * u, -.004 + rise * crown)

    parametric(g, "paint", divisions(form.z, .115), samples(-1, 1, .125),
               skin, (0, 1, 0))
    for side in (-1, 1):
        bonnet = deck_surface(g, side)
        seam = [(-2.355, .361), (-2.210, .434), (-1.884, .522),
                (-1.52, .602), (-1.12, .656), (-.793, .695), (-.491, .729)]
        stripe(g, "dark", seam, .006, bonnet, .005, (0, 1, 0), max_step=.071)


def _wing_flutes(g, side):
    surface, out = side_surface(g, side), (side, 0, 0)
    # The almond aperture sits immediately aft of the front wheel. Each
    # folded vane has a bronze leading edge and its own shaded return.
    mouth = [(-1.174, .593), (-1.093, .649), (-.967, .692), (-.838, .703),
             (-.710, .694), (-.559, .665), (-.474, .639), (-.584, .627),
             (-.720, .589), (-.866, .538), (-.979, .522), (-1.073, .540)]
    patch(g, "#232526", mouth, surface, .008, out, max_step=.078)
    stripe(g, "accent", mouth, .014, surface, .017, out, closed=True, max_step=.063)
    for z, low, high in ((-1.026, .548, .655), (-.919, .550, .684), (-.804, .578, .690)):
        rows = []
        for t in (0, .38, .76, 1):
            y = low + (high - low) * t
            tip = z + .064 * t ** 1.5
            rows.append([surface(tip - .021, y, .010), surface(tip, y, .032),
                         surface(tip + .009, y, .033), surface(tip + .021, y, .010)])
        for a, b in zip(rows, rows[1:]):
            for j, mat in enumerate(("metal", "accent", "dark")):
                g.quad(mat, a[j], b[j], b[j + 1], a[j + 1], out)


def _grille(g):
    face, front = end_surface(g, -1), (0, 0, -1)
    half = [(0, .113), (.215, .125), (.454, .117), (.583, .084),
            (.633, .036), (.599, -.012), (.503, -.093), (.389, -.127), (0, -.139)]
    contour = half + [(-x, y) for x, y in half[-2:0:-1]]
    end_inset(g, -1, 1, 0, .386, contour, [
        (.989, .945, .024, "paint"), (.958, .839, .040, "accent"),
        (.897, .709, .008, "dark")], "#202427", max_step=.103)

    # Swept slats expose a wider underside near the centre of the grille.
    for y, width in ((.312, .377), (.351, .460), (.393, .504), (.435, .522), (.468, .444)):
        last = None
        for t in samples(-1, 1, .19):
            x = t * width
            height = y + .011 * t * t
            gap = .029 + .008 * (1 - t * t)
            row = [face(x, height + .003, .010), face(x, height + .005, gap),
                   face(x, height - .002, gap), face(x, height - .009, .013)]
            if last:
                for j, mat in enumerate(("metal", "accent", "dark")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1],
                           ((0, 1, -.2), front, (0, -1, -.3))[j])
            last = row


def _headlamp(g, side):
    face, front = end_surface(g, -1, side), (0, 0, -1)
    eye = [(-.200, -.016), (-.139, .012), (-.047, .048), (.030, .064),
           (.108, .065), (.166, .047), (.184, .026), (.159, -.008),
           (.096, -.034), (-.005, -.050), (-.105, -.045)]
    end_inset(g, -1, side, .625, .566, eye, [
        (.982, .936, .020, "paint"), (.952, .810, .028, "metal"),
        (.914, .733, .009, "dark")], "#30383b", max_step=.066)
    for x, y, radius in ((.575, .561, .026), (.681, .577, .042)):
        end_inset(g, -1, side, x, y, ellipse(radius, radius * .77, 14), [
            (.90, .89, .027, "metal"), (.68, .68, .032, "dark"),
            (.50, .50, .036, "#82a4ad")], "lamp", base_gap=.010, max_step=.05)
    brow = [(.464, .553), (.524, .574), (.603, .598),
            (.685, .612), (.744, .611), (.780, .598)]
    stripe(g, "lamp", brow, .011, face, .032, front, max_step=.045)
    stripe(g, "amber", [(.753, .563), (.774, .576), (.780, .583)],
           .012, face, .031, front)


def _tail(g, side):
    face, aft = end_surface(g, 1, side), (0, 0, 1)
    lens = [(-.270, -.001), (-.237, .029), (-.097, .043), (.094, .046),
            (.189, .058), (.226, .055), (.251, .028), (.224, -.005),
            (.129, -.037), (-.046, -.047), (-.192, -.030)]
    end_inset(g, 1, side, .552, .652, lens, [
        (.985, .955, .018, "paint"), (.955, .813, .027, "dark"),
        (.925, .730, .009, "#713339")], "#57222d", max_step=.078)
    upper = [(.316, .657), (.396, .670), (.546, .680), (.677, .681), (.754, .690)]
    lower = [(.748, .689), (.770, .680), (.751, .660),
             (.674, .639), (.555, .628), (.424, .637)]
    stripe(g, "brake", upper, .013, face, .026, aft, max_step=.055)
    stripe(g, "brake", lower, .013, face, .026, aft, max_step=.055)
    stripe(g, "reverse_lens", [(.335, .649), (.397, .654)], .010, face, .025, aft)

    exhaust = ellipse(.105, .046, 20)
    end_inset(g, 1, side, .573, .286, exhaust, [
        (.95, .88, .028, "dark"), (.89, .78, .045, "metal"),
        (.79, .64, .037, "accent"), (.72, .56, .010, "carbon")],
        "#191c1e", base_gap=.006)


def detail(g):
    _bonnet(g)
    _grille(g)
    for side in (-1, 1):
        _wing_flutes(g, side)
        _headlamp(g, side)
        _tail(g, side)
