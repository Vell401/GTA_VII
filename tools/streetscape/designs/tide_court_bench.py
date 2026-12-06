"""A two-sided plaza seat cast in five pieces, with a ceramic tide line."""
from math import cos, degrees, pi, radians, sin, sqrt


TITLE = "Скамья-полумесяц Tide Court"
CATEGORY = "Скамьи и отдых"

RADIUS = 2.48
HALF_WIDTH = .48
CUTS = tuple(RADIUS * radians(angle) for angle in (-54, -34, -12, 12, 34, 54))


def _casting_stations(section):
    left_tip = section == 0
    right_tip = section == len(CUTS) - 2
    start = CUTS[section] + (0 if left_tip else .006)
    end = CUTS[section + 1] - (0 if right_tip else .006)
    left_radius = .105 if left_tip else .024
    right_radius = .105 if right_tip else .024
    first = start + left_radius
    last = end - right_radius
    stations = [first + (last - first) * i / 6 for i in range(7)]
    for edge, direction, radius, tip in ((start, 1, left_radius, left_tip),
                                          (end, -1, right_radius, right_tip)):
        for fraction in ((0, .13, .48) if tip else (0, .29)):
            stations.append(edge + direction * radius * fraction)

    shape = []
    for s in sorted(stations):
        gap, radius, tip = ((s - start, left_radius, left_tip) if s < (start + end) / 2
                            else (end - s, right_radius, right_tip))
        # A quarter circle in plan softens the external corners. The adjoining
        # castings have a much smaller radius so their expansion joints stay thin.
        inset = radius - sqrt(max(0, radius * radius - max(0, radius - gap) ** 2))
        lip = .024 if tip else .009
        roll = lip * max(0, 1 - gap / (lip * 1.65)) ** 2
        shape.append((s, HALF_WIDTH - inset, roll))
    return shape


CASTINGS = [_casting_stations(i) for i in range(len(CUTS) - 1)]
Z_CENTER = .5 * (
    min((RADIUS - w) * cos(s / RADIUS) for casting in CASTINGS for s, w, _ in casting)
    + max((RADIUS + w) * cos(s / RADIUS) for casting in CASTINGS for s, w, _ in casting)
)


def _point(s, radial, height):
    angle = s / RADIUS
    return ((RADIUS + radial) * sin(angle), height, (RADIUS + radial) * cos(angle) - Z_CENTER)


def _tide_line(s):
    return .071 * sin(1.86 * s + .32) + .022 * sin(3.45 * s - .45)


def _seat_ring(station):
    s, w, roll = station
    line = _tide_line(s)
    # The crown sheds water to both sides. Each outside lip rolls through
    # three eased arrises before the face turns under towards the plinth.
    section = (
        (-w + .045, .453 - roll), (line - .035, .464 - roll), (line + .035, .464 - roll),
        (w - .045, .453 - roll), (w - .021, .448 - roll), (w - .006, .433 - roll),
        (w, .412 - roll), (w - .005, .250), (w - .024, .226),
        (w - .081, .184 + .60 * roll), (-w + .081, .184 + .60 * roll),
        (-w + .024, .226), (-w + .005, .250), (-w, .412 - roll),
        (-w + .006, .433 - roll), (-w + .021, .448 - roll),
    )
    return [_point(s, radial, y) for radial, y in section]


def _mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def _tile(m, glaze, grout, corners, length):
    a, b, c, d = corners
    # Both the grout and the stone occupy the top surface. The little tiles
    # stay flush as the ribbon turns through the crown and over its end roll.
    bevel = min(.12, .0028 / length)
    p, q = _mix(a, b, .034), _mix(b, a, .034)
    t, r = _mix(d, c, .034), _mix(c, d, .034)
    inner = (_mix(p, t, bevel), _mix(q, r, bevel), _mix(r, q, bevel), _mix(t, p, bevel))
    for i in range(4):
        j = (i + 1) % 4
        m.quad(grout, corners[i], corners[j], inner[j], inner[i])
    m.quad(glaze, *inner)


def _seat(m, index, casting, stone, glazes, grout):
    rings = [_seat_ring(station) for station in casting]
    pattern = (0, 0, 1, 0, 2, 1, 0, 0, 1, 2, 0, 1, 0, 0)
    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        arc = casting[k + 1][0] - casting[k][0]
        for i in range(len(a)):
            j = (i + 1) % len(a)
            face = (a[i], a[j], b[j], b[i])
            if i == 1:
                color = glazes[pattern[(index * 5 + k) % len(pattern)]]
                _tile(m, color, grout, face, arc)
            else:
                m.quad(stone, *face)
    for end, side in ((0, -1), (-1, 1)):
        s = casting[end][0]
        ring = rings[end]
        terminal = s in (CUTS[0], CUTS[-1])
        center = _point(s, _tide_line(s), .309)
        for i, a in enumerate(ring):
            b = ring[(i + 1) % len(ring)]
            material = glazes[0] if terminal and i == 1 else stone
            edge = (b, a) if side < 0 else (a, b)
            m.tri(material, center, *edge)


def _foot_span(casting):
    return casting[0][0] + .118, casting[-1][0] - .118


def _plinth(m, casting, plinth, bed):
    start, end = _foot_span(casting)
    # A thin elastomer bearing takes the slab. The plinth below it flares
    # at the shoulder and draws in at floor level for heel clearance.
    section = ((-.308, .185), (.308, .185), (.308, .172), (.344, .167), (.344, .147),
               (.301, .012), (.289, 0), (-.289, 0), (-.301, .012), (-.344, .147),
               (-.344, .167), (-.308, .172))
    rings = [[_point(start + (end - start) * k / 3, v, y) for v, y in section] for k in range(4)]
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            m.quad(bed if i in (0, 1, 11) else plinth, a[i], a[j], b[j], b[i])
    for ring, s, side in ((rings[0], start, -1), (rings[-1], end, 1)):
        center = _point(s, 0, .085)
        for i, a in enumerate(ring):
            b = ring[(i + 1) % len(ring)]
            edge = (b, a) if side < 0 else (a, b)
            m.tri(plinth, center, *edge)


def _end_seal(m, s, side, bronze, enamel):
    angle = s / RADIUS
    radial = _tide_line(s)

    def point(v, y, depth):
        x, y, z = _point(s, radial + v, .309 + y)
        return x + side * depth * cos(angle), y, z - side * depth * sin(angle)

    # A small cast-bronze tide gauge finishes the tapered end of the inlay.
    rings = []
    for radius, depth in ((.043, 0), (.043, .003), (.039, .006), (.032, .006), (.030, .0045)):
        rings.append([point(radius * cos(i * pi / 9), -side * radius * sin(i * pi / 9), depth)
                      for i in range(18)])
    for rear, face in zip(rings, rings[1:]):
        for i in range(18):
            j = (i + 1) % 18
            m.quad(bronze, rear[i], rear[j], face[j], face[i])
    for i, edge in enumerate(rings[-1]):
        m.tri(enamel, point(0, 0, .0045), edge, rings[-1][(i + 1) % 18])
    for level in (-.007, .003):
        wave = ((-.019, -.002), (-.010, -.004), (.001, .001), (.011, .005), (.019, .003))
        for (u, a), (v, b) in zip(wave, wave[1:]):
            strip = (point(u, a + level, .005), point(u, a + level + .0025, .005),
                     point(v, b + level + .0025, .005), point(v, b + level, .005))
            m.quad(bronze, *(strip if side == 1 else reversed(strip)))


def _collision_arc(start, end, count, half_width, bottom, top):
    for i in range(count):
        angle = (start + (end - start) * (i + .5) / count) / RADIUS
        half_angle = (end - start) / (2 * count * RADIUS)
        chord_radius = RADIUS * cos(half_angle)
        center = (chord_radius * sin(angle), .5 * (bottom + top), chord_radius * cos(angle) - Z_CENTER)
        size = (2 * (RADIUS + half_width * .45) * sin(half_angle), top - bottom, 2 * half_width)
        yield center, size, degrees(angle)


COLLIDERS = []
for _casting in CASTINGS:
    COLLIDERS.extend(_collision_arc(_casting[0][0], _casting[-1][0], 3, .454, .184, .454))
    COLLIDERS.extend(_collision_arc(*_foot_span(_casting), 2, .314, 0, .184))


def build(m):
    shells = (m.mat("Tide Court honed shell concrete", "#e7d9bb", .62, finish="concrete"),
              m.mat("Tide Court pale sand concrete", "#e2d3b7", .63, finish="concrete"))
    plinth = m.mat("Tide Court sandblasted footing", "#847e6f", .89, finish="concrete")
    bed = m.mat("Tide Court bearing rubber", "#454740", .93)
    grout = m.mat("Tide Court mineral grout", "#c5b9a2", .78)
    glazes = (m.mat("Tide Court kelp green ceramic", "#468479", .39),
              m.mat("Tide Court celadon ceramic", "#82a294", .43),
              m.mat("Tide Court lagoon ceramic", "#366b69", .40))
    bronze = m.mat("Tide Court rubbed marine bronze", "#a58b59", .40, .65)
    for i, casting in enumerate(CASTINGS):
        _seat(m, i, casting, shells[i % 2], glazes, grout)
        _plinth(m, casting, plinth, bed)
    for s, side in ((CUTS[0], -1), (CUTS[-1], 1)):
        _end_seal(m, s, side, bronze, glazes[2])
