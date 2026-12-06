"""Short pedestrian pedestal with a hooded LED head and a side-mounted call station."""

from math import cos, hypot, pi, radians, sin, tau


TITLE = "Пешеходный светофор Coral"
CATEGORY = "Дорога и парковка"

MAST_Z = .045
HEAD_Y = 2.384
CALL_YAW = -68
_C, _S = cos(radians(CALL_YAW)), sin(radians(CALL_YAW))


def _at_button(x, y, z):
    return (_C * x + _S * z, y, MAST_Z - _S * x + _C * z)


COLLIDERS = [
    ((0, .018, MAST_Z), (.304, .036, .328), 0),
    ((0, .095, MAST_Z), (.220, .118, .220), 0),
    ((0, .286, MAST_Z), (.165, .264, .165), 0),
    ((0, 1.278, MAST_Z), (.116, 1.72, .116), 0),
    (_at_button(0, 1.088, -.096), (.175, .387, .117), CALL_YAW),
    ((0, HEAD_Y, .034), (.692, .471, .215), 0),
    ((0, HEAD_Y + .201, -.136), (.644, .012, .139), 0),
    *[((side * .320, HEAD_Y + .076, -.114), (.009, .239, .086), 0)
      for side in (-1, 1)],
]


def _rounded(x, y, width, height, radius, steps=2):
    points = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        cx = x + sx * (width / 2 - radius)
        cy = y + sy * (height / 2 - radius)
        for j in range(steps + 1):
            angle = (i + j / steps) * pi / 2
            points.append((cx + radius * cos(angle), cy + radius * sin(angle)))
    return points


def _join(m, mat, first, second):
    for i, a in enumerate(first):
        j = (i + 1) % len(first)
        m.quad(mat, a, first[j], second[j], second[i])


def _cap(m, mat, ring, reverse=False):
    for i in range(1, len(ring) - 1):
        a, b = (i + 1, i) if reverse else (i, i + 1)
        m.tri(mat, ring[0], ring[a], ring[b])


def _turn(m, x, z, sections, sides, cap=True):
    """Turn a footing or fitting seated on another casting."""
    circle = [(cos(i * tau / sides), sin(i * tau / sides)) for i in range(sides)]
    previous = None
    for level, radius, mat in sections:
        ring = [(x + radius * u, level, z + radius * v) for u, v in circle]
        if previous is not None:
            _join(m, mat, ring, previous)
        previous = ring
    if cap:
        _cap(m, mat, ring, reverse=True)


def _pedestal(m, iron, zinc, bright, rubber):
    footprint = _rounded(0, MAST_Z, .304, .328, .034)
    bottom = [(x, 0, z) for x, z in footprint]
    toe = [(x, .028, z) for x, z in footprint]
    rim = [(x, .036, z) for x, z in _rounded(0, MAST_Z, .298, .322, .033)]
    _cap(m, iron, bottom)
    _join(m, iron, toe, bottom)
    _join(m, zinc, rim, toe)
    _cap(m, zinc, rim, reverse=True)
    for x in (-.109, .109):
        for dz in (-.120, .120):
            z = MAST_Z + dz
            _turn(m, x, z, ((.036, .019, zinc), (.041, .019, zinc)), 10)
            _turn(m, x, z, ((.041, .015, bright), (.054, .015, bright),
                            (.057, .013, zinc)), 6)

    # The cast boot flares to the anchor plate and carries the wiring handhole.
    boot = (
        (.036, .119), (.050, .123), (.074, .123), (.088, .115),
        (.152, .088), (.181, .085), (.365, .085), (.384, .082), (.408, .066))
    _turn(m, 0, MAST_Z, [(y, r, iron) for y, r in boot]
          + [(.415, .066, bright), (.415, .059, bright)], 12, cap=False)
    for mat, w, h, near in ((rubber, .096, .156, -.046), (iron, .087, .146, -.050)):
        m.profile(mat, _rounded(0, .263, w, h, .020), near, -.026)
    for y in (.212, .314):
        nut = [(.005 * cos(i * tau / 6), y + .005 * sin(i * tau / 6)) for i in range(6)]
        m.profile(bright, nut, -.052, -.049)
    m.cyl(zinc, (0, 1.230, MAST_Z), .061, 1.65, 20, .053)
    _turn(m, 0, MAST_Z, ((2.028, .053, iron), (2.028, .066, iron),
                          (2.062, .066, iron), (2.094, .046, iron),
                          (2.095, .042, zinc), (2.125, .042, zinc),
                          (2.125, .066, iron), (2.153, .072, iron)), 12, cap=False)


def _cabinet(m, paint, iron, rubber, optics, zinc, bright):
    # Start on the optical window and follow the reveal out to the casting.
    sections = [
        (optics, -.056, .607, .371, .026),
        (rubber, -.067, .619, .385, .030),
        (iron, -.075, .636, .405, .034),
        (iron, -.075, .674, .454, .040),
        (paint, -.066, .693, .474, .045),
        (paint, -.043, .700, .484, .050),
        (rubber, -.040, .696, .480, .049),
        (rubber, -.034, .696, .480, .049),
        (paint, -.031, .700, .484, .050),
        (paint, .078, .684, .468, .055),
        (paint, .121, .651, .435, .062),
        (paint, .148, .581, .387, .067),
    ]
    previous = None
    for mat, z, w, h, radius in sections:
        ring = [(x, y, z) for x, y in _rounded(0, HEAD_Y, w, h, radius, 3)]
        if previous is None:
            _cap(m, mat, ring[::-1])
        else:
            _join(m, mat, previous, ring)
        previous = ring
    _cap(m, paint, previous)

    # Three pressed rear stiffeners taper into the casting, like the conduit boss below.
    for dy, width in ((-.103, .319), (0, .404), (.103, .319)):
        root = [(x, y, .148) for x, y in _rounded(0, HEAD_Y + dy, width, .030, .013)]
        crest = [(x, y, .157) for x, y in _rounded(0, HEAD_Y + dy, width - .023, .012, .005)]
        _join(m, paint, root, crest)
        _cap(m, paint, crest)

    # Paired hinges on one edge and two over-centre toggle catches on the other.
    for y in (HEAD_Y - .130, HEAD_Y + .130):
        m.box(iron, (.345, y, -.033), (.012, .044, .079))
        for dy in (-.020, .020):
            m.cyl(paint, (.348, y + dy, -.038), .012, .031, 8)
        m.cyl(zinc, (.348, y, -.038), .010, .013, 8)
        _turn(m, .348, -.038, ((y + .0355, .009, bright), (y + .039, .009, bright)), 8)
        m.box(iron, (-.346, y, -.008), (.013, .031, .030))
        m.box(bright, (-.354, y, -.035), (.008, .023, .062))
        m.box(iron, (-.351, y, -.065), (.011, .034, .011))


def _hood(m, iron, rubber):
    # The front edge of the two cheeks recedes towards the bottom for oblique views.
    left = [(-.316, -.166, -.084, -1, 0), (-.316, -.088, -.107, -1, 0),
            (-.316, .040, -.153, -1, 0), (-.316, .166, -.201, -1, 0)]
    for i in range(1, 5):
        a = pi - i * pi / 8
        left.append((-.282 + .034 * cos(a), .166 + .034 * sin(a),
                     -.201 - .008 * sin(a), cos(a), sin(a)))
    path = left + [(-x, y, z, -nx, ny) for x, y, z, nx, ny in reversed(left)]
    sections = []
    for x, y, front, nx, ny in path:
        y += HEAD_Y
        sections.append(((x + .006 * nx, y + .006 * ny, -.069),
                         (x + .006 * nx, y + .006 * ny - .004, front + .005),
                         (x + .004 * nx, y + .004 * ny - .004, front),
                         (x, y - .004, front + .002),
                         (x, y, -.069)))
    for first, second in zip(sections, sections[1:]):
        for i, mat in enumerate((iron, iron, iron, rubber, iron)):
            j = (i + 1) % len(first)
            m.quad(mat, first[i], second[i], second[j], first[j])
    _cap(m, iron, sections[0])
    _cap(m, iron, sections[-1][::-1])


_HAND = (
    "......##......",
    "...##.##......",
    "...##.##.##...",
    "...##.##.##...",
    "...##.##.##.##",
    "...##.##.##.##",
    "...##.##.##.##",
    "...###########",
    ".#.###########",
    "##.###########",
    "###.##########",
    ".#############",
    "..############",
    "...##########.",
    "....#########.",
    ".....#######..",
    ".....#######..",
)


def _display(m, lit, dormant):
    # Screen coordinates grow to the reader's right when looking at local -Z.
    facets = [(.0073 * cos(i * tau / 6), .0073 * sin(i * tau / 6)) for i in range(6)]
    for row, pattern in enumerate(_HAND):
        for col, mark in enumerate(pattern):
            if mark == "#":
                u, y = -.268 + col * .0165, HEAD_Y + .135 - row * .0165
                ring = [(-u - dx, y + dy, -.0566) for dx, dy in facets]
                for i, p in enumerate(ring):
                    m.tri(lit, (-u, y, -.0597), p, ring[(i + 1) % len(ring)])

    a, b = .044, .103
    strokes = (((-a, b), (a, b)), ((a, b), (a, 0)), ((a, 0), (a, -b)),
               ((a, -b), (-a, -b)), ((-a, -b), (-a, 0)), ((-a, 0), (-a, b)),
               ((-a, 0), (a, 0)))
    for center, active in ((.078, (1, 2)), (.215, (0, 1, 6, 4, 3))):
        for i, ((x0, y0), (x1, y1)) in enumerate(strokes):
            length = hypot(x1 - x0, y1 - y0)
            dx, dy = (x1 - x0) / length, (y1 - y0) / length
            half, gap = .0105, .0030
            bevel = ((gap, 0), (gap + half, -half), (length - gap - half, -half),
                     (length - gap, 0), (length - gap - half, half), (gap + half, half))
            ring = [(-center - x0 - d * dx + s * dy,
                     HEAD_Y + y0 + d * dy + s * dx, -.057) for d, s in bevel]
            _cap(m, lit if i in active else dormant, ring)


def _call_station(m, paint, iron, rubber, zinc, bright, paper):
    # Two stainless bands fasten the call station to the side facing the approach.
    for y in (.954, 1.220):
        m.cyl(bright, (0, y, MAST_Z), .065, .018, 14)
        m.box(iron, _at_button(0, y, -.059), (.084, .046, .049), CALL_YAW)

    def relief(mat, outline, back, front):
        rear = [_at_button(x, y, back) for x, y in outline]
        face = [_at_button(x, y, front) for x, y in outline]
        _join(m, mat, face, rear)
        _cap(m, mat, face, reverse=True)

    def disc(mat, y, r, back, front, sides):
        relief(mat, [(r * cos(i * tau / sides), y + r * sin(i * tau / sides))
                     for i in range(sides)], back, front)

    sections = ((-.066, .142, .354, .033), (-.079, .170, .380, .038),
                (-.124, .179, .392, .041), (-.136, .175, .389, .039))
    rings = [[_at_button(x, y, z) for x, y in _rounded(0, 1.088, w, h, r)]
             for z, w, h, r in sections]
    _cap(m, paint, rings[0])
    for back, front in zip(rings, rings[1:]):
        _join(m, paint, front, back)
    _cap(m, paint, rings[-1][::-1])
    relief(rubber, _rounded(0, 1.088, .156, .364, .031), -.136, -.140)
    relief(iron, _rounded(0, 1.088, .149, .357, .028), -.140, -.143)
    relief(paper, _rounded(0, 1.186, .134, .137, .012), -.143, -.145)

    # A walker pictogram and a plain-language instruction sit above the vibrotactile pad.
    def stencil(points):
        _cap(m, iron, [_at_button(x, 1.214 + y, -.146) for x, y in points], reverse=True)

    stencil([(-.007 + .007 * cos(i * tau / 12), .030 + .007 * sin(i * tau / 12))
             for i in range(12)])
    for (x0, y0), (x1, y1), width in (
            ((-.005, .019), (.002, -.003), .014),
            ((-.005, .016), (-.014, .004), .007),
            ((-.014, .004), (-.025, .001), .006),
            ((-.002, .017), (.011, .012), .007),
            ((.011, .012), (.018, .003), .006),
            ((.001, -.001), (-.009, -.015), .010),
            ((-.009, -.015), (-.022, -.025), .008),
            ((.003, -.002), (.014, -.010), .010),
            ((.014, -.010), (.016, -.026), .008)):
        half = width / (2 * hypot(x1 - x0, y1 - y0))
        nx, ny = (y0 - y1) * half, (x1 - x0) * half
        stencil([(x0 - nx, y0 - ny), (x1 - nx, y1 - ny),
                 (x1 + nx, y1 + ny), (x0 + nx, y0 + ny)])
    m.sign("PUSH TO CROSS", _at_button(0, 1.158, -.1466), .123, .021, CALL_YAW, "#273733")

    button_y = 1.043
    disc(zinc, button_y, .061, -.143, -.148, 18)
    disc(rubber, button_y, .054, -.148, -.152, 18)
    disc(bright, button_y, .047, -.152, -.160, 18)
    arrow = [(-.032, 0), (-.006, -.020), (-.006, -.008), (.030, -.008),
             (.030, .008), (-.006, .008), (-.006, .020)]
    relief(iron, [(x, button_y + y) for x, y in arrow], -.160, -.1645)
    for i, width in enumerate((.042, .057, .065)):
        relief(rubber, _rounded(0, .927 + .010 * i, width, .004, .0015, 1), -.143, -.1445)
    for x in (-.055, .055):
        screw = [(x + .004 * cos(i * tau / 6), .960 + .004 * sin(i * tau / 6)) for i in range(6)]
        relief(bright, screw, -.143, -.145)


def build(m):
    iron = m.mat("Coral bottle-green powder coat", "#354e4a", .46, .32)
    paint = m.mat("Coral ochre cast aluminium", "#c79b57", .46, .32)
    zinc = m.mat("Coral dull galvanised steel", "#95a198", .52, .64)
    bright = m.mat("Coral rubbed stainless", "#bdc7ba", .33, .71)
    rubber = m.mat("Coral weather seals", "#202928", .75, .04)
    optics = m.mat("Coral smoke optical lens", "#1a2526", .25, .16)
    dormant = m.mat("Coral unlit segment", "#3b3e31", .37, .07)
    lit = m.mat("Coral amber diodes", "#ff963a", .36, emission=.96)
    paper = m.mat("Coral porcelain instruction plate", "#f0e5c7", .39, .09)
    _pedestal(m, iron, zinc, bright, rubber)
    _cabinet(m, paint, iron, rubber, optics, zinc, bright)
    _hood(m, iron, rubber)
    _display(m, lit, dormant)
    _call_station(m, paint, iron, rubber, zinc, bright, paper)
