"""A cast-iron bookstore on the sharp end of a coastal city block."""

from math import atan2, cos, degrees, exp, hypot, pi, sin
from random import Random


TITLE = "Книжный магазин Paper Nautilus"
CATEGORY = "Магазин"


class Wall:
    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def point(self, u, y, d):
        return self.x + u * self.tx + d * self.tz, y, self.z + u * self.tz - d * self.tx

    def plan(self, u, d):
        x, _, z = self.point(u, 0, d)
        return x, z

    def box(self, mat, u, y, d, width, height, depth):
        self.m.box(mat, self.point(u, y, d), (width, height, depth), self.yaw)

    def beam(self, mat, a, b, width, depth=None):
        self.m.beam(mat, self.point(*a), self.point(*b), width, depth)

    def sign(self, words, u, y, d, width, height, ink):
        self.m.sign(words, self.point(u, y, d), width, height, self.yaw, ink)

    def pane(self, mat, left, right, low, high, d):
        self.m.quad(mat, self.point(left, low, d), self.point(left, high, d),
                    self.point(right, high, d), self.point(right, low, d))

    def ribbon(self, mat, lower, upper, face, back):
        """Swept arch moulding or spandrel, including the soffit and both end cuts."""
        for i in range(len(lower) - 1):
            section = (lower[i], upper[i], upper[i + 1], lower[i + 1])
            a, b, c, e = (self.point(u, y, face) for u, y in section)
            aa, bb, cc, ee = (self.point(u, y, back) for u, y in section)
            self.m.quad(mat, a, b, c, e)
            self.m.quad(mat, ee, cc, bb, aa)
            self.m.quad(mat, b, bb, cc, c)
            self.m.quad(mat, e, ee, aa, a)
            if i == 0:
                self.m.quad(mat, a, aa, bb, b)
            if i == len(lower) - 2:
                self.m.quad(mat, c, cc, ee, e)


def build(m):
    green = m.mat("Sea-green cast iron", "#39786d", .43, .23)
    dark = m.mat("Bottle-green iron shadows", "#214944", .46, .22)
    edge = m.mat("Celadon moulding", "#99bba1", .46, .14)
    brass = m.mat("Brushed brass", "#c89a56", .40, .49)
    clay = m.mat("Pale ochre pressed brick", "#e4c59c", .85, finish="brick")
    terra = m.mat("Glazed biscuit terra cotta", "#efd8b0", .48)
    stone = m.mat("Grey sandstone thresholds", "#928d79", .82, finish="concrete")
    wood = m.mat("Oiled oak shelving", "#ae7850", .67, finish="wood")
    floor = m.mat("Honey maple floor", "#cd9c70", .66, finish="wood")
    liner = m.mat("Warm cream lining", "#ead4ae", .78, finish="plaster")
    roof = m.mat("Weathered zinc", "#637472", .55, .28)
    felt = m.mat("Slate roof felt", "#535c59", .9, finish="concrete")
    plate = m.mat("Clear plate glass", "#c0dbd9", .13, .04, alpha=.09)
    fan = m.mat("Seafoam fanlight", "#a1c9ba", .19, .06, alpha=.32)
    glass = m.mat("Blue-green upstairs glass", "#678f94", .23, .28)
    sky = m.mat("Sky-facing glazing", "#98b7b7", .21, .24)
    shade = m.mat("Shaded upstairs glass", "#526d71", .25, .23)
    opal = m.mat("Opal pendant glass", "#ffe4ac", .29, emission=.48)
    paper = m.mat("Ivory page edges", "#e6ce9f", .84, emission=.05)
    inks = [m.mat(name + " bookcloth", tint, .78, emission=.095) for name, tint in (
        ("Vermilion", "#bf5848"), ("Mustard", "#dab35f"), ("Petrol", "#4b8e88"),
        ("Indigo", "#4e6281"), ("Aubergine", "#875469"), ("Moss", "#8e9b65"),
        ("Parchment", "#d9c39d"))]

    corners = [(-1.42, -8.55), (1.34, -8.55), (6.55, 7.85), (-5.82, 7.85)]
    walls = [Wall(m, a, corners[(i + 1) % 4]) for i, a in enumerate(corners)]
    prow, east, rear, west = walls

    def outline(distance):
        result = []
        for i, (x, z) in enumerate(corners):
            a, b = walls[i - 1], walls[i]
            scale = distance / (1 + a.tx * b.tx + a.tz * b.tz)
            result.append((x + scale * (a.tz + b.tz), z - scale * (a.tx + b.tx)))
        return result

    m.prism(stone, outline(.095), 0, .13)
    m.prism(floor, outline(-.025), .13, .165)
    for mat, y0, y1, reach in ((liner, 5.755, 5.79, -.09), (edge, 5.79, 5.88, .105),
                               (dark, 5.88, 6.38, .066), (brass, 6.32, 6.37, .103),
                               (terra, 6.38, 6.52, .185), (clay, 6.52, 6.86, .0),
                               (terra, 6.86, 6.97, .102), (clay, 9.02, 9.25, .0),
                               (terra, 9.25, 9.37, .12), (green, 9.37, 9.48, .205),
                               (edge, 9.48, 9.59, .29)):
        m.prism(mat, outline(reach), y0, y1)

    def arcade(w, start, end, entrance=False):
        u, half = (start + end) / 2, (end - start) / 2
        r = half - (.285 if entrance else .32)
        spring, rise, count = 3.98, 1.41, 12

        def curve(extra):
            return [(u - (r + extra) * cos(pi * k / count),
                     spring + (rise + extra) * sin(pi * k / count)) for k in range(count + 1)]

        inner, middle, outer = curve(0), curve(.15), curve(.226)
        w.ribbon(dark, inner, middle, .113, -.30)
        w.ribbon(edge, middle, outer, .155, -.005)
        w.ribbon(green, outer, [(x, 5.79) for x, _ in outer], .042, -.31)
        spring_gap = half - r
        for side in (-1, 1):
            post = u + side * (r + spring_gap * .5)
            w.box(green, post, 2.07, -.144, spring_gap, 3.82, .367)
            w.box(green, u + side * (half - (spring_gap - .226) / 2), 4.88, -.134,
                  spring_gap - .226, 1.82, .35)
        if not entrance:
            w.box(green, u, .375, -.12, 2 * r, .42, .30)
            w.box(dark, u, .39, .041, 2 * r - .20, .235, .053)
            w.box(edge, u, .595, -.056, 2 * r + .065, .116, .42)
            w.pane(plate, u - r, u + r, .646, spring - .025, -.223)
        pane_d = -.225
        hub = w.point(u, spring, pane_d)
        for a, b in zip(inner, inner[1:]):
            m.tri(fan, hub, w.point(*a, pane_d), w.point(*b, pane_d))
        w.box(dark, u, spring - .015, -.13, 2 * r, .095, .218)
        for k in (2, 4, 6, 8, 10):
            x, y = inner[k]
            w.beam(green, (u, spring, -.145), (x, y, -.145), .052, .08)
        small = [(u + (x - u) * .32, spring + (y - spring) * .32) for x, y in inner[::2]]
        rim = [(u + (x - u) * .35, spring + (y - spring) * .35) for x, y in inner[::2]]
        w.ribbon(brass, small, rim, -.076, -.114)
        w.box(terra, u, spring + rise + .108, .128, .18, .32, .20)

    for w in (east, west):
        pitch = w.length / 4
        for j in range(4):
            arcade(w, j * pitch, (j + 1) * pitch)
        for j in range(5):
            u = min(w.length - .115, max(.115, j * pitch))
            for mat, y, width, h, depth, d in (
                (stone, .29, .45, .26, .49, -.016), (dark, .60, .40, .38, .42, .025),
                (green, 2.27, .29, 2.99, .33, .079), (edge, 2.28, .115, 2.76, .073, .256),
                (brass, 3.73, .37, .085, .42, .08), (green, 3.86, .50, .19, .48, .08),
                (edge, 4.00, .60, .115, .50, .076)):
                w.box(mat, u, y, d, width, h, depth)
    arcade(prow, 0, prow.length, True)

    # The outer iron portal shelters a separate pair of glazed oak doors.
    mid = prow.length / 2
    prow.box(stone, mid, .18, -.19, 2.29, .057, 1.11)
    for side in (-1, 1):
        prow.box(green, mid + side * 1.064, 2.075, -.37, .094, 3.79, .58)
        prow.box(wood, mid + side * .849, 1.42, -.53, .10, 2.46, .132)
        prow.pane(plate, mid + side * .957 - .062, mid + side * .957 + .062, .30, 2.61, -.59)
        leaf = mid + side * .398
        for du in (-.366, .366):
            prow.box(wood, leaf + du, 1.37, -.55, .075, 2.36, .12)
        for y, h in ((.374, .365), (1.05, .09), (2.50, .104)):
            prow.box(wood, leaf, y, -.55, .734, h, .12)
        prow.box(brass, leaf, .36, -.480, .62, .225, .03)
        prow.pane(plate, leaf - .33, leaf + .33, .55, 2.45, -.566)
        prow.box(brass, mid + side * .105, 1.25, -.448, .046, .39, .077)
    prow.box(dark, mid, 2.78, -.52, 2.20, .44, .17)
    prow.sign("BOOKS", mid, 2.78, -.423, 1.63, .30, "#fff0cf")
    prow.pane(plate, mid - 1.02, mid + 1.02, 3.0, 3.93, -.238)
    for s in (-.34, .34):
        prow.box(green, mid + s, 3.47, -.158, .07, .94, .13)
    for s in (-.91, .91):
        prow.beam(brass, (mid + s, 3.37, .08), (mid + s, 2.91, .79), .045)
    prow.box(green, mid, 2.90, .306, 2.46, .097, 1.01)
    prow.box(brass, mid, 2.875, .823, 2.48, .08, .045)
    east.sign("PAPER NAUTILUS", east.length * .43, 6.112, .081, 7.3, .375, "#fff0ca")
    west.sign("PAPER NAUTILUS", west.length * .55, 6.112, .081, 6.9, .375, "#fff0ca")
    prow.sign("BOOKSELLERS", mid, 6.112, .081, 2.47, .257, "#fff0ca")

    # Tall divided-light sashes sit behind the biscuit-brick piers on every elevation.
    for w, count in ((prow, 1), (east, 4), (rear, 3), (west, 4)):
        pitch = w.length / count
        for j in range(count):
            u = (j + .5) * pitch
            width = pitch - (.42 if w is prow else .89)
            panes = 3 if w is prow or (w is east and j in (0, 3)) else 2
            for s in (-1, 1):
                w.box(clay, u + s * (pitch + width) / 4, 7.995, -.134,
                      (pitch - width) / 2, 2.05, .268)
                w.box(terra, u + s * (width / 2 + .049), 7.99, -.016, .10, 2.04, .31)
            for i in range(panes):
                sub = width / panes
                p = u - width / 2 + (i + .5) * sub
                w.pane((glass, shade, sky)[(i + 2 * j) % 3], p - sub / 2, p + sub / 2,
                       6.97, 8.53, -.215)
                w.pane(sky, p - sub / 2, p + sub / 2, 8.54, 9.02, -.215)
                if i:
                    w.box(green, p - sub / 2, 8.00, -.105, .094, 2.05, .24)
            for y, h, d in ((7.008, .076, -.114), (7.77, .063, -.142),
                             (8.535, .078, -.118), (8.996, .071, -.112)):
                w.box(dark, u, y, d, width + .05, h, .152)
            w.box(terra, u, 6.93, .052, width + .29, .117, .36)
            w.box(terra, u, 9.074, .054, width + .39, .134, .365)
            for s in (-1, 1):
                w.box(green, u + s * (width / 2 - .18), 9.242, .068, .135, .23, .30)

    # Rear loading door, high stockroom lights and rainwater heads.
    door_u = rear.length * .50
    for lo, hi, u in ((0, door_u - .94, 2.21), (door_u + .94, rear.length, rear.length - 2.21)):
        rear.box(clay, (lo + hi) / 2, 2.2175, -.167, hi - lo, 4.105, .334)
        rear.box(clay, (lo + hi) / 2, 5.48, -.167, hi - lo, .62, .334)
        for a, b in ((lo, u - 1.03), (u + 1.03, hi)):
            rear.box(clay, (a + b) / 2, 4.72, -.167, b - a, .90, .334)
        for s in (-1, 1):
            rear.box(terra, u, 4.72 + s * .425, -.055, 2.24, .12, .39)
            rear.box(terra, u + s * .993, 4.72, -.066, .087, .75, .32)
        for i in (-1, 0, 1):
            p = u + i * .635
            rear.pane(glass, p - .3175, p + .3175, 4.35, 5.09, -.185)
            if i:
                rear.box(dark, u + i * .3175, 4.72, -.12, .075, .77, .12)
    rear.box(clay, door_u, 4.28, -.167, 1.88, 3.02, .334)
    for i in (-1, 1):
        rear.box(green, door_u + i * .455, 1.457, -.18, .895, 2.57, .15)
        rear.box(dark, door_u + i * .455, .90, -.091, .69, 1.06, .041)
        rear.box(shade, door_u + i * .455, 2.12, -.09, .66, .72, .038)
        rear.box(brass, door_u + i * .11, 1.29, -.045, .05, .29, .067)
    rear.box(terra, door_u, 2.813, -.005, 2.19, .15, .41)
    for u in (.50, rear.length - .50):
        m.cyl(roof, rear.point(u, 4.78, .132), .071, 8.83, 12)
        rear.box(roof, u, 9.12, .11, .26, .29, .285)
        for y in (1.0, 3.7, 6.51, 8.67):
            rear.box(brass, u, y, .125, .22, .066, .185)

    # This L-shaped reading gallery opens above the shop's street-facing aisle.
    top_u, rise_count, tread = 10.59, 17, .315
    stair_inner, stair_outer = -1.96, -.715
    lip = [(-2.39, -4.02), (-.66, -4.02), (-.43, .90), (.48, 1.41),
           (1.29, 1.41), east.plan(top_u, stair_inner), east.plan(top_u, stair_outer),
           east.plan(top_u, -.235)]
    gallery = lip + [(6.13, 7.52), (-5.39, 7.52)]
    m.prism(dark, gallery, 2.94, 3.09)
    m.prism(floor, gallery, 3.09, 3.15)

    def guard(a, b):
        dx, dz = b[0] - a[0], b[1] - a[1]
        n = max(1, round(hypot(dx, dz) / .55))
        for i in range(n + 1):
            x, z = a[0] + dx * i / n, a[1] + dz * i / n
            m.box(green, (x, 3.625, z), (.045, .95, .045))
        for h, mat, thick in ((3.49, dark, .035), (4.09, brass, .069)):
            m.beam(mat, (a[0], h, a[1]), (b[0], h, b[1]), thick)

    for i in (0, 1, 2, 3, 4, 6):
        guard(lip[i], lip[i + 1])
    start = top_u - rise_count * tread
    step_h = (3.15 - .165) / rise_count
    stair_d = (stair_outer + stair_inner) / 2
    for d in (stair_inner, stair_outer):
        east.beam(green, (start, .165, d), (top_u, 3.05, d), .093, .17)
        east.beam(brass, (start, 1.145, d), (top_u, 4.09, d), .067)
    for i in range(rise_count):
        u = start + (i + .5) * tread
        y = .165 + (i + 1) * step_h
        east.box(wood, u, y - .045, stair_d, tread + .026, .09, stair_outer - stair_inner + .08)
        east.box(green, u - tread / 2 + .028, y - step_h / 2, stair_d,
                 .047, step_h - .012, stair_outer - stair_inner)
        if i % 2 == 0:
            for d in (stair_inner, stair_outer):
                east.box(green, u, y + .43, d, .044, .88, .044)

    # Runs of a shared trim size have individual bindings and a continuous top page edge.
    def bookcase(w, center, base, back, width, rows, seed):
        rng = Random(seed)
        level_h = .397
        height = rows * level_h + .145
        w.box(wood, center, base + height / 2, back, width, height, .072)
        for s in (-1, 1):
            w.box(wood, center + s * (width / 2 - .034), base + height / 2,
                  back - .183, .068, height, .405)
        for j in range(rows + 1):
            y = base + .091 + j * level_h
            w.box(wood, center, y, back - .18, width, .051, .43)
            if j == rows:
                continue
            u, end = center - width / 2 + .086, center + width / 2 - .082
            while u + .10 < end:
                first, bottom = u, y + .026
                top = bottom + rng.uniform(.239, .356)
                d = back - rng.uniform(.294, .362)
                edition = rng.choice(inks)
                for i in range(rng.randint(4, 9)):
                    size = min(end - u, rng.uniform(.049, .107))
                    if size < .027:
                        break
                    a, b = u, u + size - .004
                    cloth = edition if i % 3 else rng.choice(inks)
                    m.quad(cloth, w.point(a, bottom, d), w.point(b, bottom, d),
                           w.point(b, top, d), w.point(a, top, d))
                    if i % 4 == 2:
                        m.quad(brass, w.point(a + .007, top - .093, d - .001),
                               w.point(b - .007, top - .093, d - .001),
                               w.point(b - .007, top - .076, d - .001), w.point(a + .007, top - .076, d - .001))
                    u += size
                m.quad(paper, w.point(first, top, d), w.point(u, top, d),
                       w.point(u, top, d + .205), w.point(first, top, d + .205))
                m.quad(edition, w.point(first, bottom, d), w.point(first, top, d),
                       w.point(first, top, d + .205), w.point(first, bottom, d + .205))
                u += rng.uniform(.015, .07)

    for j, u in enumerate((2.30, 5.75, 9.30)):
        bookcase(west, u, .168, -.61, 2.85, 4, 70 + j)
        bookcase(west, u, 3.15, -.48, 2.70, 5, 17 + j)
    for j, u in enumerate((2.69, rear.length - 2.69)):
        bookcase(rear, u, .168, -.61, 3.35, 4, 20 + j)
        bookcase(rear, u, 3.15, -.53, 3.22, 5, 40 + j)

    def faceout(w, u, base, d, width, height, color, accent):
        w.box(paper, u, base + height / 2, d, width, height - .022, .040)
        w.box(color, u, base + height / 2, d + .027, width + .012, height, .021)
        w.box(accent, u, base + height * .71, d + .040, width * .73, height * .12, .009)
        m.tri(accent, w.point(u - width * .29, base + height * .16, d + .045),
              w.point(u + width * .18, base + height * .54, d + .045),
              w.point(u + width * .32, base + height * .16, d + .045))

    for w, u, d in ((east, 2.46, -.81), (east, 13.96, -.90), (west, 13.32, -.82)):
        w.box(dark, u, .56, d, 1.83, .77, .52)
        w.box(wood, u, .986, d, 2.10, .086, .79)
        w.box(wood, u, 1.115, d - .20, 1.92, .17, .39)
        for i, (offset, h) in enumerate(((-.67, .39), (-.27, .47), (.15, .41), (.61, .46))):
            faceout(w, u + offset, 1.202, d - .16, .29, h, inks[(1 + 2 * i) % 7], paper)
        for i in range(3):
            w.box(inks[i], u + .46, 1.07 + i * .053, d + .19, .36, .049, .23)

    # A reading table and facing chairs occupy the deep end of the upper gallery.
    m.box(wood, (.50, 3.93, 4.60), (2.12, .09, 1.05))
    for x in (-.38, 1.38):
        for z in (4.23, 4.97):
            m.box(dark, (x, 3.54, z), (.082, .78, .082))
    for x, z, s in ((.50, 3.85, -1), (.50, 5.36, 1)):
        m.box(green, (x, 3.61, z), (.58, .08, .52))
        m.box(green, (x, 3.91, z + s * .23), (.54, .48, .065))
        for dx in (-.21, .21):
            for dz in (-.18, .18):
                m.box(wood, (x + dx, 3.36, z + dz), (.057, .42, .057))
    for i in range(3):
        m.box(inks[i], (-.06, 3.998 + .049 * i, 4.56), (.32, .045, .245), 8 - 7 * i)
    for x, z, drop in ((.23, -5.28, 1.06), (-.13, -1.47, .84), (1.73, 4.31, .49)):
        m.cyl(brass, (x, 5.75 - drop / 2, z), .025, drop, 8)
        m.cyl(green, (x, 5.65 - drop, z), .265, .22, 18, top_radius=.075)
        m.cyl(opal, (x, 5.516 - drop, z), .215, .09, 18, top_radius=.245)

    # The clerestory ridge follows the wedge towards its narrow prow.
    m.prism(felt, outline(-.13), 9.56, 9.61)
    for w in walls:
        w.box(green, w.length / 2, 9.70, -.082, w.length + .08, .23, .19)
        w.box(roof, w.length / 2, 9.82, -.075, w.length + .14, .059, .245)
    z1, z2, bottom, peak = -2.48, 4.98, 9.76, 10.68
    left, right, ridge = -1.63, 1.52, -.11
    m.profile(green, [(left, 9.61), (right, 9.61), (right, bottom),
                      (ridge, peak), (left, bottom)], z1, z2)
    for eave in (left, right):
        for j in range(5):
            a = z1 + (z2 - z1) * j / 5 + .052
            b = z1 + (z2 - z1) * (j + 1) / 5 - .052
            p = [(eave, bottom + .033, a), (ridge, peak + .033, a),
                 (ridge, peak + .033, b), (eave, bottom + .033, b)]
            m.quad(sky if eave == right else glass, *(reversed(p) if eave == left else p))
        for j in range(6):
            z = z1 + (z2 - z1) * j / 5
            m.beam(roof, (eave, bottom + .038, z), (ridge, peak + .038, z), .075)
    m.box(roof, (ridge, peak + .052, (z1 + z2) / 2), (.15, .105, z2 - z1 + .18))

    # A chambered shell in relief crowns the clipped bow. The ribs terminate on the coil.
    cx = -.04
    crown = [(cx - 1.58, 9.47), (cx + 1.58, 9.47), (cx + 1.58, 9.80),
             (cx + 1.34, 9.80), (cx + 1.34, 10.04)]
    crown.extend((cx + 1.22 * cos(pi * i / 20), 10.04 + .86 * sin(pi * i / 20)) for i in range(21))
    crown.extend(((cx - 1.34, 10.04), (cx - 1.34, 9.80), (cx - 1.58, 9.80)))
    m.profile(terra, crown, -8.745, -8.305)
    field = [(cx - 1.14, 9.64), (cx + 1.14, 9.64)]
    field.extend((cx + 1.14 * cos(pi * i / 20), 10.01 + .74 * sin(pi * i / 20)) for i in range(21))
    m.profile(green, field, -8.775, -8.732)
    def coil(t):
        radius = .123 * exp(.192 * t)
        angle = t + .79
        return cx + .89 * radius * cos(angle), 10.085 + .73 * radius * sin(angle)

    finish = 3.05 * pi
    spiral = [coil(finish * i / 29) for i in range(30)]
    inner_edge, outer_edge = [], []
    for i, (x, y) in enumerate(spiral):
        a, b = spiral[max(0, i - 1)], spiral[min(i + 1, len(spiral) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        scale = .035 / hypot(dx, dy)
        inner_edge.append((x - dy * scale, y + dx * scale))
        outer_edge.append((x + dy * scale, y - dx * scale))
    m.profile(brass, inner_edge + outer_edge[::-1], -8.832, -8.767)
    for i in range(11):
        t = finish - 2 * pi + i * 2 * pi / 10
        a = coil(max(0, t - 2 * pi + .26))
        b = coil(t)
        c = ((a[0] + b[0]) / 2 + .045, (a[1] + b[1]) / 2 + .046)
        m.beam(edge, (*a, -8.802), (*c, -8.802), .036)
        m.beam(edge, (*c, -8.802), (*b, -8.802), .036)
