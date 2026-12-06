"""A Streamline Moderne laundry with a bent-glass corner and enamel bubble sign."""

from math import atan2, cos, degrees, hypot, pi, radians, sin, tau


TITLE = "Прачечная Sunset Spin"
CATEGORY = "Магазин"


def build(m):
    stucco = m.mat("Warm limestone stucco", "#e7d8bd", .84, finish="plaster")
    concrete = m.mat("Sand aggregate concrete", "#afa695", .85, finish="concrete")
    floor = m.mat("Cream chip terrazzo", "#cec9b3", .52, finish="concrete")
    jade = m.mat("Jade porcelain enamel", "#87b8a7", .34, .12)
    petrol = m.mat("Deep marine enamel", "#31585b", .36, .16)
    poppy = m.mat("Persimmon enamel", "#cd735d", .34, .13)
    honey = m.mat("Butter yellow enamel", "#e7b46b", .39, .09)
    cream = m.mat("Ivory appliance enamel", "#e9e1c9", .37, .13)
    chrome = m.mat("Brushed nickel", "#adbcba", .31, .62)
    iron = m.mat("Graphite steel", "#394a4e", .52, .43)
    gasket = m.mat("Graphite door rubber", "#303c40", .79)
    drum = m.mat("Dimpled drum steel", "#758f92", .42, .47)
    glass = m.mat("Clear storefront plate", "#badcdb", .14, .03, alpha=.12)
    transom = m.mat("Sea blue transom glass", "#a4c7c3", .24, .08, alpha=.32)
    lens = m.mat("Washer door glass", "#86b6bc", .15, .09, alpha=.22)
    wire = m.mat("Ribbed utility glass", "#9eafaa", .38, .13)
    roof = m.mat("Grey bitumen roof", "#717774", .94, finish="concrete")
    birch = m.mat("Varnished maple", "#cbab80", .6, finish="wood")
    linen = m.mat("Washed cotton", "#e3d6b3", .95)
    rose = m.mat("Dusty rose cotton", "#bd8a83", .94)
    blue = m.mat("Chambray cotton", "#839ca8", .91)
    lamp = m.mat("Warm opal diffuser", "#ffe4b6", .39, emission=.48)

    left, right, front, back = -6.42, 6.42, -4.58, 4.52
    radius = 1.58

    def bend(offset):
        cx, cz = right - radius, front + radius
        return [(cx + (radius + offset) * cos(-pi / 2 + i * pi / 16),
                 cz + (radius + offset) * sin(-pi / 2 + i * pi / 16)) for i in range(9)]

    def perimeter(offset, east_end=None):
        result = [(left - offset, front - offset), *bend(offset)]
        if east_end is None:
            return result + [(right + offset, back + offset), (left - offset, back + offset)]
        return result + [(right + offset, east_end)]

    def ribbon(mat, outer, inner, low, high, east_end=None):
        outside, inside = perimeter(outer, east_end), perimeter(inner, east_end)
        if east_end is not None:
            m.prism(mat, outside + inside[::-1], low, high)
            return
        rings = [[(x, y, z) for x, z in path] for path, y in
                 ((outside, low), (outside, high), (inside, low), (inside, high))]
        ol, oh, il, ih = rings
        for i in range(len(ol)):
            j = (i + 1) % len(ol)
            m.quad(mat, ol[i], oh[i], oh[j], ol[j])
            m.quad(mat, il[j], ih[j], ih[i], il[i])
            m.quad(mat, oh[i], ih[i], ih[j], oh[j])
            m.quad(mat, ol[i], ol[j], il[j], il[i])

    # Each wall's endpoints follow the outside of the shop from left to right.
    def wall(mat, a, b, low, high, thick=.26, face=0):
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dz)
        d = (face - thick / 2) / length
        center = ((a[0] + b[0]) / 2 + dz * d, (low + high) / 2, (a[1] + b[1]) / 2 - dx * d)
        m.box(mat, center, (length, high - low, thick), -degrees(atan2(dz, dx)))

    def pane(mat, a, b, low, high):
        m.quad(mat, (a[0], low, a[1]), (a[0], high, a[1]),
               (b[0], high, b[1]), (b[0], low, b[1]))

    def frame(x, z, yaw=0):
        c, s = cos(radians(yaw)), sin(radians(yaw))
        return lambda u, y, d: (x + u * c + d * s, y, z - u * s + d * c)

    def lathe(p, u, cy, d, section, steps=24, closed=False):
        """Turn a radial section on a horizontal axle, including the open drum interior."""
        angles = [tau * i / steps for i in range(steps)]
        loops = [[p(u + r * cos(t), cy + r * sin(t), d + depth) for t in angles]
                 for r, depth, _ in section]
        for k in range(len(section) if closed else len(section) - 1):
            a, b = loops[k], loops[(k + 1) % len(loops)]
            for i in range(steps):
                j = (i + 1) % steps
                m.quad(section[k][2], a[i], a[j], b[j], b[i])

    def disc(mat, p, u, cy, d, r, steps=24):
        points = [p(u + r * cos(tau * i / steps), cy + r * sin(tau * i / steps), d)
                  for i in range(steps)]
        for i in range(steps):
            m.tri(mat, p(u, cy, d), points[i], points[i - 1])

    m.prism(concrete, perimeter(.075), 0, .135)
    m.prism(floor, perimeter(-.012), .135, .155)
    ribbon(concrete, .54, -.028, 0, .115, .72)

    # The eyeline stays clear between the low tiled stallriser and the clerestory.
    main = [(-6.03, front), (-3.61, front), (-1.10, front), (1.02, front)]
    corner = [(3.40, front), *bend(0), (right, -1.32), (right, .65)]
    main_glass = [(x, z + .093) for x, z in main]
    corner_glass = [(3.40, front + .093), *bend(-.093), (right - .093, -1.32), (right - .093, .65)]
    for path, glazing, jambs in ((main, main_glass, range(len(main))),
                                 (corner, corner_glass, (0, 1, 5, 9, 10, 11))):
        for a, b in zip(path, path[1:]):
            wall(jade, a, b, .14, .382, .30)
            wall(cream, a, b, .382, .43, .35, .038)
            wall(petrol, a, b, .43, .474, .13, -.027)
            wall(petrol, a, b, 2.43, 2.482, .12, -.029)
            wall(petrol, a, b, 2.873, 2.93, .16)
        for a, b in zip(glazing, glazing[1:]):
            pane(glass, a, b, .47, 2.433)
            pane(transom, a, b, 2.481, 2.877)
        for index in jambs:
            width = .059 if index in (0, len(path) - 1) else .039
            x, z = glazing[index]
            m.cyl(chrome, (x, 1.667, z), width, 2.425, 12)
    for i in range(1, 15):
        x = -6.03 + i * .474
        m.box(petrol, (x, .259, front - .003), (.012, .228, .012))
    wall(stucco, (left, front), main[0], .14, 2.94, .33)
    wall(jade, (left, front), main[0], .14, .70, .351, .012)

    # Two raked sidelights lead into the recessed threshold.
    a, d = main[-1], corner[0]
    b, c = (1.40, front + .83), (2.99, front + .83)
    for start, end in ((a, b), (c, d)):
        pane(glass, start, end, .30, 2.41)
        pane(transom, start, end, 2.48, 2.875)
        for low, high in ((.155, .30), (2.415, 2.48), (2.875, 2.927)):
            wall(petrol, start, end, low, high, .095, .035)
    m.prism(jade, [a, d, c, b], 2.875, 2.935)
    door_z = b[1]
    door_mid = (b[0] + c[0]) / 2
    for x in (b[0], c[0]):
        m.box(petrol, (x, 1.543, door_z), (.104, 2.775, .16))
    pane(glass, (1.463, door_z + .015), (2.927, door_z + .015), .384, 2.415)
    pane(transom, b, c, 2.49, 2.875)
    for low, high, mat in ((.16, .382, chrome), (.382, .431, petrol), (2.415, 2.49, petrol)):
        wall(mat, b, c, low, high, .10, .055)
    for y in (.976, 1.29):
        m.box(chrome, (2.766, y, door_z - .085), (.058, .042, .158))
    m.box(chrome, (2.766, 1.134, door_z - .159), (.044, .353, .042))
    m.box(gasket, (door_mid, .166, door_z - .38), (1.49, .022, .65))
    for i in range(7):
        m.box(iron, (door_mid, .18, door_z - .63 + i * .080), (1.41, .008, .015))

    # The return toward the yard has a pressed steel door under its own rain hood.
    def solid(a, b):
        wall(stucco, a, b, .14, 2.935)
        wall(jade, a, b, .14, .71, .285, .014)

    solid((right, .65), (right, 1.93))
    solid((right, 3.24), (right, back))
    ea, eb = (right, 1.93), (right, 3.24)
    wall(stucco, ea, eb, 2.45, 2.935)
    wall(petrol, ea, eb, .155, 2.45, .083, -.145)
    for z in (1.955, 3.215):
        m.box(chrome, (right - .075, 1.303, z), (.21, 2.297, .073))
    m.box(chrome, (right - .071, 2.441, 2.585), (.22, .095, 1.35))
    m.box(wire, (right - .131, 1.73, 2.28), (.039, .58, .36))
    for z in (2.129, 2.23, 2.331, 2.432):
        m.box(iron, (right - .101, 1.73, z), (.022, .594, .016))
    m.box(chrome, (right - .094, 1.09, 3.02), (.13, .052, .20))
    m.box(cream, (right - .122, 1.86, 2.876), (.063, .183, .513))
    m.sign("SERVICE", (right - .085, 1.86, 2.876), .44, .105, -90, "#31585b")
    m.box(petrol, (right + .246, 2.66, 2.585), (.68, .084, 1.67))
    for z in (1.951, 3.21):
        m.beam(chrome, (right + .034, 2.40, z), (right + .51, 2.613, z), .041)
    m.box(concrete, (right + .20, .068, 2.585), (.63, .136, 1.62))

    def utility_window(a, b):
        wall(stucco, a, b, .14, 2.05)
        wall(jade, a, b, .14, .71, .285, .014)
        wall(chrome, a, b, 2.034, 2.11, .33, .029)
        wall(wire, a, b, 2.11, 2.78, .04, -.16)
        wall(stucco, a, b, 2.78, 2.935)
        for f in (0, .25, .50, .75, 1):
            x = a[0] + (b[0] - a[0]) * f
            z = a[1] + (b[1] - a[1]) * f
            m.box(iron, (x - .082 * (b[1] - a[1]) / hypot(b[0] - a[0], b[1] - a[1]),
                         2.449, z + .082 * (b[0] - a[0]) / hypot(b[0] - a[0], b[1] - a[1])),
                  (.066, .69, .066))

    for points in ([(right, back), (4.39, back), (1.52, back), (-.98, back),
                    (-4.03, back), (left, back)],
                   [(left, back), (left, 2.51), (left, .51), (left, -.32),
                    (left, -2.72), (left, front)]):
        for i, (start, end) in enumerate(zip(points, points[1:])):
            (utility_window if i in (1, 3) else solid)(start, end)

    ribbon(stucco, .007, -.265, 2.927, 4.08)
    ribbon(petrol, .385, -.045, 2.91, 2.989, .90)
    ribbon(jade, .413, -.047, 2.989, 3.103, .90)
    ribbon(chrome, .424, -.045, 3.103, 3.148, .90)
    ribbon(jade, .087, -.10, 3.967, 4.043)
    ribbon(cream, .129, -.30, 4.08, 4.159)
    m.prism(stucco, perimeter(-.065), 3.72, 3.88)
    m.prism(roof, perimeter(-.23), 3.88, 3.915)

    # A pressed enamel nameplate has clipped ends and three separate speed lines.
    px, py = -2.52, 3.55
    silhouette = [(-3.03, -.34), (2.83, -.34), (3.06, -.169), (3.14, .073),
                  (2.95, .34), (-2.88, .34), (-3.12, .151), (-3.18, -.071)]
    m.profile(petrol, [(px + x, py + y) for x, y in silhouette], front - .151, front + .014)
    m.sign("SUNSET SPIN", (px, py, front - .16), 5.57, .528, color="#fff0cf")
    for i, length in enumerate((2.02, 1.70, 1.36)):
        m.box(poppy if i == 1 else jade, (.47 + length / 2, 3.445 + i * .107, front - .044),
              (length, .046, .105))
    m.sign("COIN LAUNDRY", (right + .02, 3.55, -1.37), 3.03, .32, -90, "#31585b")

    def washer(x, w, cy, rad, yaw, color, number):
        z = -3.53
        p = frame(x, z)
        half_h = cy - .32
        top = cy + half_h
        m.box(iron, p(0, .234, .44), (w - .078, .158, .835))
        m.box(color, p(0, (top + .32) / 2, .672), (w, 2 * half_h, .44))
        for u in (-w / 2 + .028, w / 2 - .028):
            m.box(color, p(u, (top + .32) / 2, .22), (.056, 2 * half_h, .455))
        m.box(color, p(0, .315, .444), (w, .072, .89))
        m.box(color, p(0, top + .102, .438), (w, .204, .904))
        m.box(chrome, p(0, top + .209, .435), (w + .015, .034, .932))
        m.box(petrol, p(0, top + .107, -.025), (w - .083, .135, .025))
        m.box(wire, p(.008, top + .112, -.043), (.202, .071, .016))
        for u in (.186, .269):
            m.box(honey if u < .20 else lamp, p(u, top + .113, -.046), (.047, .035, .016))
        disc(chrome, p, -.33 * w, top + .109, -.046, .046, 16)

        # A square-to-round annulus leaves the front sheet open to a deep spun drum.
        n = 24
        edge, mouth = [], []
        for i in range(n):
            c, s = cos(tau * i / n), sin(tau * i / n)
            bound = max(abs(c), abs(s))
            edge.append(p(w / 2 * c / bound, cy + half_h * s / bound, 0))
            mouth.append(p(rad * c, cy + rad * s, 0))
        for i in range(n):
            j = (i + 1) % n
            m.quad(color, mouth[i], mouth[j], edge[j], edge[i])
        lathe(p, 0, cy, 0, [(.075, .392, drum), (rad * .72, .351, chrome),
                             (rad * .92, .30, drum), (rad * .89, .106, gasket),
                             (rad, .022, gasket), (rad, -.006, chrome)])
        disc(drum, p, 0, cy, .392, .076)
        for i in range(3):
            angle = .43 + tau * i / 3
            m.beam(chrome, p(rad * .46 * cos(angle), cy + rad * .46 * sin(angle), .34),
                   p(rad * .86 * cos(angle + .18), cy + rad * .86 * sin(angle + .18), .20), .037)
        if number in (0, 3, 4):
            folds = [(-.74, -.33), (-.67, -.62), (-.21, -.77), (.34, -.71),
                     (.74, -.46), (.53, -.18), (.17, -.28), (-.19, -.04), (-.47, -.17)]
            m.profile((rose, linen, blue)[(0, 3, 4).index(number)],
                      [(x + rad * u, cy + rad * v) for u, v in folds], z + .11, z + .23)
        r = rad + .044
        hinge = frame(x - r, z - .026, yaw)
        m.box(chrome, p(-r, cy, -.043), (.067, .209, .10))
        lathe(hinge, r, cy, 0, [(r - .071, -.077, chrome), (r - .018, -.082, chrome),
                                (r, -.048, color), (r, .020, gasket), (r - .074, .022, gasket),
                                (r - .084, -.021, chrome)], closed=True)
        pane_r = r - .081
        lathe(hinge, r, cy, 0, [(pane_r * .66, -.088, lens), (pane_r, -.046, lens)])
        disc(lens, hinge, r, cy, -.088, pane_r * .66)
        m.box(petrol, hinge(1.95 * r, cy, -.091), (.048, .168, .053), yaw)

    for i, (x, w, cy, r, yaw, color) in enumerate((
            (-5.45, 1.06, .748, .322, 0, cream), (-4.26, 1.06, .748, .322, 0, cream),
            (-2.89, 1.08, .753, .329, 72, jade), (-1.66, 1.06, .748, .322, 0, cream),
            (-.285, 1.27, .808, .371, 0, jade))):
        washer(x, w, cy, r, yaw, color, i)

    def towel_stack(x, z, base, colors):
        for i, mat in enumerate(colors):
            u, v, y = x + .012 * (i % 2), z - .011 * i, base + i * .061
            points = [(u - .206, v - .177), (u + .203, v - .177), (u + .244, v - .142),
                      (u + .244, v + .151), (u + .201, v + .177), (u - .21, v + .177),
                      (u - .24, v + .142), (u - .24, v - .137)]
            m.prism(mat, points, y, y + .061)
            m.box(linen if mat == blue else blue, (u + .111, y + .032, v - .178), (.034, .042, .006))

    def folding_table(x, z):
        m.box(birch, (x, 1.016, z), (2.19, .092, .90))
        m.box(chrome, (x, .973, z), (2.22, .052, .927))
        for u in (-.88, .88):
            for d in (-.329, .329):
                m.box(petrol, (x + u, .552, z + d), (.06, .794, .06))
            m.box(chrome, (x + u, .413, z), (.068, .059, .72))
        for d in (-.236, 0, .236):
            m.box(birch, (x, .466, z + d), (1.94, .055, .185))
        towel_stack(x - .65, z + .20, 1.062, (linen, blue, linen))
        towel_stack(x + .52, z, 1.062, (rose, rose))

    folding_table(-3.91, -.42)
    folding_table(4.57, -1.83)

    def cart(x, z, yaw, rail):
        p = frame(x, z, yaw)
        for u in (-.318, .318):
            m.box(iron, p(u, .309, 0), (.064, .052, .48), yaw)
            for d in (-.195, .195):
                m.box(chrome, p(u, .269, d), (.044, .091, .04), yaw)
                lathe(p, u, .224, d, [(.035, -.028, gasket), (.069, -.022, gasket),
                                      (.069, .024, gasket), (.035, .030, chrome),
                                      (.035, -.028, chrome)], 12)
                disc(chrome, p, u, .224, d - .027, .035, 12)
        m.box(jade, p(0, .397, 0), (.68, .055, .43), yaw)
        for u in (-1, 1):
            for d in (-1, 1):
                m.beam(chrome, p(u * .316, .306, d * .194), p(u * .448, .872, d * .30), .032)
        for f in (0, .48, 1):
            a, b, y = .344 + .104 * f, .221 + .079 * f, .424 + .448 * f
            for side in (-1, 1):
                m.beam(chrome, p(-a, y, side * b), p(a, y, side * b), .024 if f < 1 else .037)
                m.beam(chrome, p(side * a, y, -b), p(side * a, y, b), .024 if f < 1 else .037)
        for s in (-1, 1):
            for t in (-.66, -.22, .22, .66):
                m.beam(chrome, p(t * .344, .424, s * .221), p(t * .448, .872, s * .30), .018)
            for t in (-.48, 0, .48):
                m.beam(chrome, p(s * .344, .424, t * .221), p(s * .448, .872, t * .30), .018)
        if rail:
            for s in (-1, 1):
                m.beam(chrome, p(s * .318, .31, .195), p(s * .418, 1.72, .235), .029)
                m.beam(chrome, p(s * .418, 1.72, .235), p(s * .35, 1.81, .235), .029)
            m.beam(petrol, p(-.35, 1.81, .235), p(.35, 1.81, .235), .031)
        else:
            m.quad(rose, p(-.225, .692, -.297), p(-.225, .887, -.311),
                   p(.166, .887, -.311), p(.151, .674, -.292))
            m.quad(rose, p(-.225, .887, -.311), p(-.223, .871, -.136),
                   p(.167, .849, -.126), p(.166, .887, -.311))

    cart(-1.85, -.16, -16, False)
    cart(4.95, -.50, 19, True)

    # The change counter, linen shelves and staff doorway form the far side of the shop.
    for a, b in ((-6.28, 1.43), (2.57, 6.27)):
        m.box(stucco, ((a + b) / 2, 1.94, 2.88), (b - a, 3.58, .14))
        m.box(jade, ((a + b) / 2, .695, 2.786), (b - a, 1.08, .055))
    m.box(stucco, (2, 2.985, 2.88), (1.14, 1.49, .14))
    m.box(petrol, (2, 1.199, 2.928), (1.13, 2.087, .054))
    for y in (1.47, 1.86):
        m.box(birch, (-3.81, y, 2.602), (3.33, .063, .361))
        for i in range(4):
            towel_stack(-4.89 + i * .72, 2.598, y + .0315,
                        (blue if i % 2 else linen, rose if i == 1 else linen))
    m.box(petrol, (4.43, .59, 1.50), (2.98, .87, .83))
    m.box(jade, (4.43, .606, 1.074), (2.79, .655, .041))
    m.box(birch, (4.43, 1.062, 1.50), (3.11, .092, .985))
    m.box(cream, (4.07, 1.471, 1.508), (.83, .726, .40))
    m.box(chrome, (4.07, 1.477, 1.292), (.672, .584, .045))
    m.box(petrol, (4.07, 1.333, 1.263), (.265, .14, .035))
    m.box(gasket, (4.246, 1.606, 1.265), (.038, .09, .024))
    m.sign("CHANGE", (3.999, 1.648, 1.261), .354, .086, color="#294c51")
    for i in range(3):
        x = 4.93 + i * .231
        m.box((honey, poppy, jade)[i], (x, 1.266, 1.62), (.191, .316, .144))
        m.box(cream, (x, 1.307, 1.544), (.146, .055, .013))
    for x, z in ((-3.68, -2.01), (3.89, -2.01), (-2.06, 1.16), (4.39, 1.20)):
        for dx in (-.60, .60):
            m.cyl(chrome, (x + dx, 3.354, z), .019, .736, 8)
        m.box(jade, (x, 2.971, z), (1.52, .078, .244))
        m.box(lamp, (x, 2.917, z), (1.43, .048, .178))

    # A double-legged rooftop standard carries three overlapping, open-backed hoops.
    sign = frame(4.42, -3.81, -23)
    for u, top in ((-.38, 6.84), (.37, 5.95)):
        m.box(iron, sign(u, 3.965, .23), (.31, .10, .42), -23)
        m.beam(petrol, sign(u, 4.003, .23), sign(.035, top, .23), .103, .13)
    for u, y, r, d, color in ((-.25, 4.94, .60, .018, jade),
                               (.18, 5.96, .86, -.095, poppy),
                               (-.18, 7.08, .57, .054, honey)):
        lathe(sign, u, y, d, [(r - .135, -.058, color), (r - .104, -.103, color),
                              (r - .025, -.103, chrome), (r, -.064, color), (r, .072, color),
                              (r - .025, .098, color), (r - .104, .098, chrome),
                              (r - .135, .054, petrol)], 48, closed=True)
        side = 1 if u < 0 else -1
        m.beam(iron, sign(u + side * (r - .076), y, d + .044),
               sign(.08, y - .20, .23), .075)

    # Lint exhausts sit above the service end of the actual wash floor.
    for x in (-4.66, -3.48, -2.30):
        z = 2.95
        m.box(iron, (x, 3.949, z), (.70, .068, .70))
        m.cyl(chrome, (x, 4.168, z), .215, .37, 24)
        m.cyl(iron, (x, 4.423, z), .268, .15, 24, top_radius=.22)
        m.cyl(chrome, (x, 4.502, z), .35, .086, 24)
        m.cyl(jade, (x, 4.606, z), .35, .122, 24, top_radius=.154)
    m.box(iron, (2.88, 3.995, 2.57), (2.07, .16, 1.26))
    m.box(jade, (2.88, 4.368, 2.57), (1.90, .586, 1.14))
    m.box(chrome, (2.88, 4.697, 2.57), (2.02, .072, 1.24))
    m.box(iron, (2.88, 4.366, 1.989), (1.53, .398, .047))
    for i in range(4):
        m.box(chrome, (2.88, 4.228 + .092 * i, 1.951), (1.44, .034, .085))
