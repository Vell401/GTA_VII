"""A coastal hotel with a belvedere, turned balcony edges and two terraced wings."""

from math import atan2, cos, degrees, hypot, sin, tau


TITLE = "Отель Marina Rotunda"
CATEGORY = "Высотка"


def build(m):
    ivory = m.mat("Ivory cast balcony edge", "#eee1c8", .66)
    limestone = m.mat("Honey limestone", "#ccb996", .78, finish="concrete")
    chalk = m.mat("Limewashed parapet", "#dfcdb1", .76, finish="plaster")
    soffit = m.mat("Sand colored soffit", "#aa9479", .74)
    deck = m.mat("Warm terrace pavers", "#a69076", .83, finish="concrete")
    terrazzo = m.mat("Pale lobby terrazzo", "#c5b7a3", .53, finish="concrete")
    terracotta = m.mat("Glazed burnt sienna", "#ae694f", .47)
    bronze = m.mat("Brushed champagne bronze", "#b28c5e", .38, .56)
    patina = m.mat("Patinated copper", "#49716c", .42, .37)
    frame = m.mat("Bronze window reveals", "#494c47", .44, .40)
    timber = m.mat("Oiled sapele", "#8d6048", .53, finish="wood")
    glass = (
        m.mat("Deep sea glass", "#31585e", .25, .31),
        m.mat("Celadon vision glass", "#496e70", .24, .33),
        m.mat("Gray green vision glass", "#587674", .27, .29),
    )
    curtain = m.mat("Drawn linen behind glass", "#8c9383", .52, .12)
    lobby_glass = m.mat("Clear lobby panes", "#a5c7c4", .19, .10, alpha=.26)
    water = m.mat("Turquoise pool tile", "#47948f", .22, .27)
    upholstery = m.mat("Patio canvas", "#d4ae80", .88)
    lamp = m.mat("Warm cove light", "#ffe4b2", .48, emission=.60)

    def at_height(plan, y):
        return [(x, y, z) for x, z in plan]

    def strip(mat, first, second):
        """Join corresponding closed contours. The order also sets the face normals."""
        for i in range(len(first)):
            j = (i + 1) % len(first)
            m.quad(mat, first[i], second[i], second[j], first[j])

    def ellipse(cx, cz, rx, rz, count=32):
        return [(cx + rx * cos(tau * i / count), cz + rz * sin(tau * i / count))
                for i in range(count)]

    def point(a, b, u, offset=0):
        dx, dz = b[0] - a[0], b[1] - a[1]
        normal_scale = offset / hypot(dx, dz)
        return a[0] + dx * u + dz * normal_scale, a[1] + dz * u - dx * normal_scale

    def panel(mat, a, b, lo, hi, u0=0, u1=1, out=0):
        x, z = point(a, b, u0, out)
        xx, zz = point(a, b, u1, out)
        m.quad(mat, (x, lo, z), (x, hi, z), (xx, hi, zz), (xx, lo, zz))

    # A stone raft follows the three volumes. The lobby sits in shadow behind its edge.
    podium = [(-12.4, -15.0), (7.2, -15.0), (10.4, -13.1), (12.8, -8.0),
              (25.5, -1.0), (30.4, 3.0), (31.7, 7.0), (30.3, 13.7),
              (27.2, 17.8), (23.3, 19.0), (6.0, 13.5), (-6.5, 12.4),
              (-14.6, 9.0), (-29.2, 9.2), (-34.7, 7.8), (-36.0, 5.05),
              (-36.2, .30), (-34.1, -3.60), (-29.0, -5.3),
              (-18.0, -7.7), (-15.6, -12.6)]

    def podium_scale(factor):
        return [(x * factor, 2 + (z - 2) * factor) for x, z in podium]

    lobby = podium_scale(.886)
    podium_y = 7.46
    m.prism(deck, podium_scale(1.012), 0, .13)
    m.prism(terrazzo, podium_scale(.976), .13, .22)
    m.prism(soffit, podium_scale(1.007), 6.35, 6.56)
    m.prism(limestone, podium, 6.56, 7.26)
    m.prism(ivory, podium_scale(1.006), 7.26, podium_y)

    for i, a in enumerate(lobby):
        b = lobby[(i + 1) % len(lobby)]
        span = hypot(b[0] - a[0], b[1] - a[1])
        if i == 0:
            front_z = a[1]
            door_x = (a[0] + b[0]) / 2
            left = (door_x - 2.45, front_z)
            right = (door_x + 2.45, front_z)
            for start, end in ((a, left), (right, b)):
                for k in range(3):
                    panel(lobby_glass, start, end, .24, 6.34, k / 3, (k + 1) / 3)
                    x, z = point(start, end, k / 3)
                    m.box(bronze, (x, 3.28, z), (.10, 6.12, .17))
                panel(bronze, start, end, 3.17, 3.30, out=.095)
            panel(lobby_glass, left, right, 2.98, 6.34)
            m.box(timber, (door_x, 2.90, front_z + .62), (5.00, .24, 1.46))
            for x in (left[0], right[0]):
                m.box(limestone, (x, 1.50, front_z + .65), (.25, 2.56, 1.40))
                m.box(bronze, (x, 4.68, front_z), (.13, 3.31, .19))
            for k in range(4):
                x = door_x - 2.36 + (k + .5) * 1.18
                m.box(lobby_glass, (x, 1.51, front_z + 1.26), (1.13, 2.56, .055))
                m.box(frame, (x - .57, 1.51, front_z + 1.22), (.068, 2.57, .11))
            for side in (-1, 1):
                m.box(bronze, (door_x + side * .17, 1.40, front_z + 1.14),
                      (.055, .65, .075))
            continue
        masonry = i in (8, 10, 13, 16)
        bays = max(1, round(span / 3.1))
        wall = chalk if masonry else glass[1]
        for k in range(bays):
            panel(wall if masonry or k % 4 else glass[2], a, b, .22, 6.36, k / bays, (k + 1) / bays)
            x, z = point(a, b, k / bays)
            m.box(limestone if masonry else bronze, (x, 3.29, z),
                  (.22 if masonry else .115, 6.14, .22 if masonry else .115))
        panel(limestone if masonry else bronze, a, b, 2.95, 3.08, out=.05)
        if masonry and span > 8:
            for k in (0, 1):
                panel(timber, a, b, .23, 2.72, .42 + k * .08, .497 + k * .08, .026)

    # Reception and seating are visible through both sides of the recessed entrance.
    m.box(chalk, (-2, 3.27, -3.50), (23.70, 6.10, .45))
    for k in range(17):
        m.box(timber, (-5.85 + .48 * k, 3.21, -3.77), (.22, 5.84, .19))
    counter = [(-5.4, -7.45), (.70, -7.45), (1.25, -7.05), (1.25, -6.32),
               (.70, -6.06), (-5.4, -6.06), (-5.83, -6.47), (-5.83, -6.99)]
    m.prism(timber, counter, .22, 1.31)
    m.prism(terrazzo, [(x * 1.014, -6.75 + (z + 6.75) * 1.12) for x, z in counter], 1.31, 1.44)
    m.box(patina, (-2.03, 3.46, -3.91), (5.60, 1.04, .11))
    m.sign("MARINA", (-2.03, 3.46, -3.98), 3.12, .53, color="#efe1ba")
    for x in (-8.55, 4.30):
        m.box(bronze, (x, .41, -7.80), (2.65, .35, .91))
        m.box(upholstery, (x, .70, -7.80), (2.93, .26, 1.13))
        m.box(upholstery, (x, 1.02, -7.34), (2.93, .54, .31))

    # The porte-cochère has an open vehicle lane and two branching bronze bents.
    canopy = [(-9.85, -22.05), (4.65, -22.05), (5.80, -21.52), (6.33, -20.43),
              (5.38, -12.40), (-10.58, -12.40), (-11.55, -20.43), (-11.01, -21.52)]
    m.prism(timber, canopy, 4.48, 4.63)
    strip(patina, at_height(canopy, 4.63), at_height(canopy, 5.24))
    m.prism(ivory, [(-2.60 + (x + 2.60) * 1.013, -17.3 + (z + 17.3) * 1.015)
                    for x, z in canopy], 5.24, 5.40)
    m.sign("MARINA  ROTUNDA", (-2.60, 4.93, -22.066), 8.90, .43, color="#fff1cd")
    for x in (-8.65, 3.45):
        m.cyl(limestone, (x, .17, -19.75), .48, .34, 16)
        for dx, dz in ((-.65, -.79), (.68, .68)):
            m.beam(bronze, (x, .32, -19.75), (x + dx, 4.54, -19.75 + dz), .24, .33)
        m.box(lamp, (x, 4.46, -16.30), (.18, .05, 2.45))
    for x in (-12.0, 7.2):
        m.cyl(limestone, (x, 3.29, -11.88), .33, 6.14, 14)

    # Each ring is an actual section with an underside, chamfer, solid upstand,
    # inside face and walkable terrace. The glazing lies three metres further in.
    cx, cz = -2.6, -3.45
    rx, rz = 11.27, 8.37
    facade = ellipse(cx, cz, rx, rz)
    tower_base, pitch, floors = 7.50, 3.61, 20
    roof_y = tower_base + pitch * floors
    m.prism(limestone, facade, podium_y - .035, tower_base + .31)

    def rim(y, rx_outer, rz_outer):
        profile = [(rx - .05, rz - .05, 0), (rx_outer - .44, rz_outer - .44, 0),
                   (rx_outer, rz_outer, .28), (rx_outer - .05, rz_outer - .05, 1.28),
                   (rx_outer - .29, rz_outer - .29, 1.31),
                   (rx_outer - .35, rz_outer - .35, .32), (rx - .05, rz - .05, .32)]
        curves = [at_height(ellipse(cx, cz, x, z), y + dy) for x, z, dy in profile]
        for mat, start, end in zip((soffit, limestone, ivory, ivory, chalk, deck), curves, curves[1:]):
            strip(mat, start, end)

    for level in range(floors):
        y = tower_base + level * pitch
        inset = .36 * max(0, level - 17)
        rim(y, 14.65 - inset, 11.75 - inset)
        for i, a in enumerate(facade):
            b = facade[(i + 1) % len(facade)]
            tone = (i // 2 * 3 + level // 4 + i % 2) % 10
            panel(glass[2 if tone == 2 else 1 if tone in (0, 1, 4, 7) else 0],
                  a, b, y + .30, y + pitch + .005)
            if (level * 3 + i * 7) % 13 in (1, 4):
                panel(curtain, a, b, y + .42, y + pitch - .15, .12, .40, .032)
    for i in range(32):
        t = i * tau / 32
        # Every other jamb projects as a full-depth room divider behind the ribbon.
        extension = 2.03 if i % 2 == 0 else .14
        width = .013 if i % 2 == 0 else .005
        fin = [(cx + (rx + d) * cos(t + w), cz + (rz + d) * sin(t + w))
               for d, w in ((-.09, -width), (extension, -width), (extension, width), (-.09, width))]
        m.prism(terracotta if i % 4 == 0 else limestone if i % 2 == 0 else frame,
                fin, tower_base + .32, roof_y)
    rim(roof_y, 13.75, 10.85)
    m.prism(deck, facade, roof_y + .04, roof_y + .32)

    # The belvedere has a lifted seaward eave and a shallow copper-rimmed roof light.
    lx, lz = cx - .85, cz + .50
    lounge = ellipse(lx, lz, 7.55, 5.28, 28)

    def crown(rx_top, rz_top, height, slope):
        return [(x, height - (x - lx) * slope, z) for x, z in ellipse(lx, lz, rx_top, rz_top, 28)]

    lounge_base = roof_y + .32
    glass_top = crown(7.55, 5.28, roof_y + 5.54, .09)
    for i, a in enumerate(lounge):
        j = (i + 1) % len(lounge)
        b = lounge[j]
        m.quad(glass[1 if i % 5 in (0, 1) else 0], (a[0], lounge_base, a[1]),
               glass_top[i], glass_top[j], (b[0], lounge_base, b[1]))
        m.beam(bronze, (a[0], lounge_base, a[1]), glass_top[i], .15, .18)
    lower_eave = crown(10.24, 7.28, roof_y + 5.72, .09)
    top_eave = crown(10.44, 7.48, roof_y + 6.04, .09)
    lantern_base = crown(3.84, 2.70, roof_y + 6.72, .045)
    lantern_cap = crown(3.52, 2.43, roof_y + 7.36, .045)
    strip(timber, glass_top, lower_eave)
    strip(ivory, lower_eave, top_eave)
    strip(chalk, top_eave, lantern_base)
    strip(patina, lantern_base, lantern_cap)
    for i in range(len(lantern_cap)):
        m.tri(bronze, (lx, roof_y + 7.55, lz), lantern_cap[(i + 1) % len(lantern_cap)], lantern_cap[i])

    def guest_wing(origin, direction, tiers, storey, trim, pool):
        ax, az = direction
        yaw = -degrees(atan2(az, ax))

        def place(u, v):
            return origin[0] + ax * u - az * v, origin[1] + az * u + ax * v

        def xyz(u, y, v):
            x, z = place(u, v)
            return x, y, z

        def outline(length, width, reach=0):
            w, l = width + reach, length + reach
            return [place(x, z) for x, z in
                    ((1.2 - reach, -w), (l - 2.9, -w), (l, -w + 1.50),
                     (l + .55, -1.28), (l + .55, 1.28), (l - 1.95, w),
                     (1.2 - reach, w), (-reach, w - 1.1), (-reach, -w + 1.1))]

        start = 7.54 if pool else 7.59
        for first, last, length, width in tiers:
            plan = outline(length, width)
            ledge = outline(length, width, .55)
            if first == 0:
                m.prism(limestone, plan, podium_y - .035, start + .02)
            for level in range(first, last):
                y = start + level * storey
                m.prism(ivory if pool else chalk, ledge, y, y + .52)
                for i, a in enumerate(plan):
                    b = plan[(i + 1) % len(plan)]
                    if i in (0, 5):
                        span = hypot(b[0] - a[0], b[1] - a[1])
                        count = max(3, round(span / 3.25))
                        panel(frame, a, b, y + .51, y + storey)
                        for k in range(count):
                            tone = (level // 3 + k + i) % 6
                            panel(glass[2 if tone == 0 else 1 if tone in (1, 2) else 0],
                                  a, b, y + .77, y + storey - .12,
                                  k / count + .07 / span, (k + 1) / count - .07 / span, .035)
                    else:
                        panel(trim if i in (2, 3, 4) else limestone, a, b, y + .51, y + storey)
                        if i in (2, 4):
                            panel(glass[0], a, b, y + .94, y + storey - .30, .20, .79, .035)
            for sign in (-1, 1):
                run = length - (4.1 if sign < 0 else 3.15)
                bays = max(3, round(run / 3.25))
                for k in range(1, bays):
                    u = 1.2 + k * run / bays
                    x, z = place(u, sign * (width + .26))
                    m.box(trim, (x, start + (first + last) * storey / 2, z),
                          (.22, (last - first) * storey, .71), yaw)
            y = start + last * storey
            m.prism(deck, ledge, y - .018, y + .23)
            # The successive setbacks leave real open terraces on the wing ends.
            outside, inside = outline(length, width, .51), outline(length, width, .31)
            strip(chalk, at_height(outside, y + .23), at_height(outside, y + 1.09))
            strip(ivory, at_height(outside, y + 1.09), at_height(inside, y + 1.09))
            strip(limestone, at_height(inside, y + 1.09), at_height(inside, y + .23))

        if pool:
            def basin(rx_pool, rz_pool):
                return [place(9.75 + rx_pool * cos(tau * i / 24), rz_pool * sin(tau * i / 24)) for i in range(24)]
            outer, inner = basin(4.78, 1.98), basin(4.51, 1.73)
            strip(limestone, at_height(outer, y + .23), at_height(outer, y + .54))
            strip(ivory, at_height(outer, y + .54), at_height(inner, y + .54))
            strip(patina, at_height(inner, y + .54), at_height(inner, y + .30))
            m.prism(water, inner, y + .245, y + .30)
            for u in (6.0, 8.8, 11.6, 14.4):
                m.box(timber, xyz(u, y + .47, 2.92), (1.91, .21, .71), yaw)
                m.beam(upholstery, xyz(u + .13, y + .55, 2.92), xyz(u + .85, y + .96, 2.92),
                       .70, .12)
        else:
            for u in (7.0, 14.8):
                for v in (-2.13, 2.13):
                    m.box(bronze, xyz(u, y + 1.72, v), (.19, 2.98, .19), yaw)
            for v in (-2.13, 2.13):
                m.box(timber, xyz(10.90, y + 3.19, v), (8.22, .27, .24), yaw)
            for k in range(13):
                m.box(ivory, xyz(6.78 + k * .69, y + 3.36, 0), (.28, .18, 5.22), yaw)

    guest_wing((3.45, 2.35), (cos(.38), sin(.38)),
               ((0, 9, 26.0, 4.68), (9, 13, 22.2, 4.36), (13, 15, 16.8, 4.05)),
               3.48, terracotta, False)
    guest_wing((-12.65, -1.70), (cos(2.98), sin(2.98)),
               ((0, 7, 21.75, 4.59), (7, 10, 16.9, 4.18)),
               3.53, patina, True)
