"""Point Relay municipal garage. An open precast deck and a four-turn parking helix."""

from math import cos, degrees, sin, tau


TITLE = "Паркинг Point Relay"
CATEGORY = "Инфраструктура"


def build(m):
    cast = m.mat("Point Relay sand aggregate", "#b8ab96", .85, finish="concrete")
    shell = m.mat("Warm limestone precast", "#d7cdb5", .79, finish="concrete")
    cap = m.mat("Ground cream coping", "#e7dcc1", .73)
    paving = m.mat("Graphite traffic topping", "#646965", .91)
    terracotta = m.mat("Burnished apricot breeze block", "#c17a56", .80)
    reveal = m.mat("Oxide clay reveals", "#996449", .84)
    blue = m.mat("Harbour blue vitreous enamel", "#26536a", .38, .30)
    rail = m.mat("Oxide orange handrail", "#b15c36", .42, .34)
    metal = m.mat("Satin charcoal aluminium", "#49504d", .44, .48)
    marking = m.mat("Ivory traffic paint", "#e3dcbf", .79)
    yellow = m.mat("Safety ochre", "#e3ab4f", .65)
    glass = m.mat("Blue green booth glass", "#7fada6", .22, .18, alpha=.56)
    tile = m.mat("Ivory booth enamel", "#e2d3ac", .49)
    solar = m.mat("Deep blue photovoltaic glass", "#344d5c", .29, .33)
    lamp = m.mat("Milk glass lens", "#fff1c8", .37, emission=.26)

    west, east, front, back = -29.2, 4.7, -10.6, 14.15
    floor0, rise, levels = .42, 3.48, 5
    top = floor0 + (levels - 1) * rise
    stair_e, stair_b = -22.30, -5.70
    cx, cz, inner, outer = 17.45, .55, 4.95, 12.0
    steps, opening = 48, 4
    start, stop = -opening, (levels - 1) * steps + opening

    def rectangle(x0, x1, z0, z1, clip):
        return [(x0 + clip, z0), (x1 - clip, z0), (x1, z0 + clip),
                (x1, z1 - clip), (x1 - clip, z1), (x0 + clip, z1),
                (x0, z1 - clip), (x0, z0 + clip)]

    def box_between(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def paint(x0, x1, z0, z1, y, mat=marking):
        m.quad(mat, (x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0))

    def stanchion(x, z, bottom, head, width):
        half = width / 2
        feet = [(x - half, bottom, z - half), (x + half, bottom, z - half),
                (x + half, bottom, z + half), (x - half, bottom, z + half)]
        for i in range(4):
            ax, ay, az = feet[i - 1]
            bx, by, bz = feet[i]
            m.quad(metal, (ax, ay, az), (ax, head, az), (bx, head, bz), (bx, by, bz))

    def arrow(x, z, y, dx, dz):
        shape = [(-.12, -1.02), (.12, -1.02), (.12, .13), (.47, .13),
                 (0, 1.05), (-.47, .13), (-.12, .13)]
        ring = [(x + u * dz + v * dx, z - u * dx + v * dz) for u, v in shape]
        m.prism(marking, ring, y + .009, y + .018)

    # Each landing has a full-width level merge. Quadratic easements meet the constant-grade run.
    def elevation(sample):
        turn, k = divmod(sample, steps)
        p = max(0., min(1., (k - opening) / (steps - 2 * opening)))
        ease = .075
        if p < ease:
            lift = p * p / (2 * ease)
        elif p > 1 - ease:
            lift = 1 - ease - (1 - p) ** 2 / (2 * ease)
        else:
            lift = p - ease / 2
        return floor0 + rise * (turn + lift / (1 - ease))

    def radial(k, radius, y):
        a = tau * (k % steps) / steps
        return cx - radius * cos(a), y, cz - radius * sin(a)

    def ring_point(k, radius, offset):
        return radial(k, radius, elevation(k) + offset)

    def ribbon(mat, k, r0, y0, r1, y1):
        m.quad(mat, ring_point(k, r0, y0), ring_point(k + 1, r0, y0),
               ring_point(k + 1, r1, y1), ring_point(k, r1, y1))

    def spiral_guard(k, r0, r1, height, outer_edge):
        # A battered traffic face meets the flat coping. The outside continues the slab fascia.
        bead = .10 if outer_edge else .025
        ribbon(shell, k, r0, 0, r0 + bead, height)
        ribbon(cap, k, r0 + bead, height, r1, height)
        ribbon(shell, k, r1, height, r1, 0)

    def wall_end(k, r0, r1, height, forward, bevel):
        p = [ring_point(k, r0, 0), ring_point(k, r1, 0),
             ring_point(k, r1, height), ring_point(k, r0 + bevel, height)]
        m.quad(shell, *(p if forward else reversed(p)))

    for k in range(start, stop):
        ribbon(paving, k, inner, 0, outer, 0)
        ribbon(cast, k, outer, -.35, inner, -.35)
        ribbon(cast, k, inner, -.35, inner, 0)
        ribbon(shell, k, outer, 0, outer, -.35)
        spiral_guard(k, inner, inner + .31, .87, False)
        phase = k % steps
        if opening <= phase < steps - opening:
            spiral_guard(k, outer - .44, outer, .91, True)
            if phase % 2 == 0:
                a, b = ring_point(k, outer - .16, 1.12), ring_point(k + 2, outer - .16, 1.12)
                m.beam(rail, a, b, .077)
                stanchion(a[0], a[2], a[1] - .21, a[1], .058)
            if phase == opening:
                wall_end(k, outer - .44, outer, .91, False, .10)
            if phase == steps - opening - 1:
                wall_end(k + 1, outer - .44, outer, .91, True, .10)
                x, y, z = ring_point(k + 1, outer - .16, 1.12)
                stanchion(x, z, y - .21, y, .058)
        if k % 4 in (0, 1):
            ribbon(marking, k, 8.44, .013, 8.56, .013)

    # Transverse barriers close the two actual ends of the road, clear of the merge throats.
    for k in (start, stop):
        m.beam(shell, ring_point(k, inner + .08, .28), ring_point(k, outer - .10, .28), .30, 1.26)
        m.beam(cap, ring_point(k, inner + .08, .93), ring_point(k, outer - .10, .93), .32, .055)
        wall_end(k, inner, inner + .31, .87, k == stop, .025)

    for k in (0, 5, 12, 19, 26, 33, 40, 44):
        runs = [i for i in range(start, stop + 1) if i % steps == k]
        highest = elevation(runs[-1]) - .34
        yaw = -degrees(tau * k / steps)
        for r in ((inner - .12,) if k == 0 else (inner - .12, outer - .24)):
            x, _, z = radial(k, r, 0)
            m.box(cast, (x, .135, z), (.96, .27, 1.23), yaw)
            m.box(cast, (x, (.25 + highest) / 2, z), (.57, highest - .25, .84), yaw)
        for i in runs:
            if elevation(i) > 1:
                m.beam(cast, ring_point(i, inner - .37, -.46), ring_point(i, outer - .21, -.46), .61, .26)

    # The long deck is notched around the protected dogleg stair. The throat touches the helix
    # at the very same arc samples, leaving a continuous surface at every floor.
    outline = rectangle(west, east, front, back, .38)
    upper = [(stair_e, front), *outline[1:7], (west, stair_b), (stair_e, stair_b)]
    arc = [(radial(k, outer, 0)[0], radial(k, outer, 0)[2]) for k in range(opening, -opening - 1, -1)]
    throat = [(east, arc[0][1]), *arc, (east, arc[-1][1])]
    bays = (-26.5, -19.35, -12.20, -5.05, 2.10)
    for x in bays:
        for z in (front + 1.45, back - 1.70):
            if x == bays[0] and z < 0:
                continue
            m.prism(cast, rectangle(x - .53, x + .53, z - .57, z + .57, .12), 0, .68)
            m.prism(cast, rectangle(x - .35, x + .35, z - .41, z + .41, .085), .68, top - .29)
            m.box(yellow, (x, 1.24, z), (.716, .17, .837))

    for n in range(levels):
        y = floor0 + n * rise
        plan = outline if n == 0 else upper
        m.prism(cast, plan, 0 if n == 0 else y - .34, y - .075)
        m.prism(paving, plan, y - .075, y)
        m.prism(cast, throat, y - .33, y - .075)
        m.prism(paving, throat, y - .075, y)
        for x, z in (arc[0], arc[-1]):
            m.beam(shell, (east, y + .41, z), (x, y + .41, z), .27, .82)
        # Individual spandrels expose a narrow vertical joint, a top rail and a chamfered toe.
        if n:
            for z, left in ((front, stair_e), (back, west + .33)):
                span = east - .31 - left
                count = 4 if z == front else 5
                for j in range(count):
                    x0, x1 = left + span * j / count + .037, left + span * (j + 1) / count - .037
                    profile = [(x0, y + .13), (x0 + .20, y - .09), (x1 - .20, y - .09),
                               (x1, y + .13), (x1, y + .78), (x0, y + .78)]
                    m.profile(shell, profile, z - .16, z + .16)
                    for x in (x0 + .44, x1 - .44):
                        stanchion(x, z, y + .77, y + 1.075, .071)
                    m.box(rail, ((x0 + x1) / 2, y + 1.075, z), (x1 - x0 + .032, .077, .077))
            m.box(blue, (2.76, y + .39, front - .169), (1.11, .59, .08))
            m.sign(f"{n + 1:02d}", (2.76, y + .39, front - .221), .86, .41)
            for za, zb in ((front + .24, arc[0][1]), (arc[-1][1], back - .24)):
                box_between(shell, east - .23, east + .065, y, y + .98, za, zb)
            for x in bays[1:]:
                m.box(cast, (x, y - .46, (front + back) / 2), (.50, .30, back - front - 2.0))
            for z in (front + 1.45, back - 1.70):
                left = stair_e if z < 0 else west + .39
                box_between(cast, left, east - .4, y - .60, y - .28, z - .28, z + .28)
            for x in (-16.34, -2.63):
                m.box(metal, (x, y - .397, front + 2.15), (1.86, .125, .24))
                h, z = y - .464, front + 2.15
                m.quad(lamp, (x - .85, h, z - .096), (x + .85, h, z - .096),
                       (x + .85, h, z + .096), (x - .85, h, z + .096))
        for j in range(12):
            x = -26.91 + 2.68 * j
            for z0, z1 in ((front + .44, front + 5.32), (back - 5.32, back - .44)):
                if z0 < 0 and (x < -18.4 or (not n and -17.5 < x < -2.0)):
                    continue
                paint(x - .043, x + .043, z0, z1, y + .012)
                if j < 11 and n in (0, levels - 1):
                    m.box(cast, (x + 1.34, y + .086, z0 + .91 if z0 < 0 else z1 - .91),
                          (1.45, .172, .18))
        arrow(-9.8, .15, y, 1, 0)
        arrow(-.43, 4.15, y, -1, 0)

    # Switchback stair in the screened corner. Each floor has its own east landing and rear door.
    xa, xb = -27.54, -24.44
    stair_front, stair_rear = front + .31, stair_b - .27
    midz = (stair_front + stair_rear) / 2
    for n in range(levels):
        y = floor0 + n * rise
        if n:
            box_between(shell, xb, stair_e, y - .23, y, stair_front, stair_b)
        if n == levels - 1:
            break
        half = y + rise / 2
        box_between(shell, west + .25, xa, half - .23, half, stair_front, stair_rear)
        for x0, x1, z0, z1, base in ((xb, xa, stair_front, midz - .09, y),
                                      (xa, xb, midz + .09, stair_rear, half)):
            stairs = [(x0, base - .21)]
            for j in range(10):
                h = base + (j + 1) * rise / 20
                stairs.extend(((x0 + (x1 - x0) * j / 10, h), (x0 + (x1 - x0) * (j + 1) / 10, h)))
            stairs.append((x1, base + rise / 2 - .23))
            m.profile(shell, stairs, z0, z1)
            for z in (z0 + .055, z1 - .055):
                m.beam(metal, (x0, base + 1.01, z), (x1, base + rise / 2 + 1.01, z), .064)
                for t in (0, .5, 1):
                    x, h = x0 + (x1 - x0) * t, base + rise * t / 2
                    stanchion(x, z, h + .09, h + 1.01, .050)

    # Through-cut clay units. The aperture shifts and narrows inside each block to shade its reveal.
    def block(u, y, width, height, end, reverse):
        a, b = width / 2, height / 2
        frame = [(-a, -b), (0, -b), (a, -b), (a, 0), (a, b), (0, b), (-a, b), (-a, 0)]
        opening_uv = [(-.67, -.50), (-.14, -.68), (.57, -.45), (.76, .07),
                      (.65, .49), (.14, .67), (-.57, .47), (-.77, -.04)]

        def place(p, depth):
            v, h = p
            return (west - .035 + depth, y + h, u - v) if end else (u + v, y + h, front - .09 + depth)

        front_ring = [place(p, 0) for p in frame]
        back_ring = [place(p, .34) for p in frame]
        hole = [(a * v, b * (h + reverse * .32 * v)) for v, h in opening_uv]
        lip = [place(p, 0) for p in hole]
        deep = [place((v * .88, h * .91 + .045), .34) for v, h in hole]
        for i in (0, 2, 4, 6):
            mid = i + 1
            j = (i + 2) % 8
            for edge, cutout, exterior in ((front_ring, lip, True), (back_ring, deep, False)):
                faces = ((edge[i], edge[j], cutout[mid]), (edge[j], cutout[j], cutout[mid]),
                         (edge[i], cutout[mid], cutout[i]))
                for face in faces:
                    m.tri(terracotta, *(reversed(face) if exterior else face))
        for i in range(8):
            j = (i + 1) % 8
            m.quad(reveal, lip[i], deep[i], deep[j], lip[j])

    for end, u0, u1, cols, sill in ((True, front + .19, back - .20, 11, .78),
                                     (False, west + .28, stair_e - .09, 4, 3.03)):
        crown, rows = top + 1.13, 7 if end else 8
        width, height = (u1 - u0) / cols, (crown - sill) / rows
        for j in range(cols):
            for h in range(rows):
                block(u0 + (j + .5) * width, sill + (h + .5) * height, width, height,
                      end, 1 if (j // 2 + h) % 2 == 0 else -1)
        if end:
            for z in (u0, (u0 + u1) / 2, u1):
                box_between(cast, west - .10, west + .39, 0, crown, z - .085, z + .085)
            for y in (sill, crown):
                box_between(shell, west - .14, west + .42, y - .13, y + .10, u0 - .10, u1 + .10)
        else:
            for x in (u0, u1):
                box_between(cast, x - .115, x + .115, 0, crown, front - .12, front + .47)
            for y in (sill, crown):
                box_between(shell, u0 - .13, u1 + .13, y - .14, y + .10, front - .19, front + .45)

    # Street entrance and glazed attendant booth stand on the level end of a rising apron.
    x0, x1, nose, flat = -16.55, -3.30, -17.15, -12.05
    for z0, z1, h0, h1 in ((nose, flat, .045, floor0), (flat, front, floor0, floor0)):
        p = [(x0, h0, z0), (x0, h1, z1), (x1, h1, z1), (x1, h0, z0)]
        m.quad(paving, *p)
        m.quad(cast, *((x, 0, z) for x, _, z in reversed(p)))
        for i in range(4):
            j = (i + 1) % 4
            m.quad(cast, p[j], p[i], (p[i][0], 0, p[i][2]), (p[j][0], 0, p[j][2]))
        for xx in (x0 + .32, x1 - .32):
            m.quad(yellow, (xx - .055, h0 + .013, z0), (xx - .055, h1 + .013, z1),
                   (xx + .055, h1 + .013, z1), (xx + .055, h0 + .013, z0))
    bx, bz = -9.90, -11.42
    m.prism(cap, rectangle(bx - 1.18, bx + 1.18, -13.27, -9.13, .38), .28, .64)
    kiosk = rectangle(bx - .89, bx + .89, bz - 1.18, bz + 1.18, .16)
    m.prism(blue, kiosk, .64, 1.54)
    m.prism(tile, rectangle(bx - .96, bx + .96, bz - 1.25, bz + 1.25, .17), 1.53, 1.62)
    m.prism(glass, kiosk, 1.62, 2.68)
    for x in (bx - .80, bx + .80):
        for z in (bz - 1.11, bz + 1.11):
            m.box(metal, (x, 2.15, z), (.09, 1.09, .09))
    m.prism(blue, rectangle(bx - 1.08, bx + 1.08, bz - 1.41, bz + 1.41, .24), 2.68, 2.91)
    m.box(metal, (bx, 1.75, bz + .07), (1.49, .10, .64))
    m.sign("PAY", (bx, 1.13, bz - 1.194), .75, .35)

    gatez = -14.77
    for x in (x0 + .14, x1 - .14):
        m.box(blue, (x, 1.85, gatez), (.18, 3.54, .23))
    m.box(blue, ((x0 + x1) / 2, 3.65, gatez), (x1 - x0, .29, .33))
    for x in (-15.62, -10.95):
        m.box(metal, (x, 3.165, gatez), (.046, .73, .055))
    for j in range(12):
        m.box(yellow if j % 2 == 0 else metal, (-15.74 + (j + .5) * .411, 2.77, gatez),
              (.411, .14, .14))
    m.box(blue, (-13.31, 3.80, gatez - .03), (3.99, .56, .31))
    m.sign("ENTRY  /  2.4 m", (-13.31, 3.81, gatez - .201), 3.50, .36)
    m.sign("EXIT", (-6.43, 3.66, gatez - .183), .96, .21)
    m.box(blue, (-8.74, floor0 + rise + .40, front - .215), (8.35, .76, .16))
    m.sign("POINT RELAY", (-8.74, floor0 + rise + .41, front - .308), 6.96, .53)

    # A recessed lift door and taller enamel marker give the parking structure a pedestrian address.
    tx = -20.79
    tower = rectangle(tx - 1.49, tx + 1.49, front + .38, -6.68, .14)
    m.prism(shell, tower, floor0, top + 3.08)
    m.prism(blue, rectangle(tx - 1.56, tx + 1.56, front + .28, -6.60, .15), top + 3.08, top + 3.36)
    for n in range(levels):
        y = floor0 + n * rise
        face, outward = (front + .38, -1) if n == 0 else (-6.68, 1)
        doorz = face + outward * .042
        for side in (-1, 1):
            m.box(metal, (tx + side * .425, y + 1.10, doorz), (.832, 2.20, .066))
        m.box(blue, (tx, y + 2.36, face + outward * .07), (2.03, .24, .12))
        m.box(yellow, (tx + 1.10, y + 1.07, face + outward * .06), (.12, .20, .085))
    m.box(blue, (tx, top + 1.96, front + .169), (2.62, 2.03, .27))
    m.sign("P", (tx, top + 1.97, front + .015), 1.51, 1.55)
    m.box(lamp, (tx, top + 3.00, front + .12), (2.54, .068, .18))
    for j in range(3):
        m.box(shell, (tx - 2.16, (j + 1) * .07, front - 1.01 + j * .34),
              (5.66, (j + 1) * .14, .36))
    # The last tread meets a level threshold back to the facade.
    box_between(shell, tx - 4.99, tx + .67, 0, floor0, front - .15, front + .11)

    # Only the back parking row is shaded. The front row, painted bays and circulation aisle remain open.
    for px in (-17.9, -11.80, -5.70):
        pz, y = 10.77, top + 2.96
        for x in (px - 1.83, px + 1.83):
            m.box(metal, (x, top + 1.36, pz + .28), (.14, 2.72, .17))
            m.beam(metal, (x, top + 2.24, pz + .28), (x, y - .16, pz - 1.48), .12)
            m.beam(metal, (x, top + 2.33, pz + .28), (x, y + .28, pz + 1.75), .12)
        a = (px - 2.96, y - .27, pz - 2.06)
        b = (px - 2.96, y + .28, pz + 2.13)
        c = (px + 2.96, b[1], b[2])
        d = (px + 2.96, a[1], a[2])
        ring = (a, b, c, d)
        low = [(x, h - .115, z) for x, h, z in ring]
        m.quad(solar, *ring)
        m.quad(metal, *reversed(low))
        for i in range(4):
            m.quad(cap, ring[i - 1], low[i - 1], low[i], ring[i])
        for x in (px - 1.49, px, px + 1.49):
            m.beam(metal, (x, a[1] + .013, a[2]), (x, b[1] + .013, b[2]), .037)
