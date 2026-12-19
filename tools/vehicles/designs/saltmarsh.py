"""Saltmarsh Trail. A raised long-roof estate with a pressed alloy sump guard."""
from math import cos, exp, pi, sin, sqrt

from coachwork import end_inset, end_surface, side_surface, stripe
from geometry import Profile, add, cross, lerp, mul, samples, sub, unit


SPEC = dict(
    external_fenders=True,
    id="saltmarsh", name="Saltmarsh Trail", category="wagon",
    length=4.95, width=1.99, height=1.786, radius=.373, tire=.238,
    axles=(-1.475, 1.435), track=1.657, clearance=.285, arch_radius=.430,
    paint="#c56332", accent="#a2a99d", trim="#716958",
    rim=(10, .616, "steel"), rim_color="#797e73", arch_material="rubber",
    seats=(-.205, .752), doors=(-.934, .217, 1.174), pillars=(.217, 1.174),
    pillar_halfwidth=.040, windshield_end=-.461, rear_glass_start=1.879,
    side_glass_end=1.921, plate_text="SLT728", front_plate_y=.632, rear_plate_y=.780,
    bonnet=(
        ((-2.389, 0, .380, 0), (-2.261, 0, .454, .016), (-2.028, 0, .528, .030),
         (-1.782, 0, .590, .036), (-1.526, 0, .619, .040), (-1.272, 0, .649, .027),
         (-1.218, 0, .653, 0)),
        ((0, .44), (.56, .30), (.77, .44), (.85, 1), (.90, .94), (.96, .18), (1, 0)),
    ),
    body=[
        (-2.425, .858, .874, .871), (-2.288, .897, .951, .907),
        (-1.909, .923, .985, .933), (-1.475, .937, 1.005, .976),
        (-1.138, .916, .996, 1.008), (-.805, .907, .981, .998),
        (-.290, .903, .969, .991), (.331, .904, .978, .987),
        (.896, .919, 1.002, 1.015), (1.435, .936, 1.032, 1.031),
        (1.906, .932, 1.029, 1.030), (2.239, .907, 1.013, 1.017),
        (2.424, .858, .984, .992),
    ],
    cabin=[
        (-1.141, 1.005, 1.015, .795, .791), (-.962, .994, 1.185, .814, .775),
        (-.702, .984, 1.431, .828, .732), (-.461, .978, 1.559, .836, .714),
        (-.239, .977, 1.598, .837, .716), (.183, .987, 1.616, .840, .721),
        (.819, 1.002, 1.622, .848, .730), (1.323, 1.017, 1.620, .855, .738),
        (1.643, 1.033, 1.612, .853, .739), (1.879, 1.050, 1.594, .844, .728),
        (2.010, 1.053, 1.546, .835, .725), (2.153, 1.035, 1.360, .812, .743),
        (2.263, 1.013, 1.108, .784, .762), (2.283, 1.008, 1.019, .770, .766),
    ],
)

CAPPING = "#414947"
TRAY = "#4b5450"


def flank(z, t):
    shoulder = .756 + .039 * cos((z + 1.2) * 2.10)
    swage = .021 * exp(-((t - shoulder) / .084) ** 2)
    hollow = .038 * exp(-((t - .47) / .235) ** 2 - ((z + .06) / 1.28) ** 4)
    cheeks = sum(.017 * exp(-((z - axle) / .44) ** 2 - ((t - .68) / .28) ** 2)
                 for axle in SPEC["axles"])
    return swage + cheeks - hollow


def _bumpers(g, end):
    nose = end < 0
    z = g.front if nose else g.rear
    axle = SPEC["axles"][0 if nose else 1]

    def heights(edge):
        return g.sill + .004 + .014 * edge ** 4, (.535 if nose else .563) + .069 * edge ** 3

    def face(u, t):
        y = lerp(*heights(abs(u)), t)
        crown = sin(pi * t)
        w = g.side_point(z, y)[0] + (.003 + .023 * crown) * abs(u) ** 5
        depth = (.004 + .041 * crown + .015 * (1 - t)) * (1 - .66 * abs(u) ** 4)
        return g.end_point(end, u * w, y, depth)

    def corner(s, t, side):
        y = lerp(*heights(1), t)
        y += (.036 * t - .010 * (1 - t)) * s
        radius = g.arch + .077
        reach = sqrt(radius ** 2 - max(0, y - SPEC["radius"]) ** 2)
        zz = lerp(z, axle + end * reach, s)
        x, y, zz = g.side_point(zz, y, side, .003 + .023 * sin(pi * t))
        end_z = face(side, t)[2] - g.side_point(z, lerp(*heights(1), t), side)[2]
        return x, y, zz + end_z * (1 - s) ** 3

    levels = (0, .13, .32, .72, .94, 1)
    materials = ("rubber", CAPPING, CAPPING, CAPPING, "rubber")
    for a, b in zip(samples(-1, 1, .10), samples(-1, 1, .10)[1:]):
        for i, (low, high) in enumerate(zip(levels, levels[1:])):
            g.quad(materials[i], face(a, low), face(b, low), face(b, high), face(a, high),
                   (0, 0, end))
    for side in (-1, 1):
        for a, b in zip((0, .22, .45, .73), (.22, .45, .73, 1)):
            for i, (low, high) in enumerate(zip(levels, levels[1:])):
                g.quad(materials[i], corner(a, low, side), corner(b, low, side),
                       corner(b, high, side), corner(a, high, side), (side, 0, end * .12))
        # Moulded anti-scuff ribs stand proud of each wrapping bumper corner.
        for s in (.18, .37, .56, .75):
            a, b = corner(s, .27, side), corner(s + .055, .65, side)
            g.beam("rubber", a, b, .009)


def _arch(g, axle, side):
    radius = SPEC["radius"]
    inner = g.arch - .003
    leg = radius - g.sill
    tread = (g.track + SPEC["tire"]) * .5
    # Radial position across the moulding, then lateral rise from the wing to
    # its broad face. The first point turns back behind the steel wheel lip.
    section = ((.076, 0), (0, .51), (.039, .86), (.15, .983), (.44, 1),
               (.725, .89), (.937, .35), (1, 0))
    materials = ("rubber", "rubber", CAPPING, CAPPING, CAPPING, CAPPING, "rubber")

    def ring(angle, drop):
        dz, dy = -cos(angle), sin(angle)
        width = .092 + .0035 * sin(2 * angle) ** 2 - .005 * dy ** 6
        heel = drop / leg
        hub_y = radius - drop
        mid = inner + .44 * width
        wing = g.side_point(axle + mid * dz, hub_y + mid * dy, side)[0] * side
        # A separate pressed face spans the swage in the door skin. Its feet
        # tuck in alongside the rocker as they pass below the wheel centre.
        face = lerp(tread + .011 + .035 * dy ** 2 - .045 * heel ** 2, wing + .046, .24)
        row = []
        for u, rise in section:
            r = inner + u * width
            y = hub_y + r * dy + heel ** 2 * (.003 + .010 * u)
            x, _, z = g.side_point(axle + r * dz, y, side)
            seat = side * x - (.016 if u < .10 else .006)
            row.append((side * lerp(seat, face, rise), y, z))
        return row

    drops = (leg, .60 * leg, .25 * leg)
    rows = ([ring(0, d) for d in drops] + [ring(a, 0) for a in samples(0, pi, pi / 24)] +
            [ring(pi, d) for d in reversed(drops)])
    normals = []
    for i, row in enumerate(rows):
        before, after = rows[max(0, i - 1)], rows[min(i + 1, len(rows) - 1)]
        steps = [unit(sub(b, a)) for a, b in zip(row, row[1:])]
        row_normals = []
        for j in range(len(row)):
            across = add(steps[max(0, j - 1)], steps[min(j, len(steps) - 1)])
            row_normals.append(mul(unit(cross(across, sub(after[j], before[j]))), side))
        normals.append(row_normals)
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j, mat in enumerate(materials):
            ns = (normals[i][j], normals[i + 1][j], normals[i + 1][j + 1], normals[i][j + 1])
            g.quad(mat, a[j], b[j], b[j + 1], a[j + 1], add(ns[0], ns[2]), ns)
    for edge in (rows[0], rows[-1]):
        for j in range(1, len(edge) - 1):
            g.tri("rubber", edge[0], edge[j], edge[j + 1], (0, -1, 0))
    for index in (4, 9, 15, 20):
        i = len(drops) + index
        p, n = rows[i][4], normals[i][4]
        g.cylinder("dark", add(p, mul(n, -.002)), add(p, mul(n, .0045)), .011, 6)


def _rocker(g, side):
    front, rear = SPEC["axles"]
    sections = ((.290, .003), (.310, .031), (.356, .045), (.373, .021),
                (.461, .016), (.477, .003))
    old = None
    for s in samples(0, 1, .075):
        rows = []
        for y, depth in sections:
            y += .042 * abs(2 * s - 1) ** 3
            limit = sqrt((g.arch + .071) ** 2 - max(0, y - SPEC["radius"]) ** 2)
            rows.append(g.side_point(lerp(front + limit, rear - limit, s), y, side, depth))
        if old:
            for i, mat in enumerate(("rubber", CAPPING, "dark", CAPPING, "rubber")):
                g.quad(mat, old[i], rows[i], rows[i + 1], old[i + 1], (side, 0, 0))
        old = rows


def _front(g):
    grille = [(-.353, -.029), (-.315, .049), (-.104, .055), (0, .063),
              (.104, .055), (.315, .049), (.353, -.029), (.293, -.061), (-.293, -.061)]
    end_inset(g, -1, 1, 0, .789, grille,
              [(.981, .96, .029, "paint"), (.947, .81, .034, CAPPING),
               (.926, .73, .010, "dark")], "rubber")
    face = end_surface(g, -1)
    for y, extent in ((.762, .291), (.791, .308), (.820, .278)):
        stripe(g, TRAY, [(-extent, y), (-.085, y), (0, y + .005), (.085, y), (extent, y)],
               .010, face, .023, (0, 0, -1))

    housing = [(-.215, -.041), (-.183, .040), (-.144, .078), (.103, .088),
               (.194, .071), (.228, .044), (.210, -.041), (.158, -.080), (-.143, -.076)]
    cartridge = [(-.062, -.022), (-.050, .034), (.039, .035), (.064, .018),
                 (.056, -.025), (.040, -.035), (-.045, -.035)]
    for side in (-1, 1):
        face = end_surface(g, -1, side)
        end_inset(g, -1, side, .584, .765, housing,
                  [(.994, .96, .043, "rubber"), (.950, .87, .053, CAPPING),
                   (.908, .75, .018, "dark")], "#344547")
        for x in (.504, .653):
            end_inset(g, -1, side, x, .758, cartridge,
                      [(.96, .93, .032, "metal"), (.79, .71, .039, "#83989a")],
                      "lamp", base_gap=.020)
            stripe(g, "#c2cdbe", [(x - .041, .755), (x + .042, .755)],
                   .006, face, .041, (0, 0, -1))
        stripe(g, "lamp", [(.410, .752), (.431, .793), (.453, .807),
                           (.687, .817), (.726, .813)], .013, face, .036, (0, 0, -1))
        stripe(g, "amber", [(.756, .800), (.777, .785), (.764, .746)],
               .017, face, .032, (0, 0, -1))
        fog = [(-.092, -.034), (-.081, .042), (.055, .048), (.089, .030),
               (.085, -.029), (.054, -.046), (-.054, -.047)]
        end_inset(g, -1, side, .689, .435, fog,
                  [(.97, .94, .071, "rubber"), (.78, .68, .055, "dark")],
                  "#504c36", base_gap=.040)
        stripe(g, "amber", [(.643, .428), (.714, .432), (.736, .443)],
               .021, face, .060, (0, 0, -1))


def _guard(g):
    # The leading fold bolts into the bumper. The pan turns under the engine
    # between the wheels, with two vent slots and three pressed stiffeners.
    stations = [(-.023, .468, .479, 0, 0), (-.058, .494, .458, .03, .14),
                (-.064, .478, .406, .12, .87), (-.060, .457, .345, .35, 1),
                (-.037, .454, .292, .61, 1), (.045, .458, .264, .92, 1),
                (.221, .491, .260, 1, 1), (1.057, .451, .261, 1, 1),
                (1.389, .418, .271, 1, .52), (1.470, .368, .286, 1, 0)]
    section = [(-1, 0), (-.76, 0), (-.67, 1), (-.58, 1), (-.48, 0), (-.26, 0),
               (-.16, 0), (-.10, 1), (.10, 1), (.16, 0), (.26, 0), (.48, 0),
               (.58, 1), (.67, 1), (.76, 0), (1, 0)]
    rows = []
    for dz, width, height, down, relief in stations:
        row = []
        for u, rib in section:
            x = u * width
            y = height + .022 * abs(u) ** 5 - .014 * down * relief * rib
            nose = g.end_point(-1, x, y)[2] - g.front
            z = g.front + dz + (1 - down) * (nose - .014 * relief * rib)
            row.append((x, y, z))
        rows.append(row)
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(section) - 1):
            corners = [a[j], a[j + 1], b[j + 1], b[j]]
            if i == 2 and .27 < abs((section[j][0] + section[j + 1][0]) / 2) < .47:
                back = [(x, y + .002, z + .018) for x, y, z in corners]
                for k, point in enumerate(corners):
                    n = (k + 1) % 4
                    g.quad("dark", point, corners[n], back[n], back[k], (0, -.4, -1))
                g.quad("rubber", *back, (0, -.2, -1))
            else:
                g.quad("accent", *corners, (0, -1, -1))
        for j, side in ((0, -1), (-1, 1)):
            p, q = a[j], b[j]
            g.quad("metal", p, q, (q[0], q[1] + .009, q[2] + .005),
                   (p[0], p[1] + .009, p[2] + .005), (side, 0, 0))
    for j in (1, -2):
        x, y, z = rows[1][j]
        g.cylinder("dark", (x, y, z + .002), (x, y + .001, z - .007), .012, 6)


def _tail(g):
    optic = [(-.265, .053), (-.259, .108), (-.220, .121), (.071, .122),
             (.112, .094), (.110, -.106), (.082, -.157), (.024, -.157),
             (.006, .001), (-.222, .029)]
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        end_inset(g, 1, side, .715, .829, optic,
                  [(.989, .985, .032, "rubber"), (.945, .934, .041, "#743533"),
                   (.904, .895, .021, "dark")], "#682c31")
        stripe(g, "brake", [(.490, .920), (.750, .925), (.794, .904), (.792, .763),
                            (.777, .710)], .021, face, .036, (0, 0, 1))
        stripe(g, "amber", [(.663, .883), (.746, .885), (.765, .875)],
               .015, face, .033, (0, 0, 1))
        stripe(g, "reverse_lens", [(.510, .891), (.591, .885)], .014, face, .033, (0, 0, 1))
        stripe(g, "brake", [(2.178, .937), (2.259, .930), (2.362, .918)],
               .021, side_surface(g, side), .010, (side, 0, 0))
        stripe(g, "dark", [(side * .628, .841), (side * .627, .707), (side * .574, .631),
                           (side * .458, .608), (0, .605)], .007, end_surface(g, 1), .004,
               (0, 0, 1))
    handle = [(-.130, -.013), (-.108, .025), (.110, .025), (.128, -.012),
              (.102, -.031), (-.096, -.031)]
    end_inset(g, 1, 1, 0, .914, handle,
              [(.971, .85, .022, "paint"), (.88, .61, .012, "rubber")], "dark")
    stripe(g, "metal", [(-.073, .917), (.073, .917)], .009, end_surface(g, 1), .023,
           (0, 0, 1))
    for a, b in ((-.28, -.14), (-.14, 0), (0, .14), (.14, .28)):
        g.quad("brake", g.cabin_top(1.951, a, .007), g.cabin_top(1.951, b, .007),
               g.cabin_top(1.979, b, .007), g.cabin_top(1.979, a, .007), (0, 1, 1))
    g.beam("dark", g.cabin_top(2.241, .14, .015), g.cabin_top(2.194, -.14, .014), .008)
    g.beam("rubber", g.cabin_top(2.186, -.51, .015), g.cabin_top(2.196, .14, .015), .008)
    g.loft("leather", [(1.025, .710, .942, .964), (1.115, .774, .948, .969),
                       (1.876, .782, .946, .963), (2.199, .717, .928, .947)])
    g.box("dark", (0, .953, 2.145), (.117, .011, .031), bevel=.004)


def _roof_tray(g):
    for z in (-.196, 1.460):
        for side in (-1, 1):
            foot = [g.cabin_top(z + dz, side * u, -.002) for u, dz in
                    ((.765, -.089), (.885, -.089), (.885, .089), (.765, .089))]
            head = [(side * x, 1.661, z + dz) for x, dz in
                    ((.574, -.044), (.620, -.044), (.620, .044), (.574, .044))]
            for j, normal in enumerate(((0, 0, -1), (side, 0, 0), (0, 0, 1), (-side, 0, 0))):
                k = (j + 1) % 4
                g.quad("rubber", foot[j], foot[k], head[k], head[j], normal)
        g.box(TRAY, (0, 1.665, z), (1.296, .023, .084), bevel=.006)
    for x in (-.50, -.30, -.10, .10, .30, .50):
        g.box(TRAY, (x, 1.686, .641), (.113, .021, 2.168 - .080 * abs(x)), bevel=.005)

    stations = [(-.474, .537, 1.679, 1.714), (-.326, .616, 1.676, 1.757),
                (-.202, .649, 1.674, 1.786), (.216, .649, 1.674, 1.786),
                (.733, .649, 1.674, 1.786), (1.234, .649, 1.674, 1.786),
                (1.477, .649, 1.674, 1.786), (1.627, .626, 1.676, 1.770),
                (1.746, .559, 1.680, 1.731)]
    rail = Profile(stations)
    for side in (-1, 1):
        def wall(z, t, inside=False):
            w, low, high = rail(z)
            return side * (w - (.022 if inside else 0)), lerp(low, high, t), z

        for i, (a, b) in enumerate(zip(rail.z, rail.z[1:])):
            outside = ((a, 0), (b, 0), (b, 1), (a, 1))
            front = [wall(*p) for p in outside]
            back = [wall(*p, True) for p in outside]
            if 1 < i < 6:
                aperture = ((a + .034, .30), (b - .034, .30),
                            (b - .059, .77), (a + .059, .77))
                lip = [wall(*p) for p in aperture]
                inside = [wall(*p, True) for p in aperture]
                for j, normal in enumerate(((0, 1, 0), (0, 0, -1), (0, -1, 0), (0, 0, 1))):
                    k = (j + 1) % 4
                    g.quad(TRAY, front[j], front[k], lip[k], lip[j], (side, 0, 0))
                    g.quad(TRAY, back[j], back[k], inside[k], inside[j], (-side, 0, 0))
                    g.quad("dark", lip[j], lip[k], inside[k], inside[j], normal)
            else:
                g.quad(TRAY, *front, (side, 0, 0))
                g.quad(TRAY, *back, (-side, 0, 0))
            g.quad("dark", front[0], front[1], back[1], back[0], (0, -1, 0))
            g.quad("accent", front[2], front[3], back[3], back[2], (0, 1, 0))
            if i == 0:
                g.quad(TRAY, front[3], front[0], back[0], back[3], (0, 0, -1))
            if b == rail.z[-1]:
                g.quad(TRAY, front[1], front[2], back[2], back[1], (0, 0, 1))
    old = None
    for u in (-1, -.76, -.39, 0, .39, .76, 1):
        bow = .028 * (1 - u * u)
        row = [(u * .537, 1.684, -.464 - bow), (u * .616, 1.750, -.325 - bow),
               (u * .616, 1.740, -.322 - bow)]
        if old:
            g.quad(TRAY, old[0], row[0], row[1], old[1], (0, 1, -1))
            g.quad("dark", old[1], row[1], row[2], old[2], (0, 1, 1))
            g.quad(TRAY, old[2], row[2], row[0], old[0], (0, -1, 1))
        old = row
    for y in (1.686, 1.719):
        g.beam(TRAY, (-.554, y, 1.735), (.554, y, 1.735), .009)


def detail(g):
    _bumpers(g, -1)
    _bumpers(g, 1)
    for side in (-1, 1):
        for axle in SPEC["axles"]:
            _arch(g, axle, side)
        _rocker(g, side)
    _front(g)
    _guard(g)
    _tail(g)
    _roof_tray(g)
