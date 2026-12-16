"""Northspan waterfront promenade and its lower lookout over the bay."""
from itertools import pairwise
from math import ceil, cos, dist, sin, tau

from roads.paths import Alignment, light_route
from roads.profile import BASE, WALK_HEIGHT, RoadProfile, materials
from roads.sections import band, sweep


RUN = Alignment(RoadProfile(0, 3, 0), 32)
WATER, BED = -1.05, -4.25
LANDING = -.25
PALMS = (("palm", 3.1, 25), ("fan_palm", 20.25, 115), ("palm", 28.7, -60))


def waterfront(m):
    """Common quay and open water. Leave the rail layout to the pier designer."""
    p = materials(m)
    p["pier"] = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete")
    p["wood"] = m.mat("Oiled promenade handrail", "#bc8a59", .59, finish="wood")
    p["water"] = m.mat("Northspan tidal water", "#328783", .22, double_sided=True)
    tide = m.mat("Tidal stain", "#66817a", .78, finish="concrete")

    for mat, y in ((p["water"], WATER), (p["pier"], BED)):
        band(m, RUN, mat, 0, RUN.length, lambda s: (3, 35), lambda s, z: y)
    wall = [(2.55, BED), (3, BED), (3, BASE), (2.55, BASE)]
    sweep(m, RUN, p["pier"], lambda s: wall)
    for a, b in pairwise(RUN.stations(0, RUN.length)):
        for mat, low, high in ((tide, WATER - .25, -.78), (p["joint"], BASE - .03, BASE)):
            m.quad(mat, (a, low, 3.004), (b, low, 3.004), (b, high, 3.004), (a, high, 3.004))

    # Four staggered courses of warm stone between pale ribbons. The cap
    # stays flush to its seaward lip so a gangway can start anywhere.
    edges = (-3, -2.55, -1.92, -1.60, 1.60, 1.92, 2.55, 3)
    for i, (z0, z1) in enumerate(pairwise(edges)):
        profile = [(z0, BASE), (z1, BASE), (z1, WALK_HEIGHT), (z0, WALK_HEIGHT)]
        if z0 == -3:
            profile[-1:] = [(z0 + .025, WALK_HEIGHT), (z0, WALK_HEIGHT - .025)]
        sweep(m, RUN, p["walk" if i % 2 else "curb"], lambda s: profile)

    rows = (*edges[:4], -.8, 0, .8, *edges[4:])
    def joint(a, b, u, v):
        band(m, RUN, p["joint"], a, b, lambda s: (u, v), lambda s, z: WALK_HEIGHT + .003)

    for z in rows[1:-1]:
        joint(0, RUN.length, z - .008, z + .008)
    for i, (u, v) in enumerate(pairwise(rows)):
        for j in range(21):
            x = j * 1.6 + (i % 2) * .8
            if x <= RUN.length:
                joint(max(0, x - .008), min(RUN.length, x + .008),
                      max(-2.975, u + .008), min(3, v - .008))
    return p


def railing(m, p, a, b, *, end_post=True):
    """Rail along a level or inclined edge. Points are at finished floor height."""
    def raised(point, h):
        x, y, z = point
        return x, y + h, z

    for h in (.12, .27, .42, .57, .72, .87):
        m.beam(p["metal"], raised(a, h), raised(b, h), .026 if h == .12 else .018)
    m.beam(p["steel"], raised(a, .998), raised(b, .998), .095, .046)
    m.beam(p["wood"], raised(a, 1.05), raised(b, 1.05), .122, .06)

    # Only the rails reach a socket. Adjoining modules share a full bay.
    length = dist(a, b)
    first = .8 if a[0] in (0, RUN.length) else 0
    last = length - (.8 if b[0] in (0, RUN.length) else 0)
    count = max(1, ceil((last - first) / 1.8))
    for i in range(count + int(end_post)):
        t = (first + (last - first) * i / count) / length
        x, y, z = (u + (v - u) * t for u, v in zip(a, b))
        m.box(p["drain"], (x, y + .018, z), (.17, .044, .17))
        m.box(p["steel"], (x, y + .50, z), (.074, .96, .074))
        m.box(p["drain"], (x, y + .956, z), (.092, .058, .092))
        m.box(p["metal"], (x, y + 1.031, z), (.135, .104, .135))


def _lookout(m, p):
    # A one-in-ten ramp connects the six-metre walk to the lower timber deck.
    ramp = [(3, WALK_HEIGHT - .2), (7, LANDING - .2), (7, LANDING), (3, WALK_HEIGHT)]
    sweep(m, RUN, p["walk"], lambda s: ramp, start=14, end=18)
    for z in (3.15, 3.25, 3.35, 6.65, 6.75, 6.85):
        band(m, RUN, p["joint"], 14.28, 17.72, lambda s: (z - .019, z + .019),
             lambda s, u: WALK_HEIGHT - .1 * (u - 3) + .004)
    outline = [(11, 7), (21, 7), (21, 9.6), (20, 10.6), (12, 10.6), (11, 9.6)]
    m.prism(p["walk"], outline, LANDING - .20, LANDING)
    # Continuous concrete below the planks also carries the collision.
    for i in range(50):
        a = 11 + i * .2 + .005
        b = a + .19
        def corner(x):
            return x, LANDING + .007, min(10.6, x - 1.4, 30.6 - x)
        m.quad(p["wood"], (a, LANDING + .007, 7), corner(a), corner(b), (b, LANDING + .007, 7))

    for z in (7.4, 10):
        m.box(p["steel"], (16, LANDING - .31, z), (8.9, .23, .28))
        for x in (12.2, 16, 19.8):
            height = LANDING - .42 - BED
            m.cyl(p["pier"], (x, BED + height / 2, z), .20, height, 12)
    for x in (14.3, 17.7):
        m.beam(p["steel"], (x, -.13, 3), (x, -.57, 7.4), .20, .17)

    # Follow the chamfered corners and turn both wings back towards the ramp.
    line = [(0, WALK_HEIGHT, 2.75), (14.15, WALK_HEIGHT, 2.75),
            *((x, LANDING, z) for x, z in ((14.15, 7.15), (11.15, 7.15), (11.15, 9.54),
                                          (12.06, 10.45), (19.94, 10.45), (20.85, 9.54),
                                          (20.85, 7.15), (17.85, 7.15))),
            (17.85, WALK_HEIGHT, 2.75), (RUN.length, WALK_HEIGHT, 2.75)]
    for a, b in pairwise(line):
        railing(m, p, a, b, end_post=b == line[-1])

    # Outboard mooring heads sit on fender piles, clear of the handrail.
    for x in (13, 19):
        height = LANDING - BED
        m.cyl(p["wood"], (x, BED + height / 2, 10.77), .19, height, 12)
        m.cyl(p["drain"], (x, LANDING - .10, 10.77), .205, .18, 12)
        m.cyl(p["steel"], (x, LANDING + .10, 10.77), .116, .21, 12, .091)
        m.cyl(p["yellow"], (x, LANDING + .23, 10.77), .155, .062, 12, .14)


def _inlays(m, p):
    # A compass in the paving marks the turn down to the water.
    m.cyl(p["drain"], (16, .155, 0), .86, .008, 48)
    def point(r, angle):
        return 16 + r * cos(angle), .162, r * sin(angle)
    for i in range(8):
        a = i * tau / 8
        tip = point(.78 if i % 2 == 0 else .51, a)
        center = point(0, a)
        m.tri(p["curb"], center, point(.21, a + tau / 16), tip)
        m.tri(p["yellow"], center, tip, point(.21, a - tau / 16))
    for _, x, _ in PALMS:
        m.cyl(p["drain"], (x, .156, -2.2), .63, .012, 24)
        m.cyl(p["joint"], (x, .162, -2.2), .45, .006, 24)
        for i in range(16):
            a = tau * i / 16
            m.box(p["metal"], (x + .54 * cos(a), .164, -2.2 - .54 * sin(a)),
                  (.125, .008, .024), i * 22.5)


def build(m):
    p = waterfront(m)
    _inlays(m, p)
    _lookout(m, p)
    for x in (2, 6, 10, 22, 26, 30):
        m.box(p["wood"], (x, -.88, 3.085), (.26, 1.68, .18))
        for y in (-.18, -.82):
            m.box(p["drain"], (x, y, 3.09), (.29, .095, .20))


def quay_design(title, make, fittings):
    ports = [dict(RUN.port_at(False, "quay_start"), mate="quay_end"),
             dict(RUN.port_at(True, "quay_end"), mate="quay_start")]
    return title, "Каналы и набережные", ports, make, {
        "sea_edge": [32, 35], "cuts": [[[0, 2.8], [32, 2.8], [32, 35], [0, 35]]],
        "routes": [light_route(RUN, "path", 3, side=-1)], "fittings": fittings}


def designs():
    fittings = [{"id": name, "at": [x, WALK_HEIGHT, -2.2], "yaw": yaw} for name, x, yaw in PALMS]
    for x in (5.4, 11.6, 22.1, 26.4):
        fittings.append({"id": "palisade_bench", "at": [x, WALK_HEIGHT, -2.3], "yaw": 180})
    for x in (9.5, 18.5):
        fittings.append({"id": "cabrillo_planter", "at": [x, WALK_HEIGHT, -2.3], "yaw": 0})
    for x in (6.95, 25):
        fittings.append({"id": "cedar_litter_basket", "at": [x, WALK_HEIGHT, -2.3], "yaw": 0})
    fittings.append({"id": "breakwater_lifebuoy", "at": [13.1, WALK_HEIGHT, 2.31], "yaw": 0})
    return {"quay_32": quay_design("Городская набережная", build, fittings)}
