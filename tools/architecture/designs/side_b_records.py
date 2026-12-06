"""A corner record dealer with rooms above and a sign made like a pickup and LP."""

from math import atan2, cos, degrees, hypot, pi, sin, tau


TITLE = "Магазин Side B Records"
CATEGORY = "Магазин"


class Elevation:
    """Local coordinates run along a wall, up, and out towards the street."""

    def __init__(self, model, start, end):
        self.m = model
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, u, y, d):
        return self.x + u * self.tx + d * self.tz, y, self.z + u * self.tz - d * self.tx

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def wall(self, mat, left, right, bottom, top, face=0, thickness=.34):
        self.box(mat, (left + right) / 2, (bottom + top) / 2, face - thickness / 2,
                 right - left, top - bottom, thickness)

    def beam(self, mat, a, b, w, h=None):
        self.m.beam(mat, self.p(*a), self.p(*b), w, h)

    def sign(self, words, u, y, d, w, h, ink):
        self.m.sign(words, self.p(u, y, d), w, h, self.yaw, ink)

    def shape(self, mat, points, face, back=None):
        """A convex painted shape or folded solid, parallel to this elevation."""
        ring = list(points)
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) > 0:
            ring.reverse()
        front = [self.p(u, y, face) for u, y in ring]
        for i in range(1, len(ring) - 1):
            self.m.tri(mat, front[0], front[i], front[i + 1])
        if back is None:
            return
        rear = [self.p(u, y, back) for u, y in ring]
        for i in range(1, len(ring) - 1):
            self.m.tri(mat, rear[0], rear[i + 1], rear[i])
        for i in range(len(ring)):
            self.m.quad(mat, front[i - 1], rear[i - 1], rear[i], front[i])

    def pane(self, mat, a, b, low, high, d):
        self.m.quad(mat, self.p(a, low, d), self.p(a, high, d),
                    self.p(b, high, d), self.p(b, low, d))


def build(m):
    brick = m.mat("Fired copper brick", "#b36953", .84, finish="brick")
    arch = m.mat("Dark pressed arch brick", "#864b40", .84, finish="brick")
    stone = m.mat("Blonde sandstone", "#d6b493", .78, finish="concrete")
    floor = m.mat("Ground terrazzo", "#a99c8f", .68, finish="concrete")
    cornice = m.mat("Verdigris pressed metal", "#627e7d", .48, .23)
    blue = m.mat("Deep petrol shopfront", "#274e59", .4, .14)
    cream = m.mat("Warm sash paint", "#eed8b0", .48)
    iron = m.mat("Graphite fire escape", "#35454b", .57, .44)
    zinc = m.mat("Galvanized sheet", "#899a9c", .43, .52)
    roof = m.mat("Roofing felt", "#696969", .94, finish="concrete")
    sunset = m.mat("Persimmon enamel", "#df654d", .37, .1)
    ochre = m.mat("Egg yolk print ink", "#f0b744", .57)
    lilac = m.mat("Orchid print ink", "#ba9cc7", .74)
    teal = m.mat("Lagoon print ink", "#62aca9", .63)
    vinyl = m.mat("Carbon vinyl", "#202933", .23, .20)
    groove = m.mat("Vinyl groove glint", "#516471", .34, .27)
    birch = m.mat("Birch ply", "#ca9b6b", .71, finish="wood")
    lining = m.mat("Inky interior wall", "#3e505b", .89, finish="plaster")
    glass = m.mat("Clear slightly blue plate", "#b0d7dc", .14, .04, alpha=.13)
    sash = m.mat("Smoked blue sash glass", "#729198", .2, .28)
    shade = m.mat("Shaded sash glass", "#4d6877", .23, .20)
    upper_light = m.mat("Shop transom glass", "#98bec0", .2, .07, alpha=.35)
    lamp = m.mat("Opal lamp", "#ffe4b6", .26, emission=.46)

    x, z = 4.60, 5.65
    corners = [(-x, -z), (x, -z), (x, z), (-x, z)]
    front, east, rear, west = [Elevation(m, a, corners[(i + 1) % 4])
                                for i, a in enumerate(corners)]
    door = Elevation(m, (2.55, -z), (x, -3.60))
    m.box(floor, (0, .075, 0), (9.47, .15, 11.57))
    m.box(birch, (0, .165, 0), (9.16, .04, 11.26))
    m.prism(stone, [(2.48, -5.72), (4.67, -5.72), (4.67, -3.53)], .15, .20)

    # An L-shaped shop window stops short of the corner. The iron post carries the rooms
    # above it and leaves a sheltered triangular landing in front of the diagonal door.
    for wall, start, end, center in ((front, .50, 6.88, 3.54), (east, 2.33, 7.36, 4.78)):
        if wall is front:
            wall.wall(brick, 0, start, .15, 4.12)
            wall.wall(blue, end, 7.15, .15, 3.43)
        else:
            wall.wall(blue, 2.05, start, .15, 3.43)
        for a, b in ((start, center - .075), (center + .075, end)):
            mid = (a + b) / 2
            wall.wall(blue, a, b, .15, .56, .006, .31)
            wall.box(cornice, mid, .32, .022, b - a - .16, .23, .048)
            wall.box(stone, mid, .57, .015, b - a + .04, .095, .47)
            wall.pane(glass, a + .07, b - .07, .604, 2.72, -.225)
            wall.pane(upper_light, a + .07, b - .07, 2.73, 3.23, -.225)
            for u in (a + .04, b - .04):
                wall.box(blue, u, 1.92, -.11, .080, 2.69, .27)
            for y in (.63, 2.73, 3.21):
                wall.box(cornice, mid, y, -.12, b - a - .06, .066, .24)
            for u in (a + (b - a) / 3, b - (b - a) / 3):
                wall.box(blue, u, 2.97, -.18, .044, .44, .105)
        wall.box(blue, center, 1.79, -.057, .145, 3.27, .33)
        wall.box(cornice, center, 3.13, .004, .255, .18, .38)
    west.wall(brick, 0, west.length, .15, 4.12)
    rear.wall(brick, 0, rear.length, .15, 4.12)
    east.wall(brick, 7.36, 8.82, .15, 4.12)
    east.wall(brick, 10.15, east.length, .15, 4.12)
    east.wall(brick, 8.82, 10.15, 2.56, 4.12)
    east.wall(blue, 8.835, 10.135, .18, 2.56, -.20, .09)
    east.box(sash, 9.485, 1.99, -.14, .72, .52, .035)
    east.box(zinc, 9.96, 1.14, -.11, .17, .044, .095)
    east.box(stone, 9.485, 2.61, .016, 1.57, .14, .45)
    for u in (.105, door.length - .105):
        door.box(blue, u, 1.79, -.045, .21, 3.25, .35)
    dm = door.length / 2
    for a, b in ((.21, dm - .64), (dm + .64, door.length - .21)):
        door.wall(blue, a, b, .20, .65, -.10, .18)
        door.pane(glass, a, b, .64, 3.21, -.22)
    for u in (dm - .63, dm + .63):
        door.box(blue, u, 1.76, -.11, .105, 3.02, .24)
    door.pane(glass, dm - .56, dm + .56, .34, 2.50, -.222)
    door.box(cornice, dm, .37, -.19, 1.13, .29, .080)
    for y in (.52, 2.48):
        door.box(cream, dm, y, -.177, 1.17, .067, .086)
    door.pane(upper_light, dm - .58, dm + .58, 2.57, 3.18, -.21)
    door.box(blue, dm, 2.54, -.135, door.length - .35, .097, .18)
    door.box(ochre, dm + .47, 1.20, -.095, .043, .42, .065)
    door.box(sunset, dm - .06, 1.78, -.182, .47, .21, .03)
    door.sign("OPEN", dm - .06, 1.785, -.158, .39, .142, "#ffefd2")
    for y, rad, height in ((.32, .137, .28), (1.82, .088, 2.75), (3.22, .145, .15)):
        m.cyl(iron, (4.42, y, -5.49), rad, height, 12)

    front.wall(blue, 0, front.length, 3.23, 4.16, .054)
    east.wall(blue, 0, 7.46, 3.23, 4.16, .055)
    m.box(cream, (0, 4.13, 0), (9.25, .16, 11.35))
    front.sign("SIDE B RECORDS", 4.67, 3.77, .072, 7.68, .59, "#ffebbd")
    east.sign("BUY  /  SELL  /  TRADE", 3.93, 3.75, .074, 5.65, .34, "#ffdfad")
    for f, end in ((front, 9.20), (east, 7.46)):
        f.box(cornice, end / 2, 4.048, .060, end, .074, .163)

    canopy = [(-4.51, -5.55), (-4.51, -6.49), (-4.29, -6.71),
              (5.30, -6.71), (5.56, -6.45), (5.56, .63),
              (5.33, .85), (4.53, .85), (4.53, -5.55)]
    m.prism(iron, canopy, 3.235, 3.31)
    m.prism(zinc, canopy, 3.31, 3.39)
    for a, b in zip(canopy[1:6], canopy[2:7]):
        edge = Elevation(m, a, b)
        edge.box(sunset, edge.length / 2, 3.302, .011, edge.length, .065, .032)
    for wall, positions in ((front, (.72, 3.54, 6.85)), (east, (3.02, 5.97))):
        for u in positions:
            wall.beam(iron, (u, 3.41, .87), (u, 3.98, .075), .037)
            wall.box(zinc, u, 3.968, .095, .14, .14, .12)

    # Face-out bins and graphic jackets run right around the glass. Repeated copies step
    # up towards the alphabet dividers. The larger copies are jacket art on the back wall.
    palettes = ((sunset, cream, blue), (cream, blue, teal), (blue, ochre, lilac),
                (teal, cream, sunset), (lilac, vinyl, ochre))

    def jacket(f, u, y, d, size, design, printed=True):
        color, ink, accent = palettes[design % len(palettes)]
        f.box(color, u, y, d, size, size, .025)
        if not printed:
            return

        def art(mat, uv, offset=.018):
            f.shape(mat, [(u + (a - .5) * size, y + (b - .5) * size) for a, b in uv], d + offset)

        style = design % len(palettes)
        if style in (0, 2):
            cx, cy = (.66, .64) if style == 0 else (.49, .53)
            radius = .22 if style == 0 else .30
            art(ink, [(cx + radius * cos(i * tau / 18), cy + radius * sin(i * tau / 18))
                      for i in range(18)])
            if style == 2:
                art(color, [(cx + .163 * cos(i * tau / 16), cy + .163 * sin(i * tau / 16))
                            for i in range(16)], .022)
            art(accent, [(.05, .17), (.05, .33), (.82, .50), (.66, .28)], .025)
        elif style == 1:
            for k in range(3):
                a = .12 + .22 * k
                art(accent if k == 1 else ink, [(a, .15), (a + .13, .16), (a + .28, .83), (a + .17, .88)])
        else:
            art(ink, [(.06, .18), (.38, .82), (.67, .18)])
            art(accent, [(.36, .18), (.77, .68), (.96, .18)], .024)
        art(cream if color != cream else vinyl, [(.07, .89), (.41, .89), (.41, .937), (.07, .937)], .027)

    def bin_rack(f, u, d, count, first):
        pitch, depth = .385, .73
        width = count * pitch + .11
        f.box(blue, u, .325, d, width - .16, .28, depth - .13)
        f.box(birch, u, .72, d, width, .57, depth)
        f.box(cornice, u, .97, d + .346, width, .105, .055)
        for i in range(count + 1):
            f.box(birch, u + (i - count / 2) * pitch, 1.046, d, .034, .16, depth - .025)
        for i in range(count):
            s = u + (i - (count - 1) / 2) * pitch
            for row in range(4):
                jacket(f, s, 1.16 + row * .036, d + .27 - row * .157, .332,
                       first + i + row * 2, row == 0)
            f.box(cream, s + .074, 1.47, d - .254, .12, .07, .024)

    for u, d, n, k in ((1.96, -.95, 6, 0), (5.23, -1.02, 6, 3), (3.45, -3.01, 5, 2)):
        bin_rack(front, u, d, n, k)
    bin_rack(east, 4.38, -.91, 6, 1)
    front.wall(lining, .12, 9.05, .18, 4.06, -7.51, .14)
    front.box(birch, 4.61, 1.02, -7.26, 8.56, .16, .44)
    front.box(blue, 4.61, .59, -7.33, 8.39, .72, .37)
    for row in range(2):
        y = 1.52 + row * .86
        front.box(birch, 4.61, y - .35, -7.25, 7.95, .072, .22)
        for i in range(10):
            jacket(front, 1.10 + i * .78, y, -7.34, .63, i + 2 * row)
    # A listening counter occupies the last side pane. Its platter, label and pickup
    # sit above the case, with a matching pair of jackets displayed behind it.
    east.box(birch, 6.50, .76, -.96, 1.17, .96, .72)
    east.box(blue, 6.50, 1.27, -.96, 1.29, .085, .81)
    east.box(cornice, 6.49, 1.37, -.86, .65, .13, .43)
    px, _, pz = east.p(6.56, 0, -.85)
    m.cyl(vinyl, (px, 1.45, pz), .153, .026, 24)
    m.cyl(ochre, (px, 1.467, pz), .049, .010, 16)
    east.beam(cream, (6.25, 1.47, -.98), (6.44, 1.48, -.82), .024)
    for i in range(2):
        jacket(east, 6.22 + i * .48, 1.52, -1.24, .35, i + 3)
    for sx, sz in ((-2.55, -3.90), (.41, -3.84), (2.87, -.69), (-.80, .65)):
        m.cyl(iron, (sx, 3.78, sz), .018, .59, 8)
        m.cyl(sunset, (sx, 3.43, sz), .22, .20, 16, top_radius=.075)
        m.cyl(lamp, (sx, 3.326, sz), .196, .024, 16)

    # Pressed brick segmental arches preserve the actual recess up to the curved soffit.
    def window(f, u, width, floor_y, low, seed):
        a, b = u - width / 2, u + width / 2
        spring, top = floor_y + 2.42, floor_y + 3.04
        rise = .265 if width > 1.45 else .235
        curve = [(u - .5 * width * cos(i * pi / 8), spring + rise * sin(i * pi / 8)) for i in range(9)]
        f.wall(brick, a, b, floor_y, low)
        f.shape(shade if seed % 4 == 0 else sash, [(a, low), *curve, (b, low)], -.256)
        for i, ((ax, ay), (bx, by)) in enumerate(zip(curve, curve[1:])):
            f.shape(brick, [(ax, ay), (bx, by), (bx, top), (ax, top)], 0, -.34)
            inset = .012
            f.shape(stone if i in (3, 4) and seed % 3 == 0 else arch,
                    [(ax + inset, ay + .018), (bx - inset, by + .018),
                     (bx - inset, by + .172), (ax + inset, ay + .172)], .052, -.012)
        for s in (a + .044, b - .044):
            f.box(cornice, s, (spring + low) / 2, -.168, .083, spring - low, .16)
        for y in (low + .046, low + (spring - low) * .52, spring - .017):
            f.box(cream, u, y, -.165, width - .07, .067, .135)
        f.box(cornice, u, (spring + low) / 2, -.183, .059, spring - low, .10)
        f.box(stone, u, low - .043, .012, width + .24, .123, .47)

    front_bays = [(1.04, 1.25), (4.19, 3.81), (7.77, 1.71)]
    east_bays = [(1.35, 1.45), (4.65, 1.67), (7.24, 1.27), (9.55, 1.44)]
    for level, floor_y in enumerate((4.19, 7.23)):
        for f, bays in ((front, front_bays), (east, east_bays), (rear, [(1.60, 1.20), (4.48, 1.48), (7.51, 1.22)]),
                        (west, [(2.22, 1.30), (5.15, 1.25)])):
            start = 0
            for i, (u, width) in enumerate(bays):
                a, b = u - width / 2, u + width / 2
                f.wall(brick, start, a, floor_y, floor_y + 3.04)
                if f is front and i == 1:
                    f.wall(blue, a, b, floor_y, floor_y + 3.04, -.11)
                else:
                    escape = f is east and i == (1 if level else 3)
                    window(f, u, width, floor_y, floor_y + (.315 if escape else .65), i + level)
                start = b
            f.wall(brick, start, f.length, floor_y, floor_y + 3.04)

    # The two-storey canted oriel has three glazed sides and embossed spandrel panels.
    outline = [(-2.31, -5.56), (-2.31, -5.73), (-1.73, -6.44),
               (.92, -6.44), (1.50, -5.73), (1.50, -5.56)]
    def bay_band(mat, y0, y1, extra=0):
        m.prism(mat, [(-.405 + (vx + .405) * (1 + extra / 2), -5.56 + (vz + 5.56) * (1 + extra))
                      for vx, vz in outline], y0, y1)

    bay_band(iron, 4.15, 4.30, .055)
    for base in (4.30, 7.34):
        bay_band(cornice, base, base + .51)
        bay_band(cream, base + .46, base + .55, .045)
        bay_band(cornice, base + 2.57, base + 3.04)
        bay_band(blue, base + 2.72, base + 2.81, .052)
        for j in range(1, 4):
            f = Elevation(m, outline[j], outline[j + 1])
            w = f.length
            f.pane(sash if j != 3 else shade, 0, w, base + .53, base + 2.60, -.072)
            for u in (0, w):
                f.box(blue, u, base + 1.54, -.008, .089, 2.08, .14)
            for y in (base + .56, base + 1.55, base + 2.14, base + 2.58):
                f.box(cream, w / 2, y, .008, w, .074, .106)
            pieces = 3 if j == 2 else 1
            for k in range(1, pieces):
                f.box(cream, w * k / pieces, base + 1.55, .016, .076, 2.02, .082)
            for k in range(pieces):
                s = w * (k + .5) / pieces
                f.box(blue, s, base + .25, .011, w / pieces - .12, .33, .053)
                f.box(cornice, s, base + .25, .046, w / pieces - .23, .235, .048)
    bay_band(cream, 10.32, 10.45, .092)
    bay_band(cornice, 10.45, 10.54, .13)

    for f in (front, east, rear, west):
        f.wall(stone, 0, f.length, 10.26, 10.40, .075, .42)
        f.wall(brick, 0, f.length, 10.40, 10.68, .040, .30)
        if f in (front, east):
            count = round(f.length / .41)
            for i in range(count):
                f.box(arch, (i + .5) * f.length / count, 10.55, .081, .19, .21, .17)
        f.box(cornice, f.length / 2, 10.71, .015, f.length + .15, .14, .47)
        f.box(zinc, f.length / 2, 10.803, .015, f.length + .22, .073, .54)
    m.box(roof, (0, 10.275, 0), (9.11, .15, 11.21))
    m.box(brick, (-2.80, 10.88, 3.46), (1.05, 1.20, .76))
    m.box(stone, (-2.80, 11.48, 3.46), (1.18, .17, .87))
    for sx in (-3.05, -2.55):
        m.cyl(arch, (sx, 11.79, 3.46), .185, .54, 18, top_radius=.157)
        m.cyl(sunset, (sx, 12.06, 3.46), .18, .08, 18)
        m.cyl(vinyl, (sx, 12.104, 3.46), .117, .012, 18)
    m.box(iron, (.52, 10.45, 2.70), (2.05, .22, 1.35))
    for i in range(3):
        m.box(sash, (-.12 + i * .64, 10.586, 2.70), (.58, .058, 1.20))

    # Fire-escape landings serve the two low-sill windows. The stair between them
    # stays open along both strings, and the retracting lower ladder hangs clear of the door.
    outer = 1.18
    for a, b, y, return_at in ((3.48, 5.71, 7.49, 3.48), (8.51, 10.66, 4.45, 10.66)):
        for d in (.14, outer):
            east.box(iron, (a + b) / 2, y - .078, d, b - a + .09, .16, .09)
        for i in range(15):
            east.box(zinc, a + (b - a) * i / 14, y, .65, .089, .045, 1.10)
        for u in (a, b):
            east.box(iron, u, y - .09, .65, .08, .16, 1.14)
            east.beam(iron, (u, y - .79, .037), (u, y - .10, 1.10), .076)
        for yy in (y + .48, y + .98):
            east.box(iron, (a + b) / 2, yy, outer, b - a + .08, .055, .058)
            east.box(iron, return_at, yy, .66, .061, .055, 1.10)
        for i in range(9):
            east.box(iron, a + (b - a) * i / 8, y + .50, outer, .035, .97, .035)
        for d in (.18, .48, .80):
            east.box(iron, return_at, y + .50, d, .038, .97, .038)
    for d in (.27, 1.12):
        east.beam(iron, (5.70, 7.43, d), (8.52, 4.39, d), .077, .14)
        east.beam(iron, (5.70, 8.42, d), (8.52, 5.38, d), .050)
    for i in range(14):
        t = i / 13
        u, y = 5.70 + t * 2.82, 7.49 - t * 3.04
        east.box(zinc, u, y, .695, .215, .055, .89)
        if i % 2 == 0 or i == 13:
            east.box(iron, u, y + .45, 1.12, .031, .91, .031)
    for u, low, high, d in ((9.67, 2.20, 4.92, 1.29), (3.72, 7.52, 11.26, .34)):
        for delta in (-.225, .225):
            east.box(iron, u + delta, (low + high) / 2, d, .053, high - low, .065)
            if high > 10:
                east.beam(iron, (u + delta, high, d), (u + delta, high + .065, -.12), .055)
                east.box(iron, u + delta, high - .17, -.12, .055, .43, .055)
        count = round((high - low - .25) / .32)
        for i in range(count):
            east.box(zinc, u, low + .18 + i * .32, d, .45, .043, .047)
    for s in (.50, 7.96):
        px, _, pz = rear.p(s, 0, .112)
        m.cyl(cornice, (px, 5.43, pz), .065, 10.34, 12)
        for y in (1.91, 4.37, 7.26, 9.88):
            rear.box(zinc, s, y, .105, .225, .069, .18)

    # A double-sided projecting blade balances a black disc on a folded persimmon tab.
    # The pickup arm and headshell stand clear of the grooves and cast separate shadows.
    blade = Elevation(m, (-5.74, -7.09), (-5.04, -6.36))
    def circle(u, y, r, n=48):
        return [(u + r * cos(i * tau / n), y + r * sin(i * tau / n)) for i in range(n)]

    cy, radius = 6.78, 1.30
    for y in (5.34, 8.33):
        blade.box(iron, 1.23, y, 0, 1.72, .12, .12)
        blade.beam(iron, (.58, y, 0), (1.98, y - .38, 0), .072)
        front.box(iron, .235, y - .15, .055, .27, .54, .14)
    blade.shape(sunset, [(.63, 4.48), (1.10, 4.70), (1.10, 8.50), (.76, 8.58), (.63, 8.48)], .105, -.105)
    blade.shape(iron, circle(0, cy, radius), .135, -.135)
    # Opposite normals keep both record labels and their grooves legible up and down the street.
    reverse = Elevation(m, (-5.74, -7.09), (-6.44, -7.82))
    for f, direction in ((blade, 1), (reverse, -1)):
        f.shape(vinyl, circle(0, cy, 1.265), .142)
        for r in (.64, .83, 1.01, 1.145):
            for start, finish in ((14, 122), (187, 301)):
                for i in range(15):
                    a = (start + (finish - start) * i / 15) * pi / 180
                    b = (start + (finish - start) * (i + 1) / 15) * pi / 180
                    f.shape(groove, [(r * cos(a), cy + r * sin(a)), (r * cos(b), cy + r * sin(b)),
                                     ((r + .018) * cos(b), cy + (r + .018) * sin(b)),
                                     ((r + .018) * cos(a), cy + (r + .018) * sin(a))], .149)
        f.shape(ochre, circle(0, cy, .488, 32), .158)
        f.sign("B", 0, cy + .011, .169, .51, .56, "#283940")
        f.sign("45", .86 * direction, 4.84, .114, .28, .22, "#ffedc5")
        f.shape(cornice, circle(.855 * direction, 8.34, .168, 22), .170, .105)
        f.beam(cream, (.855 * direction, 8.34, .214), (.61 * direction, 7.63, .224), .084)
        f.beam(cream, (.61 * direction, 7.63, .224), (.31 * direction, 7.36, .221), .084)
        f.shape(sunset, [(.18 * direction, 7.25), (.34 * direction, 7.21),
                          (.48 * direction, 7.38), (.31 * direction, 7.46)], .245, .177)
