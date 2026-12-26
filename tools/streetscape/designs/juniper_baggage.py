"""Juniper 27. A parked covered baggage wagon, drawbar folded at +X."""

from math import cos, hypot, pi, sin, tau
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont

from architecture.geometry import polygon


TITLE = "Багажная тележка Juniper"
CATEGORY = "Транспорт и навигация"

MID = -.080
BED = .572
AXLES = (-1.068, .908)
TRACK = .618
POSTS = (MID-1.363, MID+1.363)
SIDES = (-1, 1)

# The gates are latched. Tuck the wheel proxies inside the tyre shoulders.
# Above the gate line the bags and arched roof have their own narrower volumes.
COLLIDERS = [
    ((MID, .675, 0), (2.886, .494, 1.508), 0),
    ((MID, .359, 0), (2.677, .138, .932), 0),
    ((MID, 1.165, 0), (2.620, .486, 1.268), 0),
    ((.292, 1.475, .452), (.825, .134, .315), 0),
    ((-1.563, .352, 0), (.174, .148, .169), 0),
    ((1.432, .513, 0), (.191, .490, .746), 0),
    ((1.531, .966, 0), (.139, .450, .419), 0),
    ((1.592, 1.369, 0), (.099, .400, .229), 0),
    ((MID, 2.073, 0), (2.902, .110, .879), 0),
]
for _side in SIDES:
    COLLIDERS.extend([
        ((MID + 1.363*_side, 1.343, 0), (.056, .848, 1.465), 0),
        ((MID, 1.804, .785*_side), (2.900, .202, .050), 0),
        ((MID, 1.962, .586*_side), (2.896, .128, .347), 0),
    ])
    for _x in AXLES:
        COLLIDERS.append(((_x, .219, TRACK*_side), (.416, .438, .164), 0))
    # A small protrusion only at each rubber buffer and its reflector.
    for _end in SIDES:
        COLLIDERS.append(((MID+1.449*_end, .524, .593*_side), (.068, .143, .208), 0))


def _palette(m):
    return SimpleNamespace(
        teal=m.mat("Juniper spruce enamel", "#176563", .40, .27),
        deep=m.mat("Juniper blue steel", "#20404c", .51, .42),
        bead=m.mat("Juniper porcelain enamel", "#ebe6d3", .34, .18),
        steel=m.mat("Juniper satin nickel", "#afbfbd", .34, .66),
        grey=m.mat("Juniper wheel steel", "#667a7c", .48, .54),
        tyre=m.mat("Juniper black rubber", "#202933", .83),
        tent=m.mat("Juniper woven ecru", "#f1dfba", .87, double_sided=True),
        gold=m.mat("Apron saffron", "#fbb234", .46, .10),
        red=m.mat("Apron persimmon", "#e7543d", .41, .06),
        mint=m.mat("Lagoon luggage", "#54b8aa", .38, .11),
        blue=m.mat("Del Mar suitcases", "#5676b1", .38, .11),
        leather=m.mat("Cognac strap leather", "#ab623a", .62),
        navy=m.mat("Marine twill", "#304363", .91),
    )


def _print_sheet(m):
    # Shared markings on the two valances, the two end panels and the chassis.
    labels = ("Juniper", "RAMP   27", "LUMA  BAY", "09 / 27")
    font = ImageFont.load_default(size=74)
    pen = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return pen.textbbox((0, 0), text, font=font, stroke_width=1)

    pad = 10
    stride = bounds("A\n\nA")[3] - bounds("A")[3]
    text = "\n\n".join(labels)
    left, top, right, bottom = bounds(text)
    w, h = right-left+2*pad, bottom-top+2*pad
    ink = m.mat("Juniper silk screen", "#fff4d8", .58, emission=.035)
    m.lettering[ink] = (text, font, (left, top, right, bottom), pad)
    sheet = {}
    for i, label in enumerate(labels):
        a, b, c, d = bounds(label)
        a, c = a-left+pad-4, c-left+pad+4
        b, d = b-top+pad+stride*i-4, d-top+pad+stride*i+4
        sheet[label] = (ink, (c-a)/(d-b), ((a/w, d/h), (c/w, d/h), (c/w, b/h), (a/w, b/h)))
    return sheet


def _inscription(m, sheet, key, at, u, v, w, h, italic=False):
    ink, aspect, uv = sheet[key]
    h = min(h, w/aspect)
    w = h*aspect
    lean = .135 if italic else 0
    m._face(ink, [at(u+(x*w+lean*y*h)/2, v+y*h/2)
                  for x, y in ((-1,-1), (1,-1), (1,1), (-1,1))], uv)


def _badge(m, p, at, u, v, r):
    # Three swept pinions and a low sun. The same mark is painted on the crate ends.
    def mark(mat, outline):
        ring, cap = polygon(outline)
        for tri in cap:
            m.tri(mat, *(at(u+r*ring[i][0], v+r*ring[i][1]) for i in tri))

    mark(p.gold, [(-.55+.33*cos(j*tau/14), .48+.33*sin(j*tau/14)) for j in range(14)])
    mark(p.bead, [(-1.22,.08), (-.18,.08), (.55,.78), (1.42,.78), (.15,-.21), (-.88,-.21)])
    mark(p.gold, [(-.74,-.34), (.15,-.34), (.90,.18), (1.17,.18), (.20,-.61), (-.45,-.61)])
    mark(p.bead, [(-.31,-.74), (.23,-.74), (.73,-.42), (.24,-.93), (-.1,-.93)])


def _rounded(w, h, r, steps=2):
    # Counter-clockwise ring in the local XY plane.
    points = []
    for i, (sx, sy) in enumerate(((1,1), (-1,1), (-1,-1), (1,-1))):
        for j in range(steps+1):
            t = (i+j/steps)*pi/2
            points.append((sx*(w/2-r)+r*cos(t), sy*(h/2-r)+r*sin(t)))
    return points


def _join(m, mat, lo, hi):
    for i in range(len(lo)):
        m.quad(mat, lo[i-1], lo[i], hi[i], hi[i-1])


def _wheel(m, p, x, s):
    # Turn a section through the tyre, rolled bead, dished wheel and dust cap.
    # A narrow, flat contact patch occupies the bottom of the run.
    profile = (
        (p.grey, .096, -.058), (p.tyre, .173, -.077),
        (p.tyre, .212, -.065), (p.tyre, .225, -.043),
        (p.tyre, .225, .044), (p.tyre, .212, .067),
        (p.tyre, .172, .082), (p.tyre, .140, .077),
        (p.bead, .134, .081), (p.bead, .122, .078),
        (p.grey, .104, .053), (p.steel, .079, .062),
        (p.bead, .050, .082), (p.teal, .043, .096),
    )
    count = 18
    circle = [(cos(tau*i/count), sin(tau*i/count)) for i in range(count)]
    last = None
    for mat, radius, depth in profile:
        ring = [(x+s*radius*u, max(0, .221+radius*v), s*(TRACK+depth)) for u, v in circle]
        if last is None:
            m._face(mat, ring[::-1])
        else:
            dr, dd = radius-r0, depth-d0
            length = hypot(dr, dd)
            normals = [(s*u*dd/length, v*dd/length, -s*dr/length) for u, v in circle]
            for i in range(count):
                a, b = normals[i-1], normals[i]
                m._face(mat, (last[i-1], last[i], ring[i], ring[i-1]), normals=(a,b,b,a))
        last, r0, d0 = ring, radius, depth
    m._face(p.teal, last)
    for i in range(5):
        a = i*tau/5
        u, y = x+.069*cos(a), .221+.069*sin(a)
        shape = [(u+.011*cos(tau*j/6), y+.011*sin(tau*j/6)) for j in range(6)]
        m.profile(p.deep, shape, *sorted((s*(TRACK+.062), s*(TRACK+.084))))


def _trailer(m, p, sheet):
    for x in AXLES:
        for s in SIDES:
            _wheel(m, p, x, s)
            m.box(p.grey, (x, .318, s*.360), (.235, .168, .083))
            m.box(p.deep, (x, .349, s*.364), (.432, .039, .124))
            m.box(p.steel, (x, .392, s*.358), (.175, .050, .128))
        m.box(p.deep, (x, .221, 0), (.126, .121, 1.166))
    # Front turntable under the deck and the rear crossmember.
    m.cyl(p.grey, (AXLES[1], .394, 0), .345, .074, 16)
    m.cyl(p.deep, (AXLES[1], .439, 0), .377, .041, 16)
    for s in SIDES:
        m.box(p.deep, (MID, .421, s*.373), (2.729, .091, .124))
        m.box(p.steel, (MID, .409, s*.439), (2.57, .027, .015))
    for x in (-1.402, -.535, .264, 1.219):
        m.box(p.grey, (x, .427, 0), (.083, .064, 1.285))

    for mat, w, d, low, high, rad in (
            (p.teal, 2.88, 1.49, .452, .498, .068),
            (p.bead, 2.846, 1.471, .498, .551, .062),
            (p.deep, 2.851, 1.479, .551, BED, .064)):
        m.prism(mat, [(MID+x,z) for x,z in _rounded(w,d,rad)], low, high)
    for s in SIDES:
        for dx in (-1.301, -.752, .752, 1.301):
            x = MID+dx
            m.box(p.gold if dx>0 else p.red, (x, .519, s*.741), (.145, .034, .012))
        for dx in (-.58, -.415, .415, .58):
            m.box(p.grey, (MID+dx, .514, s*.742), (.020, .054, .015))
        m.box(p.teal, (MID, .521, s*.748), (.656, .086, .022))
        _inscription(m, sheet, "RAMP   27", lambda u,v: (MID+s*u,v,s*.761),
                     0, .523, .563, .069)
        for end in SIDES:
            x = MID+end*1.418
            m.box(p.tyre, (x, .524, s*.593), (.083, .143, .208))
            m.box(p.steel, (x+.044*end, .524, s*.593), (.018, .086, .144))
            m.box(p.red if end<0 else p.gold, (x+.057*end, .524, s*.593), (.016, .058, .12))


def _drawbar(m, p):
    # Twin clevis pins on the steering bogie. The two arms lock upright when parked.
    for s in SIDES:
        z = s*.311
        m.beam(p.deep, (.971, .32, z), (1.484, .32, z), .082, .099)
        m.box(p.steel, (1.448, .322, z), (.148, .125, .132))
        m.beam(p.gold, (1.454, .316, z), (1.590, 1.255, s*.041), .064, .068)
        m.box(p.deep, (1.452, .327, s*.386), (.058, .057, .025))
        m.beam(p.deep, (1.507, .695, s*.176), (1.522, .802, s*.155), .081, .079)
        m.beam(p.steel, (1.498, .693, s*.205), (1.516, .801, s*.171), .013)
    m.box(p.gold, (1.505, .662, 0), (.074, .060, .424))
    m.box(p.teal, (1.591, 1.286, 0), (.083, .179, .116))
    m.box(p.steel, (1.588, 1.193, 0), (.091, .080, .206))
    m.box(p.gold, (1.615, 1.290, 0), (.044, .058, .132))
    m.box(p.deep, (1.438, 1.237, 0), (.242, .053, .103))
    m.box(p.steel, (1.344, 1.232, 0), (.052, .145, .146))
    # A genuine opening in the towing eye, even from its reverse face.
    layers = [(.061, 1.570), (.100, 1.570), (.115, 1.587), (.115, 1.630),
              (.100, 1.646), (.061, 1.646), (.061, 1.570)]
    prev = None
    for j,(r, x) in enumerate(layers):
        ring = [(x, 1.449+r*cos(i*tau/18), r*sin(i*tau/18)) for i in range(18)]
        if prev is not None:
            _join(m, p.steel if j in (1,5,6) else p.gold, prev, ring)
        prev = ring

    # Coupling jaw for the next wagon, with its spring-loaded pin dropped in place.
    for y in (.282, .394):
        m.prism(p.grey, [(-1.650,-.051), (-1.615,-.082), (-1.381,-.082),
                         (-1.381,.082), (-1.615,.082), (-1.650,.051)], y, y+.029)
    m.box(p.deep, (-1.426, .38, 0), (.114, .141, .193))
    m.cyl(p.gold, (-1.594, .357, 0), .029, .204, 10)
    m.cyl(p.steel, (-1.594, .461, 0), .042, .028, 10)


def _gates(m, p):
    # Low, split loading gates and two tall welded end screens. Vertical wire
    # runs sit just inside the crossing wires, captured by the same box rail.
    for x in POSTS:
        for s in SIDES:
            z = s*.707
            m.box(p.teal, (x, 1.256, z), (.061, 1.386, .058))
            m.box(p.bead, (x, 1.345, z+s*.029), (.031, .731, .006))
            for level in (.666, .926, 1.683):
                m.box(p.steel, (x, level, z), (.072, .065, .072))
            m.beam(p.deep, (x, 1.449, z), (x, 1.77, s*.405), .036)
    for s in SIDES:
        z = s*.718
        for sign in SIDES:
            cx = MID+sign*.681
            m.box(p.teal, (cx, .620, z), (1.32, .097, .044))
            m.box(p.bead, (cx, .907, z), (1.301, .044, .044))
            m.box(p.teal, (MID+.031*sign, .772, z), (.039, .315, .040))
            for i in range(-5, 6):
                m.box(p.grey, (cx+i*.108, .776, z-.004*s), (.010, .239, .011))
            for y in (.737, .817):
                m.box(p.grey, (cx, y, z+.006*s), (1.296, .010, .010))
            # The hinge shoes sit just outside the rub strip.
            for u in (-.413, .413):
                m.box(p.steel, (cx+u, .608, z+.027*s), (.127, .077, .018))
                m.box(p.deep, (cx+u, .573, z+.035*s), (.147, .029, .031))
            m.box(p.deep, (cx+.485*sign, .904, z+.015*s), (.086, .071, .052))
            m.box(p.gold, (cx+.485*sign, .887, z+.048*s), (.034, .093, .015))
        m.box(p.deep, (MID, .932, z+.006*s), (.189, .046, .049))
        m.box(p.gold, (MID, .900, z+.041*s), (.129, .028, .021))

        x = MID+s*1.363
        for y in (.615, .944, 1.256, 1.657):
            m.box(p.teal, (x, y, 0), (.045, .052, 1.366))
        for i in range(-6, 7):
            m.box(p.grey, (x-.004*s, 1.139, i*.104), (.011, 1.014, .011))
        for y in (.716, .812, .891, 1.045, 1.153, 1.357, 1.455, 1.551):
            m.box(p.grey, (x+.006*s, y, 0), (.011, .011, 1.374))
        for side in SIDES:
            m.beam(p.deep, (x+.024*s, .635, side*.66),
                   (x+.024*s, 1.237, side*.083), .024, .031)
            m.box(p.steel, (x+.031*s, 1.512, side*.531), (.033, .117, .184))
            m.box(p.deep, (x+.052*s, 1.509, side*.531), (.021, .082, .148))
            m.box(p.gold if s>0 else p.red, (x+.067*s, 1.512, side*.531), (.014, .063, .105))


def _roof(m, p, sheet):
    # Stretched canvas panels follow four bowed ribs. Stitch lines dip a
    # little between hoops, while the drip edges stay straight.
    zcuts = [-.81, -.758, -.690, -.587, -.438, -.238, 0, .238, .438, .587, .690, .758, .81]
    ribs = (POSTS[0], MID-.458, MID+.458, POSTS[1])
    spans = (MID-1.452, *ribs, MID+1.452)

    def crest(z):
        t = z/.81
        return 2.128-.214*t*t-.032*t**6

    for j, (xa, xb) in enumerate(zip(spans, spans[1:])):
        def point(u, z):
            droop = .014*sin(pi*u)*(1-(z/.81)**2) if 0 < j < 4 else 0
            return xa+(xb-xa)*u, crest(z)-droop, z

        samples = (0, .225, .5, .775, 1) if 0 < j < 4 else (0, 1)
        for u, v in zip(samples, samples[1:]):
            for za, zb in zip(zcuts, zcuts[1:]):
                mat = p.tent
                if j in (0, 4) or abs(za+zb)>1.47:
                    mat = p.teal
                elif abs(za+zb)>1.36:
                    mat = p.gold
                m.quad(mat, point(u, za), point(u, zb), point(v, zb), point(v, za))
                if mat != p.tent:
                    for_back = (point(u, za), point(v, za), point(v, zb), point(u, zb))
                    m._face(p.deep, [(x,y-.005,z) for x,y,z in for_back])

    # Aluminium arches with a narrow crown tape on the outside.
    for x in ribs:
        for a,b in zip(zcuts, zcuts[1:]):
            ya, yb = crest(a), crest(b)
            m.quad(p.bead, (x-.011, ya+.002, a), (x-.011, yb+.002, b),
                   (x+.011, yb+.002, b), (x+.011, ya+.002, a))
            m.quad(p.steel, (x-.019, ya-.033, a), (x+.019, ya-.033, a),
                   (x+.019, yb-.033, b), (x-.019, yb-.033, b))
            for s in SIDES:
                u = x+s*.019
                points = [(u,ya-.033,a), (u,ya,a), (u,yb,b), (u,yb-.033,b)]
                m._face(p.steel, points if s>0 else points[::-1])

    m.box(p.steel, (MID, 2.072, 0), (2.788, .049, .041))
    for s in SIDES:
        # The long valance carries the airport name on both kerb and apron faces.
        z = s*.784
        m.box(p.deep, (MID, 1.795, s*.730), (2.797, .157, .046))
        m.box(p.teal, (MID, 1.797, z), (2.903, .208, .042))
        m.box(p.gold, (MID, 1.695, s*.788), (2.898, .029, .044))
        m.box(p.bead, (MID, 1.877, s*.803), (2.892, .012, .010))
        side = lambda u,v: (MID+s*u, v, s*.808)
        _badge(m, p, side, -.335, 1.795, .082)
        _inscription(m, sheet, "Juniper", side, .129, 1.796, .708, .156, True)
        _inscription(m, sheet, "09 / 27", side, 1.039, 1.795, .319, .068)
        for dx in (-1.354, -.813, .813, 1.354):
            m.box(p.steel, (MID+dx, 1.808, z+.021*s), (.031, .074, .008))
            m.box(p.deep, (MID+dx, 1.808, z+.026*s), (.014, .026, .004))
        for i in range(3):
            u = -1.178+.098*i
            m.beam(p.gold if i==0 else p.bead, side(u, 1.751), side(u+.071, 1.838), .004, .028)

        # Arched header at the hitch and trailing end.
        x = MID+s*1.452
        for a,b in zip(zcuts, zcuts[1:]):
            points = [(x, 1.746,a), (x, crest(a),a), (x, crest(b),b), (x, 1.746,b)]
            m._face(p.teal, points if s>0 else points[::-1])
            inside = [(x-.008*s,y,z) for x,y,z in points]
            m._face(p.deep, inside[::-1] if s>0 else inside)
        m.box(p.teal, (x-s*.035, 1.737, 0), (.071, .114, 1.559))
        m.box(p.gold, (x-s*.018, 1.694, 0), (.044, .026, 1.552))
        end = lambda u,v: (x+.003*s, v, -s*u)
        _badge(m, p, end, -.28, 1.898, .118)
        _inscription(m, sheet, "Juniper", end, .176, 1.950, .545, .131, True)
        _inscription(m, sheet, "LUMA  BAY", end, .171, 1.816, .409, .059)


def _tag(m, p, at, u, v, d, ink):
    # Thermal ticket with a coloured handling tab, barcode and a tongue folded
    # over the moulded grip. All marks lie in the same skewed card plane.
    def patch(mat, x0, y0, x1, y1, depth):
        m._face(mat, [at(u+x+.143*y, v+y, d+depth)
                      for x,y in ((x0,y0),(x1,y0),(x1,y1),(x0,y1))])

    patch(p.bead, -.031, -.138, .031, 0, 0)
    patch(ink, -.031, -.138, .031, -.116, .0011)
    patch(p.deep, -.022, -.052, .021, -.042, .0011)
    for x,w in ((-.022,.003), (-.016,.005), (-.009,.003), (-.002,.007),
                (.009,.003), (.014,.002), (.019,.004)):
        patch(p.tyre, x, -.099, x+w, -.063, .0011)
    m.beam(p.bead, at(u, v, d), at(u, v+.026, .004), .026, .005)


def _suitcase(m, p, x, z, s, w, h, shell, kind, depth=.308, center=False):
    base = BED+.049
    mid = base+h/2
    d = depth/2

    def at(u, v, t):
        return x+s*u, mid+v, z+s*t

    def box(mat, u, v, t, a, b, c):
        m.box(mat, at(u,v,t), (a,b,c))

    # Two injection-moulded halves, a short zipper section and rounded chamfers.
    rows = ((-d, .024, shell), (-d+.025, .0, shell), (-.019, 0, shell),
            (.006, 0, p.tyre), (d-.025, 0, shell), (d,.024,shell))
    last = None
    for t, inset, mat in rows:
        ring = [at(u,v,t) for u,v in _rounded(w-2*inset,h-2*inset,.069-inset)]
        if last is None:
            m._face(mat, ring[::-1])
        else:
            _join(m, mat, last, ring)
        last = ring
    m._face(shell, last)

    # Recessed trolley handle, paired casters and a short rubber carrying grip.
    for sign in SIDES:
        for edge in SIDES:
            box(p.tyre, sign*(w/2-.078), -h/2-.019, edge*(d-.058), .058, .060, .048)
        box(p.steel, sign*.066, h/2+.033, -.074, .019, .085, .021)
    box(p.tyre, 0, h/2+.074, -.074, .176, .026, .036)
    box(p.deep, 0, h/2+.002, -.074, .181, .016, .048)
    if center:
        return
    for sign in SIDES:
        m.beam(p.tyre, at(sign*.095,h/2,.016), at(sign*.071,h/2+.041,.016), .028)
    box(p.deep, 0, h/2+.04, .016, .153, .022, .040)
    if kind in (0, 2):
        for j in range(-2,3):
            u = j*w*.145
            length = h-.115-.033*abs(j)
            outline = _rounded(.030,length,.012,1)
            rim = [at(u+a,b,d-.002) for a,b in outline]
            face = [at(u+a*.52,b*.969,d+.012) for a,b in outline]
            _join(m, shell, rim, face)
            m._face(shell, face)
    else:
        # Contrast webbing and the double latch of a compression belt.
        color = p.gold if kind==1 else p.leather
        for sign in SIDES:
            u = .298*w*sign
            box(color, u, .0, d, .044, h-.057, .013)
            box(color, u, h/2-.001, 0, .044, .014, depth-.046)
            m.beam(color, at(u,h/2-.032,d), at(u,h/2,d-.029), .044,.012)
            box(p.deep, u, .060, d+.009, .060, .075, .018)
            box(p.steel, u, .062, d+.020, .034, .032, .007)
    box(p.steel, -.106, h/2+.004, -.003, .056, .015, .034)
    if kind in (1, 2):
        _tag(m, p, at, .039, h/2+.012, d+.017, p.red if kind==2 else p.mint)
    else:
        box(p.steel, 0, h/2-.065, d+.007, .112, .039, .015)
        box(p.deep, 0, h/2-.065, d+.016, .080, .018, .006)


def _holdall(m, p, x, z, s, base, w, h, d, body, strap, low=False):
    # A softer sewn section with a flat base and a cinched-in top zip.
    def at(u, v, t):
        return x+s*u, base+v, z+s*t

    rows = ((0, .047, .026), (.028, .009, .006), (.36*h, 0, 0),
            (.73*h, .021,.016), (h-.029, .069, .058), (h,.089,.079))
    last = None
    for y, a, b in rows:
        section = _rounded(w-2*a, d-2*b, .065 if b<.055 else .049)
        ring = [at(u,y,t) for u,t in section[::-1]]
        if last is None:
            m._face(p.deep, ring[::-1])
        else:
            _join(m, body if y>.03 else p.deep, last, ring)
        last = ring
    m._face(body, ring)
    m.box(p.tyre, at(0,h,0), (w-.171,.009,.017))
    m.box(p.steel, at(w*.284,h+.008,.0), (.061,.014,.025))
    for sign in SIDES:
        u = sign*w*.247
        for side in SIDES:
            for (ya,_,a),(yb,_,b) in zip(rows,rows[1:]):
                lo = side*(d/2-a+.003)
                hi = side*(d/2-b+.003)
                m.quad(strap, at(u-.019*side,ya,lo), at(u+.019*side,ya,lo),
                       at(u+.019*side,yb,hi), at(u-.019*side,yb,hi))
            if not low:
                m.beam(strap, at(u,h-.005,side*(d/2-.075)), at(sign*.082,h+.091,side*.038), .024, .031)
    if not low:
        for side in SIDES:
            m.beam(p.leather, at(-.092,h+.091,side*.038), at(.092,h+.091,side*.038), .029)
    m.box(p.navy if body != p.navy else p.deep, at(0,.448*h,d/2), (.314,.161,.029))
    m.box(strap, at(0,.569*h,d/2+.017), (.288,.022,.010))
    m.box(p.steel, at(.106,.557*h,d/2+.024), (.026,.044,.008))
    m.box(p.bead, at(-.084,.396*h,d/2+.017), (.077,.037,.008))


def _manifest(m, p):
    # A staggered front row so the collapsed handles read above the gates.
    for x,w,h,z,color,kind in (
            (-1.132,.448,.745,-.464,p.blue,1), (-.615,.459,.694,-.454,p.gold,0),
            (-.079,.485,.816,-.481,p.red,2), (.454,.427,.635,-.430,p.navy,3),
            (.972,.445,.765,-.476,p.mint,2)):
        _suitcase(m,p,x,z,-1,w,h,color,kind)
    for x,h,color in ((-.236,.735,p.bead), (.327,.818,p.teal), (.926,.681,p.gold)):
        _suitcase(m,p,x,0,1,.471,h,color,0,.371,True)
    _suitcase(m,p,-1.144,.447,1,.434,.785,p.mint,2)
    _suitcase(m,p,1.006,.472,1,.429,.721,p.red,1)
    # The wider canvas bags lie broadside, with a second layer over the
    # compressed handles of the bottom row.
    for x,z,w,h,d,upper,lower,strap in (
            (-.548,.445,.675,.408,.353,p.blue,p.navy,p.leather),
            (.293,.452,.877,.478,.356,p.navy,p.leather,p.gold),
            (-.950,.019,.814,.461,.399,p.leather,p.blue,p.deep)):
        _holdall(m,p,x,z,1,BED,w,h,d,lower,strap,True)
        _holdall(m,p,x,z,1,BED+h,w-.056,.389,d-.024,upper,strap)


def build(m):
    paint = _palette(m)
    sheet = _print_sheet(m)
    _trailer(m,paint,sheet)
    _drawbar(m,paint)
    _gates(m,paint)
    _manifest(m,paint)
    _roof(m,paint,sheet)
