"""A former net-mending shed adapted for cycle sales and repair."""

from math import cos, radians, sin, tau


TITLE = "Веломастерская Seafoam"
CATEGORY = "Магазин"


def build(m):
    brick = m.mat("Straw flecked kiln brick", "#b98165", .86, finish="brick")
    chalk = m.mat("Limewash over masonry", "#ddd2b8", .86, finish="brick")
    plaster = m.mat("Mint distemper", "#aad0ba", .83, finish="plaster")
    slab = m.mat("Buff aggregate", "#b7ad99", .86, finish="concrete")
    floor = m.mat("Workshop concrete", "#9d9e91", .81, finish="concrete")
    timber = m.mat("Waxed ash", "#cc9e66", .62, finish="wood")
    steel = m.mat("Deep marine steelwork", "#30494b", .50, .26)
    enamel = m.mat("Seafoam enamel", "#4d9d90", .43, .16)
    cream = m.mat("Buttermilk enamel", "#f0d9ab", .54, .08)
    orange = m.mat("Vermilion enamel", "#d75c3d", .39, .13)
    ochre = m.mat("Saffron enamel", "#e7ae4c", .41, .15)
    alloy = m.mat("Brushed aluminium", "#afbec0", .36, .55)
    zinc = m.mat("Patinated roof sheets", "#687d7e", .62, .32)
    lite = m.mat("Northlight glass", "#9dc4bd", .27, .21, emission=.065)
    shade = m.mat("Blue wire glass", "#749ca1", .30, .19)
    glass = m.mat("Clear plate glass", "#bbdede", .12, .04, alpha=.12)
    rubber = m.mat("Tyres and grips", "#303437", .83)
    leather = m.mat("Honey leather", "#a46d47", .68)
    lamp = m.mat("Opal task light", "#ffe4ab", .35, emission=.55)

    def wall(mat, a, b, low, high, z, depth):
        m.box(mat, ((a + b) / 2, (low + high) / 2, z), (b - a, high - low, depth))

    def side(mat, x, a, b, low, high, depth):
        m.box(mat, (x, (low + high) / 2, (a + b) / 2), (depth, high - low, b - a))

    def pane(mat, a, b, low, high, z):
        m.quad(mat, (a, low, z), (a, high, z), (b, high, z), (b, low, z))

    # The historic service opening, sheltered entrance and glass showroom share a lintel.
    front, back = -4.00, 3.94
    apron = [(-6.64, -4.71), (-6.35, -4.93), (6.36, -4.93), (6.65, -4.68),
             (6.65, -3.94), (-6.64, -3.94)]
    m.prism(slab, apron, .005, .103)
    m.box(floor, (0, .068, 0), (13.22, .136, 8.16))
    for x in (-5.85, -1.69, 2.27, 5.85):
        m.box(zinc, (x, .104, -4.50), (.013, .004, .83))
    for a, b in ((-6.55, -6.04), (-1.97, -1.45), (6.16, 6.55)):
        wall(brick, a, b, .136, 3.68, front + .17, .34)
        wall(enamel, a - .019, b + .019, .137, .50, front + .16, .40)
        wall(slab, a - .027, b + .027, .50, .56, front + .16, .41)

    # Plate glass wraps the east corner. The door occupies its own recessed landing.
    wall(enamel, .06, 6.17, .136, .416, front + .17, .31)
    wall(cream, .035, 6.19, .416, .485, front + .12, .38)
    for a, b in ((.09, 2.94), (3.02, 6.15)):
        pane(glass, a, b, .49, 2.89, front + .19)
    for x in (.068, 2.98, 6.154):
        m.box(steel, (x, 1.69, front + .145), (.075, 2.405, .17))
    for y in (.502, 2.77):
        m.box(enamel, (3.105, y, front + .15), (6.17, .055, .15))
    for x in (-1.41, .032):
        m.box(enamel, (x, 1.49, front + .32), (.097, 2.70, .62))
    entry = front + .56
    for x in (-1.333, -.167):
        m.box(enamel, (x, 1.31, entry), (.095, 2.34, .12))
    wall(enamel, -1.38, -.12, .148, .385, entry, .12)
    wall(cream, -1.38, -.12, 2.38, 2.49, entry, .12)
    pane(glass, -1.285, -.215, .38, 2.38, entry + .012)
    pane(lite, -1.35, -.074, 2.49, 2.86, entry + .012)
    m.box(alloy, (-.269, 1.16, entry - .095), (.032, .37, .075))
    m.box(steel, (-.71, .149, entry - .14), (1.42, .025, .48))

    m.box(steel, (0, 3.015, front + .005), (13.13, .32, .109))
    for y in (2.845, 3.185):
        m.box(steel, (0, y, front + .019), (13.22, .065, .345))
    for x in (-6.30, -1.73, 2.22, 6.35):
        m.box(zinc, (x, 3.014, front - .074), (.31, .224, .05))
        for dx in (-.106, .106):
            for dy in (-.068, .068):
                m.box(steel, (x + dx, 3.012 + dy, front - .106), (.038, .038, .028))
    wall(chalk, -6.55, -1.45, 3.222, 3.69, front + .17, .34)
    wall(enamel, -1.45, 6.55, 3.222, 3.72, front + .135, .37)
    m.sign("SEAFOAM  CYCLES", (2.52, 3.477, front - .058), 5.85, .435, color="#fff1cd")
    m.sign("REPAIRS", (-4.065, 3.457, front - .013), 2.78, .315, color="#345959")
    # An actual rolled shutter with a short curtain and guides above a push-in threshold.
    drum_y, drum_z, radius = 2.99, front + .32, .284
    ends = [[(x, drum_y + radius * cos(tau * i / 20), drum_z + radius * sin(tau * i / 20))
             for i in range(20)] for x in (-6.04, -1.97)]
    for i in range(20):
        j = (i + 1) % 20
        m.quad(alloy if i % 4 else zinc, ends[0][i], ends[0][j], ends[1][j], ends[1][i])
        m.tri(zinc, (-6.04, drum_y, drum_z), ends[0][j], ends[0][i])
        m.tri(zinc, (-1.97, drum_y, drum_z), ends[1][i], ends[1][j])
    for x in (-5.996, -2.013):
        m.box(zinc, (x, 1.46, front + .057), (.083, 2.61, .114))
    for i in range(3):
        m.box(alloy, (-4.005, 2.588 + i * .104, front + .057), (3.95, .10, .061))
    m.box(steel, (-4.005, 2.530, front + .049), (4.01, .046, .078))
    for i in range(6):
        m.box(zinc, (-4.006, .142, -3.93 + i * .039), (3.84, .011, .018))

    # Both side elevations have real window pockets between the masonry piers.
    for x, bays in ((6.395, [(-3.64, -.83, .465, 2.81), (-.18, 2.92, 1.32, 2.74)]),
                    (-6.395, [(-2.39, -.36, 1.50, 2.77), (.48, 2.81, 1.50, 2.77)])):
        exterior = 1 if x > 0 else -1
        start = front + .33
        for a, b, lo, hi in bays:
            side(brick, x, start, a, .137, 3.69, .31)
            side(enamel if lo < .5 else chalk, x, a, b, .137, lo, .31)
            side(brick, x, a, b, hi, 3.69, .31)
            xx = x - exterior * .075
            if lo < .5:
                m.quad(glass, (xx, lo, a), (xx, hi, a), (xx, hi, b), (xx, lo, b))
            else:
                side(shade, xx, a, b, lo, hi, .042)
            pieces = 2 if lo < .5 else 3
            for k in range(pieces + 1):
                z = a + (b - a) * k / pieces
                m.box(steel, (xx + exterior * .040, (lo + hi) / 2, z), (.10, hi - lo, .062))
            for y in (lo, hi - .05) if lo < .5 else (lo, hi - .39, hi - .045):
                side(enamel, xx + exterior * .036, a, b, y, y + .05, .13)
            side(slab, x + exterior * .028, a - .04, b + .04, lo - .06, lo, .41)
            start = b
        side(brick, x, start, back - .14, .137, 3.69, .31)

    # A passage beside the bench leads to the inset yard door under a folded weather hood.
    wall(chalk, -6.55, -3.40, .137, 3.69, back - .14, .31)
    wall(brick, -1.98, 6.55, .137, 3.69, back - .14, .31)
    wall(brick, -3.40, -1.98, 2.55, 3.69, back - .14, .31)
    wall(steel, -3.39, -1.99, .138, 2.55, back - .24, .093)
    wall(enamel, -3.32, -2.06, .17, 2.48, back - .17, .072)
    wall(shade, -3.15, -2.23, 1.58, 2.25, back - .113, .043)
    for x in (-3.15, -2.69, -2.23):
        m.box(cream, (x, 1.918, back - .086), (.038, .704, .039))
    m.box(alloy, (-2.21, 1.12, back - .09), (.135, .036, .10))
    m.box(slab, (-2.70, .074, back + .22), (1.59, .148, .66))
    m.box(zinc, (-2.69, 2.68, back + .24), (1.91, .095, .70))
    for x in (-3.38, -2.00):
        m.beam(steel, (x, 2.35, back), (x, 2.64, back + .51), .055)
    m.box(enamel, (2.11, 1.87, back + .019), (3.71, 1.38, .073))
    for x in (.80, 2.11, 3.42):
        wall(shade, x - .58, x + .58, 1.26, 2.47, back + .066, .046)
        m.box(cream, (x, 2.06, back + .092), (1.16, .044, .044))
    for x in (-5.93, 5.92):
        m.cyl(zinc, (x, 1.90, back + .10), .065, 3.47, 12)
        for y in (.52, 2.37, 3.45):
            m.box(steel, (x, y, back + .087), (.181, .049, .18))

    # Offset sheds leave a flat shoulder above the shop and above the rear stores.
    spring = 3.70
    def northlight(left, right, near, far, peak):
        fall = (peak - spring) / (far - near)
        mid = (left + right) / 2
        m.beam(zinc, (mid, peak + .071 + .12 * fall, near - .12),
               (mid, spring + .071 - .12 * fall, far + .12), right - left + .28, .127)
        divisions = round((right - left) / .99)
        for i in range(divisions + 1):
            x = left + (right - left) * i / divisions
            m.beam(alloy, (x, peak + .157, near - .02), (x, spring + .157, far - .02), .041, .048)
            m.box(steel, (x, (spring + peak) / 2, near + .055), (.085, peak - spring, .145))
            if i < divisions:
                end = left + (right - left) * (i + 1) / divisions
                wall(shade if i in (0, divisions - 2) else lite, x + .039, end - .039,
                     spring + .051, peak - .053, near + .103, .049)
        for y, h in ((spring + .056, .112), (peak - .43, .050), (peak - .040, .080)):
            m.box(enamel, (mid, y, near + .032), (right - left + .13, h, .16))
        for x in (left, right):
            faces = [[(xx, spring, near), (xx, spring, far), (xx, peak, near)]
                     for xx in (x - .059, x + .059)]
            m.tri(plaster, *faces[0])
            m.tri(plaster, *reversed(faces[1]))
            for i in range(3):
                j = (i + 1) % 3
                m.quad(steel, faces[0][i], faces[1][i], faces[1][j], faces[0][j])
            for i in range(1, 5):
                z = near + (far - near) * i / 5
                side(enamel, x, z - .027, z + .027, spring, peak - (z - near) * fall, .145)
        m.box(steel, (mid, spring + .031, far + .083), (right - left + .22, .15, .16))
    northlight(-6.51, 1.28, front, -.27, 5.16)
    northlight(-4.47, 6.51, -.18, back, 5.71)
    for a, b, near, far in ((1.34, 6.55, front, -.24), (-6.55, -4.53, -.23, back),
                            (-4.53, 6.55, -.29, -.17)):
        m.box(zinc, ((a + b) / 2, 3.696, (near + far) / 2), (b - a, .134, far - near))
    for x in (-6.53, 6.53):
        side(steel, x, front, back, 3.62, 3.72, .21)
    for a, b in ((1.30, 6.57), (-6.56, -4.50)):
        z = front if a > 0 else back
        m.box(alloy, ((a + b) / 2, 3.758, z), (b - a, .091, .23))

    # The slatwall and service bench sit on opposite sides of a pass-through partition.
    side(plaster, -1.70, -.68, 3.72, .137, 3.61, .18)
    m.box(plaster, (-4.99, 1.89, -.40), (3.12, 3.50, .17))
    m.box(enamel, (-4.91, .602, -.78), (2.93, .895, .65))
    m.box(timber, (-4.91, 1.10, -.81), (3.07, .13, .86))
    for x in (-5.96, -5.16, -4.36):
        for y in (.43, .67, .91):
            m.box(steel, (x, y, -1.112), (.687, .177, .045))
            m.box(alloy, (x, y + .035, -1.151), (.27, .024, .053))
    m.box(timber, (-4.92, 1.955, -.525), (2.93, 1.37, .092))
    for y in (1.53, 2.15):
        m.box(steel, (-4.91, y, -.592), (2.77, .041, .054))
    for i in range(6):
        x, y = -6.10 + i * .229, 2.20 - (i % 3) * .045
        m.beam(alloy, (x + .06, y - .36, -.645), (x, y, -.645), .039, .026)
        for dx in (-.063, .061):
            m.beam(alloy, (x, y, -.645), (x + dx, y + .071, -.645), .031)
    for i in range(4):
        x = -4.47 + i * .192
        m.box(orange if i % 2 else enamel, (x, 2.18, -.654), (.058, .142, .052))
        m.box(alloy, (x, 2.004, -.650), (.024, .221, .028))
    m.box(steel, (-5.97, 1.255, -1.02), (.32, .22, .245))
    for x in (-6.10, -5.84):
        m.box(alloy, (x, 1.394, -1.019), (.063, .09, .27))
    # The retail lining stops before the corner window, giving the display a second view.
    m.box(plaster, (3.18, 1.85, 1.22), (6.32, 3.42, .13))
    m.box(timber, (4.18, 1.76, 1.135), (3.87, 2.15, .087))
    for y in (1.20, 1.57, 1.94, 2.31, 2.68):
        m.box(cream, (4.18, y, 1.081), (3.80, .036, .049))
    for y in (1.37, 2.19):
        m.box(steel, (4.30, y, .920), (3.52, .065, .39))
        for i in range(5):
            x = 2.88 + i * .65
            mat = (ochre, orange, enamel)[(i + int(y)) % 3]
            m.cyl(mat, (x, y + .142, .89), .162, .210, 14, top_radius=.094)
            m.box(rubber, (x, y + .055, .878), (.297, .037, .232))
    m.box(enamel, (.76, .66, .72), (1.40, 1.01, .77))
    m.box(timber, (.76, 1.21, .71), (1.51, .103, .85))
    m.box(steel, (.58, 1.31, .73), (.31, .11, .26))
    for x, z in ((-4.97, -1.35), (1.49, -2.05), (4.82, -1.84)):
        m.cyl(steel, (x, 3.34, z), .017, .60, 8)
        m.cyl(enamel, (x, 2.976, z), .223, .169, 16, top_radius=.072)
        m.cyl(lamp, (x, 2.888, z), .197, .018, 16)

    def coordinates(cx, cy, cz, yaw):
        c, s = cos(radians(yaw)), sin(radians(yaw))
        return lambda u, h, d=0: (cx + u * c + d * s, cy + h, cz - u * s + d * c)

    def turned_ring(point, u, h, section, n):
        """Revolve a radial profile about the axle; every strip owns its finish."""
        rings = [[point(u + r * cos(tau * i / n), h + r * sin(tau * i / n), depth)
                  for i in range(n)] for r, depth, _ in section]
        for j, (_, _, mat) in enumerate(section):
            first, second = rings[j], rings[(j + 1) % len(rings)]
            for i in range(n):
                m.quad(mat, first[i - 1], first[i], second[i], second[i - 1])

    def bicycle(cx, ground, cz, yaw, paint, kind):
        p = coordinates(cx, ground, cz, yaw)
        def tube(mat, a, b, w):
            m.beam(mat, p(*a), p(*b), w)

        city = kind == "city"
        skin = leather if city else rubber
        tyre = [(.335, -.030, rubber), (.350, -.015, rubber), (.350, .015, rubber),
                (.335, .030, skin), (.313, .026, alloy), (.291, .016, alloy),
                (.291, -.016, alloy), (.313, -.026, skin)]
        for u in (-.57, .56):
            turned_ring(p, u, .350, tyre, 24)
            tube(alloy, (u, .35, -.074), (u, .35, .074), .069)
            for i in range(12):
                a = tau * i / 12
                s = 1 if i % 2 else -1
                tube(alloy, (u + .025 * cos(a + s), .35 + .025 * sin(a + s), .041 * s),
                     (u + .292 * cos(a), .35 + .292 * sin(a), .009 * s), .014)
        crank, seat, neck, crown = (-.10, .345, 0), (-.252, .783, 0), (.351, .822, 0), (.389, .712, 0)
        tube(paint, crank, seat, .056)
        tube(paint, crank, crown, .067)
        tube(paint, crown, neck, .063)
        if city:
            tube(paint, (-.196, .503, 0), (.012, .497, 0), .050)
            tube(paint, (.012, .497, 0), neck, .052)
        else:
            tube(paint, seat, neck, .055)
        for s in (-1, 1):
            tube(paint, crank, (-.57, .350, s * .058), .034)
            tube(paint, seat, (-.57, .350, s * .058), .032)
            tube(paint, crown, (.56, .350, s * .058), .043)
            tube(alloy, (-.10, .345, s * .085), (-.10 + .126 * s, .345 - .069 * s, s * .090), .027)
            m.box(rubber, p(-.10 + .126 * s, .345 - .069 * s, s * .135), (.081, .025, .099), yaw)
        turned_ring(p, -.10, .345, [(.087, -.079, alloy), (.087, -.060, alloy),
                                     (.061, -.060, alloy), (.061, -.079, alloy)], 14)
        for y, rear_y in ((.428, .381), (.265, .321)):
            tube(steel, (-.10, y, -.073), (-.57, rear_y, -.067), .016)
        tube(alloy, seat, (-.292, .906, 0), .042)
        saddle = [(-.446, -.087), (-.394, -.101), (-.192, -.039), (-.160, 0),
                  (-.192, .039), (-.394, .101), (-.446, .087)]
        saddle_points = (p(u, 0, d) for u, d in saddle)
        m.prism(skin, [(x, z) for x, _, z in saddle_points], ground + .897, ground + .955)
        height = 1.028 if city else .938
        tube(alloy, neck, (.328, height - .033, 0), .040)
        tube(alloy, (.328, height - .033, 0), (.431, height, 0), .036)
        for s in (-1, 1):
            tube(alloy, (.431, height, 0), (.431, height, s * .188), .030)
            if city:
                tube(skin, (.431, height, s * .188), (.294, height + .014, s * .244), .043)
            else:
                tube(skin, (.431, height, s * .188), (.495, height - .080, s * .204), .039)
                tube(skin, (.495, height - .080, s * .204), (.438, height - .138, s * .204), .039)
        if city:
            for s in (-1, 1):
                tube(alloy, (.56, .35, s * .075), (.689, .777, s * .133), .023)
            m.box(timber, p(.685, .789), (.318, .034, .348), yaw)
            for s in (-1, 1):
                for y in (.851, .953):
                    m.box(timber, p(.685 + s * .148, y), (.027, .065, .34), yaw)
                    m.box(timber, p(.685, y, s * .159), (.31, .063, .025), yaw)
                for d in (-.138, .138):
                    m.box(alloy, p(.685 + s * .125, .883, d), (.024, .20, .024), yaw)

    m.box(steel, (3.15, .258, -3.15), (6.16, .240, 1.31))
    m.box(timber, (3.15, .414, -3.15), (6.19, .074, 1.35))
    for x, z, yaw, paint, kind in ((1.60, -3.20, -8, orange, "road"), (4.70, -3.08, 12, ochre, "city")):
        bicycle(x, .451, z, yaw, paint, kind)
        for d in (-.09, .09):
            p = coordinates(x, .451, z, yaw)
            m.beam(steel, p(-.78, 0, d), p(-.54, .32, d), .032)
            m.beam(steel, p(-.54, .32, d), p(-.34, 0, d), .032)

    # The third bike hangs by the seatpost; the stand stands clear of both wheels.
    bx, bz, yaw = -4.24, -2.74, 9
    bicycle(bx, .60, bz, yaw, enamel, "road")
    stand = coordinates(bx, 0, bz, yaw)
    for u, d in ((-.97, .68), (.23, .64), (-.39, -.13)):
        m.beam(steel, stand(-.395, .32, .34), stand(u, .169, d), .073)
        m.box(rubber, stand(u, .159, d), (.153, .045, .12), yaw)
    m.beam(orange, stand(-.395, .22, .34), stand(-.37, 1.483, .34), .082)
    m.beam(steel, stand(-.37, 1.447, .34), stand(-.285, 1.466, .018), .059)
    m.box(orange, stand(-.285, 1.464, 0), (.094, .065, .087), yaw)

    # A spoked blade hangs along the street, with two differently painted rim bands.
    p = coordinates(6.21, 0, -4.98, -68)
    for y in (3.22, 3.71):
        m.box(steel, p(1.053, y), (.22, .24, .14), -68)
    m.beam(steel, p(1.052, 3.19), p(1.052, 4.426), .091)
    m.beam(steel, p(1.052, 4.405), p(-.46, 4.405), .084)
    m.beam(steel, p(1.052, 3.54), p(.221, 4.388), .056)
    for u in (-.31, .31):
        m.beam(steel, p(u, 4.405), p(u, 4.193), .049)
    cy = 3.413
    section = [(.794, -.089, cream), (.846, -.054, enamel), (.846, .054, enamel),
               (.794, .089, cream), (.708, .089, steel), (.708, -.089, cream)]
    turned_ring(p, 0, cy, section, 40)
    for i in range(10):
        a = tau * i / 10
        m.beam(cream, p(.136 * cos(a + .46), cy + .136 * sin(a + .46)),
               p(.722 * cos(a), cy + .722 * sin(a)), .048)
    hub_faces = [[p(.182 * cos(tau * i / 16), cy + .182 * sin(tau * i / 16), d)
                  for i in range(16)] for d in (-.096, .096)]
    near, far = hub_faces
    for i in range(16):
        m.quad(orange, near[i - 1], near[i], far[i], far[i - 1])
        m.tri(orange, p(0, cy, -.096), near[i], near[i - 1])
        m.tri(orange, p(0, cy, .096), far[i - 1], far[i])
