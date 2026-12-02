"""Seawall Sweeper, a compact twin-broom suction sweeper for Luma Bay."""

from math import cos, sin, tau

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, lerp, smooth


SPEC = dict(
    id="seawall", name="Seawall Sweeper", category="service",
    length=4.46, width=2.18, height=2.24, radius=.338, tire=.206,
    axles=(-.962, 1.263), track=1.291, clearance=.306, arch_radius=.386,
    rim=(6, .603, "steel"), rim_color="#969f99", arch_material="rubber",
    paint="#239b94", accent="#ed772d", trim="#526969",
    seats=(-.795,), doors=(-1.402, -.305), pillars=(), side_glass_end=-.350,
    windshield_end=-1.221, rear_glass_start=-.262, rearview_mirror=False,
    front_plate_y=.517, rear_plate_y=.487, plate_text="LBW039",
    body=[
        (-1.633, .675, .939, .962), (-1.552, .736, .991, 1.005),
        (-1.402, .765, 1.082, 1.096), (-.962, .780, 1.213, 1.234),
        (-.487, .770, 1.218, 1.235), (-.207, .750, 1.184, 1.199),
        (-.144, .710, .973, .988), (-.042, .533, .679, .699),
        (.164, .516, .683, .696), (.467, .650, .712, .726),
        (.862, .747, .784, .795), (1.263, .788, .821, .834),
        (1.568, .773, .812, .825), (1.885, .731, .744, .759),
        (2.171, .681, .685, .710),
    ],
    cabin=[
        (-1.508, 1.018, 1.029, .693, .691), (-1.469, 1.044, 1.236, .705, .699),
        (-1.396, 1.088, 1.563, .714, .692), (-1.289, 1.139, 1.932, .720, .685),
        (-1.221, 1.163, 2.041, .723, .689), (-.940, 1.214, 2.068, .730, .699),
        (-.513, 1.219, 2.065, .724, .699), (-.310, 1.207, 2.046, .714, .687),
        (-.262, 1.198, 2.022, .707, .685), (-.207, 1.184, 1.195, .700, .696),
    ],
)

ALLOY = "#b9cec4"
FRAME = "#485654"
FIBRE = "#495650"
BROOM_X, BROOM_Z = .700, -1.894

# Folded hopper sheet. The narrow keel clears the lifting gear and the
# full-width middle belt carries a service door and the extractor shutters.
HOPPER = Profile([
    (-.041, .505, 1.063, 1.735), (.086, .678, .999, 1.949),
    (.255, .752, .922, 2.021), (.506, .777, .878, 2.026),
    (1.072, .787, .862, 1.991), (1.535, .781, .880, 1.938),
    (1.843, .761, .918, 1.876), (2.060, .719, .976, 1.807),
])
HALF_SECTION = ((0, 0), (.46, 0), (.66, .045), (.90, .178), (1, .325),
                (1, .795), (.969, .885), (.896, .963), (.745, 1), (0, 1))
SECTION = HALF_SECTION + tuple((-u, t) for u, t in reversed(HALF_SECTION[1:-1]))


def _hopper_point(z, u, t):
    width, low, high = HOPPER(z)
    rake = .105 * (t - .5) * smooth(1.535, HOPPER.z[-1], z)
    return u * width, lerp(low, high, t), z + rake


def _hopper(g):
    old = None
    for z in divisions(HOPPER.z, .16):
        row = [_hopper_point(z, u, t) for u, t in SECTION]
        if old:
            for j, (u, t) in enumerate(SECTION):
                k = (j + 1) % len(row)
                v, s = SECTION[k]
                mat = "paint" if min(t, s) >= .885 else ALLOY
                g.quad(mat, old[j], old[k], row[k], row[j], (u + v, t + s - 1, 0))
        else:
            center = _hopper_point(z, 0, .50)
            for a, b in zip(row, row[1:] + row[:1]):
                g.tri(FRAME, center, a, b, (0, 0, -1))
        old = row

    z = HOPPER.z[-1]
    width, low, high = HOPPER(z)

    def tail(x, y, gap=0):
        px, py, pz = _hopper_point(z, x / width, (y - low) / (high - low))
        return px, py, pz + gap

    # Rolled discharge opening, dust seal and hinged rear door.
    for scale, gap, mat in ((.979, .014, FRAME), (.956, .023, "rubber"), (.933, .041, ALLOY)):
        row = [tail(u * scale * width, lerp(low, high, .5 + (t - .5) * scale), gap)
               for u, t in SECTION]
        for j in range(len(row)):
            k = (j + 1) % len(row)
            g.quad(mat, old[j], old[k], row[k], row[j], (0, 0, 1))
        old = row
    center = tail(0, .5 * (low + high), .041)
    for a, b in zip(old, old[1:] + old[:1]):
        g.tri(ALLOY, center, a, b, (0, 0, 1))

    def roof(z, x, gap=0):
        _, y, pz = _hopper_point(z, 0, 1)
        return x, y + gap, pz

    lid = [(.340, -.376), (.445, -.462), (1.356, -.462), (1.472, -.352),
           (1.472, .352), (1.356, .462), (.445, .462), (.340, .376)]
    patch(g, "#83b4a9", lid, roof, .009, (0, 1, 0), max_step=.23)
    stripe(g, FRAME, lid, .015, roof, .012, (0, 1, 0), closed=True)
    for z_latch in (.491, 1.310):
        a = roof(z_latch, -.088, .011)
        b = roof(z_latch, .088, .011)
        a_top = roof(z_latch, -.070, .042)
        b_top = roof(z_latch, .070, .042)
        for p, q in ((a, a_top), (a_top, b_top), (b_top, b)):
            g.beam("metal", p, q, .011)
    for y in (1.168, 1.365):
        stripe(g, "accent", [(-.527, y), (0, y + .202), (.527, y)], .083,
               tail, .044, (0, 0, 1))
    for side in (-1, 1):
        x = side * .362
        upper = tail(x, 1.774, .002)
        lower = tail(x, 1.678, .044)
        g.beam(FRAME, upper, lower, .028)
        _, y, pz = tail(x, 1.764, .032)
        g.cylinder("metal", (x - .069, y, pz), (x + .069, y, pz), .028, 10)
        a = tail(side * .570, 1.202, .045)
        b = tail(side * .531, 1.097, .027)
        g.beam(FRAME, a, b, .021)


def _service_panel(g, side):
    normal = (side, 0, 0)

    def face(z, t, gap=0):
        x, y, pos_z = _hopper_point(z, side, t)
        return x + side * gap, y, pos_z

    door = [(.167, .405), (.180, .598), (.289, .756), (.856, .756),
            (.959, .679), (.916, .407), (.798, .355), (.255, .355)]
    patch(g, "paint", door, face, .010, normal, max_step=.18)
    stripe(g, FRAME, door, .013, face, .012, normal, closed=True)
    stripe(g, "accent", [(.226, .466), (.373, .630), (.858, .630)],
           .062, face, .016, normal)
    for start in (.34, .70):
        g.beam("metal", face(start, .750, .018), face(start + .090, .750, .018), .012)
    g.beam("dark", face(.730, .407, .018), face(.811, .407, .018), .014)

    vent = [(1.025, .387), (1.026, .662), (1.121, .739), (1.693, .739),
            (1.774, .652), (1.739, .420), (1.649, .369), (1.078, .369)]
    patch(g, FRAME, vent, face, .007, normal)
    stripe(g, "metal", vent, .014, face, .014, normal, closed=True)
    for i in range(5):
        t = .426 + .059 * i
        front = 1.067 + .010 * max(0, i - 2)
        rear = 1.689 + .013 * min(i, 3)
        for a, b in ((front, 1.37), (1.37, rear)):
            g.quad(ALLOY, face(a, t + .024, .012), face(b, t + .024, .012),
                   face(b, t, .040), face(a, t, .040), (side, 1, 0))
            g.quad("dark", face(a, t, .040), face(b, t, .040),
                   face(b, t - .010, .025), face(a, t - .010, .025), (side, -1, 0))


def _chassis(g):
    for side in (-1, 1):
        x = side * .521
        g.box(FRAME, (x, .791, .895), (.092, .143, 2.077), bevel=.015)
        # Tipping cylinder at the front of the hopper, pivot bush at the rear.
        ram = (side * .546, .820, .904)
        joint = (side * .550, .967, .465)
        eye = (side * .552, 1.053, .208)
        g.cylinder("dark", ram, joint, .048, 10)
        g.cylinder("chrome", joint, eye, .025, 10)
        g.cylinder("metal", (side * .509, eye[1], eye[2]),
                   (side * .586, eye[1], eye[2]), .042, 10)
        g.beam(FRAME, (x, .817, 1.702), (side * .530, .978, 1.849), .052)
        g.cylinder("dark", (side * .495, .970, 1.849),
                   (side * .636, .970, 1.849), .069, 12)
        # One perforated tread at the trailing edge of the cab door.
        g.box(FRAME, (side * .737, .396, -.390), (.201, .055, .239), bevel=.011)
        for dz in (-.078, -.025, .028, .081):
            g.box("metal", (side * .778, .425, -.390 + dz), (.105, .008, .016))
        stripe(g, "accent", [(-1.485, .851), (-1.363, .871), (-.490, .903),
                             (-.342, .932)], .046, side_surface(g, side), .008, (side, 0, 0))
    for z in (.22, 1.77):
        g.box(FRAME, (0, .798, z), (1.061, .104, .082), bevel=.010)


def _pickup(g):
    # A flared suction mouth sits behind the brushes. Its forward opening has
    # a raised steel lip and two rubber curtains just above the road surface.
    left = [(-.336, .078, -1.819), (-.395, .217, -1.810), (-.288, .285, -1.555),
            (-.182, .283, -1.343), (-.175, .119, -1.343)]
    right = [(-x, y, z) for x, y, z in left]
    for i, mat, normal in ((1, FRAME, (0, 1, -.4)), (2, FRAME, (0, 1, 0)),
                           (3, "rubber", (0, 0, 1)), (4, "rubber", (0, -1, 0))):
        j = (i + 1) % len(left)
        g.quad(mat, left[i], right[i], right[j], left[j], normal)
    for row, side in ((left, -1), (right, 1)):
        for j in range(1, len(row) - 1):
            g.tri(FRAME, row[0], row[j], row[j + 1], (side, 0, 0))
        g.beam("rubber", row[0], row[1], .016)
    g.quad("dark", (-.325, .095, -1.753), (.325, .095, -1.753),
           (.351, .210, -1.753), (-.351, .210, -1.753), (0, 0, -1))
    g.beam("metal", left[1], right[1], .016)
    for a, b in ((-.335, -.007), (.007, .335)):
        g.quad("rubber", (a, .113, -1.811), (b, .113, -1.811),
               (b * .97, .056, -1.803), (a * .97, .056, -1.803), (0, 0, -1))
    g.cylinder("rubber", (0, .219, -1.40), (0, .335, -.735), .137, 12)


def _broom(g, side):
    x, z = side * BROOM_X, BROOM_Z

    def radial(radius, angle, height):
        dx = radius * cos(angle)
        return x + dx, height - side * .033 * dx, z + radius * sin(angle)

    # A shallow stamped carrier leans outboard. The inner skirt supplies the
    # dark core while separate, swept tufts break the outline at the road.
    layers = ((.305, .038), (.179, .150), (.222, .148), (.231, .171),
              (.188, .194), (.061, .213), (0, .213))
    skins = ("rubber", "dark", FRAME, "accent", "accent", "dark")
    for i in range(32):
        a, b = tau * i / 32, tau * (i + 1) / 32
        outward = (cos((a + b) / 2), 0, sin((a + b) / 2))
        for (r, y), (s, h), mat in zip(layers, layers[1:], skins):
            normal = (outward[0] * (h - y), r - s, outward[2] * (h - y))
            g.quad(mat, radial(r, a, y), radial(r, b, y), radial(s, b, h),
                   radial(s, a, h), normal)
        root = (a + b) / 2
        tip = root + side * .122
        reach = .381 if i % 3 else .390
        rings = [
            [radial(.216, root - .063, .153), radial(.216, root + .063, .153),
             radial(.179, root + .067, .147), radial(.179, root - .067, .147)],
            [radial(reach, tip - .073, .021), radial(reach, tip + .070, .021),
             radial(reach - .033, tip + .064, .023), radial(reach - .033, tip - .065, .023)],
        ]
        upper, lower = rings
        for j, direction in enumerate((outward, (-sin(root), 0, cos(root)),
                                       (-outward[0], 0, -outward[2]),
                                       (sin(root), 0, -cos(root)))):
            k = (j + 1) % 4
            mat = FIBRE if j == 0 and i % 3 else "rubber"
            g.quad(mat, upper[j], upper[k], lower[k], lower[j], direction)
        g.quad(FIBRE, *lower, (0, -1, 0))

    g.cylinder("dark", (x, .206, z), (x, .288, z), .076, 12)
    g.cylinder(FRAME, (x, .277, z), (x, .352, z), .057, 10)
    # Two links, pivot pins and a hydraulic ram attach each independent head
    # to the front crossmember. The supply hose follows the moving links.
    anchor = (side * .230, .421, -1.585)
    elbow = (side * .477, .349, -1.789)
    spindle = (x, .339, z)
    g.beam(FRAME, anchor, elbow, .047)
    g.beam("accent", elbow, spindle, .041)
    for px, py, pz in (anchor, elbow, spindle):
        g.cylinder("metal", (px, py - .042, pz), (px, py + .045, pz), .036, 10)
    sleeve = (side * .317, .524, -1.582)
    gland = (side * .474, .440, -1.739)
    g.cylinder("dark", sleeve, gland, .034, 10)
    g.cylinder("chrome", gland, (side * .597, .371, -1.856), .021, 10)
    hose = ((side * .407, .479, -1.593), (side * .449, .464, -1.723),
            (side * .558, .371, -1.769), (side * .675, .295, -1.862))
    for a, b in zip(hose, hose[1:]):
        g.beam("rubber", a, b, .013)


def _lighting(g):
    front = [(-.121, -.094), (-.145, .053), (-.094, .117), (.084, .124),
             (.143, .075), (.128, -.088), (.082, -.128), (-.072, -.129)]
    rear = [(-.118, -.063), (-.104, .076), (.096, .082), (.124, .051),
            (.112, -.070), (-.071, -.080)]
    for side in (-1, 1):
        end_inset(g, -1, side, .465, .744, front,
                  [(.95, .96, .031, FRAME), (.88, .86, .034, "rubber")], "dark")
        end_inset(g, -1, side, .465, .775, ellipse(.086, .077, 18),
                  [(.95, .92, .048, "metal"), (.79, .78, .050, "#b0c9c7")],
                  "lamp", base_gap=.034)
        stripe(g, "amber", [(.396, .675), (.509, .682), (.545, .700)],
               .024, end_surface(g, -1, side), .043, (0, 0, -1))
        end_inset(g, 1, side, .497, .533, rear,
                  [(.96, .96, .030, "rubber"), (.87, .78, .036, FRAME)], "dark")
        face = end_surface(g, 1, side)
        stripe(g, "brake", [(.410, .556), (.561, .560), (.579, .547)],
               .040, face, .043, (0, 0, 1))
        stripe(g, "amber", [(.507, .510), (.572, .514)], .026, face, .043, (0, 0, 1))
        stripe(g, "reverse_lens", [(.415, .510), (.472, .510)], .026, face, .043, (0, 0, 1))

    # A bolted rubber foot and ribbed amber lens follow the crown of the cab.
    x, y, z = g.cabin_top(-.655, 0)
    rings = ((.106, -.001), (.107, .026), (.093, .045), (.090, .056),
             (.088, .122), (.079, .145), (.062, .159), (0, .164))
    colors = ("rubber", FRAME, "#df8225", "amber", "#e79a3f", "amber", "amber")
    for i in range(16):
        a, b = tau * i / 16, tau * (i + 1) / 16
        for (r, h), (s, k), mat in zip(rings, rings[1:], colors):
            g.quad(mat, (x + r * cos(a), y + h, z + r * sin(a)),
                   (x + r * cos(b), y + h, z + r * sin(b)),
                   (x + s * cos(b), y + k, z + s * sin(b)),
                   (x + s * cos(a), y + k, z + s * sin(a)), (cos(a), .5, sin(a)))


def detail(g):
    _chassis(g)
    _pickup(g)
    _hopper(g)
    for side in (-1, 1):
        _service_panel(g, side)
        _broom(g, side)
    _lighting(g)
    g.beam("dark", (-.347, 1.035, -1.293), (-.347, 1.168, -1.258), .039)
    g.cylinder("rubber", (.042, 1.025, -.740), (.042, 1.059, -.740), .031, 10)
    g.beam("metal", (.042, 1.054, -.740), (.055, 1.156, -.778), .012)
    g.ellipsoid("accent", (.055, 1.162, -.779), (.025, .030, .021), 8, 4)
