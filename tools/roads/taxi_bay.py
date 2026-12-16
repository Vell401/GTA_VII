"""Northspan two-car taxi rank on the +Z side of a local street."""
from math import ceil, floor

from roads import sections
from roads.paths import light_route
from roads.profile import BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT, RoadProfile, materials


LENGTH = 36
START = 11
END = LENGTH - START
DEPTH = 2.80
KERB = STREET.half_road + DEPTH
CENTRE = STREET.half_road + DEPTH / 2


class TaxiBay(sections.Road):
    def profile_at(self, s):
        extra = DEPTH * sections.ease((min(s, self.length - s) - 2) / (START - 2))
        return RoadProfile(STREET.half_road + extra, STREET.half_walk + extra, STREET.edge_line)

    def stations(self, a, b):
        return [a, *(i / 2 for i in range(floor(a * 2) + 1, ceil(b * 2))), b]


RIGHT = TaxiBay(STREET, LENGTH)
LEFT = sections.Road(STREET, LENGTH)


def pavement(m, p):
    # One asymmetric crown. The opposite gutter and all its joints stay straight.
    def asphalt(s):
        w = RIGHT.profile_at(s).half_road
        return [(-STREET.half_road, BASE), (w, BASE), (w, 0), (0, .055), (-STREET.half_road, 0)]

    sections.sweep(m, RIGHT, p["asphalt"], asphalt)
    for side, road in ((-1, LEFT), (1, RIGHT)):
        def curb(s):
            w = road.profile_at(s).half_road
            return [(w, BASE), (w + CURB_WIDTH, BASE), (w + CURB_WIDTH, WALK_HEIGHT),
                    (w + CURB_BEVEL, WALK_HEIGHT), (w, CURB_FACE)]

        def walk(s):
            profile = road.profile_at(s)
            a, b = profile.half_road + CURB_WIDTH, profile.half_walk
            return [(a, BASE), (b, BASE), (b, WALK_HEIGHT), (a, WALK_HEIGHT)]

        sections.sweep(m, road, p["curb"], curb, side)
        sections.sweep(m, road, p["walk"], walk, side)
        sections.paving_joints(m, road, p, side)
        sections.stripe(m, road, p["yellow"], 0, LENGTH, lambda s: side * .14, .15)
        for x in (START + .85, END - .85):
            sections.grate(m, road, p, x, side)
    sections.utility_cover(m, LEFT, p, 8, -1.84)


def stencil(m, p):
    # Read along +X from the approach. Project each stroke onto the crossfall.
    def glyph(offset, outline):
        centre = (START + LENGTH / 2) / 2
        sections.road_patch(m, RIGHT, p["white"],
                            [(centre + 2.74 * (v - .5), CENTRE + offset + u) for u, v in outline], .016)

    glyph(-1.16, [(0, 1), (.54, 1), (.54, .88), (.34, .88), (.34, 0),
                  (.20, 0), (.20, .88), (0, .88)])
    glyph(-.53, [(0, 0), (.19, 1), (.37, 1), (.56, 0), (.42, 0),
                 (.28, .81), (.14, 0)])
    glyph(-.53, [(.182, .243), (.378, .243), (.35, .405), (.21, .405)])
    glyph(.12, [(0, 0), (.18, .5), (0, 1), (.16, 1), (.27, .66), (.38, 1),
                (.54, 1), (.36, .5), (.54, 0), (.38, 0), (.27, .34), (.16, 0)])
    glyph(.76, [(0, 1), (.40, 1), (.40, .90), (.27, .90), (.27, .10), (.40, .10),
                (.40, 0), (0, 0), (0, .10), (.13, .10), (.13, .90), (0, .90)])


def markings(m, p):
    sections.stripe(m, LEFT, p["white"], 0, LENGTH, lambda s: -STREET.edge_line, .15)
    for a, b in [(0, 4), (LENGTH - 4, LENGTH)] + [(x, x + 1) for x in range(5, LENGTH - 4, 2)]:
        sections.stripe(m, RIGHT, p["white"], a, b, lambda s: STREET.edge_line, .15)
    for x in (START, LENGTH / 2, END):
        sections.band(m, RIGHT, p["white"], x - .065, x + .065,
                      lambda s: (STREET.half_road, KERB - .30), lambda s, u: RIGHT.surface_y(s, u) + .016)
    stencil(m, p)

    # Wrap the boarding edge, including its chamfer, between precast joints.
    def edge(x):
        return [(x, h, KERB + u) for u, h in (
            (-.005, .012), (-.005, CURB_FACE), (CURB_BEVEL, WALK_HEIGHT + .005),
            (CURB_WIDTH - .025, WALK_HEIGHT + .005))]

    for x in range(START, END, 2):
        a, b = edge(x + .018), edge(x + 1.982)
        for i in range(3):
            m.quad(p["yellow"], a[i], a[i + 1], b[i + 1], b[i])


def rank_sign(m, p):
    x, z = END - .42, KERB + .58
    dark, metal = p["drain"], p["metal"]
    amber = m.mat("Taxi rank amber enamel", "#ffc24c", .39, emission=.09)
    m.box(metal, (x, WALK_HEIGHT + .018, z), (.30, .036, .30))
    for dx in (-.115, .115):
        for dz in (-.115, .115):
            m.cyl(dark, (x + dx, WALK_HEIGHT + .047, z + dz), .017, .022, 6)
    m.cyl(dark, (x, WALK_HEIGHT + .16, z), .115, .25, 16, .075)
    m.cyl(metal, (x, WALK_HEIGHT + 1.21, z), .057, 2.02, 16, .043)
    for y in (.29, 1.49, 1.59, 2.12):
        m.cyl(amber, (x, WALK_HEIGHT + y, z), .063, .052, 16)

    # A two-sided enamel blade with a checker band and clipped shoulders.
    y = WALK_HEIGHT + 2.42
    for mat, w, h, d in ((dark, .44, .265, .065), (metal, .419, .244, .069),
                         (amber, .404, .229, .073)):
        outline = [(-w + .045, -h), (w - .045, -h), (w, .045 - h), (w, h - .085),
                   (w - .085, h), (.085 - w, h), (-w, h - .085), (-w, .045 - h)]
        m.profile(mat, [(x + u, y + v) for u, v in outline], z - d, z + d)
    for side in (-1, 1):
        m.sign("TAXI", (x, y + .048, z + side * .079), .65, .225, 0 if side < 0 else 180, "#183639")
        for i in range(14):
            m.box(dark, (x + (i - 6.5) * .05, y - .151 + (i % 2) * .05, z + side * .074),
                  (.05, .05, .004))


def build(m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    pavement(m, p)
    markings(m, p)
    rank_sign(m, p)


def designs():
    x = (LENGTH / 2 + END) / 2
    fittings = [
        {"id": "sunline_taxi", "at": [x, round(RIGHT.surface_y(x, CENTRE), 6), CENTRE], "yaw": -90},
        {"id": "palisade_bench", "at": [LENGTH / 2 - .7, WALK_HEIGHT, STREET.half_walk + DEPTH - .52], "yaw": 0},
    ]
    route = light_route(LEFT, "road", STREET.half_walk, side=-1)
    return {"street_taxi_bay": ("Карман такси", "Прямые", LEFT.ports(), build,
                                {"routes": [route], "fittings": fittings})}
