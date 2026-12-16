"""A short tied-arch crossing over the two promenades of the tidal canal."""
from roads import canal, interchanges, sections
from roads.paths import Alignment, rounded
from roads.profile import BASE, STREET


MID = 56
SPAN = 12  # Half the clear span between the faces of the abutments.
X = canal.RUN.length / 2
EDGE = STREET.half_walk
RIB = EDGE + .16


class Crossing(Alignment):
    def stations(self, a, b):
        # A single chord per straight incline is enough, even for the rails.
        return [s for s in super().stations(a, b)
                if s in (a, b) or not 12 < min(s, self.length - s) < 40]

    def level(self, s):
        # Four flat metres at either socket, an 8 m sag curve, a 9.4% grade
        # and a symmetric 32 m crest. Keep decals on the actual mesh chords.
        def rise(t):
            if t < 8:
                return t * t / 16
            return t - 4 - max(0, t - 36) ** 2 / 32

        d = max(0, min(s, self.length - s) - 4)
        a = d - d % 2
        return .094 * (rise(a) + (rise(a + 2) - rise(a)) * (d - a) / 2)


class Arch(Alignment):
    def level(self, s):
        return 6.90 - 3.78 * ((s - MID) / SPAN) ** 2

    def stations(self, a, b):
        return range(a, b + 1)


ROAD = Crossing(STREET, 2 * MID, origin=(X, 0, -MID), bearing=90)
ARCH = Arch(STREET, ROAD.length, origin=ROAD.origin, bearing=ROAD.bearing)


def foundations(m, p):
    slab = [(-6.19, -.44), (6.19, -.44), (EDGE, -.34),
            (EDGE, BASE), (-EDGE, BASE), (-EDGE, -.34)]
    sections.sweep(m, ROAD, p["curb"], lambda s: slab)

    def wall(s):
        base = -.54 - ROAD.level(s)
        return [(-6.13, base), (6.13, base), (6.13, -.42), (-6.13, -.42)]

    for a, b in ((4, MID - SPAN), (MID + SPAN, ROAD.length - 4)):
        sections.sweep(m, ROAD, p["pier"], wall, start=a, end=b)
        for side in (-1, 1):
            for s in range(a + 4, b, 4):
                top = ROAD.level(s) - .44
                if top > 0:
                    m.box(p["joint"], (X + side * 6.13, top / 2, s - MID), (.012, top, .026))

    # Keep the entire 4.8 m promenade outside the bearing seats. A projecting
    # toe meets the back edge of its paving, with the wall set back above it.
    for bank in (-1, 1):
        m.box(p["curb"], (X, -.07, bank * 12.06), (12.52, .44, .52))
        m.box(p["steel"], (X, .59, bank * 11.97), (12.27, .23, .09))
        m.box(p["metal"], (X, .78, bank * 11.98), (12.27, .044, .08))
        m.box(p["metal"], (X, 1.72, bank * 11.96), (2.78, .60, .12))
        m.box(p["drain"], (X, 1.72, bank * 11.89), (2.69, .51, .04))
        m.sign("NORTHSPAN", (X, 1.72, bank * 11.864), 2.28, .29, 0 if bank > 0 else 180)
        for side in (-1, 1):
            x = X + side * 6.34
            m.box(p["pier"], (x, .96, bank * 12.61), (1.04, 2.78, 1.30))
            m.box(p["curb"], (x, 2.40, bank * 12.58), (1.21, .22, 1.49))
            m.box(p["drain"], (x, 2.60, bank * 12.35), (.86, .20, .86))


def tied_arch(m, p, side):
    # The hangers, tie and arch all sit outside the pedestrian parapet.
    a, b = MID - SPAN, MID + SPAN
    tie = [(6.37, -.68), (6.71, -.68), (6.77, -.62),
           (6.77, .05), (6.71, .11), (6.37, .11)]
    sections.sweep(m, ROAD, p["steel"], lambda s: tie, side, a - 1, b + 1)
    web = [(-.17, -.15), (-.12, -.21), (.12, -.21), (.17, -.15),
           (.17, .15), (.12, .21), (-.12, .21), (-.17, .15)]
    sections.sweep(m, ARCH, p["steel"], lambda s: [(RIB + u, h) for u, h in web],
                   side, a, b)
    cap = [(RIB - .18, .18), (RIB + .18, .18), (RIB + .18, .24), (RIB - .18, .24)]
    sections.sweep(m, ARCH, p["metal"], lambda s: cap, side, a, b)
    for s in range(a + 2, b, 2):
        x, y, z = ROAD.point(s, side * RIB, 0)
        top = ARCH.level(s) - .16
        m.box(p["drain"], (x, (top + y) / 2, z), (.082, top - y, .115))
        m.box(p["metal"], (x, top - .08, z), (.15, .20, .18))
        m.box(p["drain"], (x, y - .20, z), (.49, .85, .17))
        m.box(p["yellow"], (x - side * .25, y - .16, z), (.02, .16, .10))


def build(m):
    canal.build(m)
    p = interchanges.palette(m)
    interchanges.road_surface(m, p, ROAD, sidewalks=True)
    foundations(m, p)
    for s in (MID - SPAN, MID + SPAN):
        interchanges.expansion_joint(m, p, ROAD, s, sidewalks=True)
    for s in range(MID - SPAN + 2, MID + SPAN, 2):
        m.box(p["steel"], ROAD.point(s, 0, -.54), (13.05, .26, .23))
        m.box(p["drain"], ROAD.point(s, 0, -.68), (13.08, .045, .34))
    for side in (-1, 1):
        tied_arch(m, p, side)
        rows = [(*ROAD.point(s, side * EDGE, 0), -side, 0) for s in ROAD.stations(8, ROAD.length - 8)]
        interchanges.guardrail(m, p, rows, sidewalks=True)
        for s in (8, MID - SPAN, MID + SPAN, ROAD.length - 8):
            x, y, z = ROAD.point(s, side * (EDGE - .2), 0)
            m.box(p["curb"], (x, y + .69, z), (.41, 1.23, .56))
            m.box(p["steel"], (x, y + 1.32, z), (.44, .12, .59))
            m.box(p["yellow"], (x, y + 1.40, z), (.40, .044, .55))
            m.box(p["curb"], (x, y + 1.47, z), (.47, .11, .62))


def designs():
    _, category, canal_ports, _, extras = canal.designs()["canal_32"]
    ports = canal_ports + [ROAD.port_at(end, "street") for end in (False, True)]
    route = {"kind": "viaduct", "half_width": EDGE,
             "points": [rounded(ROAD.point(s, 0, 0)) for s in ROAD.stations(0, ROAD.length)]}
    return {"canal_bridge": ("Малый мост через канал", category, ports, build,
                             {**extras, "routes": [route]})}
