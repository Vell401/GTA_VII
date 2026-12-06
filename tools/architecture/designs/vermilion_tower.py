"""Vermilion, a sun-screened office tower above an eight-storey public arcade."""

from functools import lru_cache
from math import atan2, cos, degrees, hypot, pi, radians, sin, tau


TITLE = "Башня Vermilion"
CATEGORY = "Высотка"


def build(m):
    clay = m.mat("Extruded vermilion ceramic", "#ba4935", .46)
    clay_light = m.mat("Sunlit persimmon glaze", "#d16447", .39)
    clay_dark = m.mat("Iron red ceramic returns", "#8d382f", .51)
    tile = m.mat("Burnished red quarry tile", "#9d4739", .57)
    umber = m.mat("Oxidized bronze", "#594b42", .44, .36)
    bronze = m.mat("Champagne bronze", "#ba976d", .37, .49)
    stone = m.mat("Buff precast shell concrete", "#d6c3a9", .76, finish="concrete")
    pier = m.mat("Board-formed sand concrete", "#bfab90", .80, finish="concrete")
    paving = m.mat("Warm gray arcade terrazzo", "#a8a298", .78, finish="concrete")
    timber = m.mat("Golden ash", "#af8259", .56, finish="wood")
    plaster = m.mat("Ivory gallery plaster", "#e7d8bd", .82, finish="plaster")
    shadow = m.mat("Deep umber shadow boxes", "#40474a", .51, .20)
    glass = (m.mat("Pacific gray vision glass", "#5a7680", .23, .36),
             m.mat("Blue silver vision glass", "#6a8790", .22, .39),
             m.mat("Smoked blue vision glass", "#4d6873", .26, .32))
    shade = m.mat("Linen behind office glass", "#92988d", .40, .15)
    clear = m.mat("Clear arcade windows", "#adc9c9", .18, .07, alpha=.26)
    lamp = m.mat("Honey opal light", "#ffe4ae", .32, emission=.63)
    green = m.mat("Blue agave", "#6b877c", .73)

    def offset(ring, distance):
        normals = []
        for i, a in enumerate(ring):
            b = ring[(i + 1) % len(ring)]
            dx, dz = b[0] - a[0], b[1] - a[1]
            length = hypot(dx, dz)
            normals.append((dz / length, -dx / length))
        result = []
        for i, (x, z) in enumerate(ring):
            (ax, az), (bx, bz) = normals[i - 1], normals[i]
            reach = distance / (1 + ax * bx + az * bz)
            result.append((x + (ax + bx) * reach, z + (az + bz) * reach))
        return result

    def point(ring, side, fraction):
        a, b = ring[side], ring[(side + 1) % len(ring)]
        return (a[0] + (b[0] - a[0]) * fraction, a[1] + (b[1] - a[1]) * fraction)

    def xyz(p, y):
        return (p[0], y, p[1])

    def face(material, a, b, low, high):
        m.quad(material, xyz(a, low), xyz(a, high), xyz(b, high), xyz(b, low))

    def rim_bar(material, a, b, y, width, height):
        dx, dz = b[0] - a[0], b[1] - a[1]
        m.box(material, ((a[0]+b[0])/2, y, (a[1]+b[1])/2), (hypot(dx, dz), height, width),
              yaw=degrees(atan2(-dz, dx)))

    base = [(x - 3.8, z) for x, z in
            [(-15.6, -12.6), (10.4, -12.6), (20.1, -5.6), (20.1, 7.0),
             (15.5, 12.1), (-15.3, 12.1), (-20.4, 7.0), (-20.4, -7.3)]]

    @lru_cache(None)
    def podium_ring(distance):
        return offset(base, distance)

    def along(side, u, distance):
        return point(podium_ring(distance), side, u)

    def block(material, side, left, right, back, front, lo, hi):
        ring = [along(side, left, front), along(side, right, front),
                along(side, right, back), along(side, left, back)]
        m.prism(material, ring, lo, hi)

    def sheet(material, side, left, right, depth, lo, hi):
        face(material, along(side, left, depth), along(side, right, depth), lo, hi)

    arcade_top, podium_step = 6.10, 3.34
    sky = arcade_top + 8 * podium_step
    m.prism(paving, podium_ring(1.05), 0, .14)
    m.prism(timber, podium_ring(.12), 5.70, 5.79)
    m.prism(stone, podium_ring(.22), 5.79, 6.00)
    m.prism(umber, podium_ring(.10), 6.00, arcade_top)
    bay_counts = (4, 1, 2, 1, 5, 1, 2, 1)
    for i, bays in enumerate(bay_counts):
        a, b = base[i], base[(i + 1) % len(base)]
        length = hypot(b[0] - a[0], b[1] - a[1])
        yaw = degrees(atan2(a[1] - b[1], b[0] - a[0]))
        entry = i in (1, 7)
        shoulder = .39 / length
        for j in range(bays + 1):
            u = j / bays
            lo, hi = max(0, u - shoulder), min(1, u + shoulder)
            block(stone, i, lo, hi, -1.06, .04, .14, 5.70)
            block(pier, i, lo, hi, -1.10, .09, .14, .53)
        for j in range(bays):
            left, right = j / bays + shoulder, (j + 1) / bays - shoulder
            mid, half = (left + right) / 2, (right - left) / 2
            # The springing, curved intrados and deep ash-lined reveal are actual openings.
            curve = [(mid - half * cos(pi * k / 10),
                      3.39 + (1.89 if entry else 1.47) * sin(pi * k / 10)) for k in range(11)]
            for (u, y), (v, yy) in zip(curve, curve[1:]):
                outer_a, outer_b = along(i, u, .04), along(i, v, .04)
                inner_a, inner_b = along(i, u, -1.06), along(i, v, -1.06)
                m.quad(stone, xyz(outer_a, y), xyz(outer_a, 5.70), xyz(outer_b, 5.70), xyz(outer_b, yy))
                m.quad(pier, xyz(inner_b, yy), xyz(inner_b, 5.70), xyz(inner_a, 5.70), xyz(inner_a, y))
                m.quad(timber, xyz(outer_a, y), xyz(outer_b, yy), xyz(inner_b, yy), xyz(inner_a, y))
            block(plaster, i, j / bays, (j + 1) / bays, -6.43, -6.23, .14, 5.71)
            block(umber, i, j / bays, (j + 1) / bays, -2.90, -2.74, 4.83, 5.70)
            if not entry:
                block(clay_dark, i, j / bays, (j + 1) / bays, -2.95, -2.73, .14, .56)
            block(bronze, i, j / bays, (j + 1) / bays, -2.93, -2.70, 2.83, 2.93)
            for u in (left, mid, right):
                sill = 2.93 if entry and u == mid else .29
                block(umber, i, u - .034 / length, u + .034 / length, -2.94, -2.70, sill, 4.84)
            sheet(clear, i, j / bays, (j + 1) / bays, -2.82, 2.94, 4.83)
            if entry:
                jamb = 1.48 / length
                for u, v in ((j / bays, mid - jamb), (mid + jamb, (j + 1) / bays)):
                    sheet(clear, i, u, v, -2.82, .30, 2.83)
                    block(clay_dark, i, u, v, -2.95, -2.73, .14, .30)
                block(bronze, i, mid-jamb, mid+jamb, -3.32, -2.73, .14, .167)
                for side in (-1, 1):
                    u = mid + side * jamb
                    block(bronze, i, u-.07/length, u+.07/length, -3.30, -2.68, .14, 2.83)
                    sheet(clear, i, min(u, mid), max(u, mid), -3.25, .17, 2.69)
                    grip = mid + side * .14 / length
                    block(bronze, i, grip-.025/length, grip+.025/length, -3.26, -3.13, 1.0, 1.71)
                block(timber, i, mid-jamb, mid+jamb, -3.37, -2.67, 2.69, 2.83)
                block(timber, i, .25, .52, -5.34, -4.69, .14, 1.02)
                block(stone, i, .24, .53, -5.40, -4.62, 1.02, 1.14)
                m.sign("VERMILION" if i == 1 else "WEST LOBBY", xyz(along(i, mid, -2.72), 5.12),
                       5.6 if i == 1 else 3.4, .45, yaw=yaw)
            else:
                sheet(clear, i, j / bays, (j + 1) / bays, -2.82, .56, 2.83)
                if i in (0, 2):
                    # Prints are hung behind the display counter, within the glazed shop.
                    block(timber, i, left+.04, right-.04, -4.75, -3.92, .17, .99)
                    block(stone, i, left+.035, right-.035, -4.81, -3.86, .99, 1.09)
                    for k, pigment in enumerate((clay_dark, green)):
                        u = mid + (k-.5) * half * .91
                        w = .39 / length
                        block(umber, i, u-w, u+w, -6.22, -6.11, 1.49, 2.84)
                        block(plaster, i, u-w+.045/length, u+w-.045/length, -6.11, -6.07, 1.55, 2.78)
                        sheet(pigment, i, u-w*.70, u+w*.70, -6.055, 1.77 + k*.15, 2.48)
            block(lamp, i, mid - .46 / length, mid + .46 / length, -1.95, -1.79, 5.66, 5.70)

    m.prism(shadow, podium_ring(-.34), arcade_top, sky - .12)
    for level in range(8):
        y = arcade_top + level * podium_step
        m.prism(clay_dark, podium_ring(.15), y, y + .37)
        m.prism(tile, podium_ring(.27), y + .37, y + .52)
        for i, bays in enumerate(bay_counts):
            count = bays * 3 if i != 1 else 5
            for j in range(count):
                phase = (i + j // 3 + level // 3) % 8
                pane = glass[1 if phase in (1, 2) else 2 if phase == 6 else 0]
                sheet(pane, i, (j+.022)/count, (j+.978)/count, -.27, y+.60, y+podium_step-.14)
        if level in (1, 4, 7):
            for i in (0, 1, 2, 7):
                block(bronze, i, 0, 1, -.31, .68, y + .43, y + .54)
    for i, bays in enumerate(bay_counts):
        for j in range(bays):
            u = (j+.02)/bays
            block(clay, i, u, u+.044/bays, -.35, .37, arcade_top, sky-.16)

    m.prism(umber, podium_ring(.27), sky-.20, sky+.02)
    m.prism(stone, podium_ring(.32), sky+.02, sky+.24)
    m.prism(paving, podium_ring(.19), sky+.24, sky+.30)
    for i, bays in enumerate(bay_counts):
        for j in range(bays * 2):
            p = along(i, j / (bays*2), -.19)
            m.box(umber, xyz(p, sky+.84), (.09, 1.08, .09))
        for h, width in ((.74, .042), (1.35, .09)):
            rim_bar(bronze, along(i, 0, -.19), along(i, 1, -.19), sky+h, width, width)

    for x, z in ((-17.5, -2.5), (1.7, 7.8)):
        m.box(tile, (x, sky+.61, z), (3.4, .62, 1.30))
        m.box(umber, (x, sky+.93, z), (3.18, .05, 1.08))
        for k in range(3):
            xx = x + (k-1) * .94
            for leaf in range(7):
                a = tau*leaf/7 + .30*k
                dx, dz = cos(a), sin(a)
                foot = (xx, sky+.95, z)
                ridge = (xx+dx*.27, sky+1.30, z+dz*.27)
                tip = (xx+dx*.47, sky+1.56-.15*(leaf%2), z+dz*.47)
                for hand in (-1, 1):
                    shoulder = (ridge[0] - hand*dz*.10, ridge[1]-.055, ridge[2]+hand*dx*.10)
                    a0, a1 = (foot, tip) if hand > 0 else (tip, foot)
                    m.tri(green, a0, shoulder, ridge)
                    m.tri(green, ridge, shoulder, a1)
        m.box(timber, (x, sky+.76, z-.97), (3.54, .16, .60))
        for xx in (x-1.10, x+1.10):
            m.box(umber, (xx, sky+.49, z-.97), (.16, .38, .44))

    # Two longitudinal post-tensioned girders thicken over their bearing walls
    # and taper to the overhanging east end of the upper floor plate.
    shaft_y, storey, floors = 47.45, 3.50, 28
    roof = shaft_y + floors * storey
    girder = [(-12.15, 46.43), (18.35, 46.43), (18.35, 45.92), (15.0, 45.12),
              (13.35, 44.37), (12.48, 43.48), (11.98, 42.12), (10.05, 42.12),
              (9.55, 43.54), (8.18, 44.37), (5.20, 45.00), (1.10, 45.25),
              (-3.64, 45.00), (-6.14, 44.40), (-7.35, 43.65), (-8.00, 42.54),
              (-9.87, 42.54), (-10.40, 43.90), (-12.15, 45.13)]
    for z in (-5.25, 4.85):
        m.profile(stone, girder, z-1.02, z+1.02)
        for x, high in ((-8.94, 42.57), (11.02, 42.15)):
            ring = [(x+dx, z+dz) for dx, dz in
                    [(-.98,-.74), (-.72,-1.02), (.72,-1.02), (.98,-.74),
                     (.98,.74), (.72,1.02), (-.72,1.02), (-.98,.74)]]
            m.prism(pier, ring, sky+.30, high)
            m.prism(umber, offset(ring, .035), sky+.30, sky+.46)
    core = [(-11.30, 1.64), (-6.58, 1.64), (-6.12, 2.10), (-6.12, 6.60),
            (-6.72, 7.20), (-11.34, 7.20), (-11.82, 6.72), (-11.82, 2.17)]
    m.prism(clay_dark, core, sky+.30, 46.42)
    for j in range(7):
        m.box(tile, (-11.12 + j*.69, (sky+46.66)/2, 1.57), (.18, 46.12-sky, .20))
    m.box(umber, (-8.87, sky+1.70, 1.48), (2.04, 2.78, .19))
    for dx in (-.46, .46):
        m.box(bronze, (-8.87+dx, sky+1.63, 1.36), (.87, 2.56, .10))
    m.box(lamp, (-8.87, sky+3.15, 1.43), (.93, .10, .13))

    sides = 32

    @lru_cache(None)
    def shaft_ring(y):
        t = (y-shaft_y)/(roof-shaft_y)
        bow = sin(pi*t)
        cx, cz = 3.85 + 7.3*bow + 1.55*t, -.74 - 2.20*bow + 1.35*t
        angle = radians(-8 + 17*t)
        ca, sa = cos(angle), sin(angle)
        ring = []
        for i in range(sides):
            c, s = cos(tau*i/sides), sin(tau*i/sides)
            u = abs(c)**.88 * (1 if c >= 0 else -1)
            v = abs(s)**.91 * (1 if s >= 0 else -1)
            x = 17.6*(1-.11*t+.038*bow)*u
            z = (11.85*(1-.065*t+.05*bow)*(1-.18*u)*v + 1.30*u*u-.40)
            ring.append((cx + ca*x-sa*z, cz + sa*x+ca*z))
        return ring

    @lru_cache(None)
    def facade(y, distance):
        return offset(shaft_ring(y), distance)

    def pane(material, i, a, b, y0, y1, distance):
        lo, hi = facade(y0, distance), facade(y1, distance)
        m.quad(material, xyz(point(lo, i, a), y0), xyz(point(hi, i, a), y1),
               xyz(point(hi, i, b), y1), xyz(point(lo, i, b), y0))

    m.prism(umber, facade(shaft_y, .20), 46.40, 46.61)
    m.prism(stone, facade(shaft_y, .16), 46.61, 47.12)
    m.prism(clay_dark, facade(shaft_y, .23), 47.12, shaft_y)
    wall = shaft_ring(shaft_y)
    for i, a in enumerate(wall):
        b = wall[(i+1) % sides]
        wide = hypot(a[0]-b[0], a[1]-b[1]) > 3.15
        for level in range(0, floors, 2):
            y = shaft_y + level*storey
            pane(shadow, i, 0, 1, y, y+2*storey, -.09)
            if wide:
                pane(umber, i, .487, .513, y, y+2*storey, .155)
    for level in range(floors):
        y = shaft_y + level*storey
        for i in range(sides):
            phase = (i//3 + level//5) % 11
            tone = 1 if phase in (3, 4, 5) else 2 if phase in (0, 8) else 0
            pane(glass[tone], i, .012, .988, y+.70, y+storey-.09, .065)
            if (level*7+i*3) % 19 == 4:
                pane(shade, i, .02, .475, y+2.67, y+storey-.12, .09)

    def fin_section(i, y):
        ring = shaft_ring(y)
        p, q = ring[i-1], ring[(i+1) % sides]
        dx, dz = q[0]-p[0], q[1]-p[1]
        length = hypot(dx, dz)
        tx, tz = dx/length, dz/length
        reach = 1.28 + .24*cos(tau*i/sides+.60) + (.17 if i % 4 == 0 else 0)
        width = .77 if i % 4 else .96
        lean = .34 + .12*sin(tau*i/sides)
        section = [(-width/2,-.24), (-width/2,.24), (lean-width*.31,reach),
                   (lean+width*.33,reach+.055), (width/2,-.24)]
        x, z = ring[i]
        return [(x+tx*u+tz*d, y, z+tz*u-tx*d) for u, d in section]

    # Each ceramic blade has a broad fired nose and a darker return. Expansion
    # joints divide the run into four cartridges that follow the bowed envelope.
    for i in range(sides):
        for run in range(4):
            lo = shaft_y + run*7*storey + (.11 if run else 0)
            hi = shaft_y + (run+1)*7*storey - (.08 if run < 3 else 0)
            rings = [fin_section(i, lo+(hi-lo)*k/3) for k in range(4)]
            tones = (clay_dark, clay, clay_light, clay_dark, clay_dark)
            for a, b in zip(rings, rings[1:]):
                for j, material in enumerate(tones):
                    k = (j+1) % len(a)
                    m.quad(material, a[j], b[j], b[k], a[k])
            for j in range(1, len(rings[0])-1):
                m.tri(clay_dark, rings[0][0], rings[0][j], rings[0][j+1])
                m.tri(clay_light, rings[-1][0], rings[-1][j+1], rings[-1][j])

    m.prism(clay_dark, facade(roof, .28), roof-.12, roof+.28)
    m.prism(umber, facade(roof, .17), roof+.28, roof+.45)

    # Two round-ended mechanical lanterns straddle an uncovered roof passage.
    # The cut runs diagonally so the notch remains legible from the waterfront.
    def lantern_half(hand):
        ring = facade(roof, -.48)
        def distance(p):
            return hand*(.975*(p[0]-5.4) + .222*(p[1]-.61)) - 2.46
        clipped = []
        for i, a in enumerate(ring):
            b = ring[(i+1) % len(ring)]
            da, db = distance(a), distance(b)
            if da >= 0:
                clipped.append(a)
            if (da >= 0) != (db >= 0):
                u = da/(da-db)
                clipped.append((a[0]+u*(b[0]-a[0]), a[1]+u*(b[1]-a[1])))
        return clipped

    for hand, height, slats in ((-1, 6.66, 5), (1, 10.02, 7)):
        ring = lantern_half(hand)
        top = roof + height
        m.prism(shadow, offset(ring, -1.12), roof+.45, top-.72)
        for j in range(slats):
            y = roof + .82 + j*(height-1.93)/(slats-1)
            m.prism(umber if j == 0 else bronze, ring, y, y+.17)
        for i in range(0, len(ring), 2):
            x, z = ring[i]
            m.box(clay, (x, (top+roof+.04)/2, z), (.48, height-.86, .58))
        m.prism(clay_dark, offset(ring, .14), top-.44, top-.24)
        m.prism(clay_light, offset(ring, .26), top-.24, top)
        m.prism(umber, offset(ring, -.10), top, top+.10)
        x, z = 5.4+hand*8.15, .55+hand*.75
        m.cyl(bronze, (x, top+.27, z), 1.59, .34, 20)
        m.cyl(shadow, (x, top+.475, z), 1.43, .08, 20)
        for j in range(7):
            a = tau*j/7
            blade = [(x+r*cos(a+phase), z+r*sin(a+phase)) for r, phase in
                     ((.26, 0), (1.26, .23), (1.28, .53), (.35, .19))]
            m.prism(umber, blade, top+.51, top+.57)
        m.cyl(bronze, (x, top+.58, z), .32, .16, 16)
