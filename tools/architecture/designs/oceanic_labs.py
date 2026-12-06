"""Coastal research tower with ventilated laboratory bars and public weather gardens."""

from math import ceil, cos, hypot, sin, tau


TITLE = "Башня Oceanic Labs"
CATEGORY = "Высотка"


def build(m):
    pearl = m.mat("Pearl enamel on folded aluminum", "#d9ded0", .36, .34)
    blade = m.mat("Satin celadon shade blades", "#abc2b6", .39, .42)
    aluminum = m.mat("Bead blasted marine aluminum", "#9eafad", .39, .60)
    teal = m.mat("Deep tide enamel", "#2c605e", .38, .32)
    graphite = m.mat("Graphite steel and glazing gaskets", "#364849", .47, .40)
    shade = m.mat("Recessed mineral glass spandrels", "#486b6c", .39, .26)
    glass = [m.mat("Pacific vision glass", "#67989a", .23, .42),
             m.mat("Weather glass sea green", "#588a8d", .24, .41),
             m.mat("Weather glass sky silver", "#82a4a3", .25, .39)]
    clear = m.mat("Low iron gallery glass", "#abccc9", .16, .08, alpha=.26)
    concrete = m.mat("Board cast shell concrete", "#bab9a6", .81, finish="concrete")
    paving = m.mat("Fine basalt aggregate", "#969b90", .85, finish="concrete")
    wood = m.mat("Waxed Monterey cypress", "#a57e54", .62, finish="wood")
    orange = m.mat("Vermilion marine instruments", "#d76b44", .50, .15)
    glow = m.mat("Warm opal strip lighting", "#ffe4ab", .36, emission=.55)
    soil = m.mat("Dark planter mix", "#4b5044", .95)
    greens = [m.mat("Coastal myrtle shaded foliage", "#486b53", .85),
              m.mat("Coastal myrtle sunlit foliage", "#6e8b64", .84)]

    def plate(x0, x1, z0, z1, edge=0):
        x0, x1, z0, z1 = x0 - edge, x1 + edge, z0 - edge, z1 + edge
        return [(x0 + 1.4, z0), (x1 - 2.25, z0), (x1, z0 + 2.25),
                (x1, z1 - .9), (x1 - .9, z1), (x0 + 1.8, z1),
                (x0, z1 - 1.8), (x0, z0 + 1.4)]

    def rail(a, b, deck):
        dx, dz = b[0] - a[0], b[1] - a[1]
        for lift, width in ((.47, .048), (1.08, .10)):
            m.beam(aluminum, (a[0], deck + lift, a[1]),
                   (b[0], deck + lift, b[1]), width)
        count = ceil(hypot(dx, dz) / 2.55)
        for i in range(count):
            m.box(graphite, (a[0] + dx * i / count, deck + .53, a[1] + dz * i / count),
                  (.075, 1.06, .075))

    def myrtle(x, y, z, seed):
        def foliage(cx, cy, cz, rx, ry, rz, turn):
            bottom, top = (cx - .12, cy - ry, cz), (cx + .12, cy + ry, cz + .05)
            rings = []
            for f, h, phase in ((.91, -.42, 0), (1.0, .35, .13)):
                ring = []
                for i in range(8):
                    angle = tau * i / 8 + turn + phase
                    r = f * (1 + .095 * sin(i * 5 + turn))
                    ring.append((cx + rx * r * cos(angle), cy + ry * (h + .09 * cos(i * 3)),
                                 cz + rz * r * sin(angle)))
                rings.append(ring)
            lo, hi = rings
            for i in range(8):
                j = (i + 1) % 8
                m.tri(greens[0], bottom, lo[i], lo[j])
                m.quad(greens[int((i + seed) % 4 == 0)], lo[i], hi[i], hi[j], lo[j])
                m.tri(greens[1], hi[i], top, hi[j])

        fork = (x + .12, y + 1.25, z)
        m.beam(wood, (x, y, z), fork, .15)
        for k in range(3):
            angle = seed + tau * k / 3
            cx, cz = x + .70 * cos(angle), z + .55 * sin(angle)
            cy = y + 2.08 + .25 * k
            m.beam(wood, fork, (cx, cy, cz), .095)
            foliage(cx, cy + .22, cz, 1.02, .78, .92, angle)

    def bed(x, y, z, seed):
        m.box(concrete, (x, y + .33, z), (5.8, .66, 1.90))
        m.box(soil, (x, y + .67, z), (5.52, .035, 1.62))
        myrtle(x - .72, y + .69, z, seed)
        for j in range(3):
            cx = x + .68 + j * .70
            for k in range(7):
                angle = tau * k / 7 + j * .39
                dx, dz = .39 * cos(angle), .39 * sin(angle)
                root = (cx, y + .68, z + .08 * j)
                left = (cx - dz * .22, y + .89, root[2] + dx * .22)
                right = (cx + dz * .22, y + .89, root[2] - dx * .22)
                tip = (cx + dx, y + 1.15 + .09 * (k % 3), root[2] + dz)
                m.tri(greens[0], root, left, tip)
                m.tri(greens[1], root, tip, right)

    # The loggia is cut on the diagonal. Its opening shifts west on the far
    # side so that the passage also reads in the front-right street view.
    street = (-26.5, 26.5, -12.0, 12.0)
    m.prism(paving, plate(*street, .55), 0, .16)
    for offset in (-4.65, 4.65):
        m.beam(pearl, (5.40 + offset, .166, -12.45), (-5.40 + offset, .166, 12.45),
               .115, .022)
    for z in (-8.30, -.15, 8.15):
        center = -.44 * z
        for side in (-1, 1):
            x = center + side * 6.29
            m.box(graphite, (x, .33, z), (.95, .34, 1.40))
            m.beam(concrete, (x, .45, z), (x + side * .56, 6.78, z), .86, 1.23)
            m.box(aluminum, (x + side * .56, 6.86, z), (1.12, .23, 1.52))
        m.beam(wood, (center - 6.85, 6.96, z), (center + 6.85, 6.96, z), .39, .31)
        m.box(glow, (center, 6.78, z), (5.52, .045, .12))

    # Public collection gallery to the west, receiving and instrument shop to the east.
    west = [(-24.4, -7.7), (-22.0, -7.7), (-22.0, 1.2), (-7.15, 1.2),
            (-10.9, 10.1), (-24.4, 10.1)]
    east = [(9.44, -7.1), (23.75, -7.1), (23.75, 9.40), (2.18, 9.40)]
    m.prism(concrete, west, .16, 7.12)
    m.prism(concrete, east, .16, 7.12)
    m.box(graphite, (-12.35, 3.50, -7.78), (19.16, .19, .23))
    for left, right in ((-21.92, -15.52), (-12.35, -2.91)):
        count = round((right - left) / 2.7)
        for i in range(count):
            a, b = left + (right-left)*i/count, left + (right-left)*(i+1)/count
            m.box(clear, ((a + b)*.5, 3.61, -7.70), (b-a-.10, 6.88, .055))
            m.box(graphite, (a, 3.61, -7.73), (.10, 6.9, .18))
        m.box(graphite, (right, 3.61, -7.73), (.10, 6.9, .18))
    for x in (-15.50, -12.38):
        m.box(wood, (x, 1.55, -7.13), (.23, 2.78, 1.26))
    m.box(wood, (-13.94, 2.97, -7.14), (3.40, .19, 1.28))
    m.box(clear, (-13.94, 5.05, -7.70), (3.03, 3.98, .055))
    for x in (-14.69, -13.19):
        m.box(clear, (x, 1.53, -6.58), (1.42, 2.68, .065))
        m.box(aluminum, (x, .50, -6.64), (1.43, .28, .065))
    for x in (-15.44, -13.94, -12.44):
        m.box(graphite, (x, 1.55, -6.61), (.075, 2.72, .10))
    for x in (-14.09, -13.79):
        m.box(orange, (x, 1.47, -6.70), (.055, .65, .072))
    # The clear side of the gallery follows the west return of the passage.
    near, far = (-2.91, -7.70), (-7.15, 1.2)
    for i in range(4):
        u, v = i / 4, (i + 1) / 4
        ax, az = near[0] + u*(far[0]-near[0]), near[1] + u*(far[1]-near[1])
        bx, bz = near[0] + v*(far[0]-near[0]), near[1] + v*(far[1]-near[1])
        m.quad(clear, (ax, .20, az), (ax, 7.05, az), (bx, 7.05, bz), (bx, .20, bz))
        m.box(graphite, (ax, 3.61, az), (.11, 6.9, .13))
    m.box(teal, (-10.5, 3.51, 1.16), (5.11, 4.55, .16))
    m.sign("COASTAL FIELD STATION", (-10.5, 4.60, 1.066), 4.42, .39)
    m.box(wood, (-7.55, .74, -3.50), (5.1, 1.14, 1.0))
    m.box(pearl, (-7.55, 1.34, -3.50), (5.35, .13, 1.16))
    for x, h in ((-19.8, 1.28), (-17.9, .95)):
        m.box(graphite, (x, .46, -3.12), (1.30, .58, 1.30))
        m.cyl(orange, (x, .76 + h*.5, -3.12), .43, h, 16, .25)
        m.cyl(pearl, (x, .82 + h, -3.12), .25, .12, 16)
        m.cyl(aluminum, (x, 1.18 + h, -3.12), .045, .68, 10)

    for x, w in ((10.54, 1.72), (17.07, 1.12), (22.52, 2.35)):
        m.box(concrete, (x, 3.64, -8.13), (w, 6.96, 2.09))
    for x, w in ((14.03, 4.91), (19.49, 3.41)):
        m.box(graphite, (x, 2.40, -7.22), (w, 4.47, .21))
        for j in range(11):
            m.box(aluminum, (x, .46 + .35*j, -7.355), (w-.28, .30, .095))
        m.box(teal, (x, 4.82, -8.11), (w+.06, .32, 2.05))
    m.box(teal, (16.71, 5.72, -8.78), (12.36, 1.53, .78))
    m.sign("INSTRUMENT SHOP", (16.71, 5.74, -9.186), 6.42, .56)
    for z in (-4.64, .04, 4.73):
        m.box(graphite, (23.80, 4.25, z), (.18, 3.03, 3.70))
        for j in range(5):
            m.box(blade, (24.01, 3.12 + j*.55, z), (.48, .18, 3.56))
        m.box(concrete, (24.07, 3.65, z + 2.15), (.73, 6.98, .41))
    for x in (-21.0, -17.9, 16.4, 19.5):
        m.box(teal, (x, 1.52, 10.13 if x < 0 else 9.43), (2.55, 2.72, .15))
    m.prism(graphite, plate(*street), 7.10, 7.36)
    m.prism(concrete, plate(*street, .05), 7.36, 8.55)
    m.prism(pearl, plate(*street, .12), 8.55, 8.79)
    m.prism(paving, plate(*street, -.13), 8.79, 8.91)
    m.box(teal, (-12.64, 7.96, -12.085), (17.70, .97, .15))
    m.sign("OCEANIC LABS", (-12.30, 7.96, -12.171), 10.27, .73)
    for i in range(3):
        m.box(pearl, (-19.95 + i*.27, 7.90 + .067*i, -12.17), (.13, .32 + .13*i, .07))
    for x in (-22, -9, 4, 17):
        m.box(glow, (x, 6.96, -10.38), (3.18, .07, .13))

    def wall(a, b, side, low, floors):
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dz)
        tx, tz = dx/length, dz/length
        nx, nz = tz, -tx

        def point(s, y, out):
            return (a[0] + tx*s + nx*out, y, a[1] + tz*s + nz*out)

        def panel(material, s0, s1, y0, y1, out):
            m.quad(material, point(s0, y0, out), point(s0, y1, out),
                   point(s1, y1, out), point(s1, y0, out))

        bays = max(1, round(length / 2.78))
        module = length/bays
        for i in range(floors):
            y = low + i*storey
            panel(graphite, 0, length, y+.67, y+.81, .087)
            for j in range(bays):
                s0, s1 = j*module+.065, (j+1)*module-.065
                if side in (2, 6) and j == bays//2:
                    panel(aluminum, s0, s1, y+.12, y+storey-.11, .073)
                    panel(graphite, s0+.13, s1-.13, y+1.32, y+3.26, .10)
                    for slat in range(4):
                        h = y + 1.50 + .45*slat
                        m.beam(blade, point(s0+.17, h, .22), point(s1-.17, h, .22), .18, .13)
                else:
                    phase = (side + j//3 + i//3) % 7
                    tone = 1 if phase in (2, 3) else 2 if phase == 5 else 0
                    panel(glass[tone], s0, s1, y+.83, y+storey-.14, .061)
        for j in range(1, bays):
            back = side == 4 and j % 3 == 1
            terminal = side in (2, 6)
            if back or terminal:
                depth = .56 if back else .29
                m.beam(aluminum, point(j*module, low+.22, depth*.44),
                       point(j*module, low + floors*storey-.15, depth*.44), .15, depth)

    def louver(x, z, y0, y1, lean, depth):
        # A folded blade with a bright weather edge and different coating on the return.
        fold = [(x-.12, z+.03), (x+lean-.09, z-depth),
                (x+lean+.13, z-depth+.055), (x+.13, z+.03)]
        for i, material in enumerate((pearl, pearl, blade, aluminum)):
            a, b = fold[i], fold[(i+1) % 4]
            m.quad(material, (a[0], y0, a[1]), (a[0], y1, a[1]),
                   (b[0], y1, b[1]), (b[0], y0, b[1]))
        m.quad(aluminum, *((x, y0, z) for x, z in fold))
        m.quad(pearl, *((x, y1, z) for x, z in reversed(fold)))

    def garden(bounds, upper, deck, soffit, n):
        x0, x1, z0, z1 = bounds
        u0, u1, v0, v1 = upper
        left, right = max(x0, u0), min(x1, u1)
        m.box(teal, (-1.6, (deck+soffit)*.5, .7), (7.2, soffit-deck, 5.3))
        for x in (-3.38, .2):
            m.box(aluminum, (x, deck+1.46, -1.99), (1.64, 2.85, .11))
            m.box(graphite, (x, deck+1.43, -2.056), (.045, 2.72, .028))
        for x, hand in ((left+2.85, -1), (right-2.85, 1)):
            for z in (max(z0, v0)+2.36, min(z1, v1)-2.36):
                m.box(graphite, (x, deck+.15, z), (.87, .30, 1.10))
                m.beam(pearl, (x, deck+.26, z), (x+hand*1.35, soffit, z), .76, .93)
        ring = plate(*bounds, .11)
        for a, b in zip(ring, ring[1:]+ring[:1]):
            rail(a, b, deck)
        bed(x0+5.25, deck, z0+2.10, n+1)
        bed(x1-5.0, deck, z1-2.42, n+5)
        m.box(graphite, (right-1.42, deck+.24, z0+3.47), (3.63, .47, .62))
        m.box(wood, (right-1.42, deck+.55, z0+3.47), (3.99, .16, .85))

    storey = 3.96
    tiers = [((-23.2, 17.7, -8.7, 8.8), 6), ((-15.35, 25.3, -6.80, 9.0), 6),
             ((-22.0, 18.1, -8.95, 7.35), 6), ((-12.65, 22.7, -7.30, 7.1), 5)]
    gaps = (5.40, 7.05, 5.05)
    low = 8.91
    for n, (bounds, floors) in enumerate(tiers):
        x0, x1, z0, z1 = bounds
        high = low + floors*storey
        poly = plate(*bounds)
        m.prism(shade, poly, low+.22, high-.16)
        for side, (a, b) in enumerate(zip(poly, poly[1:]+poly[:1])):
            wall(a, b, side, low, floors)
        m.prism(teal, plate(*bounds, .59), low, low+.28)
        m.prism(pearl, plate(*bounds, .67), low+.28, low+.68)
        mid = low + 3*storey
        m.prism(aluminum, plate(*bounds, .29), mid+.04, mid+.48)
        m.prism(pearl, plate(*bounds, .57), high-.65, high-.20)
        m.prism(teal, plate(*bounds, .43), high-.20, high+.035)
        m.prism(paving, plate(*bounds, .31), high+.035, high+.10)
        left, right = x0+1.58, x1-2.26
        count = round((right-left) / 2.40)
        for j in range(count+1):
            phase = sin(tau * (j+.5)/(count+1))
            louver(left+(right-left)*j/count, z0, low+.42, high-.23,
                   .67*phase, 1.08+.50*abs(phase))
        # The short east elevation exposes a service gallery at its transfer band.
        middle_z = (z0 + z1)*.5
        m.box(graphite, (x1+.63, mid+.19, middle_z), (1.57, .25, 7.0))
        walk = [(x1+.06, middle_z-3.40), (x1+1.36, middle_z-3.40),
                (x1+1.36, middle_z+3.40), (x1+.06, middle_z+3.40)]
        for a, b in zip(walk, walk[1:]):
            rail(a, b, mid+.315)
        if n < len(gaps):
            deck = high+.10
            low = deck+gaps[n]
            garden(bounds, tiers[n+1][0], deck, low, n)

    # Rooftop air-handling plant. The exhaust risers have open dark throats
    # above a common manifold; the outdoor air intake is at the opposite end.
    roof = high+.10
    parapet = plate(*tiers[-1][0], .10)
    for a, b in zip(parapet, parapet[1:]+parapet[:1]):
        m.beam(aluminum, (a[0], roof+.36, a[1]), (b[0], roof+.36, b[1]), .24, .70)
    m.box(graphite, (-3.75, roof+.28, .25), (12.73, .55, 6.35))
    m.box(aluminum, (-3.75, roof+2.15, .25), (12.20, 3.25, 6.03))
    m.box(pearl, (-3.75, roof+3.84, .25), (12.48, .23, 6.31))
    m.box(teal, (-3.8, roof+2.16, -2.80), (10.91, 2.53, .15))
    for i in range(7):
        m.box(blade, (-3.8, roof+1.05+i*.355, -2.99), (10.71, .14, .36))
    for i in range(3):
        x, z = -7.87 + i*2.85, .75
        h = (3.40, 4.75, 3.40)[i]
        m.cyl(graphite, (x, roof+4.09, z), .87, .28, 20)
        m.cyl(aluminum, (x, roof+4.23+h*.5, z), .73, h, 20, .58)
        y = roof+4.23+h
        for j in range(20):
            a, b = tau*j/20, tau*(j+1)/20
            def rim(t, radius, dy):
                return (x+radius*cos(t), y+dy, z+radius*sin(t))
            m.quad(pearl, rim(a,.58,-.06), rim(a,.68,.26), rim(b,.68,.26), rim(b,.58,-.06))
            m.quad(pearl, rim(a,.68,.26), rim(a,.48,.26), rim(b,.48,.26), rim(b,.68,.26))
            m.quad(graphite, rim(a,.48,.26), rim(a,.45,.011), rim(b,.45,.011), rim(b,.48,.26))
        m.cyl(graphite, (x, y+.008, z), .46, .01, 20)
    for x in (9.1, 14.7):
        m.box(graphite, (x, roof+.22, .25), (4.72, .44, 5.6))
        m.profile(aluminum, [(x-2.18, roof+.43), (x+2.18, roof+.43),
                             (x+2.18, roof+1.35), (x-2.18, roof+3.15)], -2.33, 2.83)
        for j in range(5):
            m.box(blade, (x-2.24, roof+.68+.43*j, .25), (.25, .15, 4.81))
