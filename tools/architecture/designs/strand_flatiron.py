"""A terracotta office wedge with folded steel bay windows and a rooftop drawing studio."""

from math import atan, atan2, cos, degrees, hypot, pi, radians, sin


TITLE = "Башня Strand Flatiron"
CATEGORY = "Высотка"


class Wall:
    def __init__(self, a, b):
        self.x, self.z = a
        dx, dz = b[0] - a[0], b[1] - a[1]
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def plan(self, u, d=0):
        return self.x + self.tx * u + self.tz * d, self.z + self.tz * u - self.tx * d

    def point(self, u, y, d=0):
        x, z = self.plan(u, d)
        return x, y, z

    def pane(self, m, mat, a, b, low, high, d):
        m.quad(mat, self.point(a, low, d), self.point(a, high, d),
               self.point(b, high, d), self.point(b, low, d))

    def block(self, m, mat, u, y, d, width, height, depth):
        m.box(mat, self.point(u, y, d), (width, height, depth), self.yaw)


def walls(plan):
    return [Wall(a, plan[(i + 1) % len(plan)]) for i, a in enumerate(plan)]


def offset(plan, reach):
    sides = walls(plan)
    result = []
    for i, (x, z) in enumerate(plan):
        a, b = sides[i - 1], sides[i]
        d = reach / (1 + a.tx * b.tx + a.tz * b.tz)
        result.append((x + d * (a.tz + b.tz), z - d * (a.tx + b.tx)))
    return result


def build(m):
    clay = m.mat("Strand fired terracotta", "#be7055", .74, finish="plaster")
    glaze = m.mat("Salmon slip-glazed terracotta", "#dd9571", .48)
    oxblood = m.mat("Cordovan ceramic tile", "#874e43", .53)
    biscuit = m.mat("Buff sandstone trim", "#e0bd94", .73, finish="concrete")
    stone = m.mat("Sanded charcoal granite", "#706d66", .64, finish="concrete")
    steel = m.mat("Blue-black rolled steel", "#394d54", .44, .36)
    pewter = m.mat("Weathered blue steel", "#73878a", .37, .44)
    copper = m.mat("Verdigris roofing", "#638780", .51, .38)
    brass = m.mat("Satin brass", "#c99c62", .35, .58)
    glass = [m.mat(name, shade, .24, .33) for name, shade in (
        ("Marine grey glass", "#5a7682"), ("Clouded bay glass", "#77929a"),
        ("Shaded bay glass", "#4c6772"), ("Warm drawn shade", "#9d9b8b"))]
    clear = m.mat("Vestibule plate glass", "#bdd2d0", .14, .06, alpha=.19)
    oak = m.mat("Quarter-sawn oak", "#a67751", .59, finish="wood")
    plaster = m.mat("Warm lobby plaster", "#d4bda1", .82, finish="plaster")
    deck = m.mat("Roofing and flashings", "#696e69", .83, finish="concrete")
    opal = m.mat("Honey opal glass", "#ffe4aa", .38, emission=.48)

    angle = radians(-6)
    ca, sa = cos(angle), sin(angle)

    def site(x, z):
        return ca * x + sa * z, -sa * x + ca * z

    def xyz(x, y, z):
        xx, zz = site(x, z)
        return xx, y, zz

    radius, nose, back, slope = 4.05, -14.6, 16.95, .395
    tangent = atan(slope)
    arc = [-pi + tangent + (pi - 2 * tangent) * i / 12 for i in range(13)]
    local = [(radius * cos(a), nose + radius * sin(a)) for a in arc]
    heel = local[-1][0] + slope * (back - local[-1][1])
    shoulder = heel - slope * 1.22
    local += [(shoulder, back - 1.22), (heel - 1.60, back), (3.40, back),
              (3.40, back - 2), (-3.40, back - 2), (-3.40, back),
              (-heel + 1.60, back), (-shoulder, back - 1.22)]
    plan = [site(x, z) for x, z in local]
    sides = walls(plan)

    def course(mat, outline, reach, low, high):
        m.prism(mat, offset(outline, reach), low, high)

    def parapet(outline, low, height):
        inner = offset(outline, -.34)
        for i, side in enumerate(walls(outline)):
            j = (i + 1) % len(inner)
            side.pane(m, glaze, 0, side.length, low, low + height, 0)
            reverse = Wall(inner[j], inner[i])
            reverse.pane(m, clay, 0, reverse.length, low, low + height, 0)
            a, b = outline[i], outline[j]
            ix, iz = inner[i]
            jx, jz = inner[j]
            h = low + height
            m.quad(biscuit, (a[0], h, a[1]), (ix, h, iz), (jx, h, jz), (b[0], h, b[1]))

    # A sheltered pavement continues around both acute corners of the entrance.
    course(stone, plan, .53, 0, .13)
    course(biscuit, plan, .40, .13, .22)
    core = [site(x, z) for x, z in local[:13] + [(heel, back), (-heel, back)]]
    course(plaster, core, -3.34, .22, 6.27)
    course(clay, plan, .20, 6.24, 6.81)
    course(oxblood, plan, .38, 6.81, 6.98)
    course(biscuit, plan, .56, 6.98, 7.24)

    def vestibule(w, u, width, entry, display):
        left, right, d = u - width / 2, u + width / 2, -1.50
        if not entry and not display:
            w.pane(m, steel, left, right, .23, 4.85, d)
            for a, b in ((left + .11, u - .045), (u + .045, right - .11)):
                w.pane(m, glass[1], a, b, .78, 2.80, d + .022)
                w.pane(m, glass[0], a, b, 2.91, 4.75, d + .022)
            w.block(m, oxblood, u, .48, d + .035, width, .52, .16)
            return
        w.pane(m, clear, left, right, .25, 4.85, d)
        for end in (left, right):
            w.block(m, steel, end, 2.58, d, .095, 4.72, .12)
        w.block(m, steel, u, 2.85, d, width, .13, .15)
        if entry:
            w.block(m, oak, u, 1.48, d + .025, 2.36, 2.52, .12)
            for hand in (-1, 1):
                q = u + hand * .567
                w.pane(m, glass[1], q - .46, q + .46, .71, 2.60, d + .094)
                w.block(m, brass, u + hand * .20, 1.32, d + .163, .054, .56, .084)
            w.block(m, brass, u, 2.76, d + .074, 2.52, .12, .17)
            w.block(m, stone, u, .252, d + .18, 2.66, .065, .57)
        elif display:
            w.block(m, oak, u, .70, d - .72, width * .74, .82, .78)
            w.block(m, biscuit, u, 1.15, d - .72, width * .79, .10, .87)
            for i, shift in enumerate((-.24, .03, .23)):
                y, r = (1.42, .20) if i == 1 else (1.33, .15)
                m.cyl(oxblood if i == 1 else glaze, w.point(u + shift * width, y, d - .68),
                      r, 2 * (y - 1.20), 8, r * .64)
            w.block(m, steel, u, .41, d + .035, width, .36, .14)

    def arcade(w, count, entries=(), main=False, showcase=False):
        pitch = w.length / count
        body = min(.75, pitch * .21)
        r = (pitch - body) / 2
        spring = 3.68 if main else 3.36
        rise = min(1.70, r * .79)
        ceiling = 6.245
        steps = 9
        for bay in range(count):
            u = (bay + .5) * pitch
            angles = [pi * j / steps for j in range(steps + 1)]
            opening = [(u - r * cos(t), spring + rise * sin(t)) for t in angles]
            lip = [(u - (r + .19) * cos(t), spring + (rise + .25) * sin(t)) for t in angles]
            for j, ((a, lo), (b, hi)) in enumerate(zip(opening, opening[1:])):
                c, up = lip[j]
                e, top = lip[j + 1]
                arch = biscuit if j == steps // 2 or main else glaze
                m.quad(clay, w.point(a, lo, .225), w.point(a, ceiling, .225),
                       w.point(b, ceiling, .225), w.point(b, hi, .225))
                m.quad(biscuit, w.point(a, lo, .34), w.point(b, hi, .34),
                       w.point(b, hi, -.96), w.point(a, lo, -.96))
                m.quad(arch, w.point(a, lo, .34), w.point(c, up, .34),
                       w.point(e, top, .34), w.point(b, hi, .34))
                m.quad(glaze, w.point(c, up, .34), w.point(c, up, .225),
                       w.point(e, top, .225), w.point(e, top, .34))
                m.quad(clay, w.point(b, hi, -.96), w.point(b, ceiling, -.96),
                       w.point(a, ceiling, -.96), w.point(a, lo, -.96))
            vestibule(w, u, pitch - .20, bay in entries, showcase and bay in (2, 4))
        for j in range(count + 1):
            u = j * pitch
            w.block(m, clay, u, (ceiling + .22) / 2, -.37, body, ceiling - .22, 1.22)
            w.block(m, stone, u, .47, -.35, body + .11, .50, 1.36)
            w.block(m, biscuit, u, spring - .10, -.34, body + .23, .19, 1.42)

    central = Wall(plan[3], plan[9])
    arcade(central, 1, (0,), main=True)
    for i, j in ((0, 3), (9, 12)):
        arcade(Wall(plan[i], plan[j]), 1)
    arcade(sides[12], 7, (0,), showcase=True)
    arcade(sides[-1], 7, (5,), showcase=True)
    for i in (14, 18):
        arcade(sides[i], 3, (1,))
    for i in (13, 15, 17, 19):
        w = sides[i]
        w.block(m, clay, w.length / 2, 3.235, -.34, w.length + .07, 6.03, 1.18)
    stair = sides[16]
    wlen = stair.length
    stair.block(m, oxblood, wlen / 2, 3.24, -.77, wlen, 6.04, .52)
    stair.block(m, steel, wlen / 2, 2.16, -.46, 3.64, 3.88, .18)
    for j in range(8):
        stair.block(m, pewter, wlen / 2, .61 + j * .43, -.35, 3.45, .083, .08)

    # The curved marquee leads to a pair of oak doors tucked behind its straight chord.
    canopy = [site(-3.62 * cos(pi * j / 14), -17.27 - 3.50 * sin(pi * j / 14))
              for j in range(15)]
    canopy.extend((site(3.62, -16.52), site(-3.62, -16.52)))
    m.prism(brass, offset(canopy, .06), 3.19, 3.29)
    m.prism(steel, canopy, 3.29, 3.61)
    m.prism(copper, offset(canopy, .10), 3.61, 3.70)
    board = Wall(site(-1.83, -20.71), site(1.83, -20.71))
    board.block(m, steel, 1.83, 3.58, .042, 3.66, .72, .17)
    m.sign("STRAND", board.point(1.83, 3.58, .14), 3.08, .45, board.yaw, "#f5d399")
    for hand in (-1, 1):
        m.beam(brass, xyz(hand * 2.62, 3.71, -19.16), xyz(hand * 2.15, 5.19, -17.25), .069)
        m.cyl(opal, xyz(hand * 1.60, 3.15, -18.64), .17, .08, 12)

    start = 7.24
    # Bottom, shaft and attic have different sash pitches, sill projections and oriel depths.
    groups = [(3, 3.48, .70, .29), (10, 3.21, 1.32, .16), (4, 3.48, .99, .37)]
    top = start + sum(n * h for n, h, _, _ in groups)
    m.prism(clay, plan, start, top)
    for side_id in (12, 14, 18, len(sides) - 1):
        w = sides[side_id]
        count = 7 if side_id in (12, len(sides) - 1) else 3
        for j in range(count + 1):
            u = j * w.length / count
            w.block(m, glaze, u, (start + top) / 2, .14, .45, top - start, .40)

    def sash(w, a, b, y, high, seed, d, paired, steel_back=False):
        if not steel_back:
            w.pane(m, steel, a, b, y, high, d)
        pieces = 2 if paired else 1
        for j in range(pieces):
            left = a + j * (b - a) / pieces + .067
            right = a + (j + 1) * (b - a) / pieces - .067
            tint = 1 if seed % 9 in (0, 1, 2) else 2 if seed % 7 == 4 else 0
            if steel_back and not paired:
                w.pane(m, glass[tint], left, right, y + .09, high - .08, d + .021)
                continue
            split = high - .58
            w.pane(m, glass[tint], left, right, y + .09, split, d + .021)
            w.pane(m, glass[3 if (seed + j) % 17 == 6 else tint], left, right,
                   split + .071, high - .08, d + .021)

    def oriel(w, u, width, base, n, height, depth, seed):
        outer = [(u - width / 2, .04), (u - width * .34, depth),
                 (u + width * .34, depth), (u + width / 2, .04)]
        ring = [w.plan(s, d) for s, d in outer]
        low, high = base + .61, base + n * height - .08
        m.prism(steel, ring, low, high)
        # Folded support plates splay out from the wall beneath each change of projection.
        for i in range(3):
            a, d = outer[i]
            b, e = outer[i + 1]
            m.quad(pewter, w.point(a, base + .12, .035 + .10 * d), w.point(a, low, d),
                   w.point(b, low, e), w.point(b, base + .12, .035 + .10 * e))
        facets = walls(ring)[:3]
        lip = offset(ring, .075)
        for row in range(n):
            floor = base + row * height
            m.prism(pewter, lip, floor + .88, floor + 1.00)
            for i, facet in enumerate(facets):
                sash(facet, .052, facet.length - .052, floor + 1.00, floor + height - .17,
                     seed + row // 2 + i * 3, .021, i == 1, steel_back=True)
                if row and i == 1:
                    facet.pane(m, pewter, .14, facet.length - .14, floor + .21, floor + .47, .024)
        m.prism(pewter, lip, high, high + .14)

    base = start
    for phase, (n, height, projection, ledge) in enumerate(groups):
        for row in range(n):
            y = base + row * height
            course(glaze if phase != 1 else clay, plan, ledge, y + .64, y + .85)
            for i, w in enumerate(sides[:12]):
                tint = 1 if (i // 3 + row // 4) % 5 == 0 else 0
                w.pane(m, glass[tint], .018, w.length - .018, y + .95, y + height - .18, .052)
                w.pane(m, pewter, 0, w.length, y + height - .82, y + height - .72, .068)
        for i in (12, 14, 16, 18, len(sides) - 1):
            w = sides[i]
            flank = i in (12, len(sides) - 1)
            count = 7 if flank else 1 if i == 16 else 3
            pitch = w.length / count
            for bay in range(count):
                u = (bay + .5) * pitch
                if flank and bay in (1, 2, 4, 5):
                    oriel(w, u, pitch * .80, base, n, height, projection, i + bay)
                    continue
                for row in range(n):
                    y = base + row * height
                    width = pitch * (.72 if i == 16 else .73 if flank else .68)
                    sash(w, u - width / 2, u + width / 2, y + .92, y + height - .23,
                         i + bay + row // 3, .046, True)
                    w.pane(m, oxblood, u - width * .38, u + width * .38, y + .18, y + .48, .042)
                    if i == 16:
                        w.block(m, pewter, u, y + height * .60, .12, .14, height * .64, .22)
        base += n * height
        course(oxblood, plan, ledge + .11, base - .21, base - .065)
        course(biscuit if phase != 1 else glaze, plan, ledge + .32, base - .065, base + .11)

    # Half-round steel jambs follow the nose through the whole office stack.
    for i in (0, 3, 6, 9, 12):
        x, z = plan[i]
        m.cyl(pewter, (x, (top + start) / 2, z), .18 if i in (0, 12) else .105,
              top - start, 8)
    course(clay, plan, .35, top + .11, top + .49)
    course(glaze, plan, .66, top + .49, top + .72)
    course(biscuit, plan, .88, top + .72, top + .94)
    roof = top + 1.0
    course(deck, plan, .10, top + .94, roof)
    parapet(offset(plan, .11), roof, .77)

    # A set-back apartment has a continuous terrace and a small barrel-roofed drawing studio.
    apartment = [site(-.80 + .73 * x, 2.30 + .685 * z) for x, z in local]
    cornice = roof + 4.58
    m.prism(steel, apartment, roof, cornice)
    for i, w in enumerate(walls(apartment)):
        if i < 12:
            w.pane(m, glass[1 if i < 6 else 0], .046, w.length - .046, roof + .61, cornice - .45, .05)
            continue
        count = max(1, round(w.length / 3.55))
        pitch = w.length / count
        for j in range(count):
            u = (j + .5) * pitch
            w.pane(m, glass[(j + i) % 3], j * pitch + .11, (j + 1) * pitch - .11,
                   roof + .32, cornice - .44, .037)
            if w.length > 3:
                w.block(m, glaze, j * pitch, (roof + cornice) / 2, .13,
                        .32, cornice - roof, .43)
                w.block(m, pewter, u, (roof + cornice) / 2, .055, .074, cornice - roof - .70, .13)
    course(clay, apartment, .17, roof, roof + .36)
    course(clay, apartment, .26, cornice - .39, cornice)
    course(biscuit, apartment, .62, cornice, cornice + .18)
    course(deck, apartment, .06, cornice + .18, cornice + .26)
    upper = cornice + .26
    parapet(apartment, upper, .55)

    cx, half, z0, z1 = -.82, 5.25, 1.70, 11.84
    spring, rise = upper + 3.18, 2.85
    studio = [site(cx - half, z0), site(cx + half, z0),
              site(cx + half, z1), site(cx - half, z1)]
    m.prism(steel, studio, upper, spring)
    for i, w in enumerate(walls(studio)):
        pitch = w.length / 4
        for j in range(4):
            sash(w, j * pitch + .06, (j + 1) * pitch - .06, upper + .27, spring - .12,
                 i + j, .032, False, steel_back=True)
    # The lunette frames align with the seams of the curved copper roof.
    roof_steps = 14
    curve = [(cx - (half + .22) * cos(pi * j / roof_steps),
              spring + rise * sin(pi * j / roof_steps)) for j in range(roof_steps + 1)]
    for end, sign in ((z0, -1), (z1, 1)):
        for j, ((x, y), (xx, yy)) in enumerate(zip(curve, curve[1:])):
            a, b, c = xyz(cx, spring, end), xyz(x, y, end), xyz(xx, yy, end)
            m.tri(glass[1 if j % 4 < 2 else 0], a, b if sign < 0 else c, c if sign < 0 else b)
            if j in (2, 4, 7, 10, 12):
                m.beam(pewter, xyz(cx, spring, end + sign * .055),
                       xyz(x, y, end + sign * .055), .092)
    for j, ((x, y), (xx, yy)) in enumerate(zip(curve, curve[1:])):
        for k, (front, rear) in enumerate(((z0 - .28, z0 + 1.40), (z0 + 1.40, z1 - 1.40),
                                            (z1 - 1.40, z1 + .28))):
            mat = glass[1] if 4 <= j <= 9 and k == 1 else copper
            m.quad(mat, xyz(x, y + .17, front), xyz(x, y + .17, rear),
                   xyz(xx, yy + .17, rear), xyz(xx, yy + .17, front))
        for end, sign in ((z0 - .28, -1), (z1 + .28, 1)):
            corners = [xyz(x, y, end), xyz(x, y + .17, end),
                       xyz(xx, yy + .17, end), xyz(xx, yy, end)]
            m.quad(pewter, *(corners if sign < 0 else reversed(corners)))
        for z in (z0 + 1.4, (z0 + z1) / 2, z1 - 1.4):
            m.beam(pewter, xyz(x, y + .19, z), xyz(xx, yy + .19, z), .104)
    for hand in (-1, 1):
        m.beam(copper, xyz(cx + hand * (half + .22), spring + .08, z0 - .28),
               xyz(cx + hand * (half + .22), spring + .08, z1 + .28), .20)
