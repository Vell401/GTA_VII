"""Northspan full cloverleaf. Each quadrant shares its two ramp mouths with the next arm."""
from itertools import pairwise
from math import ceil, pi

from roads import interchanges, sections
from roads.junctions import face
from roads.paths import Alignment, rounded
from roads.profile import BASE, STREET


END = 236
# Keep a clear gap between the inside loop and the outer arc at the diagonal.
LOOP, OUTER = 36, 186
LANE, SHOULDER = 2.10, 1.80
THROUGH = STREET.half_road
OFFSET = THROUGH + 2 * SHOULDER + LANE
HEIGHT = interchanges.HEIGHT
GORE_END, RAIL_END = 208, 216


class Run(Alignment):
    """Use the same chords for pavement, shoulders, paint and the structure below."""
    def stations(self, a, b):
        if self.angle:
            n = ceil(self.length / (2.5 if self.angle == 270 else 5))
            grid = (self.length * i / n for i in range(1, n))
        else:
            grid = (*range(10, LOOP, 2), LOOP, OUTER, *range(OUTER + 2, END - 2, 2))
        return [a, *(s for s in grid if a + 1e-6 < s < b - 1e-6), b]

    def surface_y(self, s, u):
        return 0 if self.angle else super().surface_y(s, u)


def arms():
    for bearing in range(0, 360, 90):
        yield Run(STREET, END, origin=(0, HEIGHT if bearing % 180 else 0, 0), bearing=bearing)


def ramps(arm):
    # The loop follows traffic. The right-turn ramp is surveyed backwards so
    # both arcs start at this arm and end at the next arm clockwise.
    rise = HEIGHT - 2 * arm.origin[1]
    for s, angle, bearing in ((LOOP, 270, arm.bearing), (OUTER, -90, arm.bearing + 180)):
        length = (s - OFFSET) * abs(angle) * pi / 180
        yield Run(STREET, length, angle, origin=arm.point(s, OFFSET, 0), bearing=bearing, rise=rise)


def weave(s):
    return THROUGH + 2 * LANE + 2 * SHOULDER * sections.ease((s - 10) / (LOOP - 10))


def taper(s):
    return (THROUGH + 2 * LANE * sections.ease((END - 4 - s) / (END - 4 - GORE_END))
            + 2 * SHOULDER * sections.ease((GORE_END - s) / (GORE_END - OUTER)))


def shoulder_width(s):
    t = sections.ease((s - GORE_END) / (END - 4 - GORE_END))
    return SHOULDER + (STREET.half_walk - THROUGH - SHOULDER) * t


def flank(m, p, road, start, end, side, width, rail=True):
    """One continuous slab from the centreline to the parapet and back underneath."""
    def profile(s):
        w = width(s)
        edge = w + (SHOULDER if road.angle else shoulder_width(s))
        # The through lane retains the standard crown. The slip lanes and
        # painted gore are level transversely, right up to the ramp tangent.
        row = [(0, road.surface_y(s, 0), "asphalt")]
        if not road.angle and width in (weave, taper):
            row.append((THROUGH, 0, "asphalt"))
        row.append((w, 0, "shoulder"))
        if rail:
            row.extend([(edge - .36, 0, "curb"), (edge - .36, .44, "curb"),
                        (edge - .22, .71, "curb"), (edge - .22, 1.08, "metal"),
                        (edge - .22, 1.18, "metal"), (edge, 1.18, "steel")])
        else:
            row.append((edge, 0, "shoulder"))
        row.extend([(edge, BASE, "curb"), (edge - .20, -.43, "curb"), (0, -.43, None)])
        return [(road.point(s, side * u, y), material) for u, y, material in row]

    stations = road.stations(start, end)
    a = profile(start)
    for s in stations[1:]:
        b = profile(s)
        for ((u, mat), (v, _)), ((x, _), (y, _)) in zip(pairwise(a), pairwise(b)):
            points = (u, v, y, x)
            if u == v:
                points = (u, y, x)
            elif x == y:
                points = (u, v, x)
            m._face(p[mat], points if side > 0 else points[::-1])
        a = b

    # End faces only belong on the exposed parapet ends.
    # No vertical triangles cross either of the driving surfaces.
    ends = []
    if road.angle:
        if (road.angle > 0) == (side < 0):
            ends = [start, end]
    elif start == LOOP:
        ends = [start, end]
    elif end == RAIL_END and not road.origin[1]:
        ends = [end]
    for s in ends:
        ring = profile(s)
        out = -1 if s == start else 1
        c, n = road.point(s, 0, 0), road.point(s + out, 0, 0)
        normal = (n[0] - c[0], 0, n[2] - c[2])
        w = width(s)
        edge = w + (SHOULDER if road.angle else shoulder_width(s))
        top = road.point(s, side * edge, 0)
        face(m, p["curb"], *(v for v, _ in ring[-9:-3]), top, normal=normal)


def arrow(m, p, road, s, direction, offset=0):
    outline = [(-2, -.15), (.45, -.15), (.45, -.68), (2, 0),
               (.45, .68), (.45, .15), (-2, .15)]
    sections.road_patch(m, road, p["white"],
                        [(s + direction * ds, offset + du) for ds, du in outline], .023)


def gore(m, p, arm, side, tip, direction, width):
    """Feather the painted island into the dashed weave line."""
    finish = tip + 23 * direction
    lo, hi = sorted((tip, finish))
    sections.stripe(m, arm, p["white"], lo, hi, lambda s: side * STREET.edge_line, .15)
    sections.stripe(m, arm, p["white"], lo, hi, lambda s: side * (width(s) - 2 * LANE + .35), .15)
    for i in range(2, 23, 3):
        a = tip + direction * i
        b = a + direction * 1.7
        inside, outside = THROUGH - .24, width(b) - 2 * LANE + .23
        sections.road_patch(m, arm, p["white"],
                            [(a, side * inside), (a + direction * .35, side * inside),
                             (b + direction * .35, side * outside), (b, side * outside)], .018)


def arm_deck(m, p, arm):
    high = arm.origin[1] > 0
    for side in (-1, 1):
        for start, end, width in ((0, LOOP, weave), (LOOP, OUTER, lambda s: THROUGH),
                                  (OUTER, RAIL_END, taper), (RAIL_END, END, taper)):
            flank(m, p, arm, start, end, side, width, high or start < RAIL_END)
            sections.stripe(m, arm, p["white"], start, end, lambda s: side * (width(s) - .35), .15)
        sections.stripe(m, arm, p["yellow"], 0, END, lambda s: side * .14, .15)
        for s in (4, 10, 212, 220):
            sections.stripe(m, arm, p["white"], s - 1.5, s + 1.5, lambda q: side * THROUGH, .16)
        gore(m, p, arm, side, LOOP, -1, weave)
        gore(m, p, arm, side, OUTER, 1, taper)
        for s in (27, 112, 200):
            arrow(m, p, arm, s, side, side * 1.82)
        for s in (55, 87, 119, 151, 177):
            sections.grate(m, arm, p, s, side)

    if high:
        girder(m, p, arm, 0, END, 5.12)
        for s in (17, 47, 79, 111, 143, 175, 205, 231):
            interchanges.pier(m, p, arm, s, -.45)
        for side in (-1, 1):
            wing(m, p, arm, side, weave, 0, LOOP, 17)
            wing(m, p, arm, side, taper, OUTER, GORE_END, 193)


def wing(m, p, arm, side, width, start, end, station):
    """Carry the extra lane on a separate box matching the high ramp end."""
    def centre(s):
        return (width(s) + SHOULDER + 5.50) / 2

    def section(s):
        u = centre(s)
        half = u - 5.92
        bottom = min(2.25, half - .25)
        return [(u - bottom, interchanges.SOFFIT), (u + bottom, interchanges.SOFFIT),
                (u + half, -.55), (u + half, -.40), (u - half, -.40), (u - half, -.55)]

    sections.sweep(m, arm, p["steel"], section, side, start, end)
    bearing = Alignment(STREET, 4, origin=arm.point(station - 2, side * centre(station), 0),
                        bearing=arm.bearing)
    interchanges.pier(m, p, bearing, 2, -.45)


def girder(m, p, road, start, end, width):
    base = interchanges.SOFFIT
    section = [(-2.25, base), (2.25, base), (width, -.55), (width, -.40),
               (-width, -.40), (-width, -.55)]
    sections.sweep(m, road, p["steel"], lambda s: section, start=start, end=end)


def ramp_deck(m, p, road):
    for side in (-1, 1):
        flank(m, p, road, 0, road.length, side, lambda s: LANE)
        sections.stripe(m, road, p["white"], 0, road.length, lambda s: side * (LANE - .35), .15)
    for t in (.15, .5, .85):
        arrow(m, p, road, t * road.length, 1 if road.angle > 0 else -1)

    # Work from the low end in both the uphill and downhill quadrants.
    def distance(s):
        return s if road.rise > 0 else road.length - s

    def abutment(s):
        low = -.45 - road.point(s, 0, 0)[1]
        return [(-3.52, low), (3.52, low), (3.52, -.40), (-3.52, -.40)]

    stop = 10 + (road.length - 20) * .32
    a, b = sorted((distance(0), distance(stop)))
    sections.sweep(m, road, p["pier"], abutment, start=a, end=b)
    a, b = sorted((distance(stop - 4), distance(road.length)))
    girder(m, p, road, a, b, 3.48)
    spans = ceil((road.length - stop) / 28)
    for i in range(spans):
        station = stop + (i + .5) * (road.length - stop) / spans
        interchanges.pier(m, p, road, distance(station), -.45)


def build(m):
    p = interchanges.palette(m)
    for arm in arms():
        arm_deck(m, p, arm)
        for ramp in ramps(arm):
            ramp_deck(m, p, ramp)


def lights():
    yield {"kind": "tunnel", "points": [[-5, 0, 0], [5, 0, 0]],
           "half_width": weave(0) + SHOULDER, "ceiling": HEIGHT + interchanges.SOFFIT}
    for arm in arms():
        kind = "viaduct" if arm.origin[1] else "road"
        for a, b, width in ((0 if arm.origin[1] else 14, LOOP, weave),
                            (LOOP + 1, OUTER - 1, lambda s: THROUGH), (OUTER, END, taper)):
            stations = arm.stations(a, b)
            widths = [width(s) + shoulder_width(s) for s in stations]
            yield {"kind": kind, "points": [rounded(arm.point(s, 0, 0)) for s in stations],
                   "half_width": max(widths), "widths": widths}
        for ramp in ramps(arm):
            yield {"kind": "viaduct", "half_width": LANE + SHOULDER, "side": 1 if ramp.angle > 0 else -1,
                   "points": [rounded(ramp.point(s, 0, 0)) for s in ramp.stations(0, ramp.length)]}


def movement(axes):
    stations = (-END, -222, -6, 6, 222, END)
    for arm in axes[:2]:
        yield interchanges.movement([arm.point(s, 0, 0) for s in stations])

    def merge(arm, side, loop):
        # Feed the centre of the auxiliary lane into the arc, past the painted gore.
        for s in (range(6, LOOP, 2) if loop else range(222, OUTER, -2)):
            t = sections.ease((s - 6) / 16 if loop else (222 - s) / 20)
            width = weave(s) if loop else taper(s)
            yield arm.point(s, side * (width - LANE) * t, 0)

    for index, arm in enumerate(axes):
        other = axes[(index + 1) % 4]
        for ramp in ramps(arm):
            loop = ramp.angle > 0
            points = [*merge(arm, 1, loop), *interchanges.axis(ramp),
                      *reversed(list(merge(other, -1, loop)))]
            yield interchanges.movement(points if loop else points[::-1], LANE, True)


def designs():
    axes = list(arms())
    ports = [axes[i].port_at(True, "street") for i in (2, 0, 3, 1)]
    extras = {"routes": list(lights()), "movement": list(movement(axes)),
              "legacy_extensions": [268 - END] * 4}
    return {"clover_interchange": ("Развязка · клевер", "Эстакады и развязки", ports, build, extras)}
