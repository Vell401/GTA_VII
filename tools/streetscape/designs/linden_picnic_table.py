"""Linden park table with a long roll-under end and two pierced steel trestles."""
from math import cos, dist, sin, tau


TITLE = "Пикниковый стол Linden"
CATEGORY = "Скамьи и отдых"

TRESTLES = (-.86, .43)
TABLE_HALF = 1.255
TABLE_TOP = .787
TABLE_THICK = .045
TABLE_PITCH = .146
TABLE_BOARD = .139
SEAT_START, SEAT_END = -1.237, .724
SEAT_Z = .700
SEAT_TOP = .457
SEAT_THICK = .043
SEAT_BOARD = .151
SEAT_PITCH = .159

COLLIDERS = [
    ((0, TABLE_TOP - TABLE_THICK / 2, 0),
     (2 * TABLE_HALF, TABLE_THICK, 5 * TABLE_PITCH + TABLE_BOARD), 0),
]
for _side in (-1, 1):
    COLLIDERS.append((((SEAT_START + SEAT_END) / 2, SEAT_TOP - SEAT_THICK / 2, _side * SEAT_Z),
                      (SEAT_END - SEAT_START, SEAT_THICK, SEAT_BOARD + SEAT_PITCH), 0))
    COLLIDERS.append(((-.055, .721, _side * .250), (2.16, .038, .046), 0))
for _x in TRESTLES:
    COLLIDERS.append(((_x, .389, 0), (.090, .044, 1.60), 0))
    for _side in (-1, 1):
        # A stepped approximation follows each raked leg down to its foot.
        for _y, _z, _h, _d in ((.126, .521, .252, .204),
                                (.364, .424, .224, .198),
                                (.578, .334, .204, .176)):
            COLLIDERS.append(((_x, _y, _side * _z), (.092, _h, _d), 0))


def _plank(m, wood, endwood, start, end, z, top, width, thickness, seed):
    # Ease the long arrises and pull each end corner in another 9 mm.
    # The grain follows the length and turns continuously over the shoulders.
    def section(x, inset):
        w = width / 2 - inset
        upper = top - inset * .28
        lower = top - thickness + inset * .28
        return [(x, y, z + v) for v, y in (
            (-w, upper - .006), (-w + .002, upper - .002), (-w + .006, upper),
            (w - .006, upper), (w - .002, upper - .002), (w, upper - .006),
            (w, lower + .004), (w - .004, lower), (-w + .004, lower), (-w, lower + .004))]

    rings = [section(x, inset) for x, inset in (
        (start, .009), (start + .012, 0), (end - .012, 0), (end, .009))]
    u = [seed * .271]
    for i, p in enumerate(rings[1]):
        u.append(u[-1] + dist(p, rings[1][(i + 1) % len(rings[1])]) / .94)
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            face = (a[i], a[j], b[j], b[i])
            uv = [(across, p[0] / 1.38 + seed * .339)
                  for p, across in zip(face, (u[i], u[i + 1], u[i + 1], u[i]))]
            m._face(wood, face, uv)
    for ring in (list(reversed(rings[0])), rings[-1]):
        center = (ring[0][0], top - thickness / 2, z)
        for i, p in enumerate(ring):
            m.tri(endwood, center, p, ring[(i + 1) % len(ring)])


def _dome(m, metal, x, y, z):
    # A shallow carriage head with its rim set into the board.
    radius = .0087
    circles = [[(x + r * cos(i * tau / 8), y + h, z - r * sin(i * tau / 8))
                for i in range(8)] for r, h in ((radius, 0), (.0062, .00165))]
    rim, crown = circles
    for i in range(8):
        j = (i + 1) % 8
        m.quad(metal, rim[i], rim[j], crown[j], crown[i])
        m.tri(metal, crown[i], crown[j], (x, y + .0024, z))


def _leg(m, paint, x, side):
    rings = []
    for y, center, w, d in ((.012, .572, .089, .104), (.050, .562, .089, .108),
                            (.267, .465, .082, .098), (.684, .286, .082, .092),
                            (.714, .278, .082, .092)):
        w, d = w / 2, d / 2
        r = .006
        outline = ((-w, -d + r), (-w, d - r), (-w + r, d), (w - r, d),
                   (w, d - r), (w, -d + r), (w - r, -d), (-w + r, -d))
        rings.append([(x + u, y, side * center + v) for u, v in outline])
    for low, high in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            m.quad(paint, low[i], low[j], high[j], high[i])
    for ring in (list(reversed(rings[0])), rings[-1]):
        center = tuple(sum(axis) / 8 for axis in zip(*ring))
        for i in range(8):
            m.tri(paint, center, ring[i], ring[(i + 1) % 8])


def _seat_web(m, paint, x, side):
    # Boxed outrigger with a punched opening. Its narrow tip meets the seat
    # bearer and its broad heel is welded to the sloping trestle leg.
    outline = ((.408, .220), (.461, .237), (.743, .352), (.795, .380),
               (.791, .395), (.435, .395), (.369, .346), (.382, .267))
    opening = ((.482, .301), (.509, .302), (.649, .351), (.651, .357),
               (.645, .361), (.491, .361), (.467, .343), (.466, .323))
    def rings(at):
        loops = [[(at, y, side * z) for z, y in profile] for profile in (outline, opening)]
        if side > 0:
            for loop in loops:
                loop.reverse()
        return loops
    low, low_hole = rings(x - .026)
    high, high_hole = rings(x + .026)
    for i in range(8):
        j = (i + 1) % 8
        m.quad(paint, low[i], low[j], high[j], high[i])
        m.quad(paint, low_hole[j], low_hole[i], high_hole[i], high_hole[j])
        m.quad(paint, high[i], high[j], high_hole[j], high_hole[i])
        m.quad(paint, low_hole[i], low_hole[j], low[j], low[i])


def build(m):
    boards = [m.mat(name, shade, .60, finish="wood") for name, shade in (
        ("Linden honey cypress", "#c39164"), ("Linden heartwood", "#b18057"),
        ("Linden mellow cypress", "#c69870"))]
    endwood = m.mat("Linden sealed end grain", "#a97d59", .73)
    paint = m.mat("Linden eucalyptus enamel", "#41665a", .49, .31)
    zinc = m.mat("Linden brushed galvanized steel", "#81948e", .46, .57)
    metal = m.mat("Linden stainless fixings", "#bcc4b9", .37, .73)

    # Galvanized channels take the cantilever in bending. Their undersides
    # stay 702 mm above the ground at the approach from +X.
    for side in (-1, 1):
        z = side * .250
        for y in (.704, .738):
            m.box(zinc, (-.055, y, z), (2.16, .004, .046))
        m.box(zinc, (-.055, .721, z + side * .021), (2.16, .030, .004))
    headers = (*TRESTLES, .985)
    for x in headers:
        m.box(zinc, (x, .736, 0), (.078, .012, .831))
    for x in TRESTLES:
        # Welded head and seat bearers pick up both halves of each trestle.
        m.box(paint, (x, .713, 0), (.088, .034, .765))
        m.box(paint, (x, .383, 0), (.086, .033, 1.578))
        for side in (-1, 1):
            _leg(m, paint, x, side)
            _seat_web(m, paint, x, side)
            z = side * .572
            shoe = ((-.081, -.056), (-.068, -.071), (.066, -.071), (.081, -.056),
                    (.081, .056), (.066, .071), (-.068, .071), (-.081, .056))
            m.prism(paint, [(x + u, z + v) for u, v in shoe], 0, .014)
            for offset in (-.063, .063):
                m.cyl(zinc, (x + offset, .0155, z), .012, .003, 10)
                m.cyl(metal, (x + offset, .020, z), .008, .006, 6)
            m.box(zinc, (x, .4065, side * SEAT_Z), (.097, .015, .279))
        # The opposing braces resist racking along the length of the table.
        junction_x = -.24 if x < 0 else -.10
        m.beam(paint, (x, .388, 0), (junction_x, .731, 0), .039, .035)
    m.box(zinc, (-.17, .733, 0), (.236, .018, .542))

    wood_order = (1, 0, 0, 2, 1, 0)
    for i, timber in enumerate(wood_order):
        z = (i - 2.5) * TABLE_PITCH
        _plank(m, boards[timber], endwood, -TABLE_HALF, TABLE_HALF, z,
               TABLE_TOP, TABLE_BOARD, TABLE_THICK, i)
        for x in headers:
            _dome(m, metal, x, TABLE_TOP, z)
    for side in (-1, 1):
        for i in range(2):
            z = side * (SEAT_Z + (i - .5) * SEAT_PITCH)
            seed = 6 + i + int(side > 0) * 2
            _plank(m, boards[(seed + 1) % 3], endwood, SEAT_START, SEAT_END, z,
                   SEAT_TOP, SEAT_BOARD, SEAT_THICK, seed)
            for x in TRESTLES:
                _dome(m, metal, x, SEAT_TOP, z)
