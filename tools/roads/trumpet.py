"""Northspan trumpet. All four slip roads are parameterised uphill, west/east to south."""
from dataclasses import dataclass
from itertools import pairwise
from math import atan2, ceil, degrees, pi

from roads import interchanges, sections
from roads.junctions import face
from roads.paths import Alignment, light_route
from roads.profile import AVENUE, BASE, STREET, RoadProfile, crown


HEIGHT = interchanges.HEIGHT
END = 176
SPLIT = 112
FLARE = 48
LANE = 2.2                    # Half of a one-way slip lane.
DECK = 5.0                    # Half of its complete deck, including the shoulder.
SLIP = RoadProfile(LANE, DECK, LANE - .35)
OFFSET = STREET.half_walk + DECK
LOOP = 32
CX, CZ = -DECK - LOOP, -OFFSET - LOOP


@dataclass(frozen=True)
class Run(Alignment):
    """The two reverse curves on the outer left turn share a single vertical profile."""
    grade: Alignment | None = None
    station: float = 0

    def level(self, s):
        return self.grade.level(s + self.station) if self.grade else 0

    def surface_y(self, s, u):
        return 0 if self.grade else super().surface_y(s, u)

    def stations(self, a, b):
        step = min(3.6, self.length * 4 / abs(self.angle)) if self.angle else 4
        n = max(1, ceil((b - a) / step))
        return [a + i * (b - a) / n for i in range(n + 1)]


WEST = Run(AVENUE, END - SPLIT, origin=(-END, 0, 0))
EAST = Run(AVENUE, END - CX, origin=(END, 0, 0), bearing=180)
SOUTH = Run(AVENUE, END - SPLIT, origin=(0, HEIGHT, END), bearing=-90)
BRIDGE = Run(STREET, SPLIT - CZ, origin=(0, HEIGHT, SPLIT), bearing=-90)
MAIN = Run(STREET, 2 * SPLIT, origin=(-SPLIT, 0, 0))


def bends():
    """Concentric inner and outer arcs meet the north end of the bridge.

    The centre of the reverse curve at the west leg is one radius north of
    its tangent point. External tangency to the outer arc fixes that radius.
    """
    radius = SPLIT - OFFSET
    direct = Alignment(STREET, pi * radius / 2, rise=HEIGHT)
    loop = Alignment(STREET, 1.5 * pi * LOOP, rise=HEIGHT)
    outer = LOOP + 2 * DECK
    dx = SPLIT + CX
    reverse = (dx * dx + LOOP * LOOP - outer * outer) / (2 * (LOOP + outer))
    turn = atan2(dx, reverse - LOOP)
    start = turn * reverse
    finish = (pi / 2 + turn) * outer
    grade = Alignment(STREET, start + finish, rise=HEIGHT)
    arc = Run(SLIP, start, -degrees(turn), origin=(-SPLIT, 0, -OFFSET), grade=grade)
    x, _, z = arc.point(start, 0, 0)
    return (
        Run(SLIP, direct.length, 90, origin=(-SPLIT, 0, OFFSET), grade=direct),
        Run(SLIP, direct.length, -90, origin=(SPLIT, 0, OFFSET), bearing=180, grade=direct),
        Run(SLIP, loop.length, 270, origin=(CX, 0, -OFFSET), bearing=180, grade=loop),
        arc, Run(SLIP, finish, 90 + degrees(turn), origin=(x, 0, z),
                 bearing=-degrees(turn), grade=grade, station=start),
    )


RAMPS = bends()


def strip(m, p, road, side, a, b, profile):
    """Open-ended skin. Each material continues to the next point in the cross-section."""
    prev = None
    for s in road.stations(a, b):
        ring = [(mat, road.point(s, side * u, y)) for mat, u, y in profile(s)]
        if prev:
            for ((mat, u), (_, v)), ((_, x), (_, z)) in zip(pairwise(prev), pairwise(ring)):
                if mat and u == v and x != z:
                    # The gore begins at a point. Preserve its first triangular face.
                    m.tri(p[mat], u, *((z, x) if side > 0 else (x, z)))
                elif mat and u != v:
                    m.quad(p[mat], *((u, v, z, x) if side > 0 else (v, u, x, z)))
        prev = ring


def pavement(m, p, road, side, a, b, edges, raised):
    """Keep the shoulder flush. The soffit returns to the centreline below the asphalt."""
    bottom = -.53 if raised else BASE

    def section(s):
        u, w = edges(s)
        return (("shoulder", u, 0), ("shoulder", w, 0),
                ("curb", w, BASE), ("curb", w - .16, bottom), (None, 0, bottom))

    strip(m, p, road, side, a, b, section)
    if raised:
        rows = []
        for s in road.stations(a, b):
            w = side * edges(s)[1]
            x, y, z = road.point(s, w, 0)
            cx, _, cz = road.point(s, 0, 0)
            rows.append((x, y, z, (x - cx) / abs(w), (z - cz) / abs(w)))
        interchanges.guardrail(m, p, rows)


def arrow(m, p, road, s, u, direction):
    a, b = sorted((s - direction * 2.6, s + direction * .48))
    sections.stripe(m, road, p["white"], a, b, lambda q: u, .30, .024)
    head = ((s + direction * .48, u - .74), (s + direction * .48, u + .74),
            (s + direction * 2.60, u))
    sections.road_patch(m, road, p["white"], head, .024)


def nose(m, p, road, side, end, lo, hi):
    """Paint the hazard chevrons directly on the asphalt ahead of the barrier."""
    middle = (lo + hi) / 2
    for i in range(3):
        a = end - 3.55 + i * .88
        for sign in (-1, 1):
            face(m, p["yellow"], *(road.point(a + x, side * (middle + sign * u), .022)
                                    for x, u in ((0, 0), (.42, .45), (.70, .45), (.28, 0))))


def arm_edges(road, end, s):
    street = road.start == STREET
    t = sections.ease((s - end + FLARE) / FLARE)
    offset = DECK if street else OFFSET
    return (road.start.half_road * (1 - t) + (offset + LANE) * t,
            road.start.half_walk * (1 - t) + (offset + DECK) * t)


def arm(m, p, road, side, end):
    """One side of an avenue forks into a through lane and a ramp.

    At the far end of the bridge the two remaining lanes simply diverge,
    so the painted wedge is shared across the centreline there.
    """
    bridge = road == BRIDGE
    raised = road.origin[1] > 0
    start = end - FLARE
    divider = road.start.divider or 0
    inside = 0 if bridge else STREET.half_road
    offset = DECK if bridge else OFFSET
    tip = offset - LANE

    def edges(s):
        return arm_edges(road, end, s)

    def shape(s):
        t = sections.ease((s - start) / FLARE)
        h = crown(divider, road.start.half_road) * (1 - t)
        return divider + (inside - divider) * t, divider + (tip - divider) * t, h

    def surface(s):
        u, v, h = shape(s)
        return (("asphalt", 0, .055), ("asphalt", u, h), ("asphalt", v, h),
                (None, edges(s)[0], 0)) if not bridge else (
                ("asphalt", 0, h), ("asphalt", v, h), (None, edges(s)[0], 0))

    def paint(s):
        u, v, h = shape(s)
        edge = edges(s)[0] - (road.start.half_road - road.start.edge_line)
        line = .14 if not bridge else v + .14 + .21 * sections.ease((s - start) / FLARE)
        levels = [("white", edge, .019), ("yellow", line, h + .016 if bridge else .070)]
        if not bridge and s >= start:
            levels.extend([("white", u - .35, h + .020), ("yellow", v + .35, h + .020)])
        return [(mat if sign < 0 else None, x + sign * .075, y)
                for mat, x, y in levels for sign in (-1, 1)]

    for a, b in ((0, start), (start, end)):
        strip(m, p, road, side, a, b, surface)
        strip(m, p, road, side, a, b, paint)
        pavement(m, p, road, side, a, b, edges, raised)
    if not bridge:
        for i in range(4, int(start), 8):
            sections.stripe(m, road, p["white"], i - 1.5, i + 1.5, lambda s: side * divider, .16)
        for u in (1.80, 5.25):
            arrow(m, p, road, start - 9, side * u, side)
    for i in range(12, FLARE - 6, 4):
        u, v, h = shape(start + i)
        mid = (u + v) * .5
        for edge in (u, v):
            face(m, p["white"], *(road.point(start + i + x, side * q, h + .021)
                                   for x, q in ((0, mid), (.33, mid), (1.72, edge), (1.39, edge))))
    if bridge:
        if side > 0:
            nose(m, p, road, side, end, -tip, tip)
    else:
        nose(m, p, road, side, end, inside, tip)


def girder(m, p, road, shift=0):
    outline = [(-2.25, interchanges.SOFFIT), (2.25, interchanges.SOFFIT),
               (4.65, -.59), (4.65, -.53), (-4.65, -.53), (-4.65, -.59)]
    sections.sweep(m, road, p["steel"], lambda s: [(u + shift, h) for u, h in outline])


def ramp(m, p, road, direction):
    sections.band(m, road, p["asphalt"], 0, road.length, lambda s: (-LANE, LANE), lambda s, u: 0)
    for side in (-1, 1):
        pavement(m, p, road, side, 0, road.length, lambda s: (LANE, DECK), True)
        sections.stripe(m, road, p["white" if side == direction else "yellow"],
                        0, road.length, lambda s: side * (LANE - .35), .15)
        for s in range(12 if side > 0 else 28, int(road.length), 36):
            # Drain slots share the same curved edge as the stripe.
            sections.grate(m, road, p, s, side)
    for s in range(16, int(road.length) - 6, 65):
        arrow(m, p, road, s, 0, direction)
    girder(m, p, road)
    length = road.grade.length
    if not road.station:
        def wall(s):
            low = -.60 - road.level(s)
            return [(-4.3, low), (4.3, low), (4.3, -.55), (-4.3, -.55)]
        sections.sweep(m, road, p["pier"], wall, end=.30 * length)
    count = ceil(.56 * length / 32)
    for i in range(count + 1):
        s = (.4 + .56 * i / count) * length - road.station
        if 0 < s < road.length:
            interchanges.pier(m, p, road, s, -.45)


def build(m):
    p = interchanges.palette(m)
    for side in (-1, 1):
        arm(m, p, WEST, side, WEST.length)
        arm(m, p, EAST, side, EAST.length if side > 0 else END - SPLIT)
        arm(m, p, SOUTH, side, SOUTH.length)
        arm(m, p, BRIDGE, side, BRIDGE.length)
        end = MAIN.length if side > 0 else SPLIT + CX
        strip(m, p, MAIN, side, 0, end, lambda s: (("asphalt", 0, .055), (None, STREET.half_road, 0)))
        pavement(m, p, MAIN, side, 0, end, lambda s: (STREET.half_road, STREET.half_walk), False)
        for key, offset in (("yellow", .14), ("white", STREET.edge_line)):
            sections.stripe(m, MAIN, p[key], 0, end, lambda s: side * offset, .15)
        girder(m, p, SOUTH, side * 4.9)
    girder(m, p, BRIDGE)
    for z in (-35, -18, 19, 49, 79, 106):
        interchanges.pier(m, p, BRIDGE, SPLIT - z, -.45)
    for s in (8, 34, 58):
        for x in (-4.9, 4.9):
            road = Run(AVENUE, SOUTH.length, origin=(x, HEIGHT, END), bearing=-90)
            interchanges.pier(m, p, road, s, -.45)
    for road, direction in zip(RAMPS, (1, -1, 1, -1, -1)):
        ramp(m, p, road, direction)


def movement():
    # The north end of the bridge splits into two single lanes. Its inner
    # loop and reverse curve are continuous from one merge to the other.
    stations = (-END, -SPLIT - FLARE, CX + FLARE, SPLIT + FLARE, END)
    yield interchanges.movement([(x, 0, 0) for x in stations])
    yield interchanges.movement([(0, HEIGHT, z) for z in (CZ + FLARE, SPLIT + FLARE, END)])

    def merge(road, side, end):
        for i in range(0, FLARE, 2):
            s = end - FLARE + i
            width = arm_edges(road, end, s)[0]
            lateral = (width - LANE) * sections.ease(i / (FLARE if road == BRIDGE else 24))
            yield road.point(s, side * lateral, 0)

    short = END - SPLIT
    for first, last, branch, direction in (
            (merge(WEST, 1, short), merge(SOUTH, -1, short), [RAMPS[0]], 1),
            (merge(EAST, -1, short), merge(SOUTH, 1, short), [RAMPS[1]], -1),
            (merge(EAST, 1, EAST.length), merge(BRIDGE, -1, BRIDGE.length), [RAMPS[2]], 1),
            (merge(WEST, -1, short), merge(BRIDGE, 1, BRIDGE.length), RAMPS[3:], -1)):
        points = list(first)
        for index, road in enumerate(branch):
            points.extend(interchanges.axis(road)[index:])
        points.extend(reversed(list(last)))
        yield interchanges.movement(points if direction > 0 else points[::-1], LANE, True)


def designs():
    routes = [light_route(r, "viaduct", DECK, side=1) for r in RAMPS]
    routes.extend([light_route(MAIN, "road", STREET.half_walk, end=SPLIT + CX),
                   light_route(MAIN, "road", STREET.half_walk, start=SPLIT + CX, end=SPLIT - 12, side=1),
                   light_route(MAIN, "road", STREET.half_walk, start=SPLIT + 12, side=1),
                   {"kind": "tunnel", "points": [[-2, 0, 0], [2, 0, 0]], "half_width": STREET.half_walk,
                    "ceiling": HEIGHT + interchanges.SOFFIT}])
    for road, end, side in ((WEST, WEST.length, None), (SOUTH, SOUTH.length, None),
                            (BRIDGE, BRIDGE.length, None), (EAST, END - SPLIT, -1),
                            (EAST, END - 12, 1), (EAST, EAST.length, 1)):
        start = END + 12 if road == EAST and end == EAST.length else 0
        route = light_route(road, "viaduct" if road.origin[1] else "road", road.start.half_walk,
                            start=start, end=end, side=side)
        points = road.stations(start, end)
        route["points"] = [[round(v, 6) for v in road.point(s, 0, 0)] for s in points]
        route["widths"] = [round(arm_edges(road, EAST.length if road == EAST and side == 1 else end, s)[1], 6)
                           for s in points]
        routes.append(route)
    ports = [road.port_at(False, "avenue") for road in (WEST, EAST, SOUTH)]
    extras = {"routes": routes, "movement": list(movement()), "legacy_extensions": [200 - END] * 3}
    return {"trumpet_interchange": ("Трубовидная развязка", "Эстакады и развязки", ports, build, extras)}
