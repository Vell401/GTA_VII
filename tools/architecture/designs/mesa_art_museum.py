"""Board-formed galleries, a folded daylight lantern and the Crosscurrent court."""

from math import ceil, cos, pi, radians, sin


TITLE = "Музей Mesa Arts"
CATEGORY = "Общественное здание"


def build(m):
    cast = m.mat("Mesa buff form concrete", "#cabca9", .84, finish="concrete")
    boards = [m.mat(name, color, .86, finish="concrete") for name, color in (
        ("Honey board casting", "#d9cbb6"), ("Shell board casting", "#ded1bd"),
        ("Sand board casting", "#d6c8b3"))]
    joint = m.mat("Form tie recesses", "#857765", .91)
    cap = m.mat("Honed coping and stair edges", "#e7d8bd", .66, finish="concrete")
    paving = m.mat("Courtyard limestone", "#d9cbb4", .79, finish="concrete")
    grout = m.mat("Warm paving joints", "#9d927f", .88)
    roof = m.mat("Grey mineral roofing", "#8d8980", .88, finish="concrete")
    bronze = m.mat("Blackened bronze sections", "#404944", .46, .42)
    copper = m.mat("Rolled red copper", "#be7551", .46, .55)
    rose = m.mat("Rose copper fold", "#ce895f", .43, .52)
    hem = m.mat("Burnished standing seams", "#da9e74", .39, .55)
    folded = m.mat("Oxidized copper returns", "#78553f", .59, .40)
    clerestory = m.mat("Reeded sea glass", "#9fc3be", .29, .20, emission=.09)
    transom = m.mat("Shaded clerestory glass", "#678b87", .25, .23)
    clear = m.mat("Clear gallery glazing", "#b4d2cc", .17, .08, alpha=.19)
    timber = m.mat("Oiled cypress soffits", "#ad835b", .68, finish="wood")
    oak = m.mat("Quartersawn white oak", "#ba9569", .67, finish="wood")
    chalk = m.mat("Gallery limewash", "#ede1cc", .85, finish="plaster")
    lamp = m.mat("Warm opal lens", "#ffe4ae", .32, emission=.48)
    enamel = m.mat("Crosscurrent ultramarine enamel", "#2255aa", .29, .30)
    blade = m.mat("Crosscurrent sunward fold", "#326ac0", .32, .25)
    blue_edge = m.mat("Crosscurrent rolled edges", "#1a4178", .35, .29)

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def form_wall(a, b, low, high, depth=.34, detailed=False):
        """Cast from horizontal shutter boards. The ordered wall has its outside on the right."""
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = (dx * dx + dz * dz) ** .5
        tx, tz = dx / length, dz / length

        def point(u, y, d):
            return a[0] + tx*u + tz*d, y, a[1] + tz*u - tx*d

        def block(mat, u, v, lo, hi, outer, inner):
            outline = [point(i, 0, d)[::2] for i, d in
                       ((u, outer), (v, outer), (v, inner), (u, inner))]
            m.prism(mat, outline, lo, hi)

        block(cast, 0, length, low, high, -.041, -depth)
        rows = max(1, round((high - low) / .48))
        bays = max(1, round(length / 3.2))
        for row in range(rows):
            lo = low + (high - low)*row/rows + .011
            hi = low + (high - low)*(row + 1)/rows - .011
            # Several boards belong to one shutter panel. The major joints
            # line up within the lift, then shift where the forms were reset.
            shift = .54 if (row // 3) % 2 and bays > 1 else 0
            cuts = [0] + [length*i/bays + shift for i in range(1, bays)] + [length]
            for col, (u, v) in enumerate(zip(cuts, cuts[1:])):
                tint = (row // 3 + col + (row % 3 == 2)) % 3
                block(boards[tint], u + .009, v - .009, lo, hi,
                      -.003 * ((row + col) % 3), -.048)
                if detailed and row % 3 == 1 and v - u > 1.55:
                    for tie in (u + .32, v - .32):
                        y = (lo + hi) / 2
                        ring = [point(tie + .038*cos(2*pi*k/8), y + .038*sin(2*pi*k/8), .002)
                                for k in range(8)]
                        for k in range(1, 7):
                            m.tri(joint, ring[0], ring[k+1], ring[k])

    def window(a, b, low, high, bays, glass, bar=.07):
        """The glazing is set between real reveals; end posts and sills close each opening."""
        ax, az = a
        bx, bz = b
        m.quad(glass, (ax, low, az), (ax, high, az), (bx, high, bz), (bx, low, bz))
        for y in (low, high):
            m.beam(bronze, (ax, y, az), (bx, y, bz), bar*1.6, bar)
        for i in range(bays + 1):
            x, z = ax + (bx - ax)*i/bays, az + (bz - az)*i/bays
            m.box(bronze, (x, (low + high) / 2, z), (bar, high - low, bar))

    def z_slope(mat, x0, x1, z0, z1, y0, y1, bottom):
        near = [(x0, bottom, z0), (x0, y0, z0), (x1, y0, z0), (x1, bottom, z0)]
        far = [(x, y1 if i in (1, 2) else bottom, z1) for i, (x, _, _) in enumerate(near)]
        m.quad(mat, *near)
        m.quad(mat, *reversed(far))
        for i in range(4):
            j = (i + 1) % 4
            m.quad(mat, near[i], far[i], far[j], near[j])

    court, gallery = .12, .82
    lot = [(-15.68, -8.67), (-7.51, -8.67), (-7.51, -9.52), (9.06, -9.52),
           (9.06, -7.08), (15.66, -7.08), (15.66, 11.02), (-15.68, 11.02)]
    m.prism(grout, lot, 0, court - .03)
    for za, zb, x0, x1, bays in ((-9.52, -7.00, -7.51, 9.06, 8),
                                 (-7.00, 1.70, -7.45, 9.07, 8),
                                 (1.70, 11.02, 2.42, 9.07, 3)):
        rows = round((zb - za) / 1.6)
        for i in range(bays):
            for j in range(rows):
                box(paving, x0 + (x1-x0)*i/bays + .011, x0 + (x1-x0)*(i+1)/bays - .011,
                    court - .036, court, za + (zb-za)*j/rows + .011, za + (zb-za)*(j+1)/rows - .011)
    z_slope(paving, -7.51, 9.06, -11.42, -9.52, .006, court, 0)
    z_slope(paving, 4.05, 8.73, 11.02, 12.64, court, .006, 0)

    # The long gallery and its lower west wing touch along the gallery's south wall.
    # A full-height interior and the open trapezoid in the roof run under the copper folds.
    box(cap, -15.55, 2.52, .055, gallery, 1.70, 10.96)
    box(paving, -15.55, -7.45, .05, court, -8.44, 1.70)
    west, east, south, north = -15.55, 2.52, 1.70, 10.96
    form_wall((west, south), (east, south), 4.12, 7.47, detailed=True)
    form_wall((1.69, south), (east, south), gallery, 4.12)
    form_wall((west, north), (west, south), court, 7.47)
    form_wall((east, north), (west, north), court, 4.98, detailed=True)
    form_wall((east, north), (west, north), 6.07, 7.47)
    form_wall((east, north), (.51, north), 4.98, 6.07)
    form_wall((-11.58, north), (west, north), 4.98, 6.07)
    window((.51, north - .21), (-11.58, north - .21), 4.99, 6.06, 7, transom)
    for lo, hi in ((south, 5.14), (9.10, north)):
        form_wall((east, lo), (east, hi), court, 7.47)
    form_wall((east, 5.14), (east, 9.10), court, 3.73)
    form_wall((east, 5.14), (east, 9.10), 6.03, 7.47)
    for x0, x1 in ((west + .16, -13.49), (-11.23, -7.42)):
        box(cast, x0, x1, gallery, 4.18, south + .055, south + .37)
    box(cast, -13.49, -11.23, 3.28, 4.18, south + .055, south + .37)
    box(boards[0], -7.47, -7.12, gallery, 4.14, south + .06, 4.57)
    box(boards[1], 1.69, 2.02, gallery, 4.14, south + .06, 4.60)

    roof_front, roof_back = 2.93, 10.17
    front_x = (-14.56, 1.67)
    focus_x, focus_y, shrink = -7.62, 7.60, .30
    back_x = tuple(x + shrink*(focus_x - x) for x in front_x)
    collars = [
        [(west, south), (east, south), (east, roof_front), (west, roof_front)],
        [(west, roof_back), (east, roof_back), (east, north), (west, north)],
        [(west, roof_front), (front_x[0], roof_front), (back_x[0], roof_back), (west, roof_back)],
        [(front_x[1], roof_front), (east, roof_front), (east, roof_back), (back_x[1], roof_back)]]
    for collar in collars:
        m.prism(cast, collar, 7.31, 7.50)
        m.prism(roof, collar, 7.502, 7.57)
    for a, b in zip(((west,south), (east,south), (east,north), (west,north)),
                    ((east,south), (east,north), (west,north), (west,south))):
        m.beam(cap, (a[0], 7.55, a[1]), (b[0], 7.55, b[1]), .34, .18)

    # The ridges taper toward a common point beyond the rear wall, so every
    # folded facet is planar. Glazed steep returns alternate with the copper sheets.
    sections = [(-14.63, 8.01), (-10.07, 11.53), (-8.73, 8.54),
                (-2.62, 13.30), (-1.09, 8.90), (1.76, 8.02)]
    def fold(xy, t, dy=0):
        x, y = xy
        return (x + t*shrink*(focus_x - x), y + t*shrink*(focus_y - y) + dy,
                roof_front + (roof_back - roof_front)*t)

    def mix(a, b, f):
        return tuple(v + f*(w-v) for v, w in zip(a, b))

    for i, (a, b) in enumerate(zip(sections, sections[1:])):
        is_glass = i in (1, 3)
        layers = (clerestory, transom) if is_glass else ((rose if i == 2 else copper), folded)
        for mat, dy, reverse in ((layers[0], 0, True), (layers[1], -.13, False)):
            panel = [fold(a, -.045, dy), fold(b, -.045, dy), fold(b, 1.035, dy), fold(a, 1.035, dy)]
            m.quad(mat, *(panel[::-1] if reverse else panel))
        for t in (-.045, 1.035):
            edge = [fold(a, t, -.13), fold(a, t), fold(b, t), fold(b, t, -.13)]
            m.quad(hem, *(edge if t < 0 else edge[::-1]))
        for t in (0, 1):
            p, q = fold(a, t, -.15), fold(b, t, -.15)
            end = [(p[0], 7.50, p[2]), p, q, (q[0], 7.50, q[2])]
            m.quad(transom if t else clerestory, *(end if t == 0 else end[::-1]))
            n = max(1, ceil((b[0] - a[0]) / 1.12))
            for j in range(n):
                tip = fold(mix(a, b, j/n), t, -.10)
                m.beam(bronze, (tip[0], 7.51, tip[2]), tip, .077)
        if is_glass:
            for j in range(6):
                t = -.045 + 1.08*j/5
                m.beam(bronze, fold(a, t, .018), fold(b, t, .018), .087, .069)
        n = max(2, round((b[0]-a[0]) / .76))
        for j in range(1, n):
            section = mix(a, b, j/n)
            m.beam(bronze if is_glass else hem, fold(section, -.045, .023),
                   fold(section, 1.035, .023), .062, .067)
    for i, a in enumerate(sections):
        m.beam(hem, fold(a, -.05, .025), fold(a, 1.04, .025), .16, .11)
        if i in (0, len(sections) - 1):
            p, q = fold(a, 0, -.10), fold(a, 1, -.10)
            side = [(p[0], 7.46, p[2]), p, q, (q[0], 7.46, q[2])]
            m.quad(folded, *(side[::-1] if i == 0 else side))
    for t in (0, 1):
        a, b = fold(sections[0], t), fold(sections[-1], t)
        m.beam(bronze, (a[0], 7.58, a[2]), (b[0], 7.58, b[2]), .17, .15)

    # West gallery: high slit to the south and a deep lateral window beside the ramp.
    wz, wx = -8.44, -7.45
    box(cap, west + .15, wx - .15, court, gallery, wz + .15, south)
    form_wall((west, wz), (wx, wz), court, 3.59, detailed=True)
    form_wall((west, wz), (wx, wz), 4.43, 5.41)
    for x0, x1 in ((west, west + .77), (wx - .63, wx)):
        form_wall((x0, wz), (x1, wz), 3.59, 4.43)
    window((west + .77, wz + .23), (wx - .63, wz + .23), 3.60, 4.42, 5, transom)
    form_wall((west, south), (west, wz), court, 5.41)
    for lo, hi in ((wz, -6.59), (-1.20, south)):
        form_wall((wx, lo), (wx, hi), court, 5.41)
    form_wall((wx, -6.59), (wx, -1.20), court, 2.12)
    form_wall((wx, -6.59), (wx, -1.20), 3.38, 5.41)
    window((wx - .23, -6.59), (wx - .23, -1.20), 2.13, 3.37, 4, clear)
    box(cast, west - .045, wx + .055, 5.32, 5.46, wz - .05, south + .06)
    box(roof, west + .12, wx - .12, 5.46, 5.50, wz + .13, south - .04)
    for x in (west + .07, wx - .07):
        box(cap, x - .10, x + .10, 5.46, 5.57, wz - .07, south + .03)
    box(cap, west - .03, wx + .03, 5.46, 5.57, wz - .07, wz + .14)
    for z, paint in ((-5.42, copper), (-3.81, enamel)):
        box(oak, west + .32, west + .43, 1.46, 3.42, z - .71, z + .71)
        box(chalk, west + .43, west + .45, 1.51, 3.37, z - .66, z + .66)
        m.quad(paint, (west+.46, 1.73, z-.48), (west+.46, 2.59, z-.48),
               (west+.46, 3.13, z+.48), (west+.46, 2.27, z+.48))
    # A folded copper M and flush lettering share the same casting panel.
    for mat, shape in ((rose, [(-14.99, 2.11), (-14.69, 2.11), (-14.18, 3.07), (-14.47, 3.07)]),
                       (folded, [(-14.47, 3.07), (-14.18, 3.07), (-13.82, 2.31), (-14.09, 2.26)]),
                       (copper, [(-14.09, 2.26), (-13.82, 2.31), (-13.36, 3.07), (-13.65, 3.07)])):
        m.profile(mat, shape, wz - .067, wz - .012)
    m.sign("MESA ARTS", (-10.46, 2.68, wz - .022), 5.48, .91, color="#38423e")
    m.sign("SCULPTURE MUSEUM", (-10.46, 1.87, wz - .024), 4.38, .28, color="#614f40")

    # The court rises along a 1:16 ramp to the shared landing and recessed entrance.
    r0, r1 = -9.50, 1.70
    z_slope(cap, -7.13, -4.57, r0, r1, court, gallery, .07)
    for x in (-7.055, -4.645):
        m.beam(cast, (x, court + .05, r0), (x, gallery + .05, r1), .14, .11)
        for i in range(8):
            f = i / 7
            y, z = court + (gallery-court)*f, r0 + (r1-r0)*f
            m.box(bronze, (x, y + .51, z), (.045, .91, .062))
        for h in (.69, .96):
            m.beam(bronze, (x, court + h, r0), (x, gallery + h, r1), .060, .055)
            for y, z, end_z in ((court, r0, r0 - .29), (gallery, r1, r1 + .30)):
                m.beam(bronze, (x, y + h, z), (x, y + h, end_z), .060, .055)
    for i in range(5):
        za = r1 - (5-i)*.37
        box(cap, -4.56, 1.69, .085, court + .14*(i+1), za, za + .37)
    box(timber, -7.11, 1.69, 3.98, 4.16, south + .025, 4.68)
    for x in (-5.85, -.10):
        box(lamp, x - .035, x + .035, 3.958, 3.982, 2.02, 4.13)
    door_z = 4.53
    for a, b in ((-7.12, -3.43), (-1.47, 1.69)):
        window((a, door_z), (b, door_z), .846, 3.27, 2, clear)
    window((-7.12, door_z), (1.69, door_z), 3.29, 3.94, 5, clerestory)
    for x in (-3.50, -1.40):
        m.box(bronze, (x, 1.98, door_z - .055), (.043, .56, .075))
    box(bronze, -4.48, -.42, 3.34, 3.85, door_z - .061, door_z - .012)
    m.sign("GALLERIES", (-2.45, 3.60, door_z - .073), 3.69, .29, color="#efdec1")

    # A public stair inside the tall gallery reaches the suspended gallery across the walk.
    for i in range(18):
        a = -4.96 + .31*i
        box(cap, a, a + .31, gallery, gallery + (3.73-gallery)*(i+1)/18, 7.27, 9.15)
    box(cap, .62, 2.54, 3.47, 3.73, 5.15, 9.15)
    for z in (7.30, 9.12):
        m.beam(bronze, (-4.92, gallery + 1.10, z), (.60, 4.67, z), .055)
        for i in (0, 5, 11, 17):
            y = gallery + (3.73 - gallery)*(i+1)/18
            m.box(bronze, (-4.80+i*.31, y+.45, z), (.047, .90, .047))
    box(oak, -8.34, -4.88, gallery, 1.82, 6.40, 7.25)
    box(cap, -8.42, -4.80, 1.82, 1.92, 6.31, 7.32)
    box(chalk, -14.94, -12.98, gallery, 4.18, 4.75, 4.98)
    box(timber, -14.28, -10.57, 1.42, 1.55, 7.21, 7.83)
    for x in (-13.85, -11.00):
        box(cast, x - .15, x + .15, gallery, 1.42, 7.32, 7.72)

    # Two distinct overbuilds frame the same walking line from court to north exit.
    # Cypress soffits mark the cool shade, with a slice of open sky between the galleries.
    ph0, ph1 = -6.86, -2.13
    box(cast, 3.74, 15.46, 3.37, 4.13, ph0, ph1)
    form_wall((3.74, ph0-.029), (15.46, ph0-.029), 3.37, 4.12, .12)
    box(timber, 4.18, 14.98, 3.307, 3.37, ph0 + .11, ph1 - .08)
    box(roof, 3.91, 15.32, 4.13, 4.17, ph0 + .14, ph1 - .14)
    for z in (ph0, ph1 - .75):
        form_wall((3.83, z), (4.27, z), court, 3.39, .75)
    box(cap, 3.72, 15.48, 4.13, 4.25, ph0 - .03, ph0 + .16)
    for z in (-6.22, -2.70):
        box(lamp, 4.41, 8.49, 3.289, 3.31, z - .026, z + .026)

    sx, ex, sz = 8.83, 15.30, 1.05
    box(paving, sx, ex, .063, court, ph0, sz)
    box(cast, sx, ex, 3.57, 4.02, ph1, sz)
    box(roof, sx + .08, ex - .07, 4.02, 4.06, ph1, sz - .06)
    for x0, x1 in ((sx, sx+.45), (ex-.42, ex)):
        form_wall((x0, ph0+.09), (x1, ph0+.09), court, 3.38, 1.02)
    window((sx+.44, ph0+.91), (ex-.41, ph0+.91), court+.035, 3.30, 4, clear)
    for za, zb in ((sz, -2.63), (-4.65, ph0+1.02)):
        form_wall((sx, za), (sx, zb), court, 3.60)
    form_wall((sx, -2.63), (sx, -4.65), 2.72, 3.60)
    window((sx+.16, -4.01), (sx+.16, -4.65), court+.02, 2.70, 1, clear)
    m.sign("PRINT ROOM", (sx-.014, 3.03, -3.64), 1.80, .24, 90, "#485147")
    form_wall((ex, sz), (sx, sz), court, 3.60)
    for z0, z1 in ((ph0+.18, -5.38), (-.10, sz)):
        form_wall((ex, z0), (ex, z1), court, 3.59)
    form_wall((ex, -5.38), (ex, -.10), court, .91)
    form_wall((ex, -5.38), (ex, -.10), 3.03, 3.59)
    window((ex-.27, -5.38), (ex-.27, -.10), .93, 3.01, 4, clear)
    for z in (-5.18, -3.60, -2.02, -.42):
        box(boards[1], ex-.31, ex+.35, .91, 3.10, z-.085, z+.085)
    box(chalk, 9.41, 14.98, court, 3.51, -.91, -.69)
    for x, art in ((10.55, copper), (12.07, enamel), (13.59, folded)):
        box(oak, x-.64, x+.64, .94, 2.79, -.998, -.90)
        box(chalk, x-.59, x+.59, .99, 2.74, -1.012, -.998)
        m.profile(art, [(x-.42, 1.22), (x-.42, 1.83), (x+.41, 2.50), (x+.41, 1.97)],
                  -1.025, -1.012)

    bx, bz, ez = 8.89, 2.23, 10.81
    box(paving, bx, ex, .061, court, bz, ez)
    form_wall((bx, bz), (ex, bz), court, 2.87, detailed=True)
    form_wall((bx, bz), (ex, bz), 4.48, 6.15)
    for x0, x1 in ((bx, bx+.54), (ex-.81, ex)):
        form_wall((x0, bz), (x1, bz), 2.87, 4.48)
    window((bx+.54, bz+.20), (ex-.81, bz+.20), 2.88, 4.47, 4, transom)
    for za, zb in ((bz, 6.20), (8.18, ez)):
        form_wall((ex, za), (ex, zb), court, 6.15, detailed=True)
    form_wall((ex, 6.20), (ex, 8.18), 2.64, 6.15)
    for za, zb in ((6.20, 7.18), (7.20, 8.18)):
        box(bronze, ex-.23, ex-.16, court, 2.63, za, zb)
    m.box(hem, (ex-.115, 1.35, 7.05), (.075, .49, .043))
    form_wall((ex, ez), (bx, ez), court, 3.61)
    form_wall((ex, ez), (bx, ez), 4.52, 6.15)
    window((ex, ez-.20), (bx, ez-.20), 3.62, 4.51, 5, transom)
    for lo, hi in ((bz, 5.14), (9.10, ez)):
        form_wall((bx, hi), (bx, lo), court, 6.15)
    form_wall((bx, 9.10), (bx, 5.14), court, 3.73)
    box(cap, bx-.015, ex-.16, 3.47, 3.73, 5.14, 9.10)
    box(cast, bx-.045, ex+.05, 6.10, 6.29, bz-.045, ez+.05)
    box(roof, bx+.10, ex-.10, 6.29, 6.33, bz+.08, ez-.08)
    box(cast, east-.01, bx+.015, 3.41, 3.73, 5.14, 9.10)
    box(timber, east+.013, bx-.012, 3.376, 3.41, 5.19, 9.05)
    for z, facing in ((5.14, 1), (9.10, -1)):
        a, b = ((east,z), (bx,z)) if facing == 1 else ((bx,z), (east,z))
        form_wall(a, b, 3.72, 4.28, .17)
        form_wall(a, b, 5.82, 6.24, .17)
        window((a[0], z+.13*facing), (b[0], z+.13*facing), 4.29, 5.81, 5, transom)
    box(cast, east+.013, bx-.013, 6.04, 6.24, 5.29, 8.95)
    box(roof, east-.005, bx+.005, 6.24, 6.29, 5.14, 9.10)

    # Crosscurrent is a single rolled steel loop. Its inner opening has a
    # different twist from its outside edge; a raised fold travels around the plate.
    angle, cx, cz = radians(23), -.83, -5.61
    def sculpture(h, y, d):
        return cx + h*cos(angle) + d*sin(angle), y, cz + h*sin(angle) - d*cos(angle)

    plinth = [(-2.87,-.57), (-2.52,-.96), (2.43,-.96), (2.81,-.58),
              (2.81,.58), (2.43,.96), (-2.52,.96), (-2.87,.57)]
    for mat, size, lo, hi in ((bronze,.93,court,.245), (cap,1,.245,.49)):
        m.prism(mat, [sculpture(size*h, 0, size*d)[::2] for h,d in plinth], lo, hi)
    foot = [sculpture(h, 0, d)[::2] for h, d in
            ((-1.42,-.49), (.19,-.49), (.19,.58), (-1.42,.58))]
    m.prism(bronze, foot, .49, .54)
    rings = [[] for _ in range(5)]
    for j in range(56):
        t = 2*pi*j/56
        out_h = 2.34*cos(t) + .64*sin(t) + .25*sin(2*t)
        out_y = .46 + 2.06*(1+sin(t)) + .17*cos(t)**2
        in_h = .28 + 1.24*cos(t) + .54*sin(t)
        in_y = 2.67 + 1.00*sin(t) + .16*cos(t)
        out_d = -.09 + .64*sin(2*t-.38) + .13*cos(t)
        in_d = .18 + .52*sin(2*t+1.00)
        ridge = sculpture(out_h*.45 + in_h*.55, out_y*.45 + in_y*.55,
                          out_d*.45 + in_d*.55 + .26 + .14*cos(t))
        for ring, vertex in zip(rings, (sculpture(out_h,out_y,out_d), ridge,
                                        sculpture(in_h,in_y,in_d), sculpture(in_h,in_y,in_d-.19),
                                        sculpture(out_h,out_y,out_d-.21))):
            ring.append(vertex)
    for k, mat in enumerate((enamel, blade, blue_edge, enamel, blue_edge)):
        a, b = rings[k], rings[(k+1) % len(rings)]
        for j in range(len(a)):
            i = j - 1
            m.tri(mat, a[i], b[i], b[j])
            m.tri(mat, a[i], b[j], a[j])
    box(bronze, .92, 2.28, court, .74, -6.98, -6.74)
    m.sign("CROSSCURRENT", (1.60, .59, -6.992), 1.22, .155, color="#efdfbc")
    # This bench sits clear of the straight path through both shaded openings.
    for z in (-4.75, -2.61):
        box(cast, 2.98, 3.45, court, .51, z-.15, z+.15)
    for x in (3.02, 3.19, 3.36):
        box(oak, x-.074, x+.074, .50, .61, -5.15, -2.20)
