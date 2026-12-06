"""Embarcadero Custom House, with its harbour time ball and bonded-goods weighing bay."""
from math import cos, pi, sin, tau


TITLE = "Таможня Embarcadero"
CATEGORY = "Общественное здание"


class Face:
    """Coordinates along a wall, above the datum and out from its face."""

    def __init__(self, m, x, z, side=0):
        self.m, self.x, self.z = m, x, z
        self.ux, self.uz, self.nx, self.nz, self.yaw = (
            (1, 0, 0, -1, 0), (0, 1, 1, 0, -90),
            (-1, 0, 0, 1, 180), (0, -1, -1, 0, 90))[side]

    def p(self, u, y, d):
        return (self.x + u * self.ux + d * self.nx, y,
                self.z + u * self.uz + d * self.nz)

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def solid(self, mat, ring, back, face):
        """Extrude a convex wall ornament. The ring may have either winding."""
        if sum(a * y - b * x for (a, b), (x, y) in zip(ring, ring[1:] + ring[:1])) < 0:
            ring = ring[::-1]
        rear = [self.p(u, y, back) for u, y in ring]
        front = [self.p(u, y, face) for u, y in ring]
        for i in range(1, len(ring) - 1):
            self.m.tri(mat, front[0], front[i + 1], front[i])
            self.m.tri(mat, rear[0], rear[i], rear[i + 1])
        for i in range(len(ring)):
            self.m.quad(mat, rear[i - 1], front[i - 1], front[i], rear[i])

    def disk(self, mat, u, y, radius, back, face, count=36):
        self.solid(mat, [(u + radius * cos(tau * i / count), y + radius * sin(tau * i / count))
                         for i in range(count)], back, face)


def build(m):
    wall = m.mat("Pale harbour sandstone", "#d0b894", .82, finish="concrete")
    cut = m.mat("Honed buff limestone", "#ead2a9", .71, finish="plaster")
    band = m.mat("Honey sandstone bed", "#b99b77", .83, finish="concrete")
    base = m.mat("Grained quay granite", "#958b7e", .87, finish="concrete")
    floor = m.mat("Sand worn terrazzo", "#beb19a", .78, finish="concrete")
    green = m.mat("Salt green copper", "#4d8276", .52, .43)
    seam = m.mat("Verdigris folded moulding", "#78a393", .43, .46)
    deep = m.mat("Old bronze", "#384b47", .44, .48)
    ink = m.mat("Petrol clock enamel", "#203e3e", .34, .18)
    gold = m.mat("Brushed harbour brass", "#c5a366", .37, .57)
    light = m.mat("Clock opal", "#ffe4af", .36, .12, emission=.21)
    glass = m.mat("Cylinder sash glass", "#637e83", .23, .38)
    recess = m.mat("Shadow inside reveals", "#494942", .83)
    oak = m.mat("Waxed cargo oak", "#786348", .73, finish="wood")
    roof = m.mat("Warm slate roof", "#666e69", .89)

    street = Face(m, 0, -8.40)
    right = Face(m, 15.30, 0, 1)
    back = Face(m, 0, 8.40, 2)
    left = Face(m, -15.30, 0, 3)
    tx, tz = -12.15, -5.55
    axis = 3.15
    street_bays = [axis + 4.62 * j for j in range(-2, 3)]

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def arch(f, u, bay, rx, spring, ry, top, inside, outside, wedges=11):
        # A continuous vaulted soffit; the slightly separated voussoirs project beyond it.
        points = [(-bay / 2, spring)]
        points += [(rx * cos(pi * k / 16), spring + ry * sin(pi * k / 16))
                   for k in range(16, -1, -1)]
        points.append((bay / 2, spring))
        for (a, y), (b, h) in zip(points, points[1:]):
            a, b = u + a, u + b
            m.quad(wall, f.p(a, y, outside), f.p(a, top, outside),
                   f.p(b, top, outside), f.p(b, h, outside))
            m.quad(wall, f.p(b, h, inside), f.p(b, top, inside),
                   f.p(a, top, inside), f.p(a, y, inside))
            m.quad(wall, f.p(a, y, outside), f.p(b, h, outside),
                   f.p(b, h, inside), f.p(a, y, inside))
        a, b = u - bay / 2, u + bay / 2
        m.quad(wall, f.p(a, top, outside), f.p(a, top, inside),
               f.p(b, top, inside), f.p(b, top, outside))
        m.quad(wall, f.p(a, spring, outside), f.p(a, spring, inside),
               f.p(a, top, inside), f.p(a, top, outside))
        m.quad(wall, f.p(b, spring, inside), f.p(b, spring, outside),
               f.p(b, top, outside), f.p(b, top, inside))
        for i in range(wedges):
            a, b = pi * (i + .024) / wedges, pi * (i + .976) / wedges
            crown = i == wedges // 2
            thick = .42 if crown else .28
            ring = [(u + r * cos(t), spring + h * sin(t)) for t, r, h in (
                (a, rx, ry), (a, rx + .29, ry + thick),
                (b, rx + .29, ry + thick), (b, rx, ry))]
            f.solid(cut if crown or i % 4 == 1 else wall, ring, outside - .035,
                    outside + (.19 if crown else .10))

    def bullnose_column(x, z):
        m.box(base, (x, .71, z), (.91, .42, .90))
        m.cyl(cut, (x, 1.00, z), .455, .16, 12, .40)
        m.cyl(wall, (x, 1.85, z), .354, 1.58, 12, .296)
        m.cyl(cut, (x, 2.70, z), .32, .16, 12, .46)
        m.box(cut, (x, 2.86, z), (.96, .18, .94))

    def glazing(f, u, bottom, top, width, d):
        mid, h = (bottom + top) / 2, top - bottom
        def rectangle(inset, depth):
            return [f.p(u + dx * (width / 2 - inset), mid + dy * (h / 2 - inset), depth)
                    for dx, dy in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
        rim, pane = rectangle(0, d + .065), rectangle(.09, d + .010)
        for i in range(4):
            m.quad(deep, rim[i - 1], rim[i], pane[i], pane[i - 1])
        m.quad(glass, *pane)
        f.box(deep, u, mid, d + .07, .078, h - .10, .088)
        f.box(deep, u, bottom + h * .65, d + .075, width - .10, .086, .08)

    def portal(f, u, d):
        y = .49
        for k in (-1, 1):
            f.box(cut, u + k * 1.34, 1.99, d + .12, .32, 3.0, .48)
            f.box(oak, u + k * .58, y + 1.25, d - .13, 1.13, 2.50, .14)
            f.box(glass, u + k * .58, y + 1.64, d - .035, .88, 1.32, .07)
            f.box(gold, u + k * .18, y + 1.05, d + .055, .052, .38, .11)
        glazing(f, u, 3.00, 3.52, 2.36, d - .18)
        f.box(cut, u, 3.70, d + .13, 3.09, .28, .52)

    # The public stair and the clear covered passage have independent floors.
    block(base, -15.49, 15.48, 0, .34, -8.66, 8.58)
    block(floor, -15.41, 15.40, .34, .50, -8.62, 8.54)
    for step in range(3):
        block(floor if step == 2 else base, -8.62, 15.40, .16 * step, .16 * (step + 1),
              -10.16 + .40 * step, -8.56)
    block(wall, -14.72, 13.77, .50, 5.31, -5.42, 7.86)
    block(wall, -14.76, 14.76, 5.32, 12.21, -7.85, 7.85)
    block(cut, -15.37, 15.37, 4.97, 5.24, -8.66, 8.43)
    block(band, -15.45, 15.46, 5.24, 5.56, -8.75, 8.53)
    block(cut, -15.51, 15.50, 5.56, 5.72, -8.83, 8.60)

    for j, u in enumerate(street_bays):
        arch(street, u, 4.62, 1.78, 2.90, 1.59, 5.03, -.81, .25)
        for k in (-1, 1):
            street.box(wall, u + k * 1.88, 2.72, -2.90, .85, 4.44, .46)
        if j == 2:
            portal(street, u, -2.79)
            for k in (-1, 1):
                lamp = u + k * 1.34
                street.box(deep, lamp, 2.45, -2.39, .13, .13, .43)
                m.cyl(light, street.p(lamp, 2.67, -2.21), .12, .39, 6, .17)
                m.cyl(deep, street.p(lamp, 2.91, -2.21), .20, .12, 6, .067)
        else:
            glazing(street, u, 1.27, 3.66, 2.87, -2.90)
            street.box(cut, u, 1.19, -2.72, 3.17, .18, .57)
            for dx in (-.87, -.44, .44, .87):
                street.box(deep, u + dx, 2.45, -2.63, .055, 2.28, .07)
    for j in range(6):
        x = -8.40 + 4.62 * j
        street.box(wall, x, 1.73, -.39, .87, 2.46, 1.00)
        bullnose_column(x, -8.64)
    # The outermost corner opens sideways onto the quay.
    arch(right, -7.05, 2.80, 1.04, 2.77, 1.31, 5.01, -.61, .016, 9)
    for z in (-8.28, -5.82):
        right.box(wall, z, 1.70, -.15, .41, 2.40, .61)

    def office_bay(f, u, pitch, principal=False):
        w = min(2.52, pitch - 1.12)
        jamb = (pitch - w) / 2
        for k in (-1, 1):
            f.box(wall, u + k * (w + jamb) / 2, 8.93, -.28, jamb, 6.44, .58)
        for low, high in ((5.70, 6.18), (9.02, 10.12), (11.54, 12.18)):
            f.box(wall, u, (low + high) / 2, -.28, w, high - low, .58)
        glazing(f, u, 6.14, 9.07, w + .04, -.44)
        glazing(f, u, 10.08, 11.59, w + .04, -.43)
        f.box(cut, u, 6.13, .045, w + .41, .18, .39)
        f.box(cut, u, 9.12, .055, w + .42, .20, .39)
        f.box(band, u, 10.09, .030, w + .22, .13, .25)
        if principal:
            for k in (-1, 1):
                f.box(cut, u + k * (w / 2 + .09), 7.60, .050, .19, 2.88, .30)
            f.solid(cut, [(u - 1.60, 9.21), (u, 9.68), (u + 1.60, 9.21)], -.05, .26)
    for u in street_bays:
        office_bay(street, u, 4.62, True)
    for j in range(6):
        u = -8.40 + j * 4.62
        street.box(cut, u, 8.94, .17, .40, 6.25, .48)
        street.box(cut, u, 11.97, .23, .77, .34, .56)
        street.box(band, u, 5.95, .20, .74, .44, .50)
    for i in range(6):
        office_bay(back, (i - 2.5) * 5.10, 5.10)
    for f in (right, left):
        for i in range(4 if f is right else 3):
            office_bay(f, (i - 1.5) * 4.20, 4.20)

    def ground_bay(f, u, pitch, service_door=False):
        w, low, high = (2.34, .50, 3.47) if service_door else (2.54, 1.24, 3.68)
        for k in (-1, 1):
            f.box(wall, u + k * (pitch + w) / 4, 2.75, -.25,
                  (pitch - w) / 2, 4.50, .56)
        f.box(wall, u, (high + 5.0) / 2, -.25, w, 5.0 - high, .56)
        if service_door:
            portal(f, u, -.42)
        else:
            f.box(base, u, (.50 + low) / 2, -.23, w, low - .50, .58)
            glazing(f, u, low - .02, high + .02, w + .03, -.44)
            f.box(cut, u, low, .03, w + .24, .16, .32)
        f.box(band, u, high + .11, -.03, w + .26, .21, .29)
    for i in range(6):
        ground_bay(back, (i - 2.5) * 5.10, 5.10, i == 2)
    for u in (-6.14, -1.55, 3.04):
        ground_bay(left, u, 4.59)
    for u in (-3.29, 6.07):
        ground_bay(right, u, 4.68)

    # A curb scale, its bronze steelyard and a half-open oak loading wicket on the quay.
    dock = 1.39
    for k in (-1, 1):
        right.box(wall, dock + k * 1.98, 2.75, -.34, .72, 4.50, .74)
        right.box(cut, dock + k * 1.66, 2.16, -.56, .22, 3.32, 1.25)
    right.box(wall, dock, 4.48, -.36, 3.29, 1.09, .77)
    right.box(recess, dock, 2.12, -1.47, 3.35, 3.25, .10)
    right.box(oak, dock, 3.49, -.46, 3.19, .90, .15)
    for y in (3.23, 3.48, 3.73):
        right.box(deep, dock, y, -.359, 3.18, .045, .07)
    block(base, 15.22, 18.06, 0, .42, -1.51, 3.83)
    block(floor, 15.24, 18.00, .42, .51, -1.44, 3.76)
    right.box(deep, dock, .59, 1.12, 2.51, .16, 2.45)
    for n in range(6):
        right.box(oak, dock + (n - 2.5) * .39, .70, 1.12, .375, .09, 2.33)
    sx, sz = 16.81, -.31
    m.cyl(deep, (sx, .67, sz), .26, .31, 12, .20)
    m.cyl(deep, (sx, 1.27, sz), .13, 1.04, 12, .10)
    m.box(gold, (sx, 1.86, sz + .31), (.10, .103, 1.35))
    for z, w in ((-.69, .18), (.28, .13)):
        m.box(deep, (sx, 1.87, z), (.21, .27, w))
    m.cyl(gold, (sx, 1.56, sz + .93), .037, .60, 8)
    for y, rad in ((1.28, .17), (1.36, .14)):
        m.cyl(deep, (sx, y, sz + .93), rad, .075, 10)
    for d in (-1, 1):
        z = dock + d * 1.80
        m.beam(deep, (15.32, 3.13, z), (16.71, 3.89, z), .105)
        m.beam(deep, (15.32, 4.11, z), (16.86, 3.86, z), .12)
    awning = [(15.23, 4.13), (16.95, 3.85), (16.95, 4.00), (15.23, 4.28)]
    m.profile(green, awning, dock - 2.10, dock + 2.10)
    right.box(deep, dock, 4.64, .06, 3.65, .45, .16)
    m.sign("WEIGHMASTER", right.p(dock, 4.64, .152), 2.75, .28, -90, "#f2dbad")

    # A flat urban roof with a copper corona, parapet and a glazed inspection-hall monitor.
    for material, half_x, half_z, low, high in (
            (band, 15.40, 8.51, 12.09, 12.34), (cut, 15.56, 8.66, 12.34, 12.51),
            (green, 15.77, 8.86, 12.51, 12.75), (seam, 15.82, 8.90, 12.75, 12.84),
            (roof, 15.46, 8.54, 12.84, 12.93)):
        block(material, -half_x, half_x, low, high, -half_z, half_z)
    for f, half, count in ((street, 15.30, 22), (back, 15.30, 22),
                            (right, 8.40, 12), (left, 8.40, 12)):
        f.box(wall, 0, 13.12, -.04, 2 * half, .45, .31)
        f.box(seam, 0, 13.38, -.04, 2 * half + .18, .10, .43)
        for i in range(count):
            u = (i + .5) * 2 * half / count - half
            if (f is street and u < -8.45) or (f is left and u > 1.90):
                continue
            f.box(cut, u, 12.32, .19, .34, .32, .40)
    block(deep, -.29, 6.27, 12.88, 13.34, -.52, 5.78)
    skylight = [(-.36, 13.31), (2.99, 14.48), (6.34, 13.31)]
    m.profile(glass, skylight, -.56, 5.82)
    for z in (-.59, .46, 1.53, 2.60, 3.67, 4.74, 5.81):
        for end in (-.36, 6.34):
            m.beam(green, (end, 13.34, z), (2.99, 14.51, z), .09)
    m.box(seam, (2.99, 14.51, 2.64), (.16, .12, 6.55))

    # Shallow classical pediment and the relief seal of the port weighing authority.
    eave, peak, wing = 12.91, 14.86, 7.02
    ped = [(axis - wing, eave), (axis, peak), (axis + wing, eave)]
    m.profile(wall, ped, -8.90, -7.39)
    m.profile(green, [(axis - wing - .17, eave), (axis, peak + .07),
                      (axis + wing + .17, eave), (axis + wing + .17, eave + .16),
                      (axis, peak + .26), (axis - wing - .17, eave + .16)], -9.05, -7.35)
    for k in (-1, 1):
        m.beam(cut, (axis + k * 6.87, eave + .02, -8.97),
               (axis, peak + .01, -8.97), .30, .20)
    street.disk(band, axis, 13.68, .64, .48, .57, 20)
    street.disk(cut, axis, 13.68, .55, .565, .62, 20)
    for u in (-.26, .26):
        m.beam(gold, street.p(axis + u, 13.87, .65), street.p(axis + u, 13.56, .65), .047)
        street.solid(gold, [(axis + u - .14, 13.58), (axis + u, 13.47),
                            (axis + u + .14, 13.58)], .63, .68)
    street.box(gold, axis, 13.84, .65, .76, .07, .08)
    street.box(gold, axis, 13.67, .65, .076, .48, .08)
    street.box(deep, axis, 5.32, .41, 6.70, .52, .17)
    m.sign("CUSTOM HOUSE", street.p(axis, 5.32, .508), 4.86, .37, color="#f4d8a2")

    # The west corner rises independently of the public stair and the pediment.
    def course(mat, half, corner, low, high):
        h, k = half, half - corner
        outline = [(-k, -h), (k, -h), (h, -k), (h, k),
                   (k, h), (-k, h), (-h, k), (-h, -k)]
        m.prism(mat, [(tx + x, tz + z) for x, z in outline], low, high)

    for mat, w, c, lo, hi in (
            (base, 3.99, .32, 0, .55), (band, 3.84, .34, .55, 1.10),
            (wall, 3.75, .37, 1.10, 5.22), (cut, 3.89, .40, 5.22, 5.50),
            (wall, 3.70, .42, 5.50, 12.26), (cut, 3.91, .46, 12.26, 12.58),
            (green, 4.02, .53, 12.58, 12.85), (wall, 3.50, .60, 12.85, 13.68),
            (cut, 3.62, .68, 13.68, 13.94), (wall, 3.11, .74, 13.94, 20.25),
            (band, 3.30, .75, 20.25, 20.52), (cut, 3.52, .85, 20.52, 20.80),
            (wall, 3.38, .79, 20.80, 25.37), (cut, 3.58, .85, 25.37, 25.62),
            (green, 3.73, .92, 25.62, 25.84), (seam, 3.78, .95, 25.84, 25.96)):
        course(mat, w, c, lo, hi)

    def arch_window(f, width, bottom, spring, rise, d):
        poly = [(-width, bottom), (width, bottom)]
        poly += [(width * cos(pi * k / 16), spring + rise * sin(pi * k / 16))
                 for k in range(17)]
        f.solid(deep, poly, d, d + .072)
        glazing(f, 0, bottom + .12, spring - .03, width * 2 - .23, d + .08)
        for k in range(1, 6):
            t = pi * k / 6
            m.beam(gold, f.p(0, spring, d + .142),
                   f.p((width - .13) * cos(t), spring + (rise - .09) * sin(t), d + .142), .058)
        f.box(cut, 0, bottom - .08, d + .09, width * 2 + .49, .19, .40)

    for side in range(4):
        f = Face(m, tx, tz, side)
        if side in (0, 3):
            arch_window(f, 1.46, 1.35, 3.36, 1.02, 3.755)
            for k in (-1, 1):
                glazing(f, k * 1.00, 6.38, 10.94, 1.54, 3.71)
                for level in range(7):
                    f.box(cut if level % 2 else wall, k * 2.88, 1.43 + 1.56 * level,
                          3.75, .77 if level % 2 else 1.04, 1.44, .24)
            f.box(cut, 0, 11.08, 3.80, 4.17, .24, .39)
        arch_window(f, 1.27, 14.78, 18.15, 1.12, 3.115)
        for k in (-1, 1):
            f.box(band, k * 1.45, 16.94, 3.10, .24, 4.35, .29)
        for y in (15.29, 15.63, 15.97):
            f.box(green, 0, y, 3.34, 2.39, .12, .13)

        # Four enamel dials with tapered solid hands, paired quarter marks and brass hubs.
        cy = 23.08
        def dial_ring(r, d):
            return [f.p(r * cos(tau * i / 32), cy + r * sin(tau * i / 32), d) for i in range(32)]
        ring = dial_ring(2.08, 3.365)
        for mat, r, d in ((band, 2.08, 3.49), (cut, 1.97, 3.59), (green, 1.84, 3.67),
                          (gold, 1.74, 3.72)):
            inner = dial_ring(r, d)
            for i in range(len(ring)):
                m.quad(mat, ring[i - 1], inner[i - 1], inner[i], ring[i])
            ring = inner
        for i in range(1, len(ring) - 1):
            m.tri(ink, ring[0], ring[i + 1], ring[i])
        for j in range(12):
            t = tau * j / 12
            for offset in ((-.073, .073) if j % 3 == 0 else (0,)):
                def index_point(r):
                    return f.p(r * sin(t) + offset * cos(t), cy + r * cos(t) - offset * sin(t), 3.76)
                m.beam(light, index_point(1.34 if j % 3 == 0 else 1.42),
                       index_point(1.62), .078)
        for t, length, w, d in ((pi * .315, .99, .115, 3.80), (-pi / 3, 1.38, .085, 3.89)):
            shape = [(r * sin(t) + q * cos(t), cy + r * cos(t) - q * sin(t))
                     for r, q in ((-.22, 0), (.19, w), (length * .77, w * .68),
                                  (length, 0), (length * .77, -w * .68), (.19, -w))]
            f.solid(light, shape, d - .033, d + .027)
        f.disk(gold, 0, cy, .17, 3.91, 3.99, 16)

    for dx in (-2.68, 2.68):
        for dz in (-2.68, 2.68):
            x, z = tx + dx, tz + dz
            m.cyl(cut, (x, 14.14, z), .45, .43, 12, .38)
            m.cyl(wall, (x, 17.12, z), .35, 5.56, 12, .30)
            m.cyl(cut, (x, 20.05, z), .33, .34, 12, .48)

    # Eight open lantern bays under a ribbed copper dome. Its mast carried a noon time ball.
    m.cyl(deep, (tx, 26.92, tz), .77, 2.0, 12)
    angles = [-pi / 2 - pi / 8 + tau * k / 8 for k in range(8)]
    for t in angles:
        x, z = tx + 3.12 * cos(t), tz + 3.12 * sin(t)
        m.cyl(cut, (x, 26.14, z), .43, .37, 12, .34)
        m.cyl(wall, (x, 27.10, z), .30, 1.60, 12, .26)
        m.cyl(cut, (x, 27.99, z), .31, .23, 12, .43)
    m.cyl(green, (tx, 28.18, tz), 3.58, .31, 32, 3.66)
    silhouette = ((28.32, 3.65), (28.58, 3.47), (29.13, 3.35), (29.81, 3.02),
                  (30.48, 2.44), (31.03, 1.69), (31.43, .76), (31.62, .42))
    circular = [(cos(tau * j / 32), sin(tau * j / 32)) for j in range(32)]
    for (lo, r), (hi, s) in zip(silhouette, silhouette[1:]):
        for i, (a, b) in enumerate(circular):
            c, d = circular[i - 1]
            m.quad(green, (tx + r * c, lo, tz + r * d), (tx + s * c, hi, tz + s * d),
                   (tx + s * a, hi, tz + s * b), (tx + r * a, lo, tz + r * b))
        for t in angles:
            m.beam(seam, (tx + r * cos(t), lo + .012, tz + r * sin(t)),
                   (tx + s * cos(t), hi + .012, tz + s * sin(t)), .097)
    m.cyl(gold, (tx, 31.73, tz), .44, .23, 16, .25)
    m.cyl(deep, (tx, 32.84, tz), .095, 2.1, 12, .054)
    for lo, r, hi, s in ((32.43, .17, 32.57, .41), (32.57, .41, 32.85, .51),
                         (32.85, .51, 33.13, .41), (33.13, .41, 33.28, .16)):
        m.cyl(gold, (tx, (lo + hi) / 2, tz), r, hi - lo, 16, s)
