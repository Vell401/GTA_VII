"""Vista Incline, a stepped timber car between a street arcade and a winding house."""
from math import atan, atan2, cos, hypot, pi, sin, tau


TITLE = "Фуникулёр Vista Incline"
CATEGORY = "Инфраструктура"


def build(m):
    stone = m.mat("Warm abutment stone", "#b6a48b", .88, finish="concrete")
    cream = m.mat("Apricot lime stucco", "#e7cda5", .83, finish="plaster")
    cap = m.mat("Cut buff limestone", "#efdab2", .78, finish="concrete")
    paving = m.mat("Boarded concrete platforms", "#bab7a4", .85, finish="concrete")
    iron = m.mat("Deep Pacific trestle iron", "#28494e", .51, .42)
    green = m.mat("Verdigris steelwork", "#53857b", .48, .36)
    track = m.mat("Polished running steel", "#a9b5b3", .33, .71)
    rope = m.mat("Greased wire rope", "#414745", .55, .52)
    tie = m.mat("Creosoted railway sleepers", "#5a493b", .83, finish="wood")
    roof = m.mat("Weathered red clay", "#ae5d45", .81)
    tile = m.mat("Clay ridge rolls", "#c47753", .75)
    board = m.mat("Deep inlet enamel", "#164f54", .39, .23)
    red = m.mat("Vermilion carriage panels", "#b64732", .46, .06)
    rim = m.mat("Oxide red cast iron", "#9a5039", .55, .35)
    wood = m.mat("Oiled golden oak", "#bd8851", .55, finish="wood")
    brass = m.mat("Satin yellow brass", "#d0a25d", .39, .54)
    straw = m.mat("Ivory lining and trim", "#f3dbac", .57)
    glass = m.mat("Clear sea glass", "#96ced2", .20, .09, alpha=.34)
    opal = m.mat("Milk glass lamps", "#ffe4a8", .33, emission=.22)

    grade, bay, floor_offset = .375, 1.84, 1.04
    slope_length = hypot(1, grade)
    lower, upper, car = 13.35, -13.35, .65

    def rail(x):
        return 6.82 - grade * x

    def floor(x):
        return rail(x) + floor_offset

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def incline(mat, a, b, z0, z1, bottom, top):
        m.profile(mat, [(a, rail(a) + bottom), (b, rail(b) + bottom),
                        (b, rail(b) + top), (a, rail(a) + top)], z0, z1)

    def disc(mat, x, y, z, radius, width, count=24, first=0):
        ring = [(x + radius * cos(first + tau*i/count), y + radius * sin(first + tau*i/count))
                for i in range(count)]
        m.profile(mat, ring, z - width/2, z + width/2)

    def guard(points, z):
        for x, y in points:
            m.box(iron, (x, y + .49, z), (.070, 1.00, .070))
        for (x, y), (a, b) in zip(points, points[1:]):
            for h, width, mat in ((.52, .050, green), (1.01, .083, green)):
                m.beam(mat, (x, y + h, z), (a, b + h, z), width)

    def flight(x0, x1, y0, y1, z0, z1, steps, mat, thickness):
        run, rise = (x0 - x1)/steps, (y1 - y0)/steps
        edge = [(x0, y0 - thickness)]
        for i in range(steps):
            x, y = x0 - i*run, y0 + (i + 1)*rise
            edge.extend([(x, y), (x - run, y)])
        edge.append((x1, y1 - thickness))
        m.profile(mat, edge, z0, z1)
        for x, y in ((x0, y0 + rise), (x1 + run, y1)):
            m.box(brass, (x - .046, y + .011, (z0 + z1)/2), (.084, .022, z1 - z0 - .055))

    def bench(x, y, z, length):
        for offset in (-length * .34, length * .34):
            m.box(iron, (x + offset, y + .21, z), (.10, .42, .47))
            m.beam(iron, (x + offset, y + .34, z + .14), (x + offset, y + .92, z + .24), .067)
        for offset in (-.17, 0, .17):
            m.box(wood, (x, y + .46, z + offset), (length, .083, .15))
        for h in (.71, .87):
            m.box(wood, (x, y + h, z + .24), (length, .13, .075))

    def folded_roof(x0, x1, sections, height, mat, thickness):
        # Two eaves and a ridge can rise along the line with the waiting terraces.
        for (z0, h0), (z1, h1) in zip(sections, sections[1:]):
            a, b, c, d = [(x, height(x) + h, z) for x, z, h in
                          ((x0, z0, h0), (x0, z1, h1), (x1, z1, h1), (x1, z0, h0))]
            e, f, g, j = [(x, y - thickness, z) for x, y, z in (a, b, c, d)]
            m.quad(mat, a, b, c, d)
            m.quad(wood, j, g, f, e)
            m.quad(mat, e, f, b, a)
            m.quad(mat, g, j, d, c)
            if z0 == sections[0][0]:
                m.quad(mat, j, e, a, d)
            if z1 == sections[-1][0]:
                m.quad(mat, f, g, c, b)

    # Continuous I girders, close-tied sleepers, separate foot, web and head of each rail.
    for z in (-.96, .96):
        for w, lo, hi in ((.30, -.88, -.79), (.13, -.79, -.38), (.33, -.38, -.30)):
            incline(iron if w == .13 else green, -17.10, 14.85, z - w/2, z + w/2, lo, hi)
    incline(stone, 14.81, 17.15, -1.32, 1.32, -.36, -.30)
    m.profile(stone, [(14.81, 0), (17.15, 0), (17.15, rail(17.15) - .35),
                      (14.81, rail(14.81) - .35)], -1.29, 1.29)
    for i in range(55):
        x = -16.80 + i*.62
        incline(tie, x - .106, x + .106, -1.24, 1.24, -.30, -.14)
    for z in (-.78, .78):
        for mat, w, lo, hi in ((iron, .175, -.145, -.112), (iron, .067, -.112, -.052),
                               (track, .105, -.052, 0)):
            incline(mat, -17.16, 17.15, z - w/2, z + w/2, lo, hi)
        m.beam(rim, (16.71, rail(16.71), z), (17.04, rail(17.04) + .43, z), .14, .16)
    m.box(tie, (17.03, rail(17.03) + .46, 0), (.19, .21, 1.99))

    bents = [-16.49, -12.02, -7.55, -3.08, 1.39, 5.86, 10.33, 14.56]
    for x in bents:
        head = rail(x) - .88
        for side in (-1, 1):
            foot_z, head_z = side * (1.02 + head*.044), side*.96
            block(stone, x - .43, x + .43, 0, .24, foot_z - .41, foot_z + .41)
            m.beam(iron, (x, .24, foot_z), (x, head - .04, head_z), .205, .24)
        m.box(green, (x, head - .05, 0), (.34, .18, 2.74))
        if head > 2.5:
            tiers = max(1, round((head - .42)/3.2))
            for k in range(tiers):
                y0, y1 = (.42 + (head - .73)*j/tiers for j in (k, k+1))
                z0 = .96 + (head - y0)*.05
                z1 = .96 + (head - y1)*.05
                m.beam(green, (x, y0, -z0), (x, y0, z0), .12, .15)
                for side in (-1, 1):
                    m.beam(green, (x + side*.050, y0, side*z0),
                           (x + side*.050, y1, -side*z1), .092, .13)
    for a, b in zip(bents, bents[1:]):
        if rail(b) < 2:
            continue
        # The lower level stays open below the high longitudinal sway braces.
        for side in (-1, 1):
            za, zb = side*1.02, side*1.04
            low_a = max(.39, rail(a) - 4.14)
            low_b = max(.34, rail(b) - 4.14)
            m.beam(iron, (a, low_a, za), (b, low_b, zb), .14, .18)
            m.beam(green, (a, low_a, za), (b, rail(b) - .91, zb), .13, .16)
            if low_b > 2.1:
                m.beam(iron, (a, low_a, za), (b, .40, side*1.34), .14, .17)

    # The exposed maintenance stair has six separate flights between flat landings.
    x0, x1 = lower - 1.5*bay, upper + 1.5*bay
    y0, y1 = floor(lower - bay), floor(upper + bay)
    landing = 1.05
    length = (x0 - x1 - 5*landing)/6
    path = [(x0, y0)]
    for i in range(6):
        a = x0 - i*(length + landing)
        b = a - length
        ya, yb = (y0 + (y1-y0)*j/6 for j in (i, i+1))
        flight(a, b, ya, yb, 1.43, 2.84, 8, paving, .145)
        path.extend([((a+b)/2, (ya+yb)/2), (b, yb)])
        if i < 5:
            block(green, b - landing, b, yb - .15, yb, 1.43, 2.84)
            path.append((b - landing, yb))
        x = b - landing/2 if i < 5 else b
        m.beam(iron, (x, rail(x) - .65, .95), (x, rail(x) - .65, 1.48), .16, .19)
        m.beam(iron, (x, rail(x) - .73, 1.44), (x, yb - .20, 1.44), .14)
        m.beam(iron, (x, yb - .23, 1.38), (x, yb - .23, 2.86), .16, .19)
        m.beam(green, (x, rail(x) - .65, 1.42), (x, yb - .24, 2.69), .14, .18)
    for z in (1.49, 2.78):
        guard(path, z)

    # Each landing meets the centre of one car doorway. Four short risers connect
    # adjacent levels along the outer part of the platform, clear of the train.
    for dock in (lower, upper):
        for i in (-1, 0, 1):
            x, y = dock + i*bay, floor(dock + i*bay)
            a, b = x - bay/2, x + bay/2
            block(paving, a, b, y - .27, y, 1.26, 3.12)
            block(cap, a + .04, b - .04, y, y + .022, 1.29, 1.43)
            left = a if i == -1 else a + .52
            right = b if i == 1 else b - .52
            block(paving, left, right, y - .27, y, 3.12, 4.54)
            if i < 1:
                flight(b + .52, b - .52, y - grade*bay, y, 3.12, 4.54, 4, paving, .25)
            if dock == lower:
                block(stone, a + .08, b - .08, 0, y - .26, 1.47, 4.35)
            elif i != 0:
                for z in (1.52, 4.24):
                    m.box(stone, (x, .28, z), (.89, .56, .88))
                    m.box(iron, (x, (y + .29)/2, z), (.24, y - .81, .25))
                m.box(green, (x, y - .38, (1.48 + 4.33)/2), (.24, .24, 2.85))
        grades = [(dock + bay + bay/2, floor(dock + bay)), (dock + bay, floor(dock + bay)),
                  (dock, floor(dock)), (dock - bay, floor(dock - bay)),
                  (dock - 1.5*bay, floor(dock - bay))]
        guard(grades, 4.48)
        eave = lambda x: rail(x) + 3.69
        sections = [(1.09, .04), (3.82, .44), (4.82, .22)]
        xa, xb = dock - 3.00, dock + 3.00
        folded_roof(xa, xb, sections, eave, green, .15)
        incline(brass, xa, xb, 1.075, 1.11, 3.62, 3.70)
        for x in (dock - bay, dock + bay):
            y = floor(x)
            m.box(iron, (x, (y + eave(x) + .22)/2, 4.03), (.14, eave(x) + .22 - y, .16))
            m.beam(green, (x, eave(x) - .61, 4.04), (x, eave(x) - .02, 2.19), .14, .17)
            m.beam(iron, (x, eave(x) + .21, 4.13), (x, eave(x) - .05, 1.30), .12, .16)
        if dock == upper:
            for z in (1.54, 4.22):
                a, b = dock - bay, dock + bay
                m.beam(iron, (a, 6.49, z), (b, 6.49, z), .14, .20)
                for lo, hi in ((.49, 6.49), (6.49, min(floor(a), floor(b)) - .48)):
                    m.beam(green, (a, lo, z), (b, hi, z), .14, .19)

    # Street entrance passes through a freestanding mission arch and turns onto the stairs.
    ground, gate = .16, 19.92
    block(paving, 17.31, 22.56, 0, ground, -3.57, 1.36)
    block(paving, 19.85, 22.56, 0, ground, 1.36, 4.55)
    flight(19.85, lower + 1.5*bay, ground, floor(lower + bay), 1.35, 4.54, 12, cap, .15)
    for z in (1.41, 4.48):
        guard([(19.85, ground), (18.00, (ground + floor(lower + bay))/2),
               (lower + 1.5*bay, floor(lower + bay))], z)
    arch_r, spring = 1.58, 2.11
    crown = [(gate + dx, h) for dx, h in ((-2.53, .16), (-2.53, 3.70), (-2.19, 3.70),
             (-2.19, 4.03), (-1.63, 4.03), (-1.36, 4.57), (-.80, 4.69), (-.49, 4.96),
             (.49, 4.96), (.80, 4.69), (1.36, 4.57), (1.63, 4.03), (2.19, 4.03),
             (2.19, 3.70), (2.53, 3.70), (2.53, .16), (arch_r, .16))]
    arc = [(gate + arch_r*cos(i*pi/18), spring + arch_r*sin(i*pi/18)) for i in range(19)]
    m.profile(cream, crown + arc + [(gate - arch_r, ground)], -3.05, -2.51)
    for i in range(11):
        a, b = (i + .018)*pi/11, (i + .982)*pi/11
        r = arch_r + (.27 if i == 5 else .20)
        m.profile(cap, [(gate + radius*cos(t), spring + radius*sin(t))
                        for t, radius in ((a, arch_r), (a, r), (b, r), (b, arch_r))], -3.13, -3.045)
    for side in (-1, 1):
        x = gate + side*2.08
        m.box(stone, (x, .44, -2.78), (.92, .56, .64))
        m.box(cap, (x, spring, -2.78), (.95, .15, .69))
        m.box(cream, (x, 1.78, 1.00), (.48, 3.24, .48))
        m.beam(wood, (x, 3.37, -2.72), (x, 3.37, 1.16), .17, .20)
    block(board, gate - 1.63, gate + 1.63, 3.94, 4.42, -3.15, -3.01)
    m.sign("VISTA INCLINE", (gate, 4.18, -3.16), 3.02, .38)
    folded_roof(gate - 2.50, gate + 2.50, [(-2.61, 0), (-.70, .69), (1.46, 0)],
                lambda x: 3.56, roof, .17)
    for x in (18.04, 19.03, 20.01, 20.99, 21.97):
        for z in (-2.49, 1.38):
            m.beam(tile, (x, 3.61, z), (x, 4.29, -.70), .095)
    # Ticket wicket recessed behind the arch on the outside of its clear passage.
    block(wood, 20.92, 22.05, ground, 1.13, -.89, .99)
    block(cream, 21.92, 22.06, 1.13, 2.67, -.88, .99)
    block(wood, 20.94, 22.06, 1.13, 2.67, .81, .99)
    for x in (20.97, 21.94):
        block(wood, x - .048, x + .048, 1.13, 2.60, -.88, -.78)
    block(brass, 20.81, 22.10, 1.115, 1.20, -1.07, -.72)
    block(board, 20.84, 22.10, 2.48, 2.82, -.98, 1.08)
    m.sign("FARES", (21.47, 2.65, -.989), .98, .22)
    bench(21.33, ground, 3.91, 1.84)

    # A full-depth service arch carries the elevated public terrace and the sheave pit.
    axle_x, radius, cable_h = -19.32, 1.36, .16
    axle_y = rail(axle_x) + cable_h - radius*slope_length
    deck = 10.62
    well = [(-21.99, 0), (-21.99, deck), (-16.42, deck), (-16.42, 0), (-17.55, 0)]
    well += [(axle_x + 1.77*cos(i*pi/18), 4.29 + 2.08*sin(i*pi/18)) for i in range(19)]
    well += [(axle_x - 1.77, 0)]
    m.profile(stone, well, -2.05, 4.57)
    for x in (-21.56, -16.88):
        for z in (-2.07, 4.57):
            m.box(cream, (x, 4.39, z), (.65, 8.76, .28))
            m.box(cap, (x, 4.27, z), (.86, .23, .39))
            m.box(stone, (x, .44, z), (.91, .88, .47))
    for i in range(11):
        a, b = (i + .015)*pi/11, (i + .985)*pi/11
        stones = [(axle_x + (1.77 + d)*cos(t), 4.29 + (2.08 + d)*sin(t))
                  for t, d in ((a, 0), (a, .28), (b, .28), (b, 0))]
        m.profile(cap, stones, -2.17, -2.047)
        m.profile(cap, stones, 4.566, 4.65)
    for x in (-20.54, -19.31, -18.08):
        block(iron, x - .46, x + .46, 7.79, 8.96, -2.088, -2.037)
        for h in (7.94, 8.19, 8.44, 8.69):
            m.box(green, (x, h, -2.13), (.82, .10, .10))
    block(cap, -22.10, -16.31, deck - .23, deck, -2.22, 4.72)
    summit = floor(upper - bay)
    block(paving, -22.03, upper - 1.5*bay, summit - .30, summit, 1.26, 4.54)
    for x in (-21.63, -16.98):
        for z in (1.57, 4.28):
            block(cream, x - .19, x + .19, deck, summit - .29, z - .19, z + .19)
        for z in (-1.83, 1.09):
            block(wood, x - .14, x + .14, deck, 15.58, z - .14, z + .14)
            m.beam(green, (x, 14.50, z), (x + (.83 if x < axle_x else -.83), 15.46, z), .13)
    guard([(-21.87, deck), (-19.51, deck), (-16.62, deck)], -2.08)
    guard([(-21.87, summit), (-19.43, summit), (upper - 1.5*bay, summit)], 4.48)
    bench(-19.73, summit, 3.98, 2.62)
    folded_roof(-22.14, -16.45, [(-2.29, 0), (-.28, 1.12), (1.62, 0)],
                lambda x: 15.66, roof, .20)
    m.beam(tile, (-22.15, 16.83, -.28), (-16.44, 16.83, -.28), .20, .15)
    for x in (-21.82, -21.00, -20.18, -19.36, -18.54, -17.72, -16.90):
        for z in (-2.23, 1.57):
            m.beam(tile, (x, 15.73, z), (x, 16.81, -.28), .11, .073)
    block(board, -21.82, -16.80, 15.01, 15.48, -1.95, -1.76)
    m.sign("VISTA  •  SUMMIT", (-19.31, 15.245, -1.963), 4.38, .32)

    def wheel_ring(z, width, inner, outer):
        for i in range(32):
            a, b = i*tau/32, (i+1)*tau/32
            pts = [(axle_x + r*cos(t), axle_y + r*sin(t)) for r, t in
                   ((outer, a), (outer, b), (inner, b), (inner, a))]
            low = [(x, y, z - width/2) for x, y in pts]
            high = [(x, y, z + width/2) for x, y in pts]
            m.quad(rim, *high)
            m.quad(rim, *reversed(low))
            m.quad(rim, low[0], low[1], high[1], high[0])
            m.quad(iron, low[2], low[3], high[3], high[2])

    wheel_ring(0, .18, 1.14, radius - .025)
    for z in (-.118, .118):
        wheel_ring(z, .064, 1.20, radius + .035)
    for i in range(8):
        t = i*tau/8
        m.beam(rim, (axle_x + .13*cos(t), axle_y + .13*sin(t), 0),
               (axle_x + 1.23*cos(t), axle_y + 1.23*sin(t), 0), .16, .18)
    for z in (-.54, .54):
        for dx in (-.87, .87):
            m.beam(iron, (axle_x + dx, deck + .10, z), (axle_x, axle_y, z), .19, .24)
        m.box(green, (axle_x, axle_y, z), (.49, .41, .32))
    disc(brass, axle_x, axle_y, 0, .29, .41)
    disc(track, axle_x, axle_y, 0, .145, 1.60)
    tangent = atan2(1, grade)
    wrap = [(axle_x + radius*cos(t), axle_y + radius*sin(t), 0)
            for t in (tangent + (pi - tangent)*i/12 for i in range(13))]
    nose = car - 1.5*bay
    cable = [(nose - .02, rail(nose - .02) + cable_h, 0)] + wrap + [(axle_x - radius, deck + .07, 0)]
    for a, b in zip(cable, cable[1:]):
        m.beam(rope, a, b, .067)
    for x in (-15.55, -10.59, -5.63):
        disc(iron, x, rail(x) + cable_h - .14*slope_length, 0, .14, .39, 16)

    # Axles are normal to the line in plan. A tread vertex touches each railhead
    # exactly at the tangent; its flange projects below the running face on the inside.
    for cx in (car - 1.85, car + 1.85):
        y = rail(cx) + .32*slope_length
        disc(iron, cx, y, 0, .103, 1.91, 18)
        for side in (-1, 1):
            disc(track, cx, y, side*.78, .32, .125, 24, -pi/2 - atan(grade))
            disc(iron, cx, y, side*.694, .353, .052, 24)
            disc(brass, cx, y, side*.923, .128, .15, 18)
            m.box(iron, (cx, y + .14, side*.96), (.44, .29, .18))
    for z in (-.96, .96):
        incline(iron, car - 2.69, car + 2.69, z - .09, z + .09, .43, .64)
    m.beam(iron, (nose - .04, rail(nose) + .17, 0), (nose + .46, rail(nose + .46) + .57, 0), .16)

    # Three transverse compartments each have a level floor, a cross-bench and side doors.
    for i in (-1, 0, 1):
        cx = car + i*bay
        y = floor(cx)
        a, b = cx - bay/2, cx + bay/2
        block(wood, a, b, y - .15, y, -1.12, 1.12)
        if i < 1:
            block(wood, b - .071, b + .012, y - grade*bay, y - .14, -1.07, 1.07)
        m.profile(iron, [(a + .11, rail(a + .11) + .58), (b - .11, rail(b - .11) + .58),
                         (b - .11, y - .15), (a + .11, y - .15)], -.95, .95)
        m.box(wood, (a + .34, y + .43, 0), (.41, .095, 1.85))
        m.box(wood, (a + .17, y + .67, 0), (.09, .39, 1.85))
        for z in (-.65, .65):
            m.box(iron, (a + .32, y + .21, z), (.22, .42, .09))
        for side in (-1, 1):
            z = side*1.10
            m.box(red, (cx, y + .36, z), (bay - .04, .84, .105))
            m.box(straw, (cx, y + .72, z + side*.059), (bay - .06, .07, .033))
            m.box(wood, (cx, y + .81, z), (bay - .02, .13, .15))
            for left, right in ((a + .071, cx - .17), (cx - .093, b - .076)):
                pane = [(left, y + .85, z), (right, y + .85, z),
                        (right, rail(right) + 3.08, z), (left, rail(left) + 3.08, z)]
                m.quad(glass, *(pane if side == 1 else reversed(pane)))
            for pole in (a + .042, cx - .13, b - .045):
                top = rail(pole) + 3.13
                m.box(wood, (pole, (top + y)/2, z), (.079, top - y, .14))
            m.box(brass, (cx - .05, y + .92, z + side*.092), (.043, .22, .052))
            m.box(red, (cx, y + .32, z + side*.064), (bay - .36, .44, .047))
            incline(wood, a, b, z - .073, z + .073, 3.05, 3.20)
    for x, cx in ((nose, car - bay), (car + 1.5*bay, car + bay)):
        y, h = floor(cx), rail(x) + 3.14
        side = -1 if x == nose else 1
        m.box(red, (x, y + .36, 0), (.13, .86, 2.23))
        m.box(straw, (x, y + .80, 0), (.15, .11, 2.24))
        for z in (-1.06, 0, 1.06):
            m.box(wood, (x, (y + .84 + h)/2, z), (.12, h - y - .84, .082))
        for z in (-.54, .54):
            pane = [(x, y + .84, z - .475), (x, h, z - .475),
                    (x, h, z + .475), (x, y + .84, z + .475)]
            m.quad(glass, *(pane if side == 1 else reversed(pane)))
        m.box(iron, (x + side*.085, y + .49, 0), (.11, .27, .33))
        m.box(opal, (x + side*.15, y + .49, 0), (.040, .19, .23))
    folded_roof(nose - .15, car + 1.5*bay + .15,
                [(-1.25, 0), (-.71, .21), (.71, .21), (1.25, 0)],
                lambda x: rail(x) + 3.28, green, .13)
    incline(wood, car - 1.91, car + 1.91, -.42, .42, 3.46, 3.70)
    for z in (-.424, .424):
        for i in range(7):
            x = car - 1.54 + .51*i
            incline(iron, x - .16, x + .16, z - .016, z + .016, 3.51, 3.65)
    folded_roof(car - 2.03, car + 2.03, [(-.52, 0), (0, .10), (.52, 0)],
                lambda x: rail(x) + 3.73, green, .074)
