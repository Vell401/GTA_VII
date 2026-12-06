"""A stepped limestone exchange with a folded bronze sunrise above the banking hall."""

from math import atan2, cos, degrees, hypot, pi, sin


TITLE = "Биржа Suncrest"
CATEGORY = "Высотка"


def build(m):
    stone = m.mat("Buff shell limestone", "#d4b68d", .76, finish="concrete")
    light_stone = m.mat("Honed limestone arrises", "#e7d2ab", .66, finish="concrete")
    granite = m.mat("Pewter granite steps", "#82796a", .68, finish="concrete")
    verde = m.mat("Verde antique dado", "#435851", .32, .11)
    bronze = m.mat("Aged cast bronze", "#92734e", .38, .56)
    gold = m.mat("Burnished bronze ribs", "#d4a454", .32, .56)
    dark = m.mat("Blackened bronze spandrels", "#394340", .50, .30)
    copper = m.mat("Patinated copper sheets", "#536e63", .46, .42)
    oil = m.mat("Oiled bronze door frames", "#584634", .38, .48)
    glass = [m.mat("Deep sage office glass", "#435b5c", .22, .37),
             m.mat("Reflected sky in office sash", "#586e6b", .25, .35),
             m.mat("Warm shaded office sash", "#736f5e", .33, .24)]
    hall_glass = m.mat("Bank hall wired glass", "#67837c", .29, .29)
    opal = m.mat("Opal entry lamps", "#ffe4aa", .38, emission=.48)
    deck = m.mat("Gravel terrace roofs", "#796f60", .87, finish="concrete")

    def plan(w, d, cut):
        return [(-w + cut, -d), (w - cut, -d), (w, -d + cut), (w, d - cut),
                (w - cut, d), (-w + cut, d), (-w, d - cut), (-w, -d + cut)]

    def elevations(ring):
        sides = []
        for (x, z), (xx, zz) in zip(ring, ring[1:] + ring[:1]):
            length = hypot(xx - x, zz - z)
            sides.append(((x + xx) / 2, (z + zz) / 2, (xx - x) / length,
                          (zz - z) / length, length))
        return sides

    def point(side, u, y, out):
        x, z, tx, tz, _ = side
        return (x + tx * u + tz * out, y, z + tz * u - tx * out)

    def panel(mat, side, a, b, low, high, out):
        m.quad(mat, point(side, a, low, out), point(side, a, high, out),
               point(side, b, high, out), point(side, b, low, out))

    def block(mat, side, a, b, low, high, back, front):
        m.box(mat, point(side, (a + b) / 2, (low + high) / 2, (back + front) / 2),
              (b - a, high - low, front - back), -degrees(atan2(side[3], side[2])))

    def pier(side, u, width, nose, low, high):
        # Two channels are cut into a single stone section. The middle fillet catches sun.
        section = [(-.50, -.14), (.50, -.14), (.50, nose - .15), (.41, nose),
                   (.29, nose), (.24, nose - .15), (.16, nose - .15), (.11, nose),
                   (-.11, nose), (-.16, nose - .15), (-.24, nose - .15), (-.29, nose),
                   (-.41, nose), (-.50, nose - .15)]
        footprint = [point(side, u + s * width, 0, reach)[::2] for s, reach in section]
        m.prism(stone, footprint, low, high)

    def terrace(w, d, cut, y):
        m.prism(stone, plan(w + .14, d + .14, cut + .08), y - .69, y - .42)
        m.prism(bronze, plan(w + .24, d + .24, cut + .14), y - .42, y - .25)
        outer = plan(w + .35, d + .35, cut + .21)
        inner = plan(w - .23, d - .23, cut - .14)
        m.prism(deck, inner, y - .25, y)
        for j, (x, z) in enumerate(outer):
            k = (j + 1) % len(outer)
            xx, zz = outer[k]
            ix, iz = inner[j]
            jx, jz = inner[k]
            m.quad(light_stone, (x, y - .25, z), (x, y + .30, z),
                   (xx, y + .30, zz), (xx, y - .25, zz))
            m.quad(light_stone, (x, y + .30, z), (ix, y + .30, iz),
                   (jx, y + .30, jz), (xx, y + .30, zz))
            m.quad(stone, (jx, y, jz), (jx, y + .30, jz), (ix, y + .30, iz), (ix, y, iz))

    w, d, cut = 21.2, 15.2, 2.7
    floor = .34
    ring = plan(w, d, cut)
    m.prism(granite, plan(w + .45, d + .45, cut + .26), 0, .23)
    m.prism(light_stone, plan(w + .36, d + .36, cut + .21), .23, floor)
    recessed = [ring[0], (-5.48, -d), (-5.48, -d + 1.82),
                (5.48, -d + 1.82), (5.48, -d)] + ring[1:]
    m.prism(dark, recessed, floor, 7.73)
    for j in range(3):
        front = -17.73 + .36 * j
        m.box(granite, (0, .055 + .055 * j, (front - 13.35) / 2),
              (11.60 - .36 * j, .11 * (j + 1), -13.35 - front))

    # Tall divided banking-room lights are set behind a verde sill and stone mullions.
    for i, side in enumerate(elevations(ring)):
        half = side[-1] / 2
        spans = [(-half, -5.48, 3), (5.48, half, 3)] if i == 0 else [
            (-half, half, 1 if i % 2 else 8 if i == 4 else 6)]
        for a, b, count in spans:
            pitch = (b - a) / count
            for k in range(count):
                left, right = a + pitch * k, a + pitch * (k + 1)
                u = (left + right) / 2
                block(verde, side, left + .02, right - .02, floor, 1.12, -.11, .33)
                block(light_stone, side, left + .01, right - .01, 1.12, 1.32, -.08, .42)
                if i == 4 and k == 1:
                    block(oil, side, left + .47, right - .47, .35, 3.14, -.02, .44)
                    for j in (-1, 1):
                        block(dark, side, u + j * .65 - .58, u + j * .65 + .58,
                              .45, 2.97, .44, .48)
                    block(bronze, side, left + .15, right - .15, 3.14, 3.39, -.13, .80)
                    panel(hall_glass, side, left + .09, right - .09, 3.39, 6.91, .04)
                else:
                    panel(hall_glass, side, left + .08, right - .08, 1.32, 6.91, .04)
                    block(bronze, side, u - .065, u + .065, 1.31, 6.93, .05, .18)
                block(oil, side, left, right, 4.92, 5.08, .04, .20)
                for shift in (-.22, .22):
                    center = u + shift * pitch
                    block(bronze, side, center - .045, center + .045, 5.08, 6.95, .04, .14)
                block(stone, side, left + .015, right - .015, 6.92, 7.73, -.13, .34)
            for k in range(count + 1):
                pier(side, a + k * pitch, .76 if i % 2 == 0 else .52, .48, floor, 7.76)
    m.prism(stone, plan(w + .31, d + .31, cut + .18), 7.73, 8.19)
    m.prism(bronze, plan(w + .37, d + .37, cut + .21), 8.19, 8.30)
    m.prism(light_stone, plan(w + .46, d + .46, cut + .27), 8.30, 8.54)

    # The portal recedes in three thick archivolts to three pairs of bronze leaves.
    door_z = -d + 1.73
    for k in range(3):
        spread = 4.48 + .39 * k
        front = -15.58 - .29 * k
        depth = door_z - front
        lintel = 6.78 + k * .43
        for hand in (-1, 1):
            m.box(light_stone if k == 1 else stone, (hand * spread, (floor + lintel) / 2,
                  (front + door_z) / 2), (.40, lintel - floor, depth))
        m.box(light_stone if k == 1 else stone, (0, lintel + .23, (front + door_z) / 2),
              (2 * spread + .40, .46, depth))
    for x in (-2.82, 0, 2.82):
        for hand in (-1, 1):
            cx = x + hand * .59
            m.box(bronze, (cx, 1.62, door_z - .11), (1.15, 2.53, .15))
            m.box(oil, (cx, 1.01, door_z - .198), (.89, .93, .036))
            m.box(hall_glass, (cx, 2.16, door_z - .200), (.85, 1.08, .041))
            m.box(gold, (x + hand * .17, 1.48, door_z - .254), (.065, .54, .10))
        m.box(hall_glass, (x, 4.86, door_z - .065), (2.43, 3.66, .08))
        for hand in (-1, 1):
            m.box(oil, (x + hand * 1.26, 3.52, door_z - .13), (.16, 6.35, .27))
            m.beam(gold, (x, 3.16, door_z - .17),
                   (x + hand * 1.13, 5.24, door_z - .17), .081, .085)
        m.box(gold, (x, 2.96, door_z - .13), (2.52, .15, .26))
    m.box(oil, (0, 7.86, -16.19), (9.74, .73, .13))
    m.sign("SUNCREST EXCHANGE", (0, 7.86, -16.272), 8.55, .50, color="#f6db9d")
    for hand in (-1, 1):
        x = hand * 5.78
        m.box(oil, (x, 3.27, -15.60), (.45, 1.38, .38))
        m.box(opal, (x, 3.31, -15.89), (.31, 1.02, .24))
        for y in (2.78, 3.81):
            m.box(gold, (x, y, -15.83), (.53, .12, .43))

    def offices(w, d, cut, y0, stories, height, front_bays, side_bays):
        outline = plan(w, d, cut)
        roof = y0 + stories * height + .51
        m.prism(dark, outline, y0, roof - .57)
        for i, side in enumerate(elevations(outline)):
            count = 1 if i % 2 else front_bays if i % 4 == 0 else side_bays
            span = side[-1]
            pitch = span / count
            for level in range(stories):
                y = y0 + level * height
                panel(copper, side, -span / 2, span / 2, y + .34, y + .63, .028)
                for k in range(2 * count):
                    a = -span / 2 + k * pitch / 2
                    b = a + pitch / 2
                    tint = (i * 3 + k // 3 + level // 2) % 8
                    pane = glass[1 if tint in (2, 3) else 0]
                    panel(pane, side, a + .055, b - .055, y + .82, y + height - .14, .048)
                    if (level * 3 + k // 2 + i * 2) % 17 == 4:
                        panel(glass[2], side, a + .065, b - .065, y + 2.66, y + height - .15, .063)
            if i % 2:
                block(bronze, side, -.075, .075, y0 + .12, roof - .47, -.05, .16)
                continue
            for j in range(count):
                u = -span / 2 + (j + .5) * pitch
                axial = abs(u) < pitch * .65
                breadth = pitch * (.43 if axial else .33)
                nose = 1.02 if axial else .65
                top = roof + .87 if axial else roof - .45
                pier(side, u, breadth, nose, y0, top)
                if axial:
                    block(light_stone, side, u - breadth * .42, u + breadth * .42,
                          top, top + .27, -.12, nose - .08)
                    block(bronze, side, u - .15, u + .15, top - 1.65, top - .17, nose - .02, nose + .09)
        terrace(w, d, cut, roof)
        return roof

    y = offices(21.0, 15.0, 2.70, 8.54, 4, 3.45, 8, 6)
    y = offices(15.45, 11.55, 2.10, y, 12, 3.56, 6, 5)
    y = offices(10.65, 8.22, 1.65, y, 6, 3.48, 4, 4)

    # A copper hip sits behind four pleated half-suns. Each ridge has a real folded edge.
    drum = plan(7.52, 5.94, 1.38)
    eaves, summit = y + 4.66, y + 11.76
    m.prism(copper, drum, y, eaves)
    for i, side in enumerate(elevations(drum)):
        half = side[-1] / 2
        panel(dark, side, -half + .13, half - .13, y + .35, eaves - .33, .025)
        count = 1 if i % 2 else 5
        for j in range(count):
            u = -half + (j + .5) * 2 * half / count
            block(bronze, side, u - .18, u + .18, y + .13, eaves - .12, -.03, .32)
    m.prism(gold, plan(7.67, 6.09, 1.46), eaves - .19, eaves)
    cap = plan(2.42, 1.91, .61)
    for j, (x, z) in enumerate(drum):
        k = (j + 1) % 8
        xx, zz = drum[k]
        ix, iz = cap[j]
        jx, jz = cap[k]
        m.quad(copper, (x, eaves, z), (ix, summit, iz), (jx, summit, jz), (xx, eaves, zz))
        m.beam(bronze, (x, eaves, z), (ix, summit, iz), .23, .23)

    for i, side in enumerate(elevations(drum)):
        if i % 2:
            continue
        half = side[-1] * .495
        rise = summit - eaves + 1.18
        slope = (.55 if i % 4 == 0 else .69)

        def fan_point(u, h, out):
            return point(side, u, eaves + h, out - slope * h)

        origin = fan_point(0, .03, .25)
        for j in range(9):
            a = -pi / 2 + pi * j / 9
            b = a + pi / 9
            mid = (a + b) / 2
            left = fan_point(half * sin(a), rise * cos(a), .19)
            right = fan_point(half * sin(b), rise * cos(b), .19)
            ridge = fan_point(half * sin(mid), rise * cos(mid) + .36, .58)
            m.tri(bronze, origin, left, ridge)
            m.tri(gold, origin, ridge, right)
            for angle, outside, edge_point in ((a, left, .19), (b, right, .19)):
                back = fan_point(half * sin(angle), rise * cos(angle), edge_point - .43)
                back_ridge = fan_point(half * sin(mid), rise * cos(mid) + .36, .15)
                if angle == a:
                    m.quad(bronze, outside, back, back_ridge, ridge)
                else:
                    m.quad(bronze, ridge, back_ridge, back, outside)
        for j in range(12):
            a, b = pi * j / 12, pi * (j + 1) / 12
            m.tri(gold, fan_point(0, 0, .64), fan_point(1.37 * cos(b), 1.37 * sin(b), .65),
                  fan_point(1.37 * cos(a), 1.37 * sin(a), .65))

    m.prism(bronze, cap, summit, summit + .44)
    m.prism(gold, plan(2.05, 1.61, .47), summit + .44, summit + .69)
    m.cyl(copper, (0, summit + 1.49, 0), 1.08, 1.60, 12, .63)
    m.cyl(gold, (0, summit + 2.46, 0), .70, .34, 12)
    m.cyl(bronze, (0, summit + 4.90, 0), .21, 4.54, 12, .095)
    m.cyl(gold, (0, summit + 7.61, 0), .14, .88, 12, 0)
