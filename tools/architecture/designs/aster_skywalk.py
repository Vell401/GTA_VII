"""Aster Link. A glazed Warren-truss walk between two shaded stair courts."""
from math import ceil, cos, dist, sin, tau


TITLE = "Пешеходный переход Aster Link"
CATEGORY = "Инфраструктура"


def build(m):
    ivory = m.mat("Warm porcelain bridge enamel", "#f0ebdc", .41, .32)
    sea = m.mat("Agave green structural steel", "#568982", .46, .42)
    dark = m.mat("Deep tide enamel", "#274e51", .43, .39)
    zinc = m.mat("Brushed aluminium glazing bars", "#abbdb9", .35, .58)
    copper = m.mat("Satin terracotta copper", "#b96c48", .46, .46)
    clay = m.mat("Ribbed terracotta rainscreen", "#bb7555", .69)
    pier = m.mat("Honey grey board formed concrete", "#c5bdac", .86, finish="concrete")
    paving = m.mat("Pale sand terrazzo", "#dfd6bf", .76, finish="concrete")
    wood = m.mat("Cedar canopy lining and seats", "#bd9062", .66, finish="wood")
    glass = m.mat("Clear tide glass", "#9dced2", .17, .18, alpha=.19)
    frit = m.mat("Sea mist laminated glass", "#84b7b7", .26, .12, alpha=.36)
    sky = m.mat("Opal skylight glass", "#bededb", .25, .17, alpha=.52)
    amber = m.mat("Ochre nosing and ceramic inlay", "#d9aa50", .68, .10)
    light = m.mat("Warm opal lens", "#fff0cb", .32, emission=.48)

    floor = 6.52
    half_span = 18.0
    stations = [-half_span + i * 4.5 for i in range(9)]

    def eave(x):
        return 9.40 + .44 * (1 - (x / half_span) ** 2)

    def pane(material, x0, x1, bottom, top0, top1, z):
        face = [(x0, bottom, z), (x0, top0, z), (x1, top1, z), (x1, bottom, z)]
        m.quad(material, *(face if z < 0 else face[::-1]))

    # One level floor passes from landing to landing. The edge girders deepen at the shoes.
    m.box(paving, (0, floor - .10, 0), (36.0, .20, 4.52))
    for z in (-2.14, 2.14):
        m.profile(dark, [(-18, 6.37), (18, 6.37), (18, 5.79), (15.7, 5.79),
                         (11.25, 5.98), (-11.25, 5.98), (-15.7, 5.79), (-18, 5.79)],
                  z - .12, z + .12)
        m.box(sea, (0, 6.41, z), (36, .12, .29))
        m.box(ivory, (0, 6.68, z), (36, .22, .21))
        m.box(copper, (0, 6.78, z), (36, .043, .225))
        m.box(zinc, (0, 7.52, z * .86), (36, .07, .068))
    for x in stations:
        m.box(sea, (x, 6.17, 0), (.23, .30, 4.23))
        m.box(zinc, (x, floor + .002, 0), (.036, .004, 3.98))

    # The sides lift gently at midspan. A narrow rooflight follows the ridge above the walk.
    crown = [(-2.31, .00), (-2.04, .26), (-.68, .59), (.68, .59), (2.04, .26), (2.31, .00)]
    for i, (x0, x1) in enumerate(zip(stations, stations[1:])):
        y0, y1 = eave(x0), eave(x1)
        for j, ((z0, h0), (z1, h1)) in enumerate(zip(crown, crown[1:])):
            a, b = (x0, y0 + h0, z0), (x0, y0 + h1, z1)
            c, d = (x1, y1 + h1, z1), (x1, y1 + h0, z0)
            if j == 2:
                m.quad(sky, a, b, c, d)
            else:
                m.quad(ivory, a, b, c, d)
                low = [(x, y - .107, z) for x, y, z in (a, b, c, d)]
                m.quad(wood, *low[::-1])
                if i == 0:
                    m.quad(ivory, a, low[0], low[1], b)
                if i == len(stations) - 2:
                    m.quad(ivory, d, c, low[2], low[3])
        for side in (-1, 1):
            z = side * 2.13
            plane = side * 2.035
            pane(frit, x0, x1, 6.76, 7.29, 7.29, plane)
            pane(glass, x0, x1, 7.29, y0 - .06, y1 - .06, plane)
            m.beam(ivory, (x0, y0 - .05, z), (x1, y1 - .05, z), .23, .21)
            m.beam(copper, (x0, y0 - .01, side * 2.30), (x1, y1 - .01, side * 2.30), .07, .14)
            m.beam(sea, (x0, y0 + .57, side * .68), (x1, y1 + .57, side * .68), .088, .15)
            lo, hi = 6.72, y1 - .10
            if i % 2:
                lo, hi = y0 - .10, 6.72
            m.beam(ivory, (x0, lo, z), (x1, hi, z), .186, .222)
            mid = (x0 + x1) / 2
            top = (y0 + y1) / 2 - .07
            m.box(zinc, (mid, (6.76 + top) / 2, plane), (.049, top - 6.76, .07))
            m.box(zinc, (mid, 7.29, plane), (x1 - x0, .041, .063))
            m.beam(light, (x0 + .50, y0 + .13, side * 1.82),
                   (x1 - .50, y1 + .13, side * 1.82), .065, .054)
    for i, x in enumerate(stations):
        y = eave(x)
        for (z0, h0), (z1, h1) in zip(crown, crown[1:]):
            m.beam(sea, (x, y + h0 - .04, z0), (x, y + h1 - .04, z1), .128, .18)
        for side in (-1, 1):
            z = side * 2.13
            m.box(zinc, (x, (6.69 + y) / 2, z), (.10, y - 6.69, .16))
            m.beam(sea, (x, 7.40, z), (x, 7.50, side * 1.84), .064)
            h = y - .15 if i % 2 else 6.81
            s = -1 if i % 2 else 1
            gusset = [(x - .28, h), (x - .13, h + s * .23), (x + .13, h + s * .23),
                      (x + .28, h), (x + .19, h - s * .105), (x - .19, h - s * .105)]
            m.profile(copper, gusset, *sorted((z + side * .105, z + side * .132)))

    # Inlaid enamel nameplates are carried by the underside, below the view through the truss.
    for side in (-1, 1):
        z = side * 2.30
        yaw = 0 if side < 0 else 180
        m.box(copper, (0, 6.17, z), (5.66, .53, .078))
        m.box(dark, (0, 6.17, z + side * .049), (5.57, .46, .048))
        m.sign("ASTER LINK", (-side * .22, 6.17, z + side * .079), 3.93, .337, yaw)
        centre = side * 2.20
        for k in range(8):
            angle = tau * k / 8
            u, v = cos(angle), sin(angle)
            petal = [(centre + .037 * u, 6.17 + .037 * v),
                     (centre + .105 * u - .027 * v, 6.17 + .105 * v + .027 * u),
                     (centre + .184 * u, 6.17 + .184 * v),
                     (centre + .105 * u + .027 * v, 6.17 + .105 * v - .027 * u)]
            m.profile(amber, petal, *sorted((z + side * .077, z + side * .092)))

    def terminal(side, destination):
        # A half turn places the two stair mouths on opposite boulevard approaches.
        def place(u, y, v):
            return side * u, y, side * v

        def box(mat, u, y, v, w, h, d):
            m.box(mat, place(u, y, v), (w, h, d))

        def rod(mat, a, b, w, d=None):
            m.beam(mat, place(*a), place(*b), w, d)

        def slab(mat, path, bottom, top):
            m.prism(mat, [(side * u, side * v) for u, v in path], bottom, top)

        def lettering(label, u, y, v, width, height):
            m.sign(label, place(u, y, v), width, height, 0 if side > 0 else 180)

        def guards(path):
            def lift(p, h):
                return p[0], p[1] + h, p[2]

            for idx, (a, b) in enumerate(zip(path, path[1:])):
                count = max(1, ceil(dist(a, b) / 1.36))
                rod(copper, lift(a, 1.03), lift(b, 1.03), .077, .081)
                for j in range(count):
                    def interp(t):
                        return tuple(first + (last - first) * t for first, last in zip(a, b))

                    p = interp(j / count)
                    box(sea, p[0], p[1] + .52, p[2], .064, 1.02, .064)
                    p, q = interp((j + .04) / count), interp((j + .96) / count)
                    m.quad(frit, *(place(*pt) for pt in
                                   (lift(p, .13), lift(p, .95), lift(q, .95), lift(q, .13))))
                if idx == len(path) - 2:
                    box(sea, b[0], b[1] + .52, b[2], .064, 1.02, .064)

        ground = .06
        half = (ground + floor) / 2
        mouth, turn = -2.36, -8.06
        lobby = [(18, -2.36), (24.74, -2.36), (25.17, -1.93), (25.17, 1.94),
                 (24.75, 2.36), (18, 2.36)]
        slab(pier, [(18, mouth), (24.74, mouth), (25.17, -1.93), (25.17, 4.77),
                    (24.63, 5.31), (21.00, 5.31), (20.77, 5.08), (20.77, 2.36),
                    (18, 2.36)], 0, ground)
        slab(pier, lobby, floor - .35, floor - .095)
        slab(paving, lobby, floor - .095, floor)

        # Battered curbside piers widen into a bearing shelf and leave an open lower lobby.
        for v in (-1.68, 1.68):
            shape = [(18.26, .06), (19.13, .06), (19.07, 3.65), (19.58, 5.64),
                     (19.58, 5.78), (17.38, 5.78), (17.38, 5.60), (18.38, 3.65)]
            m.profile(pier, [(side * u, y) for u, y in shape],
                      *sorted((side * (v - .29), side * (v + .29))))
            box(dark, 18.43, 5.875, v, 1.75, .19, .69)
            box(sea, 18.64, 6.07, v, 2.30, .20, .74)
        box(pier, 24.47, 3.11, 1.62, .43, 6.10, .57)
        box(pier, 24.47, 3.11, -1.65, .43, 6.10, .57)

        def flight(u, start, end, base):
            direction = 1 if end > start else -1
            advance = (end - start) / 19
            rise = (floor - ground) / 38
            left, right = u - .875, u + .875

            def face(mat, *corners):
                corners = corners if direction > 0 else corners[::-1]
                m.quad(mat, *(place(*p) for p in corners))

            for i in range(19):
                a, b = start + i * advance, start + (i + 1) * advance
                prev, y = base + rise * i, base + rise * (i + 1)
                low0, low1 = max(0, prev - .23), max(0, y - .23)
                face(paving, (left, y, a), (left, y, b), (right, y, b), (right, y, a))
                face(pier, (left, prev, a), (left, y, a), (right, y, a), (right, prev, a))
                face(copper, (left, low0, a), (left, low1, b), (left, y, b), (left, y, a))
                face(copper, (right, y, a), (right, y, b), (right, low1, b), (right, low0, a))
                face(pier, (left, low0, a), (right, low0, a), (right, low1, b), (left, low1, b))
                edge, back = a + direction * .021, a + direction * .073
                face(amber, (left + .065, y + .003, edge), (left + .065, y + .003, back),
                     (right - .065, y + .003, back), (right - .065, y + .003, edge))
                if i == 0:
                    face(pier, (left, low0, a), (left, prev, a), (right, prev, a), (right, low0, a))
                if i == 18:
                    face(pier, (left, y, b), (left, low1, b), (right, low1, b), (right, y, b))

        flight(19.45, mouth, turn, ground)
        flight(21.47, turn, mouth, half)
        return_pad = [(18.56, turn), (18.56, -9.60), (18.86, -9.90),
                      (22.06, -9.90), (22.36, -9.60), (22.36, turn)]
        slab(pier, return_pad, half - .29, half - .075)
        slab(paving, return_pad, half - .075, half)
        for u in (18.94, 21.98):
            box(pier, u, .10, -9.04, .60, .20, .73)
            box(sea, u, 1.56, -9.04, .19, 2.77, .23)
            rod(sea, (u, 2.06, -9.04), (u, half - .28, -9.59), .15)
        box(dark, 20.46, half - .36, -9.04, 3.76, .16, .32)
        guards([(18.62, ground + .105, mouth), (18.62, half + .105, turn),
                (18.62, half + .105, -9.54), (18.90, half + .105, -9.83),
                (22.02, half + .105, -9.83), (22.30, half + .105, -9.54),
                (22.30, half + .105, turn), (22.30, floor + .105, mouth)])
        guards([(20.28, ground + .105, mouth), (20.28, half + .105, turn),
                (20.64, half + .105, turn), (20.64, floor + .105, mouth)])
        guards([(18.03, floor, -2.18), (18.30, floor, -2.29), (20.60, floor, -2.29)])
        guards([(22.36, floor, -2.29), (24.71, floor, -2.29), (25.09, floor, -1.91),
                (25.09, floor, 1.91), (24.70, floor, 2.28), (24.02, floor, 2.28)])
        guards([(18.03, floor, 2.18), (18.30, floor, 2.29), (21.08, floor, 2.29)])
        for v in (-2.15, -1.99, -1.83):
            box(amber, 21.47, floor + .004, v, 1.65, .008, .053)

        # A clipped, outward-rising copper brow shades both the stair head and lift door.
        canopy = [(17.87, -2.49), (18.52, -3.09), (23.89, -3.09), (25.63, -2.46),
                  (25.63, 1.90), (24.72, 2.66), (18.20, 2.66), (17.87, 2.42)]

        def lid(u, v):
            return 9.77 + (u - 18) * .057 - v * .021

        top = [place(u, lid(u, v), v) for u, v in canopy]
        under = [place(u, lid(u, v) - .22, v) for u, v in canopy]
        for j in range(1, len(canopy) - 1):
            m.tri(ivory, top[0], top[j + 1], top[j])
            m.tri(wood, under[0], under[j], under[j + 1])
        for j in range(len(canopy)):
            m.quad(copper, under[j - 1], top[j - 1], top[j], under[j])
        for u, v in ((18.40, -2.0), (18.40, 2.0), (24.60, -1.96), (24.60, 1.88)):
            box(sea, u, (floor + 8.86) / 2, v, .155, 8.86 - floor, .155)
            for offset in (-.39, .39):
                head = u + offset
                rod(sea, (u, 8.71, v), (head, lid(head, v) - .21, v), .13)
        for u in (19.16, 23.00):
            rod(light, (u, lid(u, -1.80) - .244, -1.80), (u, lid(u, 1.20) - .244, 1.20), .078)

        # The lower shaft has paired glazed doors. The upper, open portal reveals the cab at deck level.
        cx, front, rear = 22.56, 2.36, 5.10
        for u in (cx - 1.39, cx + 1.39):
            for v in (front + .07, rear - .07):
                box(dark, u, 5.54, v, .15, 11.02, .15)
            for y0, y1 in ((.24, 3.23), (3.23, 6.41), (6.41, 9.37), (9.37, 10.96)):
                m.quad(frit, place(u, y0, front + .081), place(u, y1, front + .081),
                       place(u, y1, rear - .081), place(u, y0, rear - .081))
                box(zinc, u, y0, (front + rear) / 2, .093, .074, rear - front)
            box(copper, u, 5.56, rear - .38, .20, 11.02, .29)
        box(clay, cx, 5.56, rear - .085, 2.76, 11.02, .17)
        for k in range(9):
            box(copper, cx - 1.16 + k * .29, 5.58, rear + .034, .065, 10.80, .093)
        for u in (cx - 1.11, cx + 1.11):
            box(ivory, u, 5.51, front + .055, .54, 10.91, .21)
            box(zinc, u, 3.36, rear - .28, .09, 6.44, .13)
        for base in (ground, floor):
            for u in (cx - .79, cx + .79):
                box(zinc, u, base + 1.16, front - .028, .092, 2.32, .114)
            box(dark, cx, base + 2.51, front - .022, 2.14, .39, .17)
            lettering("LIFT", cx, base + 2.51, front - .112, 1.08, .206)
            box(dark, cx + 1.07, base + 1.12, front - .081, .14, .34, .067)
            box(light, cx + 1.07, base + 1.16, front - .118, .064, .068, .014)
        for s in (-1, 1):
            a, b = sorted((cx + s * .014, cx + s * .756))
            m.quad(frit, place(a, ground + .20, front), place(a, ground + 2.29, front),
                   place(b, ground + 2.29, front), place(b, ground + .20, front))
            box(zinc, (a + b) / 2, ground + .13, front, b - a, .26, .086)
            box(zinc, cx + s * .026, ground + 1.18, front, .043, 2.28, .085)
        m.quad(glass, place(cx - .83, 2.77, front), place(cx - .83, 6.30, front),
               place(cx + .83, 6.30, front), place(cx + .83, 2.77, front))
        box(dark, cx, 6.39, front + .073, 2.79, .23, .24)
        box(paving, cx, floor - .06, (front + 4.70) / 2, 1.92, .12, 4.70 - front)
        box(sea, cx, floor + 1.22, 4.70, 1.96, 2.44, .13)
        box(zinc, cx, floor + .97, 4.56, 1.67, .064, .074)
        box(ivory, cx, floor + 2.42, 3.58, 1.98, .13, 2.30)
        box(light, cx, floor + 2.345, 3.62, 1.36, .04, .32)
        for y in (9.53, 9.88, 10.23, 10.58):
            box(sea, cx, y, front + .025, 2.67, .116, .19)
        lantern = [(cx - 1.54, front + .14), (cx - 1.31, front - .10),
                   (cx + 1.31, front - .10), (cx + 1.54, front + .14),
                   (cx + 1.54, rear - .10), (cx + 1.32, rear + .14),
                   (cx - 1.32, rear + .14), (cx - 1.54, rear - .10)]
        slab(copper, lantern, 10.96, 11.10)
        slab(ivory, lantern, 11.10, 11.24)

        # A slatted seat faces the landings. Small route boards hang above the return stair.
        for u in (24.43, 24.59, 24.75):
            box(wood, u, floor + .46, -.09, .142, .095, 1.91)
        for v in (-.77, .59):
            box(dark, 24.58, floor + .21, v, .40, .42, .103)
        for u in (19.88, 21.86):
            rod(zinc, (u, 9.08, -.89), (u, lid(u, -.89) - .21, -.89), .054)
        box(dark, 20.87, 8.92, -.89, 2.78, .36, .10)
        lettering(destination, 20.87, 8.92, -.949, 2.31, .205)

    terminal(1, "EAST MARKET")
    terminal(-1, "BAY WALK")
