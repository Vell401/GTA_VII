"""Coin-operated Paloma Press rack. The reader stands on the -Z side."""

from math import cos, hypot, pi, sin, tau

from architecture.geometry import polygon


TITLE = "Газетный автомат Paloma Press"
CATEGORY = "Чистота и сервис"

REAR = .239
CASE_W = .582
CASE_CUT = .017
WINDOW_U = -.068
WINDOW_Y = .807
GRIP_U = .145
GRIP_Z = -.284


def _front_z(y):
    return -.222 + .082 * (y - .480)


def _front(u, y, out):
    # Positive u goes to the reader's right. The door tilts back toward the sky.
    return -u, y, _front_z(y) - out


def _rear(u, y, out):
    return u, y, REAR + out


COLLIDERS = [
    ((0, .016, .026), (.376, .032, .310), 0),
    ((0, .045, .026), (.233, .026, .196), 0),
    ((0, .214, .026), (.174, .312, .148), 0),
    ((0, .394, .026), (.253, .048, .201), 0),
    ((0, .429, .026), (.358, .022, .251), 0),
    ((0, .460, .019), (.546, .040, .414), 0),
    ((0, .644, .007), (.582, .328, .464), 0),
    ((0, .983, .020), (.582, .350, .438), 0),
    ((0, 1.176, .009), (.602, .046, .486), 0),
    ((0, .816, .246), (.498, .531, .014), 0),
    ((-GRIP_U, .819, GRIP_Z), (.020, .174, .020), 0),
    ((-GRIP_U, .738, -.248), (.024, .023, .074), 0),
    ((-GRIP_U, .900, -.241), (.024, .023, .087), 0),
]


def _outline(cx, cy, w, h, cut):
    l, r, b, t = cx - w/2, cx + w/2, cy - h/2, cy + h/2
    return [(l+cut, b), (r-cut, b), (r, b+cut), (r, t-cut),
            (r-cut, t), (l+cut, t), (l, t-cut), (l, b+cut)]


def _ring(place, u, y, w, h, cut, out):
    return [place(x, v, out) for x, v in _outline(u, y, w, h, cut)]


def _row(y, w, front, rear, cut, pitch=0):
    return [(x, y-pitch*(z-front), z)
            for x, z in _outline(0, (front+rear)/2, w, rear-front, cut)]


def _bridge(m, mat, a, b, skip=()):
    for i in range(len(a)):
        if i not in skip:
            j = (i+1) % len(a)
            # A circular or clipped pressing can meet a square corner at one point.
            m.tri(mat, a[i], a[j], b[j])
            m.tri(mat, a[i], b[j], b[i])


def _plate(m, mat, place, u, y, w, h, cut, seat, face, bevel):
    a = _ring(place, u, y, w, h, cut, seat)
    width, height = w-2*bevel, h-2*bevel
    b = _ring(place, u, y, width, height, min(cut-.4*bevel, .45*min(width, height)), face)
    _bridge(m, mat, a, b)
    m._face(mat, b)


def _filled(m, mat, place, shape):
    points, triangles = polygon(shape)
    for a, b, c in triangles:
        m.tri(mat, place(*points[a]), place(*points[b]), place(*points[c]))


def _stroke(m, mat, place, points, width):
    """Flat ink stroke; adjacent segments share the two vertices of their mitre."""
    normals = []
    for (u, y), (v, h) in zip(points, points[1:]):
        length = hypot(v-u, h-y)
        normals.append(((y-h)/length, (v-u)/length))
    closed = points[0] == points[-1]
    edges = []
    for i, (u, y) in enumerate(points):
        a = normals[i-1] if i or closed else normals[0]
        b = normals[i % len(normals)] if closed else normals[min(i, len(normals)-1)]
        half = width * .5 / (1 + a[0]*b[0] + a[1]*b[1])
        du, dy = half*(a[0]+b[0]), half*(a[1]+b[1])
        edges.append((place(u-du, y-dy), place(u+du, y+dy)))
    for (a, b), (c, d) in zip(edges, edges[1:]):
        m.quad(mat, a, c, d, b)


# The shop's condensed slab capitals are cut as solid ink. They also work on the
# sample copy behind the clear pane, where a second transparent surface would sort poorly.
_BOWL = [(1.2, .5), (1.2, 9.4), (4.4, 9.4), (5.7, 9.05), (6.6, 8.15),
         (6.9, 7.0), (6.6, 5.85), (5.7, 5.0), (4.3, 4.65), (1.2, 4.65)]
_OVAL = [(3.8+3.15*cos(i*tau/20), 5+4.45*sin(i*tau/20)) for i in range(20)]
_OVAL = _OVAL + [_OVAL[0]]
_TYPE = {
    'P': (7.2, [_BOWL]),
    'R': (7.6, [_BOWL, [(4.1, 4.65), (6.65, .60)]]),
    'A': (8.0, [[(.9, .5), (4.0, 9.35), (7.1, .5)], [(2.1, 3.40), (5.95, 3.40)]]),
    'L': (6.7, [[(1.2, 9.45), (1.2, .63), (6.1, .63), (6.1, 2.15)]]),
    'O': (7.6, [_OVAL]),
    'M': (9.1, [[(1.0, .5), (1.0, 9.28), (4.55, 2.70), (8.1, 9.28), (8.1, .5)]]),
    'E': (6.9, [[(6.3, 7.95), (6.3, 9.4), (1.2, 9.4), (1.2, .6), (6.4, .6),
                 (6.4, 2.25)], [(1.2, 5.1), (5.45, 5.1)]]),
    'S': (7.4, [[(6.55, 8.25), (5.75, 9.02), (4.45, 9.45), (2.9, 9.38), (1.55, 8.8),
                 (.89, 7.82), (.90, 6.72), (1.64, 5.9), (2.8, 5.35), (4.75, 4.75),
                 (5.98, 4.07), (6.60, 3.13), (6.48, 2.03), (5.76, 1.08), (4.45, .57),
                 (2.82, .60), (1.48, 1.03), (.62, 1.90)]]),
    'I': (3.4, [[(1.7, .5), (1.7, 9.45)]]),
    'N': (8.0, [[(1.05, .5), (1.05, 9.13), (6.95, .88), (6.95, 9.45)]]),
    '5': (7.4, [[(6.45, 9.37), (1.66, 9.37), (1.30, 5.40), (2.84, 5.89), (4.52, 5.84),
                 (5.96, 5.11), (6.62, 3.93), (6.55, 2.42), (5.76, 1.20), (4.39, .60),
                 (2.72, .62), (1.18, 1.34)]]),
    '0': (7.6, [_OVAL]),
    '¢': (6.6, [[(5.85, 6.98), (4.72, 7.63), (3.18, 7.65), (1.90, 7.0), (1.12, 5.86),
                 (1.05, 4.15), (1.82, 2.89), (3.20, 2.26), (4.73, 2.29), (5.9, 3.0)],
                [(2.75, .83), (4.28, 9.12)]]),
    ' ': (3.0, []),
}
_SERIFS = {'P': [(1.2, .48)], 'R': [(1.2, .48), (6.5, .48)], 'L': [(1.2, 9.50)],
           'A': [(1.15, .48), (6.85, .48)], 'I': [(1.7, .48), (1.7, 9.50)],
           'N': [(1.05, .48), (6.95, 9.50)], 'M': [(1.0, .48), (8.1, .48)]}


def _type(m, ink, place, text, u, y, width, height):
    advance = sum(_TYPE[g][0]+1.65 for g in text)-1.65
    scale = min(height/10, width/advance)
    pen, base = u-advance*scale/2, y-5*scale
    for glyph in text:
        span, strokes = _TYPE[glyph]

        def at(x, h):
            return place(pen+x*scale, base+h*scale)

        for path in strokes:
            _stroke(m, ink, at, path, 1.25)
        for x, h in _SERIFS.get(glyph, ()):
            _stroke(m, ink, at, [(x-1.10, h), (x+1.10, h)], .82)
        pen += (span+1.65)*scale


def _stand(m, cast, enamel, metal):
    def support(y, w, d, cut):
        return _row(y, w, .026-d/2, .026+d/2, cut)

    row = support(0, .376, .310, .031)
    m._face(cast, row)
    for mat, y, w, d, cut in ((cast, .022, .376, .310, .031), (metal, .032, .360, .294, .026),
            (cast, .032, .234, .196, .022), (cast, .057, .219, .184, .018),
            (enamel, .071, .176, .150, .018), (enamel, .369, .166, .145, .018),
            (enamel, .414, .255, .202, .023), (cast, .425, .358, .251, .026),
            (cast, .441, .358, .251, .026)):
        top = support(y, w, d, cut)
        _bridge(m, mat, top, row)
        row = top
    m._face(cast, row[::-1])
    for x in (-.143, .143):
        for z in (-.081, .133):
            m.cyl(cast, (x, .033, z), .014, .004, 12)
            m.cyl(metal, (x, .040, z), .0092, .010, 6)


def _case(m, enamel, oxblood, rubber, metal):
    row = _row(.440, .508, -.169, .203, .021)
    m._face(oxblood, row)
    for mat, y, w, front, rear, cut in ((oxblood, .450, .535, -.181, .217, .021),
            (enamel, .480, CASE_W, _front_z(.480), REAR, CASE_CUT),
            (enamel, 1.158, CASE_W, _front_z(1.158), REAR, CASE_CUT)):
        top = _row(y, w, front, rear, cut)
        _bridge(m, mat, top, row, (0,) if y == 1.158 else ())
        row = top
    m._face(enamel, row[::-1])

    # Continuous sheet from the folded sides to the door jamb; the glass has a real opening.
    case = _ring(_front, 0, .819, CASE_W-2*CASE_CUT, .678, 0, 0)
    door = (-.0515, .790, .436, .575)
    jamb = _ring(_front, *door, .016, 0)
    _bridge(m, enamel, case, jamb)
    inset = _ring(_front, -.0515, .790, .428, .567, .013, -.004)
    _bridge(m, rubber, jamb, inset)
    lip = _ring(_front, -.0515, .790, .424, .563, .012, .008)
    _bridge(m, oxblood, inset, lip)
    face = _ring(_front, -.0515, .790, .416, .555, .010, .013)
    _bridge(m, enamel, lip, face)
    rim = _ring(_front, WINDOW_U, WINDOW_Y, .370, .456, .015, .013)
    _bridge(m, enamel, face, rim)
    for mat, w, h, cut, out in ((metal, .364, .450, .013, .018),
            (rubber, .349, .435, .010, .018), (rubber, .341, .427, .009, .011)):
        inner = _ring(_front, WINDOW_U, WINDOW_Y, w, h, cut, out)
        _bridge(m, mat, rim, inner)
        rim = inner

    # Rolled lid with the hem turned under at the front and a fall toward the back.
    cap = _row(1.153, .571, -.168, .234, .019, .015)
    m._face(oxblood, cap)
    for mat, y, w, front, rear, cut in ((oxblood, 1.168, .593, -.230, .249, .033),
            (metal, 1.173, .602, -.234, .252, .033), (enamel, 1.190, .604, -.234, .252, .033),
            (enamel, 1.205, .582, -.222, .242, .028)):
        ring = _row(y, w, front, rear, cut, .035)
        _bridge(m, mat, ring, cap)
        cap = ring
    m._face(enamel, cap[::-1])
    return rim


def _side_mark(m, side, ivory, orange, oxblood):
    def face(u, y):
        return side*(CASE_W/2+.0009), y, .039-side*u

    # A folded newspaper in the shape of the pier's doves, crossing a low sun.
    u, y, r = -.058, .909, .066
    m._face(orange, [face(u+r*cos(i*tau/28), y+r*sin(i*tau/28)) for i in range(28)])
    def fold(x, h):
        return side*(CASE_W/2+.0015), h, .039-side*x

    _filled(m, ivory, fold, [(-.146, .903), (-.046, .894), (.019, .915), (.134, .984),
                            (.100, .913), (.165, .932), (.070, .873), (.006, .860)])
    _filled(m, oxblood, lambda x, h: (side*(CASE_W/2+.0020), h, .039-side*x),
            [(-.083, .898), (.010, .882), (.099, .944), (.010, .873)])
    _type(m, ivory, face, 'PRESS', 0, .807, .238, .052)


def _newspaper(m, paper, edge, ink, orange, metal, lining):
    # The window sample is held upright in its own metal channel. Copies for sale lie
    # farther back on the horizontal spring shelf, seen around and below the sample.
    m.box(lining, (0, .539, .009), (.551, .015, .408))
    m.box(lining, (0, .812, .222), (.551, .555, .012))
    for side in (-1, 1):
        x = side*.273
        cheek = [(x, y, _front_z(y)+.019) for y in (.529, 1.096)]
        cheek.extend(((x, 1.096, .222), (x, .529, .222)))
        m.quad(lining, *(cheek if side < 0 else cheek[::-1]))
    for i, x in enumerate((-.002, .004, -.003, .001, -.003, .002)):
        y = .554 + i*.010
        m.box(edge, (x, y, .045), (.390, .009, .257))
        m.box(paper, (x, y+.003, .044), (.391, .003, .256))

    def sheet(u, y, out):
        # The sample leans farther back than the pane; the folded edge is on the reader's left.
        return -u, y, _front_z(y)+.031+.072*(y-.605)+.013*(u-WINDOW_U)-out

    width, height, mid = .306, .361, .786
    leaf = _ring(sheet, WINDOW_U, mid, width, height, .0018, -.008)
    for mat, du, dy, out in ((edge, -.0008, .001, -.0055), (paper, .0002, .0005, -.004),
            (edge, -.0008, .0006, -.002), (paper, 0, 0, 0)):
        current = _ring(sheet, WINDOW_U+du, mid+dy, width, height, .0018, out)
        _bridge(m, mat, leaf, current)
        leaf = current
    m._face(paper, leaf)

    def print_at(u, y):
        return sheet(WINDOW_U+u, y, .0006)

    def rect(mat, left, bottom, right, top):
        m.quad(mat, print_at(left, bottom), print_at(right, bottom),
               print_at(right, top), print_at(left, top))

    _type(m, ink, print_at, 'PALOMA PRESS', 0, .942, .279, .039)
    rect(ink, -.138, .920, .138, .922)
    _type(m, ink, print_at, 'PIER OPENS', 0, .895, .264, .041)

    # Original two-ink illustration of the Paloma Pier observation wheel and its piles.
    left, right, water = -.137, .137, .784
    rect(ink, left, water-.005, right, water)
    cx, cy, radius = -.036, .827, .037
    sun = [(cx+radius*cos(i*tau/32), cy+radius*sin(i*tau/32)) for i in range(32)]
    m._face(orange, [print_at(*p) for p in sun])
    def top_ink(u, y):
        return sheet(WINDOW_U+u, y, .0010)

    hub_u, hub_y, radius = -.059, .828, .030
    wheel = [(hub_u+radius*cos(i*tau/24), hub_y+radius*sin(i*tau/24)) for i in range(24)]
    _stroke(m, ink, top_ink, wheel+[wheel[0]], .0033)
    for i in range(0, 24, 4):
        _stroke(m, ink, top_ink, [(hub_u, hub_y), wheel[i]], .0021)
    _stroke(m, ink, top_ink, [(hub_u-.023, water), (hub_u, hub_y), (hub_u+.023, water)], .0048)
    _stroke(m, ink, top_ink, [(left, .793), (.045, .793)], .0050)
    for u in (-.122, -.092, -.011, .018, .041):
        _stroke(m, ink, top_ink, [(u, .793), (u-.002, water)], .0032)
    _filled(m, ink, print_at, [(.067, .795), (.119, .795), (.108, .786), (.080, .786)])
    _filled(m, ink, print_at, [(.092, .799), (.092, .837), (.069, .799)])

    columns = ((.083, .079, .085, .064, .084, .081, .074, .084, .064, .047),
               (.082, .068, .084, .080, .062, .081, .076, .084, .077, .059),
               (.075, .084, .060, .084, .082, .071, .063, .080, .072, .042))
    for col, lines in enumerate(columns):
        x = -.137+col*.094
        rect(ink, x, .758, x+(.068, .084, .057)[col], .765)
        for i, length in enumerate(lines):
            y = .744-i*.0115
            rect(ink, x, y, x+length, y+.0031)
    for u in (WINDOW_U-.127, WINDOW_U+.127):
        m.beam(metal, sheet(u, .602, -.005), sheet(u, .625, .005), .012, .005)


def _fittings(m, ivory, enamel, metal, dark, ink):
    _plate(m, enamel, _front, 0, 1.117, .542, .076, .007, .001, .014, .003)
    _type(m, ivory, lambda u, y: _front(u, y, .0148), 'PALOMA PRESS', 0, 1.114, .502, .057)

    # The coin mechanism is fixed to the case, beside the pull-down display door.
    u = .221
    plate = _ring(_front, u, .899, .085, .167, .008, .001)
    proud = _ring(_front, u, .899, .080, .162, .007, .019)
    _bridge(m, metal, plate, proud)
    mouth = _ring(_front, u, .875, .049, .0085, .002, .019)
    _bridge(m, metal, proud, mouth)
    socket = _ring(_front, u, .875, .047, .0075, .0016, .002)
    _bridge(m, dark, mouth, socket)
    m._face(ink, socket)
    _type(m, ink, lambda x, h: _front(x, h, .0196), '50¢', u, .939, .057, .032)

    # The return cup has a raised lower lip that can catch a rejected coin.
    bezel = _ring(_front, u, .758, .075, .052, .008, .0006)
    for mat, w, h, y, out in ((metal, .072, .049, .758, .016), (metal, .057, .032, .760, .018),
                              (dark, .054, .027, .763, .003)):
        ring = _ring(_front, u, y, w, h, .005, out)
        _bridge(m, mat, bezel, ring)
        bezel = ring
    m._face(ink, bezel)

    # Bent stainless pull, with an open knuckle gap behind its vertical grip.
    for y, bend in ((.738, .010), (.900, -.010)):
        _plate(m, dark, _front, GRIP_U, y, .031, .037, .006, .013, .017, .002)
        m.beam(metal, _front(GRIP_U, y, .015), (-GRIP_U, y+bend, GRIP_Z), .016, .019)
    m.cyl(metal, (-GRIP_U, .819, GRIP_Z), .010, .151, 14)
    for u in (-.185, .091):
        m.beam(metal, _front(u-.022, .517, .015), _front(u+.022, .517, .015), .013, .013)

    _plate(m, dark, _rear, 0, .816, .504, .536, .018, 0, .004, .002)
    _plate(m, enamel, _rear, 0, .816, .494, .526, .015, .004, .012, .004)
    for x in (-.108, .108):
        _plate(m, enamel, _rear, x, .819, .024, .299, .010, .012, .017, .004)
    for y in (.671, .954):
        m.box(metal, (.242, y, REAR+.014), (.027, .046, .007))
        m.cyl(metal, (.251, y, REAR+.014), .006, .057, 10)
    key = [(-.205+.0125*cos(i*tau/16), .810+.0125*sin(i*tau/16)) for i in range(16)]
    m._face(metal, [_rear(x, h, .013) for x, h in key])
    _stroke(m, ink, lambda x, h: _rear(x, h, .0136), [(-.207, .804), (-.204, .816)], .0027)


def build(m):
    enamel = m.mat('Paloma poppy enamel', '#b84b37', .40, .25)
    oxblood = m.mat('Paloma oxide edge coat', '#70372f', .49, .24)
    cast = m.mat('Paloma cast shoe', '#4b4d4c', .63, .50)
    metal = m.mat('Paloma brushed nickel', '#b7c3bb', .36, .72)
    lining = m.mat('Paloma cabinet lining', '#364a4a', .63, .19)
    rubber = m.mat('Paloma weather seal', '#283332', .79)
    ivory = m.mat('Paloma screenprint ivory', '#f7e8c1', .58)
    orange = m.mat('Paloma ochre ink', '#e3a34d', .66)
    paper = m.mat('Paloma fresh newsprint', '#f0e2c6', .91)
    edge = m.mat('Paloma folded paper edges', '#c4b8a0', .92)
    ink = m.mat('Paloma press ink', '#263b3d', .77)
    glass = m.mat('Paloma clear safety pane', '#b9dade', .12, .06, alpha=.16)

    _stand(m, cast, oxblood, metal)
    pane = _case(m, enamel, oxblood, rubber, metal)
    for side in (-1, 1):
        _side_mark(m, side, ivory, orange, oxblood)
    _newspaper(m, paper, edge, ink, orange, metal, lining)
    _fittings(m, ivory, enamel, metal, rubber, ink)
    m._face(glass, pane)
