"""Northspan, a coastal crossing with a twin-blade portal and two stayed fans."""
from math import atan, cos, degrees, dist, hypot, sin, tau


TITLE = "Мост Northspan"
CATEGORY = "Инфраструктура"


def road_y(x):
    return 12.0 - 2.35 * (x / 80) ** 2


def plan(x):
    if x > 24:
        t = (x - 24) / 56
        return -8.2 * t * t, -16.4 * t / 56
    if x < -32:
        t = (-32 - x) / 48
        return 3.8 * t * t, -7.6 * t / 48
    return 0.0, 0.0


def road_ports():
    ports = []
    for x, outward in ((-80, -1), (80, 1)):
        z, slope = plan(x)
        length = hypot(1, slope)
        ports.append({"at": [x, road_y(x), z], "out": [outward / length, outward * slope / length],
                      "profile": "avenue"})
    return ports


def build(m):
    pier = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete")
    shell = m.mat("Warm limestone tower concrete", "#ede7cf", .76, finish="concrete")
    facet = m.mat("Tower chamfer", "#e0d9bf", .77, finish="concrete")
    fascia = m.mat("Pale precast edge", "#d9d5bd", .79, finish="concrete")
    steel = m.mat("Sea green box girder steel", "#548284", .53, .32)
    dark = m.mat("Petrol blue steel", "#284b52", .55, .28)
    metal = m.mat("Galvanized rail caps", "#a9bdb8", .43, .52)
    stay = m.mat("Ivory cable jackets", "#e5e9dd", .48, .12)
    socket = m.mat("Oxide red stay sockets", "#ac5942", .48, .32)
    asphalt = m.mat("Fine charcoal road aggregate", "#484e50", .91)
    walk = m.mat("Broom finished pedestrian concrete", "#c3b39a", .89, finish="concrete")
    white = m.mat("White road paint", "#e8e4d6", .74)
    yellow = m.mat("Ochre centre line", "#efbd58", .70)
    light = m.mat("Opal road lantern", "#fff4d2", .34, emission=.36)
    red = m.mat("Tower beacon glass", "#f67a52", .33, emission=.38)

    # Local station, offset across the deck, and elevation above road datum.
    stations = tuple(range(-80, 81, 4))

    def place(x, u, y, along=0.0):
        z, slope = plan(x)
        scale = hypot(1, slope)
        return x + (along - u * slope) / scale, y, z + (u + along * slope) / scale

    def deck(x, u, h):
        return place(x, u, road_y(x) + h)

    def block(material, x, u, h, sizes):
        m.box(material, deck(x, u, h), sizes, -degrees(atan(plan(x)[1])))

    def loft(material, rings, sides=None):
        # A first ring wound toward the starting end gives each side an outer normal.
        n = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                m.quad(sides[i] if sides else material, a[i], b[i], b[j], a[j])
        for ring in (rings[0], list(reversed(rings[-1]))):
            centre = tuple(sum(axis) / n for axis in zip(*ring))
            for i in range(n):
                m.tri(material, centre, ring[i - 1], ring[i])

    def section(material, outline, sides=None):
        loft(material, [[deck(x, u, h) for u, h in outline] for x in stations], sides)

    def ribbon(material, u, width, lo, hi, height):
        positions = [lo, *(x for x in stations if lo < x < hi), hi]
        for a, b in zip(positions, positions[1:]):
            m.quad(material, deck(a, u - width / 2, height), deck(a, u + width / 2, height),
                   deck(b, u + width / 2, height), deck(b, u - width / 2, height))

    def shaft(material, x, levels, sides=None):
        rings = []
        for along, u, y, width, depth in levels:
            w, d = width / 2, depth / 2
            bevel = min(w, d) * .32
            outline = [(-w + bevel, -d), (w - bevel, -d), (w, -d + bevel), (w, d - bevel),
                       (w - bevel, d), (-w + bevel, d), (-w, d - bevel), (-w, -d + bevel)]
            rings.append([place(x, u + v, y, along + s) for s, v in outline])
        loft(material, rings, sides)

    # A thin concrete cantilever caps the haunched steel box. Both ends are closed.
    section(steel, [(-5.4, -2.20), (5.4, -2.20), (8.80, -1.32), (10.72, -.60),
                    (10.72, -.39), (-10.72, -.39), (-10.72, -.60), (-8.80, -1.32)],
            [dark, steel, steel, dark, steel, dark, steel, steel])
    section(fascia, [(-10.85, -.59), (10.85, -.59), (11.00, -.42), (11.00, -.08),
                     (10.92, -.03), (-10.92, -.03), (-11.00, -.08), (-11.00, -.42)])
    section(asphalt, [(-7.23, -.05), (7.23, -.05), (7.23, 0), (0, .055), (-7.23, 0)])

    for side in (-1, 1):
        def offset_section(material, low, high, bottom, top):
            a, b = sorted((side * low, side * high))
            section(material, [(a, bottom), (b, bottom), (b, top), (a, top)])

        offset_section(walk, 7.19, 10.77, -.045, .15)
        rail_u = side * 10.31
        offset_section(fascia, 10.14, 10.49, .14, .52)
        barrier_u = side * 7.38
        section(fascia, [(barrier_u + v, h) for v, h in
                         [(-.32, -.035), (.32, -.035), (.32, .22), (.16, .60),
                          (.12, .98), (-.12, .98), (-.16, .60), (-.32, .22)]])
        for level, size in ((.67, .065), (.85, .065), (1.03, .065), (1.24, .12)):
            offset_section(metal if level == 1.24 else steel, 10.31 - size / 2,
                           10.31 + size / 2, level - size / 2, level + size / 2)
        for x in range(-80, 81, 2):
            block(dark, x, rail_u, .86, (.10, .82, .13))

        for u, material in ((side * .14, yellow), (side * 6.87, white)):
            ribbon(material, u, .15, -80, 80, .018 + .055 * (1 - abs(u) / 7.23))
        for x in range(-78, 80, 8):
            ribbon(white, side * 3.54, .16, x, min(x + 3.0, 80), .047)

        for x in (-72, -44, -17, 15, 44, 72):
            # The lanterns cantilever inboard from the crash barriers.
            m.beam(dark, deck(x, barrier_u, .96), deck(x, barrier_u, 5.84), .15)
            m.beam(metal, deck(x, barrier_u, 5.78), deck(x, barrier_u - side * .56, 6.31), .13)
            m.beam(metal, deck(x, barrier_u - side * .52, 6.30),
                   deck(x, barrier_u - side * 1.68, 6.39), .12)
            block(dark, x, barrier_u - side * 1.68, 6.36, (.38, .14, .72))
            block(light, x, barrier_u - side * 1.72, 6.28, (.29, .045, .53))

    # River piers pick up the box at two discrete bearings. End seats are broader.
    for x in (-78, -65, 55, 78):
        y = road_y(x)
        if abs(x) == 78:
            shaft(pier, x, [(0, 0, 0, 3.95, 17.4), (0, 0, .64, 3.95, 17.4),
                            (0, 0, y - 3.34, 2.85, 15.4)])
        else:
            shaft(pier, x, [(0, 0, 0, 5.5, 6.1), (0, 0, .75, 5.5, 6.1),
                            (0, 0, 1.18, 4.65, 5.25)])
            for side in (-1, 1):
                shaft(pier, x, [(0, side * 1.30, 1.16, 3.90, 2.85),
                                (0, side * 2.00, 3.35, 3.15, 2.20),
                                (0, side * 4.17, y - 3.30, 2.55, 2.10)])
        shaft(fascia, x, [(0, 0, y - 3.45, 2.88, 11.55),
                          (0, 0, y - 3.00, 3.40, 13.35), (0, 0, y - 2.48, 3.40, 13.35)])
        for side in (-1, 1):
            block(dark, x, side * 4.34, -2.33, (2.14, .33, 1.42))

    # The portal splays across the full deck and rakes gently toward the long span.
    def blade(y):
        return -11.35 + .128 * y, 14.72 - .184 * y, 3.81 - .028 * y, 2.78 - .022 * y

    tower_x = blade(road_y(-10))[0]
    for side in (-1, 1):
        shaft(pier, -11.2, [(0, side * 14.45, 0, 6.5, 5.20), (0, side * 14.45, .60, 6.5, 5.20),
                            (0, side * 14.45, 1.80, 5.50, 4.35)])
        levels = []
        for y in (1.65, 12, 32, 45, 49.5, 50.7):
            x, u, width, depth = blade(y)
            levels.append((x, side * u, y, width, depth))
        shaft(shell, 0, levels, [shell, facet, shell, facet, shell, facet, shell, facet])
        x, u, _, _ = blade(50.7)
        m.cyl(dark, place(x, side * u, 50.83), .25, .26, 12)
        m.cyl(red, place(x, side * u, 51.08), .16, .26, 12, .115)

    m.beam(pier, deck(tower_x, -12.64, -3.09), deck(tower_x, 12.64, -3.09), 3.30, 1.26)
    for u in (-4.2, 4.2):
        block(dark, tower_x, u, -2.33, (2.25, .34, 1.46))

    # Shallow haunches open a framed view beneath the high transverse tie.
    ux = blade(41.8)[0]
    rings = []
    for u, bottom, top, half_width in [(-7.25, 39.55, 42.96, 1.20), (-5.35, 39.88, 42.70, 1.11),
                                        (-3.35, 40.64, 42.55, .98), (3.35, 40.64, 42.55, .98),
                                        (5.35, 39.88, 42.70, 1.11), (7.25, 39.55, 42.96, 1.20)]:
        rings.append([(ux - half_width, bottom, u), (ux - half_width, top, u),
                      (ux + half_width, top, u), (ux + half_width, bottom, u)])
    loft(shell, rings)
    m.box(dark, (ux + .985, 41.60, 0), (.073, .93, 6.35))
    m.sign("NORTHSPAN", (ux + 1.034, 41.60, 0), 5.80, .64, -90, "#f5ead1")

    def tube(material, a, b, radius):
        length = dist(a, b)
        dx, dy, dz = ((t - s) / length for s, t in zip(a, b))
        horizontal = hypot(dx, dz)
        ux, uz = (-dz / horizontal, dx / horizontal)
        v = (-uz * dy, uz * dx - ux * dz, ux * dy)
        rings = []
        for x, y, z in (a, b):
            ring = []
            for i in range(8):
                co, si = radius * cos(i * tau / 8), radius * sin(i * tau / 8)
                ring.append((x + co * ux + si * v[0], y + si * v[1], z + co * uz + si * v[2]))
            rings.append(ring)
        loft(material, rings)

    def towards(a, b, metres):
        k = metres / dist(a, b)
        return tuple(v + (w - v) * k for v, w in zip(a, b))

    for direction, distances in ((-1, (11, 19.5, 28, 36.5, 45, 53.5)), (1, (12, 22, 32, 42, 52, 62))):
        for index, distance in enumerate(distances):
            x = tower_x + direction * distance
            high = 33.65 + 2.64 * index
            axe, spread, width, _ = blade(high)
            for side in (-1, 1):
                u = side * 10.86
                base = deck(x, u, .50)
                head = (axe + direction * (width * .5 - .045), high, side * spread)
                shaft(steel, x, [(0, u, road_y(x) - .53, 1.85, .78),
                                 (0, u, road_y(x) + .15, 1.60, .75),
                                 (0, u, road_y(x) + .56, 1.03, .58)])
                tube(stay, base, head, .146)
                tube(socket, base, towards(base, head, 1.47), .229)
                tube(metal, towards(base, head, 1.36), towards(base, head, 1.64), .242)
                tube(dark, head, towards(head, base, .82), .220)
