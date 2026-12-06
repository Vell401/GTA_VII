"""Paloma. Four bolted iron castings with a branching fan of through-slots."""

from math import asin, cos, hypot, pi, sin, sqrt, tau


TITLE = "Приствольная решётка Paloma"
CATEGORY = "Ограждения и озеленение"

HALF = .880
BORE = .365
COLLAR = .394
EDGE = .842
JOINT = .005
SOFFIT = .012
DECK = .047
FORK = .425

# Four flat strips and four tangent corner pieces preserve the circular bore.
COLLIDERS = []
for _side in (-1, 1):
    _mid = _side * (HALF + BORE) / 2
    COLLIDERS.extend([
        ((0, DECK / 2, _mid), (2 * HALF, DECK, HALF - BORE), 0),
        ((_mid, DECK / 2, 0), (HALF - BORE, DECK, 2 * BORE), 0),
    ])
_corner_depth = BORE * (sqrt(2) - 1)
for _x, _z, _yaw in ((1, 1, 45), (1, -1, 135), (-1, -1, 225), (-1, 1, 315)):
    _mid = (BORE + _corner_depth / 2) / sqrt(2)
    COLLIDERS.append(((_mid * _x, DECK / 2, _mid * _z),
                      (2 * _corner_depth, DECK, _corner_depth), _yaw))


def _quarter(point, turn):
    x, y, z = point
    return ((x, y, z), (-z, y, x), (-x, y, -z), (z, y, -x))[turn]


def _circle(u, radius):
    end = asin(JOINT / radius)
    angle = end + u * (pi / 2 - 2 * end)
    return radius * cos(angle), radius * sin(angle)


def _square(u, extent):
    if u <= .5:
        return extent, JOINT + 2 * u * (extent - JOINT)
    return JOINT + 2 * (1 - u) * (extent - JOINT), extent


def _fan(u, reach):
    """Interpolate the bore to the curb frame, bowing the radial fins."""
    x, z = _circle(u, COLLAR)
    end_x, end_z = _square(u, EDGE)
    bend = .070 * sin(pi * u) * 4 * reach * (1 - reach)
    return (x + (end_x - x) * reach - z / COLLAR * bend,
            z + (end_z - z) * reach + x / COLLAR * bend)


def _point(xz, y, turn):
    return _quarter((xz[0], y, xz[1]), turn)


def _panel_cell(m, turn, u0, u1, start, end, inner, iron, recess):
    # Each opening tapers to cast lancet ends. It is narrower underneath,
    # leaving a visible draft on its two long cheeks.
    mid_u = (u0 + u1) / 2
    span = end - start
    reach_in = start + span * (.125 if inner else .090)
    reach_out = end - span * (.09 if inner else .105)
    shoulder = (reach_out - reach_in) * .17
    stations = (reach_in, reach_in + shoulder, reach_out - shoulder, reach_out)
    rim = []
    for level, half_width in ((DECK, .0095), (SOFFIT, .0070)):
        middle = [_fan(mid_u, r) for r in stations]
        left, right = [], []
        for i in (1, 2):
            dx = middle[i + 1][0] - middle[i - 1][0]
            dz = middle[i + 1][1] - middle[i - 1][1]
            length = hypot(dx, dz)
            tx, tz = -dz * half_width / length, dx * half_width / length
            x, z = middle[i]
            left.append((x - tx, z - tz))
            right.append((x + tx, z + tz))
        hole = [middle[0], *right, middle[3], *reversed(left)]
        rim.append([_point(p, level, turn) for p in hole])

    corners = ((u0, start), (u1, start), (u1, end), (u0, end))
    for level, hole in zip((DECK, SOFFIT), rim):
        a, b, c, d = [_point(_fan(u, r), level, turn) for u, r in corners]
        # Six inner slots branch into twelve outer slots. The extra vertices
        # at the collar and fork make the two edges meet edge for edge.
        faces = [(b, hole[1], hole[0]), (b, c, hole[1]),
                 (c, hole[2], hole[1]), (c, hole[3], hole[2]),
                 (d, hole[4], hole[3]), (d, a, hole[4]),
                 (a, hole[5], hole[4]), (a, hole[0], hole[5])]
        if inner:
            p = _point(_fan(mid_u, start), level, turn)
            q = _point(_fan(mid_u, end), level, turn)
            faces.extend(((a, p, hole[0]), (p, b, hole[0]),
                          (c, q, hole[3]), (q, d, hole[3])))
        else:
            faces.extend(((a, b, hole[0]), (c, d, hole[3])))
        for face in faces:
            if level == DECK:
                m.tri(iron, *face)
            else:
                m.tri(recess, *reversed(face))
    upper, lower = rim
    for i, a in enumerate(upper):
        j = (i + 1) % len(upper)
        m.quad(recess, a, upper[j], lower[j], lower[i])


def _trim(m, turn, outline, sections, divisions, cap):
    """Sweep a dressed edge along one casting and close both sawn ends."""
    rings = [[_point(outline(i / divisions, radius), y, turn) for i in range(divisions + 1)]
             for radius, y, _ in sections]
    for row, (_, _, material) in enumerate(sections[:-1]):
        a, b = rings[row], rings[row + 1]
        for i in range(divisions):
            m.quad(material, a[i], a[i + 1], b[i + 1], b[i])
    for i in (0, -1):
        end = [ring[i] for ring in rings]
        for k in range(1, len(end) - 1):
            tri = (end[0], end[k], end[k + 1])
            m.tri(cap, *(tri if i == 0 else reversed(tri)))


def _frame(m, dark, iron, rubbed):
    def square(extent, clip, y):
        d = extent - clip
        return [(x, y, z) for x, z in
                ((extent, -d), (extent, d), (d, extent), (-d, extent),
                 (-extent, d), (-extent, -d), (-d, -extent), (d, -extent))]

    # The low horizontal leg carries all four removable panels.
    section = ((.807, .026, 0, dark), (.807, .026, SOFFIT, dark),
               (.848, .012, SOFFIT, dark), (.848, .012, .043, iron),
               (.851, .014, .047, iron), (.876, .022, .047, rubbed),
               (HALF, .024, .043, dark), (HALF, .024, 0, dark))
    rings = [square(extent, clip, y) for extent, clip, y, _ in section]
    for row, (_, _, _, material) in enumerate(section):
        a, b = rings[row], rings[(row + 1) % len(rings)]
        for i in range(len(a)):
            j = (i + 1) % len(a)
            m.quad(material, a[i], a[j], b[j], b[i])


def _bolt(m, x, z, turn, metal, recess):
    # A chamfered hex head with a recessed key socket sits just above the deck.
    def ring(radius, y):
        return [_quarter((x + radius * cos(tau * i / 6), y,
                          z + radius * sin(tau * i / 6)), turn) for i in range(6)]

    lip, flat, key, floor = (ring(.016, DECK + .0002), ring(.014, .0505),
                             ring(.0055, .0505), ring(.0055, .0475))
    for i in range(6):
        j = (i + 1) % 6
        m.quad(metal, lip[i], flat[i], flat[j], lip[j])
        m.quad(metal, flat[i], key[i], key[j], flat[j])
        m.quad(recess, key[i], floor[i], floor[j], key[j])
    for i in range(1, 5):
        m.tri(recess, floor[0], floor[i + 1], floor[i])


def build(m):
    iron = m.mat("Paloma graphite casting", "#505751", .74, .41)
    recess = m.mat("Paloma deep iron", "#303834", .83, .32)
    frame = m.mat("Paloma frame oxide", "#424b47", .69, .50)
    rubbed = m.mat("Paloma worn arris", "#69716a", .49, .60)
    bolts = m.mat("Paloma silicon bronze fastener", "#9d8c6c", .46, .71)
    _frame(m, recess, frame, rubbed)
    for turn in range(4):
        # The paired fasteners at each joint share a frame tongue underneath.
        tongue = [_quarter((x, 0, z), turn) for x, z in
                  ((.710, -.048), (.807, -.063), (.807, .063), (.710, .048))]
        m.prism(frame, [(x, z) for x, _, z in tongue], .002, SOFFIT)
        for inner, count, start, end in ((True, 6, 0, FORK), (False, 12, FORK, 1)):
            for i in range(count):
                _panel_cell(m, turn, i / count, (i + 1) / count, start, end,
                            inner, iron, recess)
        _trim(m, turn, _circle, ((COLLAR, SOFFIT, recess), (BORE, SOFFIT, recess),
                                 (BORE, .043, rubbed), (.370, .049, iron),
                                 (.382, .049, rubbed), (COLLAR, DECK, iron)), 12, recess)
        _trim(m, turn, _square, ((EDGE, DECK, iron), (.845, .044, recess),
                                 (.845, SOFFIT, recess), (EDGE, SOFFIT, recess)), 2, recess)
        for u in (0, 1):
            edge = [_point(_fan(u, reach), y, turn) for reach, y in
                    ((0, SOFFIT), (0, DECK), (1, DECK), (1, SOFFIT))]
            m.quad(recess, *(edge if u == 0 else reversed(edge)))
        _bolt(m, .745, .031, turn, bolts, recess)
        _bolt(m, .031, .745, turn, bolts, recess)
