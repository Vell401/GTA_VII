"""Pelican Quay. Landward loggias, a four-dial campanile and a covered landing."""
from math import cos, pi, sin, tau


TITLE = "Паромный вокзал Pelican Quay"
CATEGORY = "Инфраструктура"


class Elevation:
    """Local coordinates run along a facade, up, and out towards the observer."""

    def __init__(self, model, x, z, side=0):
        self.m = model
        self.x, self.z = x, z
        self.ux, self.uz, self.nx, self.nz, self.yaw = (
            (1, 0, 0, -1, 0), (0, 1, 1, 0, -90),
            (-1, 0, 0, 1, 180), (0, -1, -1, 0, 90))[side]

    def p(self, u, y, d):
        return self.x + u * self.ux + d * self.nx, y, self.z + u * self.uz + d * self.nz

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def relief(self, mat, outline, back, front):
        """A backed convex motif. The host masonry or bezel closes its rear."""
        rear = [self.p(u, y, back) for u, y in outline]
        face = [self.p(u, y, front) for u, y in outline]
        for i in range(1, len(face) - 1):
            self.m.tri(mat, face[0], face[i + 1], face[i])
        for i in range(len(face)):
            self.m.quad(mat, rear[i - 1], face[i - 1], face[i], rear[i])

    def arch(self, mat, half_span, rx, spring, ry, top, back, front):
        """Continuous spandrel with an open, barrel-vaulted soffit."""
        foot = [(-half_span, spring)]
        for i in range(15):
            a = pi * (1 - i / 14)
            foot.append((rx * cos(a), spring + ry * sin(a)))
        foot.append((half_span, spring))
        for (u, y), (v, h) in zip(foot, foot[1:]):
            self.m.quad(mat, self.p(u, y, front), self.p(u, top, front),
                        self.p(v, top, front), self.p(v, h, front))
            self.m.quad(mat, self.p(v, h, back), self.p(v, top, back),
                        self.p(u, top, back), self.p(u, y, back))
            self.m.quad(mat, self.p(u, y, front), self.p(v, h, front),
                        self.p(v, h, back), self.p(u, y, back))
        u = half_span
        self.m.quad(mat, self.p(-u, top, front), self.p(-u, top, back),
                    self.p(u, top, back), self.p(u, top, front))
        self.m.quad(mat, self.p(-u, spring, front), self.p(-u, spring, back),
                    self.p(-u, top, back), self.p(-u, top, front))
        self.m.quad(mat, self.p(u, spring, front), self.p(u, top, front),
                    self.p(u, top, back), self.p(u, spring, back))


def build(m):
    brick = m.mat("Wharf red pressed brick", "#ae6a52", .84, finish="brick")
    ashlar = m.mat("Golden Gate sandstone", "#d9b588", .80, finish="concrete")
    buff = m.mat("Lighter limestone dressings", "#f0d7ae", .73, finish="plaster")
    base = m.mat("Grey pier granite", "#968b77", .82, finish="concrete")
    floor = m.mat("Salt worn paving", "#b6aa91", .84, finish="concrete")
    copper = m.mat("Oxidized copper sheet", "#508c80", .50, .40)
    folded = m.mat("Copper folded seams", "#79a598", .44, .45)
    iron = m.mat("Harbor green cast iron", "#284f4b", .44, .42)
    bronze = m.mat("Weathered Admiralty brass", "#b28c52", .43, .56)
    wood = m.mat("Varnished ferryhouse cedar", "#88583b", .64, finish="wood")
    glass = m.mat("Sea blue window glass", "#5a8491", .21, .29)
    dark = m.mat("Deep window reveals", "#2e454b", .74)
    enamel = m.mat("Dark green sign enamel", "#164940", .39, .17)
    ivory = m.mat("Opal glass and dial porcelain", "#fff1cd", .32, emission=.15)
    ink = m.mat("Blued clock steel", "#202e33", .41, .32)

    def arch_stones(f, rx, spring, ry, width, face=0, count=11):
        for i in range(count):
            a, b = pi * (i + .019) / count, pi * (i + .981) / count
            crown = i == count // 2
            out_y = ry + width + (.16 if crown else 0)
            wedge = [(rx * cos(a), spring + ry * sin(a)),
                     ((rx + width) * cos(a), spring + out_y * sin(a)),
                     ((rx + width) * cos(b), spring + out_y * sin(b)),
                     (rx * cos(b), spring + ry * sin(b))]
            f.relief(buff if crown or i % 4 == 1 else ashlar, wedge, face - .07,
                     face + (.24 if crown else .14))

    def hinged_doors(f, d, waiting_window=False):
        # Two bronze-framed leaves share a high transom, with the jambs in the reveal.
        f.box(dark, 0, 1.94, d - .14, 3.64, 3.49, .19)
        f.box(wood, 0, .56, d, 3.47, .69, .14)
        f.box(glass, 0, 2.19, d - .006, 3.47, 2.56, .12)
        for u in (-1.71, -.85, 0, .85, 1.71):
            f.box(iron, u, 1.93, d + .09, .084, 3.43, .12)
        for y in (.90, 2.62, 3.54):
            f.box(iron, 0, y, d + .09, 3.54, .12, .14)
        if not waiting_window:
            for u in (-.20, .20):
                f.box(bronze, u, 1.28, d + .19, .053, .45, .095)

    def pier(f, width, spring, depth):
        f.box(ashlar, 0, (.2 + spring) / 2, -depth / 2, width, spring - .2, depth)
        f.box(base, 0, .48, -depth / 2, width + .13, .57, depth + .14)
        f.box(buff, 0, .79, -depth / 2, width + .19, .11, depth + .20)
        f.box(buff, 0, spring - .08, -depth / 2, width + .26, .21, depth + .23)
        for y in (1.21, 1.72, 2.22):
            f.box(ashlar, 0, y, .028, width - .03, .061, .082)

    def roof(x, z, width, depth, y, rise, hip, seams):
        x0, x1, z0, z1 = x - width / 2, x + width / 2, z - depth / 2, z + depth / 2
        a, b, c, d = (x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)
        left, right = (x0 + hip, y + rise, z), (x1 - hip, y + rise, z)
        m.box(iron, (x, y - .09, z), (width, .18, depth))
        m.quad(copper, a, left, right, b)
        m.tri(copper, b, right, c)
        m.quad(copper, c, right, left, d)
        m.tri(copper, d, left, a)
        for low, high in ((a, left), (b, right), (c, right), (d, left), (left, right)):
            m.beam(folded, low, high, .095)
        for j in range(seams):
            px = left[0] + (j + .5) * (right[0] - left[0]) / seams
            for edge in (z0, z1):
                m.beam(folded, (px, y + .021, edge), (px, y + rise + .021, z), .055)

    # The covered street promenade fronts the recessed doors and the two ticket wickets.
    street, quay, center_z = -6.72, 5.83, -3.99
    m.box(base, (0, .105, -.42), (49.72, .21, 13.03))
    m.box(floor, (0, .114, 7.58), (49.54, .228, 3.96))
    m.prism(floor, [(-3.78, -8.13), (3.78, -8.13), (3.78, -6.87), (-3.78, -6.87)], 0, .16)
    m.box(floor, (0, .092, street - .27), (49.67, .184, .72))
    centers = [5.95 + 5.2 * i for i in range(4)]
    for sign in (-1, 1):
        for index, distance in enumerate(centers):
            x = sign * distance
            f = Elevation(m, x, street)
            f.arch(brick, 2.6, 2.02, 2.66, 2.02, 5.63, -1.02, 0)
            arch_stones(f, 2.02, 2.66, 2.02, .38)
            for u in (-2.21, 2.21):
                f.box(ashlar, u, 2.02, -3.20, .78, 3.64, .50)
            f.box(brick, 0, 4.77, -3.21, 5.2, 1.86, .50)
            if index == 1:
                f.box(wood, 0, .69, -3.04, 3.66, .96, .31)
                f.box(dark, 0, 2.26, -3.57, 3.66, 2.20, .18)
                f.box(glass, 0, 2.42, -3.16, 3.50, 1.82, .09)
                for u in (-1.74, -.59, .59, 1.74):
                    f.box(bronze, u, 2.21, -3.08, .083, 2.06, .105)
                f.box(ashlar, 0, 1.18, -2.94, 3.85, .13, .67)
                f.box(enamel, 0, 3.59, -3.03, 3.63, .49, .22)
                m.sign("TICKETS", f.p(0, 3.59, -2.90), 2.14, .31)
            else:
                hinged_doors(f, -3.02, waiting_window=index == 3)

            # Paired attic windows are set behind a projecting sill and architrave.
            f.box(glass, 0, 6.65, -.39, 3.71, 1.12, .14)
            for u, w in ((-2.23, .74), (0, .23), (2.23, .74)):
                f.box(ashlar, u, 6.63, -.14, w, 1.53, .58)
            for u in (-.91, .91):
                f.box(iron, u, 6.65, -.28, .065, 1.13, .10)
            f.box(iron, 0, 6.87, -.28, 3.68, .065, .11)
            f.box(buff, 0, 6.02, -.08, 3.92, .16, .64)

            r = Elevation(m, x, quay, 2)
            for u in (-2.17, 2.17):
                r.box(brick, u, 2.66, -.12, .86, 4.91, .64)
            r.box(ashlar, 0, 4.60, -.13, 5.20, 1.55, .66)
            if index != 2:
                hinged_doors(r, -.18, waiting_window=index == 1)
            r.box(glass, 0, 6.38, -.23, 4.17, 1.78, .18)
            for u in (-2.35, 2.35):
                r.box(brick, u, 6.41, -.17, .50, 2.10, .63)
            for u in (-1.05, 0, 1.05):
                r.box(iron, u, 6.40, -.06, .075, 1.81, .10)
        for x in (3.35, 8.55, 13.75, 18.95, 24.15):
            pier(Elevation(m, sign * x, street), 1.16, 2.66, 1.02)

    for z in (street + .38, quay - .08):
        m.box(ashlar, (0, 5.67, z), (49.54, .33, 1.05))
        m.box(buff, (0, 5.86, z), (49.77, .14, 1.18))
        m.box(brick, (0, 7.32, z), (49.57, .33, .85))
    m.box(ashlar, (0, 7.54, -.44), (49.91, .29, 12.99))
    m.box(buff, (0, 7.73, -.44), (50.14, .16, 13.24))

    # The end arches return onto the waterfront platform. The middle bays are side entries.
    for side in (-1, 1):
        ends = 1 if side == 1 else 3
        for j in (-1, 0, 1):
            z = -.44 + j * 4.13
            f = Elevation(m, side * 24.71, z, ends)
            f.arch(brick, 2.065, 1.48, 2.66, 1.48, 5.63, -.55, .01)
            arch_stones(f, 1.48, 2.66, 1.48, .30, .02, 9)
            if j == 0:
                hinged_doors(f, -.71)
            f.box(ashlar, 0, 6.68, -.17, 4.13, 1.91, .70)
            f.box(iron, 0, 6.73, .20, 2.69, .93, .12)
            for u in (-.88, 0, .88):
                f.box(glass, u, 6.72, .27, .77, .71, .06)
        for z in (-6.635, -2.505, 1.625, 5.755):
            pier(Elevation(m, side * 24.71, z, ends), 1.17, 2.66, .55)
        for y, h, w in ((5.67, .32, .86), (5.86, .14, 1.02)):
            m.box(buff if y > 5.8 else ashlar, (side * 24.44, y, -.44), (w, h, 12.75))

    roof(0, -.44, 50.46, 13.47, 7.96, 2.70, 5.23, 23)
    for x in (-13.04, 13.04):
        m.box(glass, (x, 10.36, -.44), (11.94, 1.60, 2.40))
        for sx in (-5.91, -3.94, -1.97, 0, 1.97, 3.94, 5.91):
            for sz in (-1.215, 1.215):
                m.box(iron, (x + sx, 10.72, -.44 + sz), (.14, .96, .12))
        roof(x, -.44, 12.52, 2.95, 11.28, .70, 1.43, 7)

    # A true vaulted entrance passes through the foot of the square clock tower.
    entry = Elevation(m, 0, -7.46)
    for u in (-2.87, 2.87):
        entry.box(ashlar, u, 1.66, -3.43, 1.18, 2.90, 6.86)
        entry.box(base, u, .51, .01, 1.36, .60, .45)
        entry.box(buff, u, 3.05, .035, 1.46, .22, .45)
    entry.arch(ashlar, 3.46, 2.28, 3.10, 2.13, 7.70, -6.86, 0)
    arch_stones(entry, 2.28, 3.10, 2.13, .47, 0, 13)
    entry.box(bronze, 0, 6.44, .058, 6.27, .94, .19)
    entry.box(enamel, 0, 6.44, .17, 6.08, .77, .08)
    m.sign("PELICAN QUAY", entry.p(0, 6.44, .22), 5.52, .55)
    for u in (-3.02, 3.02):
        entry.box(iron, u, 2.43, .18, .16, .44, .40)
        entry.box(ivory, u, 2.82, .36, .28, .43, .28)
        entry.box(bronze, u, 3.055, .36, .36, .085, .36)
    m.box(ashlar, (0, 6.41, quay - .15), (6.70, 2.20, .65))
    for x in (-2.93, 2.93):
        m.box(ashlar, (x, 2.79, quay - .15), (.84, 5.15, .65))

    # Shallow paired shaft windows, large clock dials and an open arcaded lantern.
    def course(mat, half, y0, y1):
        m.box(mat, (0, (y0 + y1) / 2, center_z), (2 * half, y1 - y0, 2 * half))

    for mat, w, bottom, top in (
            (buff, 3.55, 7.67, 7.98), (ashlar, 3.34, 7.98, 8.29),
            (brick, 2.58, 8.28, 16.87), (ashlar, 2.92, 16.76, 17.12),
            (buff, 3.04, 17.12, 17.34), (ashlar, 2.80, 17.34, 22.20),
            (buff, 3.03, 22.19, 22.43), (ashlar, 2.91, 22.43, 22.71)):
        course(mat, w, bottom, top)

    def roundel(f, mat, y, radius, back, face, n=36):
        f.relief(mat, [(radius * cos(tau * i / n), y + radius * sin(tau * i / n))
                       for i in range(n)], back, face)

    for side in range(4):
        f = Elevation(m, 0, center_z, side)
        for u in (-2.53, 2.53):
            f.box(ashlar, u, 12.50, 2.57, .51, 8.44, .51)
        for u in (-.83, .83):
            r, sy = .55, 15.18
            window = [(u - r, 10.81), (u + r, 10.81)]
            window += [(u + r * cos(pi * k / 12), sy + r * sin(pi * k / 12))
                       for k in range(13)]
            f.relief(dark, window, 2.57, 2.61)
            f.box(glass, u, 13.10, 2.64, .82, 4.32, .05)
            f.box(iron, u, 13.32, 2.68, .079, 4.65, .075)
            for y in (11.95, 13.19, 14.43):
                f.box(iron, u, y, 2.68, 1.02, .090, .08)
            f.box(buff, u, 10.73, 2.66, 1.32, .18, .36)
        for u in (-1.53, 0, 1.53):
            f.box(ashlar, u, 13.24, 2.65, .18, 5.28, .26)
        f.box(buff, 0, 16.10, 2.63, 3.42, .16, .29)

        cy = 19.78
        roundel(f, iron, cy, 2.04, 2.79, 2.94)
        roundel(f, bronze, cy, 1.91, 2.93, 3.013)
        roundel(f, ivory, cy, 1.81, 3.00, 3.045)
        for k in range(12):
            a = tau * k / 12
            r = 1.44 if k % 3 else 1.52
            m.beam(ink, f.p(r * sin(a), cy + r * cos(a), 3.074),
                   f.p(1.70 * sin(a), cy + 1.70 * cos(a), 3.074), .094)
        for mark, u, y in (("XII", 0, 1.22), ("III", -1.29, 0),
                           ("VI", 0, -1.25), ("IX", 1.28, 0)):
            m.sign(mark, f.p(u, cy + y, 3.066), .63, .37, f.yaw, "#253538")
        for length, angle, width, d in ((1.08, pi / 3, .117, 3.12),
                                       (1.47, -pi / 3, .087, 3.18)):
            s, c = sin(angle), cos(angle)
            hand = [(r * s + t * c, cy + r * c - t * s)
                    for r, t in ((-.23, 0), (.19, width), (length * .80, width * .58),
                                 (length, 0), (length * .80, -width * .58), (.19, -width))]
            f.relief(ink, hand, d - .045, d + .022)
        roundel(f, bronze, cy, .13, 3.18, 3.24, 16)

        f.arch(ashlar, 2.48, 1.67, 24.02, 1.25, 25.72, 1.93, 2.47)
        arch_stones(f, 1.67, 24.02, 1.25, .22, 2.47, 9)
        for u in (-1.91, 1.91):
            f.box(buff, u, 23.36, 2.34, .43, 1.32, .39)
            f.box(ashlar, u, 23.98, 2.34, .60, .22, .56)
    for x in (-2.17, 2.17):
        for z in (-2.17, 2.17):
            m.box(ashlar, (x, 23.39, center_z + z), (.63, 1.42, .63))
    course(buff, 2.66, 25.66, 25.86)
    course(iron, 2.81, 25.86, 26.03)

    # The flared copper cap has raised hip seams and a cut-brass pelican vane.
    def square(y, w):
        return [(-w, y, center_z - w), (w, y, center_z - w),
                (w, y, center_z + w), (-w, y, center_z + w)]

    tiers = ((26.03, 2.78), (26.47, 2.28), (27.88, 1.34), (29.08, .72), (29.56, .47))
    for (y, w), (h, v) in zip(tiers, tiers[1:]):
        lo, hi = square(y, w), square(h, v)
        for i in range(4):
            m.quad(copper, lo[i - 1], hi[i - 1], hi[i], lo[i])
            m.beam(folded, lo[i], hi[i], .083)
    course(bronze, .48, 29.55, 29.70)
    m.cyl(copper, (0, 29.98, center_z), .43, .60, 12, .15)
    m.cyl(bronze, (0, 30.56, center_z), .061, .91, 12)
    m.beam(bronze, (-1.17, 30.72, center_z), (1.17, 30.72, center_z), .077)
    vane = [(-1.02, 30.84), (-.48, 30.96), (-.85, 31.52), (-.64, 31.49),
            (-.13, 31.20), (-.29, 31.82), (-.05, 31.67), (.25, 31.21), (.40, 31.33),
            (.52, 31.43), (.69, 31.43), (.80, 31.33), (1.26, 31.24),
            (1.03, 31.13), (.66, 31.18), (.23, 30.94), (.03, 30.83), (-.56, 30.77)]
    m.profile(bronze, vane, center_z - .045, center_z + .045)

    # Cast-iron platform canopy with brackets, then a lower trussed boarding gangway.
    z0, z1 = 5.48, 9.79
    m.quad(copper, (-24.96, 4.56, z0), (-24.96, 3.84, z1),
           (24.96, 3.84, z1), (24.96, 4.56, z0))
    m.quad(iron, (-24.96, 4.42, z0), (24.96, 4.42, z0),
           (24.96, 3.70, z1), (-24.96, 3.70, z1))
    for x in (-24.92, 24.92):
        m.beam(iron, (x, 4.48, z0), (x, 3.76, z1), .16)
    m.box(iron, (0, 3.73, z1), (49.98, .23, .18))
    for x in (-23.90, -18.95, -13.75, -8.55, -3.35, 3.35, 8.55, 13.75, 18.95, 23.90):
        m.cyl(iron, (x, 1.99, 9.20), .105, 3.54, 10)
        m.cyl(base, (x, .43, 9.20), .21, .40, 10)
        for direction in (-1, 1):
            m.beam(iron, (x, 2.92, 9.20), (x + direction * .89, 3.79, 9.20), .11)
        m.beam(folded, (x, 4.60, z0), (x, 3.88, z1), .062)
    for x in (-19.0, -8.2, 8.2, 21.8):
        m.box(wood, (x, .66, 7.34), (2.12, .13, .54))
        m.box(wood, (x, .98, 7.55), (2.12, .37, .10))
        for leg in (-.73, .73):
            m.box(iron, (x + leg, .445, 7.35), (.095, .44, .39))

    gx = 16.35
    m.box(base, (gx, .11, 12.46), (3.68, .22, 5.91))
    gangway = [(gx - 2.00, 3.26), (gx, 4.03), (gx + 2.00, 3.26),
               (gx + 2.00, 3.46), (gx, 4.23), (gx - 2.00, 3.46)]
    m.profile(copper, gangway, 9.47, 15.57)
    for side in (-1, 1):
        x = gx + side * 1.71
        m.box(iron, (x, 3.37, 12.52), (.15, .20, 5.93))
        for y in (.67, 1.16):
            m.box(bronze, (x, y, 12.44), (.086, .085, 5.82))
        for z in (9.63, 12.48, 15.33):
            m.box(iron, (x, 1.86, z), (.14, 3.29, .14))
            m.beam(folded, (gx, 4.25, z), (gx + side * 2.00, 3.48, z), .079)
        for z in (9.63, 12.48):
            m.beam(iron, (x, 2.59, z + .04), (x, 3.28, z + .79), .086)
            m.beam(iron, (x, 3.28, z + 2.07), (x, 2.59, z + 2.81), .086)
    m.box(enamel, (gx, 3.25, 15.40), (3.39, .46, .18))
    m.sign("PIER 2", (gx, 3.25, 15.504), 1.55, .30, 180)
