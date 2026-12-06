"""Solstice, a coastal Streamline movie palace. Dimensions are in metres."""

from math import cos, pi, radians, sin, sqrt


TITLE = "Кинотеатр Solstice"
CATEGORY = "Общественное здание"


def build(m):
    ivory = m.mat("Salt cream stucco", "#eacfa4", 0.82, finish="plaster")
    apricot = m.mat("Apricot render", "#dc9775", 0.8, finish="plaster")
    coral = m.mat("Coral vermilion", "#c25d4d", 0.68, finish="plaster")
    milk = m.mat("Ivory porcelain", "#ffe2ac", 0.32)
    petrol = m.mat("Petrol blue enamel", "#234a4d", 0.33, metal=0.36)
    jade = m.mat("Jade glazed tile", "#40716b", 0.29, metal=0.12)
    oxblood = m.mat("Oxblood sign enamel", "#5c2830", 0.32, metal=0.25)
    shadow = m.mat("Doorway shadow", "#282a30", 0.79)
    brass = m.mat("Aged brass trim", "#b79356", 0.36, metal=0.67)
    roof = m.mat("Weathered roof zinc", "#626f6c", 0.72, metal=0.29)
    flashing = m.mat("Zinc standing seams", "#87928a", 0.48, metal=0.41)
    stone = m.mat("Terrazzo sill", "#b18f7d", 0.62, finish="concrete")
    foyer = m.mat("Auditorium burgundy", "#73383a", 0.91)
    glass = m.mat("Smoke blue entry glass", "#66898b", 0.16, alpha=0.31)
    block_glass = m.mat("Sea green prism glass", "#7bafa1", 0.21, metal=0.23)
    light = m.mat("Opal sign glass", "#ffdfa0", 0.29, emission=0.45)
    neon = m.mat("Tangerine neon", "#ff8b5d", 0.22, emission=0.92)
    paper = m.mat("Poster pale gold", "#f4c278", 0.69)
    paper_blue = m.mat("Poster deep sea", "#2e5363", 0.76)

    def block(material, x0, x1, y0, y1, z0, z1):
        m.box(material, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
              (x1 - x0, y1 - y0, z1 - z0))

    def arc(x, z, radius, start, end, steps):
        angles = (radians(start + (end - start) * i / steps) for i in range(steps + 1))
        return [(x + radius * cos(a), z + radius * sin(a)) for a in angles]

    def street_edge(x0, x1, front, back, left=0.0, right=0.0):
        points = [(x0, back)]
        points += arc(x0 + left, front + left, left, 180, 270, 6) if left else [(x0, front)]
        points += arc(x1 - right, front + right, right, -90, 0, 10) if right else [(x1, front)]
        return points + [(x1, back)]

    def east_corner(material, x0, outset, y0, y1):
        outline = street_edge(x0 - outset, 11.6 + outset, -12.32 - outset, -3.65,
                              right=3.12 + outset)
        m.prism(material, outline, y0, y1)

    def disk(material, x, y, radius, front_z, depth):
        points = [(x + radius * cos(i * pi / 16), y + radius * sin(i * pi / 16))
                  for i in range(32)]
        m.profile(material, points, front_z, front_z + depth)

    # The windowless hall has a segmental zinc roof with the roll visible at both eaves.
    block(ivory, -10.28, 10.28, 0.08, 9.15, -4.46, 14.48)
    hall_side = 10.83
    for side in (-1, 1):
        def flank(material, inside, outside, y0, y1, z0, z1):
            a, b = sorted((side * inside, side * outside))
            block(material, a, b, y0, y1, z0, z1)

        flank(apricot, 10.24, hall_side, 2.91, 8.50, -4.46, 14.48)
        for za, zb in ((-4.46, -0.31), (2.53, 8.27), (11.11, 14.48)):
            flank(apricot, 10.24, hall_side, 0.16, 2.92, za, zb)
            flank(jade, 10.23, 10.89, 0.05, 0.54, za, zb)
        for z in (1.11, 9.69):
            # Exit pairs sit half a metre inside the jamb. The panic bars cross each leaf.
            flank(shadow, 10.27, 10.33, 0.13, 2.86, z - 1.39, z + 1.39)
            for dz in (-0.53, 0.53):
                flank(petrol, 10.32, 10.38, 0.15, 2.46, z + dz - 0.505, z + dz + 0.505)
                flank(brass, 10.38, 10.44, 1.07, 1.13, z + dz - 0.40, z + dz + 0.40)
            flank(stone, 10.26, 11.06, 0.01, 0.14, z - 1.40, z + 1.40)
            flank(petrol, 10.78, 11.45, 2.89, 3.08, z - 1.53, z + 1.53)
            flank(milk, 10.82, 10.91, 3.28, 3.64, z - 0.50, z + 0.50)
            m.sign("EXIT", (side * 10.93, 3.46, z), 0.69, 0.23,
                   yaw=-90 * side, color="#2e4744")
        for z in (-3.35, -0.78, 3.18, 7.64, 11.76, 14.03):
            flank(ivory, 10.75, 11.04, 0.53, 8.59, z - 0.31, z + 0.31)
            flank(milk, 11.01, 11.12, 4.12, 8.48, z - 0.105, z + 0.105)
        for z in (1.11, 5.42, 9.69):
            for j, length in enumerate((2.26, 1.80, 1.32)):
                flank(coral, 10.82, 10.93, 6.74 + j * 0.20, 6.84 + j * 0.20,
                      z - length / 2, z + length / 2)
        flank(ivory, 10.24, 11.04, 8.47, 9.19, -4.46, 14.48)
        flank(petrol, 10.50, 11.13, 8.74, 8.88, -4.44, 14.50)

    span, rise = 11.13, 2.90
    radius = (span * span + rise * rise) / (2 * rise)
    xs = [-span + 2 * span * i / 20 for i in range(21)]
    curve = [(x, 9.23 + rise - radius + sqrt(radius * radius - x * x)) for x in xs]
    m.profile(roof, [(-span, 9.10), (span, 9.10)] + curve[::-1], -4.49, 14.58)
    for z in (-4.44, -1.32, 1.85, 5.02, 8.19, 11.36, 14.52):
        m.profile(flashing, [(x, y + 0.075) for x, y in curve] + curve[::-1], z, z + 0.10)

    # Rear screen wall and the small service entrance below its end flashing.
    block(apricot, -10.77, 10.77, 0.10, 8.66, 14.44, 14.61)
    for x in (-9.72, -4.46, 4.46, 9.72):
        block(ivory, x - 0.21, x + 0.21, 0.14, 8.87, 14.48, 14.78)
    block(shadow, -1.69, 1.69, 0.12, 2.91, 14.59, 14.65)
    for x in (-0.73, 0.73):
        block(petrol, x - 0.69, x + 0.69, 0.14, 2.64, 14.63, 14.71)
        block(brass, x - 0.44, x + 0.44, 1.09, 1.15, 14.69, 14.77)
    block(roof, -1.96, 1.96, 2.91, 3.11, 14.53, 15.36)
    for x in (-6.78, 6.78):
        block(shadow, x - 1.08, x + 1.08, 5.28, 6.42, 14.59, 14.66)
        for j in range(5):
            block(flashing, x - 1.00, x + 1.00, 5.39 + 0.20 * j,
                  5.46 + 0.20 * j, 14.65, 14.74)

    # Open, sheltered entrance. Behind the glazed doors are a counter and a pleated curtain.
    east_corner(stone, -11.48, 0.12, 0, 0.16)
    block(ivory, -11.48, -6.68, 0.15, 3.70, -12.32, -3.65)
    east_corner(ivory, 5.65, 0, 0.15, 3.70)
    for y0, y1, extra, mat in ((0.15, 0.67, 0.035, jade), (0.65, 0.72, 0.07, brass),
                              (2.92, 3.04, 0.075, coral), (3.22, 3.32, 0.10, ivory)):
        block(mat, -11.48 - extra, -6.68 + extra, y0, y1, -12.32 - extra, -3.66)
        east_corner(mat, 5.65, extra, y0, y1)
    east_corner(ivory, -11.48, 0, 3.59, 7.95)
    for y0, y1, extra, mat in ((5.22, 5.33, 0.07, apricot), (7.66, 7.78, 0.095, coral),
                              (7.92, 8.10, 0.19, milk), (8.10, 8.17, 0.115, petrol)):
        east_corner(mat, -11.48, extra, y0, y1)
    block(foyer, -6.70, 5.66, 0.15, 3.62, -4.66, -4.35)
    for i in range(11):
        x = 0.39 + 0.43 * i
        block(coral, x, x + 0.15, 0.19, 3.48, -4.84, -4.60)
    block(petrol, -5.86, -1.37, 0.16, 1.10, -6.54, -5.47)
    block(stone, -6.00, -1.23, 1.08, 1.23, -6.65, -5.37)
    for x in (-5.30, -3.76, -2.22):
        m.cyl(light, (x, 3.28, -5.82), 0.17, 0.17, 16)
        m.cyl(brass, (x, 3.49, -5.82), 0.035, 0.30, 8)

    door_z = -9.43

    def front_glass(x0, x1, y0, y1, z):
        m.quad(glass, (x0, y0, z), (x0, y1, z), (x1, y1, z), (x1, y0, z))

    mullions = [-6.65, -5.47, -4.35, -3.23, -2.07, -0.84, 0.38, 1.55, 2.67, 3.79, 4.73, 5.63]
    for i, (left, right) in enumerate(zip(mullions, mullions[1:])):
        front_glass(left + 0.035, right - 0.035, 0.37, 2.51, door_z)
        front_glass(left + 0.035, right - 0.035, 2.61, 3.40, door_z)
        block(petrol, left, right, 0.15, 0.37, door_z - 0.045, door_z + 0.05)
        if i in (1, 2, 7, 8):
            handle = right - 0.13 if i in (1, 7) else left + 0.13
            m.box(brass, (handle, 1.23, door_z - 0.115), (0.052, 0.55, 0.095))
    for x in mullions:
        m.box(brass, (x, 1.80, door_z), (0.07, 3.30, 0.115))
    block(petrol, -6.67, 5.64, 2.51, 2.61, door_z - 0.065, door_z + 0.065)
    block(brass, -6.67, 5.64, 3.40, 3.59, door_z - 0.09, door_z + 0.09)
    m.prism(stone, [(-6.66, -13.49), (5.66, -13.49), (5.66, -9.44), (-6.66, -9.44)],
            0.015, 0.17)
    for x in (-6.0, -4.30, 2.85, 4.53):
        m.beam(brass, (x, 0.179, -9.50), (x * 1.06, 0.179, -13.43), 0.055, 0.012)

    # The bowed corner uses thick green prism glass between glazed tile courses.
    cx, cz = 8.48, -9.20
    for i in range(8):
        a, b = -90 + i * 11.25, -90 + (i + 1) * 11.25
        pane = arc(cx, cz, 3.17, a + 0.48, b - 0.48, 3)
        pane += arc(cx, cz, 3.125, b - 0.48, a + 0.48, 3)
        for j in range(3):
            m.prism(block_glass, pane, 1.10 + 0.51 * j, 1.57 + 0.51 * j)
    for y0 in (1.02, 2.61):
        ring = arc(cx, cz, 3.235, -90, 0, 14) + arc(cx, cz, 3.125, 0, -90, 14)
        m.prism(brass, ring, y0, y0 + 0.07)

    # Stepped parapet, with a warm sun casting actual relief shadows over the west wing.
    crest = [(-10.52, 8.07), (9.31, 8.07), (9.31, 8.61), (7.94, 8.61),
             (7.94, 9.04), (6.54, 9.04), (6.54, 9.53), (-6.37, 9.53),
             (-6.37, 9.04), (-8.82, 9.04), (-8.82, 8.61), (-10.52, 8.61)]
    m.profile(apricot, crest, -11.98, -10.94)
    for x0, x1, height in ((-10.54, -8.80, 8.61), (-8.84, -6.35, 9.04),
                           (-6.39, 6.56, 9.53), (6.52, 7.96, 9.04), (7.92, 9.33, 8.61)):
        block(milk, x0, x1, height - 0.06, height + 0.065, -12.055, -10.88)
    block(ivory, -6.12, 6.32, 8.17, 9.60, -8.75, -4.02)
    block(roof, -6.26, 6.46, 9.59, 9.76, -8.86, -3.92)
    sun_x, sun_y = -5.20, 6.07
    for i in range(11):
        a = radians(9 + i * 16.2)
        u, v = cos(a), sin(a)
        lo, hi = 0.88, 1.52 if i % 2 == 0 else 1.35
        ray = [(sun_x + r * u - d * v, sun_y + r * v + d * u)
               for r, d in ((lo, -0.025), (hi, -0.063), (hi, 0.063), (lo, 0.025))]
        m.profile(brass, ray, -12.44, -12.30)
    half_sun = [(sun_x + 0.82 * cos(pi * i / 20), sun_y + 0.82 * sin(pi * i / 20))
                for i in range(21)]
    m.profile(coral, half_sun, -12.51, -12.31)
    for j, reach in enumerate((4.08, 3.42, 2.68)):
        block(brass, sun_x - reach, sun_x + reach, sun_y - 0.14 - j * 0.19,
              sun_y - 0.05 - j * 0.19, -12.46, -12.29)

    # Upright blade. Reeding steps back into the tower and can be seen in side profile.
    tx = 4.05
    block(apricot, tx - 1.29, tx + 1.29, 7.74, 17.60, -12.56, -8.06)
    for distance, height, back in ((1.38, 16.95, -8.28), (1.86, 15.46, -8.52),
                                   (2.34, 13.86, -8.76), (2.82, 12.26, -9.00)):
        for side in (-1, 1):
            x = tx + side * distance
            block(coral, x - 0.28, x + 0.28, 7.72, height, -12.59, back)
            block(ivory, x - 0.20, x + 0.20, 7.62, height + 0.16, -12.80, -12.47)
            block(milk, x - 0.09, x + 0.09, 7.56, height + 0.27, -12.96, -12.69)
    blade = street_edge(tx - 1.02, tx + 1.02, -14.34, -12.19, 0.20, 0.20)
    m.prism(coral, blade, 5.05, 17.70)
    block(oxblood, tx - 0.74, tx + 0.74, 6.78, 16.72, -14.405, -14.30)
    block(oxblood, tx + 1.005, tx + 1.07, 6.78, 16.72, -14.06, -12.54)
    for dx in (-0.82, 0.82):
        block(neon, tx + dx - 0.036, tx + dx + 0.036, 6.64, 16.88, -14.43, -14.32)
    for z in (-14.12, -12.46):
        block(neon, tx + 1.015, tx + 1.095, 6.65, 16.89, z - 0.036, z + 0.036)
    for i, letter in enumerate("SOLSTICE"):
        y = 16.00 - i * 1.20
        m.sign(letter, (tx, y, -14.43), 1.11, 1.02, color="#ffe5a7")
        m.sign(letter, (tx + 1.09, y, -13.30), 1.10, 1.02, yaw=-90, color="#ffe5a7")
    for x, height in ((tx - 0.63, 18.18), (tx, 18.76), (tx + 0.63, 18.18)):
        block(milk, x - 0.17, x + 0.17, 17.48, height, -13.93, -12.00)
        block(neon, x - 0.048, x + 0.048, 17.65, height + 0.05, -14.00, -13.90)
    disk(brass, tx, 6.06, 0.43, -14.43, 0.14)
    disk(neon, tx, 6.06, 0.30, -14.47, 0.07)

    # Island box office. The window wraps three sides and opens over a projecting brass shelf.
    kx = -0.49

    def booth(mat, w, front, back, radius, y0, y1):
        m.prism(mat, street_edge(kx - w, kx + w, front, back, radius, radius), y0, y1)

    booth(petrol, 0.91, -13.13, -11.18, 0.52, 0.17, 1.12)
    booth(jade, 0.96, -13.18, -11.13, 0.57, 0.24, 0.39)
    booth(brass, 1.06, -13.29, -11.08, 0.62, 1.07, 1.18)
    booth(oxblood, 0.78, -12.10, -11.24, 0.16, 1.18, 1.74)
    front_glass(kx - 0.69, kx + 0.69, 1.47, 2.39, -12.97)
    for side in (-1, 1):
        x = kx + side * 0.75
        for z in (-12.91, -11.39):
            m.box(brass, (x, 1.80, z), (0.065, 1.26, 0.065))
        m.quad(glass, (x, 1.18, -12.89), (x, 2.39, -12.89),
               (x, 2.39, -11.41), (x, 1.18, -11.41))
    booth(petrol, 0.98, -13.20, -11.10, 0.55, 2.38, 2.85)
    booth(brass, 1.03, -13.25, -11.05, 0.60, 2.80, 2.89)
    m.sign("TICKETS", (kx, 2.61, -13.225), 0.87, 0.25, color="#ffe1a3")

    # Cantilevered two-radius marquee, capped and lit on both the street and return.
    def canopy(mat, inset, y0, y1):
        outline = street_edge(-8.52 - inset, 12.31 + inset, -15.62 - inset, -7.52,
                              1.13 + inset, 2.77 + inset)
        m.prism(mat, outline, y0, y1)

    for mat, extra, y0, y1 in ((petrol, -0.14, 3.51, 3.64), (milk, 0.10, 3.64, 3.76),
                               (petrol, 0.0, 3.76, 4.97), (neon, 0.08, 3.79, 3.85),
                               (light, 0.018, 3.93, 4.68), (brass, 0.085, 4.68, 4.77),
                               (coral, 0.14, 4.77, 4.97), (neon, 0.20, 4.92, 4.99),
                               (milk, 0.07, 4.99, 5.14), (roof, -0.08, 5.14, 5.19)):
        canopy(mat, extra, y0, y1)
    m.sign("THE GLASS TIDE", (-0.18, 4.305, -15.66), 9.95, 0.57, color="#372e32")
    block(brass, 6.16, 6.23, 3.94, 4.65, -15.69, -15.61)
    m.sign("7  &  9", (7.86, 4.32, -15.66), 2.40, 0.44, color="#563237")
    m.sign("CINEMA", (12.36, 4.315, -10.11), 3.66, 0.51, yaw=-90, color="#372e32")
    for z, count, start in ((-15.06, 23, -7.24), (-13.80, 21, -6.55)):
        for i in range(count):
            m.cyl(light, (start + i * 0.72, 3.491, z), 0.090, 0.055, 10)
    for x, z in arc(9.54, -12.85, 2.23, -72, 0, 5):
        m.cyl(light, (x, 3.491, z), 0.09, 0.055, 10)

    # Two illustrated poster cases in the masonry at the box-office approach.
    for i, x in enumerate((-10.14, -8.11)):
        block(petrol, x - 0.72, x + 0.72, 0.72, 2.79, -12.445, -12.31)
        block(brass, x - 0.65, x + 0.65, 0.80, 2.73, -12.477, -12.43)
        block(paper_blue, x - 0.59, x + 0.59, 0.86, 2.66, -12.498, -12.47)
        disk(paper, x + (0.18 if i else -0.18), 2.16, 0.26, -12.519, 0.03)
        ridge = [(x - 0.565, 1.26), (x + 0.565, 1.26), (x + 0.565, 1.73),
                 (x + 0.27, 1.61), (x + 0.03, 1.89 + i * 0.10), (x - 0.32, 1.68),
                 (x - 0.565, 1.79)]
        m.profile(jade if i else coral, ridge, -12.527, -12.493)
        m.sign("GLASS TIDE" if i == 0 else "HIGH COAST", (x, 1.09, -12.539),
               1.02, 0.19, color="#ffe6b4")
