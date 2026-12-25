"""Agave LX, a long-wheelbase three-row SUV in pearl plum."""

from math import cos, exp, hypot, pi, sin

from coachwork import end_inset, end_surface, patch, side_surface, stripe
from geometry import add, cross, lerp, mul, smooth, sub, unit


SPEC = dict(
    external_fenders=True,
    id="agave_lx", name="Agave LX", category="suv",
    length=5.32, width=2.075, height=1.95, radius=.413, tire=.278, track=1.736,
    axles=(-1.563, 1.567), clearance=.274, arch_radius=.536, arch_material="rubber",
    wheel_travel=(.110, .062, .110),  # Square flares cover the steered tyre's shoulder.
    paint="#603a56", trim="#a28570", accent="#cbb89c", caliper="#72665c",
    rim=(9, .696, "split"), rim_color="metal",
    seats=(-.345, .635, 1.586), doors=(-1.027, .213, 1.242),
    pillars=(.209,), pillar_halfwidth=.047, side_glass_end=2.215,
    windshield_end=-.586, rear_glass_start=2.344,
    front_plate_y=.549, rear_plate_y=.870, plate_text="AGV628",
    bonnet=(
        ((-2.528, .580, 1, 0), (-2.375, .594, 1, .023), (-2.010, .659, 1, .038),
         (-1.602, .737, 1, .035), (-1.307, .769, 1, .009), (-1.267, .766, 1, 0)),
        ((-.080, 0), (-.014, .96), (.014, 1), (.113, 0)),
    ),
    body=[
        (-2.633, .941, 1.079, 1.114), (-2.540, .974, 1.137, 1.163),
        (-2.282, 1.002, 1.193, 1.195), (-1.875, 1.020, 1.246, 1.220),
        (-1.563, 1.026, 1.259, 1.238), (-1.264, 1.010, 1.243, 1.248),
        (-.968, .998, 1.220, 1.231), (-.333, .992, 1.215, 1.226),
        (.235, .995, 1.222, 1.232), (.831, 1.001, 1.240, 1.241),
        (1.245, 1.022, 1.278, 1.272), (1.567, 1.030, 1.297, 1.286),
        (2.087, 1.018, 1.299, 1.287), (2.398, 1.002, 1.278, 1.281),
        (2.554, .972, 1.253, 1.268), (2.636, .947, 1.227, 1.252),
    ],
    cabin=[
        (-1.264, 1.239, 1.252, .911, .896), (-1.172, 1.230, 1.349, .919, .882),
        (-.957, 1.219, 1.586, .926, .854), (-.735, 1.214, 1.779, .924, .832),
        (-.586, 1.213, 1.867, .924, .831), (-.342, 1.215, 1.922, .926, .844),
        (.246, 1.223, 1.939, .928, .852), (.900, 1.249, 1.941, .931, .855),
        (1.088, 1.252, 1.941, .933, .857), (1.257, 1.288, 1.940, .935, .858),
        (1.405, 1.328, 1.938, .937, .856), (1.628, 1.332, 1.937, .939, .854),
        (2.130, 1.321, 1.928, .931, .843), (2.285, 1.315, 1.915, .927, .839),
        (2.344, 1.311, 1.900, .923, .839), (2.382, 1.304, 1.819, .918, .845),
        (2.435, 1.291, 1.589, .908, .864), (2.485, 1.277, 1.368, .899, .880),
        (2.512, 1.263, 1.277, .892, .885),
    ],
)


def flank(z, t):
    door = exp(-((z + .02) / 1.11) ** 4)
    hollow = exp(-((t - .45 - .022 * z) / .205) ** 2)
    belt = exp(-((t - .79) / .092) ** 2)
    hips = sum(exp(-((z - axle) / .49) ** 4) for axle in SPEC["axles"])
    return door * (.021 * belt - .045 * hollow) + .032 * hips * exp(-((t - .72) / .24) ** 2)


def _front(g):
    face = end_surface(g, -1)
    normal = (0, 0, -1)
    grille = [(-.509, .132), (-.475, .187), (-.403, .205), (.403, .205),
              (.475, .187), (.509, .132), (.467, -.122), (.407, -.182),
              (.281, -.200), (-.281, -.200), (-.407, -.182), (-.467, -.122)]
    end_inset(g, -1, 1, 0, .855, grille,
              [(.992, .980, .037, "paint"), (.966, .933, .044, "metal"),
               (.926, .833, .019, "#424548")], "dark", max_step=.15)
    for x in (-.359, -.241, -.119, .119, .241, .359):
        stripe(g, "#3b4143", [(x, .725), (x, .997)], .011, face, .023, normal)
    for row in range(5):
        y = .730 + .061 * row
        width = .385 + .011 * row
        sections = []
        for u in (-1, -.76, -.43, 0, .43, .76, 1):
            x = u * width
            level = y + .021 * abs(u) ** 1.5
            sections.append([face(x, level + .005, .029), face(x, level, .050),
                             face(x, level - .013, .041)])
        for a, b in zip(sections, sections[1:]):
            g.quad("metal", a[0], b[0], b[1], a[1], (0, 1, -1))
            g.quad("#686a69", a[1], b[1], b[2], a[2], normal)

    # Three enamel leaves meet at the foot of the grille medallion.
    for x, y, width in ((-.049, .884, .016), (0, .930, .021), (.049, .884, .016)):
        base, tip = face(0, .808, .058), face(x, y, .056)
        middle = face(x * .52, lerp(.808, y, .54), .066)
        left = face(x * .52 - width, lerp(.808, y, .54), .058)
        right = face(x * .52 + width, lerp(.808, y, .54), .058)
        g.quad("accent", base, left, tip, middle, normal)
        g.quad("chrome", base, middle, tip, right, normal)

    apron = [(-.876, .457), (-.692, .486), (-.500, .466), (.500, .466),
             (.692, .486), (.876, .457), (.848, .334), (.744, .292),
             (-.744, .292), (-.848, .334)]
    patch(g, "dark", apron, face, .009, normal, max_step=.20)
    lower = [(-.608, .042), (.608, .042), (.529, -.038), (.396, -.050),
             (-.396, -.050), (-.529, -.038)]
    end_inset(g, -1, 1, 0, .389, lower,
              [(.995, .94, .031, "#4a4b4c"), (.945, .72, .019, "rubber")], "dark",
              base_gap=.010, max_step=.17)
    stripe(g, "metal", [(-.732, .342), (-.548, .322), (.548, .322), (.732, .342)],
           .016, face, .026, normal)


def _headlamp(g, side):
    face = end_surface(g, -1, side)
    normal = (0, 0, -1)
    upper = [(-.191, -.008), (-.161, .034), (-.104, .046), (.084, .046),
             (.157, .035), (.184, .018), (.178, -.027), (.012, -.042), (-.161, -.042)]
    end_inset(g, -1, side, .718, .998, upper,
              [(.988, .95, .033, "paint"), (.961, .80, .038, "metal"),
               (.924, .65, .025, "dark")], "#51646a")
    stripe(g, "lamp", [(.557, .993), (.597, 1.012), (.796, 1.015), (.863, 1.001)],
           .024, face, .040, normal)
    stripe(g, "amber", [(.872, 1.003), (.887, .997), (.885, .984)],
           .014, face, .038, normal)

    lower = [(-.164, .037), (-.142, .065), (.082, .068), (.155, .042),
             (.164, -.020), (.139, -.056), (-.083, -.069), (-.150, -.047)]
    end_inset(g, -1, side, .740, .840, lower,
              [(.989, .95, .030, "paint"), (.964, .86, .034, "#757778"),
               (.922, .73, .017, "rubber")], "#27373e")
    # The lens face breaks into six reflector facets around a protruding prism.
    for x, y in ((.635, .835), (.738, .838), (.839, .840)):
        contour = [(-.033, .010), (-.020, .028), (.022, .025), (.035, .006),
                   (.018, -.024), (-.019, -.027)]
        ring = [face(x + dx, y + dy, .031) for dx, dy in contour]
        focus = face(x + .005, y + .003, .051)
        for i, material in enumerate(("metal", "lamp", "#94b6bf", "chrome", "#607c89", "lamp")):
            g.tri(material, ring[i], ring[(i + 1) % len(ring)], focus, normal)
        stripe(g, "lamp", [(x - .018, y - .005), (x + .013, y + .002)],
               .010, face, .052, normal)
    wing = side_surface(g, side)
    stripe(g, "dark", [(g.front, .991), (-2.541, 1.009), (-2.407, 1.029)],
           .031, wing, .009, (side, 0, 0))
    stripe(g, "amber", [(g.front, .991), (-2.542, 1.009), (-2.478, 1.018)],
           .012, wing, .013, (side, 0, 0))


def _arch(g, axle, side):
    r = g.spec["radius"]
    knee, flat, bend_z, bend_y = r + .084, .157, .306, .371
    # Each quarter ellipse meets the upright and the flat crown tangentially.
    half = [(flat + bend_z, y, 1., 0.) for y in (g.sill - .003, g.sill + .040, r, knee)]
    for i in range(1, 10):
        a = i * pi / 18
        nz, ny = bend_y * cos(a), bend_z * sin(a)
        length = hypot(nz, ny)
        half.append((flat + bend_z * cos(a), knee + bend_y * sin(a), nz / length, ny / length))
    half.append((0., knee + bend_y, 0., 1.))
    path = [(-z, y, -nz, ny) for z, y, nz, ny in half] + list(reversed(half[:-1]))

    section = ((0., .008), (.075, .027), (.28, .036), (.69, .020), (1., .006), (1.016, -.008))
    rows = []
    for dz, y, nz, ny in path:
        width = .129 - .010 * ny
        mouth = g.side_point(axle + dz, y, side)
        root = g.side_point(axle + dz + nz * width, y + ny * width, side)
        tyre = (g.track + g.spec["tire"]) * .5
        lip_x = lerp(abs(mouth[0]), tyre + .016, .72 * smooth(g.sill, r + .065, y))

        # A moulded liner follows the tyre behind the square reveal and turns
        # back up into the common wheel tub. Its outer edge shares the rolled lip.
        height = max(0., y - r)
        radial = hypot(dz, height)
        # Tuck the return behind the flare, leaving the full-depth pocket
        # over the tread instead of a second, lower circular arch.
        row = [(side * x, min(y, r) + height * radius / radial, axle + dz * radius / radial)
               for radius, x in ((g.arch + .010, g.track * .5 - .018), (g.arch, lip_x - .013))]
        for u, relief in section:
            row.append((side * (lerp(lip_x, abs(root[0]), u) + relief),
                        lerp(y, root[1], u), lerp(mouth[2], root[2], u)))
        rows.append(row)

    def tangent(line, i):
        if i == 0:
            return sub(line[1], line[0])
        if i == len(line) - 1:
            return sub(line[i], line[i-1])
        return add(unit(sub(line[i], line[i-1])), unit(sub(line[i+1], line[i])))

    # Tangents are shared around the entire pressing, including both knees.
    columns = list(zip(*rows))
    normals = [[mul(unit(cross(tangent(row, j), tangent(column, i))), side)
                for j, column in enumerate(columns)] for i, row in enumerate(rows)]
    materials = ("rubber", "#404247", "#494147", "paint", "paint", "paint", "rubber")
    for a, b, na, nb in zip(rows, rows[1:], normals, normals[1:]):
        for j, mat in enumerate(materials):
            shading = (na[j], nb[j], nb[j+1], na[j+1])
            g.quad(mat, a[j], b[j], b[j+1], a[j+1], add(shading[0], shading[2]), shading)
    for row in (rows[0], rows[-1]):
        for j in range(1, len(row)-1):
            g.tri("rubber", row[0], row[j], row[j+1], (0, -1, 0))


def _board(g, side):
    sections = [(-1.064, .034), (-1.010, .093), (-.934, .148), (-.653, .156),
                (-.14, .156), (.40, .156), (.861, .153), (.959, .141),
                (1.022, .087), (1.058, .031)]
    previous = None
    for z, extension in sections:
        root = abs(g.side_point(z, .344, side)[0])
        def point(offset, y):
            return side * (root + offset), y, z
        section = [point(-.027, .351), point(extension - .015, .351),
                   point(extension, .342), point(extension, .316),
                   point(extension - .019, .300), point(-.027, .299)]
        treads = [[point(extension * fraction + delta, .353) for delta in (-.005, .005)]
                  for fraction in (.32, .62)]
        if previous:
            old, old_treads = previous
            for i, (mat, normal) in enumerate((("rubber", (0, 1, 0)), ("metal", (side, 1, 0)),
                                               ("metal", (side, 0, 0)), ("dark", (side, -1, 0)),
                                               ("dark", (0, -1, 0)))):
                g.quad(mat, old[i], old[i+1], section[i+1], section[i], normal)
            for a, b in zip(old_treads, treads):
                g.quad("#4e4b4d", a[0], a[1], b[1], b[0], (0, 1, 0))
        if z in (sections[0][0], sections[-1][0]):
            for j in range(1, len(section)-1):
                g.tri("dark", section[0], section[j], section[j+1], (0, 0, z))
        previous = section, treads


def _quarter(g, side):
    def window(z, t, gap):
        return g.cabin_side(z, t, side, gap)
    normal = (side, 0, 0)
    # The C-pillar changes width and steps aft between independent second- and
    # third-row lights. The rising sill is part of the cabin section itself.
    front = [(1.025, .009), (1.047, .285), (1.076, .413), (1.204, .535),
             (1.222, .779), (1.221, .988)]
    rear = [(1.286, .009), (1.310, .328), (1.332, .404), (1.452, .510),
            (1.474, .755), (1.475, .988)]
    patch(g, "paint", front + list(reversed(rear)), window, .012, normal, max_step=.105)
    stripe(g, "rubber", front, .012, window, .015, normal)
    stripe(g, "rubber", rear, .017, window, .016, normal)
    stripe(g, "accent", [(1.331, .102), (1.342, .280), (1.372, .366), (1.432, .420)],
           .017, window, .019, normal)
    belt = [(-1.190, .034), (-.894, .032), (-.368, .032), (.398, .032),
            (1.073, .032), (1.257, .032), (1.410, .032), (1.720, .032),
            (2.130, .032), (2.213, .040), (2.232, .113)]
    stripe(g, "metal", belt, .021, window, .012, normal, max_step=.075)
    wing = side_surface(g, side)
    stripe(g, "accent", [(-.965, .425), (-.820, .443), (.653, .443), (.960, .465)],
           .013, wing, .010, normal)


def _roof(g):
    def roof(z, u, gap):
        return g.cabin_top(z, u, gap)
    opening = [(-.407, -.609), (-.364, -.689), (1.327, -.707), (1.426, -.643),
               (1.444, -.566), (1.444, .566), (1.426, .643), (1.327, .707),
               (-.364, .689), (-.407, .609)]
    patch(g, "#303c40", opening, roof, .005, (0, 1, 0), max_step=.23)
    stripe(g, "rubber", opening, .012, roof, .008, (0, 1, 0), closed=True)
    stripe(g, "dark", [(.409, -.695), (.409, .695)], .026, roof, .008, (0, 1, 0))
    for side in (-1, 1):
        old = None
        for z, width, rise in ((-.369, .014, .005), (-.262, .033, .031), (.247, .041, .050),
                               (1.156, .041, .051), (1.896, .037, .043), (2.117, .026, .016),
                               (2.170, .012, .006)):
            row = [roof(z, side * (.899 + width * u), h * rise + .002)
                   for u, h in ((-1, 0), (-.59, .87), (.34, 1), (1, .12))]
            if old:
                for j, mat in enumerate(("dark", "metal", "metal")):
                    g.quad(mat, old[j], old[j+1], row[j+1], row[j], (0, 1, 0))
            old = row

    # The roof skin turns down at the lip, overhanging the near-vertical glass.
    def lip(u, z, extension, lift):
        x, y, depth = roof(z, u, 0)
        return x, y + lift, depth + extension * (1 - .27 * u * u)
    previous = None
    for i in range(15):
        u = -.987 + 1.974 * i / 14
        row = [lip(u, *ring) for ring in ((2.221, 0, .001), (2.295, .031, .018),
                                           (2.306, .123, .008), (2.306, .122, -.025),
                                           (2.306, .000, -.015))]
        if previous:
            for j, (mat, outward) in enumerate((("paint", (0, 1, 0)), ("paint", (0, 1, 0)),
                                                ("paint", (0, 0, 1)), ("dark", (0, -1, 0)))):
                g.quad(mat, previous[j], previous[j+1], row[j+1], row[j], outward)
        if i in (0, 14):
            for j in range(1, len(row)-1):
                g.tri("paint", row[0], row[j], row[j+1], (u, 0, 0))
        previous = row
    for i in range(8):
        a, b = -.370 + i * .0925, -.370 + (i + 1) * .0925
        g.quad("brake", lip(a, 2.306, .126, 0), lip(b, 2.306, .126, 0),
               lip(b, 2.306, .126, -.013), lip(a, 2.306, .126, -.013), (0, 0, 1))


def _tail(g):
    normal = (0, 0, 1)
    face = end_surface(g, 1)
    edge = [(-.812, 1.184), (-.799, .997), (-.752, .697), (-.682, .623),
            (-.564, .602), (.564, .602), (.682, .623), (.752, .697),
            (.799, .997), (.812, 1.184)]
    stripe(g, "dark", edge, .008, face, .005, normal)
    handhold = [(-.177, .013), (-.140, .025), (.145, .025), (.176, .012),
                (.140, -.025), (-.143, -.025)]
    end_inset(g, 1, 1, 0, .997, handhold,
              [(.96, .90, .022, "paint"), (.84, .62, .013, "dark")], "rubber")
    stripe(g, "metal", [(-.139, 1.010), (0, 1.014), (.139, 1.010)], .013, face, .024, normal)
    valance = [(-.878, .505), (-.680, .531), (-.338, .501), (.338, .501),
               (.680, .531), (.878, .505), (.847, .348), (.700, .295),
               (-.700, .295), (-.847, .348)]
    patch(g, "dark", valance, face, .012, normal, max_step=.19)
    stripe(g, "metal", [(-.743, .352), (-.570, .326), (.570, .326), (.743, .352)],
           .022, face, .023, normal)
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        case = [(-.204, .048), (-.167, .082), (.081, .085), (.162, .068),
                (.181, .021), (.174, -.078), (.133, -.113), (.086, -.107),
                (.059, -.034), (-.132, -.034), (-.196, -.008)]
        end_inset(g, 1, side, .726, 1.117, case,
                  [(.994, .956, .032, "paint"), (.963, .86, .034, "rubber"),
                   (.934, .76, .023, "#783543")], "#542935")
        for y, width in ((1.168, .023), (1.124, .016)):
            stripe(g, "brake", [(.563, y-.014), (.618, y), (.796, y),
                                 (.850, y-.010), (.874, y-.041)], width, face, .037, normal)
        stripe(g, "brake", [(.867, 1.098), (.864, 1.055), (.848, 1.041)],
               .018, face, .038, normal)
        stripe(g, "reverse_lens", [(.589, 1.102), (.650, 1.106)], .011, face, .036, normal)
        stripe(g, "amber", [(.718, 1.103), (.798, 1.103)], .012, face, .036, normal)
        wing = side_surface(g, side)
        return_lens = [(2.273, 1.215), (2.350, 1.240), (2.519, 1.224),
                       (g.rear, 1.190), (g.rear, 1.044), (2.534, 1.118), (2.346, 1.169)]
        patch(g, "#622c3a", return_lens, wing, .010, (side, 0, 0), max_step=.072)
        stripe(g, "brake", [(2.319, 1.208), (2.399, 1.213), (2.530, 1.199),
                            (g.rear, 1.168)], .017, wing, .015, (side, 0, 0))
        reflector = [(-.106, .012), (-.084, .023), (.101, .020),
                     (.104, -.007), (.074, -.021), (-.094, -.020)]
        end_inset(g, 1, side, .676, .458, reflector,
                  [(.97, .87, .028, "rubber"), (.86, .67, .029, "dark")],
                  "#a44246", base_gap=.014)
    def glass(z, u, gap):
        x, y, depth = g.cabin_top(z, u)
        return x, y, depth + gap
    g.beam("dark", glass(2.492, -.178, .010), glass(2.460, .091, .022), .011)
    for left, right in ((-.20, .09), (.09, .43)):
        g.beam("rubber", glass(2.461, left, .020), glass(2.461, right, .020), .009)


def detail(g):
    _front(g)
    _roof(g)
    for side in (-1, 1):
        _headlamp(g, side)
        for axle in SPEC["axles"]:
            _arch(g, axle, side)
        _board(g, side)
        _quarter(g, side)
    _tail(g)
