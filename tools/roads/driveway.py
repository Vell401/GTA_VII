"""Northspan street with a flush concrete apron into a service alley."""
from itertools import pairwise
from math import acos, atan2, cos, pi, sin

from roads import sections
from roads.alley import ALLEY
from roads.junctions import DOWN, UP, WalkRow, asphalt, face, kerb_joint, panel_joint
from roads.paths import Alignment, light_route
from roads.profile import BASE, CURB_BEVEL, CURB_WIDTH, STREET, WALK_HEIGHT, crown, materials


ROAD = Alignment(STREET, 32)
MID = ROAD.length / 2
EXIT = Alignment(ALLEY, 4, origin=(MID, 0, STREET.half_walk), bearing=90)
RADIUS = 3.0
MOUTH = ALLEY.half_road + RADIUS
LOW_KERB = .024


def verge(m, p, rows):
    """Follow a kerb round the corner, keeping the back of the walk level."""
    def ring(row):
        # A single sloped panel also fits the narrow ledge of the alley.
        a, b, c, d, _, e, f, g = row.section()
        return a, b, c, d, e, f, g

    for a, b in pairwise(rows):
        left, right = ring(a), ring(b)
        nx, nz = a.nx + b.nx, a.nz + b.nz
        for i, (kind, normal) in enumerate((
            ("curb", (-nx, 0, -nz)), ("curb", UP), ("curb", UP),
            ("walk", UP), ("walk", (nx, 0, nz)), ("walk", DOWN),
        )):
            face(m, p[kind], left[i], right[i], right[i + 1], left[i + 1], normal=normal)

    for row, neighbour in ((rows[0], rows[1]), (rows[-1], rows[-2])):
        normal = (row.x - neighbour.x, 0, row.z - neighbour.z)
        _, b, c, d, e, f, g = ring(row)
        seam = row.at(CURB_WIDTH, BASE)
        face(m, p["curb"], g, seam, d, c, b, normal=normal)
        face(m, p["walk"], seam, f, e, d, normal=normal)


def return_rows(side):
    # Intersect radial paving joints with the two straight property lines.
    # Include their exact corner and both material breaks across the apron.
    dx = MOUTH - ALLEY.half_walk
    dz = STREET.half_road + RADIUS - STREET.half_walk
    angles = {i * pi / 32 for i in range(17)}
    angles.update((atan2(dx, dz), acos(1 - CURB_WIDTH / RADIUS), acos(dz / RADIUS)))
    for a in sorted(angles):
        nx, nz = sin(a), cos(a)
        x = MID + side * (MOUTH - RADIUS * nx)
        z = STREET.half_road + RADIUS * (1 - nz)
        width = RADIUS - min(dx / max(nx, 1e-8), dz / max(nz, 1e-8))
        height = LOW_KERB + (WALK_HEIGHT - LOW_KERB) * sections.ease(a / (pi / 3))
        yield WalkRow(x, z, side * nx, nz, width, height)


def apron(m, p, rows):
    # The cast gutter starts at the asphalt datum. Ramp the centre up to the
    # alley crown without a step or an internal cap across the driving line.
    def centre(row):
        t = (row.z - STREET.half_road) / (STREET.half_walk - STREET.half_road)
        return MID, crown(0, ALLEY.half_road) * sections.ease(t), row.z

    def score(row, amount):
        _, y, z = centre(row)
        return MID + amount * (row.x - MID), y * (1 - amount) + .003, z

    for a, b in pairwise(rows):
        points = centre(a), a.at(0, 0), b.at(0, 0), centre(b)
        if a.z >= STREET.half_walk - 1e-6:
            asphalt(m, p, *points)
        else:
            kind = "curb" if a.z < STREET.half_road + CURB_WIDTH - 1e-6 else "walk"
            face(m, p[kind], *points)
            face(m, p[kind], *((x, BASE, z) for x, _, z in points), normal=DOWN)
            for start, finish in ((0, .003), (.497, .503)):
                face(m, p["joint"], score(a, start), score(a, finish),
                     score(b, finish), score(b, start))

    end = rows[-1]
    face(m, p["asphalt"], (MID, BASE, end.z), end.at(0, BASE), end.at(0, 0), centre(end),
         normal=(0, 0, 1))


def build(m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    w, walk = STREET.half_road, STREET.half_walk - STREET.half_road
    length = ROAD.length
    verge(m, p, [WalkRow(x, -w, 0, -1, walk) for x in (0, length)])
    sections.paving_joints(m, ROAD, p, -1)
    sections.stripe(m, ROAD, p["white"], 0, length, lambda s: -STREET.edge_line, .15)
    sections.grate(m, ROAD, p, 14, -1)
    sections.utility_cover(m, ROAD, p, 21, -1.85)

    for side in (-1, 1):
        u = side * w
        peak = crown(0, w)
        asphalt(m, p, (0, 0, u), (length, 0, u), (length, peak, 0), (0, peak, 0))
        for x in (0, length):
            face(m, p["asphalt"], (x, BASE, u), (x, 0, u), (x, peak, 0), (x, BASE, 0),
                 normal=(x - MID, 0, 0))
        sections.stripe(m, ROAD, p["yellow"], 0, length, lambda s: side * .14, .15)

        def straight(offset):
            t = sections.ease((offset - MOUTH) / 2)
            return WalkRow(MID + side * offset, w, 0, 1, walk,
                           LOW_KERB + (WALK_HEIGHT - LOW_KERB) * t)

        corner = list(return_rows(side))
        branch = [*corner, WalkRow(MID + side * ALLEY.half_road, STREET.half_walk + EXIT.length,
                                    side, 0, ALLEY.half_walk - ALLEY.half_road)]
        verge(m, p, [straight(s) for s in (MID, MOUTH + 2, MOUTH + 1.5, MOUTH + 1, MOUTH + .5)] + branch)
        apron(m, p, branch)
        lo, hi = sorted((MID + side * MID, MID + side * MOUTH))
        sections.stripe(m, ROAD, p["white"], lo, hi, lambda s: STREET.edge_line, .15)
        sections.grate(m, ROAD, p, MID + side * (MOUTH + 1.1), 1)
        sections.band(m, ROAD, p["joint"], *sorted((MID + side * MID, MID + side * (MOUTH + 2))),
                      lambda s: (w + 1.21, w + 1.23), lambda s, v: WALK_HEIGHT + .004)
        for s in (10, 14):
            panel_joint(m, p, straight(s - .014), straight(s + .014))
        for s in (9, 11, 13, 15):
            kerb_joint(m, p, straight(s - .012), straight(s + .012))
        for s in (1, 3):
            sections.band(m, EXIT, p["joint"], s - .009, s + .009,
                          lambda q: (side * (ALLEY.half_road + CURB_BEVEL), side * ALLEY.half_walk),
                          lambda q, v: WALK_HEIGHT + .003)


def designs():
    ports = ROAD.ports() + [EXIT.port_at(True, "alley")]
    routes = [light_route(ROAD, "road", STREET.half_walk, side=-1)]
    return {"street_driveway_32": ("Въезд во двор", "Перекрёстки", ports, build, {"routes": routes})}
