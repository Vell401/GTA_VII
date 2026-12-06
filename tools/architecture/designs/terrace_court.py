"""Mirador Terraces, a hillside of apartments and communal olive gardens."""

from math import cos, hypot, sin, tau
from random import Random


TITLE = "Башня Mirador Terraces"
CATEGORY = "Высотка"


def build(m):
    shell = m.mat("Mirador oyster precast", "#eee1c8", .73, finish="concrete")
    sandstone = m.mat("Sandstone end walls", "#c5ac8d", .78, finish="concrete")
    deck = m.mat("Buff terrace pavers", "#bea886", .82, finish="concrete")
    plaster = m.mat("Warm chalk render", "#ddcdb5", .83, finish="plaster")
    cedar = m.mat("Cinnamon cedar", "#ac7049", .63, finish="wood")
    beamwood = m.mat("Oiled pergola timber", "#865433", .62, finish="wood")
    frame = m.mat("Dark bronze joinery", "#414744", .39, .46)
    bronze = m.mat("Satin brass", "#ae926d", .40, .52)
    clay = m.mat("Ochre garden ceramic", "#af7050", .71)
    shadow = m.mat("Loggia shadow joints", "#3b4e50", .57)
    glass = (m.mat("Pacific gray glass", "#4d7376", .24, .32),
             m.mat("Sea blue glass", "#43656e", .25, .31),
             m.mat("Eucalyptus glass", "#678482", .28, .27))
    linen = m.mat("Linen behind sliding glass", "#b3b0a1", .49, .11)
    clear = m.mat("Sheltered lobby glazing", "#b8d3ce", .22, .10, alpha=.24)
    stair_glass = m.mat("Green channel glazing", "#7dada9", .22, .17, alpha=.43)
    guard_glass = m.mat("Balcony safety glazing", "#a9c5bb", .26, .12, alpha=.32)
    soil = m.mat("Garden soil", "#665749", .99)
    bark = m.mat("Olive bark", "#766749", .93)
    leaves = (m.mat("Coastal olive", "#687947", .92),
              m.mat("Sage leaves", "#819261", .91),
              m.mat("Sunlit olive", "#919d65", .90),
              m.mat("Deep olive", "#53694a", .93))
    fabric = m.mat("Sand canvas", "#e7d8b8", .92)
    light = m.mat("Warm soffit light", "#ffe4ae", .43, emission=.56)

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def point(a, b, t, out=0):
        dx, dz = b[0] - a[0], b[1] - a[1]
        d = out / hypot(dx, dz)
        return a[0] + dx * t + dz * d, a[1] + dz * t - dx * d

    def field(mat, a, b, lo, hi, u=0, v=1, out=0):
        x, z = point(a, b, u, out)
        xx, zz = point(a, b, v, out)
        m.quad(mat, (x, lo, z), (x, hi, z), (xx, hi, zz), (xx, lo, zz))

    def bar(mat, a, b, y, depth, height):
        m.beam(mat, (a[0], y, a[1]), (b[0], y, b[1]), depth, height)

    def blade(mat, a, b, t, width, reach, lo, hi):
        half = width / (2 * hypot(b[0] - a[0], b[1] - a[1]))
        plan = [point(a, b, t + along, out)
                for along, out in ((-half, -.05), (half, -.05), (half, reach), (-half, reach))]
        m.prism(mat, plan, lo, hi)

    west, rear = -20.45, 11.25
    base, pitch = 5.85, 3.64
    tiers = ((22.0, -12.60, 4), (15.2, -11.85, 4), (8.4, -10.90, 3),
             (1.6, -9.55, 3), (-5.2, -8.05, 3))

    def plan(l, r, f, b, cut):
        return [(l, f), (r - cut, f), (r, f + cut), (r, b), (l, b)]

    def plate(r, f, y, depth):
        # A bevel beneath the cantilever catches light below its pale fascia.
        contours = [plan(west + inset, r - inset, f + inset, rear - inset, 1.90)
                    for inset in (.14, 0, .032)]
        rings = [[(x, h, z) for x, z in contour]
                 for contour, h in zip(contours, (y - depth, y - depth + .105, y))]
        for mat, low, high in zip((sandstone, shell), rings, rings[1:]):
            for i in range(len(low)):
                j = (i + 1) % len(low)
                m.quad(mat, low[i], high[i], high[j], low[j])
        for i in range(1, len(rings[0]) - 1):
            m.tri(cedar, rings[0][0], rings[0][i], rings[0][i + 1])
            m.tri(deck, rings[2][0], rings[2][i + 1], rings[2][i])

    def guard(a, b, y, ytop=1.09):
        length = hypot(b[0] - a[0], b[1] - a[1])
        spans = max(1, round(length / 2.45))
        bar(sandstone, a, b, y + .14, .21, .28)
        bar(frame, a, b, y + ytop, .09, .09)
        for k in range(spans):
            field(guard_glass, a, b, y + .27, y + ytop - .035,
                  k / spans + .022 / length, (k + 1) / spans - .022 / length)
        # A continuous base shoe holds the glass. The cap meets a brass
        # standard at each change of direction.
        m.box(bronze, (a[0], y + (ytop + .27) / 2, a[1]), (.085, ytop - .27, .085))

    def guard_deck(r, f, y, return_x):
        rim = plan(west + .13, r - .13, f + .13, rear - .13, 1.83)
        outer = [(-14.65, rim[0][1]), *rim[1:4], (return_x, rim[3][1])]
        for a, b in zip(outer, outer[1:]):
            guard(a, b, y)

    def leaf_cluster(x, y, z, rx, ry, rz, rng, tone):
        # The offset, unequal rings give each olive a wind-pruned outline.
        phase = rng.random() * tau
        rings = []
        for dy, radius, twist in ((-.43, .76, .13), (.19, 1, 0), (.69, .66, -.12)):
            ring = []
            for i in range(7):
                angle = phase + tau * i / 7 + twist
                radius_i = radius * rng.uniform(.87, 1.12)
                ring.append((x + rx * radius_i * cos(angle), y + ry * (dy + rng.uniform(-.10, .10)),
                             z + rz * radius_i * sin(angle)))
            rings.append(ring)
        for i in range(7):
            j = (i + 1) % 7
            m.tri(leaves[3], (x, y - ry * .78, z), rings[0][i], rings[0][j])
            for h in range(2):
                m.quad(leaves[tone if h else 0], rings[h][i], rings[h + 1][i],
                       rings[h + 1][j], rings[h][j])
            m.tri(leaves[tone], (x + .16 * rx, y + ry, z), rings[2][j], rings[2][i])

    def trough(x, y, z, w, d, h):
        m.box(clay, (x, y + h / 2, z), (w, h, d))
        m.quad(soil, (x - w / 2 + .12, y + h + .006, z - d / 2 + .12),
               (x - w / 2 + .12, y + h + .006, z + d / 2 - .12),
               (x + w / 2 - .12, y + h + .006, z + d / 2 - .12),
               (x + w / 2 - .12, y + h + .006, z - d / 2 + .12))

    def olive(x, y, z, scale, seed):
        rng = Random(seed)
        s = scale
        def branch_point(u, v, w):
            return x + u * s, y + v * s, z + w * s
        fork = branch_point(-.20, 1.45, .05)
        m.beam(bark, branch_point(0, -.02, 0), fork, .23 * s, .20 * s)
        for i, (dx, dy, dz) in enumerate(((-1.07, 2.37, -.35), (.76, 2.81, -.48),
                                           (.30, 2.58, .92), (-.41, 3.20, .18))):
            elbow = branch_point(dx * .65, dy - .60, dz * .60)
            end = branch_point(dx, dy, dz)
            m.beam(bark, fork, elbow, .14 * s, .15 * s)
            m.beam(bark, elbow, end, .095 * s)
            leaf_cluster(*end, 1.12 * s, (.79 if i == 3 else .92) * s,
                         rng.uniform(.94, 1.14) * s, rng, 1 if i % 3 else 2)

    def bench(x, y, z, length, back=True):
        for dx in (-length * .34, length * .34):
            m.box(frame, (x + dx, y + .20, z), (.16, .40, .55))
        m.box(cedar, (x, y + .445, z), (length, .13, .70))
        if back:
            m.box(fabric, (x, y + .77, z + .265), (length, .52, .13))

    def pergola(x, y, z, w, d):
        h = 2.88
        for side in (-1, 1):
            xx = x + side * (w / 2 - .22)
            for end in (-1, 1):
                m.box(beamwood, (xx, y + h / 2, z + end * (d / 2 - .24)), (.20, h, .20))
            m.box(beamwood, (xx, y + h, z), (.23, .29, d + .15))
        count = round(d / .74) + 1
        for i in range(count):
            zz = z - d / 2 + d * i / (count - 1)
            m.box(cedar, (x, y + h + .19, zz), (w + .28, .25, .34))
        bench(x, y, z + .86, w * .62)
        m.box(bronze, (x, y + .34, z - .29), (.35, .68, .68))
        m.box(deck, (x, y + .73, z - .29), (w * .57, .10, .98))

    def garden(r, f, next_r, y, index):
        x = (r + next_r) / 2
        tree_z, arbor_z = ((f + 5.15, 5.05) if index % 2 == 0 else (5.20, f + 5.35))
        trough(x, y, tree_z, 3.85, 4.20, .68)
        olive(x, y + .68, tree_z, 1.02 + .12 * (index % 2), 901 + index)
        pergola(x, y, arbor_z, 4.58, 5.65 - .50 * (index % 2))
        # A lower herb bed and seat wall stay below the crowns at the outer edge.
        hx = r - .80
        trough(hx, y, .05, 1.06, 3.45, .57)
        rng = Random(213 + index)
        for i in range(3):
            leaf_cluster(hx, y + .83, -.99 + 1.05 * i, .45, .38, .61, rng, (1, 0, 2)[i])

    # A shallow front portico shelters the public lobby. Its glazed door is
    # recessed again behind the sidelights, with the reception visible beyond.
    plinth = plan(-21.55, 22.52, -14.42, 11.74, 2.46)
    m.prism(sandstone, plinth, 0, .20)
    block(deck, -7.65, 3.24, 0, .10, -16.14, -14.42)
    block(deck, -7.35, 2.94, .10, .20, -15.68, -14.42)
    block(sandstone, -19.84, 20.25, .20, base - .65, -2.80, 10.64)
    block(plaster, -19.84, 20.25, .20, base - .65, -3.04, -2.79)
    block(cedar, -7.85, 1.55, .22, 4.72, -3.19, -3.03)
    block(beamwood, -5.84, -.36, .20, 1.23, -6.32, -5.34)
    block(deck, -5.98, -.22, 1.23, 1.37, -6.43, -5.21)
    for xx in (7.2, 13.20):
        bench(xx, .20, -5.23, 3.2)
    for xa, xb in ((-19.84, -4.43), (-1.35, 20.25)):
        a, b = (xa, -9.86), (xb, -9.86)
        spans = round((xb - xa) / 2.4)
        field(clear, a, b, .20, base - .64)
        bar(frame, a, b, 2.95, .15, .12)
        for k in range(spans + 1):
            xx = xa + (xb - xa) * k / spans
            m.box(frame, (xx, 2.73, -9.88), (.10, 5.06, .16))
    for xx in (-19.84, 20.25):
        a, b = (xx, -9.86), (xx, -2.81)
        field(clear, a, b, .20, base - .65)
        bar(frame, a, b, 2.95, .15, .12)
        for zz in (-7.51, -5.16):
            m.box(frame, (xx, 2.70, zz), (.15, 5.0, .11))
    for xx in (-4.43, -1.35):
        m.box(cedar, (xx, 1.51, -9.38), (.22, 2.62, 1.09))
    block(beamwood, -4.56, -1.22, 2.76, 2.99, -10.00, -8.78)
    field(clear, (-4.43, -9.86), (-1.35, -9.86), 2.99, base - .65)
    field(clear, (-4.32, -8.92), (-1.46, -8.92), .20, 2.76)
    for xx in (-4.32, -2.89, -1.46):
        m.box(bronze, (xx, 1.48, -8.96), (.064, 2.56, .12))
    for xx in (-3.04, -2.74):
        m.box(bronze, (xx, 1.32, -9.045), (.045, .58, .08))
    block(cedar, -7.55, 3.05, 3.55, 3.73, -16.02, -9.44)
    block(frame, -7.62, 3.12, 3.73, 4.27, -16.09, -9.43)
    block(shell, -7.69, 3.19, 4.27, 4.44, -16.16, -9.39)
    m.sign("MIRADOR", (-2.03, 3.99, -16.105), 4.84, .39, color="#f4e3bf")
    for xx, zz in ((-7.03, -14.85), (2.52, -12.74)):
        m.box(bronze, (xx, 1.89, zz), (.22, 3.38, .30))
    for xx in (-5.02, -.79):
        m.box(light, (xx, 3.536, -13.1), (.12, .026, 2.21))
    for xx, zz in ((-12.4, -11.28), (6.2, -11.28), (15.55, -11.28),
                   (20.88, -7.63), (20.88, 1.15), (20.88, 8.68)):
        m.box(shell, (xx, (.20 + base - .65) / 2, zz), (.73, base - .85, .89))
    for a, b in (((20.25, -2.75), (20.25, 10.58)), ((20.18, 10.64), (-19.78, 10.64)),
                 ((-19.84, 10.58), (-19.84, -2.75))):
        n = max(2, round(hypot(b[0] - a[0], b[1] - a[1]) / 4))
        for i in range(n):
            field(glass[i % 3], a, b, .86, 4.36, (i + .13) / n, (i + .88) / n, .028)
    for x in (8.1, 16.0):
        trough(x, .20, -12.86, 4.25, 1.45, .62)
        rng = Random(int(x * 13))
        for j in range(3):
            leaf_cluster(x - 1.22 + 1.23 * j, 1.06, -12.86, .72, .46, .58, rng, j)

    # Each retreat removes one apartment bay and leaves a furnished garden.
    floor = 0
    for stage, (r, f, count) in enumerate(tiers):
        bottom = base + floor * pitch
        top = bottom + count * pitch
        wall = plan(west + .48, r - 1.92, f + 2.42, rear - .54, 1.43)
        m.prism(shadow, wall, bottom, top - .24)
        for k in range(count):
            level = floor + k
            y = base + pitch * level
            terrace = stage > 0 and k == 0
            dr, df = tiers[stage - 1][:2] if terrace else (r, f)
            plate(dr, df, y, .65 if k == 0 else .30)
            guard_deck(dr, df, y, r - 2.04)
            if terrace:
                garden(dr, df, r, y, stage - 1)
            for face, old_a in enumerate(wall):
                b = wall[(face + 1) % len(wall)]
                a = (-14.64, old_a[1]) if face == 0 else old_a
                length = hypot(b[0] - a[0], b[1] - a[1])
                bays = max(1, round(length / (5.55 if face < 3 else 4.30)))
                if face >= 3:
                    field(plaster, a, b, y, y + .79, out=.050)
                for p in range(bays):
                    u, v = p / bays, (p + 1) / bays
                    if face in (0, 2):
                        jamb = (1.0 if (p + stage) % 3 else 1.44) / length
                    else:
                        jamb = (.13 if face == 1 else .68) / length
                    sill = y + (.81 if face >= 3 else .09)
                    field(cedar if face < 3 else plaster, a, b, y, y + pitch - .25, u, u + jamb, .08)
                    split = (u + jamb + v) / 2
                    for h, (u0, v0) in enumerate(((u + jamb, split), (split, v))):
                        tone = (p * 7 + h + face + level // 3) % 7
                        pane = glass[2 if tone == 1 else 1 if tone in (3, 5) else 0]
                        field(pane, a, b, sill, y + pitch - .33,
                              u0 + .050 / length, v0 - .050 / length, .023)
                        if h == 0 and (level + p * 3 + face) % 7 == 2:
                            field(linen, a, b, sill + .20, y + pitch - .36,
                                  u0 + .066 / length, u0 + (v0 - u0) * .63, .036)
                    if face in (0, 2) and (level + p + face) % 5 == 0:
                        for slat in range(4):
                            blade(beamwood, a, b, u + (.13 + .20 * slat) / length,
                                  .10, .32, y + .23, y + pitch - .42)
                if k == 0 and face != 1:
                    for p in range(1 if face >= 3 else 0, bays + (face == 0)):
                        broad = face in (0, 2) and (p in (0, bays) or (p + stage) % 2 == 0)
                        reach = (2.31 if face == 0 else 1.80) if broad else .69 if face < 3 else .38
                        blade(shell if broad else cedar if face < 3 else sandstone, a, b,
                              p / bays, .53 if broad else .21, reach, bottom, top - .35)
        floor += count

    roof_y = base + floor * pitch
    r, f, _ = tiers[-1]
    plate(r, f, roof_y, .65)
    guard_deck(r, f, roof_y, west + .16)
    guard((west + .16, rear - .13), (west + .16, -3.05), roof_y)
    pergola(-10.01, roof_y, 4.13, 5.00, 5.36)
    trough(-9.45, roof_y, -3.02, 3.65, 3.42, .65)
    olive(-9.45, roof_y + .65, -3.02, 1.02, 1241)

    # Offset stair lantern. The two flights and their half-landing are visible
    # through the channel glass, including where the apartment front steps away.
    crown = roof_y + 4.60
    block(sandstone, -21.15, -14.84, .20, crown, -10.86, -3.24)
    block(shell, -21.33, -20.89, .20, crown + .53, -14.22, -3.17)
    block(cedar, -15.14, -14.82, .20, crown, -13.94, -10.82)
    block(glass[1], -20.89, -15.14, .21, base - .10, -13.99, -10.84)
    stair_front = -14.04

    def flight(x0, x1, y0, z0, z1):
        rise = pitch / 2
        shape = [(x0, y0 - .17), (x0, y0)]
        for j in range(10):
            height = y0 + rise * (j + 1) / 10
            shape.extend(((x0 + (x1 - x0) * j / 10, height),
                          (x0 + (x1 - x0) * (j + 1) / 10, height)))
        shape.append((x1, y0 + rise - .17))
        m.profile(deck, shape, z0, z1)
        m.beam(bronze, (x0, y0 + .94, z0 + .06), (x1, y0 + rise + .94, z0 + .06), .065)
        for t in (0, .5, 1):
            xx, yy = x0 + (x1 - x0) * t, y0 + rise * t
            m.box(frame, (xx, yy + .47, z0 + .06), (.058, .94, .058))

    for level in range(floor + 1):
        y = base + pitch * level
        if level < floor:
            flight(-19.60, -16.49, y, -13.72, -12.59)
            flight(-16.49, -19.60, y + pitch / 2, -12.47, -11.34)
            block(shell, -16.49, -15.22, y + pitch / 2 - .20, y + pitch / 2, -13.73, -11.32)
        block(shell, -20.85, -19.60, y - .20, y, -13.73, -10.78)
        high = y + pitch if level < floor else crown - .30
        field(stair_glass, (-20.89, stair_front), (-15.14, stair_front), y, high)
        block(frame, -20.89, -15.14, y - .07, y + .08, stair_front - .04, stair_front + .09)
        field(glass[1 if level % 4 else 0], (-14.82, -13.92), (-14.82, -3.32),
              y + .11, high - .14, out=.024)
    for x in (-20.85, -17.95, -15.12):
        block(bronze, x - .067, x + .067, .22, crown - .28, -14.13, -13.93)
    block(shell, -21.31, -14.66, crown - .30, crown + .19, -14.26, -3.07)
    block(frame, -19.95, -15.46, crown + .19, crown + 1.22, -10.41, -4.26)
    for z in (-9.74, -8.61, -7.48, -6.35, -5.22):
        m.box(bronze, (-15.434, crown + .72, z), (.072, .67, .18))
    block(shell, -20.10, -15.30, crown + 1.22, crown + 1.43, -10.55, -4.10)
    block(frame, -14.83, -14.72, roof_y, roof_y + 2.37, -6.21, -4.93)
    block(cedar, -14.72, -14.67, roof_y + .055, roof_y + 2.28, -6.15, -5.01)
