"""Tidelands branch library, with a folded timber roof and a glazed northlight."""
from math import hypot


TITLE = "Библиотека Tidelands"
CATEGORY = "Общественное здание"


def build(m):
    zinc = m.mat("Sea grey zinc roof", "#80978d", .49, .39)
    seam = m.mat("Folded zinc edges", "#9aa99b", .44, .44)
    cedar = m.mat("Douglas fir roof lining", "#c89761", .69, finish="wood")
    glulam = m.mat("Honey glulam portals", "#ad7749", .63, finish="wood")
    edge = m.mat("Birch end grain", "#e0b781", .65)
    dark = m.mat("Patinated bronze frames", "#354a46", .46, .42)
    chalk = m.mat("Warm mineral render", "#e5d9bb", .84, finish="plaster")
    stone = m.mat("Cast sand concrete", "#c4b397", .82, finish="concrete")
    terrazzo = m.mat("Shell aggregate terrazzo", "#dccfb7", .64, finish="concrete")
    clay = [m.mat("Fired clay " + str(i + 1), color, .78) for i, color in
            enumerate(("#c57c56", "#b96e4b", "#d18b62"))]
    glass = m.mat("Clear tide glass", "#accdca", .17, .10, alpha=.19)
    high_glass = m.mat("Northlight glass", "#93b8b8", .22, .15, alpha=.38)
    shaded = m.mat("Shaded study glass", "#587a79", .24, .24)
    oak = m.mat("Reading room oak", "#af8259", .70, finish="wood")
    linen = m.mat("Eucalyptus seat fabric", "#688e82", .87)
    light = m.mat("Opal reading lamps", "#ffe4af", .43, emission=.32)
    books = [m.mat("Cloth binding " + str(i + 1), color, .85) for i, color in
             enumerate(("#688184", "#b47459", "#d3b387", "#64765e", "#956853", "#e0ceb3"))]

    # Each roof station specifies x, ridge height and the two ends of the eave.
    # The clerestory is a real discontinuity between the higher and lower folds.
    west = ((-15.08, 4.27, -7.78, 8.16), (-9.20, 5.50, -8.64, 8.38),
            (-4.45, 4.38, -9.42, 8.44), (3.94, 9.05, -9.07, 8.16))
    east = ((3.48, 6.17, -8.11, 7.92), (10.15, 7.74, -8.53, 8.22),
            (15.08, 6.54, -7.81, 7.74))

    def station(roof, x):
        for a, b in zip(roof, roof[1:]):
            if x <= b[0] + .00001:
                t = (x - a[0]) / (b[0] - a[0])
                return tuple(a[k] + t * (b[k] - a[k]) for k in (1, 2, 3))
        raise ValueError(f"Outside the library roof at {x}")

    def height(roof, x, z):
        return station(roof, x)[0] - .037 * (z + 8)

    def wall(mat, a, b, low_a, high_a, low_b, high_b, depth=0):
        """A facade ordered with the exterior to the right of a walk from a to b."""
        ax, az = a
        bx, bz = b
        face = [(ax, low_a, az), (ax, high_a, az), (bx, high_b, bz), (bx, low_b, bz)]
        m.quad(mat, *face)
        if depth:
            length = hypot(bx - ax, bz - az)
            dx, dz = (az - bz) * depth / length, (bx - ax) * depth / length
            back = [(x + dx, y, z + dz) for x, y, z in face]
            m.quad(mat, *reversed(back))
            for i in range(4):
                j = (i + 1) % 4
                m.quad(mat, face[i], back[i], back[j], face[j])

    def panes(points, roof, base, transom, lower=glass):
        for a, b in zip(points, points[1:]):
            ha, hb = height(roof, *a) - .26, height(roof, *b) - .26
            wall(lower, a, b, base, transom, base, transom)
            wall(high_glass, a, b, transom, ha, transom, hb)
            for y in (base, transom):
                m.beam(dark, (a[0], y, a[1]), (b[0], y, b[1]), .10, .12)
        for x, z in points:
            top = height(roof, x, z) - .24
            m.box(dark, (x, (base + top) / 2, z), (.10, top - base, .10))

    for roof in (west, east):
        for index, (a, b) in enumerate(zip(roof, roof[1:])):
            ring = ((a[0], a[2]), (b[0], b[2]), (b[0], b[3]), (a[0], a[3]))
            top = [(x, height(roof, x, z), z) for x, z in ring]
            lip = [(x, y - .085, z) for x, y, z in top]
            soffit = [(x, y - .32, z) for x, y, z in top]
            m.quad(zinc, *reversed(top))
            m.quad(cedar, *soffit)
            outside = [0, 2]
            if index == 0:
                outside.append(3)
            if index == len(roof) - 2:
                outside.append(1)
            for i in outside:
                j = (i + 1) % 4
                m.quad(edge, soffit[i], lip[i], lip[j], soffit[j])
                m.quad(seam, lip[i], top[i], top[j], lip[j])
            # Standing seams follow the fall across each folded plane.
            for i in range(1, 14):
                az = a[2] + (a[3] - a[2]) * i / 14
                bz = b[2] + (b[3] - b[2]) * i / 14
                m.beam(seam, (a[0], height(roof, a[0], az) + .022, az),
                       (b[0], height(roof, b[0], bz) + .022, bz), .052, .045)
        for x, _, front, rear in roof[1:-1]:
            m.beam(seam, (x, height(roof, x, front) + .032, front),
                   (x, height(roof, x, rear) + .032, rear), .13, .065)
        count = round((roof[-1][0] - roof[0][0]) / 1.12)
        for i in range(count + 1):
            x = roof[0][0] + .13 + (roof[-1][0] - roof[0][0] - .26) * i / count
            _, front, rear = station(roof, x)
            m.beam(glulam, (x, height(roof, x, front) - .445, front + .09),
                   (x, height(roof, x, rear) - .445, rear - .09), .145, .26)

    foundation = [(-14.04, -7.70), (-5.85, -7.70), (-5.85, -9.34),
                  (2.57, -9.34), (3.52, -7.52), (13.94, -7.52),
                  (14.12, -6.95), (14.12, 7.43), (-14.04, 7.43)]
    m.prism(stone, foundation, 0, .22)
    m.prism(terrazzo, foundation, .221, .28)
    ramp = [(-2.65, .025, -12.73), (1.35, .025, -12.73),
            (1.35, .28, -9.34), (-2.65, .28, -9.34)]
    m.quad(terrazzo, *reversed(ramp))
    for i, p in enumerate(ramp):
        q = ramp[(i + 1) % 4]
        m.quad(stone, (p[0], 0, p[2]), p, q, (q[0], 0, q[2]))
    m.box(stone, (-4.25, .069, -9.65), (3.17, .138, .62))
    m.box(stone, (1.94, .069, -9.65), (1.15, .138, .62))

    # The glazed garden wall wraps the tall reading room. Its solid rear dado
    # supports the reference stacks and is visible through the front windows.
    front, rear, east_x, cut = -6.62, 7.06, 13.40, 3.62
    m.box(stone, (7.77, .44, front + .12), (11.26, .32, .24))
    m.box(stone, (east_x - .12, .44, .22), (.24, .32, rear - front))
    panes([(2.14, front), (cut, front)], west, .59, 4.48)
    panes([(x, front) for x in (cut, 5.57, 7.81, 10.15, 12.02, east_x)], east, .59, 4.48)
    panes([(east_x, z) for z in (front, -4.17, -1.58, .98, 3.48, 5.20, rear)],
          east, .59, 4.48)
    rear_bays = (east_x, 11.84, 10.15, 8.04, 5.80, cut)
    m.box(chalk, (7.77, 1.74, rear - .16), (11.26, 2.92, .32))
    panes([(x, rear) for x in rear_bays], east, 3.20, 4.70)
    panes([(cut, rear), (2.14, rear)], west, 3.20, 4.70)

    northlight_z = (front, -4.36, -2.05, .23, 2.51, 4.80, rear)
    for za, zb in zip(northlight_z, northlight_z[1:]):
        lo_a, lo_b = height(east, cut, za), height(east, cut, zb)
        hi_a, hi_b = height(west, cut, za) - .30, height(west, cut, zb) - .30
        wall(high_glass, (cut, za), (cut, zb), lo_a, hi_a, lo_b, hi_b)
        m.beam(dark, (cut, lo_a + .055, za), (cut, lo_b + .055, zb), .12)
    for z in northlight_z:
        lo, hi = height(east, cut, z), height(west, cut, z) - .24
        m.box(dark, (cut, (lo + hi) / 2, z), (.12, hi - lo, .105))

    # The archive wing has a deep ceramic veil on the lawn and slit windows to the west.
    xw, xf, archive_front = -13.57, -5.37, -6.02
    m.box(chalk, ((xw + xf) / 2, .60, archive_front + .16), (xf - xw, .64, .32))
    panes([(x, archive_front) for x in (xw, -11.50, -9.20, -7.26, xf)],
          west, .92, 3.15, shaded)
    z_bays = (rear, 5.12, 2.91, .86, -1.29, -3.57, archive_front)
    for i, (za, zb) in enumerate(zip(z_bays, z_bays[1:])):
        a, b = (xw, za), (xw, zb)
        ha, hb = height(west, *a) - .24, height(west, *b) - .24
        if i in (0, 3):
            wall(chalk, a, b, .28, ha, .28, hb, .30)
        else:
            wall(stone, a, b, .28, 1.44, .28, 1.44, .30)
            wall(shaded, a, b, 1.44, 2.96, 1.44, 2.96)
            wall(chalk, a, b, 2.96, ha, 2.96, hb, .30)
            m.box(cedar, (xw + .02, 2.20, za - .17), (.26, 1.52, .26))
    for a, b in zip((2.14, -1.10, -4.45, -7.20, -9.20, -11.36),
                    (-1.10, -4.45, -7.20, -9.20, -11.36, xw)):
        ha, hb = height(west, a, rear) - .23, height(west, b, rear) - .23
        wall(chalk, (a, rear), (b, rear), .28, 2.65, .28, 2.65, .30)
        wall(shaded, (a, rear), (b, rear), 2.65, ha, 2.65, hb)
        m.box(cedar, (a - .09, (ha + 2.65) / 2, rear - .015), (.18, ha - 2.65, .20))

    # Four glulam bents cross the hall. Splayed capitals shorten the east span.
    for z in (-6.01, -1.93, 2.16, 6.46):
        for roof, xs in ((west, (xw, -9.20, -4.45, cut)), (east, (cut, 10.15, east_x))):
            for a, b in zip(xs, xs[1:]):
                m.beam(glulam, (a, height(roof, a, z) - .78, z),
                       (b, height(roof, b, z) - .78, z), .30, .49)
        for x in (-12.93, -4.68, 3.40):
            hi = height(west, x, z) - .78
            m.box(glulam, (x, (hi + .40) / 2, z), (.34, hi - .40, .37))
            m.box(dark, (x, .38, z), (.38, .20, .41))
        x, spring = 12.79, 3.95
        m.box(glulam, (x, (spring + .35) / 2, z), (.37, spring - .35, .33))
        m.box(dark, (x, .39, z), (.41, .22, .37))
        for tip in (10.64, 13.36):
            m.beam(glulam, (x, spring - .11, z),
                   (tip, height(east, tip, z) - .80, z), .33, .34)

    def ceramic_screen(x, z, ux, uz, cols, cell_w=.83):
        cell_h, rows, sill = .74, 4, .58

        def place(u, y, d):
            return x + u * ux + d * uz, y, z + u * uz - d * ux

        rim = ((-.49, -.49), (0, -.49), (.49, -.49), (.49, 0),
               (.49, .49), (0, .49), (-.49, .49), (-.49, 0))
        aperture = ((-.28, -.23), (0, -.34), (.27, -.23), (.40, 0),
                    (.28, .23), (0, .34), (-.27, .23), (-.40, 0))
        for row in range(rows):
            for col in range(cols):
                u, y = (col + .5) * cell_w, sill + (row + .5) * cell_h
                mat = clay[(col + row * 2 + col // 3) % 3]
                tilt = .36 if (col // 2 + row) % 2 else -.36
                outer = [place(u + a * cell_w, y + b * cell_h, .13) for a, b in rim]
                inside = [place(u + a * cell_w, y + (b + tilt * a) * cell_h, .13)
                          for a, b in aperture]
                reveal = [place(u + .91 * a * cell_w, y + .91 * (b + tilt * a) * cell_h, -.15)
                          for a, b in aperture]
                back = [place(u + a * cell_w, y + b * cell_h, -.15) for a, b in rim]
                for i in range(8):
                    j = (i + 1) % 8
                    m.quad(mat, outer[i], inside[i], inside[j], outer[j])
                    m.quad(mat, inside[i], reveal[i], reveal[j], inside[j])
                    m.quad(mat, back[i], back[j], reveal[j], reveal[i])
                    m.quad(mat, outer[i], outer[j], back[j], back[i])
        length = cols * cell_w
        for y in (sill - .085, sill + rows * cell_h + .085):
            m.beam(stone, place(-.065, y, -.01), place(length + .065, y, -.01), .45, .17)
        for col in (0, cols // 2, cols):
            u = col * cell_w
            m.beam(dark, place(u, .28, -.195), place(u, sill + rows * cell_h, -.195), .09)
            m.beam(dark, place(u, sill + rows * cell_h, -.18),
                   place(u, sill + rows * cell_h, -.79), .09)

    ceramic_screen(-13.62, -6.84, 1, 0, 10)
    ceramic_screen(13.91, 2.73, 0, 1, 5, .82)

    # Low, recessed vestibule between the archive and the tall reading room.
    door_z = -3.79
    wall(chalk, (xf, archive_front), (xf, door_z), .28, height(west, xf, archive_front) - .24,
         .28, height(west, xf, door_z) - .24, .24)
    panes([(2.14, door_z), (2.14, -5.06), (2.14, front)], west, .34, 4.48)
    door_bays = (xf, -3.24, -2.51, -1.40, -.29, .46, 2.14)
    panes([(x, door_z) for x in door_bays], west, .30, 2.76)
    for x in (-1.61, -1.19):
        m.box(dark, (x, 1.43, door_z - .068), (.048, .63, .082))
    m.box(cedar, (-1.62, 3.28, -5.03), (7.52, .24, 2.89))
    m.box(dark, (-1.62, 3.14, -6.47), (7.55, .46, .18))
    m.sign("TIDELANDS LIBRARY", (-1.62, 3.14, -6.572), 5.70, .29, color="#f4e3bf")
    for x in (-5.05, 1.80):
        m.box(glulam, (x, 1.73, -6.29), (.24, 2.90, .28))
        m.box(dark, (x, .39, -6.29), (.28, .22, .33))
    m.box(chalk, (-4.32, 1.55, door_z - .12), (1.88, 2.54, .32))
    m.box(dark, (-4.32, 1.31, door_z - .29), (.91, .13, .055))
    m.sign("RETURNS", (-4.32, 1.58, door_z - .291), .82, .13, color="#364d48")
    m.box(stone, (-5.13, .52, -5.11), (.49, .48, 1.87))
    m.box(oak, (-5.12, .78, -5.11), (.59, .08, 1.98))

    def shelf(x, z, width, tiers, variant):
        bottom, pitch, depth = .36, .44, .53
        top = bottom + tiers * pitch
        m.box(oak, (x, (bottom + top) / 2, z + .225), (width, top - bottom, .075))
        for side in (-1, 1):
            m.box(oak, (x + side * (width - .07) / 2, (bottom + top) / 2, z),
                  (.07, top - bottom + .07, depth))
        for row in range(tiers + 1):
            y = bottom + row * pitch
            m.box(oak, (x, y, z), (width, .065, depth))
            if row == tiers:
                break
            # Different book heights and occasional gaps keep the shelf ends visible.
            n = round(width / .25)
            for j in range(n):
                seed = 7 * j + 11 * row + variant
                if seed % 13 in (0, 1):
                    continue
                slot = (width - .20) / n
                w = slot - .021 - (seed % 3) * .012
                h = .23 + (seed % 5) * .030
                px = x - width / 2 + .10 + (j + .5) * slot
                m.box(books[(seed + j // 3) % len(books)], (px, y + .036 + h / 2, z - .047),
                      (w, h, .30 + (seed % 3) * .026))

    for index, x in enumerate((4.25, 7.73, 11.29)):
        shelf(x, 6.40, 3.18, 6, 3 * index)
    shelf(4.79, .53, 2.48, 3, 5)
    shelf(8.15, 2.90, 2.99, 3, 9)

    def reading_table(x, z, long_axis_z=False):
        def pos(u, y, v):
            return (x - v, y, z + u) if long_axis_z else (x + u, y, z + v)

        def part(mat, u, y, v, w, h, d):
            m.box(mat, pos(u, y, v), (w, h, d), -90 if long_axis_z else 0)

        part(oak, 0, 1.055, 0, 3.62, .095, 1.09)
        for u in (-1.23, 1.23):
            part(glulam, u, .665, 0, .15, .77, .83)
        for u in (-.81, .81):
            part(dark, u, 1.27, 0, .055, .38, .055)
        part(dark, 0, 1.50, 0, 2.30, .115, .18)
        part(light, 0, 1.435, 0, 2.20, .024, .17)
        for u in (-1.02, .10, 1.21):
            for side in (-1, 1):
                v = side * .89
                part(linen, u, .74, v, .47, .12, .45)
                part(oak, u, .94, v + side * .20, .47, .35, .077)
                for du in (-.17, .17):
                    part(dark, u + du, .49, v, .045, .41, .33)

    reading_table(7.43, -4.04)
    reading_table(11.02, -.09, True)
    for x in (6.56, 10.60):
        z, lamp_y = -1.90, 4.01
        for dx in (-.84, .84):
            top = height(east, x + dx, z) - .80
            m.box(dark, (x + dx, (lamp_y + top) / 2, z), (.032, top - lamp_y, .032))
        m.box(oak, (x, lamp_y, z), (2.04, .13, .16))
        m.box(light, (x, lamp_y - .076, z), (1.98, .032, .156))
