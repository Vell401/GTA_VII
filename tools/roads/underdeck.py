"""Northspan double-deck block with a parking court and a pump house."""
from math import cos, sin, tau

from architecture.geometry import polygon
from roads import interchanges, sections
from roads.alley import ALLEY
from roads.paths import Alignment, light_route
from roads.profile import BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT


SPAN = Alignment(STREET, 64, origin=(0, interchanges.HEIGHT, 0))
LANE = Alignment(ALLEY, SPAN.length, origin=(0, 0, 4))
EDGE = LANE.origin[2] - ALLEY.half_road
PIERS = (4, 36, 60)
BAYS = tuple(9.5 + 3 * i for i in range(8))
FENCE = 2.88  # Bayline post pitch


def ground(m, p):
    w, seam = ALLEY.half_road, ALLEY.half_road + CURB_WIDTH
    sections.sweep(m, LANE, p["asphalt"], lambda s: [
        (-w, BASE), (w, BASE), (w, 0), (0, LANE.surface_y(s, 0)), (-w, 0)])

    def kerb(s):
        return [(w, BASE), (seam, BASE), (seam, WALK_HEIGHT),
                (w + CURB_BEVEL, WALK_HEIGHT), (w, CURB_FACE)]

    # Keep both sockets at the alley profile. The outer footway fans out
    # opposite the parking aisle and continues past the pump house.
    def width(s):
        return ALLEY.half_walk + 1.0 * sections.ease(min(s, LANE.length - s) / 4)

    def footway(s):
        return [(seam, BASE), (width(s), BASE), (width(s), WALK_HEIGHT), (seam, WALK_HEIGHT)]

    sections.sweep(m, LANE, p["curb"], kerb)
    sections.sweep(m, LANE, p["walk"], footway)
    for x in range(1, LANE.length, 2):
        sections.band(m, LANE, p["joint"], x - .012, x + .012,
                      lambda s: (seam, width(s)), lambda s, u: WALK_HEIGHT + .003)
    for x in (9, 41):
        sections.grate(m, LANE, p, x, 1)
    for x in (6, 34, 58):
        sections.utility_cover(m, LANE, p, x, -.85)

    # The entire throat between the two pier islands is flush with the
    # asphalt edge. No raised sidewalk or hidden kerb across the stalls.
    for start, end in ((0, 6), (34, 64)):
        sections.sweep(m, LANE, p["curb"], kerb, -1, start, end)
        m.box(p["walk"], ((start + end) / 2, (WALK_HEIGHT + BASE) / 2, 1.16),
              (end - start, WALK_HEIGHT - BASE, .32))
    for a, b in ((2, 6), (34, 62)):
        m.box(p["walk"], ((a + b) / 2, (WALK_HEIGHT + BASE) / 2, -2.55),
              (b - a, WALK_HEIGHT - BASE, 7.1))
        for x in range(a + 1, b, 2):
            m.box(p["joint"], (x, WALK_HEIGHT, -2.39), (.02, .006, 7.42))
    m.box(p["walk"], (20, (WALK_HEIGHT + BASE) / 2, -5.55), (28, WALK_HEIGHT - BASE, 1.1))
    m.box(p["asphalt"], (20, BASE / 2, (EDGE - 5) / 2), (28, -BASE, EDGE + 5))


def parking(m, p):
    for i in range(len(BAYS) + 1):
        x = BAYS[0] - 1.5 + 3 * i
        m.box(p["white"], (x, .001, -1.95), (.098, .007, 5.64))
        m.box(p["white"], (x, .001, .92), (.74, .007, .10))
    for x in BAYS:
        # A low stop with sloping shoulders and reflective end panels.
        m.profile(p["curb"], [(x - .89, 0), (x + .89, 0), (x + .81, .14),
                              (x - .81, .14)], -4.18, -3.96)
        for side in (-1, 1):
            m.box(p["yellow"], (x + side * .59, .08, -3.96), (.34, .075, .008))
    for x in (6.2, 32.2):
        for i in range(6):
            z = -4.74 + .92 * i
            m.quad(p["yellow"], (x, .005, z), (x, .005, z + .14),
                   (x + 1.6, .005, z + .88), (x + 1.6, .005, z + .74))


def fittings():
    items = [{"id": name, "at": [BAYS[bay], 0, z], "yaw": angle}
             for name, bay, z, angle in (("pacifica_wagon", 0, -2.13, 0),
                                         ("alta_rally", 2, -2.39, 179),
                                         ("headland_crossover", 7, -2.23, -2))]
    for start, count in ((11 - 2 * FENCE, 2), (29, 2), (36.48, 8)):
        for i in range(count):
            items.append({"id": "bayline_chainlink_fence",
                          "at": [round(start + FENCE * (i + .5), 3), WALK_HEIGHT, -5.58], "yaw": 0})
    return items


def mural(m, p):
    """Signed TIDE piece in flat paint layers, facing the alley (+Z)."""
    m.box(p["pier"], (20, 2.24, -5.58), (18, 4.18, .32))
    m.box(p["curb"], (20, 4.39, -5.58), (18.16, .12, .46))
    m.box(p["steel"], (20, .31, -5.406), (18, .32, .055))
    for x in range(11, 30, 3):
        m.box(p["pier"], (x, 2.22, -5.81), (.32, 4.14, .26))

    ink = m.mat("Tide ink", "#182744", .88, finish="concrete")
    surf = m.mat("Tide seafoam", "#4fe6cd", .81, finish="concrete")
    orange = m.mat("Tide tangerine", "#ff674c", .86, finish="concrete")
    sun = p["yellow"]
    foam = p["white"]

    def paint(mat, layer, shape):
        ring, faces = polygon(shape)
        vertices = [(11 + x, y, -5.415 + layer * .003) for x, y in ring]
        for a, b, c in faces:
            m.tri(mat, vertices[a], vertices[b], vertices[c])

    def dot(mat, layer, x, y, radius, count=12):
        paint(mat, layer, [(x + radius * cos(tau * i / count), y + radius * sin(tau * i / count))
                           for i in range(count)])

    dot(orange, 0, 14.54, 2.57, 1.52, 48)
    dot(sun, 1, 14.54, 2.57, 1.29, 48)
    for i in range(3):
        y = 2.14 + i * .29
        paint(orange, 2, [(13, y), (16.15, y), (17.1 - i * .34, y + .09), (13.5, y + .11)])

    # A breaking left-hander sweeps into the underline and throws droplets
    # up past the first letter. The narrow tails hang below the baseline.
    paint(ink, 3, [(.12, .69), (1.09, 1.49), (1.82, 2.93), (2.66, 3.72), (3.68, 4.06),
                   (4.72, 3.98), (5.62, 3.52), (5.78, 2.86), (5.11, 3.18), (4.36, 3.17),
                   (3.96, 2.76), (4.04, 2.24), (4.79, 1.89), (6.2, 1.76), (13, 1.77),
                   (17.8, 2.13), (15.64, 1.44), (16.96, 1.41), (13.5, .61), (14.2, .96),
                   (6.6, .69), (7.07, 1.03), (1.35, .59), (1.97, .98)])
    paint(surf, 4, [(.98, 1.12), (1.72, 1.98), (2.33, 3.07), (3.05, 3.55),
                    (3.97, 3.79), (4.77, 3.62), (3.94, 3.48), (3.44, 2.98),
                    (3.36, 2.41), (3.86, 1.88), (5.08, 1.46), (10.02, 1.21),
                    (3.41, 1.25), (2.24, .93), (2.85, 1.55)])
    paint(foam, 5, [(1.74, 2.22), (2.47, 3.32), (3.1, 3.72), (3.92, 3.86),
                    (3.2, 3.57), (2.31, 2.67), (2.49, 3.04)])
    paint(surf, 5, [(8.7, 1), (16.83, 1.82), (14.62, 1.22), (15.14, 1.48)])
    for x, y, r in ((.93, 2.67, .12), (1.49, 3.49, .19), (1.91, 3.85, .075),
                    (3.92, 2.07, .12), (16.21, 3.48, .16), (16.79, 3.7, .07)):
        dot(ink, 6, x, y, r)
        dot(surf, 7, x - r * .19, y + r * .18, r * .65)
    for x, y, h in ((4.53, 1.18, .58), (4.69, 1.15, .31), (10.34, 1.16, .48),
                    (10.52, 1.15, .63), (15.31, 1.48, .68)):
        paint(ink, 6, [(x - .034, y), (x, y - h), (x + .027, y)])
        dot(ink, 7, x, y - h, .028)

    # Custom italic block lettering with a coral extrusion and a navy keyline.
    letters = [
        (4.9, [(0, 2), (2.48, 2.13), (2.39, 1.52), (1.6, 1.45), (1.53, .13),
               (.57, -.09), (.85, 1.49), (-.21, 1.39)]),
        (7.46, [(.14, 1.87), (1.16, 2.07), (.88, -.04), (-.04, .07)]),
        (8.85, [(0, 2.03), (1.88, 2.02), (2.47, 1.5), (2.35, .47),
                (1.78, .02), (-.14, -.05)]),
        (11.52, [(0, 1.99), (2.56, 2.17), (2.21, 1.49), (.88, 1.42), (.87, 1.23),
                 (2.08, 1.29), (1.93, .86), (.81, .77), (.76, .53), (2.49, .71),
                 (2.16, .07), (-.12, -.04)]),
    ]
    for layer, mat, dx, dy, scale in ((8, orange, -.2, -.26, 1.11),
                                      (9, ink, -.09, -.12, 1.09), (10, foam, 0, 0, 1)):
        for left, glyph in letters:
            paint(mat, layer, [(left + dx + scale * (x + .32 * y), 1.35 + dy + scale * y)
                               for x, y in glyph])
    paint(ink, 11, [(9.81, 1.9), (10.11, 2.8), (10.78, 2.66), (10.45, 2.08)])
    paint(surf, 12, [(9.87, 2.03), (10.06, 2.51), (10.46, 2.42)])
    for x in (6.52, 8.29, 11.98):
        paint(surf, 11, [(x - .24, 1.62), (x + .06, 2.94), (x + .02, 1.77)])


def pump_house(m, p):
    # Concrete enclosure set back from the kerb, with a continuous service walk.
    m.box(p["pier"], (47, 1.85, -2.52), (14, 3.40, 4))
    m.box(p["steel"], (47, .32, -2.52), (14.12, .34, 4.12))
    m.box(p["curb"], (47, 3.64, -2.52), (14.46, .18, 4.46))
    m.box(p["drain"], (47, 3.76, -2.52), (14.50, .09, 4.50))
    for x in (40.13, 43.03, 46, 48.97, 53.87):
        m.box(p["curb"], (x, 1.99, -.47), (.18, 3, .15))

    m.box(p["slot"], (41.55, 1.34, -.45), (1.39, 2.38, .16))
    m.box(p["drain"], (41.55, 1.32, -.35), (1.23, 2.30, .065))
    m.box(p["metal"], (41.55, .35, -.31), (1.19, .29, .025))
    for y in (.49, 1.35, 2.17):
        m.cyl(p["iron"], (40.916, y, -.29), .027, .15, 8)
    m.box(p["iron"], (42, 1.22, -.29), (.096, .34, .05))
    m.box(p["metal"], (41.92, 1.27, -.23), (.23, .037, .12))
    m.sign("PUMP 04", (41.55, 1.91, -.312), .86, .17, 180)
    m.box(p["drain"], (41.55, 2.93, -.16), (2, .095, .88))
    for x in (40.71, 42.39):
        m.beam(p["iron"], (x, 2.86, .19), (x, 3.35, -.49), .038)

    for x in (44.52, 47.48):
        m.box(p["slot"], (x, 1.92, -.48), (2.36, 2.04, .11))
        for side in (-1, 1):
            m.box(p["metal"], (x + side * 1.17, 1.92, -.383), (.074, 2.10, .17))
            m.box(p["metal"], (x, 1.92 + side, -.383), (2.31, .068, .17))
        m.box(p["iron"], (x, 1.92, -.38), (.06, 2, .11))
        for i in range(13):
            y = 1.1 + i * .145
            m._block(p["drain"], (x, y, -.37), (2.28, .042, .18),
                     ((1, 0, 0), (0, .8, .6), (0, -.6, .8)))
        m.box(p["curb"], (x, .85, -.39), (2.52, .11, .33))

    # Two risers, flanges, support saddles and the metering cabinet.
    for x, y, color in ((49.72, 3.18, p["oxide"]), (50.18, 2.8, p["drain"])):
        m.cyl(color, (x, (y + .15) / 2, -.21), .109, y - .15, 14)
        m.box(color, ((x + 53.39) / 2, y, -.21), (53.61 - x, .215, .215))
        m.box(color, (53.39, y, -.39), (.215, .215, .47))
        for h in (.48, .57, 1.92, y - .24):
            m.cyl(p["iron"], (x, h, -.21), .14, .065, 12)
        for h in (.84, 2.33):
            m.box(p["iron"], (x, h, -.36), (.29, .068, .34))
        for u in (50.84, 52.75):
            m.box(p["metal"], (u, y, -.3), (.063, .26, .46))
    m.box(p["iron"], (52, 1.54, -.37), (1.65, 1.71, .35))
    for x in (51.6, 52.4):
        m.box(p["metal"], (x, 1.54, -.18), (.773, 1.64, .045))
        m.box(p["slot"], (x, 1.98, -.149), (.43, .23, .025))
        m.box(p["yellow"], (x, 1.36, -.149), (.32, .12, .025))
        m.cyl(p["iron"], (x, .44, -.32), .064, .58, 10)
        for i in range(4):
            m.box(p["drain"], (x, .89 + .074 * i, -.148), (.46, .028, .016))

    for x in (39.65, 43.04, 49.03, 51.07, 53.87):
        m.cyl(p["metal"], (x, .62, .68), .097, .94, 12)
        m.cyl(p["yellow"], (x, .71, .68), .102, .73, 12)
        m.cyl(p["iron"], (x, .92, .68), .106, .11, 12)


def lamps():
    # Lens centres, suspension heights and unit beam vectors in tile space.
    for x in range(2, 64, 10):
        yield (x, 6.62, 3.84), 7.01, (0, -1, 0)
    for x in (14, 23, 30):
        yield (x, 6.37, -1.6), SPAN.origin[1] + interchanges.SOFFIT, (0, -.8, -.6)
    yield (41.55, 2.76, -.1), 2.89, (0, -.96, .28)


def build(m):
    p = interchanges.palette(m)
    p["oxide"] = m.mat("Pump house oxide enamel", "#c05f39", .42, .20)
    lens = m.mat("Northspan warm strip lens", "#ffe4ae", .32, emission=.95)
    interchanges.elevated_run(m, p, SPAN, PIERS, -.16)
    for x in PIERS:
        interchanges.expansion_joint(m, p, SPAN, x)
        m.box(p["drain"], (x, 2.93, 1.036), (1.12, .86, .05))
        m.sign("P" if x < 36 else "04", (x, 2.94, 1.065), .86, .59, 180)
        m.box(p["yellow"], (x, 2.4, 1.027), (1.24, .093, .018))
    ground(m, p)
    parking(m, p)
    mural(m, p)
    pump_house(m, p)
    for (x, y, z), mount, beam in lamps():
        for dx in (-.41, .41):
            m.beam(p["iron"], (x + dx, mount, z), (x + dx, y + .06, z), .048)
        m.box(p["drain"], (x, y + .065, z), (1.14, .1, .34))
        m.box(lens, (x, y, z), (1.02, .05, .25))


def designs():
    ports = [road.port_at(end, kind) for road, kind in ((LANE, "alley"), (SPAN, "street"))
             for end in (False, True)]
    lower = light_route(LANE, "tunnel", ALLEY.half_walk)
    lower["ceiling"] = interchanges.HEIGHT + interchanges.SOFFIT
    lights = [{"at": [x, round(y - .04, 3), z], "beam": list(beam)}
              for (x, y, z), _, beam in lamps()]
    routes = [lower, light_route(SPAN, "viaduct", STREET.half_walk)]
    return {"viaduct_yard": ("Под эстакадой · парковка и техпомещения", "Эстакады и развязки",
                              ports, build, {"routes": routes, "lights": lights, "fittings": fittings()})}
