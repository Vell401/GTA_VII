"""Dunlin, a four-seat shooting brake with a long bonnet and a glass-backed tailgate."""

from math import exp

from coachwork import deck_surface, ellipse, end_inset, end_surface, side_surface, stripe


SPEC = dict(
    id="dunlin", name="Dunlin Shooting Brake", category="wagon",
    length=4.96, width=1.91, height=1.428, radius=.349, tire=.245,
    axles=(-1.545, 1.545), track=1.608, arch_radius=.391, clearance=.155,
    paint="#92334e", accent="#bbaa92", trim="#bc8960", caliper="#70564b",
    rim=(10, .715, "classic"), rim_color="#aea79c",
    seats=(.40, 1.19), seat_style="sport", doors=(-.615, .944),
    pillars=(.944,), pillar_halfwidth=.024, windshield_end=.376,
    rear_glass_start=2.095, side_glass_end=2.024,
    rear_plate_y=.574, plate_text="DUN204",
    body=[
        (-2.48, .831, .736, .703), (-2.31, .877, .764, .725),
        (-2.04, .925, .836, .764), (-1.71, .946, .902, .811),
        (-1.48, .950, .911, .832), (-1.14, .934, .896, .863),
        (-.73, .924, .882, .891), (-.34, .921, .888, .912),
        (.17, .921, .894, .918), (.63, .930, .912, .924),
        (.94, .943, .942, .933), (1.29, .953, .968, .943),
        (1.55, .955, .979, .956), (1.89, .949, .973, .962),
        (2.18, .930, .940, .947), (2.36, .903, .898, .914),
        (2.48, .853, .866, .892),
    ],
    cabin=[
        (-.340, .895, .909, .798, .788), (-.208, .893, 1.032, .806, .779),
        (.027, .899, 1.233, .815, .739), (.237, .904, 1.361, .820, .706),
        (.376, .908, 1.402, .823, .702), (.670, .917, 1.428, .826, .706),
        (1.004, .937, 1.425, .832, .712), (1.451, .961, 1.419, .839, .719),
        (1.820, .967, 1.410, .837, .722), (2.023, .954, 1.397, .821, .721),
        (2.095, .948, 1.379, .811, .721), (2.138, .945, 1.299, .808, .734),
        (2.222, .937, 1.065, .796, .763), (2.268, .931, .939, .790, .785),
    ],
)


def flank(z, t):
    # Two pressed hollows rise at different rates along the single long door.
    # The ridge left between them dissolves into the crown of the rear wing.
    upper = exp(-((z - .10) / 1.12) ** 4 - ((t - .675 - .050 * z) / .130) ** 2)
    lower = exp(-((z - .18) / .99) ** 4 - ((t - .285 - .091 * z) / .133) ** 2)
    return -.068 * upper - .079 * lower


def _nose(g):
    front = (0, 0, -1)
    face = end_surface(g, -1)
    half = [(0, .098), (.239, .095), (.450, .080), (.554, .046),
            (.572, .016), (.551, -.027), (.456, -.077), (.235, -.099), (0, -.101)]
    mouth = half + [(-x, y) for x, y in half[-2:0:-1]]
    end_inset(g, -1, 1, 0, .407, mouth, [
        (.991, .964, .021, "paint"), (.972, .881, .031, "metal"),
        (.947, .785, .008, "dark")], "#21282a", max_step=.110)
    for i in range(-7, 8):
        x = i * .064
        edge = abs(x) / .448
        reed = [(x * .967, .336 + .031 * edge ** 2), (x, .479 - .023 * edge ** 2)]
        stripe(g, "#536061", reed, .009, face, .015, front)
    blade = [(-.542, .426), (-.441, .422), (-.238, .402), (0, .393),
             (.238, .402), (.441, .422), (.542, .426)]
    stripe(g, "metal", blade, .020, face, .028, front, max_step=.074)


def _front_eye(g, side):
    face, front = end_surface(g, -1, side), (0, 0, -1)
    lens = [(x, y + .092 * x) for x, y in ellipse(.186, .053, 24)]
    end_inset(g, -1, side, .613, .619, lens, [
        (.985, .955, .018, "paint"), (.967, .852, .028, "chrome"),
        (.916, .719, .009, "dark")], "#303d41", max_step=.082)
    end_inset(g, -1, side, .679, .626, ellipse(.037, .031, 16), [
        (.91, .88, .024, "metal"), (.69, .66, .032, "#8caab5")],
        "lamp", base_gap=.010)
    arc = [(.464, .610), (.477, .596), (.512, .586), (.561, .587),
           (.606, .591), (.635, .597)]
    stripe(g, "lamp", arc, .012, face, .026, front, max_step=.055)
    stripe(g, "amber", [(.733, .625), (.749, .630), (.758, .635)],
           .010, face, .027, front)


def _rear_eye(g, side):
    lens = [(x, y + .033 * x) for x, y in ellipse(.210, .052, 24)]
    end_inset(g, 1, side, .599, .753, lens, [
        (.984, .952, .015, "dark"), (.955, .838, .024, "#733747"),
        (.906, .735, .021, "brake"), (.796, .406, .018, "brake"),
        (.775, .368, .011, "#732538")], "#572234", max_step=.079)
    face, aft = end_surface(g, 1, side), (0, 0, 1)
    stripe(g, "reverse_lens", [(.466, .746), (.512, .747)], .012, face, .023, aft)
    stripe(g, "amber", [(.675, .756), (.733, .759)], .010, face, .023, aft)


def _hatch(g):
    # Coordinates run from the base to the header of the nearly upright glass.
    def window(u, t, gap):
        station = g.tailglass + (g.backlight - g.tailglass) * t
        x, y, z = g.cabin_top(station, u)
        return x, y + .34 * gap, z + .94 * gap

    pivot = (.590, .175)
    g.cylinder("dark", window(*pivot, .002), window(*pivot, .023), .019, 10)
    g.beam("dark", window(*pivot, .019), window(.355, .209, .022), .011)
    g.beam("dark", window(.355, .209, .022), window(.058, .244, .017), .008)
    blade = [(.377, .215), (.236, .228), (.058, .244), (-.123, .251), (-.255, .250)]
    for a, b in zip(blade, blade[1:]):
        g.beam("rubber", window(*a, .011), window(*b, .011), .008)
    for left, right in zip((-.24, -.12, 0, .12), (-.12, 0, .12, .24)):
        g.quad("brake", window(left, .917, .008), window(right, .917, .008),
               window(right, .958, .008), window(left, .958, .008), (0, .3, 1))

    face = end_surface(g, 1)
    for side in (-1, 1):
        seam = [(side * .754, .844), (side * .749, .808), (side * .735, .695),
                (side * .710, .552), (side * .655, .502), (side * .579, .487), (0, .487)]
        stripe(g, "dark", seam, .006, face, .004, (0, 0, 1), max_step=.075)
    handhold = [(-.132, .011), (-.113, .025), (.113, .025), (.132, .011),
                (.117, -.017), (.077, -.026), (-.077, -.026), (-.117, -.017)]
    end_inset(g, 1, 1, 0, .710, handhold, [
        (.972, .89, .017, "paint"), (.888, .75, .005, "dark")], "#322a2d")

    # A low load floor and two brass runners can be seen through the rear glass.
    g.loft("#825b47", [(1.485, .724, .742, .775), (1.580, .776, .742, .785),
                       (2.100, .760, .748, .790), (2.246, .704, .749, .785)])
    for side in (-1, 1):
        g.beam("accent", (side * .427, .785, 1.560), (side * .427, .790, 2.195), .008)


def detail(g):
    _nose(g)
    _hatch(g)
    for side in (-1, 1):
        _front_eye(g, side)
        _rear_eye(g, side)
        # A low leading edge and two long return seams outline the clamshell.
        bonnet = [(-2.405, 0), (-2.397, .293), (-2.364, .493),
                  (-2.272, .597), (-1.975, .672), (-1.557, .703),
                  (-1.150, .705), (-.745, .727), (-.403, .764)]
        stripe(g, "dark", bonnet, .006, deck_surface(g, side), .005,
               (0, 1, 0), max_step=.075)
        rocker = [(-1.123, .237), (-.935, .218), (-.466, .208),
                  (.219, .209), (.731, .218), (.986, .232), (1.120, .258)]
        stripe(g, "accent", rocker, .012, side_surface(g, side), .006,
               (side, 0, 0), max_step=.083)

        # One continuous bright sill turns up around the fixed quarter light.
        sill = [(-.249, .055), (.043, .055), (.944, .055), (1.62, .055),
                (1.961, .064), (2.027, .096), (2.076, .300), (2.155, .760)]
        edge = g.cabin_side(*sill[0], side, .006)
        for (z0, t0), (z1, t1) in zip(sill, sill[1:]):
            steps = max(1, round((z1 - z0) / .09))
            for i in range(1, steps + 1):
                u = i / steps
                p = g.cabin_side(z0 + (z1 - z0) * u, t0 + (t1 - t0) * u, side, .006)
                g.beam("metal", edge, p, .006)
                edge = p
