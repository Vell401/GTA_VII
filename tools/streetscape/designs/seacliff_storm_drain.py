"""Seacliff hinged gutter grate. The long fish-marked edge (-Z) meets the curb."""

from math import cos, hypot, pi, sin, tau


TITLE = "Ливнеприёмник Seacliff"
CATEGORY = "Дорога и парковка"

DECK = .041
HALF_X = .530
HALF_Z = .330
FIELD_X = .434
ROWS = (-.194, .014, .223)
COUNT = 20
HINGES = (-.310, .310)
LATCHES = (-.346, .346)

# Successive 10 mm approach steps approximate the cast bevel for a rolling
# wheel. A continuous upper contact surface bridges the pedestrian-size slots.
COLLIDERS = [
    ((0, .005, 0), (1.050, .010, .650), 0),
    ((0, .015, 0), (1.031, .010, .631), 0),
    ((0, .025, 0), (1.012, .010, .612), 0),
    ((0, .0355, 0), (.992, .011, .592), 0),
]


def _band(m, material, inside, outside):
    """Connect counter-clockwise XZ loops, including clipped corners and ramps."""
    for i, a in enumerate(inside):
        j = (i + 1) % len(inside)
        b, c, d = inside[j], outside[j], outside[i]
        m.tri(material, a, b, c)
        m.tri(material, a, c, d)


def _rim_loop(half_x, z_min, z_max, radius, y, drops, has_latches):
    # The long sides have stations for bearing and lock pockets. Keeping the
    # stations on every section makes the pockets part of the actual casting.
    points = []
    for x, z, angle in ((-half_x + radius, z_min + radius, pi),
                         (half_x - radius, z_min + radius, 1.5 * pi),
                         (half_x - radius, z_max - radius, 0),
                         (-half_x + radius, z_max - radius, .5 * pi)):
        for i in range(3):
            a = angle + i * pi / 4
            points.append((x + radius * cos(a), y, z + radius * sin(a)))
        if angle == pi:
            for center in HINGES:
                for dx, depth in ((-.054, 0), (-.048, drops[0]),
                                  (.048, drops[0]), (.054, 0)):
                    points.append((center + dx, y - depth, z_min))
        elif angle == 0 and has_latches:
            for center in reversed(LATCHES):
                for dx, depth in ((.021, 0), (.016, drops[1]),
                                  (-.016, drops[1]), (-.021, 0)):
                    points.append((center + dx, y - depth, z_max))
    return points


def _casting(m, sections):
    has_latches = any(section[6] for section in sections)
    loops = [_rim_loop(hx, near, far, radius, y, (hinge, lock), has_latches)
             for hx, near, far, radius, y, hinge, lock, _ in sections]
    for i, section in enumerate(sections):
        _band(m, section[-1], loops[i], loops[(i + 1) % len(loops)])


def _throat(m, wall, deep):
    def octagon(hx, hz, z, y, clip):
        return [(x, y, z + v) for x, v in
                ((hx, -hz + clip), (hx, hz - clip), (hx - clip, hz),
                 (-hx + clip, hz), (-hx, hz - clip), (-hx, -hz + clip),
                 (-hx + clip, -hz), (hx - clip, -hz))]

    # The catch basin narrows off-centre towards the curb. Its floor sits
    # below the grate even when the object stands on uncut pavement.
    floor = octagon(.337, .136, -.045, .0015, .033)
    heel = octagon(.365, .158, -.034, .004, .031)
    throat = octagon(.450, .250, 0, .0115, .021)
    lip = octagon(.454, .254, 0, .0125, .021)
    _band(m, deep, floor, heel)
    _band(m, wall, heel, throat)
    _band(m, wall, throat, lip)
    m.prism(deep, [(p[0], p[2]) for p in floor], 0, .0015)
    # Close the underside of the pressed throat back to the bearing ledge.
    underside = [(x, 0, z) for x, _, z in floor]
    rim = [(x, 0, z) for x, _, z in lip]
    _band(m, wall, rim, underside)
    _band(m, wall, lip, rim)


def _field(m, iron, rubbed, cheek):
    def point(u, z, y):
        # Vanes lean into the middle bridge. Their sweep eases to a straight
        # joint with the outer casting at both ends of the bank.
        if z <= ROWS[1]:
            t = (z - ROWS[0]) / (ROWS[1] - ROWS[0])
        else:
            t = (ROWS[2] - z) / (ROWS[2] - ROWS[1])
        bow = .018 * (2 * t - 1) * (1 - (2 * u - 1) ** 6)
        return ((2 * u - 1) * FIELD_X + bow, y, z)

    def slot(mid, near, far, radius, trim, y):
        h = radius / (2 * FIELD_X)
        a, b = near + trim, far - trim
        return [point(u, z, y) for u, z in
                ((mid - h, a + .0055), (mid, a), (mid + h, a + .0055),
                 (mid + h, b - .0055), (mid, b), (mid - h, b - .0055))]

    # Four corner vertices and six vertices around each opening. The same
    # connectivity closes both faces of the removable cast cover.
    cap = ((0, 1, 5), (0, 5, 4), (1, 6, 5),
           (1, 2, 7), (1, 7, 6), (2, 3, 8),
           (2, 8, 7), (3, 9, 8), (3, 0, 4), (3, 4, 9))
    for near, far in zip(ROWS, ROWS[1:]):
        for i in range(COUNT):
            u, v = i / COUNT, (i + 1) / COUNT
            mid = (u + v) * .5
            rolled = slot(mid, near, far, .0080, .009, DECK)
            neck = slot(mid, near, far, .0062, .0108, .039)
            lower = slot(mid, near, far, .0070, .0100, .017)
            for y, rim, material in ((DECK, rolled, iron), (.017, lower, cheek)):
                ring = [point(u, near, y), point(v, near, y),
                        point(v, far, y), point(u, far, y), *rim]
                for a, b, c in cap:
                    if y == DECK:
                        m.tri(material, ring[c], ring[b], ring[a])
                    else:
                        m.tri(material, ring[a], ring[b], ring[c])
            _band(m, rubbed, neck, rolled)
            _band(m, cheek, lower, neck)


def _barrel(m, material, x0, x1, radius):
    def ring(x):
        return [(x, .0308 + radius * cos(tau * i / 10),
                 -.274 + radius * sin(tau * i / 10)) for i in range(10)]

    left, right = ring(x0), ring(x1)
    _band(m, material, left, right)
    for i in range(1, 9):
        m.tri(material, left[0], left[i + 1], left[i])
        m.tri(material, right[0], right[i], right[i + 1])


def _latch(m, x, iron, rubbed, deep):
    def ring(radius, y, hexagonal=False):
        points = []
        for i in range(12):
            r = radius * (.8660254 if hexagonal and i % 2 else 1)
            a = tau * i / 12
            points.append((x + r * cos(a), y, .252 + r * sin(a)))
        return points

    socket = ring(.0048, .03925, True)
    key = ring(.0048, .04165, True)
    crown = ring(.0120, .04165)
    seat = ring(.0152, .0396)
    _band(m, deep, socket, key)
    _band(m, rubbed, key, crown)
    _band(m, iron, crown, seat)
    for i in range(1, 11):
        m.tri(deep, socket[0], socket[i + 1], socket[i])


def _cast_stroke(m, metal, path):
    """Mitered raised lettering with flat stroke ends on the foundry marker."""
    closed = path[0] == path[-1]
    points = path[:-1] if closed else path
    across = []
    for i, (x, z) in enumerate(points):
        ends = ((i - 1, i), (i, i + 1))
        tangents = []
        for a, b in ends:
            if not closed and (a < 0 or b >= len(points)):
                continue
            (x0, z0), (x1, z1) = points[a % len(points)], points[b % len(points)]
            length = hypot(x1 - x0, z1 - z0)
            tangents.append((-(z1 - z0) / length, (x1 - x0) / length))
        nx = sum(t[0] for t in tangents)
        nz = sum(t[1] for t in tangents)
        gain = .00084 / (nx * tangents[0][0] + nz * tangents[0][1])
        left, right = (x + nx * gain, z + nz * gain), (x - nx * gain, z - nz * gain)
        across.append((left, right))

    def at(pair, y):
        return (pair[0], y, pair[1])

    for i in range(len(points) if closed else len(points) - 1):
        left, right = across[i]
        next_left, next_right = across[(i + 1) % len(points)]
        low, high = .04134, .042
        m.quad(metal, at(left, high), at(next_left, high), at(next_right, high), at(right, high))
        m.quad(metal, at(left, low), at(next_left, low), at(next_left, high), at(left, high))
        m.quad(metal, at(right, high), at(next_right, high), at(next_right, low), at(right, low))
    if not closed:
        for i, j in ((0, 0), (-1, 1)):
            left, right = across[i][j], across[i][1 - j]
            m.quad(metal, at(left, low), at(left, high), at(right, high), at(right, low))


def _marker(m, patina, bronze, cheek):
    z = -.229
    # Cast-in coastal runoff marker, readable standing on the -Z sidewalk.
    def rectangle(hw, hd, clip):
        return [(x, z + v) for x, v in
                ((hw, -hd + clip), (hw, hd - clip), (hw - clip, hd),
                 (-hw + clip, hd), (-hw, hd - clip), (-hw, -hd + clip),
                 (-hw + clip, -hd), (hw - clip, -hd))]

    edge = rectangle(.124, .021, .009)
    centre = rectangle(.121, .018, .0075)
    m.prism(patina, centre, .0408, .04134)
    _band(m, bronze, [(x, .04134, v) for x, v in centre],
          [(x, .04142, v) for x, v in edge])
    outline = ((-29, -9), (-16, -3), (-5, -8), (8, -8), (18, -5), (24, -.8),
               (19, 3), (10, 7), (4, 8), (-1, 13), (-6, 8), (-15, 4),
               (-29, 10), (-26, 1))
    m.prism(bronze, [(.087 - u * .001, z + v * .001) for u, v in outline],
            .0413, .04185)
    m.cyl(cheek, (.0715, .04191, z + .0018), .00165, .00014, 8)

    glyphs = {
        "N": ((0, 0), (0, 10), (6.2, 0), (6.2, 10)),
        "O": ((1.5, 0), (4.7, 0), (6.2, 1.6), (6.2, 8.4),
              (4.7, 10), (1.5, 10), (0, 8.4), (0, 1.6), (1.5, 0)),
        "D": ((0, 0), (0, 10), (3.4, 10), (6.2, 7.3), (6.2, 2.7), (3.4, 0), (0, 0)),
        "U": ((0, 10), (0, 2), (1.8, 0), (4.4, 0), (6.2, 2), (6.2, 10)),
        "M": ((0, 0), (0, 10), (3.1, 4), (6.2, 10), (6.2, 0)),
        "P": ((0, 0), (0, 10), (4.8, 10), (6.2, 8.4), (6.2, 6.4), (4.8, 5), (0, 5)),
        "I": ((3.1, 0), (3.1, 10)),
        "G": ((6.2, 8.5), (4.7, 10), (1.5, 10), (0, 8.4), (0, 1.6),
              (1.5, 0), (4.7, 0), (6.2, 1.6), (6.2, 4.5), (3.6, 4.5)),
    }
    pen = .052
    for letter in "NO DUMPING":
        if letter == " ":
            pen -= .006
            continue
        _cast_stroke(m, bronze, [(pen - u * .0018, z + (v - 5) * .0018)
                                 for u, v in glyphs[letter]])
        pen -= .0181


def build(m):
    iron = m.mat("Seacliff graphite iron", "#505a56", .77, .39)
    cheek = m.mat("Seacliff cast recess", "#333a36", .85, .27)
    rubbed = m.mat("Seacliff worn vanes", "#677068", .58, .54)
    wall = m.mat("Seacliff oxide throat", "#343933", .91, .16)
    deep = m.mat("Seacliff deep sump", "#192223", .95, .09)
    bronze = m.mat("Seacliff rubbed bronze", "#a99b73", .62, .60)
    patina = m.mat("Seacliff patinated bronze", "#586e60", .81, .39)

    # Profiles pass from the inside ledge up over the two arrises and back
    # around the underside. The roadway approach bevel is cast into the rim.
    _casting(m, (
        (.453, -.253, .253, .022, 0, 0, 0, cheek),
        (.453, -.253, .253, .022, .013, 0, 0, cheek),
        (.476, -.277, .277, .026, .013, 0, 0, cheek),
        (.476, -.277, .277, .026, .037, .014, 0, rubbed),
        (.480, -.281, .281, .029, DECK, .014, 0, iron),
        (.489, -.290, .290, .030, DECK, .010, 0, rubbed),
        (.494, -.295, .295, .032, .039, 0, 0, iron),
        (HALF_X, -HALF_Z, HALF_Z, .042, .002, 0, 0, cheek),
        (HALF_X, -HALF_Z, HALF_Z, .042, 0, 0, 0, cheek),
    ))
    _casting(m, (
        (FIELD_X, ROWS[0], ROWS[2], 0, DECK, 0, 0, iron),
        (.459, -.247, .252, .014, DECK, 0, .0028, iron),
        (.467, -.268, .268, .023, DECK, .015, 0, rubbed),
        (.471, -.272, .272, .025, .0385, .0135, 0, cheek),
        (.471, -.272, .272, .025, .0135, 0, 0, cheek),
        (FIELD_X, ROWS[0], ROWS[2], 0, .017, 0, 0, cheek),
    ))
    _field(m, iron, rubbed, cheek)
    _throat(m, wall, deep)
    for x in HINGES:
        _barrel(m, bronze, x - .0475, x + .0475, .0034)
        for a, b in ((-.045, -.026), (-.023, .023), (.026, .045)):
            _barrel(m, rubbed, x + a, x + b, .0092)
            toward_grate = a == -.023
            end_z = -.251 if toward_grate else -.292
            m.box(iron, (x + (a + b) * .5, .0275, (-.274 + end_z) * .5),
                  (b - a, .005, abs(end_z + .274)))
    for x in LATCHES:
        _latch(m, x, cheek, rubbed, deep)
    _marker(m, patina, bronze, cheek)
