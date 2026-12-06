"""A shared coastal plaza and two terraced towers linked by a glazed winter garden."""

from math import atan2, ceil, cos, degrees, hypot, pi, sin


TITLE = "Комплекс Horizon Gate"
CATEGORY = "Высотка"


def build(m):
    paver = m.mat("Basalt plaza paving", "#9d9c94", .86, finish="concrete")
    limestone = m.mat("Shell limestone", "#d0c8b3", .77, finish="concrete")
    tile = m.mat("Terrace porcelain", "#aca898", .67)
    silver = m.mat("Satin silver folded plate", "#bac6c5", .32, .62)
    champagne = m.mat("Champagne anodized aluminum", "#b89d75", .38, .52)
    bronze = m.mat("Burnished bronze returns", "#756550", .43, .47)
    rail = m.mat("Gunmetal framing", "#40525a", .38, .53)
    spandrel = m.mat("Blue ceramic shadow boxes", "#4d6671", .38, .30)
    glass = [m.mat("Seaglass curtain wall", "#638795", .22, .43),
             m.mat("Cloud silver curtain wall", "#78959d", .24, .38),
             m.mat("Harbor blue curtain wall", "#577886", .23, .42)]
    shade = m.mat("Pale recessed solar shades", "#91a4a4", .36, .28)
    clear = m.mat("Low iron foyer glass", "#acc7cc", .16, .12, alpha=.34)
    bridge_glass = m.mat("Winter garden glazing", "#83aeb5", .18, .16, alpha=.46)
    timber = m.mat("Oiled cypress", "#a47c52", .58, finish="wood")
    dark = m.mat("Recessed charcoal soffit", "#394648", .69)
    lamp = m.mat("Foyer light slots", "#ffe4b2", .38, emission=.48)
    leaves = [m.mat("Coastal blue agave", "#6e8c84", .72),
              m.mat("Sea green agave", "#496e66", .78)]

    def bar(material, a, b, y, width, height):
        dx, dz = b[0] - a[0], b[1] - a[1]
        m.box(material, ((a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2),
              (hypot(dx, dz), height, width), yaw=degrees(atan2(-dz, dx)))

    def glazing(a, b, low, high):
        m.quad(bridge_glass, (a[0], low, a[1]), (a[0], high, a[1]),
               (b[0], high, b[1]), (b[0], low, b[1]))

    def agave(x, y, z, radius):
        for i in range(10):
            angle = i * 2 * pi / 10
            dx, dz = cos(angle), sin(angle)
            reach = radius * (.74 if i % 2 else 1.0)
            left = (x - dz * .115 * radius, y, z + dx * .115 * radius)
            right = (x + dz * .115 * radius, y, z - dx * .115 * radius)
            ridge = (x + dx * reach * .43, y + reach * .45, z + dz * reach * .43)
            tip = (x + dx * reach, y + radius * (.94 if i % 2 else .65), z + dz * reach)
            m.tri(leaves[0], left, ridge, tip)
            m.tri(leaves[1], ridge, right, tip)
            m.tri(leaves[1], left, tip, right)

    def planter(x, y, z, length):
        m.box(limestone, (x, y + .30, z), (1.24, .60, length))
        m.box(dark, (x, y + .608, z), (1.02, .03, length - .22))
        for j in range(3):
            agave(x, y + .62, z + (j - 1) * length * .31, .55)

    plaza = [(-40, -15.1), (-34.2, -20.0), (-13.6, -20.0), (-8.4, -16.9),
             (26.1, -16.9), (39.0, -9.0), (39.0, 15.4), (32.7, 19.1),
             (10.4, 19.1), (6.2, 15.6), (-33.8, 15.6), (-40.0, 9.5)]
    m.prism(paver, plaza, 0, .18)
    for x in (-1.9, 1.9):
        m.box(limestone, (x, .184, -.4), (.105, .02, 30))
    for x, z in ((-8.8, -8.1), (8.5, 6.9)):
        planter(x, .18, z, 7.2)
        m.box(bronze, (x + 1.04, .37, z), (.48, .38, 4))
        m.box(timber, (x + 1.04, .62, z), (.76, .17, 4.65))
    m.box(limestone, (-6.6, .97, -12.75), (8.35, 1.58, .72))
    m.box(bronze, (-6.59, 1.24, -13.13), (7.92, .76, .09))
    m.sign("HORIZON GATE", (-6.1, 1.24, -13.184), 5.85, .42)
    for j in range(3):
        m.box(champagne, (-10.02 + j * .21, 1.19 + j * .055, -13.19),
              (.11, .33 + j * .11, .035))

    base, storey = 7.4, 3.7
    crossing = base + 26 * storey
    bridge_top = crossing + 2 * storey

    def outline(cx, cz, hand, inside, front, back, expand=0):
        inner, outer = inside + expand, 11.1 + expand
        f, b = front + expand, back + expand
        points = [(-inner + 3.2, -f), (outer - 5.4, -f),
                  (outer - 1.7, -f + 2.45), (outer, -f + 5.3),
                  (outer, b - 3.2), (outer - 3.45, b),
                  (-inner + 3.9, b), (-inner, b - 3.9), (-inner, -f + 3.2)]
        return [(cx + hand * x, cz + z) for x, z in points]

    def lobby(cx, cz, hand, footprint):
        roof = outline(cx, cz, hand, *footprint, expand=.75)
        m.prism(dark, roof, 5.71, 5.98)
        m.prism(limestone, roof, 5.98, 7.29)
        m.prism(champagne, roof, 7.29, base)
        for x in (-7.15, 7.15):
            for z in (-8.95, 6.5):
                m.box(limestone, (cx + x, 2.95, cz + z), (1.05, 5.54, 1.35))
                m.box(bronze, (cx + x, .36, cz + z), (1.13, .36, 1.43))
        for side in (-1, 1):
            x = cx + side * 8.65
            m.box(clear, (x, 2.94, cz - .65), (.07, 5.52, 12.32))
            for z in (-6.80, -3.72, -.64, 2.44, 5.52):
                m.box(rail, (x, 2.94, cz + z), (.16, 5.52, .11))
            wing = cx + side * 5.45
            m.box(clear, (wing, 2.94, cz - 6.8), (6.40, 5.52, .065))
            m.box(champagne, (wing, 2.94, cz - 6.85), (6.40, .12, .13))
            for xx in (2.24, 5.44):
                m.box(rail, (cx + side * xx, 2.94, cz - 6.85), (.11, 5.52, .14))
            m.box(limestone, (cx + side * 2.22, 1.60, cz - 5.98), (.27, 2.84, 1.75))
            m.box(lamp, (cx + side * 3.2, 5.65, cz - 9.0), (1.72, .08, .11))
            m.box(timber, (cx + side * 5.2, .53, cz - 2.7), (2.95, .53, .78))
        m.box(clear, (cx, 4.45, cz - 6.80), (4.38, 2.50, .07))
        m.box(timber, (cx, 3.07, cz - 5.99), (4.56, .28, 1.77))
        for side in (-1, 1):
            m.box(clear, (cx + side * 1.04, 1.54, cz - 5.19), (2.02, 2.72, .065))
            m.box(bronze, (cx + side * .14, 1.51, cz - 5.29), (.06, .83, .09))
        for xx in (-2.08, 0, 2.08):
            m.box(rail, (cx + xx, 1.54, cz - 5.24), (.08, 2.72, .11))
        m.box(limestone, (cx, 2.95, cz + 5.9), (17.42, 5.54, .77))
        m.box(timber, (cx, .93, cz + 1.6), (4.7, 1.5, 1.04))
        m.box(limestone, (cx, 1.70, cz + 1.56), (4.94, .10, 1.22))
        for x in (-3.55, 3.55):
            m.box(bronze, (cx + x, 1.60, cz + 5.49), (2.2, 2.84, .10))
            m.box(silver, (cx + x, 1.55, cz + 5.426), (1.94, 2.68, .06))
            m.box(rail, (cx + x, 1.54, cz + 5.39), (.04, 2.64, .02))
        leading_z = cz - footprint[1] - .70
        m.box(dark, (cx, 4.28, leading_z), (10.4, .30, 3.15))
        m.box(champagne, (cx, 4.46, leading_z), (10.47, .12, 3.22))
        address = "WEST LOBBY" if hand < 0 else "EAST LOBBY"
        m.sign(address, (cx, 4.28, leading_z - 1.584), 3.8, .21)
        for x in (-3.8, 3.8):
            m.beam(bronze, (cx + x, 5.90, leading_z + .04),
                   (cx + x, 4.49, leading_z - 1.16), .10)

    def wall(a, b, side, level, floors, accent):
        ax, az = a
        dx, dz = b[0] - ax, b[1] - az
        span = hypot(dx, dz)
        tx, tz = dx / span, dz / span
        nx, nz = tz, -tx
        low, high = base + level * storey, base + (level + floors) * storey
        door = None
        if side == 7 and low < crossing and high > bridge_top:
            center = (.14 * ax - az) / tz
            door = (center - 1.68, center + 1.68)

        def point(s, y, out):
            return (ax + tx * s + nx * out, y, az + tz * s + nz * out)

        def rect(mat, left, right, lo, hi, out):
            if right > left + .001 and hi > lo + .001:
                m.quad(mat, point(left, lo, out), point(left, hi, out),
                       point(right, hi, out), point(right, lo, out))

        def panel(mat, left, right, lo, hi, out):
            if not door or hi <= crossing or lo >= bridge_top or right <= door[0] or left >= door[1]:
                rect(mat, left, right, lo, hi, out)
                return
            rect(mat, left, right, lo, min(hi, crossing), out)
            rect(mat, left, right, max(lo, bridge_top), hi, out)
            rect(mat, left, min(right, door[0]), max(lo, crossing), min(hi, bridge_top), out)
            rect(mat, max(left, door[1]), right, max(lo, crossing), min(hi, bridge_top), out)

        def upright(s, width, reach, mat):
            heights = ((low, crossing), (bridge_top, high)) if door and door[0] < s < door[1] else ((low, high),)
            for lo, hi in heights:
                m.box(mat, point(s, (lo + hi) / 2, reach * .48), (width, hi - lo, reach),
                      yaw=degrees(atan2(-tz, tx)))

        panel(spandrel, 0, span, low, high, 0)
        bays = max(1, round(span / 2.75))
        for i in range(floors):
            floor = level + i
            y = low + i * storey
            panel(rail, 0, span, y + .58, y + .72, .064)
            for j in range(bays):
                left, right = span * j / bays + .038, span * (j + 1) / bays - .038
                phase = (side * 3 + j // 2 + floor // 5) % 12
                tone = 1 if phase in (2, 3, 4) else 2 if phase in (8, 9) else 0
                panel(glass[tone], left, right, y + .71, y + storey - .14, .045)
                if (floor * 5 + side * 3 + j // 2) % 23 == 4:
                    panel(shade, left, right, y + 2.72, y + storey - .17, .058)
        for j in range(1, bays):
            prominent = side in (0, 3, 5) and j % 3 == 1
            upright(span * j / bays, .26 if prominent else .14,
                    .61 if prominent else .23, accent if prominent else rail)
        # A pair of wide, folded weather fins follows each tower's ocean flank.
        if side in (1, 3):
            s = span * (.43 if side == 1 else .79)
            upright(s, 1.04, .88, accent)
            p = point(s, (low + high) / 2, .95)
            m.box(silver, p, (.61, high - low, .17), yaw=degrees(atan2(-tz, tx)))

    def terrace(poly, above, y):
        m.prism(tile, poly, y - .27, y + .055)

        def clearance(p):
            closest = float("inf")
            for a, b in zip(above, above[1:] + above[:1]):
                dx, dz = b[0] - a[0], b[1] - a[1]
                t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz)))
                closest = min(closest, hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dz))
            return closest

        for a, b in zip(poly, poly[1:] + poly[:1]):
            length = hypot(b[0] - a[0], b[1] - a[1])
            count = max(1, ceil(length / 2.6))
            points = [(a[0] + (b[0] - a[0]) * j / count, a[1] + (b[1] - a[1]) * j / count)
                      for j in range(count + 1)]
            bar(silver, a, b, y - .12, .29, .29)
            for p, q in zip(points, points[1:]):
                if above and min(clearance(p), clearance(q)) < .74:
                    continue
                glazing(p, q, y + .11, y + 1.07)
                bar(champagne, p, q, y + 1.15, .10, .09)
                m.box(rail, (p[0], y + .61, p[1]), (.11, 1.12, .11))

    def tower(cx, cz, hand, tiers):
        lobby(cx, cz, hand, tiers[0][1:])
        level = 0
        accent = champagne if hand < 0 else silver
        for i, (floors, inside, front, back) in enumerate(tiers):
            poly = outline(cx, cz, hand, inside, front, back)
            for side, (a, b) in enumerate(zip(poly, poly[1:] + poly[:1])):
                wall(a if hand > 0 else b, b if hand > 0 else a, side, level, floors, accent)
            level += floors
            y = base + level * storey
            next_tier = tiers[i + 1][1:] if i + 1 < len(tiers) else None
            rim = outline(cx, cz, hand, inside, front, back, expand=.22)
            terrace(rim, outline(cx, cz, hand, *next_tier) if next_tier else [], y)
            if next_tier:
                planter(cx - hand * (inside + next_tier[0]) / 2, y + .055, cz, 3.7)

        # Screened plant rooms sit behind the parapets. The eastern visor rises
        # to an exposed silver tip; the western roof ends in two low bronze eaves.
        x = cx + hand * 4.3
        m.box(dark, (x, y + 1.77, cz + .75), (7.35, 3.40, 5.25))
        for j in range(7):
            m.box(accent, (x, y + .37 + j * .45, cz - 1.94), (7.47, .13, .23))
        m.box(accent, (x, y + 3.54, cz + .75), (7.60, .22, 5.50))
        if hand < 0:
            m.box(rail, (x - .93, y + 3.89, cz + 1.35), (4.78, .54, 2.88))
            m.box(champagne, (x - 1.09, y + 4.26, cz + 1.35), (5.75, .24, 3.65))
        else:
            for z in (-2.65, 3.28):
                m.box(silver, (cx + 9.89, y + 3.89, cz + z), (.85, 7.62, .83))
                m.box(rail, (cx + .33, y + 2.43, cz + z), (.48, 4.72, .58))
            m.profile(silver, [(cx - 1.15, y + 4.27), (cx + 11.08, y + 7.67),
                               (cx + 11.08, y + 8.44), (cx - 1.15, y + 4.91)],
                      cz - 3.33, cz + 3.99)

    tower(-24.6, -3.9, -1, [(16, 12.1, 10.2, 9.3), (13, 9.2, 7.3, 9.3),
                             (6, 6.0, 7.3, 7.0), (2, 3.15, 4.7, 7.0)])
    tower(24.4, 3.8, 1, [(20, 12.2, 10.4, 9.8), (12, 9.1, 10.4, 7.3),
                         (8, 6.0, 7.4, 7.3), (2, 3.1, 5.0, 6.3)])

    # One two-storey-high room with a widened bay over the middle of the plaza.
    # The shallowly cranked glazing makes its depth and interior readable in orbit.
    def bridge_point(x, offset):
        return (x, .14 * x + offset)

    corners = [(-16.1, -2.75), (-9.6, -2.75), (-4.2, -4.25), (5.1, -4.25),
               (10.3, -2.78), (15.9, -2.78), (15.9, 2.78), (7.2, 2.78),
               (2.8, 3.64), (-6.9, 3.64), (-11.3, 2.78), (-16.1, 2.78)]
    bridge = [bridge_point(*p) for p in corners]
    m.prism(bronze, bridge, crossing - .86, crossing - .20)
    m.prism(limestone, bridge, crossing - .20, crossing + .07)
    m.prism(dark, bridge, bridge_top - .78, bridge_top - .52)
    m.prism(silver, bridge, bridge_top - .52, bridge_top + .08)
    for i, (a, b) in enumerate(zip(bridge, bridge[1:] + bridge[:1])):
        if i in (5, 11):
            continue
        count = ceil(hypot(b[0] - a[0], b[1] - a[1]) / 3.0)
        pts = [(a[0] + (b[0] - a[0]) * j / count, a[1] + (b[1] - a[1]) * j / count)
               for j in range(count + 1)]
        for p, q in zip(pts, pts[1:]):
            glazing(p, q, crossing + .07, bridge_top - .78)
            m.box(rail, (p[0], (crossing + bridge_top - .71) / 2, p[1]), (.15, 2 * storey - .85, .15))
        bar(champagne, a, b, crossing + 1.06, .16, .10)
        if i in (1, 3, 7, 9):
            lower, upper = (a, b) if i in (3, 9) else (b, a)
            m.beam(silver, (lower[0], crossing + .09, lower[1]),
                   (upper[0], bridge_top - .74, upper[1]), .27, .33)
    for x in (-7.0, 0, 7.0):
        z = .14 * x
        m.box(timber, (x, crossing + .51, z + .78), (2.72, .84, .76), yaw=-7.97)
        m.box(lamp, (x, bridge_top - .82, z), (2.42, .07, .19), yaw=-7.97)
    for x in (-11.3, 10.9):
        planter(x, crossing + .07, .14 * x, 2.65)
    m.box(rail, (.40, bridge_top + .19, .10), (10.4, .25, 2.32), yaw=-7.97)
    m.box(glass[1], (.40, bridge_top + .39, .10), (10.12, .18, 2.08), yaw=-7.97)
