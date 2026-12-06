"""Palisade municipal salt baths, with a fan of changing cabins above the tank."""

from math import atan2, ceil, cos, degrees, hypot, pi, radians, sin


TITLE = "Купальня Palisade"
CATEGORY = "Общественное здание"


def build(m):
    cast = m.mat("Salt washed concrete", "#c5b69d", .81, finish="concrete")
    white = m.mat("Shell limestone", "#efe1c4", .72, finish="plaster")
    sand = m.mat("Honed sand terrazzo", "#dcc7a5", .69, finish="concrete")
    paving = m.mat("Apricot nonslip pavers", "#cda88a", .80, finish="concrete")
    green = m.mat("Deep Pacific glaze", "#215657", .32, .09)
    mint = m.mat("Celadon glazed ceramic", "#76ae9e", .38, .05)
    red = m.mat("Persimmon enamel", "#c36345", .43)
    redwood = m.mat("Oiled redwood", "#985d40", .66, finish="wood")
    copper = m.mat("Folded verdigris roof", "#73978b", .55, .28)
    seam = m.mat("Raised copper seams", "#55786e", .49, .33)
    steel = m.mat("Brushed pool stainless", "#b4c6bf", .32, .64)
    dark = m.mat("Marine bronze", "#384b47", .53, .42)
    shadow = m.mat("Pump room interior", "#414d48", .83)
    reeded = m.mat("Reeded sea glass", "#7daba5", .29, .16)
    clear = m.mat("Cashier glass", "#b5d5cd", .19, .08, alpha=.26)
    grout = m.mat("Underwater mortar", "#749c9e", .70)
    tiles = [m.mat("Pool porcelain " + str(i + 1), color, .37)
             for i, color in enumerate(("#88c0c5", "#83bdc2", "#89c1c6", "#7fb8bf"))]
    lane = m.mat("Cobalt lane mosaics", "#265773", .38)
    water = m.mat("Clear saltwater", "#55abb3", .16, .08, alpha=.26)

    deck = 3.78
    front, back = -6.45, 3.55
    street, cz = -11.45, -2.20
    half_length = 12.50

    def along(mat, a, b, low, high, thickness):
        y = (low + high) / 2
        m.beam(mat, (a[0], y, a[1]), (b[0], y, b[1]), thickness, high - low)

    def rail(a, b, count, height=.96, metal=steel):
        def raised(p, h):
            return (p[0], p[1] + h, p[2])
        for i in range(count + 1):
            p = tuple(u + (v - u) * i / count for u, v in zip(a, b))
            m.beam(metal, p, raised(p, height), .055)
        for h in (.48, height):
            m.beam(metal, raised(a, h), raised(b, h), .055 if h < height else .067)

    def band(mat, x0, x1, z0, z1, width, lo, hi):
        for z in (z0 - width / 2, z1 + width / 2):
            m.box(mat, ((x0 + x1) / 2, (lo + hi) / 2, z),
                  (x1 - x0 + 2 * width, hi - lo, width))
        for x in (x0 - width / 2, x1 + width / 2):
            m.box(mat, (x, (lo + hi) / 2, (z0 + z1) / 2), (width, hi - lo, z1 - z0))

    def rounded(x0, x1, z0, z1, radius):
        ring = []
        for x, z, angle in ((x1 - radius, z1 - radius, 0), (x0 + radius, z1 - radius, 90),
                            (x0 + radius, z0 + radius, 180), (x1 - radius, z0 + radius, 270)):
            for k in range(6):
                a = radians(angle + k * 18)
                ring.append((x + radius * cos(a), z + radius * sin(a)))
        return ring

    # Two notched terrace slabs leave the complete water tank open to daylight.
    arc = [(25.15 * sin(pi * j / 32), cz + 18.70 * cos(pi * j / 32))
           for j in range(-16, 17)]
    perimeter = arc + [(25.15, -8.67), (22.30, street), (-22.30, street), (-25.15, -8.67)]
    m.prism(cast, perimeter, 0, .13)
    for side in (-1, 1):
        outer = [(side * abs(x), z) for x, z in arc[len(arc) // 2:]]
        half = ([(0, street), (0, front), (side * half_length, front),
                 (side * half_length, back), (0, back)]
                + outer + [(side * 25.15, -8.67), (side * 22.30, street)])
        m.prism(cast, half, deck - .24, deck - .095)
        m.prism(sand, half, deck - .095, deck)
    for j, (a, b) in enumerate(zip(perimeter, perimeter[1:] + perimeter[:1])):
        # The street elevation and the east filter gallery have open structural bays.
        if j in (len(arc) - 1, len(arc) + 1):
            continue
        along(cast, a, b, .13, deck - .22, .21)
        along(white, a, b, deck - .54, deck - .40, .27)
        if j < len(arc) - 1 and j % 4 == 2:
            dx, dz = b[0] - a[0], b[1] - a[1]
            length = hypot(dx, dz)
            x, z = (a[0] + b[0]) / 2 - .13 * dz / length, (a[1] + b[1]) / 2 + .13 * dx / length
            yaw = -degrees(atan2(dz, dx))
            m.box(shadow, (x, 2.45, z), (1.21, .56, .12), yaw)
            for h in (2.26, 2.45, 2.64):
                m.box(seam, (x - dz / length * .052, h, z + dx / length * .052),
                      (1.22, .063, .13), yaw)

    # The shallow western shelf falls into the eastern diving well.
    def bed(x):
        return 2.34 - 2.18 * min(1.0, max(0.0, (x + 6.5) / 12))

    def floor_patch(mat, x0, x1, z0, z1, lift=0):
        m.quad(mat, (x0, bed(x0) + lift, z0), (x0, bed(x0) + lift, z1),
               (x1, bed(x1) + lift, z1), (x1, bed(x1) + lift, z0))

    breaks = (-half_length, -6.5, 5.5, half_length)
    for a, b in zip(breaks, breaks[1:]):
        floor_patch(grout, a, b, front, back)
        for z in (front, back):
            wall = [(a, bed(a), z), (b, bed(b), z), (b, deck, z), (a, deck, z)]
            m.quad(tiles[1], *(wall if z == front else wall[::-1]))
    for x in (-half_length, half_length):
        wall = [(x, bed(x), front), (x, deck, front), (x, deck, back), (x, bed(x), back)]
        m.quad(tiles[2], *(wall if x < 0 else wall[::-1]))
    for i in range(50):
        x = -half_length + i * .5
        for j in range(20):
            z = front + j * .5
            floor_patch(tiles[(7 * i + j * j + j // 3) % 4], x + .008, x + .492,
                        z + .008, z + .492, .006)
    for j in range(4):
        z = front + 1.25 + 2.5 * j
        for a, b in zip((-11.64, -6.5, 5.5), (-6.5, 5.5, 11.64)):
            floor_patch(lane, a, b, z - .095, z + .095, .017)
        for end in (-1, 1):
            x = end * 11.64
            floor_patch(lane, x - .085, x + .085, z - .47, z + .47, .023)
            m.box(lane, (end * 12.477, deck - .88, z), (.045, .79, .16))
            m.box(lane, (end * 12.455, deck - .82, z), (.044, .15, .81))
    for material, inset, width, h0, h1 in (
            (green, .016, .070, deck - .45, deck - .29),
            (mint, .029, .078, deck - .29, deck - .16),
            (white, .088, .40, deck - .125, deck + .059),
            (dark, -.33, .072, deck + .002, deck + .012)):
        band(material, -half_length + inset, half_length - inset,
             front + inset, back - inset, width, h0, h1)

    def wave(x, z):
        return x, deck - .236 + .008 * sin(.63 * x + 1.8 * z) + .004 * cos(2 * x - z), z

    for i in range(22):
        a, b = -12.50 + 25 * i / 22, -12.50 + 25 * (i + 1) / 22
        for j in range(10):
            za, zb = front + j, front + j + 1
            m.quad(water, wave(a, za), wave(a, zb), wave(b, zb), wave(b, za))
    for x in (-9.05, 7.72):
        for xx in (x - .27, x + .27):
            profile = [(front - .68, deck + .02), (front - .68, deck + .51),
                       (front - .58, deck + .69), (front - .36, deck + .73),
                       (front - .18, deck + .64), (front + .18, deck + .24),
                       (front + .18, deck - 1.11)]
            for a, b in zip(profile, profile[1:]):
                m.beam(steel, (xx, a[1], a[0]), (xx, b[1], b[0]), .060)
            m.cyl(steel, (xx, deck + .022, front - .68), .11, .043, 12)
        for h in (-.88, -.55, -.22):
            m.box(steel, (x, deck + h, front + .18), (.55, .065, .105))

    # A continuous fan roof hangs over fourteen individual recessed changing doors.
    def plan(t, r):
        return (18.35 + r) * sin(t), cz + (12.0 + r) * cos(t)

    def xyz(t, r, h):
        x, z = plan(t, r)
        return x, deck + h, z

    start, stop, bays = radians(-100), radians(100), 14
    angles = [start + (stop - start) * i / bays for i in range(bays + 1)]
    fine = [start + (stop - start) * i / (bays * 3) for i in range(bays * 3 + 1)]

    def roof(section, edges):
        for a, b in zip(fine, fine[1:]):
            for i, mat in enumerate(edges):
                j = (i + 1) % len(section)
                m.quad(mat, xyz(a, *section[i]), xyz(a, *section[j]),
                       xyz(b, *section[j]), xyz(b, *section[i]))
        for t, reverse in ((start, True), (stop, False)):
            cap = [xyz(t, *point) for point in (section[::-1] if reverse else section)]
            for i in range(1, len(cap) - 1):
                m.tri(white, cap[0], cap[i], cap[i + 1])

    roof([(-.46, 2.60), (-.49, 2.76), (-.41, 2.92), (2.98, 3.12), (2.98, 2.91)],
         [green, white, sand, white, redwood])
    roof([(2.69, 3.53), (2.65, 3.68), (2.73, 3.82), (6.59, 3.24), (6.59, 3.03)],
         [green, white, copper, seam, cast])
    for i in range(bays * 2 + 1):
        t = start + (stop - start) * i / (bays * 2)
        m.beam(seam, xyz(t, 2.75, 3.832), xyz(t, 6.56, 3.258), .048)
    for i, (a, b) in enumerate(zip(angles, angles[1:])):
        p, q = plan(a, 2.71), plan(b, 2.71)
        dx, dz = q[0] - p[0], q[1] - p[1]
        length = hypot(dx, dz)
        ux, uz, yaw = dx / length, dz / length, -degrees(atan2(dz, dx))

        def cabin(mat, u, h, out, width, height, depth):
            m.box(mat, (p[0] + ux * u - uz * out, deck + h, p[1] + uz * u + ux * out),
                  (width, height, depth), yaw)

        door = length * (.41 if i % 2 == 0 else .59)
        for lo, hi in ((0, door - .60), (door + .60, length)):
            cabin(mint, (lo + hi) / 2, .47, 0, hi - lo, .94, .22)
            cabin(white, (lo + hi) / 2, 1.95, 0, hi - lo, 2.02, .22)
            cabin(green, (lo + hi) / 2, .98, -.015, hi - lo, .082, .25)
        cabin(white, door, 2.68, 0, 1.20, .58, .22)
        for side in (-1, 1):
            cabin(green, door + .555 * side, 1.18, .07, .096, 2.36, .44)
        cabin(green, door, 2.365, .07, 1.20, .105, .44)
        cabin(redwood if i % 4 in (0, 3) else green, door, 1.165, .20, 1.04, 2.30, .11)
        cabin(dark, door, 1.90, .131, .72, .46, .06)
        for n in range(4):
            cabin(mint, door, 1.72 + n * .119, .100, .75, .052, .07)
        cabin(steel, door + .40, 1.05, .092, .15, .076, .13)
        cabin(white, door, .034, -.13, 1.24, .066, .69)
        cabin(reeded, length / 2, 3.30, .24, length, .66, .16)
        for u in (.09, length / 2):
            cabin(green, u, 3.30, .10, .088, .61, .095)
        if i % 2 == 0:
            u = (door + .61 + length) / 2
            width = min(1.64, length - door - .77)
            cabin(redwood, u, .51, -.51, width, .13, .52)
            for sign in (-1, 1):
                cabin(cast, u + sign * .32 * width, .25, -.49, .16, .50, .41)

        rear_a, rear_b = plan(a, 6.06), plan(b, 6.06)
        for mat, lo, hi, thickness in ((white, 0, 2.07, .30), (reeded, 2.07, 2.70, .16),
                                       (mint, 2.70, 3.15, .30)):
            along(mat, rear_a, rear_b, deck + lo, deck + hi, thickness)
        m.beam(white, xyz(a, 6.06, 2.04), xyz(a, 6.06, 2.74), .24)
        for r0, r1, mat in ((-.08, .08, green), (.08, .21, mint), (.21, 2.72, paving)):
            for seg in range(3):
                t0, t1 = a + (b - a) * seg / 3, a + (b - a) * (seg + 1) / 3
                m.quad(mat, xyz(t0, r0, .015), xyz(t0, r1, .015),
                       xyz(t1, r1, .015), xyz(t1, r0, .015))
    for i, t in enumerate(angles):
        base = plan(t, .12)
        tx, tz = 18.47 * cos(t), -12.12 * sin(t)
        norm = hypot(tx, tz)
        ux, uz = tx / norm, tz / norm

        def post(u, h, d):
            return base[0] + u * ux - d * uz, deck + h, base[1] + u * uz + d * ux

        levels = [(0, .31, .33), (.78, .31, .33), (.87, .33, .35),
                  (1.84, .25, .26), (2.13, .34, .27), (2.45, .68, .28), (2.72, 1.01, .32)]
        for (h, w, d), (hh, ww, dd), mat in zip(levels, levels[1:], (green, mint, white, white, white, white)):
            for u, v, uu, vv in ((-1, -1, 1, -1), (1, -1, 1, 1),
                                 (1, 1, -1, 1), (-1, 1, -1, -1)):
                m.quad(mat, post(u*w, h, v*d), post(u*ww, hh, v*dd),
                       post(uu*ww, hh, vv*dd), post(uu*w, h, vv*d))
        m.quad(mint, post(0, .63, -.336), post(.139, .46, -.336),
               post(0, .29, -.336), post(-.139, .46, -.336))
        along(white, plan(t, 2.82), plan(t, 6.06), deck + .01, deck + 3.12, .17)
        if i in (0, bays):
            along(green, plan(t, 2.67), plan(t, 6.16), deck + .01, deck + .89, .26)
            along(mint, plan(t, 2.67), plan(t, 6.16), deck + .89, deck + 1.01, .27)

    # The reinforced diving stand forks under its cantilever. An open oculus
    # lightens the tall wind cheek behind the landing.
    spine = [(14.39, 0), (15.58, 0), (15.14, 1.28), (14.80, 2.05), (15.59, 2.22),
             (15.59, 2.44), (9.38, 2.44), (9.38, 2.29), (10.81, 2.16),
             (12.07, 1.89), (12.97, 1.43), (13.73, .81)]
    for z in (-2.02, -.37):
        m.profile(white, [(x, deck + h) for x, h in spine], z, z + .27)
    m.prism(white, rounded(9.27, 16.19, -2.31, .14, .26), deck + 2.42, deck + 2.62)
    m.prism(mint, rounded(9.34, 16.09, -2.25, .07, .21), deck + 2.62, deck + 2.68)
    m.box(green, (10.67, deck + 2.69, -1.12), (2.48, .020, .76))
    levels = [(0, 15.18, 17.07), (.88, 14.96, 17.01), (2.48, 14.48, 16.77),
              (3.14, 14.31, 16.45), (3.49, 14.20, 16.24), (3.93, 14.08, 15.96),
              (4.37, 13.99, 15.64), (4.72, 13.94, 15.36), (5.20, 13.86, 14.88),
              (5.67, 13.80, 14.34), (5.89, 13.84, 13.99)]
    def fin_section(h, left, right):
        if 3.14 <= h <= 4.72:
            middle = left + .50 * (right - left)
            radius = .43 * max(0, 1 - ((h - 3.93) / .79) ** 2) ** .5
            return [(left, middle - radius), (middle + radius, right)]
        middle = (left + right) / 2
        return [(left, middle), (middle, right)]
    for (h, left, right), (n, l2, r2) in zip(levels, levels[1:]):
        for (a, b), (c, d) in zip(fin_section(h, left, right), fin_section(n, l2, r2)):
            m.profile(red, [(a, deck + h), (b, deck + h), (d, deck + n), (c, deck + n)], .15, .59)
    stair_x, stair_z, stair_run, risers = 15.31, -7.09, 4.81, 16
    for i in range(risers):
        y = deck + 2.68 * (i + 1) / risers
        z = stair_z + stair_run * (i + .5) / risers
        m.box(white, (stair_x, y - .075, z), (1.42, .15, stair_run / risers + .018))
    for d in (-.60, .60):
        x = stair_x + d
        a, b = (x, deck + .11, stair_z), (x, deck + 2.68, stair_z + stair_run)
        m.beam(green, (x, deck + .018, stair_z), (x, deck + 2.46, stair_z + stair_run), .13, .19)
        rail(a, b, 5)
    for z, end in ((-2.22, stair_x - .61), (.06, 14.62)):
        rail((10.91, deck + 2.68, z), (end, deck + 2.68, z), 3)
    rail((16.03, deck + 2.68, -2.21), (16.03, deck + 2.68, .09), 2)

    # Street ticket wicket and shared admission canopy beside the real stair.
    m.prism(sand, rounded(-16.65, -3.49, -19.77, -11.40, .54), 0, .12)
    m.prism(green, rounded(-16.0, -10.11, -18.85, -11.49, .53), .12, 1.10)
    m.prism(white, rounded(-16.07, -10.03, -18.91, -11.46, .59), 1.10, 1.23)
    m.box(white, (-13.05, 2.09, -13.27), (5.81, 1.82, 3.53))
    m.box(redwood, (-13.0, 1.83, -15.078), (3.92, 1.15, .11))
    m.box(shadow, (-13.0, 2.20, -15.17), (2.67, .40, .11))
    m.sign("ADMISSION", (-13.0, 2.20, -15.237), 2.34, .26)
    for x in (-15.59, -14.10, -12.62, -10.47):
        m.box(dark, (x, 2.10, -18.54), (.084, 1.80, .11))
    m.box(clear, (-13.03, 2.14, -18.53), (5.22, 1.74, .050))
    for x in (-15.84, -10.25):
        m.box(clear, (x, 2.14, -16.78), (.045, 1.74, 3.45))
        m.box(dark, (x, 2.10, -16.83), (.11, 1.82, .083))
    m.box(dark, (-13.03, 2.72, -18.57), (5.27, .066, .11))
    m.box(redwood, (-12.7, 1.245, -18.88), (3.35, .074, .57))
    m.prism(white, rounded(-16.23, -9.93, -19.07, -11.37, .71), 2.99, 3.24)
    cap = rounded(-16.54, -3.57, -19.35, -16.78, .76)
    m.prism(white, cap, 3.24, 3.41)
    m.prism(green, cap, 3.41, 4.13)
    m.prism(white, rounded(-16.63, -3.48, -19.42, -16.70, .81), 4.13, 4.25)
    m.sign("PALISADE  BATHS", (-10.09, 3.77, -19.369), 10.02, .56)
    for x in (-15.60, -4.11):
        m.cyl(green, (x, 1.69, -17.32), .14, 3.14, 14)
    count, run, start_z, left, right = 21, .347, street - 21 * .347, -9.81, -3.40
    for i in range(count):
        height = (deck - .12) * (i + 1) / count
        m.box(sand, ((left + right) / 2, .12 + height / 2, start_z + run * (i + .5)),
              (right - left, height, run))
    for x in (left + .14, right - .14):
        rail((x, .12 + (deck - .12) / count, start_z + .15), (x, deck, street), 6, metal=dark)

    # The street ramp doubles back in front of the tank. The east landing also
    # shelters the plant intakes. Both runs meet level landings at their ends.
    x0, x1, mid = -1.60, 20.25, (deck + .16) / 2
    for za, zb, y0, y1 in ((-17.91, -16.01, .16, mid), (-14.44, -12.54, deck, mid)):
        m.profile(cast, [(x0, y0 - .135), (x1, y1 - .135), (x1, y1), (x0, y0)], za, zb)
        for z in (za + .07, zb - .07):
            m.profile(white, [(x0, y0), (x1, y1), (x1, y1 + .11), (x0, y0 + .11)], z - .07, z + .07)
            rail((x0, y0 + .09, z), (x1, y1 + .09, z), 10, metal=dark)
        for i in range(1, 5):
            x = x0 + i * (x1 - x0) / 5
            top = y0 + (y1 - y0) * i / 5 - .13
            m.box(cast, (x, top / 2, (za + zb) / 2), (.33, top, 1.41))
    m.box(cast, (x1 + 1.07, mid - .10, -15.225), (2.14, .20, 5.37))
    m.box(cast, (x1 + 1.18, (mid - .20) / 2, -15.2), (.42, mid - .20, 4.17))
    rail((x1 + 2.06, mid, -17.86), (x1 + 2.06, mid, -12.59), 3, metal=dark)
    for z in (-17.84, -12.61):
        rail((x1, mid, z), (x1 + 2.06, mid, z), 1, metal=dark)
    m.box(sand, (-2.50, .070, -16.96), (1.80, .14, 1.90))
    m.box(sand, (-2.50, deck - .091, -12.94), (1.80, .182, 3.02))
    rail((-3.34, deck, -14.37), (-3.34, deck, -11.52), 2, metal=dark)
    rail((-3.34, deck, -14.37), (x0, deck, -14.37), 1, metal=dark)
    for a, b in ((-22.19, left), (x0, 22.16)):
        rail((a, deck, street + .12), (b, deck, street + .12), ceil((b - a) / 2.30), metal=dark)
    for sign in (-1, 1):
        rail((sign * 22.20, deck, street + .11), (sign * 24.97, deck, -8.64), 2, metal=dark)
        rail((sign * 24.97, deck, -8.64), (sign * 24.97, deck, -4.18), 2, metal=dark)

    for a, b in ((-22.30, left), (left, right)):
        along(cast, (a, street), (b, street), .13, deck - .21, .22)
    bay = (22.30 - right) / 5
    for i in range(5):
        x = right + (i + .5) * bay
        for mat, y, h in ((cast, .68, 1.10), (white, 3.01, 1.17)):
            m.box(mat, (x, y, street), (bay, h, .24))
        for side in (-1, 1):
            m.box(cast, (x + side * (bay / 2 - .22), 1.84, street), (.44, 1.27, .32))
        m.box(shadow, (x, 1.83, street + .33), (bay - .47, 1.31, .13))
        for j in range(4):
            m.box(seam, (x, 1.36 + j * .29, street + .08), (bay - .81, .10, .21))
    for z in (-8.60, -5.60, -2.25):
        m.box(cast, (25.10, 1.86, z), (.31, 3.45, .32))
    m.box(white, (25.10, 3.22, -5.45), (.41, .70, 6.46))
    m.box(shadow, (22.98, 1.54, -5.40), (.24, 2.84, 6.57))
    for z in (-8.61, -2.22):
        m.box(cast, (24.08, 1.73, z), (2.25, 3.18, .20))
    m.box(green, (24.71, 1.47, -7.12), (.13, 2.65, 2.73))
    for z in (-7.82, -6.41):
        m.box(dark, (24.80, 1.53, z), (.072, 1.84, 1.06))
        for j in range(7):
            m.box(copper, (24.866, .75 + j * .26, z), (.12, .11, 1.12))
    for z in (-4.68, -3.31):
        m.cyl(mint, (24.15, .89, z), .51, 1.36, 16)
        m.cyl(mint, (24.15, 1.70, z), .51, .26, 16, .34)
        for h in (.46, 1.36):
            m.cyl(steel, (24.15, h, z), .526, .07, 16)
        m.beam(dark, (24.15, 1.79, z), (24.15, 2.16, z), .13)
    m.beam(dark, (24.15, 2.16, -5.42), (24.15, 2.16, -3.21), .15)
    m.box(green, (25.33, 3.21, -5.47), (.093, .52, 4.45))
    m.sign("FILTRATION", (25.388, 3.21, -5.47), 3.49, .33, -90)
    m.box(sand, (25.67, .075, -5.39), (1.28, .15, 6.78))

    # One line of backstroke pennants leaves the diving approach clear.
    def flagpoint(t):
        return -7.32, deck + 2.02 - .76 * t * (1 - t), front - .77 + 11.56 * t

    for t in (0, 1):
        x, y, z = flagpoint(t)
        m.cyl(steel, (x, (deck + y) / 2, z), .037, y - deck, 10)
    for i in range(12):
        a, b = flagpoint(i / 12), flagpoint((i + 1) / 12)
        m.beam(dark, a, b, .020)
        p, q = flagpoint((i + .17) / 12), flagpoint((i + .83) / 12)
        tip = (p[0] + .061, (p[1] + q[1]) / 2 - .32, (p[2] + q[2]) / 2)
        cloth = (red, white, green, white)[i % 4]
        m.tri(cloth, p, tip, q)
        m.tri(cloth, q, tip, p)
