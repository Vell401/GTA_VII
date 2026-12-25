"""Paper Nautilus's used-book cart. The customer approaches from -Z."""

from math import cos, hypot, radians, sin, tau

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Книжная тележка Paper Nautilus"
CATEGORY = "Уличная торговля"

WHEEL_X, WHEEL_Z, WHEEL_R = .607, -.100, .150
CASTER_X, CASTER_Z, CASTER_R = .465, .249, .059

COLLIDERS = [
    ((0, .540, -.007), (1.162, .604, .558), 0),  # Cabinet and lower shelf
    ((0, .861, -.162), (1.232, .094, .284), 0),  # Front lip and oak counter
    ((0, .900, .113), (1.232, .115, .267), 0),
    ((0, 1.497, -.066), (1.450, .106, .568), 0),  # Canopy
    ((0, 1.424, -.329), (1.064, .119, .038), 0),  # Enamel shop sign
    ((0, .932, .304), (.904, .052, .064), 0),     # Push bar
    *(((side * WHEEL_X, WHEEL_R, WHEEL_Z), (.084, 2 * WHEEL_R, 2 * WHEEL_R), 0)
      for side in (-1, 1)),
    *(((side * CASTER_X, .120, CASTER_Z), (.092, .240, 2 * CASTER_R), 0)
      for side in (-1, 1)),
]


def _outline(w, h, cut):
    x, y = w / 2, h / 2
    return [(-x + cut, -y), (x - cut, -y), (x, -y + cut), (x, y - cut),
            (x - cut, y), (-x + cut, y), (-x, y - cut), (-x, -y + cut)]


def _join(m, mat, a, b):
    for i in range(len(a)):
        m.quad(mat, a[i - 1], a[i], b[i], b[i - 1])


def _board(m, mat, at, w, h, depth, cut=.012, bevel=.003):
    """Beveled board. Local u and v wind toward the visible face at depth."""
    rings = []
    for d, e in ((0, bevel), (bevel, 0), (depth - bevel, 0), (depth, bevel)):
        rings.append([at(u, v, d) for u, v in _outline(w - 2*e, h - 2*e, cut - e/2)])
    m._face(mat, rings[0][::-1])
    for a, b in zip(rings, rings[1:]):
        _join(m, mat, a, b)
    m._face(mat, rings[-1])


def _face_at(x, y, z, tilt=0, rear=False):
    direction = 1 if rear else -1
    c, s = cos(radians(tilt)), sin(radians(tilt))

    def at(u, v, d):
        return x + direction*u, y + c*v + s*d, z + direction*(c*d - s*v)

    return at


def _rectangle(m, mat, at, x0, y0, x1, y1):
    m.quad(mat, at(x0, y0), at(x1, y0), at(x1, y1), at(x0, y1))


def _print(m, mat, at, outline):
    ring, faces = polygon(outline)
    for a, b, c in faces:
        m.tri(mat, at(*ring[a]), at(*ring[b]), at(*ring[c]))


def _stroke(m, mat, at, points, width):
    """Mitered opaque ink lines, offset from the painted or paper face."""
    perpendicular = []
    for (a, b), (c, d) in zip(points, points[1:]):
        span = hypot(c-a, d-b)
        perpendicular.append(((b-d)/span, (c-a)/span))
    closed = points[0] == points[-1]
    edges = []
    for i, (x, y) in enumerate(points):
        a = perpendicular[i-1] if i or closed else perpendicular[0]
        b = perpendicular[i % len(perpendicular)] if closed else perpendicular[min(i, len(perpendicular)-1)]
        s = .5 * width / (1 + a[0]*b[0] + a[1]*b[1])
        dx, dy = s * (a[0]+b[0]), s * (a[1]+b[1])
        edges.append((at(x+dx, y+dy), at(x-dx, y-dy)))
    for (a, b), (c, d) in zip(edges, edges[1:]):
        m.quad(mat, a, b, d, c)


_O = ((.32, .03), (.14, .09), (.05, .27), (.05, .73), (.14, .91),
      (.32, .97), (.50, .91), (.59, .73), (.59, .27), (.50, .09), (.32, .03))
_P = ((.08, .02), (.08, .97), (.38, .97), (.54, .88), (.60, .74),
      (.56, .61), (.42, .51), (.08, .51))
_S = ((.57, .86), (.46, .95), (.20, .95), (.07, .82), (.09, .65), (.20, .56),
      (.45, .46), (.56, .34), (.55, .17), (.42, .05), (.18, .05), (.06, .13))
_TYPE = {
    "A": (.66, (((.05, .02), (.33, .96), (.61, .02)), ((.14, .36), (.52, .36)))),
    "B": (.66, (_P, ((.32, .51), (.51, .47), (.59, .36), (.58, .20),
                      (.46, .05), (.08, .05)))),
    "D": (.68, (((.08, .05), (.08, .95), (.31, .95), (.50, .86), (.61, .68),
                   (.61, .32), (.49, .15), (.32, .05), (.08, .05)),)),
    "E": (.58, (((.53, .95), (.08, .95), (.08, .05), (.54, .05)), ((.08, .51), (.45, .51)))),
    "I": (.32, (((.16, .04), (.16, .96)), ((.035, .96), (.285, .96)), ((.035, .04), (.285, .04)))),
    "K": (.62, (((.08, .02), (.08, .98)), ((.56, .97), (.09, .49), (.57, .02)))),
    "L": (.57, (((.08, .98), (.08, .05), (.54, .05)),)),
    "M": (.82, (((.06, .02), (.06, .95), (.41, .40), (.76, .95), (.76, .02)),)),
    "N": (.72, (((.07, .03), (.07, .95), (.65, .05), (.65, .97)),)),
    "O": (.64, (_O,)),
    "P": (.63, (_P,)),
    "R": (.66, (_P, ((.32, .51), (.62, .02)))),
    "S": (.63, (_S,)),
    "T": (.64, (((.04, .95), (.60, .95)), ((.32, .95), (.32, .02)))),
    "U": (.68, (((.07, .97), (.07, .25), (.14, .10), (.34, .04), (.54, .10),
                   (.61, .25), (.61, .97)),)),
    "3": (.62, (((.08, .90), (.22, .97), (.44, .96), (.55, .83), (.53, .68), (.39, .53),
                   (.54, .39), (.55, .21), (.44, .06), (.20, .05), (.07, .12)),
                  ((.22, .53), (.39, .53)))),
    "5": (.62, (((.56, .95), (.14, .95), (.09, .52), (.39, .55), (.54, .44),
                   (.57, .27), (.51, .13), (.36, .05), (.18, .06), (.07, .12)),)),
    "8": (.64, (((.32, .54), (.16, .63), (.09, .75), (.12, .89), (.25, .96),
                   (.41, .96), (.53, .89), (.56, .75), (.49, .63), (.32, .54),
                   (.14, .45), (.06, .30), (.10, .15), (.24, .05), (.41, .05),
                   (.55, .15), (.59, .30), (.50, .45), (.32, .54)),)),
    "$": (.63, (_S, ((.32, -.05), (.32, 1.05)))),
    " ": (.33, ()),
}


def _word(m, mat, at, text, u, v, width, height, ink=.083):
    spacing = .16
    span = sum(_TYPE[glyph][0] + spacing for glyph in text) - spacing
    scale = min(height, width/span)
    pen, line = u - span*scale/2, v - scale/2
    for glyph in text:
        advance, paths = _TYPE[glyph]

        def place(a, b):
            return at(pen+a*scale, line+b*scale)

        for path in paths:
            _stroke(m, mat, place, path, ink)
        pen += (advance+spacing)*scale


def _rod(m, mat, start, end, radius, count=10):
    axis = normalized(subtract(end, start))
    a = normalized(cross((0, 1, 0) if abs(axis[1]) < .99 else (1, 0, 0), axis))
    b = cross(axis, a)
    directions = [tuple(x*cos(tau*i/count) + y*sin(tau*i/count) for x, y in zip(a, b))
                  for i in range(count)]
    low, high = [[tuple(x + radius*n for x, n in zip(center, direction)) for direction in directions]
                 for center in (start, end)]
    m._face(mat, low[::-1])
    m._face(mat, high)
    for i in range(count):
        m._face(mat, (low[i-1], low[i], high[i], high[i-1]),
                normals=(directions[i-1], directions[i], directions[i], directions[i-1]))


def _wheel(m, p, x, rad, z, wide, small=False):
    count = 16 if small else 24
    ring = [(cos(tau*i/count), sin(tau*i/count)) for i in range(count)]
    tire = ((-.48, .54), (-.54, .84), (-.43, .965), (-.27, 1), (.27, 1),
            (.43, .965), (.54, .84), (.48, .54), (-.48, .54))
    for (u, a), (v, b) in zip(tire, tire[1:]):
        s, t = (v-u)*wide, (a-b)*rad
        length = hypot(s, t)
        normals = [(t/length, y*s/length, d*s/length) for y, d in ring]
        low = [(x+u*wide, rad+a*rad*y, z+a*rad*d) for y, d in ring]
        high = [(x+v*wide, rad+b*rad*y, z+b*rad*d) for y, d in ring]
        for i in range(count):
            m._face(p["ink"], (low[i-1], low[i], high[i], high[i-1]),
                    normals=(normals[i-1], normals[i], normals[i], normals[i-1]))
    _rod(m, p["green"], (x-.48*wide, rad, z), (x+.48*wide, rad, z), .57*rad, count)
    for side in (-1, 1):
        _rod(m, p["brass"], (x+side*.478*wide, rad, z), (x+side*.56*wide, rad, z), .26*rad, 14)
        _rod(m, p["shadow"], (x+side*.557*wide, rad, z), (x+side*.68*wide, rad, z), .125*rad, 8)
        if not small:
            # Shallow casting ribs follow the dished hub and end beneath the rubber shoulder.
            for i in range(6):
                u, v = cos(tau*i/6), sin(tau*i/6)
                m.beam(p["sage"], (x+side*.48*wide, rad+.28*rad*u, z+.28*rad*v),
                       (x+side*.49*wide, rad+.53*rad*u, z+.53*rad*v), .010, .004)


def _running_gear(m, p):
    _rod(m, p["shadow"], (-WHEEL_X, WHEEL_R, WHEEL_Z), (WHEEL_X, WHEEL_R, WHEEL_Z), .017)
    for side in (-1, 1):
        x = side*WHEEL_X
        _wheel(m, p, x, WHEEL_R, WHEEL_Z, .060)
        m.beam(p["shadow"], (side*.524, .150, WHEEL_Z), (side*.498, .268, -.065), .062, .047)
        m.box(p["green"], (side*.506, .240, -.079), (.118, .026, .116))
        x = side*CASTER_X
        _wheel(m, p, x, CASTER_R, CASTER_Z, .038, small=True)
        m.cyl(p["shadow"], (x, .184, .218), .019, .125, 12)
        m.cyl(p["brass"], (x, .150, .218), .028, .016, 12)
        for end in (-1, 1):
            xx = x+end*.029
            m.beam(p["green"], (xx, .059, CASTER_Z), (xx, .132, .221), .019, .012)
        m.beam(p["brass"], (x, .124, .225), (x, .106, .285), .038, .010)


def _cabinet(m, p):
    def base(u, v, d):
        return -u, .241+d, v-.010

    _board(m, p["shadow"], base, 1.164, .516, .053, cut=.038, bevel=.007)
    m.box(p["green"], (0, .378, -.011), (1.104, .195, .474))
    front = _face_at(0, .374, -.247)
    _board(m, p["green"], front, 1.138, .191, .024, cut=.026, bevel=.006)
    _board(m, p["shadow"], lambda u, v, d: front(u, v, d+.024), .997, .127, .011,
           cut=.022, bevel=.002)
    _stroke(m, p["brass"], lambda u, v: front(u, v, .036),
            [(-.450, -.030), (-.463, -.017), (-.463, .017), (-.450, .030),
             (.450, .030), (.463, .017), (.463, -.017), (.450, -.030)], .0028)
    _word(m, p["paper"], lambda u, v: front(u, v, .036), "USED BOOKS", .071, 0, .600, .041)

    # Shell stamp on the front and color-coded brass plates on the restocking doors.
    def shell(u, v):
        return front(u-.337, v, .037)

    spiral = []
    for i in range(25):
        angle = tau*i/18
        r = .032 * .45**(i/18)
        spiral.append((r*cos(angle), r*sin(angle)))
    _stroke(m, p["brass"], shell, spiral, .0047)
    for i in (3, 5, 7, 9, 11):
        u, v = spiral[i]
        _stroke(m, p["brass"], shell, [(u, v), (.58*u-.006, .61*v+.004)], .0021)

    for side in (-1, 1):
        x = side*.267
        door = _face_at(x, .376, .232, rear=True)
        _board(m, p["shadow"], door, .512, .177, .022, cut=.018)
        _board(m, p["wood"], lambda u, v, d: door(u, v, d+.021), .489, .151, .010,
               cut=.015, bevel=.002)
        _board(m, p["green"], lambda u, v, d: door(u, v, d+.030), .412, .108, .010,
               cut=.014, bevel=.002)
        for y in (.330, .423):
            m.box(p["brass"], (side*.478, y, .266), (.044, .026, .010))
            m.cyl(p["brass"], (side*.502, y, .273), .006, .042, 10)
        m.box(p["brass"], (side*.104, .374, .270), (.048, .026, .006))
        _rod(m, p["shadow"], (side*.105, .365, .273), (side*.105, .388, .282), .0055, 8)

    def shelf(u, v, d):
        return -u, .459+d, v-.007

    _board(m, p["wood"], shelf, 1.192, .552, .048, cut=.029, bevel=.006)
    m.box(p["wood"], (0, .655, .216), (1.129, .299, .026))
    for side in (-1, 1):
        x = side*.563
        for z in (-.226, .213):
            m.beam(p["green"], (x, .279, z), (x, .849, z), .046, .044)
        m.box(p["green"], (x, .681, .004), (.035, .068, .463))
        m.box(p["sage"], (x+side*.021, .683, .007), (.008, .015, .409))
        _rod(m, p["brass"], (x, .508, -.234), (x, .558, -.249), .009)
        _rod(m, p["brass"], (x, .849, -.255), (x, .918, -.275), .008)
    _rod(m, p["brass"], (-.573, .553, -.249), (.573, .553, -.249), .0075, 12)
    _rod(m, p["brass"], (-.575, .912, -.275), (.575, .912, -.275), .007, 12)


def _counter_y(z):
    return .866 + .156*(z+.280)


def _counter(m, p):
    def top(u, v, d):
        z = v-.024
        return -u, _counter_y(z)-.041+d, z

    _board(m, p["wood"], top, 1.240, .546, .041, cut=.032, bevel=.006)
    m.box(p["green"], (0, .814, -.262), (1.173, .059, .059))
    m.box(p["green"], (0, .988, .224), (1.167, .089, .034))
    _rod(m, p["brass"], (-.554, 1.027, .216), (.554, 1.027, .216), .0065, 10)
    for side in (-1, 1):
        x = side*.576
        m.beam(p["green"], (x, .877, -.248), (x, .999, .211), .044, .080)
        m.beam(p["brass"], (x, .915, -.241), (x, 1.039, .213), .009, .008)
        a, b, c = (side*.404, .928, .235), (side*.428, .933, .297), (side*.392, .933, .319)
        _rod(m, p["brass"], a, b, .015)
        _rod(m, p["brass"], b, c, .015)
    _rod(m, p["wood"], (-.402, .933, .319), (.402, .933, .319), .017, 16)
    for x, text in ((.365, "$8"), (0, "$5"), (-.365, "$3")):
        at = _face_at(x, .817, -.292, 8)
        _board(m, p["brass"], at, .135, .048, .008, cut=.007, bevel=.0015)
        _board(m, p["paper"], lambda u, v, d: at(u, v, .008+d), .110, .037, .004,
               cut=.005, bevel=.001)
        _word(m, p["ink"], lambda u, v: at(u, v, .0127), text, 0, -.0005, .091, .024, .100)


def _canopy(m, p):
    for side in (-1, 1):
        x = side*.552
        post = [(x, y, z) for y, z in ((.956, .205), (1.196, .204), (1.352, .175),
                                      (1.457, .102), (1.504, .023))]
        for a, b in zip(post, post[1:]):
            _rod(m, p["green"], a, b, .022, 10)
        a, b, c = (x, 1.254, .193), (x, 1.399, .047), (x, 1.457, -.235)
        _rod(m, p["brass"], a, b, .0095)
        _rod(m, p["brass"], b, c, .0095)
        m.cyl(p["brass"], (x, .972, .205), .029, .028, 12)
        m.beam(p["green"], (side*.451, 1.466, -.311), (side*.451, 1.503, -.215), .031, .023)

    # The rolled front hem, crowned enamel and oak soffit form a closed shell.
    section = ((1.475, -.343, "green"), (1.482, -.357, "brass"), (1.489, -.359, "green"),
               (1.510, -.351, "green"), (1.533, -.271, "green"), (1.547, -.120, "green"),
               (1.550, .019, "green"), (1.541, .147, "green"), (1.522, .216, "green"),
               (1.505, .224, "brass"), (1.493, .216, "green"), (1.491, .185, "wood"),
               (1.517, .028, "wood"), (1.512, -.132, "wood"), (1.480, -.297, "green"))
    shell = []
    for u in (-1, -.982, -.937, -.835, -.665, -.445, -.22, 0, .22, .445, .665, .835, .937, .982, 1):
        fall = .027*u*u
        shrink = 1-.141*abs(u)**8
        shell.append([(u*.725, y-fall, -.057+(z+.057)*shrink) for y, z, _ in section])
    for index, (_, _, name) in enumerate(section):
        j = (index+1) % len(section)
        for a, b in zip(shell, shell[1:]):
            m.quad(p[name], a[index], a[j], b[j], b[index])
    profile, faces = polygon([(point[1], point[2]) for point in shell[-1]])
    for cap, flipped in ((shell[0], True), (shell[-1], False)):
        x = cap[0][0]
        for a, b, c in faces:
            corners = tuple((x, *profile[i]) for i in (a, b, c))
            m.tri(p["green"], *(corners[::-1] if flipped else corners))

    at = _face_at(0, 1.424, -.320)
    _board(m, p["brass"], at, 1.064, .118, .020, cut=.023, bevel=.003)
    _board(m, p["shadow"], lambda u, v, d: at(u, v, .020+d), 1.046, .100, .005,
           cut=.020, bevel=.0015)
    _word(m, p["paper"], lambda u, v: at(u, v, .026), "PAPER NAUTILUS", 0, 0, .843, .070, .091)
    for u in (-.474, .474):
        _print(m, p["brass"], lambda a, b: at(a, b, .026),
               [(u-.016, 0), (u, -.010), (u+.016, 0), (u, .010)])


def _bound_book(m, p, at, thickness, height, depth, color, edition):
    """Case-bound stock with rounded spine, overhanging boards and inset pages."""
    leaf = .0032

    def block(mat, left, right, bottom, top, front, rear):
        a, b, c, d = (at(u, v, front) for u, v in ((left, bottom), (left, top),
                                                    (right, top), (right, bottom)))
        e, f, g, h = (at(u, v, rear) for u, v in ((left, bottom), (left, top),
                                                   (right, top), (right, bottom)))
        for face in ((a, b, c, d), (e, h, g, f), (a, d, h, e), (b, f, g, c),
                     (a, e, f, b), (d, c, g, h)):
            m._face(mat, face)

    half = thickness/2
    block(p["paper"], -half+leaf, half-leaf, .004, height-.004, .011, depth-.005)
    block(p[color], -half, -half+leaf, 0, height, .003, depth)
    block(p[color], half-leaf, half, 0, height, .003, depth)

    def spine(u):
        return -.004 + .007*(u/half)**2

    samples = [-half, -.58*half, 0, .58*half, half]
    cap = [(u, spine(u)) for u in samples] + [(half, .015), (-half, .015)]
    m._face(p[color], [at(u, 0, d) for u, d in cap])
    m._face(p[color], [at(u, height, d) for u, d in cap[::-1]])
    for a, b in zip(samples, samples[1:]):
        m.quad(p[color], at(a, 0, spine(a)), at(a, height, spine(a)),
               at(b, height, spine(b)), at(b, 0, spine(b)))
    labels = ((.163, .185, "brass"), (.768, .797, "paper"), (.846, .859, "brass")) if edition % 2 else (
        (.134, .160, "paper"), (.710, .755, "paper"), (.800, .818, "paper"))
    for lo, hi, ink in labels:
        for a, b in zip(samples, samples[1:]):
            m.quad(p[ink], at(a, lo*height, spine(a)-.0007), at(a, hi*height, spine(a)-.0007),
                   at(b, hi*height, spine(b)-.0007), at(b, lo*height, spine(b)-.0007))
    if edition % 3 != 1:
        for a, b in ((-.58*half, 0), (0, .58*half)):
            m.quad(p["ink"], at(a, .28*height, spine(a)-.0008), at(a, .56*height, spine(a)-.0008),
                   at(b, .56*height, spine(b)-.0008), at(b, .28*height, spine(b)-.0008))


def _shelf_stock(m, p):
    rows = ((.511, -.189, (
                (.042, .238, .152, "rust", 0), (.031, .183, .124, "blue", 0),
                (.051, .279, .181, "ochre", 0), (.039, .214, .145, "sage", 0),
                (.025, .240, .168, "blue", 0), (.049, .258, .183, "rust", 0),
                (.035, .211, .143, "ochre", 4), (.046, .245, .167, "green", 9))),
            (.124, -.207, (
                (.053, .279, .195, "blue", 0), (.034, .217, .154, "ochre", 0),
                (.048, .248, .169, "rust", 0), (.028, .192, .125, "sage", 0),
                (.052, .271, .192, "green", 0), (.039, .227, .171, "rust", 0),
                (.029, .252, .174, "ochre", 6))))
    for row, (right, front, books) in enumerate(rows):
        for i, (t, h, d, color, angle) in enumerate(books):
            x = right-t/2
            z = front + (.010, -.005, .006, 0)[i % 4]
            c, s = cos(radians(angle)), sin(radians(angle))
            y = .507+t*abs(s)/2

            def at(u, v, w):
                return x+u*c-v*s, y+u*s+v*c, z+w

            _bound_book(m, p, at, t, h, d, color, row+i)
            right -= t+.004

    y = .507
    for i, (width, depth, t, angle, color) in enumerate((
            (.278, .192, .045, 2, "rust"), (.246, .164, .038, -6, "sage"),
            (.257, .178, .052, 6, "blue"), (.207, .141, .033, -4, "ochre"))):
        x, z = -.406 + (.005, -.012, .012, -.022)[i], -.168 + i*.012
        c, s = cos(radians(angle)), sin(radians(angle))

        def at(u, v, w):
            along = width/2-v
            return x+along*c+w*s, y+t/2+u, z-along*s+w*c

        _bound_book(m, p, at, t, width, depth, color, i)
        y += t+.001


def _featured_book(m, p, x, z, w, h, color, title):
    c, s = cos(radians(23)), sin(radians(23))
    y = _counter_y(z-s*h/2)+c*h/2+.002

    def at(u, v, d):
        return x-u, y+c*v+s*d, z+s*v-c*d

    _board(m, p[color], at, w, h, .006, cut=.005, bevel=.001)
    _board(m, p["paper"], lambda u, v, d: at(u, v, .005+d), w-.008, h-.009,
           .033, cut=.004, bevel=.001)
    _board(m, p[color], lambda u, v, d: at(u, v, .037+d), w, h, .006, cut=.006, bevel=.001)
    m.beam(p[color], at(-w/2+.003, -h/2, .019), at(-w/2+.003, h/2, .019), .008, .043)
    heel = z-s*h/2
    for u in (-w*.30, w*.30):
        z_back = min(.197, z+.081)
        _rod(m, p["brass"], at(u, -h*.2, -.002), at(u, h*.29, -.002), .0045, 8)
        _rod(m, p["brass"], at(u, h*.23, -.004), (x-u, _counter_y(z_back), z_back), .004, 8)
        _rod(m, p["brass"], (x-u, _counter_y(z_back), z_back), (x-u, _counter_y(heel)+.005, heel-.034), .004, 8)

    def ink(u, v):
        return at(u, v, .0438)

    _word(m, p["paper"], ink, title, 0, .078, w-.032, .027, .100)
    _stroke(m, p["paper"], ink, [(-w*.396, .053), (w*.396, .053)], .0027)
    _print(m, p["ochre"], ink, [(.018+.033*cos(tau*i/24), .005+.033*sin(tau*i/24)) for i in range(24)])
    _print(m, p["sage"], lambda u, v: at(u, v, .0445), [(-w*.42, -.058), (-w*.42, -.022),
           (-w*.23, -.015), (-w*.08, .009), (w*.13, -.024), (w*.42, -.031), (w*.42, -.058)])
    for i in range(3):
        _stroke(m, p["paper"], ink, [(-w*.37, -.070-i*.008), (w*(.36-i*.09), -.070-i*.008)], .0025)


def _open_book(m, p, x, z, w, h, rotation, lift, color):
    c, s = cos(radians(rotation)), sin(radians(rotation))
    half = w/2

    def at(u, v, d):
        xx, zz = x-u*c+v*s, z+u*s+v*c
        return xx, _counter_y(zz)+d, zz

    knots = (-half, -.73*half, -.33*half, -.11*half, 0, .11*half, .36*half, .73*half, half)
    y = (.024, .021, .024, .025, .017, .024, .025, .021+lift*.43, .018+lift)

    def page_height(u):
        for i, b in enumerate(knots[1:]):
            if u <= b:
                return y[i] + (y[i+1]-y[i])*(u-knots[i])/(b-knots[i])
        return y[-1]

    def bottom(u):
        return .004+lift*.47*max(0, u/half)**2

    cover = (-half-.004, *knots[1:-1], half+.004)
    for a, b in zip(cover, cover[1:]):
        v = h/2
        low = [at(u, t, bottom(u)-.0035) for u, t in ((a, -v), (b, -v), (b, v), (a, v))]
        high = [at(u, t, bottom(u)) for u, t in ((a, -v), (b, -v), (b, v), (a, v))]
        m._face(p[color], low[::-1])
        m._face(p[color], high)
        for i in (0, 2):
            m.quad(p[color], low[i], low[i+1], high[i+1], high[i])
        if a == cover[0]:
            m.quad(p[color], low[3], low[0], high[0], high[3])
        if b == cover[-1]:
            m.quad(p[color], low[1], low[2], high[2], high[1])

    for a, b in zip(knots, knots[1:]):
        v = h/2-.004
        _rectangle(m, p["paper"], lambda u, t: at(u, t, page_height(u)), a, -v, b, v)
        m.quad(p["paper"], at(a, -v, bottom(a)), at(b, -v, bottom(b)),
               at(b, -v, page_height(b)), at(a, -v, page_height(a)))
        m.quad(p["paper"], at(b, v, bottom(b)), at(a, v, bottom(a)),
               at(a, v, page_height(a)), at(b, v, page_height(b)))
        if a >= .11*half or b <= -.11*half:
            _stroke(m, p["ochre"], lambda u, d: at(u, -v-.0006, d),
                    [(a, .011+bottom(a)), (b, .011+bottom(b))], .0011)
    for side in (-1, 1):
        u, v = side*half, h/2-.004
        m.quad(p["paper"], at(u, -side*v, bottom(u)), at(u, side*v, bottom(u)),
               at(u, side*v, page_height(u)), at(u, -side*v, page_height(u)))

    def ink(u, v):
        return at(u, v, page_height(u)+.00065)

    # Small original prints suggest a harbor guide and a book of coastal poems.
    head = h*.276
    _word(m, p["ink"], ink, "TIDE" if lift > .028 else "PORT", -.52*half, head, .66*half, .016)
    for side in (-1, 1):
        for i, length in enumerate((.66, .72, .67, .70, .46, .72, .63, .52, .69, .39)):
            v = -.018-i*.009 if side < 0 else .068-i*.010
            left = -.87*half if side < 0 else .17*half
            right = left+length*half
            cuts = [left]+[u for u in knots if left < u < right]+[right]
            for a, b in zip(cuts, cuts[1:]):
                _rectangle(m, p["shadow"], ink, a, v, b, v+.0016)
    # Inset illustration follows the same bank as the underlying leaf.
    left, right = -.87*half, -.17*half
    for a, b in zip((left, knots[1], knots[2]), (knots[1], knots[2], right)):
        _rectangle(m, p["sage"], ink, a, -.005, b, .041)
    for i in range(3):
        v = .001+i*.009
        for a, b in zip((left, knots[1], knots[2]), (knots[1], knots[2], right)):
            _rectangle(m, p["blue"], lambda u, t: at(u, t, page_height(u)+.0012), a, v, b, v+.003)
    _print(m, p["ochre"], lambda u, t: at(u, t, page_height(u)+.0014),
           [(-.528*half+.011*cos(tau*i/16), .029+.011*sin(tau*i/16)) for i in range(16)])
    _rectangle(m, p["rust"], lambda u, v: at(u, v, .008), -.005, -h/2-.024, .005, -h/2+.008)


def build(m):
    p = {
        "green": m.mat("Nautilus bottle-green lacquer", "#28594f", .33, .19),
        "shadow": m.mat("Nautilus dark iron", "#213b38", .53, .27),
        "brass": m.mat("Nautilus burnished brass", "#cbaa6a", .35, .59),
        "wood": m.mat("Nautilus oiled oak", "#bc8757", .55, finish="wood"),
        "ink": m.mat("Nautilus carbon black", "#262a29", .83),
        "paper": m.mat("Nautilus cream stock", "#f1dfb8", .83),
        "rust": m.mat("Nautilus persimmon bookcloth", "#a84f44", .73),
        "blue": m.mat("Nautilus indigo bookcloth", "#425a7a", .75),
        "ochre": m.mat("Nautilus ochre bookcloth", "#c9974e", .77),
        "sage": m.mat("Nautilus sage bookcloth", "#71957b", .68),
    }
    _running_gear(m, p)
    _cabinet(m, p)
    _counter(m, p)
    _canopy(m, p)
    _shelf_stock(m, p)
    _open_book(m, p, .354, -.066, .306, .247, -10, .055, "rust")
    _open_book(m, p, -.350, -.094, .266, .205, 11, .018, "blue")
    _featured_book(m, p, .073, .082, .156, .235, "rust", "ATLAS")
    _featured_book(m, p, -.105, .098, .143, .208, "blue", "DUNE")
