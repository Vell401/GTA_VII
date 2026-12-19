"""Cannery Refrigerated, a forward-control fish wholesaler's delivery truck."""
from math import cos, pi, sin, tau

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from fittings import mirror_center, mirror_housing


SPEC = dict(
    id="cannery", name="Cannery Refrigerated", category="utility",
    length=7.06, width=2.31, height=3.48, radius=.429, tire=.250,
    axles=(-2.418, 1.777), track=1.796, rim=(8, .633, "steel"),
    paint="#287674", accent="#df8452", trim="#52656a", rim_color="#aab3ae",
    clearance=.368, arch_radius=.487, arch_material="dark",
    seats=(-2.385,), doors=(-3.160, -1.825), pillars=(), side_glass_end=-1.854,
    windshield_end=-2.918, rear_glass_start=-1.728, plates=False,
    # The painted body ends with the tilt cab. The rails and rear wings are separate.
    body=[
        (-3.472, .983, 1.397, 1.456), (-3.399, 1.024, 1.468, 1.510),
        (-3.235, 1.047, 1.546, 1.573), (-2.991, 1.056, 1.569, 1.591),
        (-2.418, 1.064, 1.577, 1.600), (-1.918, 1.054, 1.566, 1.589),
        (-1.698, 1.043, 1.551, 1.579), (-1.548, 1.011, 1.514, 1.545),
    ],
    cabin=[
        (-3.272, 1.545, 1.568, .966, .958), (-3.179, 1.557, 1.827, .978, .938),
        (-3.043, 1.571, 2.248, .985, .921), (-2.918, 1.575, 2.486, .991, .912),
        (-2.738, 1.580, 2.530, .998, .923), (-2.043, 1.576, 2.532, .993, .925),
        (-1.797, 1.563, 2.521, .980, .922), (-1.728, 1.556, 2.488, .970, .923),
        (-1.633, 1.541, 1.567, .960, .949),
    ],
)

ICE = "#ebece1"       # Baked enamel on the insulated panels
SILVER = "#bbc4c1"    # Anodised sections around the cargo body
INK = "#154957"       # Fixed fleet graphics, independent of cab paint
SEA = "#3e918e"
FRAME = "#393f45"
DOOR = "#eff0e7"
SUN = "#dc794c"
BOX_FRONT, BOX_BACK = -1.335, 3.245
BOX_HALF, FLOOR, ROOF = 1.135, 1.130, 3.465
DOOR_FACE = 3.285


def _lettering(g, word, surface, normal, x, y, width, height, spacing, weight, gap, color):
    letters = {
        "C": [[(.99, .81), (.82, 1), (.23, 1), (0, .79), (0, .20), (.22, 0), (.83, 0), (1, .17)]],
        "A": [[(0, 0), (.40, 1), (.59, 1), (1, 0)], [(.19, .40), (.83, .40)]],
        "N": [[(0, 0), (0, 1), (.98, 0), (.98, 1)]],
        "E": [[(.98, 1), (0, 1), (0, 0), (1, 0)], [(0, .50), (.77, .50)]],
        "R": [[(0, 0), (0, 1), (.68, 1), (.95, .83), (.95, .64), (.69, .48), (0, .48)],
              [(.52, .48), (1, 0)]],
        "Y": [[(0, 1), (.50, .48), (1, 1)], [(.50, .48), (.50, 0)]],
        "0": [[(.23, 0), (0, .21), (0, .80), (.23, 1), (.75, 1), (1, .8),
               (1, .20), (.75, 0), (.23, 0)]],
        "4": [[(.73, 0), (.73, 1), (0, .31), (1, .31)]],
        "1": [[(.09, .78), (.54, 1), (.54, 0)], [(.12, 0), (.95, 0)]],
    }
    for i, character in enumerate(word):
        left = x + i * (width + spacing)
        for stroke in letters[character]:
            path = [(left + a * width, y + b * height) for a, b in stroke]
            stripe(g, color, path, weight, surface, gap, normal, max_step=.36)


def _fish(g, surface, normal, cx, cy, scale):
    """Fleet mark cut in marine blue over the setting sun."""
    def graphic(x, y, gap=0):
        return surface(cx + x * scale, cy + y * scale, gap)

    disc = [(x - .08, y + .044) for x, y in ellipse(.254, .254, 24)]
    patch(g, SUN, disc, graphic, .005, normal, max_step=2)
    tuna = [(-.299, .047), (-.530, .188), (-.457, .010), (-.538, -.158),
            (-.285, -.033), (-.151, -.102), (-.087, -.168), (-.063, -.118),
            (.082, -.127), (.235, -.086), (.428, -.026), (.472, .007),
            (.332, .082), (.144, .124), (.030, .226), (.006, .142), (-.114, .134)]
    patch(g, INK, tuna, graphic, .008, normal, max_step=2)
    stripe(g, ICE, [(-.303, .020), (-.105, .055), (.087, .055), (.223, .031)],
           .016, graphic, .011, normal, max_step=1)
    stripe(g, SEA, [(.206, .084), (.178, .023), (.182, -.036), (.201, -.069)],
           .019, graphic, .011, normal, max_step=1)
    patch(g, ICE, [(x + .317, y + .038) for x, y in ellipse(.014, .014, 8)],
          graphic, .012, normal, max_step=1)


def _registration(g, end, cy, z):
    g.box("dark", (0, cy, z), (.345, .167, .025), .009)
    g.box("plate", (0, cy, z + end * .014), (.322, .148, .009), .004)

    def print_face(x, y, gap=0):
        return end * x, cy + y, z + end * (.020 + gap)

    _lettering(g, "CA041", print_face, (0, 0, end), -.117, -.041,
               .034, .065, .016, .008, .001, INK)
    stripe(g, SEA, [(-.063, .052), (.063, .052)], .008, print_face, .001,
           (0, 0, end), max_step=.2)


def _cargo_shell(g):
    middle = (BOX_FRONT + BOX_BACK) / 2
    length = BOX_BACK - BOX_FRONT
    g.box(FRAME, (0, FLOOR - .025, middle), (2.205, .126, length - .025))
    # Each fold is part of the actual aluminium skin. The central unpressed bay
    # receives the two-colour screen print.
    profile = [(FLOOR, -.028), (1.186, 0)]
    for y in (1.345, 1.500, 1.655, 1.810, 1.965, 2.835, 2.985, 3.135, 3.285):
        profile.extend(((y - .039, 0), (y - .014, .015), (y + .012, .015), (y + .035, 0)))
    profile.extend(((3.408, 0), (ROOF - .014, -.044)))
    for side in (-1, 1):
        normal = (side, 0, 0)
        for (lower, a), (upper, b) in zip(profile, profile[1:]):
            x0, x1 = side * (BOX_HALF + a), side * (BOX_HALF + b)
            g.quad(ICE, (x0, lower, BOX_FRONT), (x0, lower, BOX_BACK),
                   (x1, upper, BOX_BACK), (x1, upper, BOX_FRONT), normal)

        def wall(u, y, gap=0):
            return side * (BOX_HALF + gap), y, middle - side * u

        _fish(g, wall, normal, -1.435, 2.408, 1.14)
        _lettering(g, "CANNERY", wall, normal, -.679, 2.312,
                   .266, .341, .091, .054, .007, INK)
        stripe(g, SEA, [(-.684, 2.161), (.896, 2.161), (1.033, 2.216), (1.701, 2.216)],
               .032, wall, .006, normal, max_step=.9)
        stripe(g, SUN, [(-.682, 2.105), (.377, 2.105)],
               .019, wall, .006, normal, max_step=.9)

        g.box(SILVER, (side * 1.124, 3.428, middle), (.054, .078, length + .018), .012)
        g.box("metal", (side * 1.121, 1.181, middle), (.063, .105, length + .020), .010)
        for z in (BOX_FRONT + .036, BOX_BACK - .035):
            g.box(SILVER, (side * 1.125, 2.294, z), (.049, 2.290, .072), .009)
        for i in range(7):
            z = BOX_FRONT + .23 + i * .673
            g.box("plate", (side * 1.154, 1.183, z), (.006, .030, .346))
            g.box("#ae3536", (side * 1.154, 1.183, z + .185), (.006, .030, .118))
        for z in (BOX_FRONT + .120, .79, BOX_BACK - .112):
            g.box("dark", (side * 1.147, 1.294, z), (.022, .053, .121), .010)
            g.box("amber", (side * 1.158, 1.296, z), (.011, .031, .092), .005)
    # The front wall closes the flutes beneath the reefer unit. Folded cap
    # channels cover the edges of the roof sheet and the insulated floor.
    g.box(ICE, (0, 2.286, BOX_FRONT + .019), (2.259, 2.273, .062), .018)
    g.box(ICE, (0, ROOF - .027, middle), (2.240, .067, length), .021)
    for z in (BOX_FRONT, BOX_BACK):
        g.box(SILVER, (0, 3.428, z), (2.277, .080, .065), .010)


def _wing(g, side):
    z_axle = SPEC["axles"][1]
    center_y = SPEC["radius"]
    radius = .514

    def curve(theta, x, r):
        return side * x, center_y + r * sin(theta), z_axle + r * cos(theta)

    # The rear wheel has its own bolt-on rolled wing and hanging rubber flap.
    section = ((.700, radius - .030), (.707, radius), (.733, radius + .006),
               (1.030, radius + .006), (1.056, radius - .006), (1.058, radius - .047))
    for i in range(20):
        a, b = pi * i / 20, pi * (i + 1) / 20
        axis = (0, sin((a + b) / 2), cos((a + b) / 2))
        for j, ((x0, r0), (x1, r1)) in enumerate(zip(section, section[1:])):
            normal = (side if j >= 3 else -side, axis[1], axis[2])
            g.quad("rubber" if j != 3 else FRAME, curve(a, x0, r0), curve(b, x0, r0),
                   curve(b, x1, r1), curve(a, x1, r1), normal)
    out = z_axle + radius + .018
    g.box("rubber", (side * .876, .326, out), (.349, .308, .031), .009)
    g.box(FRAME, (side * .876, .461, out + .017), (.330, .034, .023))
    for x in (.751, .872, .995):
        g.cylinder("metal", (side * x, .459, out + .026),
                   (side * x, .459, out + .033), .009, 7)


def _underframe(g):
    axle = SPEC["axles"][1]
    for side in (-1, 1):
        x = side * .520
        g.box(FRAME, (x, .719, .734), (.056, .230, 4.990))
        for y in (.607, .829):
            g.box(FRAME, (x - side * .030, y, .734), (.114, .027, 4.990))
        for z in (-1.038, 2.833):
            g.box("rubber", (x, .916, z), (.172, .156, .227))
            g.box(SILVER, (x, .993, z), (.197, .029, .234))
            for dz in (-.084, .084):
                g.cylinder("metal", (x + side * .050, .828, z + dz),
                           (x + side * .050, 1.003, z + dz), .012, 8)
        for z in (axle - .461, axle + .466):
            g.box(FRAME, (x, .557, z), (.105, .153, .103))
        g.beam(FRAME, (x, .512, axle - .461), (x, .399, axle), .035)
        g.beam(FRAME, (x, .399, axle), (x, .512, axle + .466), .035)
        _wing(g, side)
    for z in (-1.035, .064, 1.096, 2.165, 2.833, 3.135):
        g.box(FRAME, (0, 1.042, z), (2.106, .089, .098))
    g.cylinder(FRAME, (-.848, SPEC["radius"], axle), (.848, SPEC["radius"], axle), .069, 12)
    g.ellipsoid(FRAME, (0, SPEC["radius"], axle), (.173, .132, .144), 12, 6)
    # Fuel tank on the port side, a lockable auxiliary equipment locker opposite.
    g.box("#727d7d", (-.784, .672, -.355), (.419, .414, 1.113), .068)
    for z in (-.673, -.027):
        g.box(FRAME, (-.788, .672, z), (.427, .425, .046), .018)
    g.cylinder("dark", (-.869, .863, -.770), (-.869, .901, -.770), .060, 12)
    g.box(FRAME, (.800, .692, -.363), (.423, .488, 1.122), .035)
    g.box("#899494", (1.009, .693, -.363), (.028, .424, 1.047), .015)
    g.box("dark", (1.025, .710, -.358), (.017, .077, .109), .008)
    g.box("metal", (1.037, .722, -.358), (.016, .021, .078))


def _condenser(g):
    g.loft(ICE, [(-1.782, .781, 2.824, 3.373), (-1.722, .865, 2.761, 3.390),
                 (-1.612, .899, 2.744, 3.397), (-1.462, .887, 2.755, 3.394),
                 (-1.338, .847, 2.781, 3.376)])
    for x in (-.644, .644):
        g.box(FRAME, (x, 2.967, -1.344), (.140, .438, .117), .015)
    cx, cy = -.393, 3.105

    def disc(a, radius, z):
        return cx + cos(a) * radius, cy + sin(a) * radius, z

    def ring(material, radius0, z0, radius1, z1):
        for i in range(32):
            a, b = tau * i / 32, tau * (i + 1) / 32
            g.quad(material, disc(a, radius0, z0), disc(b, radius0, z0),
                   disc(b, radius1, z1), disc(a, radius1, z1), (cos(a), sin(a), -1))

    g.cylinder("dark", (cx, cy, -1.777), (cx, cy, -1.794), .229, 32)
    ring(SILVER, .237, -1.783, .228, -1.820)
    ring("#455861", .228, -1.820, .212, -1.820)
    ring(FRAME, .212, -1.820, .208, -1.793)
    for i in range(6):
        a = tau * i / 6
        blade = [disc(a + offset, radius, depth) for offset, radius, depth in (
            (-.13, .044, -1.799), (.16, .046, -1.800), (.65, .133, -1.801),
            (.72, .192, -1.798), (.43, .195, -1.798), (.11, .143, -1.800))]
        for j in range(1, len(blade) - 1):
            g.tri("#789194", blade[0], blade[j], blade[j + 1], (0, 0, -1))
    for r in (.076, .137, .194):
        ring("metal", r - .004, -1.817, r + .004, -1.817)
    for i in range(6):
        a = tau * i / 6 + .19
        g.cylinder("metal", disc(a, .040, -1.820), disc(a, .216, -1.820), .005, 6)
    g.cylinder(SILVER, (cx, cy, -1.796), (cx, cy, -1.831), .047, 14)

    # The condenser coil sits in a return behind the intake blades.
    g.box(SILVER, (.337, 3.109, -1.779), (.685, .369, .049), .020)
    g.box("dark", (.337, 3.109, -1.801), (.640, .324, .027), .012)
    for x in (.094, .238, .402, .559):
        g.box(FRAME, (x, 3.109, -1.818), (.018, .287, .009))
    for i in range(5):
        y = 2.999 + i * .055
        g.quad(SILVER, (.036, y - .004, -1.815), (.638, y - .004, -1.815),
               (.638, y + .018, -1.833), (.036, y + .018, -1.833), (0, 1, -1))
    g.box(INK, (.342, 2.877, -1.782), (.405, .034, .013), .005)
    for x in (-1.027, -.205, 0, .205, 1.027):
        g.box("dark", (x, 3.421, BOX_FRONT - .036), (.093, .045, .023), .006)
        g.box("amber", (x, 3.424, BOX_FRONT - .050), (.072, .029, .013), .004)
    for x in (.890, .934):
        top = (x, 2.829, -1.463)
        elbow = (x, 2.734, -1.385)
        g.beam("rubber", (.799, 2.829, -1.463), top, .017)
        g.beam("rubber", top, elbow, .017)
        g.beam("rubber", elbow, (x, 1.192, -1.385), .017)
    for y in (1.395, 2.204, 2.641):
        g.box("metal", (.911, y, -1.382), (.094, .024, .053), .004)


def _rear_doors(g):
    g.box("rubber", (0, 2.290, BOX_BACK), (2.257, 2.302, .046), .018)
    g.box("metal", (0, 1.177, 3.255), (2.275, .107, .114), .013)
    g.box(SILVER, (0, 3.424, 3.254), (2.272, .095, .096), .010)
    for side in (-1, 1):
        def leaf(x, y, gap=0):
            return side * x, y, DOOR_FACE + gap

        # A compressible gasket follows the split between the two stepped door leaves.
        g.box("dark", (side * .546, 2.292, 3.258), (1.086, 2.181, .035), .018)
        g.box(DOOR, (side * .547, 2.291, 3.263), (1.054, 2.149, .044), .020)
        g.box(SILVER, (side * 1.103, 2.299, 3.254), (.071, 2.249, .082), .010)
        g.box(SILVER, (side * .040, 2.287, DOOR_FACE + .004), (.029, 2.102, .013), .004)

        for y in (1.516, 2.282, 3.076):
            strap = [(.726, y - .009), (.757, y - .042), (.985, y - .052),
                     (1.078, y - .044), (1.078, y + .040), (.997, y + .054),
                     (.756, y + .034)]
            patch(g, "metal", strap, leaf, .017, (0, 0, 1), max_step=.45)
            g.box(SILVER, leaf(1.091, y, .023), (.061, .128, .042), .008)
            for dy in (-.068, .010):
                g.cylinder("metal", leaf(1.063, y + dy, .057),
                           leaf(1.063, y + dy + .058, .057), .022, 10)
            g.cylinder(FRAME, leaf(1.063, y - .077, .057),
                       leaf(1.063, y + .077, .057), .011, 8)
            for x in (.786, .933):
                g.cylinder(FRAME, leaf(x, y, .015), leaf(x, y, .025), .014, 6)

        rod_x, rod_z = .310, .078
        g.cylinder("metal", leaf(rod_x, 1.187, rod_z), leaf(rod_x, 3.399, rod_z), .021, 12)
        for y in (1.470, 2.384, 3.125):
            g.box(SILVER, leaf(rod_x, y, .021), (.113, .056, .054), .008)
            g.cylinder("metal", leaf(rod_x, y - .027, rod_z),
                       leaf(rod_x, y + .027, rod_z), .031, 10)
        # The cam turns behind the fixed keeper at both ends of each rod.
        for y, turn in ((1.205, 1), (3.386, -1)):
            g.box(FRAME, leaf(.351, y, .047), (.157, .059, .061), .009)
            g.beam("metal", leaf(rod_x, y + turn * .047, rod_z),
                   leaf(.380, y, .074), .021)
            g.box(SILVER, leaf(.395, y, .084), (.040, .080, .027), .005)
        g.box(FRAME, leaf(.593, 1.845, .019), (.136, .111, .044), .010)
        g.cylinder("metal", leaf(rod_x, 1.824, rod_z), leaf(rod_x, 1.889, rod_z), .037, 10)
        g.beam(SILVER, leaf(rod_x, 1.858, rod_z), leaf(.453, 1.879, .113), .020)
        g.beam("metal", leaf(.453, 1.879, .113), leaf(.701, 1.825, .113), .023)
        g.box("metal", leaf(.598, 1.855, .121), (.033, .082, .024), .005)

    def rear(x, y, gap=0):
        return x, y, DOOR_FACE + gap

    _fish(g, rear, (0, 0, 1), -.698, 2.708, .506)
    # Cold-chain snow crystal on the opposite door.
    for i in range(6):
        a = i * tau / 6
        def ray(r, spread=0):
            return (.683 + r * cos(a) - spread * sin(a),
                    2.700 + r * sin(a) + spread * cos(a))
        stripe(g, SEA, [ray(0), ray(.139)], .017, rear, .007, (0, 0, 1))
        for branch in (-1, 1):
            stripe(g, SEA, [ray(.069), ray(.100, .034 * branch)], .012, rear, .008, (0, 0, 1))
    for x in (-1.020, -.157, 0, .157, 1.020):
        g.box("dark", (x, 3.428, 3.298), (.086, .044, .017), .005)
        g.box("brake", (x, 3.431, 3.310), (.066, .027, .013), .004)


def _rear_steps(g):
    g.box(FRAME, (0, .950, 3.193), (2.162, .283, .168), .022)
    g.box("metal", (0, .553, 3.310), (2.104, .117, .407), .020)
    g.box(FRAME, (0, .520, 3.441), (2.140, .112, .121), .016)
    for side in (-1, 1):
        x = side * .622
        g.box(FRAME, (x, .729, 3.176), (.097, .322, .103))
        g.beam(FRAME, (x, .796, 3.032), (x, .582, 3.417), .037)
        g.box("rubber", (side * .968, .653, 3.434), (.151, .199, .162), .018)
        g.box("dark", (side * .722, .944, 3.275), (.534, .161, .051), .014)
        for offset, width, material in ((-.143, .156, "reverse_lens"), (.001, .100, "amber"),
                                        (.144, .154, "brake")):
            g.box(material, (side * (.722 + offset), .952, 3.305), (width, .093, .023), .010)
        for j in range(2):
            g.box("plate", (side * (.529 + .333 * j), 1.174, 3.314), (.163, .035, .006))
            g.box("#ae3536", (side * (.686 + .333 * j), 1.174, 3.314), (.122, .035, .006))
    _registration(g, 1, .952, 3.284)
    # The central folding tread and the full-width dock step have different depths.
    g.box("metal", (0, .792, 3.311), (.712, .057, .239), .009)
    for x in (-.271, .271):
        g.box(FRAME, (x, .813, 3.197), (.064, .116, .121))
    for z in (3.319, 3.365, 3.406):
        g.box(FRAME, (0, .822, z), (.655, .008, .015))
    for z in (3.341, 3.395, 3.451):
        g.box(FRAME, (0, .613, z), (1.738, .009, .014))


def _cab(g):
    head = (0, 0, -1)
    front = end_surface(g, -1)
    bumper = [(-.976, .090), (-.916, .153), (-.716, .165), (-.577, .134),
              (.577, .134), (.716, .165), (.916, .153), (.976, .090),
              (.945, -.092), (.860, -.157), (-.860, -.157), (-.945, -.092)]
    end_inset(g, -1, 1, 0, .622, bumper,
              [(1, 1, .018, "dark"), (.994, .981, .063, FRAME),
               (.949, .827, .067, FRAME)], FRAME, max_step=.23)
    radiator = [(-.599, .137), (-.542, .199), (.542, .199), (.599, .137),
                (.544, -.122), (.437, -.186), (-.437, -.186), (-.544, -.122)]
    end_inset(g, -1, 1, 0, 1.074, radiator,
              [(1, 1, .023, "paint"), (.976, .926, .036, "metal"),
               (.917, .797, .012, FRAME)], "dark", max_step=.16)
    for i, half in enumerate((.422, .473, .505, .514)):
        y = .958 + i * .070
        stripe(g, SILVER, [(-half, y + .011), (-half * .71, y), (half * .71, y),
                           (half, y + .011)], .025, front, .032, head, max_step=.15)
    badge = [(-.073, 1.343), (.050, 1.343), (.077, 1.374), (-.052, 1.374)]
    patch(g, SILVER, badge, front, .016, head)

    for side in (-1, 1):
        face = end_surface(g, -1, side)
        lens = [(-.147, -.124), (.105, -.107), (.141, -.067), (.144, .125),
                (.113, .163), (-.098, .143), (-.152, .091)]
        end_inset(g, -1, side, .773, 1.056, lens,
                  [(1, 1, .019, "paint"), (.944, .941, .039, "metal"),
                   (.852, .843, .021, "dark")], "#40555d")
        for x, w in ((.710, .100), (.824, .079)):
            optic = [(x - w / 2, 1.055), (x + w / 2, 1.063),
                     (x + w / 2, 1.129), (x + w * .35, 1.143), (x - w / 2, 1.135)]
            patch(g, "lamp", optic, face, .032, head)
        stripe(g, "lamp", [(.662, 1.151), (.708, 1.170), (.867, 1.180)],
               .019, face, .035, head)
        patch(g, "amber", [(.670, .979), (.861, .988), (.883, 1.010),
                           (.880, 1.025), (.670, 1.013)], face, .034, head)
        patch(g, "rubber", [(.529, .563), (.813, .570), (.882, .619),
                            (.880, .675), (.599, .668), (.526, .625)],
              face, .077, head)
        stripe(g, SILVER, [(.703, .562), (.831, .572)], .011, face, .082, head)

        wall = side_surface(g, side)
        normal = (side, 0, 0)
        stripe(g, ICE, [(-3.281, 1.268), (-2.870, 1.325), (-1.909, 1.325)],
               .041, wall, .006, normal, max_step=.12)
        stripe(g, "accent", [(-3.281, 1.227), (-2.871, 1.285), (-2.473, 1.285)],
               .016, wall, .007, normal)
        for i in range(3):
            y = 1.023 + i * .076
            stripe(g, "dark", [(-1.765, y), (-1.633, y + .023)],
                   .023, wall, .008, normal)
        step_well = [(-3.338, .468), (-2.960, .468), (-2.935, .529),
                     (-3.002, .665), (-3.260, .651), (-3.323, .606)]
        patch(g, FRAME, step_well, wall, .009, normal)
        for y, x, z, depth in ((.393, 1.016, -3.130, .403),
                               (.539, 1.014, -3.158, .298)):
            g.box("metal", (side * x, y, z), (.134, .048, depth), .008)
            for dx in (.018, .046):
                g.box("dark", (side * (x + dx), y + .025, z), (.012, .006, depth - .031))
        # The upper brace bolts to the painted rail above the side glass.
        mx, my, mz = mirror_center(g, side)
        rail = g.header + .038
        boss = g.cabin_side(rail, .973, side, .020)
        g.cylinder("dark", g.cabin_side(rail, .973, side, -.008), boss, .020, 10)
        elbow = (mx, my + .422, mz - .012)
        g.beam("dark", (mx, my + .060, mz - .012), elbow, .017)
        g.beam("dark", boss, elbow, .016)
        mirror_housing(g, side, (mx, my + .251, mz), .094, .133, "dark")
    _registration(g, -1, .634, front(0, .634, .077)[2])


def detail(g):
    _cab(g)
    _underframe(g)
    _cargo_shell(g)
    _condenser(g)
    _rear_doors(g)
    _rear_steps(g)
