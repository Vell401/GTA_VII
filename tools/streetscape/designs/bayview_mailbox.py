"""Bayview street collection box with a rolled crown and a rain-sheltered letter chute."""

from math import cos, hypot, pi, sin, tau


TITLE = "Почтовый ящик Bayview"
CATEGORY = "Чистота и сервис"
FRONT = -.237
BACK = .337
SPRING = 1.054
SIDE = .302
COLLIDERS = [
    ((sx * .241, .144, .050 + sz * .223), (.094, .288, .094), 0)
    for sx in (-1, 1) for sz in (-1, 1)
] + [
    ((0, .678, .050), (.600, .784, .569), 0),
    ((0, 1.124, .050), (.600, .108, .535), 0),
    ((0, 1.218, .050), (.600, .080, .435), 0),
    ((0, 1.287, .050), (.600, .058, .287), 0),
    ((0, 1.058, -.281), (.481, .038, .120), 0),
]


def _rounded(x, y, width, height, radius, steps=3):
    outline = []
    for corner, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        cx = x + sx * (width / 2 - radius)
        cy = y + sy * (height / 2 - radius)
        for i in range(steps + 1):
            angle = (corner + i / steps) * pi / 2
            outline.append((cx + radius * cos(angle), cy + radius * sin(angle)))
    return outline


def _band(m, mat, first, second):
    for i in range(len(first)):
        m.quad(mat, first[i-1], second[i-1], second[i], first[i])


def _cap(m, mat, center, loop, reverse=False):
    for i in range(len(loop)):
        a, b = loop[i-1], loop[i]
        if reverse:
            a, b = b, a
        m.tri(mat, center, a, b)


def _panel(m, mat, x, y, width, height, radius, seat, face, bevel):
    def ring(inset, z):
        return [(u, v, z) for u, v in _rounded(
            x, y, width - 2*inset, height - 2*inset, radius - inset)]

    rim, top = ring(0, seat), ring(bevel, face)
    if face < seat:
        _band(m, mat, rim, top)
    else:
        _band(m, mat, top, rim)
    _cap(m, mat, (x, y, face), top, face < seat)


def _section(inset):
    """Side stamping, described in Z/Y from its sill around the rolled top."""
    front, back = FRONT + inset, BACK - inset
    bottom = .289 + inset
    points = [(front + .019, bottom), (back - .019, bottom),
              (back, bottom + .019), (back, SPRING)]
    for i in range(1, 20):
        a = i * pi / 20
        points.append((.050 + (.287 - inset) * cos(a), SPRING + (.272 - inset) * sin(a)))
    points.extend([(front, SPRING), (front, bottom + .019)])
    return points


def _shell(m, paint, trim):
    def ring(x, inset):
        return [(x, y, z) for z, y in _section(inset)]

    def crown_normal(point):
        ny = (point[1] - SPRING) / .272**2
        nz = (point[2] - .050) / .287**2
        length = hypot(ny, nz)
        return (0, ny/length, nz/length)

    left, right = ring(-.283, 0), ring(.283, 0)
    for i in range(len(left)):
        if i == len(left) - 2:
            continue  # The flat front sheet is punched for the chute.
        j = (i + 1) % len(left)
        points = (left[i], right[i], right[j], left[j])
        if 3 <= i < len(left) - 2:
            m._face(paint, points, normals=[crown_normal(p) for p in points])
        else:
            m.quad(paint, *points)

    def front_sheet(x0, x1, y0, y1):
        m.quad(paint, (x0, y0, FRONT), (x0, y1, FRONT),
               (x1, y1, FRONT), (x1, y0, FRONT))

    front_sheet(-.283, .283, .308, .955)
    front_sheet(-.283, .283, 1.035, SPRING)
    front_sheet(-.283, -.222, .955, 1.035)
    front_sheet(.222, .283, .955, 1.035)

    # A folded seam stands proud of each cheek. The broad pressed field sits
    # below its highlight so the city mark is protected when boxes are moved.
    for side in (-1, 1):
        previous = ring(side * .283, 0)
        for x, inset, material in ((.293, -.004, paint), (.300, -.004, paint),
                                   (.305, .001, paint), (.305, .007, paint),
                                   (.299, .013, trim), (SIDE, .022, paint)):
            current = ring(side * x, inset)
            if side > 0:
                _band(m, material, previous, current)
            else:
                _band(m, material, current, previous)
            previous = current
        _cap(m, paint, (side * SIDE, .765, .050), previous, side > 0)

    for x in (-.162, .162):
        _panel(m, paint, x, .671, .032, .528, .015, BACK, BACK + .007, .005)


def _feet(m, trim, zinc, bright):
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * .241, .050 + sz * .217
            m.prism(zinc, _rounded(x, z, .106, .115, .016), 0, .013)
            # Each splayed leg is a folded steel angle. Its open inner corner
            # leaves the anchor head accessible from below the collection pan.
            shape = [(0, .009), (.009, 0), (.064, 0), (.064, .010),
                     (.012, .010), (.012, .065), (0, .065)]
            low = [(sx * (.282-u), .013, .050 + sz * (.261-v)) for u, v in shape]
            high = [(sx * (.266-1.10*u), .304, .050 + sz * (.245-1.10*v)) for u, v in shape]
            if sx * sz > 0:
                _band(m, trim, low, high)
            else:
                _band(m, trim, high, low)
            m.cyl(bright, (x - sx*.009, .019, z - sz*.012), .011, .012, 6)

    for x in (-.224, .224):
        m.box(trim, (x, .280, .050), (.067, .024, .470))


def _intake(m, paint, zinc, dark):
    def opening(width, height, radius, center_y, z):
        return [(x, y, z) for x, y in _rounded(0, center_y, width, height, radius)]

    # The outer pressing bridges the punched opening. The polished lower lip
    # leads down into a full-depth sleeve and a hooded inner baffle.
    outer = opening(.472, .100, .014, .995, FRONT - .001)
    bead = opening(.454, .086, .014, .995, -.247)
    lip = opening(.424, .058, .012, .995, -.248)
    fold = opening(.418, .055, .011, .992, -.238)
    sleeve = opening(.404, .064, .010, .974, -.188)
    baffle = opening(.398, .070, .010, .945, -.134)
    for mat, a, b in ((paint, outer, bead), (zinc, bead, lip),
                      (zinc, lip, fold), (dark, fold, sleeve), (dark, sleeve, baffle)):
        _band(m, mat, a, b)
    _cap(m, dark, (0, .945, -.134), baffle, True)

    # The visor has a turned-under drip edge and rounded corners in plan.
    top = [(-.228, 1.087), (-.247, 1.085), (-.293, 1.075),
           (-.326, 1.064), (-.337, 1.058), (-.342, 1.051), (-.341, 1.043)]
    underside = [(-.228, 1.078), (-.247, 1.076), (-.290, 1.066),
                 (-.321, 1.056), (-.329, 1.051), (-.333, 1.046), (-.335, 1.042)]
    sections = ((-.252, .025), (-.248, .012), (-.236, .003), (-.221, 0),
                (.221, 0), (.236, .003), (.248, .012), (.252, .025))
    for index, (x, setback) in enumerate(sections):
        def edge(path):
            return [(x, y, z + setback * (-.228-z) / .114) for z, y in path]

        upper, lower = edge(top), edge(underside)
        profile = upper + lower[::-1]
        if index:
            for i in range(len(profile)):
                j = (i + 1) % len(profile)
                mat = zinc if i == len(top) - 1 else paint
                m.quad(mat, previous[i], profile[i], profile[j], previous[j])
        if index in (0, len(sections) - 1):
            for i in range(len(top)-1):
                points = (lower[i], upper[i], upper[i+1], lower[i+1])
                m.quad(paint, *(points if x < 0 else points[::-1]))
        previous = profile

    for side in (-1, 1):
        cheek = [(-.312, 1.052), (-.270, 1.016), (-.236, .970),
                 (-.231, .973), (-.231, 1.080), (-.312, 1.061)]
        a = [(side*.236 - .003, y, z) for z, y in cheek]
        b = [(side*.236 + .003, y, z) for z, y in cheek]
        _band(m, paint, a, b)
        _cap(m, paint, (a[0][0], 1.039, -.255), a)
        _cap(m, paint, (b[0][0], 1.039, -.255), b, True)


def _door(m, paint, trim, dark, zinc, bright, ivory):
    _panel(m, dark, 0, .628, .526, .559, .029, FRONT, -.244, .002)
    _panel(m, paint, 0, .628, .511, .544, .025, -.244, -.254, .007)
    m.sign("LETTERS", (0, .837, -.2552), .275, .052, color="#f0dfb8")

    # The removable collection card slips down between two rails under a lip.
    _panel(m, trim, .008, .669, .257, .116, .012, -.254, -.261, .003)
    _panel(m, ivory, .008, .669, .241, .099, .006, -.261, -.263, .001)
    for u in (-.114, .130):
        m.box(zinc, (u, .670, -.2645), (.006, .099, .007))
    m.box(zinc, (.008, .720, -.2645), (.254, .007, .008))
    m.sign("BAYVIEW COLLECTION", (.008, .689, -.2642), .211, .019, color="#283e49")
    m.sign("MON-SAT   4 PM", (.008, .649, -.2642), .207, .026, color="#283e49")

    for y in (.478, .447):
        _panel(m, paint, 0, y, .270, .014, .006, -.254, -.258, .003)
    for y in (.448, .800):
        m.box(zinc, (.237, y, -.255), (.044, .052, .007))
        m.box(trim, (.271, y, -.245), (.024, .054, .015))
        for offset, length, mat in ((-.024, .016, zinc), (0, .027, bright), (.024, .016, zinc)):
            m.cyl(mat, (.261, y+offset, -.256), .0087, length, 10)

    # A quarter-turn lock has a recessed keyway above the stand-off pull.
    cx, cy = -.197, .665
    angles = [(cos(i*tau/20), sin(i*tau/20)) for i in range(20)]
    def lock_ring(rx, ry, z):
        return [(cx + dx/hypot(dx/rx, dy/ry), cy + dy/hypot(dx/rx, dy/ry), z)
                for dx, dy in angles]
    base = lock_ring(.020, .020, -.254)
    barrel = lock_ring(.017, .017, -.264)
    slit = lock_ring(.0024, .0080, -.264)
    back = lock_ring(.0024, .0080, -.258)
    _band(m, zinc, base, barrel)
    _band(m, bright, barrel, slit)
    _band(m, dark, slit, back)
    _cap(m, dark, (cx, cy, -.258), back, True)
    for y, bend in ((.504, .009), (.601, -.009)):
        m.beam(zinc, (cx, y, -.253), (cx, y+bend, -.294), .012, .014)
    m.cyl(bright, (cx, .5525, -.294), .0075, .079, 12)


def _postmark(m, side, ivory, sunset):
    # A letter crossing the setting sun is screen-printed on both side panels.
    # u runs left to right as seen from the sidewalk on each side.
    def point(u, y):
        return (side * (SIDE + .0013), y, .050 - side*u)

    envelope_x, envelope_y = .023, .823
    outer = _rounded(envelope_x, envelope_y, .224, .104, .010)
    inner = _rounded(envelope_x, envelope_y, .206, .086, .004)
    for i in range(len(outer)):
        m.quad(ivory, point(*outer[i-1]), point(*outer[i]),
               point(*inner[i]), point(*inner[i-1]))
    for dx in (-1, 1):
        flap = [(envelope_x, .802), (envelope_x + dx*.100, .866),
                (envelope_x + dx*.100, .855), (envelope_x, .792)]
        m.quad(ivory, *[point(*v) for v in (flap if dx < 0 else flap[::-1])])
    for y, width in ((.844, .087), (.822, .063), (.800, .040)):
        u = -.101
        m.quad(ivory, point(u-width, y), point(u, y),
               point(u, y+.006), point(u-width+.005, y+.006))
    center = point(.056, .887)
    for i in range(16):
        a, b = i*pi/16, (i+1)*pi/16
        m.tri(sunset, center, point(.056+.055*cos(a), .887+.055*sin(a)),
              point(.056+.055*cos(b), .887+.055*sin(b)))
    m.sign("LUMA BAY POST", (side*(SIDE+.0013), .713, .050),
           .393, .043, yaw=-side*90, color="#f0dfb8")


def build(m):
    paint = m.mat("Bayview marine blue enamel", "#365e79", .38, .32)
    trim = m.mat("Bayview dark blue steel", "#2b4759", .47, .35)
    dark = m.mat("Bayview charcoal lining", "#202e33", .77, .05)
    zinc = m.mat("Bayview brushed zinc", "#94a4a4", .43, .69)
    bright = m.mat("Bayview polished steel", "#c0c6bd", .32, .75)
    ivory = m.mat("Bayview warm ivory", "#f0dfb8", .52, .12)
    sunset = m.mat("Bayview sunset orange", "#e69260", .49, .15)

    _shell(m, paint, trim)
    _feet(m, trim, zinc, bright)
    _intake(m, paint, zinc, dark)
    _door(m, paint, trim, dark, zinc, bright, ivory)
    for side in (-1, 1):
        _postmark(m, side, ivory, sunset)
