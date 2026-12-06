"""Marlin 07, a travelling ship-to-shore crane with the boom in working position."""

from math import ceil, cos, dist, sin, tau


TITLE = "Портальный кран Marlin"
CATEGORY = "Инфраструктура"


def build(m):
    ochre = m.mat("Saffron gantry enamel", "#d7993d", .53, .28)
    gold = m.mat("Sunlit yellow upper works", "#e7ae54", .51, .25)
    oxide = m.mat("Oxide painted shoes and joints", "#a85832", .61, .26)
    blue = m.mat("Petrol blue machinery steel", "#2c4b50", .48, .36)
    iron = m.mat("Dark drive castings", "#344045", .57, .55)
    zinc = m.mat("Galvanized steel and wire rope", "#839393", .43, .63)
    pale = m.mat("Warm grey machinery housing", "#e0e1d3", .55, .22)
    rail = m.mat("Safety yellow handrails", "#f0bf59", .55, .26)
    glass = m.mat("Blue green operator glazing", "#467d86", .21, .46)
    orange = m.mat("Vermilion lifting frame", "#d56742", .55, .28)
    lamp = m.mat("Opal work lights", "#ffe4a6", .31, .06, .52)

    def between(a, b, t):
        return tuple(v + (w - v) * t for v, w in zip(a, b))

    def drum(mat, center, radius, length, axis, sectors=16):
        """A horizontal sheave, wheel or axle with closed ends."""
        x, y, z = center
        rings = []
        for offset in (-length / 2, length / 2):
            ring = []
            for i in range(sectors):
                u, v = radius * cos(tau * i / sectors), radius * sin(tau * i / sectors)
                ring.append((x + offset, y + u, z + v) if axis == "x"
                            else (x + u, y + v, z + offset))
            rings.append(ring)
        low, high = rings
        for j in range(sectors):
            m.quad(mat, low[j - 1], low[j], high[j], high[j - 1])
        for ring in (low[::-1], high):
            for j in range(1, sectors - 1):
                m.tri(mat, ring[0], ring[j], ring[j + 1])

    def guard(a, b, spacing=2.4):
        def raised(p, h):
            return p[0], p[1] + h, p[2]
        for h, width in ((.53, .052), (1.04, .078)):
            m.beam(rail, raised(a, h), raised(b, h), width)
        count = max(1, ceil(dist(a, b) / spacing))
        for i in range(count + 1):
            foot = between(a, b, i / count)
            m.beam(blue, foot, raised(foot, 1.04), .07)

    def leg_sections(base_x, side):
        top_x = -23.9 if base_x < 0 else 2.1
        levels = ((2.18, 1.54, 1.78), (4.22, 1.57, 1.84), (13.75, 2.02, 2.00),
                  (25.10, 1.72, 1.61), (33.12, 1.46, 1.48))
        rings = []
        for y, width, depth in levels:
            t = (y - 2.18) / (33.12 - 2.18)
            x = base_x + (top_x - base_x) * t
            z = side * (10.35 - 6.80 * t)
            a, b = width / 2, depth / 2
            k = .18
            corners = [(-a+k, -b), (a-k, -b), (a, -b+k), (a, b-k),
                       (a-k, b), (-a+k, b), (-a, b-k), (-a, -b+k)]
            rings.append([(x + u, y, z + v) for u, v in corners])
        for index, (lower, upper) in enumerate(zip(rings, rings[1:])):
            for i in range(8):
                m.quad(oxide if index == 0 else ochre, lower[i-1], upper[i-1], upper[i], lower[i])
        for ring in (rings[0], rings[-1][::-1]):
            for i in range(1, 7):
                m.tri(ochre, ring[0], ring[i], ring[i+1])

    # Each corner balances on two articulated two-wheel trucks. Travel is along Z.
    for x, outward in ((-25.7, -1), (2.6, 1)):
        for y, width, height in ((.035, .48, .07), (.12, .17, .12), (.225, .24, .09)):
            m.box(iron, (x, y, 0), (width, height, 30.0))
        m.box(oxide, (x, 2.37, 0), (1.04, .72, 22.25))
        for side in (-1, 1):
            z = side * 10.35
            for offset in (-1.75, 1.75):
                pair_z = z + offset
                for dz in (-.72, .72):
                    wheel_z = pair_z + dz
                    drum(iron, (x, .88, wheel_z), .61, .64, "x")
                    drum(zinc, (x + .235, .88, wheel_z), .66, .095, "x")
                    drum(zinc, (x + outward * .52, .88, wheel_z), .205, .18, "x", 12)
                for cheek in (-.41, .41):
                    m.box(blue, (x + cheek, 1.24, pair_z), (.18, .77, 2.45))
                m.box(iron, (x, 1.68, pair_z), (1.12, .33, 2.15))
                drum(oxide, (x + outward * .60, 1.64, pair_z), .30, .14, "x", 12)
            m.box(ochre, (x, 2.00, z), (1.25, .48, 6.44))
            m.box(blue, (x + outward * .94, 1.62, z), (.79, .64, 1.33))
            for dz in (-3.22, 3.22):
                m.box(iron, (x, 1.55, z + dz), (.69, .55, .28))
            leg_sections(x, side)

    # Haunched portal ties keep the truck lane open beneath the crossheads.
    for side in (-1, 1):
        z = side * 7.79
        m.profile(ochre, [(-25.65, 11.69), (-23.80, 11.88), (-21.03, 13.00),
                         (-1.46, 13.00), (1.02, 11.85), (3.10, 11.68),
                         (3.10, 14.49), (-25.65, 14.49)], z - .54, z + .54)
        foot = (-11.0, 14.05, z)
        for x in (-23.9, 2.1):
            m.beam(ochre, foot, (x, 33.05, side * 3.55), .66, .76)
        m.box(oxide, foot, (2.72, .85, 1.18))
    for x, top_x in ((-25.04, -23.9), (2.39, 2.1)):
        m.beam(ochre, (x, 13.69, -7.89), (x, 13.69, 7.89), 1.36, 1.46)
        for side in (-1, 1):
            m.beam(gold, (x, 14.0, side * 7.79), (top_x, 26.10, 0), .46, .52)
            m.beam(ochre, (top_x, 26.10, 0), (top_x, 33.00, side * 3.55), .43, .50)
    m.box(blue, (-17.0, 13.73, -8.344), (5.00, 1.22, .09))
    m.sign("PIER 07", (-17.0, 13.73, -8.402), 4.47, .83)

    # The rail gauge stays constant through the folding knuckle. Only the upper
    # chords taper toward the free end. Cross bracing stays above the trolley.
    stations = [-43.4, -36.9, -30.4, -23.9, -17.4, -10.9, -4.4, 2.1,
                8.3, 14.5, 20.7, 26.9, 33.1, 39.3, 45.5]

    def crown(x):
        return 37.30 - max(0.0, x - 2.1) * .046

    for side in (-1, 1):
        def upper(x):
            return x, crown(x), side * 3.48

        def lower(x):
            return x, 33.02, side * 3.55

        m.beam(ochre, lower(stations[0]), lower(stations[-1]), .67, .81)
        m.beam(iron, (stations[0], 32.57, side * 3.55), (stations[-1], 32.57, side * 3.55), .82, .17)
        for i, (a, b) in enumerate(zip(stations, stations[1:])):
            m.beam(gold, upper(a), upper(b), .48, .53)
            c, d = (lower(a), upper(b)) if i % 2 == 0 else (upper(a), lower(b))
            m.beam(ochre, c, d, .32, .36)
        for x in stations:
            m.beam(gold, lower(x), upper(x), .26, .32)
        drum(oxide, (2.1, 33.04, side * 3.72), .87, .36, "z", 20)
        drum(zinc, (2.1, 33.04, side * 3.95), .41, .15, "z")
        for x in (-43.4, 45.5):
            m.box(oxide, (x, 32.91, side * 3.55), (.38, 1.15, .95))
    for i, x in enumerate(stations):
        m.beam(ochre, (x, crown(x), -3.48), (x, crown(x), 3.48), .38, .44)
        if i and x > -17.41:
            a = stations[i - 1]
            s = 1 if i % 2 else -1
            m.beam(ochre, (a, crown(a), s * 3.48), (x, crown(x), -s * 3.48), .22)
    m.box(blue, (23.8, 33.48, 4.06), (43.85, .16, 1.12))
    guard((2.02, 33.56, 4.57), (45.54, 33.56, 4.57), 3.10)

    # The seaward kingposts and landward rakers meet at a pin above the boom.
    for side in (-1, 1):
        z = side * 3.46
        apex = (-2.28, 54.83, z)
        m.beam(ochre, (2.10, 33.48, z), apex, 1.03, 1.23)
        m.beam(gold, (-24.35, 37.30, z), apex, .78, .92)
        for x, width in ((22.72, .275), (43.15, .305)):
            anchor = (x, crown(x) + .13, side * 3.57)
            m.beam(zinc, apex, anchor, width)
            m.beam(blue, anchor, between(anchor, apex, .045), .48)
            m.box(oxide, (x, crown(x) + .24, side * 3.54), (1.26, .57, .71))
        drum(oxide, (-2.28, 54.83, side * 3.57), .89, .47, "z", 20)
        drum(zinc, (-2.28, 54.83, side * 3.86), .41, .17, "z")
    for t in (.53, .95):
        x, y, _ = between((2.10, 33.48, 0), (-2.28, 54.83, 0), t)
        m.beam(ochre, (x, y, -3.46), (x, y, 3.46), .62, .68)
    for side in (-1, 1):
        m.beam(gold, (-.22, 44.80, side * 3.46), (-2.06, 53.76, -side * 3.46), .31)
    m.box(blue, (-2.30, 55.02, 0), (2.53, .28, 8.30))
    guard((-3.44, 55.16, -4.0), (-3.44, 55.16, 4.0))
    for z in (-3.92, 3.92):
        m.cyl(iron, (-2.57, 55.32, z), .23, .33, 12)
        m.cyl(orange, (-2.57, 55.58, z), .16, .23, 12, .12)

    floor = 37.68
    m.box(blue, (-28.37, 37.47, 0), (26.45, .42, 10.68))
    for a, b in ((-41.54, -34.04), (-32.49, -15.23)):
        guard((a, floor, -5.23), (b, floor, -5.23))
    guard((-41.54, floor, 5.23), (-15.23, floor, 5.23))
    for x in (-41.57, -15.25):
        guard((x, floor, -5.16), (x, floor, 5.16))

    # The switchback tower shares a landing at each change of direction.
    left, right = -32.74, -27.20
    lanes = (-9.63, -8.37)
    base = .25
    rise = (floor - base) / 12
    for x in (left - .98, right + .98):
        for z in (-10.29, -7.71):
            m.box(blue, (x, (floor + 1.0) / 2 + .16, z), (.16, floor + .68, .16))
    for i in range(13):
        y = base + i * rise
        anchor, direction = (left, -1) if i % 2 == 0 else (right, 1)
        edge = anchor + direction * 1.06
        m.box(blue, ((anchor + edge) / 2, y - .08, -9.0), (1.12, .16, 2.64))
        guard((edge, y, -10.26), (edge, y, -7.74))
        if i == 12:
            break
        a, b = (left, right) if i % 2 == 0 else (right, left)
        z = lanes[i % 2]
        for e in (-.56, .56):
            m.beam(ochre, (a, y - .07, z + e), (b, y + rise - .07, z + e), .12, .19)
            guard((a, y, z + e), (b, y + rise, z + e), 2.15)
        for n in range(18):
            x = a + (b - a) * (n + .5) / 18
            m.box(zinc, (x, y + rise * (n + 1) / 18 - .045, z), (.33, .09, 1.14))
    m.box(blue, (-33.26, floor - .08, -6.51), (1.10, .16, 2.65))
    for x in (-33.77, -32.75):
        guard((x, floor, -7.83), (x, floor, -5.27))
    for level in (1, 4, 7, 10):
        y = base + level * rise
        t = (y - 2.18) / 30.94
        m.beam(blue, (right + .98, y - .18, -8.21),
               (-25.7 + 1.8 * t, y - .18, -10.35 + 6.8 * t), .30, .36)

    # Hoist motors and reduction gear share a deck with the weatherproof house.
    m.box(blue, (-32.20, 38.05, 0), (16.71, .74, 6.74))
    wall = [(-40.55, 38.37), (-23.85, 38.37), (-23.85, 42.07),
            (-25.12, 42.71), (-39.55, 42.71), (-40.55, 42.22)]
    m.profile(pale, wall, -3.36, 3.36)
    m.box(blue, (-32.34, 42.73, 0), (14.63, .22, 7.01))
    for z in (-1.49, 1.49):
        m.cyl(iron, (-37.40, 42.94, z), .89, .31, 16)
        m.cyl(zinc, (-37.40, 43.20, z), .93, .26, 16, .74)
    m.box(blue, (-38.89, 38.82, -3.40), (1.26, 2.28, .10))
    m.box(glass, (-38.89, 39.25, -3.47), (.81, .78, .064))
    m.box(rail, (-38.45, 38.56, -3.52), (.16, .08, .08))
    for side in (-1, 1):
        z = side * 3.40
        m.box(iron, (-35.67, 40.12, z), (3.28, 1.94, .09))
        for n in range(7):
            m.box(zinc, (-35.67, 39.34 + n * .25, z + side * .08), (3.09, .11, .13))
    m.sign("MARLIN 07", (-28.94, 40.40, -3.385), 8.25, 1.36, color="#294b50")
    m.box(iron, (-23.81, 40.02, .38), (.11, 2.70, 4.76))
    for n in range(9):
        m.box(zinc, (-23.71, 38.86 + .285 * n, .38), (.14, .13, 4.51))
    for z in (-2.0, 2.0):
        m.box(ochre, (-19.59, 38.32, z), (1.75, 1.26, .45))
    drum(iron, (-19.59, 39.12, 0), 1.04, 3.74, "z", 20)
    for z in (-1.78, 1.78):
        drum(blue, (-19.59, 39.12, z), 1.29, .17, "z", 20)
        m.beam(zinc, (-19.88, 40.06, z), (-2.40, 54.65, z), .13)
    for i in range(7):
        drum(zinc, (-19.59, 39.12, -1.27 + i * .42), 1.085, .20, "z", 20)
    drum(blue, (-19.59, 39.12, 2.90), .69, 1.50, "z")

    # Independent travelling carriage, end-view windshield and four live falls.
    trolley_x = 24.0
    for side in (-1, 1):
        z = side * 3.53
        m.box(blue, (trolley_x, 32.18, z), (6.14, .66, .94))
        for dx in (-2.11, 2.11):
            drum(iron, (trolley_x + dx, 32.52, side * 3.90), .49, .30, "z")
            drum(zinc, (trolley_x + dx, 32.52, side * 4.08), .20, .12, "z", 12)
    m.box(ochre, (trolley_x, 31.65, -.26), (5.82, .53, 8.76))
    for dx in (-1.36, 1.36):
        m.box(blue, (trolley_x + dx, 31.05, -4.72), (.25, .91, 2.60))
    outline = [(21.99, 27.64), (22.52, 27.12), (25.04, 27.12), (25.54, 27.57),
               (25.95, 30.30), (25.57, 30.79), (21.99, 30.79)]
    m.profile(pale, outline, -6.08, -3.83)
    pane = [(22.20, 27.84), (22.61, 27.53), (24.97, 27.53), (25.33, 27.85),
            (25.67, 30.17), (25.47, 30.34), (22.20, 30.34)]
    for z in (-6.117, -3.814):
        m.profile(glass, pane, z, z + .022)
        m.box(blue, (23.68, 28.95, z + .008), (.11, 2.84, .075))
    m.quad(glass, (25.60, 27.87, -5.94), (25.93, 30.10, -5.94),
           (25.93, 30.10, -3.97), (25.60, 27.87, -3.97))
    m.box(blue, (23.81, 30.82, -4.95), (4.15, .20, 2.55))
    m.box(lamp, (24.83, 27.10, -5.76), (.58, .12, .30))

    for sign_x in (-1, 1):
        for sign_z in (-1, 1):
            top = (trolley_x + sign_x * 1.83, 31.43, sign_z * 2.41)
            bottom = (trolley_x + sign_x * .85, 14.91, sign_z * 2.05)
            m.beam(zinc, top, bottom, .145)
            drum(iron, bottom, .36, .34, "x", 12)
        x = trolley_x + sign_x * .85
        m.box(blue, (x, 14.74, 0), (.38, .46, 4.65))
        m.box(orange, (x, 13.84, 0), (.48, .68, 5.04))
        for sign_z in (-1, 1):
            m.box(orange, (x, 13.83, sign_z * 4.04), (.33, .41, 3.14))
            m.beam(blue, (x, 14.70, sign_z * 2.03), (x, 14.04, sign_z * 1.06), .26)
    for sign_z in (-1, 1):
        m.box(blue, (trolley_x, 14.65, sign_z * 2.04), (1.82, .35, .39))
        m.box(orange, (trolley_x, 13.82, sign_z * 5.84), (2.62, .60, .67))
        for sign_x in (-1, 1):
            x = trolley_x + sign_x * 1.12
            m.box(iron, (x, 13.43, sign_z * 5.84), (.37, .25, .42))
            m.beam(rail, (x, 13.78, sign_z * 6.09),
                   (x + sign_x * .27, 13.19, sign_z * 6.42), .21, .27)
