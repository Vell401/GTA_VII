"""Northspan two-lane Y with a raised splitter and a channel between its branches."""
from functools import partial
from itertools import pairwise
from math import cos, radians, sin, tan

from roads.junctions import (
    Arm, WalkRow, approach, blend_rows, central_border, face, junction_materials,
    pave_throat, stripe,
)
from roads.profile import CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT, crown


def arm(angle, tangent, length):
    a = radians(angle)
    return Arm(cos(a), sin(a), STREET, tangent, length)


LEFT_ANGLE, RIGHT_ANGLE = 30, 38
LEFT = arm(-LEFT_ANGLE, 19.5, 34)
RIGHT = arm(RIGHT_ANGLE, 19.5, 32)
STEM = Arm(-1, 0, STREET, 7, 24)
ARMS = (STEM, LEFT, RIGHT)
CENTRE = (0, crown(0, STREET.half_road), 0)


def border(m, palette, sample, length, count):
    central_border(m, palette, CENTRE, sample, length, count)
    # Offset the paint from the same chords as the kerb, ending before the zebras.
    for i in range(count):
        a, b = sample(i / count), sample((i + 1) / count)
        edge = STREET.edge_line - STREET.half_road
        face(m, palette["white"], a.at(edge - .075, .020), b.at(edge - .075, .020),
             b.at(edge + .075, .020), a.at(edge + .075, .020))


def fillet(m, palette, start, station, turn, count):
    # Both tangency points have the same station on their respective axes.
    angle = radians(turn)
    radius = station / tan(angle / 2) - STREET.half_road
    cx, _, cz = start.at(station, STREET.half_road + radius, 0)

    def sample(t):
        si, co = sin(angle * t), cos(angle * t)
        nx = start.dx * si - start.dz * co
        nz = start.dz * si + start.dx * co
        return WalkRow(cx - radius * nx, cz - radius * nz, nx, nz,
                       STREET.half_walk - STREET.half_road)

    border(m, palette, sample, radius * angle, count)


def splitter(m, p):
    # Round a triangle parallel to the two inner lane edges. The trailing edge
    # leaves a 4.19 m turning channel to the curved pavement beyond it.
    bearing = (RIGHT_ANGLE - LEFT_ANGLE) / 2
    half_angle = (RIGHT_ANGLE + LEFT_ANGLE) / 2
    axis = arm(bearing, 0, 0)
    nose, back, radius = 7.60, 9.35, .53
    width = (back - nose) * tan(radians(half_angle))
    rows = []
    left, right = 90 + half_angle, 270 - half_angle
    for x, z, lo, hi in ((nose, 0, left, right), (back, -width, right, 360), (back, width, 0, left)):
        for i in range(11):
            angle = radians(lo + (hi - lo) * i / 10)
            nx, _, nz = axis.at(cos(angle), sin(angle), 0)
            px, _, pz = axis.at(x + radius * cos(angle), z + radius * sin(angle), 0)
            rows.append(WalkRow(px, pz, -nx, -nz, CURB_WIDTH))

    brick = m.mat("Harbor clay pavers", "#c58d72", .91, finish="brick")
    centre = axis.at((nose + back) / 2, 0, WALK_HEIGHT + .03)
    for a, b in pairwise(rows + rows[:1]):
        normal = (-a.nx, 0, -a.nz)
        for q0, y0, q1, y1 in ((0, 0, 0, CURB_FACE + .03),
                               (0, CURB_FACE + .03, CURB_BEVEL, centre[1]),
                               (CURB_BEVEL, centre[1], CURB_WIDTH, centre[1])):
            face(m, p["curb"], a.at(q0, y0), b.at(q0, y0), b.at(q1, y1), a.at(q1, y1),
                 normal=normal if q0 == 0 else (0, 1, 0))
        face(m, brick, centre, a.at(CURB_WIDTH, centre[1]), b.at(CURB_WIDTH, centre[1]))
        face(m, p["yellow"], a.at(.09, .184), b.at(.09, .184), b.at(.22, .184), a.at(.22, .184))

    # A low double chevron faces the stem, below eye level on the side streets.
    for mat, y, size in (("curb", .25, (.46, .14, .50)), ("steel", .67, (.10, .70, .12)),
                         ("metal", 1.07, (.08, .51, 1.42)), ("slot", 1.07, (.09, .47, 1.38))):
        m.box(p[mat], axis.at(8.35, 0, y), size, -bearing)
    for side in (-1, 1):
        for shift in (.07, .35):
            for dy in (-.20, .20):
                points = [axis.at(8.30, side * (shift + u), 1.07 + h)
                          for u, h in ((0, dy), (.14, dy), (.29, 0), (.15, 0))]
                face(m, p["yellow"], *points, normal=(-1, 0, 0))


def build(m):
    p = junction_materials(m)
    for a in ARMS:
        approach(m, p, a)
        pave_throat(m, p, CENTRE, a)

    # The outside curves end earlier than the tight one between the branches.
    # Carry their pavements straight to the matching crosswalk approaches.
    fillet(m, p, STEM, STEM.tangent, LEFT_ANGLE, 14)
    fillet(m, p, LEFT, LEFT.tangent, 180 - LEFT_ANGLE - RIGHT_ANGLE, 28)
    fillet(m, p, RIGHT, STEM.tangent, RIGHT_ANGLE, 14)
    for branch, side in ((LEFT, -1), (RIGHT, 1)):
        start, end = branch.walk(STEM.tangent, side), branch.walk(branch.tangent, side)
        border(m, p, partial(blend_rows, start, end), branch.tangent - STEM.tangent, 1)
        for u in (-.14, .14):
            stripe(m, p["yellow"], branch, 8.5, branch.tangent + .70, u - .075, u + .075)
    splitter(m, p)

    # Bifurcating arrow in the incoming lane, following the crown.
    stripe(m, p["white"], STEM, 18, 21, -1.96, -1.64)
    shaft = ((18, 0), (18, .16), (17.19, .85), (17.01, .53), (17.70, 0))
    head = ((16.92, .37), (17.28, 1.01), (15.72, 1.30))
    for side in (-1, 1):
        for points in (shaft, head):
            face(m, p["white"], *(STEM.road(s, -1.80 + side * u, .016) for s, u in points))


def designs():
    routes = [{"kind": "road", "points": [a.at(a.tangent + 2, 0, 0), a.at(a.length, 0, 0)],
               "half_width": STREET.half_walk} for a in ARMS]
    return {"street_y": ("Y-образная развилка", "Перекрёстки", [a.port() for a in ARMS],
                         build, {"routes": routes})}
