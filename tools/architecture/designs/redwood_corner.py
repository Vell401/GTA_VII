"""Glazed corner bakehouse with a north-light monitor and a copper flour collector."""

from math import atan2, cos, degrees, hypot, pi, radians, sin, sqrt, tau


TITLE = "Булочная Redwood Corner"
CATEGORY = "Магазин"


class Face:
    """Local coordinates run along a wall, up from the floor and out to the street."""

    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.width = hypot(dx, dz)
        self.tx, self.tz = dx / self.width, dz / self.width
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, u, y, out):
        return self.x + u * self.tx + out * self.tz, y, self.z + u * self.tz - out * self.tx

    def box(self, mat, l, r, b, t, inside, outside):
        mid = self.p((l + r) / 2, (b + t) / 2, (inside + outside) / 2)
        self.m.box(mat, mid, (r - l, t - b, outside - inside), self.yaw)

    def pane(self, mat, l, r, b, t, out):
        self.m.quad(mat, *(self.p(u, y, out) for u, y in ((l, b), (l, t), (r, t), (r, b))))

    def sign(self, text, u, y, out, width, height, ink):
        self.m.sign(text, self.p(u, y, out), width, height, self.yaw, ink)


def build(m):
    navy = m.mat("Deep cobalt porcelain", "#1d455c", .25, .10)
    glazes = [m.mat(name, color, .24, .12) for name, color in (
        ("Kingfisher glaze", "#2a7190"), ("Lapis glaze", "#2e6184"),
        ("Lagoon glaze", "#398499"), ("Blue salt glaze", "#397897"))]
    jade = m.mat("Celadon accent tile", "#60b4a2", .26, .12)
    cream = m.mat("Buttercream enamel", "#f6dfaa", .40, .07)
    brick = m.mat("Russet bakehouse brick", "#ae715a", .89, finish="brick")
    plaster = m.mat("Limewashed bake room", "#edddbd", .83, finish="plaster")
    stone = m.mat("Honed buff terrazzo", "#cdbda2", .63, finish="concrete")
    asphalt = m.mat("Blue grey roof membrane", "#5a6668", .86)
    zinc = m.mat("Folded zinc", "#7f9696", .52, .45)
    iron = m.mat("Blackened steel", "#394347", .53, .42)
    copper = m.mat("Spun copper", "#cb8053", .34, .57)
    patina = m.mat("Weathered copper", "#55948b", .49, .40)
    brass = m.mat("Brushed brass", "#c9a060", .37, .54)
    timber = m.mat("Oiled redwood", "#9d5a40", .68, finish="wood")
    maple = m.mat("Maple kneading boards", "#d4ab78", .69, finish="wood")
    clay = m.mat("Russet canvas", "#c96646", .88)
    cloth = m.mat("Apricot duck canvas", "#e7a458", .89)
    glass = m.mat("Clear display glazing", "#b4d7d4", .14, .035, alpha=.10)
    fanlight = m.mat("Sea glass transoms", "#95ccc4", .21, .08, alpha=.40)
    opal = m.mat("Warm opal pendants", "#ffe4ab", .30, emission=.54)
    firebrick = m.mat("Hearth brick", "#b9684d", .87, finish="brick")
    char = m.mat("Seasoned iron oven", "#423936", .77, .12)
    ember = m.mat("Banked oven coals", "#f29153", .77, emission=.40)
    base_crust = m.mat("Dark hearth crust", "#95532e", .87)
    crust = m.mat("Honey wheat crust", "#c98948", .83)
    gold = m.mat("Golden pastry", "#dfa25d", .78)
    crumb = m.mat("Open floury scoring", "#f0d195", .87, emission=.06)
    linen = m.mat("Flax flour sacks", "#decaa4", .95)

    plan = [(-6.12, -4.55), (3.87, -4.55), (6.07, -2.35), (6.07, 4.55), (-6.12, 4.55)]
    walls = [Face(m, a, plan[(i + 1) % len(plan)]) for i, a in enumerate(plan)]
    front, entry, east, rear, west = walls
    floor = .16

    def outline(reach):
        ring = []
        for i, (x, z) in enumerate(plan):
            a, b = walls[i - 1], walls[i]
            scale = reach / (1 + a.tx * b.tx + a.tz * b.tz)
            ring.append((x + scale * (a.tz + b.tz), z - scale * (a.tx + b.tx)))
        return ring

    def belt(mat, inside, outside, low, high):
        outer, inner = outline(outside), outline(inside)
        for i in range(len(outer)):
            m.prism(mat, [outer[i - 1], outer[i], inner[i], inner[i - 1]], low, high)

    def sheet(mat, top, thickness):
        bottom = [(x, y - thickness, z) for x, y, z in top]
        m.quad(mat, *top)
        m.quad(mat, *reversed(bottom))
        for i in range(4):
            m.quad(mat, bottom[i - 1], bottom[i], top[i], top[i - 1])

    def diamond(w, mat, u, y, rx, ry, out):
        m.quad(mat, *(w.p(a, b, out) for a, b in
                      ((u - rx, y), (u, y + ry), (u + rx, y), (u, y - ry))))

    def tiles(w, l, r, b, t, rows, cols):
        w.box(navy, l, r, b, t, -.255, .026)
        du, dy = (r - l) / cols, (t - b) / rows
        for row in range(rows):
            for col in range(cols):
                x, y = l + col * du, b + row * dy
                hue = glazes[(col * 5 + row * 3 + col // 3) % 4]
                rings = []
                for inset, out in ((.009, .028), (.021, .049)):
                    rings.append([w.p(a, h, out) for a, h in (
                        (x + inset, y + inset), (x + inset, y + dy - inset),
                        (x + du - inset, y + dy - inset), (x + du - inset, y + inset))])
                lo, hi = rings
                m.quad(hue, *hi)
                for k in range(4):
                    m.quad(hue, lo[k - 1], lo[k], hi[k], hi[k - 1])

    def window(w, l, r, b, t, divisions=2):
        transom = t - .50
        for i in range(divisions + 1):
            x = l + i * (r - l) / divisions
            w.box(timber, x - .048, x + .048, b, t, -.23, -.079)
        for y in (b + .035, transom, t - .035):
            w.box(timber, l, r, y - .035, y + .035, -.23, -.070)
        for i in range(divisions):
            a = l + i * (r - l) / divisions + .047
            e = l + (i + 1) * (r - l) / divisions - .047
            mid = (a + e) / 2
            w.pane(glass, a, e, b + .069, transom - .033, -.151)
            w.pane(fanlight, a, e, transom + .034, t - .067, -.152)
            w.box(brass, mid - .018, mid + .018, transom + .034, t - .066, -.175, -.11)

    m.prism(stone, outline(.095), 0, .125)
    m.prism(stone, outline(.01), .125, floor)
    for w, spans in ((front, ((.57, 5.02), (5.36, 9.56))), (east, ((.38, 2.92),))):
        limit = w.width if w is front else 3.28
        left = 0
        for l, r in spans:
            tiles(w, left, l, floor, 3.40, 9, 1)
            tiles(w, l, r, floor, .72, 2, max(5, round((r - l) / .40)))
            w.box(jade, l - .035, r + .035, .716, .79, -.25, .102)
            window(w, l + .042, r - .042, .79, 3.40, 2 if w is front else 1)
            left = r
        tiles(w, left, limit, floor, 3.40, 9, 1)

    # The clipped corner is a deep, timber-lined vestibule with a fanlight.
    ew = entry.width
    tiles(entry, 0, .395, floor, 3.40, 9, 1)
    tiles(entry, ew - .395, ew, floor, 3.40, 9, 1)
    for u in (.422, ew - .422):
        entry.box(timber, u - .038, u + .038, floor, 3.40, -.63, -.015)
    entry.box(maple, .398, ew - .398, 3.34, 3.40, -.64, -.02)
    entry.box(stone, .397, ew - .397, floor, .188, -.64, .125)
    for u in (.44, .78, ew - .78, ew - .44):
        entry.box(timber, u - .038, u + .038, .188, 3.34, -.66, -.536)
    for a, b in ((.47, .747), (ew - .747, ew - .47)):
        entry.pane(glass, a, b, .34, 2.56, -.602)
        entry.box(timber, a, b, .188, .34, -.658, -.539)
    for a, b in ((.815, ew / 2 - .008), (ew / 2 + .008, ew - .815)):
        entry.box(timber, a, b, .188, .58, -.64, -.535)
        entry.box(timber, a, b, 2.39, 2.54, -.64, -.535)
        for u in (a + .029, b - .029):
            entry.box(timber, u - .029, u + .029, .58, 2.39, -.64, -.535)
        entry.pane(glass, a + .055, b - .055, .58, 2.39, -.592)
        grip = b - .12 if a < ew / 2 else a + .12
        entry.box(brass, grip - .017, grip + .017, .99, 1.36, -.541, -.484)
    entry.box(timber, .44, ew - .44, 2.54, 2.63, -.66, -.53)
    entry.pane(fanlight, .47, ew - .47, 2.63, 3.34, -.608)
    for u in (ew / 2 - .36, ew / 2, ew / 2 + .36):
        entry.box(brass, u - .019, u + .019, 2.63, 3.34, -.63, -.54)

    # High, openable workroom windows pierce both masonry party elevations.
    for w, openings in ((west, ((1.12, 3.13), (4.11, 6.15))),
                        (rear, ((.95, 3.13), (5.08, 7.24), (8.19, 10.37)))):
        w.box(brick, 0, w.width, floor, 2.14, -.28, .009)
        w.box(plaster, 0, w.width, .25, 2.14, -.297, -.28)
        w.box(brick, 0, w.width, 3.42, 4.29, -.28, .01)
        left = 0
        for l, r in openings:
            w.box(brick, left, l, 2.14, 3.42, -.28, .009)
            window(w, l + .033, r - .033, 2.14, 3.42, 2)
            w.box(stone, l - .06, r + .06, 2.095, 2.16, -.26, .092)
            left = r
        w.box(brick, left, w.width, 2.14, 3.42, -.28, .009)

    # Old stable doors, a rain hood and sacks on a timber skid mark flour receiving.
    for a, b in ((3.28, 3.83), (5.91, east.width)):
        east.box(brick, a, b, floor, 4.29, -.28, .009)
    east.box(brick, 3.83, 5.91, 2.68, 4.29, -.28, .009)
    for a, b in ((3.85, 4.855), (4.875, 5.89)):
        east.box(timber, a, b, floor + .015, 2.63, -.30, -.178)
        for j in range(5):
            u = a + (j + .5) * (b - a) / 5
            east.box(maple, u - .008, u + .008, .22, 2.58, -.178, -.17)
        for y in (.42, 2.37):
            east.box(iron, a + .04, b - .04, y, y + .067, -.17, -.122)
        handle = b - .105 if b < 4.87 else a + .105
        east.box(brass, handle - .018, handle + .018, 1.03, 1.27, -.18, -.104)
    east.box(timber, 4.835, 4.895, floor + .021, 2.63, -.184, -.129)
    east.box(iron, 3.78, 5.96, 2.62, 2.72, -.29, .046)
    east.box(patina, 3.63, 6.07, 2.76, 2.86, -.03, .81)
    for u in (3.78, 5.93):
        m.beam(iron, east.p(u, 2.32, .025), east.p(u, 2.78, .65), .053)
    east.box(cream, 3.72, 6.01, 3.03, 3.47, .018, .071)
    east.sign("FLOUR RECEIVING", 4.865, 3.25, .077, 2.07, .235, "#624334")
    east.box(stone, 3.65, 6.03, .02, floor, -.19, .64)

    for w, width in ((front, front.width), (entry, ew), (east, 3.28)):
        tiles(w, 0, width, 3.40, 4.28, 2, max(5, round(width / .45)))
    front.box(navy, 1.45, 8.53, 3.455, 4.225, .047, .097)
    for y in (3.49, 4.175):
        front.box(brass, 1.56, 8.42, y, y + .024, .093, .113)
    front.sign("REDWOOD CORNER", 4.99, 3.85, .115, 6.72, .53, "#ffe8ac")
    entry.box(navy, .42, ew - .42, 3.55, 4.11, .049, .095)
    entry.sign("BAKEHOUSE", ew / 2, 3.83, .103, 2.05, .32, "#ffe4ad")
    belt(navy, -.28, .095, 4.275, 4.46)
    for w, width in ((front, front.width), (entry, ew), (east, 3.28)):
        n = round(width / .55)
        for j in range(n):
            u = width * (j + .5) / n
            diamond(w, jade, u, 4.366, .18, .076, .097)
            diamond(w, cream, u, 4.366, .083, .041, .099)
    belt(patina, -.30, .150, 4.46, 4.525)

    # An apricot awning with a scalloped skirt is laced to folding iron arms.
    x0, x1, za, zb, ya, yb = -5.86, 3.50, -5.79, -4.54, 2.96, 3.36
    for j in range(10):
        a = x0 + (x1 - x0) * j / 10
        b = x0 + (x1 - x0) * (j + 1) / 10
        sheet(cloth, [(a, ya, za), (a, yb, zb), (b, yb, zb), (b, ya, za)], .035)
        for offset in (.073, .117):
            q = a + offset
            m.quad(cream, (q, ya + .004, za), (q, yb + .004, zb),
                   (q + .021, yb + .004, zb), (q + .021, ya + .004, za))
        scallop = [(a, ya - .02), (b, ya - .02), (b, ya - .133)]
        scallop.extend((b - (b - a) * k / 8, ya - .133 - .105 * sin(pi * k / 8))
                       for k in range(1, 9))
        m.profile(clay, scallop, za - .015, za + .023)
    for x in (-5.58, -2.66, .34, 3.22):
        m.beam(iron, (x, 2.49, -4.55), (x, 2.89, -5.60), .039)
        m.beam(iron, (x, 3.28, -4.54), (x, 2.89, -5.71), .047)

    # A two-sided loaf stamp hangs beyond the corner pilaster.
    for y in (3.98, 4.25):
        m.beam(iron, (3.65, y, -4.55), (3.65, y, -5.22), .046)
    for side in (-1, 1):
        blade = Face(m, (3.65, -5.23 - .5 * side), (3.65, -5.23 + .5 * side))
        for mat, radius, out in ((brass, .49, .045), (navy, .453, .048)):
            for i in range(24):
                t, s = tau * i / 24, tau * (i + 1) / 24
                rim = [blade.p(.5 + radius * cos(a), 4.12 + radius * sin(a), out) for a in (s, t)]
                m.tri(mat, blade.p(.5, 4.12, out), *rim)
                if mat == brass:
                    m.quad(mat, rim[1], rim[0], (rim[0][0] - .045 * side, rim[0][1], rim[0][2]),
                           (rim[1][0] - .045 * side, rim[1][1], rim[1][2]))
        m.beam(brass, blade.p(.41, 3.85, .058), blade.p(.555, 4.37, .058), .023)
        for k in range(3):
            u, y = .445 + .029 * k, 3.99 + .108 * k
            for direction in (-1, 1):
                leaf = [(u, y), (u + direction * .030, y + .108),
                        (u + direction * .132, y + .150), (u + direction * .094, y + .042)]
                if direction < 0:
                    leaf.reverse()
                m.quad(cream, *(blade.p(p, h, .066) for p, h in leaf))

    # The roof is built around the monitor well, so daylight reaches the oven room.
    lx, rx, near, far = -4.89, .74, -1.72, 2.04
    sections = [
        [plan[0], plan[1], plan[2], (6.07, near), (-6.12, near)],
        [(-6.12, far), (6.07, far), plan[3], plan[4]],
        [(-6.12, near), (lx, near), (lx, far), (-6.12, far)],
        [(rx, near), (6.07, near), (6.07, far), (rx, far)]]
    for part in sections:
        m.prism(plaster, part, 3.935, 3.993)
        m.prism(asphalt, part, 3.993, 4.15)
    north = Face(m, (lx, near), (rx, near))
    north.box(patina, 0, north.width, 4.145, 4.35, -.14, .06)
    north.box(timber, 0, north.width, 5.51, 5.66, -.14, .045)
    for i in range(6):
        u = north.width * i / 5
        north.box(timber, u - .041, u + .041, 4.33, 5.52, -.11, .031)
        if i < 5:
            north.pane(fanlight, u + .039, u + north.width / 5 - .039, 4.35, 5.51, -.049)
    north.box(brass, 0, north.width, 4.61, 4.658, -.094, .012)
    for x in (lx, rx - .10):
        sheet(timber, [(x, 5.63, near), (x, 4.61, far), (x + .10, 4.61, far),
                       (x + .10, 5.63, near)], .12)
        for j in range(12):
            z = near + (far - near) * (j + .5) / 12
            h = 5.63 - 1.02 * (j + .5) / 12
            m.box(timber, (x + .05, (4.12 + h) / 2, z), (.10, h - 4.12, (far - near) / 12))
    m.box(timber, ((lx + rx) / 2, 4.375, far - .05), (rx - lx, .52, .10))
    sheet(zinc, [(lx - .19, 5.77, near - .26), (lx - .19, 4.59, far + .24),
                 (rx + .19, 4.59, far + .24), (rx + .19, 5.77, near - .26)], .116)
    for i in range(9):
        x = lx - .10 + (rx - lx + .20) * i / 8
        m.beam(patina, (x, 5.781, near - .26), (x, 4.60, far + .24), .036, .038)

    # Copper dust collector, with a tangential receiving duct and spun cone.
    cx, cz = 3.18, 2.34
    m.box(zinc, (cx, 4.22, cz), (1.80, .14, 1.62))
    for dx in (-.58, .58):
        for dz in (-.48, .48):
            m.beam(iron, (cx + dx, 4.29, cz + dz), (cx + dx * .84, 5.83, cz + dz * .84), .085)
    m.cyl(patina, (cx, 4.64, cz), .19, .78, 18)
    m.cyl(copper, (cx, 5.35, cz), .20, .92, 24, .72)
    m.cyl(copper, (cx, 6.38, cz), .72, 1.14, 28)
    for y in (5.84, 6.14, 6.89):
        m.cyl(patina, (cx, y, cz), .742, .054, 28)
    m.cyl(copper, (cx, 7.05, cz), .75, .21, 28, .39)
    m.cyl(patina, (cx, 7.31, cz), .28, .35, 18)
    m.cyl(iron, (cx, 7.56, cz), .245, .16, 18)
    m.cyl(copper, (cx, 7.70, cz), .51, .16, 24, .09)
    m.box(copper, (4.34, 6.46, cz + .38), (1.77, .36, .40))
    m.box(patina, (5.07, 5.41, cz + .38), (.38, 2.12, .40))
    for y in (4.49, 5.35, 6.36):
        m.box(copper, (5.07, y, cz + .38), (.416, .062, .437))
    m.box(zinc, (5.07, 4.26, cz + .38), (.66, .24, .68))

    # Counter, cutting boards and a low sloping pastry vitrine at the end of the queue.
    counter = [(-5.28, -2.85), (1.73, -2.85), (2.24, -2.34), (2.24, -1.69), (-5.28, -1.69)]
    m.prism(iron, counter, floor, .30)
    m.prism(timber, counter, .30, 1.035)
    m.prism(stone, counter, 1.035, 1.135)
    for i in range(7):
        x = -4.78 + i * .97
        m.box(maple, (x, .664, -2.859), (.81, .49, .019))
        m.box(timber, (x, .664, -2.872), (.70, .386, .016))
    m.box(brass, (-1.77, .326, -2.863), (7.02, .032, .027))
    for x, length in ((-4.11, 1.83), (-2.03, 1.88)):
        m.box(maple, (x, 1.169, -2.30), (length, .068, .84))
    m.box(zinc, (.34, 1.166, -2.34), (2.65, .062, .827))
    m.box(maple, (.34, 1.202, -2.34), (2.49, .028, .718))
    low, high = 1.55, 1.75
    for x in (-.992, 1.658):
        m.quad(glass, (x, 1.197, -2.746), (x, low, -2.746),
               (x, high, -1.927), (x, 1.197, -1.927))
        for z, h in ((-2.746, low), (-1.927, high)):
            m.beam(brass, (x, 1.19, z), (x, h, z), .025)
        m.beam(brass, (x, low, -2.746), (x, high, -1.927), .027)
    m.quad(glass, (-.992, 1.195, -2.746), (-.992, low, -2.746),
           (1.658, low, -2.746), (1.658, 1.195, -2.746))
    m.quad(glass, (-.992, low, -2.746), (-.992, high, -1.927),
           (1.658, high, -1.927), (1.658, low, -2.746))
    for z, h in ((-2.746, low), (-1.927, high)):
        m.box(brass, (.333, h, z), (2.67, .027, .031))

    def baker_transform(x, y, z, angle):
        c, s = cos(radians(angle)), sin(radians(angle))
        return lambda u, h, v: (x + u * c - v * s, y + h, z + u * s + v * c)

    def loaf(x, y, z, rx, rz, h, yaw, round_boule):
        place = baker_transform(x, y, z, yaw)

        def surface(u, v, lift=0, height=None):
            height = .22 + .78 * sqrt(max(0, 1 - u * u - v * v)) if height is None else height
            return place(rx * (u + .055 * v * v), h * height + lift, rz * (v + .078 * u * u))

        rings = []
        for rad, height in ((.78, 0), (1.0, .22), (.88, None), (.64, None), (.34, None)):
            rings.append([surface(rad * cos(tau * i / 16), rad * sin(tau * i / 16), height=height)
                          for i in range(16)])
        for j, (a, b) in enumerate(zip(rings, rings[1:])):
            for i in range(16):
                m.quad((base_crust, crust, crust, gold)[j], a[i - 1], b[i - 1], b[i], a[i])
        for i in range(16):
            m.tri(gold, rings[-1][i - 1], surface(0, 0), rings[-1][i])
            m.tri(base_crust, place(0, 0, 0), rings[0][i - 1], rings[0][i])

        def slash(u, v, du, dv):
            length = hypot(du, dv)
            for width, lift, mat in ((.105, .004, base_crust), (.068, .008, crumb)):
                pairs = []
                for j in range(7):
                    k = j / 6
                    w = width * (.09 + .91 * sin(pi * k))
                    a, b = u + k * du, v + k * dv + .045 * sin(pi * k)
                    pairs.append((surface(a - dv / length * w, b + du / length * w, lift),
                                  surface(a + dv / length * w, b - du / length * w, lift)))
                for a, b in zip(pairs, pairs[1:]):
                    m.quad(mat, a[0], b[0], b[1], a[1])
        if round_boule:
            slash(-.64, -.39, 1.16, .69)
            slash(-.43, .40, .42, -.34)
            slash(.08, .58, .34, -.31)
        else:
            for u in (-.62, -.17, .29):
                slash(u, -.46, .32, .88)

    def croissant(x, y, z, yaw):
        place = baker_transform(x, y, z, yaw)
        rings = []
        for j in range(17):
            t = (j - 8) / 8
            radius = (.017 + .087 * (1 - abs(t) ** 1.65)) * (.84 if j % 3 == 1 else 1)
            slope = (1.05 if t >= 0 else -1.05) * abs(t) ** .65
            side = 1 / hypot(1, slope)
            rings.append([place(.241 * t - slope * side * radius * cos(tau * i / 8),
                                .83 * radius + .83 * radius * sin(tau * i / 8),
                                .153 * abs(t) ** 1.65 + side * radius * cos(tau * i / 8))
                          for i in range(8)])
        for j, (a, b) in enumerate(zip(rings, rings[1:])):
            for i in range(8):
                m.quad(crust if j % 3 == 1 else gold, a[i - 1], b[i - 1], b[i], a[i])
        for ring in (rings[0], rings[-1][::-1]):
            for i in range(1, 7):
                m.tri(crust, ring[0], ring[i], ring[i + 1])

    for x, z, ax, az, h, yaw, boule in (
        (-4.65, -2.43, .30, .255, .235, 17, True), (-4.00, -2.45, .29, .26, .24, -12, True),
        (-3.54, -2.11, .27, .23, .216, 32, True), (-4.43, -1.99, .32, .19, .21, -6, False),
        (-2.62, -2.29, .415, .195, .21, 72, False), (-2.06, -2.31, .428, .191, .22, 79, False),
        (-1.52, -2.30, .40, .20, .21, 68, False)):
        loaf(x, 1.203, z, ax, az, h, yaw, boule)
    for row, z in enumerate((-2.57, -2.24)):
        for j in range(4):
            croissant(-.63 + j * .63 + .04 * row, 1.217, z, (-1) ** (row + j) * (8 + 4 * j))

    # A thick firebrick arch surrounds a real chamber with a dark vault and lit rear coals.
    ox, oz, spring, radius, rise = -2.99, .43, 1.53, .91, .54
    m.box(firebrick, (ox, .651, oz + .93), (3.29, .982, 1.98))
    for x in (ox - 1.275, ox + 1.275):
        m.box(firebrick, (x, 1.34, oz + .93), (.73, .40, 1.98))
    arch = [(ox - radius * cos(pi * k / 14), spring + rise * sin(pi * k / 14)) for k in range(15)]
    face = [(ox - 1.645, spring), *arch, (ox + 1.645, spring),
            (ox + 1.645, 2.36), (ox + 1.43, 2.63), (ox - 1.43, 2.63), (ox - 1.645, 2.36)]
    m.profile(firebrick, face, oz - .060, oz + 1.84)
    m.box(char, (ox, 1.628, oz + 1.78), (1.84, 1.02, .09))
    m.box(char, (ox, 1.153, oz + .80), (1.91, .044, 1.96))
    for k in range(11):
        a, b = (k + .053) * pi / 11, (k + .947) * pi / 11
        voussoir = [(ox + (radius + w) * cos(t), spring + (rise + w) * sin(t))
                    for t, w in ((a, 0), (a, .163), (b, .163), (b, 0))]
        m.profile(clay if k % 3 else copper, voussoir, oz - .118, oz - .054)
    for k in range(7):
        m.cyl(ember if k % 3 else base_crust, (ox - .58 + k * .18, 1.201, oz + 1.48 + .065 * (k % 2)),
              .128 - (k % 3) * .013, .062 + .015 * (k % 2), 8, .075)
    m.box(char, (ox, 1.113, oz - .215), (2.35, .080, .51))
    m.box(copper, (ox, 2.61, oz + .98), (1.29, .16, .98))
    m.cyl(char, (ox, 3.98, oz + 1.02), .246, 2.68, 16)
    m.cyl(patina, (ox, 4.83, oz + 1.02), .39, .22, 16, .251)
    m.cyl(copper, (ox, 5.37, oz + 1.02), .329, .13, 16, .11)
    m.beam(maple, (-1.22, .39, 1.13), (-1.42, 2.50, 1.30), .049)
    m.profile(maple, [(-1.39, .33), (-1.34, .22), (-1.09, .235), (-1.035, .34),
                      (-1.09, .67), (-1.26, .755), (-1.36, .64)], 1.090, 1.158)

    # A rolling proofing rack leaves the sightline to the oven open from the corner.
    px, pz = .03, 1.32
    for dx in (-.78, .78):
        for dz in (-.379, .379):
            m.box(iron, (px + dx, .25, pz + dz), (.108, .165, .132))
            m.box(zinc, (px + dx, 1.55, pz + dz), (.059, 2.53, .059))
    for j in range(7):
        y = .45 + .367 * j
        m.box(zinc, (px, y, pz), (1.64, .038, .83))
        for z in (pz - .409, pz + .409):
            m.box(iron, (px, y + .026, z), (1.64, .043, .024))
        if j in (2, 4, 5):
            for k in range(3):
                x = px - .49 + .49 * k
                m.cyl(maple, (x, y + .080, pz), .168, .122, 12, .199)
                m.cyl(linen, (x, y + .152, pz), .189, .036, 12, .14)
    m.box(maple, (2.79, 1.035, .98), (1.70, .115, .95))
    for x in (2.07, 3.50):
        for z in (.59, 1.36):
            m.box(timber, (x, .57, z), (.10, .82, .10))
    m.box(linen, (3.02, 1.108, .95), (.68, .035, .52), 7)
    for x, z in ((-4.65, -2.12), (-1.59, -2.14), (1.33, -2.19), (2.42, .65)):
        m.cyl(iron, (x, 3.69, z), .019, .49, 8)
        m.cyl(copper, (x, 3.38, z), .225, .18, 18, .071)
        m.cyl(opal, (x, 3.263, z), .172, .075, 16, .209)

    # Flour sacks sit clear of the service-door swing on a slatted skid.
    for z in (3.84, 4.34):
        m.box(timber, (6.50, .064, z), (.74, .11, .10))
    for j in range(4):
        m.box(maple, (6.22 + j * .19, .139, 4.09), (.157, .046, .77))
    for x, z, sx, sz, height in ((6.37, 3.95, .19, .19, .55), (6.63, 4.18, .215, .185, .54)):
        layers = []
        for y, rad in ((0, .79), (.13, 1.0), (.62, .96), (.87, .70), (.94, .40), (1, .41)):
            layers.append([(x + sx * rad * cos(tau * k / 12) + .032 * y, .162 + height * y,
                            z + sz * rad * sin(tau * k / 12)) for k in range(12)])
        for j, (a, b) in enumerate(zip(layers, layers[1:])):
            for i in range(12):
                m.quad(timber if j == 4 else linen, a[i - 1], b[i - 1], b[i], a[i])
        for i in range(1, 11):
            m.tri(linen, layers[-1][0], layers[-1][i + 1], layers[-1][i])
