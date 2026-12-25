"""Mesa Suntrail 27. The crew's second-hand home in Marea, parked facing -Z.

The outer skin and the birch lining share aperture bounds. Distances are in
metres. Side panels use station Z, ends use X, and positive depth faces out.
The door is drawn shut on the right flank, then swung out on its hinge.
"""
from functools import partial
from math import atan2, cos, degrees, hypot, pi, radians, sin, sqrt, tau

from coachwork import patch, stripe
from fittings import _GLYPHS, _steering
from geometry import add, clamp, cross, lerp, mul, sub


CREAM = "#eadab9"
PARCHMENT = "#e7d4b0"
BROWN = "#613729"
RUST = "#b45636"
AMBER = "#d37a43"
HONEY = "#e4aa59"
FRAME = "#b7ad96"
SHADOW = "#382c27"
BIRCH = "#d7c09d"
TOBACCO = "#754831"
TEAL = "#356762"

FLOOR = .72
CEILING = 2.73
NOSE, TAIL = -3.985, 3.956
HALF = 1.21
CORNER = .14
FLAT = HALF - CORNER
FORE, AFT = NOSE + CORNER, TAIL - CORNER
BASE, WAIST, EAVE = .328, .905, 2.696
DEPTH = .078
RADIUS, ARCH = .394, .466
AXLES = (-2.534, 2.19)
FRONT_TUB = .644  # Inboard wall at the fourth vinyl plank, below the cab seats.
ENTRY = -1.24
JAMB, STRIKE = ENTRY - .545, ENTRY + .545
HEADER = 2.663
STEP = .268
TREADS = tuple((HALF+(i+.5)*STEP, FLOOR*(3-i)/4, ENTRY) for i in range(3))
CASSETTE_TOP = .655
DOOR_OPEN_DEG = 103
HINGE = (1.226, FLOOR, JAMB)
LID = (-.441, 1.008, -1.592)

SPEC = dict(
    id="mesa_suntrail", name="Mesa Suntrail 27 · Автодом", category="camper",
    length=8.25, width=2 * HALF, height=3.15, radius=RADIUS, tire=.248, track=2.068,
    axles=AXLES, clearance=BASE, arch_radius=ARCH, wheel_travel=(.061, .055, .061),
    rim=(10, .622, "steel"), rim_color="#847f74",
    paint=CREAM, accent=RUST, plate_text="4LB027", exposed_windscreen=True,
    seats=(), doors=(), roof="open",
    body=[(NOSE, FLAT, 1.335, 1.335), (FORE, HALF, 1.335, 1.335),
          (AFT, HALF, 1.335, 1.335), (TAIL, FLAT, 1.335, 1.335)],
    cabin=[(NOSE, 1.335, 1.335, FLAT, FLAT), (NOSE + .22, 1.335, EAVE, FLAT, FLAT),
           (AFT, 1.335, EAVE, HALF, FLAT), (TAIL, 1.335, EAVE, FLAT, FLAT)],
)

ANCHORS = {
    "EntryOutside": ((2.90, 0., ENTRY), 90),
    "EntryInside": ((.48, FLOOR, ENTRY), 90),
    "DriverSeat": ((-.76, 1.198, -2.76), 0),
    "PassengerSeat": ((.76, 1.198, -2.76), 0),
    "BenchFront": ((-.784, 1.182, -1.549), 180),
    "BenchRear": ((-.784, 1.182, .149), 0),
    "CashBox": ((-.608, .803, LID[2]), -90),
    "Table": ((-.79, 1.47, -.70), 90),
    "Bed": ((0., 1.30, 3.185), 90),
    "Kitchen": ((.835, 1.61, .32), -90),
}
CEILING_LIGHTS = [((0, 2.50, -.99), 3.12, .70), ((0, 2.50, 1.83), 3.20, .64)]
LIGHTS = [*CEILING_LIGHTS, ((1.36, 2.34, -.45), 2.85, .54)]


def _swing(p):
    x, y, z = sub(p, HINGE)
    a = radians(DOOR_OPEN_DEG)
    return add(HINGE, (x*cos(a) + z*sin(a), y, z*cos(a) - x*sin(a)))


def _colliders():
    boxes = []

    def block(x0, x1, y0, y1, z0, z1):
        center = ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2)
        boxes.append((center, (x1-x0, y1-y0, z1-z0), 0))

    # Full floor at the sill, with clear headroom through the door frame.
    block(-HALF, HALF, BASE, FLOOR, NOSE, TAIL)
    block(-HALF, HALF, CEILING, 2.835, NOSE+.22, TAIL)
    block(-HALF, -1.132, FLOOR, CEILING, NOSE, TAIL)
    for a, b in ((NOSE, JAMB+.02), (STRIKE-.02, TAIL)):
        block(1.132, HALF, FLOOR, CEILING, a, b)
    block(1.132, HALF, HEADER-.021, CEILING, JAMB, STRIKE)
    block(-HALF, HALF, FLOOR, CEILING, TAIL-DEPTH, TAIL)
    block(-HALF, HALF, FLOOR, CEILING, NOSE, NOSE+.22)
    block(-1.16, 1.16, .346, .568, -4.13, NOSE)
    block(-1.16, 1.16, .346, .568, TAIL, 4.12)
    block(.59, 1.03, .55, 2.95, TAIL, 4.115)
    block(-.433, .433, 2.835, 3.15, -.305, .83)
    for sign in (-1, 1):
        x = sign*SPEC["track"]/2
        for axle in AXLES:
            block(x-.122, x+.122, 0, RADIUS*2, axle-.342, axle+.342)
        x = .76*sign
        block(x-.308, x+.308, FLOOR, 2.005, -3.04, -2.406)
        x = 1.365*sign
        block(x-.15, x+.15, 1.377, 1.99, -3.787, -3.49)
    block(-1.13, 1.13, FLOOR, 1.57, NOSE+.08, -3.498)
    block(-1.02, -.53, 1.22, 1.78, -3.498, -3.09)
    # Dining booth, record shelf, pantry, galley and transverse bunk.
    for a, b in ((-1.913, -1.30), (-.10, .513)):
        block(-1.132, -.45, FLOOR, 1.67, a, b)
    block(-1.132, -.45, FLOOR, 1.47, -1.122, -.278)
    block(-1.132, -.565, FLOOR, 1.50, .513, 1.59)
    block(-1.132, -.54, FLOOR, CEILING, 1.59, 2.51)
    block(.49, 1.132, FLOOR, 1.61, -.557, 1.423)
    block(.522, 1.132, FLOOR, CEILING, 1.423, 2.51)
    block(-1.132, 1.132, FLOOR, 1.307, 2.51, TAIL-DEPTH)
    # Smooth ramp through the tread noses. The top plane, not its center,
    # meets the floor at HALF. The lowest quarter extends into the approach.
    run = 4*STEP
    a = atan2(-FLOOR, run)
    p = (HALF + run/2, FLOOR/2, ENTRY)
    boxes.append((add(p, (.065*sin(a), -.065*cos(a), 0)),
                  (hypot(FLOOR, run), .13, 1.00), 0, degrees(a)))
    return boxes


COLLIDERS = _colliders()
PART_COLLIDERS = {
    "EntryDoor": [(_swing((1.18, (FLOOR+HEADER)/2, ENTRY)), (.063, HEADER-FLOOR-.035, 1.043), DOOR_OPEN_DEG)]
}

# Thin, planed edges are drawn as nested contours. Each row is a material,
# inset, corner radius and depth. This gives both sides of the window a lip.
def _rect(bounds, inset=0, radius=0, n=3):
    left, low, right, high = bounds
    left, low, right, high = left+inset, low+inset, right-inset, high-inset
    r = min(radius, (right-left)*.49, (high-low)*.49)
    corners = ((left+r, low+r), (right-r, low+r), (right-r, high-r), (left+r, high-r))
    return [(x + r*cos(a), y + r*sin(a)) for k, (x, y) in enumerate(corners)
            for i in range(n+1) for a in ((k+2+i/n)*pi/2,)]


def _face(g, mat, points, outward):
    for i in range(1, len(points)-1):
        g.tri(mat, points[0], points[i], points[i+1], outward)


def _panel(g, surf, outward, bounds, layers, center=None, n=3):
    prev = None
    for mat, inset, radius, depth in layers:
        row = [surf(u, v, depth) for u, v in _rect(bounds, inset, radius, n)]
        if prev:
            for i, a in enumerate(prev):
                j = (i+1) % len(row)
                g.quad(mat, a, prev[j], row[j], row[i], outward)
        prev = row
    if center:
        _face(g, center, prev, outward)


def _rect_face(g, mat, surf, bounds, depth, outward):
    a, b, c, d = bounds
    g.quad(mat, surf(a, b, depth), surf(c, b, depth), surf(c, d, depth), surf(a, d, depth), outward)


def _pipe(g, mat, points, radius):
    for a, b in zip(points, points[1:]):
        g.beam(mat, a, b, radius)


def _lettering(g, label, center, right, up, height, mat, aspect=.92, slant=.0):
    """Enamel badging, small printed matter and plates; axes are local to the page."""
    normal = cross(right, up)
    h, w = height/5, height*aspect/5

    def pt(x, y):
        return add(center, add(mul(right, w*x + h*slant*y), mul(up, h*y)))

    for col, letter in enumerate(label):
        x = col*4 - len(label)*2 + .5
        for i, row in enumerate(_GLYPHS.get(letter, "")):
            bits = int(row)
            j = 0
            while j < 3:
                start = j
                while j < 3 and bits & (4 >> j):
                    j += 1
                if j > start:
                    y = 1.5-i
                    g.quad(mat, pt(x+start, y), pt(x+j, y), pt(x+j, y+1), pt(x+start, y+1), normal)
                j += 1


# The body badges use the coachbuilder's slanted, single-stroke alphabet.
# Coordinates in tenths of cap height, with square terminals.
BADGE = {
    "S": [[(7,8),(2,8),(1,7),(1,5),(2,4),(6,4),(7,3),(7,1),(6,0),(1,0)]],
    "U": [[(1,8),(1,1.3),(2.3,0),(5.7,0),(7,1.3),(7,8)]],
    "N": [[(1,0),(1,8)],[(1,7.6),(7,.4)],[(7,8),(7,0)]],
    "T": [[(.1,8),(7.9,8)],[(4,8),(4,0)]],
    "R": [[(1,0),(1,8),(6,8),(7,7),(7,5),(6,4),(1,4)],[(3.7,4.1),(7,0)]],
    "A": [[(.5,0),(2.7,8),(5.3,8),(7.5,0)],[(1.4,3.2),(6.6,3.2)]],
    "I": [[(4,8),(4,0)]],
    "L": [[(1,8),(1,0),(7,0)]],
    "M": [[(.5,0),(.5,8)],[(.5,7.6),(4,3.2),(7.5,7.6)],[(7.5,8),(7.5,0)]],
    "E": [[(7,8),(1,8),(1,0),(7,0)],[(1,4),(6,4)]],
    "2": [[(1,6.6),(2.4,8),(6.1,8),(7,7.1),(7,5.1),(1,1.7),(1,0),(7,0)]],
    "7": [[(1,8),(7.1,8),(3,0)]],
}


def _wordmark(g, label, center, right, height, mat, aspect=1.):
    up = (0,1,0)
    normal = cross(right, up)
    start = -(len(label)*10-2)/2
    for i,letter in enumerate(label):
        for path in BADGE[letter]:
            points = [(height*((start+10*i+x)*aspect + (y-4)*.21)/10, height*(y-4)/10)
                      for x,y in path]
            stripe(g, mat, points, height*.163,
                   lambda u,v,d: add(center,add(mul(right,u),mul(up,v))), 0, normal)


def _rake(y):
    return .22*clamp((y-1.335)/(EAVE-1.335))


def _front(x, y, d=0):
    return (x, y, NOSE + _rake(y) - d)


def _rear(x, y, d=0):
    return (x, y, TAIL + d)


def _side(sign):
    def at(z, y, d=0):
        return (sign*(HALF+d), y, z + _rake(y)*clamp((-2.04-z)/(-2.04-FORE)))
    return at


def _door(z, y, d=0):
    return _swing((HALF+d, y, z))


def _window(g, surf, normal, bounds, distant, depth=DEPTH):
    if distant:
        _panel(g, surf, normal, bounds, [(None, 0, 0, 0), ("dark", .045, .055, .004)], "glass", n=1)
        return
    _panel(g, surf, normal, bounds, [
        (None, 0, 0, 0), ("paint", .006, .099, .001), ("rubber", .014, .093, .013),
        ("metal", .025, .084, .017), ("dark", .039, .074, .015),
        ("rubber", .047, .067, -.009)], "glass")
    _panel(g, surf, mul(normal, -1), bounds, [
        (None, 0, 0, -depth), (BIRCH, .003, .095, -depth),
        (FRAME, .017, .087, -depth-.008), (SHADOW, .042, .069, -depth+.001),
        ("rubber", .047, .067, -.009)])


# Rows are disjoint in station. Leave each cut-out empty across both skins.
CAB = (-3.743, 1.414, -2.04, 2.506)
DINING = (-1.823, 1.633, .275, 2.294)
GALLEY = (-.430, 1.734, 1.127, 2.294)
BUNK = (2.433, 1.705, 3.682, 2.321)
REAR_GLASS = (-1.019, 1.709, .498, 2.321)
DOOR_GLASS = (-1.55, 1.79, -.93, 2.458)
PORTAL = (JAMB, FLOOR, STRIKE, HEADER)
SCREENS = [(-FLAT, 1.362, -.003, 2.54), (.003, 1.362, FLAT, 2.54)]


def _wall(g, surf, normal, bounds, holes, distant, depth=DEPTH):
    left, low, right, high = bounds

    def board(a, b, c, d):
        if b >= d or a >= c:
            return
        cuts = [b] + ([1.335] if b < 1.335 < d else []) + [d]
        for y0, y1 in zip(cuts, cuts[1:]):
            _rect_face(g, "paint", surf, (a, y0, c, y1), 0, normal)
            if not distant:
                _rect_face(g, PARCHMENT, surf, (a, y0, c, y1), -depth, mul(normal, -1))

    for hole in holes:
        a, b, c, d = hole
        board(left, low, a, high)
        board(a, low, c, b)
        board(a, d, c, high)
        if hole != PORTAL:
            _window(g, surf, normal, hole, distant, depth)
        left = c
    board(left, low, right, high)


def _roof(g, distant):
    """Four rolled corner posts feed the rounded eaves of the fiberglass cap."""
    n = 3 if distant else 7
    levels = (BASE, .537, 1.335, EAVE)

    def plan(depth, y):
        row = []
        for end, sign, t in ((-1,-1,2), (-1,1,3), (1,1,0), (1,-1,1)):
            for j in range(n+1):
                a = (t + j/n)*pi/2
                cx, cz = cos(a), sin(a)
                z = FORE+_rake(y) if end < 0 else AFT
                p = (sign*FLAT+cx*(CORNER+depth), y, z+cz*(CORNER+depth))
                row.append((p, (cx, 0, cz)))
        return row

    for d, material, face in ((0, "paint", 1), (-DEPTH, PARCHMENT, -1)):
        if distant and d:
            continue
        rows = [plan(d, y) for y in levels]
        for a, b in zip(rows, rows[1:]):
            for i in range(len(a)):
                if (i+1) % (n+1):
                    edge = [a[i], a[i+1], b[i+1], b[i]]
                    g.quad(material, *(p for p, _ in edge), mul(a[i][1], face),
                           tuple(mul(v, face) for _, v in edge))
    prev = None
    for i in range(n+1):
        a = i*pi/(2*n)
        row = [(p, (x*cos(a), sin(a), z*cos(a)))
               for p, (x, _, z) in plan(CORNER*(cos(a)-1), EAVE+CORNER*sin(a))]
        if prev:
            for j in range(len(row)):
                k = (j+1) % len(row)
                edge = [prev[j], prev[k], row[k], row[j]]
                g.quad("paint", *(p for p, _ in edge), add(prev[j][1], row[k][1]),
                       tuple(v for _, v in edge))
        prev = row
    g.box("paint", (0, (EAVE+CORNER+CEILING)/2, .095),
          (2*FLAT+.002, EAVE+CORNER-CEILING, AFT-FORE-.218))


def _underbody(g, distant):
    """Dropped metal lockers on either side of the through chassis."""
    # Keep the centre rails continuous beneath the cab. Only step in the
    # floor edges alongside the front axle, where the wheels must steer.
    for mat, y, w, h, length in (("dark", .426, 1.66, .277, 7.886),
                                 (SHADOW, .628, 1.65, .178, 7.844)):
        left, right = AXLES[0] - ARCH, AXLES[0] + ARCH
        for a, b, span in ((-.016 - length/2, left, w), (left, right, 2*FRONT_TUB),
                           (right, -.016 + length/2, w)):
            g.box(mat, (0, y, (a+b)/2), (span, h, b-a))
    for sign in (-1, 1):
        surf = _side(sign)
        normal = (sign, 0, 0)
        left = FORE
        for axle in (*AXLES, None):
            right = AFT if axle is None else axle-ARCH
            entrance = left < JAMB < right and sign == 1
            pocket = entrance and not distant
            sections = ((left,JAMB),(STRIKE,right)) if pocket else ((left,right),)
            for a,b in sections:
                g.box("#ae9a7a", (1.012*sign, .526, (a+b)/2), (.386, .382, b-a))
            if entrance:
                _rect_face(g, "paint", surf, (left, BASE, JAMB, WAIST), 0, normal)
                _rect_face(g, "paint", surf, (JAMB, CASSETTE_TOP if pocket else BASE, STRIKE, FLOOR), 0, normal)
                _rect_face(g, "paint", surf, (STRIKE, BASE, right, WAIST), 0, normal)
                _rect_face(g, PARCHMENT, surf, (left, FLOOR, JAMB, WAIST), -DEPTH, mul(normal,-1))
                _rect_face(g, PARCHMENT, surf, (STRIKE, FLOOR, right, WAIST), -DEPTH, mul(normal,-1))
            else:
                _rect_face(g, "paint", surf, (left, BASE, right, WAIST), 0, normal)
                if not distant:
                    _rect_face(g, PARCHMENT, surf, (left, FLOOR, right, WAIST), -DEPTH, mul(normal,-1))
            for a,b in sections:
                g.box(BROWN, surf((a+b)/2, .415, .004), (.02, .131, b-a))
                if not distant:
                    g.box("metal", surf((a+b)/2, .348, .012), (.022, .021, b-a))
                    g.box(FRAME, surf((a+b)/2, .492, .008), (.02, .022, b-a))
            if axle is None:
                break
            # Open arch and dark return. The horizontal floor stops at the wheel well.
            n = 10 if distant else 24
            wall = FRONT_TUB if axle == AXLES[0] else .814
            inset = wall - HALF
            path = [(axle-ARCH, BASE)]
            path += [(axle-ARCH*cos(i*pi/n), RADIUS+ARCH*sin(i*pi/n)) for i in range(n+1)]
            path.append((axle+ARCH, BASE))
            for (a, y), (b, h) in zip(path, path[1:]):
                p, q = surf(a,y), surf(b,h)
                g.quad("paint", p, q, surf(b,WAIST), surf(a,WAIST), normal)
                g.quad("rubber", p, q, surf(b,h,inset), surf(a,y,inset), (0, a-b, h-y))
                g.quad("dark", surf(a,BASE,inset), surf(b,BASE,inset),
                       surf(b,h,inset), surf(a,y,inset), normal)
            if not distant:
                trim = [(axle-ARCH-.016, BASE)]
                trim += [(axle-(ARCH+.016)*cos(i*pi/n), RADIUS+(ARCH+.016)*sin(i*pi/n))
                         for i in range(n+1)]
                trim.append((axle+ARCH+.016, BASE))
                stripe(g, "rubber", trim, .032, surf, .003, normal, max_step=.2)
                stripe(g, "metal", trim, .015, surf, .008, normal, max_step=.2)
                g.box("rubber", (sign*1.039, .272, axle+.458), (.332, .298, .022))
                g.box("metal", (sign*1.039, .173, axle+.471), (.292, .022, .005))
                # The cap clears the spinning tread. The inner return meets
                # the wheel tub to keep the cab floor continuous behind it.
                g.box(SHADOW, (sign*(wall+1.142)/2, .882, axle), (1.151-wall, .041, .976), .008)
                g.box(TOBACCO,(sign*wall,.795,axle),(.022,.172,.965))
            left = axle+ARCH
    if not distant:
        for axle in AXLES:
            g.cylinder("dark", (-.988,RADIUS,axle), (.988,RADIUS,axle), .067)
        for x in (-.58,.58):
            g.box("rubber", (x,.298,0), (.115,.129,7.728))
        g.cylinder("metal", (-.79,.255,3.368), (-.79,.255,4.047), .044)
        g.cylinder("dark", (-.79,.255,4.047), (-.79,.255,4.05), .037)


# Original horizon graphic. The four lines climb from cab to berth, wrapping
# the tail corners. The entrance panel carries the continuation when shut.
STRIPES = ((.926,.952,BROWN), (.975,1.128,BROWN), (1.14,1.254,RUST),
           (1.264,1.328,AMBER), (1.341,1.375,HONEY))
LIFT = ((FORE,0), (.272,0), (.46,.016), (.598,.047), (1.25,.214),
        (1.398,.242), (1.55,.25), (AFT,.25))


def _horizon(g, surf, normal, start, end, distant):
    path = [(start, .25 if start>=1.55 else 0)]
    path.extend((z,h) for z,h in LIFT if start < z < end)
    path.append((end,.25 if end>=1.55 else 0))
    for lo, hi, mat in STRIPES:
        if distant and hi-lo < .03:
            continue
        for (z,y), (b,h) in zip(path, path[1:]):
            g.quad(mat, surf(z,y+lo,.005), surf(b,h+lo,.005),
                   surf(b,h+hi,.005), surf(z,y+hi,.005), normal)


def _badge(g, surf, normal, distant):
    # Sliced sunset above the ridge, balanced against the two-tone 27 badge.
    def decal(mat, outline, depth=.006):
        # Millimetre offsets merge in the Compatibility depth buffer beyond
        # the transition distance. Widen them only on the far silhouette.
        if distant:
            depth *= 5
        patch(g, mat, outline, surf, depth, normal, max_step=2)

    center, rise, radius = 1.728, 1.883, .30
    arc = [(center + radius*cos(j*pi/18), rise + radius*sin(j*pi/18)) for j in range(19)]
    decal(HONEY, arc)
    for y, h, color in ((1.808,.056,AMBER), (1.761,.033,RUST), (1.732,.016,BROWN)):
        a = sqrt(radius**2 - (rise-y)**2)
        b = sqrt(radius**2 - (rise-y-h)**2)
        decal(color, [(center-a,y),(center+a,y),(center+b,y+h),(center-b,y+h)])
    decal(RUST, [(1.118,1.66),(1.414,1.911),(1.481,1.919),(1.733,1.755),
                 (2.016,1.988),(2.087,1.988),(2.361,1.66)], .009)
    decal(CREAM, [(1.136,1.66),(1.434,1.856),(1.66,1.706),
                  (1.747,1.708),(2.049,1.956),(2.281,1.66)], .011)
    decal(BROWN, [(1.082,1.658),(1.433,1.82),(1.626,1.688),
                  (1.763,1.69),(2.049,1.925),(2.403,1.658)], .013)
    if not distant:
        right = (0, 0, -normal[0])
        _wordmark(g,"SUNTRAIL",surf(1.744,2.295,.009),right,.112,BROWN,1.04)
        for a,b in ((1.221,1.822),(2.227,2.426)):
            _rect_face(g, RUST, surf, (a,2.202,b,2.215), .006, normal)
        _wordmark(g,"27",surf(2.025,2.208,.009),right,.055,RUST,1.09)


def _livery(g, distant):
    for sign in (-1, 1):
        face, normal = _side(sign), (sign,0,0)
        sections = [(FORE,AFT)] if sign < 0 else [(FORE,JAMB),(STRIKE,AFT)]
        for a, b in sections:
            _horizon(g, face, normal, a, b, distant)
            g.box(FRAME, face((a+b)/2,.898,.006), (.018,.024,b-a))
        _badge(g, face, normal, distant)
        for end in (-1, 1):
            # Continue the belt across the radius instead of ending at the seam.
            z, dy = (FORE,0.) if end < 0 else (AFT,.25)
            for low, high, mat in STRIPES:
                n = 3 if distant else 9
                for j in range(n):
                    def p(k, y):
                        a = k*pi/(2*n)
                        return (sign*(FLAT+(CORNER+.006)*cos(a)), y+dy,
                                z + end*(CORNER+.006)*sin(a) + (_rake(y) if end < 0 else 0))
                    g.quad(mat, p(j,low),p(j+1,low),p(j+1,high),p(j,high), (sign,0,end))
    for low, high, mat in STRIPES:
        for face, dy, end in ((_front,0,-1),(_rear,.25,1)):
            _rect_face(g, mat, face, (-FLAT,low+dy,FLAT,high+dy), .005, (0,0,end))


def _ribs(g, sign, holes):
    """Turned horizontal seams stop against each rubber window moulding."""
    surf, normal = _side(sign), (sign,0,0)
    for y in (1.487,1.596,1.718,1.835,1.952,2.069,2.186,2.309,2.429,2.549,2.634):
        start = FORE
        for a, lo, b, hi in [*holes,(AFT,0,AFT,3)]:
            if lo-.007 < y < hi+.007:
                if a>start:
                    g.quad("#bcab91", surf(start,y-.007),surf(a,y-.007),surf(a,y,.004),
                           surf(start,y,.004),normal)
                    g.quad(CREAM, surf(start,y,.004),surf(a,y,.004),surf(a,y+.007),
                           surf(start,y+.007),normal)
                start = b
    g.box("metal", surf(.10, 2.682, .006), (.023,.018,7.45))
    for a, lo, b, hi in holes:
        if (a,lo,b,hi) == PORTAL:
            continue
        z = lerp(a,b,.42 if a==CAB[0] else .54)
        for width, mat, d in ((.035,"dark",.001),(.012,"metal",.004)):
            _rect_face(g, mat, surf, (z-width/2,lo+.033,z+width/2,hi-.033), d, normal)
        if a == CAB[0]:
            _rect_face(g, "rubber", surf, (a+.04,1.713,b-.04,1.745), .006, normal)
        else:
            g.box(FRAME, surf((a+b)/2,hi+.018,.015), (.047,.023,b-a-.036))
            g.box("dark", surf(z+.019,lo+.097,-.015), (.039,.084,.026))


def _license(g, end):
    y = .483 if end < 0 else .79
    z = -4.11 if end < 0 else TAIL+.022
    g.box("dark", (0,y,z), (.362,.18,.029), .012)
    g.box("plate", (0,y,z+end*.017), (.335,.16,.012), .005)
    for label, h, dy, color, aspect in ((SPEC["plate_text"],.074,-.014,"dark",.78),
                                        ("LUMA BAY",.021,.052,RUST,1.14)):
        _lettering(g, label, (0,y+dy,z+end*.024), (end,0,0), (0,1,0), h, color, aspect, .12)
    for sign in (-1,1):
        g.cylinder("metal", (sign*.136,y+.052,z), (sign*.136,y+.052,z+end*.026), .005, 6)


def _bumpers(g, distant):
    for end, z in ((-1,-4.031),(1,4.025)):
        g.box("metal", (0,.454,z), (2.375,.192,.153), 0 if distant else .044)
        g.box("rubber", (0,.448,z+end*.077), (2.224,.063,.029), 0 if distant else .011)
        if distant:
            continue
        g.box("chrome", (0,.529,z+end*.069), (2.281,.019,.018))
        g.box("dark", (0,.562,z-end*.055), (2.298,.036,.103))
        for sign in (-1,1):
            g.box("rubber", (sign*.672,.476,z+end*.069), (.084,.249,.069), .017)
            g.box("dark", (sign*1.156,.448,z-end*.052), (.084,.161,.232), .019)
        _license(g,end)


def _nose(g, distant):
    normal = (0,0,-1)
    if distant:
        _rect_face(g, "metal", _front, (-1.085,.639,1.085,1.099), .032, normal)
        _rect_face(g, "dark", _front, (-.594,.663,.594,1.077), .038, normal)
        for i in range(5):
            y = .668+i*.091
            _rect_face(g, "#c6c6bd", _front, (-.594,y,.594,y+.041), .054, normal)
        for sign in (-1,1):
            g.box("lamp", (sign*.844,.954,-4.03), (.394,.139,.028))
            g.box("amber", (sign*.913,.775,-4.029), (.247,.073,.028))
        return
    _panel(g, _front, normal, (-1.092,.597,1.092,1.146), [
        (None,0,.053,.008), ("rubber",.009,.045,.02), ("metal",.022,.038,.045),
        ("chrome",.033,.026,.046), ("metal",.048,.019,.028)], "dark")
    _panel(g, _front, normal, (-.627,.618,.627,1.126), [
        (None,0,.033,.039), ("metal",.014,.028,.065), ("chrome",.021,.019,.072),
        ("metal",.029,.013,.043)], "#1c2123")
    for j in range(8):
        y = .679+j*.054
        g.box("metal", _front(0,y,.057), (1.191,.019,.035))
        g.box("chrome", _front(0,y+.006,.075), (1.189,.006,.003))
    for i in range(-4,5):
        g.box("metal", _front(i*.125,.867,.054), (.012,.435,.017))
    g.box(BROWN, _front(0,.881,.085), (.293,.088,.022), .007)
    _wordmark(g,"MESA",_front(0,.881,.097),(-1,0,0),.054,CREAM,1.11)
    for sign in (-1,1):
        # Twin sealed beams with a fluted optic in a common recessed bucket.
        for x in (.732,.938):
            x *= sign
            _panel(g, _front, normal, (x-.101,.832,x+.101,1.025), [
                (None,0,.018,.03), ("metal",.006,.015,.055), ("chrome",.014,.012,.062),
                ("rubber",.021,.01,.055), ("chrome",.026,.009,.061)], "lamp", n=2)
            for i in range(-2,3):
                u = x+i*.026
                _rect_face(g, "#c4d2cc", _front,(u-.002,.87,u+.002,.992),.062,normal)
        x = sign*.836
        _panel(g, _front, normal, (x-.196,.674,x+.196,.804), [
            (None,0,.021,.033), ("metal",.011,.016,.047), ("chrome",.018,.011,.061)],
            "amber", n=2)
        for i in range(3):
            y = .707+i*.032
            _rect_face(g, "#cd6b22", _front, (x-.164,y,x+.164,y+.006), .063, normal)
        g.box("reverse_lens", _front(x-sign*.124,.74,.064), (.105,.094,.009))
        # Parked wiper arms and pivots, one per half of the split windscreen.
        pivot = _front(sign*.89,1.322,.039)
        g.cylinder("metal", _front(sign*.89,1.322), pivot,.023,10)
        _pipe(g,"dark",[pivot,_front(sign*.746,1.456,.061),_front(sign*.514,1.559,.064)],.011)
        _pipe(g,"rubber",[_front(sign*.146,1.488,.045),_front(sign*.525,1.55,.056),
                           _front(sign*.896,1.633,.045)],.014)
        g.box("metal", _front(sign*.902,1.184,.011), (.138,.022,.015))
    # Sun visor is a return on the header. Five clearance lights sit above it.
    g.box("paint", _front(0,2.574,.052), (2.231,.059,.139), .026)
    g.box(BROWN, _front(0,2.553,.061), (2.221,.015,.119))


def _tail(g, distant):
    for sign in (-1,1):
        x = sign*.821
        g.box("dark", (x,.867,TAIL+.021), (.296,.268,.043), 0 if distant else .016)
        if not distant:
            g.box("metal", (x,.867,TAIL+.041), (.271,.253,.022), .010)
        for j, lens in enumerate(("brake","amber","reverse_lens")):
            g.box(lens,(x+sign*(.086-j*.086),.865,TAIL+.063),(.079,.207,.038),
                  0 if distant else .017)
    if not distant:
        _wordmark(g,"MESA",_rear(-.26,1.300,.009),(1,0,0),.103,CREAM,1.24)
        _wordmark(g,"SUNTRAIL",_rear(-.245,2.505,.006),(1,0,0),.132,BROWN,1.19)
        g.box("metal", (0,.912,TAIL+.036), (.346,.038,.093),.009)
        for x in (-1.054,1.054):
            g.box(FRAME, (x,1.626,TAIL+.008), (.018,2.09,.016))
    # Right of the rear escape window. The grab rails hook over the roof lip.
    for x in (.66,1.003):
        path = [(x,.611,4.116),(x,2.854,4.116),(x,2.94,4.074),(x,2.989,3.998),
                (x,3.002,3.872),(x,2.969,3.763),(x,2.826,3.711)]
        if distant:
            g.box("metal",(x,1.852,4.112),(.036,2.37,.036))
        else:
            _pipe(g, "metal", path,.016)
            for y in (1.084,1.764,2.556):
                g.cylinder("metal",(x,y,TAIL),(x,y,4.118),.013,8)
                g.cylinder("metal",(x,y,TAIL),(x,y,TAIL+.016),.036,8)
    for y in (.644,1.07,1.348,1.626,1.904,2.182,2.46,2.738):
        g.box(FRAME,(.831,y,4.116),(.357,.033,.053))


def _roof_equipment(g, distant):
    # Low-profile air conditioner. Louvres face the tail and both sides.
    g.box("dark", (0,2.875,.25), (.829,.094,1.079))
    g.box("#d8cdb2", (0,3.012,.25), (.866,.276,1.133), 0 if distant else .092)
    for z in (-2.184,2.809):
        g.box("dark", (0,2.861,z), (.624,.057,.509))
        g.box(CREAM, (0,2.929,z), (.592,.092,.48), 0 if distant else .043)
    if distant:
        return
    for z in (-2.184,2.809):
        g.cylinder("metal",(-.206,2.886,z-.233),(.206,2.886,z-.233),.015,8)
    for j in range(5):
        g.box("dark",(0,2.951+.032*j,.817),(.639,.019,.016))
    for sign in (-1,1):
        for j in range(10):
            g.box("dark",(sign*.433,3.015,.104+j*.055),(.018,.119,.028))
        # Roof rack, fastened to steel spreader plates.
        x = sign*.956
        for z in (1.977,2.587,3.314):
            g.box(FRAME, (x,2.843,z), (.088,.017,.103))
            g.cylinder("metal", (x,2.843,z), (x,2.974,z), .014,8)
        _pipe(g, "metal",[(x,2.838,1.794),(x,2.931,1.831),(x,2.981,1.899),
                          (x,2.981,3.375),(x,2.956,3.439),(x,2.838,3.481)],.017)
        for z in (-3.309, -2.803, -1.35, 1.27):
            g.box(FRAME, (sign*.524,2.842,z), (1.03,.012,.017))
    for z in (2.062,3.254):
        g.beam("metal",(-.96,2.972,z),(.96,2.972,z),.015)
    g.cylinder(FRAME,(-.635,2.828,-.926),(-.635,2.962,-.926),.057)
    g.cylinder("dark",(-.635,2.962,-.926),(-.635,2.985,-.926),.092)


def _mirrors(g, distant):
    for sign in (-1,1):
        x, z = sign*1.429, -3.684
        g.box("metal",(x,1.734,z),(.191,.442,.084),0 if distant else .032)
        if distant:
            g.box("dark",(sign*1.311,1.523,z),(.256,.037,.039))
            continue
        g.box("rubber",(x,1.734,z+.039),(.181,.419,.03),.013)
        for y,h in ((1.794,.263),(1.591,.108)):
            g.box("chrome",(x,y,z+.055),(.154,h,.01))
        for y,h in ((1.316,1.51),(2.112,1.96)):
            plate = _side(sign)(-3.80,y,.024)
            g.box("metal",plate,(.052,.103,.071),.009)
            _pipe(g,"metal",[plate,(sign*1.353,y,z+.009),(x,h,z)],.013)
            g.cylinder("dark",(x,h-.019,z),(x,h+.019,z),.027,8)
        _pipe(g,"metal",[(x,1.517,z),(sign*1.357,1.373,z+.154),
                          (sign*1.209,1.369,z+.318)],.011)


def _locker(g, sign, z, y, w, h, vent=False):
    a,b = z-w/2,z+w/2
    surf, normal = _side(sign), (sign,0,0)
    _panel(g, surf, normal,(a,y-h/2,b,y+h/2), [
        (None,0,.043,.005),("rubber",.009,.033,.011),(FRAME,.021,.022,.021),
        (BROWN,.026,.017,.015),("paint",.036,.013,.022)], "#cbbb9f" if vent else "#d2c2a3",n=2)
    if vent:
        for i in range(-2,3):
            sy = y + .031*i
            g.box("dark",surf(z,sy,.022),(.006,.016,w-.121))
            g.box(FRAME,surf(z,sy+.011,.028),(.011,.013,w-.115))
    else:
        for pos in (a+.105,b-.105):
            g.box("metal",surf(pos,y+h/2-.012,.028),(.017,.039,.096))
            g.cylinder("metal",surf(pos,y-h/2+.065,.023),surf(pos,y-h/2+.065,.034),.021,8)
            g.box("dark",surf(pos,y-h/2+.065,.036),(.005,.007,.025))


def _patina(g,sign):
    """Salt streaks at the channel fixings, nicks along the utility skirting."""
    face, normal = _side(sign), (sign,0,0)
    def chip(z,y,w,h,depth,tint):
        outline = [(z,y),(z+w*.31,y+h*.54),(z+w*.36,y+h*.18),(z+w,y+h*.37),
                   (z+w*.58,y-h*.33),(z+w*.27,y-h*.22),(z+w*.19,y-h*.6)]
        patch(g,tint,outline,face,depth,normal,max_step=.24)

    for i,z in enumerate((-3.736,-3.681,-3.218,-1.944,.958,1.623,2.724,3.756)):
        if sign>0 and i==3:
            continue
        h = (.079, .148, .051, .14, .114, .066, .137, .111)[i]
        # A discoloured trail under a rubbed screw, with a much shorter rust core.
        for w,drop,tint,depth in ((.021,h,"#c7af88",.003),(.009,h*.48,"#ab8461",.005)):
            patch(g,tint,[(z-w,.887),(z+w,.887),(z+w*.36,.866),
                          (z-w*.13,.887-drop),(z-w*.37,.852)],face,depth,normal,max_step=.22)
        g.cylinder("metal",face(z,.898,.012),face(z,.898,.021),.007,6)
    for i,z in enumerate((-3.704,-3.104,-1.947,-.663,.326, .522,1.524,2.727,3.51)):
        dz = sign*(.051+.068*(i%3))
        y = .37+.08*(i%2)
        chip(z,y,dz,.026,.017,"#b09a7d")
        chip(z,y+.003,dz*.64,.013,.018,"#8e5b3c")
    for z,lo in ((-3.18,.552),(1.618,.735),(2.776,.674),(3.729,.513)):
        chip(z,lo,sign*.074,.017,.013,"#b8a689")
        chip(z+.003,lo+.002,sign*.034,.012,.014,"#9f704d")
    for axle in AXLES:
        for dz in (-.489,.489):
            g.cylinder("metal",face(axle+dz,.529,.005),face(axle+dz,.529,.017),.009,6)


def _hardware(g):
    for end, face, mat in ((-1,_front,"amber"), (1,_rear,"brake")):
        for x in (-.936,-.178,0,.178,.936):
            g.box("rubber",face(x,2.641,.01),(.102,.058,.039))
            g.box(mat,face(x,2.641,.033),(.086,.045,.042),.012)
    for sign in (-1,1):
        face, normal = _side(sign), (sign,0,0)
        _patina(g,sign)
        for z, lens in ((-3.69,"amber"),(3.629,"brake")):
            for y in (.607,2.577):
                g.box("metal",face(z,y,.013),(.027,.059,.127))
                g.box(lens,face(z,y,.028),(.028,.045,.109),.011)
        for z in (-3.17,-1.978,1.594,2.788):
            g.box(FRAME, face(z,.682,.004),(.012,.386,.011))
        _locker(g, sign, 3.188, .686, .733,.324)
        _locker(g, sign,.222,.685,1.421,.327)
        _locker(g, sign,1.295,.682,.507,.315,True)
        # Thin, broken scuffs on the paint and a bolted patch on the skirt.
        for z,y,l in ((-.36,.944,.131),(.08,1.087,.105),(2.877,1.288,.216),(3.139,1.286,.066),
                      (-2.81,1.21,.098),(-2.693,1.206,.124),(2.866,.398,.207)):
            patch(g,"#d4ba91",[(z,y),(z+l*.68,y+.009),(z+l,y+.013),(z+l*.58,y-.005)],
                  face,.009,normal,max_step=.24)
        if sign < 0:
            _locker(g,sign,-1.246,.683,1.066,.323,True)
            g.cylinder("rubber",face(-.475,1.038),face(-.475,1.038,.017),.076,20)
            g.cylinder("metal",face(-.475,1.038,.016),face(-.475,1.038,.027),.061,20)
            g.box("dark",face(-.475,1.038,.03),(.012,.015,.083))
        z = -3.392 if sign>0 else 3.12
        g.box("#87614b", face(z,.419,.017), (.008,.099,.272))
        g.box("#bda88b", face(z,.423,.022), (.009,.089,.256))
        for dz in (-.109,.109):
            for y in (.396,.45):
                g.cylinder("metal",face(z+dz,y,.026),face(z+dz,y,.032),.007,6)


def _entrance(g, distant):
    # Rolled awning and folding channel arms, fully clear of the door swing.
    g.cylinder(CREAM, (1.284,2.741,-1.991),(1.284,2.741,3.774),.071, 8 if distant else 16)
    for z in (-1.958,3.741):
        g.box("metal", (1.255,1.713,z), (.051,2.059,.063))
        if not distant:
            g.box(PARCHMENT, (1.286,1.707,z), (.036,1.988,.041))
            for y in (.724,2.504):
                g.box(FRAME, (1.249,y,z),(.104,.143,.098),.009)
            g.cylinder(TOBACCO,(1.284,2.741,z-.045),(1.284,2.741,z+.045),.077,12)
    if distant:
        # A recessed vestibule closes the sightline through the empty LOD
        # even when viewed obliquely from above or along the side.
        face = _side(1)
        depth = -.92
        _rect_face(g, SHADOW, face, PORTAL, depth, (1,0,0))
        for z,sign in ((JAMB,1),(STRIKE,-1)):
            g.quad(BROWN,face(z,FLOOR),face(z,HEADER),face(z,HEADER,depth),
                   face(z,FLOOR,depth),(0,0,sign))
            u = ENTRY + sign*.466
            g.cylinder("dark",(HALF-.02,.615,u),(HALF+.791,.069,u),.028,4)
        for y,sign in ((FLOOR,1),(HEADER,-1)):
            g.quad(TOBACCO,face(JAMB,y),face(STRIKE,y),face(STRIKE,y,depth),
                   face(JAMB,y,depth),(0,sign,0))
    if not distant:
        g.cylinder(BROWN,(1.328,2.689,-1.925),(1.328,2.689,3.703),.017,8)
        for z,sign in ((JAMB,1),(STRIKE,-1)):
            g.box("metal",(1.172,1.689,z),(.122,1.974,.049))
            g.box("rubber",(1.183,1.686,z+.021*sign),(.083,1.92,.025))
        g.box("metal",(1.172,HEADER,ENTRY),(.122,.042,1.13))
        g.box("dark",(1.172,HEADER-.022,ENTRY),(.087,.012,1.04))
        g.box("metal",(1.165,FLOOR-.019,ENTRY),(.141,.048,1.09))
        g.box("rubber",(1.166,FLOOR+.005,ENTRY),(.093,.011,.993))
        for y in (1.034,1.739,2.404):
            g.cylinder("metal", (HINGE[0],y-.084,JAMB), (HINGE[0],y+.084,JAMB),.017,10)
            g.box(FRAME,(1.22,y,JAMB-.048),(.022,.103,.072))
        _pipe(g,"metal",[(1.205,1.141,-.61),(1.31,1.212,-.61),
                         (1.31,2.063,-.61),(1.205,2.134,-.61)],.018)
        g.cylinder("rubber",(1.31,1.333,-.61),(1.31,1.953,-.61),.023)
        g.box(FRAME, (1.23,2.458,-.434), (.092,.144,.264),.029)
        _step_bay(g)
    else:
        # The single-mesh distance proxy represents the parked coach.
        for x,y,z in TREADS:
            g.box("metal",(x,y-.025,z),(STEP,.046,.999))


def _step_bay(g):
    """Open-bottomed steel pocket between the locker ends, below the sill."""
    g.box("dark",(.838,(BASE+CASSETTE_TOP)/2,ENTRY),(.017,CASSETTE_TOP-BASE,STRIKE-JAMB))
    soffit = FLOOR-.01
    g.box(SHADOW,(1.017,(soffit+CASSETTE_TOP)/2,ENTRY),(.382,soffit-CASSETTE_TOP,STRIKE-JAMB))
    for side in (-1,1):
        z = ENTRY + side*.513
        # Rollers on the carriage run between the two guide lips.
        for y in (.650,.610):
            g.box("metal",(1.021,y,z),(.36,.008,.024))
        g.box("metal",(HALF,(BASE+CASSETTE_TOP)/2,ENTRY+side*.554),
              (.028,CASSETTE_TOP-BASE,.018))


def _carriage(g):
    for side in (-1,1):
        z = ENTRY + side*.513
        g.box("dark",(1.139,.63,z),(.29,.029,.019))
        for x in (1.026,1.117):
            g.cylinder("metal",(x,.63,z-.010),(x,.63,z+.010),.016,10)
    g.box("metal",(1.046,.634,ENTRY),(.035,.014,1.017))


def _tread(g,center):
    x,y,z = center
    g.box("metal",(x,y-.025,z),(STEP,.046,.999))
    g.box("rubber",(x,y-.003,z),(STEP-.037,.012,.935))
    g.box(HONEY,(x+.125,y-.012,z),(.016,.017,.973))
    for j in range(-3,4):
        g.box("#484849",(x+j*.029,y+.005,z),(.008,.006,.916))
    if center == TREADS[-1]:
        for side in (-1,1):
            g.box("dark",add(FOOT_PIVOT,(0,.014,side*.435)),(.031,.033,.029))


def _links(g,upper,lower):
    # One fore/aft pair of links shares a Z axis. The bearings reach the
    # tread edges, while the connecting rods swing clear of the nosings.
    for sign in (-1,1):
        offset = (0.,0.,sign*.534)
        g.beam("dark",add(upper,offset),add(lower,offset),.008)
        for pin in (upper,lower):
            seat = .510 if pin[1] > TREADS[0][1] else .495
            g.cylinder("metal",add(pin,(0,0,sign*seat)),add(pin,(0,0,sign*.54)),.014,10)
            g.cylinder("chrome",add(pin,(0,0,sign*.54)),add(pin,(0,0,sign*.543)),.008,6)


FOOT_PIVOT = add(TREADS[-1],(-.084,-.068,0.))
FOOT_ARM = (.104,-.088,0.)


def _feet(g):
    for side in (-1,1):
        p = add(FOOT_PIVOT,(0,0,side*.435))
        q = add(p,FOOT_ARM)
        g.beam("dark",p,q,.012)
        g.cylinder("metal",add(p,(0,0,-.018)),add(p,(0,0,.018)),.014,10)
        g.cylinder("rubber",add(q,(0,0,-.031)),add(q,(0,0,.031)),.018,12)
        g.cylinder("metal",add(q,(0,0,-.032)),add(q,(0,0,.032)),.008,8)


def _door_panel(g, distant=False):
    surf = _door
    normal = sub(_door(0,0,1),_door(0,0,0))
    outer = (JAMB+.021, FLOOR+.016, STRIKE-.021, HEADER-.019)
    _wall(g, surf, normal, outer, [DOOR_GLASS], distant, .061)
    _horizon(g, surf, normal, JAMB+.021, STRIKE-.021, distant)
    if distant:
        return
    a,b,c,d = outer
    for depth, mat, face in ((.004,"metal",normal),(-.065,FRAME,mul(normal,-1))):
        _panel(g, surf, face, outer, [(None,0,0,depth),(mat,.029,0,depth)], n=1)
    for a0,b0,a1,b1,side in ((a,b,c,b,(0,-1,0)),(c,b,c,d,sub(surf(1,0),surf(0,0))),
                              (c,d,a,d,(0,1,0)),(a,d,a,b,sub(surf(0,0),surf(1,0)))):
        g.quad("rubber", surf(a0,b0,.004),surf(a0,b0,-.065),surf(a1,b1,-.065),surf(a1,b1,.004),side)
    for sign, depth in ((1,.009),(-1,-.069)):
        side = mul(normal,sign)
        _panel(g, surf, side, (-.933,1.444,-.768,1.678), [
            (None,0,.022,depth), ("metal",.012,.018,depth+.019*sign),
            ("rubber",.027,.013,depth+.012*sign)],"dark")
        g.cylinder("metal",surf(-.844,1.615,depth),surf(-.844,1.615,depth+.033*sign),.02,10)
        _pipe(g, "metal",[surf(-.877,1.553,depth),surf(-.877,1.553,depth+.06*sign),
                          surf(-.811,1.553,depth+.06*sign),surf(-.811,1.553,depth)],.011)
    _panel(g,surf,mul(normal,-1),(-1.688,.87,-.793,1.31),[
        (None,0,.018,-.064),(TOBACCO,.021,.013,-.086),
        (BIRCH,.034,.013,-.071)],"#c5a174")
    for j in range(7):
        y = 1.244-.05*j
        _rect_face(g,"#76503a",surf,(-1.611,y,-.87,y+.019),-.073,mul(normal,-1))
    _pipe(g, "metal",[surf(-1.565,1.476,-.063),surf(-1.565,1.476,-.136),
                      surf(-1.081,1.476,-.136),surf(-1.081,1.476,-.063)],.014)
    g.beam(TOBACCO,surf(-1.526,1.476,-.136),surf(-1.126,1.476,-.136),.021)
    _wordmark(g,"MESA",surf(ENTRY,2.535,-.063),sub(surf(1,0),surf(0,0)),.049,BROWN,1.22)


def coach(g, distant=False):
    _underbody(g, distant)
    _roof(g, distant)
    for sign, holes in ((-1,[CAB,DINING,BUNK]),(1,[CAB,PORTAL,GALLEY,BUNK])):
        _wall(g,_side(sign),(sign,0,0),(FORE,WAIST,AFT,EAVE),holes,distant)
        if not distant:
            _ribs(g,sign,holes)
    ends = (-FLAT,BASE,FLAT,EAVE)
    _wall(g,_front,(0,0,-1),ends,SCREENS,distant)
    _wall(g,_rear,(0,0,1),ends,[REAR_GLASS],distant)
    _livery(g,distant)
    _bumpers(g,distant)
    _nose(g,distant)
    _tail(g,distant)
    _mirrors(g,distant)
    _roof_equipment(g,distant)
    _entrance(g,distant)
    if distant:
        _door_panel(g,True)


def detail(g):
    _hardware(g)


def _floor(g):
    # Sheet vinyl printed as staggered planks. Cut around all four wheel tubs.
    colors = ("#987057","#a57854","#ab7c59","#b18462","#a57755")
    for i in range(-7,7):
        a,b = i*.161,(i+1)*.161
        spans = [(-3.90, 3.876)]
        for axle, wall in zip(AXLES, (FRONT_TUB, .814)):
            if abs((a+b)/2) > wall:
                start, end = spans.pop()
                spans.extend(((start, axle-.487), (axle+.487, end)))
        for start,end in spans:
            left = start
            for j in range(7):
                right = min(end,start+1.414*(j+.53+.14*((3*i)%4)))
                g.box(colors[(j+3*i)%5], ((a+b)/2,.713,(left+right)/2),
                      (b-a-.002,.014,right-left-.003))
                if right>=end:
                    break
                left = right
    # Faded woven runner with selvedges and repeated lozenges at the ends.
    g.box("#783f36",(0,.724,.162),(.632,.009,3.913))
    for sign in (-1,1):
        for x,w,mat in ((.289,.014,HONEY),(.259,.023,TEAL),(.235,.009,PARCHMENT)):
            g.box(mat,(x*sign,.729,.162),(w,.002,3.89))
        for dz,mat in ((1.912,HONEY),(1.877,PARCHMENT),(1.681,HONEY)):
            g.box(mat,(0,.729,.162+sign*dz),(.611,.002,.013))
        for i in range(-2,3):
            x,z = i*.097,.162+sign*1.777
            for w,h,mat,y in ((.041,.076,HONEY,.730),(.025,.056,TEAL,.731)):
                g.quad(mat,(x-w,y,z),(x,y,z+h),(x+w,y,z),(x,y,z-h),(0,1,0))
    g.box("rubber",(.831,.725,ENTRY),(.551,.013,.841))
    for i in range(-3,4):
        g.box("#55423a",(.831+.062*i,.732,ENTRY),(.034,.003,.774))
    # Keep the lining and its fillets on the same light layer as the lamps.
    g.box(PARCHMENT, (0, CEILING-.003, .095), (2.28, .012, 7.61))
    for sign in (-1, 1):
        g.box(BIRCH, (1.117*sign, EAVE+.010, .095), (.066, .081, 7.61))
    for z in (-3.619,3.844):
        g.box(TOBACCO,(0,2.677,z),(2.246,.112,.077),.013)
    for z in (-2.03,-.39,.94,2.45):
        g.box(BIRCH,(0,2.722,z),(2.236,.015,.045))
    for (x,_,z),_,_ in CEILING_LIGHTS:
        g.box(TOBACCO,(x,2.703,z),(.331,.048,.214),.022)
        g.box(FRAME,(x,2.676,z),(.283,.021,.185))
        g.box("bulb",(x,2.653,z),(.255,.043,.151),.019)
        for side in (-1,1):
            g.box("#eee0b9",(side*.074,2.637,z),(.009,.015,.147))
    for z in (-2.184,2.809):
        g.box(BIRCH,(0,2.713,z),(.598,.043,.48))
        g.box("rubber",(0,2.695,z),(.546,.022,.423))
        g.box("#b2b6ab",(0,2.684,z),(.506,.012,.391))
        for i in range(-4,5):
            g.box(PARCHMENT,(i*.05,2.676,z),(.025,.014,.394))
    g.box("#c6ae89",(0,2.708,.219),(.644,.043,.636))
    for sign in (-1,1):
        for i in range(6):
            g.box(SHADOW,(sign*(.103+i*.033),2.686,.219),(.014,.008,.481))


def _drape(g, sign, window, spread=.32):
    """Pleated curtains, scalloped hems and tiebacks seen from both sides."""
    a,low,b,high = window
    rear = window==REAR_GLASS
    face = _rear if rear else _side(sign)
    surf = (lambda u,y,d: face(u,y,-DEPTH-d))
    normal = (0,0,-1) if rear else (-sign,0,0)
    g.cylinder("metal",surf(a-.03,high+.028,.056),surf(b+.03,high+.028,.056),.012,8)
    for side in (-1,1):
        edge = a if side<0 else b
        width = spread*(.87 if side<0 else 1.08)
        last = None
        # The folds narrow near the tieback and open again below it.
        for t, scale, d in ((0,1.,.049),(.4,.68,.074),(.6,.44,.066),
                            (.668,.40,.067),(.90,.73,.079),(1,.81,.083)):
            row = []
            for j in range(17):
                u = j/16
                wave = cos(u*4*tau)
                z = edge-side*(u*width*scale-.065)
                y = lerp(high+.021, low-.021+.011*wave+.013*u,t)
                row.append(surf(z,y,d+.021*wave*scale+.019*sin(u*pi)))
            if last:
                mat = TEAL if t==.668 else "linen"
                for j in range(len(row)-1):
                    quad = last[j],row[j],row[j+1],last[j+1]
                    for signum in (-1,1):
                        g.quad(mat,*quad,mul(normal,signum))
            last = row
        for i in range(4):
            u = edge-side*((i+.5)*width/4-.065)
            g.beam(FRAME,surf(u,high+.04,.047),surf(u,high,.047),.006)


def _cupboard(g, inner, start, end, lower, upper, count, pull_y=None):
    """Oak stiles and recessed faces. Inner is the signed aisle-side edge."""
    s = 1 if inner>0 else -1
    w = (end-start)/count
    center = (start+end)/2
    y = (lower+upper)/2
    h = upper-lower
    deep = 1.135-abs(inner)
    g.box(TOBACCO,(inner+s*(deep+.032)/2,y,center),
          (deep-.032,h,end-start))
    g.box("oak",(inner+s*deep/2,lower+.015,center),(deep,.031,end-start+.008))
    g.box(BROWN,(inner,lower+.006,center),(.027,.039,end-start+.005))
    for i in range(count):
        z = start+(i+.5)*w
        face = lambda u,v,d: (inner-s*d,v,u)
        _panel(g,face,(-s,0,0),(z-w/2+.011,lower+.029,z+w/2-.011,upper-.013),[
            (None,0,.013,-.034), ("oak",.006,.009,-.007),("oak",.014,.005,.001),
            ("oak",.044,.004,.001), (TOBACCO,.051,.003,-.012),
            (BIRCH,.054,.003,-.013)],"oak",n=1)
        py = lower+.091 if pull_y is None else pull_y
        _pipe(g,FRAME,[face(z-.052,py,-.012),face(z-.052,py,.024),
                       face(z+.052,py,.024), face(z+.052,py,-.012)],.006)
        for hinge in (-1,1):
            g.box(FRAME,face(z+hinge*(w/2-.067),upper-.021,.001),(.011,.026,.061))


def _cushion(g, mat, center, size, rake=0):
    """A stuffed pad with piped, compressed edges and a shallow crown."""
    x,y,z = center
    w,h,d = size
    r = min(.078, .38*d, .32*w)
    last = None
    for t, inset in ((-.50,.024),(-.32,.006),(-.066,0),(.04,0),(.32,.008),(.5,.028)):
        c = z+t*rake
        bounds = (x-w/2,c-d/2,x+w/2,c+d/2)
        row = [(u, y+t*h, v) for u, v in _rect(bounds,inset,r,3)]
        if last:
            for i, p in enumerate(last):
                j = (i+1)%len(row)
                out = (p[0]-x,0,p[2]-c)
                g.quad(BROWN if t==.04 and not rake else mat,p,last[j],row[j],row[i],out)
        else:
            _face(g,mat,row,(0,-1,0))
        last = row
    _face(g,mat,last,(0,1,0))


def _seats(g):
    for sign in (-1,1):
        x,z = sign*.76,-2.76
        # The tub supports the outer part of the swivel base.
        g.box(SHADOW,(sign*(FRONT_TUB+.55)/2,.809,z),(FRONT_TUB-.55,.174,.465),.011)
        g.box("metal",(x,.907,z),(.411,.033,.441))
        g.cylinder("dark",(x,.907,z),(x,1.065,z),.155,12)
        _cushion(g,TOBACCO,(x,1.114,z),(.525,.147,.549))
        _cushion(g,"plaid",(x,1.174,z-.041),(.408,.063,.409))
        _cushion(g,TOBACCO,(x,1.499,z+.202),(.529,.684,.171),.113)
        _cushion(g,"plaid",(x,1.518,z+.121),(.387,.572,.098),.113)
        for side in (-1,1):
            u = x+side*.263
            g.cylinder("metal",(x+side*.075,1.793,z+.264),(x+side*.075,1.91,z+.264),.012,8)
            g.beam("metal",(u,1.253,z+.176),(u,1.391,z+.089),.019)
            g.box(TOBACCO,(u,1.401,z-.047),(.068,.063,.397),.024)
            g.box("#aa7653",(u,1.42,z-.044),(.063,.031,.316),.015)
        _cushion(g,TOBACCO,(x,1.954,z+.262),(.376,.171,.159),.023)
        _cushion(g,"plaid",(x,1.954,z+.205),(.291,.134,.078),.023)
        # Rear pocket and belt release.
        g.box("#925f3f",(x,1.427,z+.282),(.352,.273,.026),.011)
        g.box(BROWN,(x,1.556,z+.299),(.335,.022,.025))
        g.box("dark",(x-sign*.241,1.214,z+.108),(.054,.102,.049))
        g.box("#bc4233",(x-sign*.241,1.269,z+.108),(.042,.011,.035))


def _dashboard(g):
    # Padded brow, walnut fascia and a period four-dial instrument panel.
    g.box("#5d4533",(0,1.193,-3.734),(2.183,.299,.383),.043)
    g.box("oak",(0,1.209,-3.543),(2.115,.206,.029))
    g.box(SHADOW,(0,1.353,-3.707),(2.202,.136,.477),.048)
    g.box("#795035",(-.728,1.444,-3.626),(.692,.265,.279),.049)
    g.box("leather",(-.728,1.435,-3.486),(.657,.203,.033),.012)
    for x,r,angle in ((-.98,.043,2.72),(-.838,.077,3.02),(-.634,.077,1.34),(-.485,.043,.61)):
        y = 1.438
        g.cylinder("metal",(x,y,-3.479),(x,y,-3.46),r+.005,20)
        g.cylinder("dark",(x,y,-3.46),(x,y,-3.456),r,20)
        def at(a,d):
            return x+cos(a)*d*r, y+sin(a)*d*r, -3.455
        for i in range(11):
            a = 1.23*pi - i*.145*pi
            g.beam(PARCHMENT,at(a,.75),at(a,.89),.0014)
        g.beam(RUST,(x,y,-3.451),at(angle,.68),.0025)
    g.cylinder("leather",(-.76,1.21,-3.629),(-.76,1.533,-3.172),.046,12)
    _steering(g,-.76,1.535,-3.166,.201)
    g.beam("metal",(-.78,1.479,-3.275),(-.985,1.484,-3.228),.007)
    g.cylinder("dark",(-.98,1.484,-3.228),(-1.046,1.484,-3.222),.014,8)
    for x in (-.845,-.671):
        g.beam("metal",(x,1.096,-3.689),(x,.863,-3.497),.011)
        g.box("rubber",(x,.869,-3.494),(.102,.062,.032))
    for x in (-.244,.018,.848):
        g.box("dark",(x,1.35,-3.464),(.206,.076,.027))
        for i in range(-2,3):
            g.box(FRAME,(x,1.35+i*.012,-3.448),(.177,.004,.004))
    g.box("metal",(-.143,1.218,-3.52),(.342,.13,.033))
    g.box("dark",(-.143,1.218,-3.501),(.332,.121,.023))
    g.box("#79a793",(-.143,1.245,-3.488),(.196,.041,.007))
    g.box(BROWN,(-.082,1.245,-3.483),(.003,.038,.006))
    for x in (-.278,-.008):
        g.cylinder(FRAME,(x,1.226,-3.491),(x,1.226,-3.472),.021,12)
    for i in range(6):
        g.box("metal",(-.227+i*.033,1.19,-3.485),(.022,.016,.018))
    g.box(BROWN,(.61,1.191,-3.528),(.633,.173,.027))
    g.box("oak",(.61,1.191,-3.513),(.609,.158,.02))
    g.box("metal",(.61,1.242,-3.497),(.103,.018,.038))
    for sign in (-1,1):
        g.box(TOBACCO,(.683*sign,2.536,-3.642),(.676,.164,.035),.016)
        g.box("metal",(.935*sign,2.614,-3.661),(.087,.043,.062))
        g.box(PARCHMENT,(sign*1.104,1.308,-3.006),(.091,.173,1.22),.021)
        g.box(BROWN,(sign*1.074,1.357,-2.816),(.081,.077,.632),.017)
    g.beam("metal",(0,2.57,-3.667),(0,2.413,-3.536),.014)
    g.box("rubber",(0,2.408,-3.539),(.277,.082,.039),.017)
    g.box("chrome",(0,2.409,-3.519),(.253,.065,.01))
    # Elastic keeps the folded street plan above the passenger.
    g.box("plate",(.739,2.53,-3.62),(.216,.11,.008))
    for j in range(4):
        g.box(TEAL,(.673+.03*j,2.532,-3.615),(.012,.091,.004))
    g.box(SHADOW,(.782,2.535,-3.611),(.024,.158,.015))
    # Low dash cubby and a clipped gear selector to the right of the wheel.
    g.box(SHADOW,(.146,1.189,-3.522),(.199,.127,.046))
    g.box("rubber",(.146,1.207,-3.491),(.162,.069,.021))
    g.box(FRAME,(.146,1.184,-3.476),(.173,.009,.013))
    g.beam("metal",(-.726,1.502,-3.241),(-.49,1.537,-3.267),.009)
    g.cylinder("leather",(-.514,1.534,-3.264),(-.425,1.547,-3.275),.021,12)
    for sign in (-1,1):
        x = sign*.694
        g.box("#433c33",(x,.728,-3.349),(.602,.015,.621),.006)
        for j in range(-4,5):
            g.box("#564f42",(x+j*.054,.737,-3.349),(.026,.006,.541))
        for j in range(4):
            g.box("rubber",(x,1.421,-3.869+j*.019),(.443,.008,.01))
        g.box(FRAME,(sign*1.124,.964,-3.374),(.032,.221,.348))
        for j in range(-3,4):
            g.box("dark",(sign*1.106,.958+j*.023,-3.374),(.006,.013,.283))
    # Sun medallion tied through the mirror stalk.
    for dx in (-.032,.032):
        g.beam("#815636",(dx,2.414,-3.551),(.012,2.195,-3.544),.0025)
    g.cylinder(BROWN,(.012,2.165,-3.549),(.012,2.165,-3.539),.038,20)
    g.cylinder(HONEY,(.012,2.165,-3.551),(.012,2.165,-3.537),.028,20)
    for j in range(3):
        g.box(RUST,(.012,2.149+j*.009,-3.535),(.047,.004,.005))


def _cash_box(g):
    # Flush on the aisle side, under the front cushion. The shallow tray
    # really is empty, with a folded rim and a separate front-opening lid.
    z = LID[2]
    for y in (.774,1.005):
        g.box("metal",(-.651,y,z),(.39,.021,.469))
    for sign in (-1,1):
        g.box("metal",(-.651,.89,z+.227*sign),(.391,.227,.017))
        g.box("rubber",(-.456,.887,z+.211*sign),(.013,.211,.017))
    g.box("dark",(-.836,.89,z),(.024,.218,.441))
    g.box("#737866",(-.653,.789,z),(.341,.009,.42))
    for dz in (-.18,.18):
        g.box("dark",(-.76,.75,z+dz),(.429,.034,.029))
        g.cylinder("metal",(-.441,1.008,z+dz-.038),(-.441,1.008,z+dz+.038),.011,10)


def _cash_lid(g):
    z = LID[2]
    g.box("metal",(-.452,.891,z),(.022,.221,.455),.009)
    g.box("#414f4b",(-.441,.893,z),(.012,.198,.427),.005)
    g.box("#697970",(-.433,.893,z),(.011,.183,.411),.005)
    for dz in (-.145,.145):
        g.box(FRAME,(-.425,.893,z+dz),(.011,.135,.016))
        g.box("metal",(-.433,.993,z+dz),(.017,.041,.045))
    g.cylinder("chrome",(-.431,.926,z),(-.419,.926,z),.023,12)
    g.box("dark",(-.417,.926,z),(.005,.022,.005))
    for dz in (-.065,.065):
        g.box("chrome",(-.423,.848,z+dz),(.022,.041,.025))
    _pipe(g, "metal",[(-.422,.852,z-.064),(-.395,.852,z-.064),
                      (-.395,.852,z+.064),(-.422,.852,z+.064)],.008)


def _listing(g):
    """A two-colour local listing, including its little view of Casa de la Garza."""
    a = -.149
    right, up = (sin(a),0,-cos(a)),(-cos(a),0,-sin(a))
    center = (-.734,1.473,-.751)

    def at(x, y, d=0):
        return add(center, add(add(mul(right,x),mul(up,y)), (0,d,0)))

    def ink(mat,x,y,w,h,d):
        _rect_face(g,mat,at,(x-w/2,y-h/2,x+w/2,y+h/2),d,(0,1,0))

    # Letter-size sales sheet, with another page folded beneath.
    g.box("#c6ae8d",(-.755,1.471,-.759),(.276,.002,.212))
    ink("#fff4d6",0,0,.224,.30,0)
    ink("#a83629",0,.116,.209,.049,.001)
    _lettering(g,"FOR SALE",at(0,.116,.0016),right,up,.029,"#fff8df",.958)
    _lettering(g,"CASA DE LA GARZA",at(0,.074,.001),right,up,.014,BROWN,1.079)
    ink("#81b8bc",0,.009,.203,.091,.001)
    ink("#407268",0,-.015,.203,.043,.0013)
    ink("#f2dba8",-.004,.01,.141,.032,.0015)
    ink("#f9e9c2",-.026,.023,.064,.029,.0017)
    for x,y,w in ((-.026,.04,.078),(.035,.026,.072),(-.065,.027,.039)):
        ink(RUST,x,y,w,.006,.0019)
    for j in range(7):
        ink("#305763",-.061+.018*j,.002,.011,.016,.002)
    ink("#e3bf92",0,-.009,.176,.009,.0023)
    ink("#52abb4",.004,-.024,.119,.018,.0025)
    ink(TEAL,-.04,-.055,.122,.009,.001)
    for i,w in enumerate((.192,.18,.164,.093,.132)):
        ink("#90735e",-.10+w/2,-.073-.012*i,w,.004,.001)
    ink(RUST,.079,-.119,.043,.026,.001)


def _mug(g, x,y,z):
    g.cylinder(TEAL,(x,y+.002,z),(x,y+.107,z),.045,20)
    g.cylinder("#efe5c8",(x,y+.107,z),(x,y+.111,z),.046,20)
    g.cylinder("#482719",(x,y+.111,z),(x,y+.112,z),.040,20)
    _pipe(g,TEAL,[(x,y+.093,z-.037),(x,y+.084,z-.069),(x,y+.047,z-.071),
                  (x,y+.029,z-.044)],.009)
    g.cylinder(HONEY,(x,y+.008,z),(x,y+.017,z),.046,20)


def _dinette(g):
    for sign in (-1,1):
        z = -.70 + sign*.897
        g.box("oak",(-1.102,.892,z),(.053,.348,.613))
        for dz in (-.274,.274):
            g.box("oak",(-.786,.891,z+dz),(.648,.347,.051))
        if sign>0:
            g.box("oak",(-.481,.887,z),(.062,.319,.521))
            g.box(BROWN,(-.446,.908,z),(.018,.196,.413))
            g.box("oak",(-.437,.908,z),(.012,.178,.393))
            g.box(FRAME,(-.424,.949,z),(.023,.026,.101))
        else:
            g.box(TOBACCO,(-.804,.749,z),(.681,.037,.555))
            _cash_box(g)
        g.box("oak",(-.789,1.054,z),(.665,.053,.586))
        g.box("oak",(-.789,1.348,z+.279*sign),(.659,.641,.045),.014)
        _cushion(g,"plaid",(-.789,1.126,z-.042*sign),(.68,.109,.473))
        _cushion(g,"plaid",(-.789,1.418,z+.204*sign),(.679,.485,.126),.034*sign)
        g.box(TOBACCO,(-.791,1.661,z+.254*sign),(.663,.048,.077),.019)
    g.cylinder("metal",(-.79,FLOOR,-.7),(-.79,.746,-.7),.134,16)
    g.cylinder("metal",(-.79,.739,-.7),(-.79,1.451,-.7),.042,14)
    g.box("oak",(-.791,1.442,-.70),(.679,.047,.841),.021)
    g.box(BROWN,(-.791,1.453,-.70),(.681,.013,.842))
    g.box("#e4c793",(-.791,1.463,-.70),(.669,.014,.836),.006)
    _listing(g)
    _mug(g,-.965,1.47,-.921)
    # A home-recorded tape, spools visible through the translucent shell.
    x,z = -.663,-.472
    g.box("dark",(x,1.48,z),(.076,.019,.119),.004)
    g.box("#d8c69a",(x,1.491,z),(.05,.004,.103))
    for d in (-.026,.026):
        g.cylinder("rubber",(x,1.492,z+d),(x,1.494,z+d),.012,10)
        g.cylinder("plate",(x,1.494,z+d),(x,1.495,z+d),.006,8)
    g.box(RUST,(x-.014,1.494,z),(.005,.002,.093))


def _records(g):
    # A cassette deck and a small stash of thrift-store records beside the booth.
    g.box(TOBACCO,(-1.107,1.609,1.052),(.056,1.817,1.071))
    for z in (.551,1.565):
        g.box("oak",(-.854,1.108,z),(.557,.746,.052))
    for y in (.786,1.129,1.468):
        g.box("oak",(-.857,y,1.062),(.579,.035,1.055))
    _cupboard(g,-.582,.563,1.552,.785,1.126,2,.971)
    g.box(SHADOW,(-.836,1.28,1.059),(.179,.304,.981))
    colors = ("#d5a974", "#307271", BROWN, "#b03e28", "plate", "#c47339", "dark")
    for j in range(25):
        z = .624+j*.022
        y = 1.292-.004*(j%3)
        g.box(colors[(j*3)%len(colors)],(-.79,y,z),(.306,.29,.020))
        if j%3:
            g.box("#efc489",(-.635,y+.026,z),(.006,.099,.009))
    g.box("#974731",(-.784,1.274,1.329),(.288,.218,.288))
    g.box("#d9af75",(-.637,1.306,1.329),(.009,.058,.103))
    g.box("dark",(-.641,1.49,.847),(.118,.019,.017))
    # Sleeve, disc and Side B shop stamp. Lettering reads from the aisle.
    x,y,z = -.852,1.692,1.274
    g.box("#c54935",(x,y,z),(.032,.407,.409))
    g.cylinder("rubber",(x+.016,y-.017,z),(x+.019,y-.017,z),.115,32)
    g.cylinder("#e0a045",(x+.019,y-.017,z),(x+.022,y-.017,z),.045,20)
    g.cylinder("dark",(x+.022,y-.017,z),(x+.024,y-.017,z),.006,8)
    for label, h, dy in (("SIDE B",.064,.14),("RECORDS",.032,-.165)):
        _lettering(g,label,(x+.017,y+dy,z),(0,0,-1),(0,1,0),h,"#ffe7a4",1.14,.11)
    x,y,z = -.761,1.606,.812
    g.box("#b29972",(x,y,z),(.219,.238,.419),.022)
    g.box("dark",(x+.108,y,z),(.018,.203,.382))
    for dz in (-.129,.129):
        g.cylinder("metal",(x+.115,y,z+dz),(x+.121,y,z+dz),.057,16)
        g.cylinder("rubber",(x+.121,y,z+dz),(x+.125,y,z+dz),.049,16)
        g.cylinder("carbon",(x+.125,y,z+dz),(x+.128,y,z+dz),.023,12)
    g.box(FRAME,(x+.122,y-.017,z),(.019,.084,.118))
    g.box("leather",(x+.132,y-.018,z),(.009,.05,.097))
    g.box(TEAL,(x+.119,y+.058,z),(.009,.031,.127))
    _pipe(g,"dark",[(x,1.724,z-.13),(x,1.776,z-.13),(x,1.776,z+.13),(x,1.724,z+.13)],.009)
    for j in range(6):
        g.box("brake" if j==0 else "metal",(x+.067,1.728,z-.091+.037*j),(.04,.023,.029))
    # Corkboard with ticket stubs and a small print from a gig in Marea.
    g.box(BROWN,(-1.057,2.079,1.043),(.051,.412,.874))
    g.box("#a97146",(-1.029,2.079,1.043),(.015,.371,.833))
    for dz,dy,w,h,mat in ((.224,.013,.196,.273,TEAL),(-.073,-.026,.218,.15,"plate"),
                           (-.257,.082,.132,.093,HONEY)):
        g.box(mat,(-1.017,2.079+dy,1.043+dz),(.009,h,w))
        g.cylinder("brake",(-1.014,2.068+dy+h/2,1.043+dz),(-1,2.068+dy+h/2,1.043+dz),.009,8)
    _lettering(g,"MAREA",(-1.011,2.154,1.267),(0,0,-1),(0,1,0),.037,PARCHMENT,1.)
    g.cylinder(HONEY,(-1.012,2.055,1.266),(-1.009,2.055,1.266),.061,16)
    for j in range(4):
        g.box(RUST if not j else "#937965",(-1.011,2.078-j*.024,.999),(.005,.008,.113))


def _sink(g):
    # Four pieces of laminate leave the sink open to the drain.
    sx,sz = .812,-.121
    for a,b,c,d in ((.487,-.552,1.14,-.342),(.487,.1,1.14,1.411),
                    (.487,-.342,.631,.1),(.993,-.342,1.14,.1)):
        g.box("#dbbe91",((a+c)/2,1.586,(b+d)/2),(c-a,.048,d-b))
    g.box(BROWN,(.485,1.575,.43),(.019,.024,1.97))
    g.box(BIRCH,(1.107,1.67,.43),(.051,.117,1.97))
    basin = (sx-.214,sz-.253,sx+.214,sz+.253)
    _panel(g,lambda u,v,d:(u,d,v),(0,1,0),basin,[
        (None,0,.063,1.611), ("metal",.009,.057,1.623), ("chrome",.019,.051,1.623),
        ("metal",.047,.042,1.601), ("metal",.069,.048,1.465),
        ("metal",.087,.041,1.451)],"metal",n=5)
    g.cylinder("dark",(sx,1.451,sz),(sx,1.456,sz),.037,16)
    g.cylinder("metal",(sx,1.456,sz),(sx,1.459,sz),.026,12)
    path = [(1.037,1.606,sz),(1.037,1.774,sz)]
    path.extend([(.931+.106*cos(a),1.774+.106*sin(a),sz) for a in [j*pi/12 for j in range(1,13)]])
    _pipe(g,"chrome",path,.013)
    g.cylinder("metal",(.825,1.78,sz),(.825,1.745,sz),.019,10)
    for sign,mat in ((-1,"#3d80a0"),(1,"#c14b37")):
        z = sz+sign*.118
        g.cylinder("metal",(1.041,1.606,z),(1.041,1.668,z),.023)
        g.cylinder(mat,(1.041,1.668,z),(1.041,1.676,z),.018)
        g.beam("metal",(1.041,1.66,z),(1.041,1.662,z+sign*.064),.011)


def _galley(g):
    for z in (-.533,1.39):
        g.box("oak",(.819,1.139,z),(.609,.836,.041))
    _cupboard(g,.534,-.515,1.378,.779,1.411,4,1.322)
    for i in range(3):
        z = -.199+i*.631
        g.box("oak",(.562,1.497,z),(.064,.142,.609),.009)
        g.box(BROWN,(.536,1.494,z),(.013,.083,.544))
        g.box("metal",(.517,1.494,z),(.033,.019,.121))
    # Galley base and stove controls.
    g.box(BROWN,(.816,.757,.431),(.536,.079,1.929))
    _sink(g)
    g.box("metal",(.803,1.621,.774),(.491,.032,.784),.014)
    g.box("dark",(.806,1.642,.774),(.454,.016,.757))
    for z in (.584,.965):
        for y,r,mat in ((1.65,.149,"metal"),(1.663,.117,"rubber"),(1.672,.067,"dark")):
            g.cylinder(mat,(.804,y,z),(.804,y+.014,z),r,16)
        for a in (0,pi/2):
            g.beam("leather",(.804-.153*cos(a),1.686,z-.153*sin(a)),
                   (.804+.153*cos(a),1.686,z+.153*sin(a)),.009)
        g.cylinder(FRAME,(.547,1.613,z),(.547,1.637,z),.029,12)
        g.box("dark",(.547,1.64,z),(.017,.011,.041))
    # Well-used enamel kettle.
    x,z = .817,.966
    g.cylinder("#a04229",(x,1.695,z),(x,1.812,z),.095,24)
    g.ellipsoid("#a04229",(x,1.804,z),(.095,.056,.095))
    g.cylinder("metal",(x,1.846,z),(x,1.861,z),.066,16)
    g.ellipsoid("rubber",(x,1.876,z),(.021,.017,.021),10,5)
    for sign in (-1,1):
        g.beam("metal",(x+sign*.089,1.806,z),(x+sign*.086,1.941,z),.009)
    g.beam("rubber",(x-.091,1.942,z),(x+.091,1.942,z),.016)
    g.cylinder("#a04229",(x,1.742,z-.069),(x,1.847,z-.161),.026)
    g.cylinder("metal",(x,1.847,z-.161),(x,1.857,z-.171),.033)
    _mug(g,.809,1.611,1.266)
    # A tea towel on the end rail faces the entrance.
    _pipe(g,FRAME,[(.648,1.377,-.549),(.648,1.377,-.597),(.99,1.377,-.597),
                   (.99,1.377,-.549)],.009)
    g.box("linen",(.81,1.212,-.598),(.274,.353,.026),.011)
    for y in (1.086,1.112):
        g.box(TEAL,(.81,y,-.612),(.257,.011,.004))


def _fridge(g):
    # Keep both deep carcasses above the rear wheel tubs. Only the narrow
    # aisle-side kickboards descend the last 19 cm to the vinyl floor.
    _cupboard(g,-.553,1.585,2.51,.91,2.692,2,1.61)
    g.box(TOBACCO,(.833,1.797,1.965),(.605,1.779,1.086))
    for sign in (-1,1):
        g.box(BROWN,(sign*.678,.815,2.04),(.24,.19,.936))
    g.box(TOBACCO,(.833,.815,1.502),(.605,.19,.16))
    g.box("dark",(.536,1.619,1.968),(.086,1.629,1.016),.017)
    for y,h in ((1.334,1.008),(2.134,.529)):
        g.box("#d5c7a8",(.504,y,1.968),(.067,h,.964),.018)
        g.box(FRAME,(.461,y,1.565),(.018,h-.133,.038))
        g.box(BROWN,(.448,y,1.565),(.029,h-.26,.036))
    _cupboard(g,.539,1.43,2.506,2.419,2.712,2)
    for i,z in enumerate((1.815,2.109)):
        y = 2.179-.112*i
        g.box("plate",(.465,y,z),(.012,.153,.213))
        g.box("#7395a0",(.457,y+.016,z),(.005,.103,.188))
        g.box(TEAL,(.454,y-.014,z),(.003,.044,.188))
        g.box("#d49c55",(.451,y+.006,z),(.003,.022,.111))
        g.cylinder(RUST if i else "#47846b",(.464,y+.07,z),(.443,y+.07,z),.022,10)


def _berth(g):
    # The front of the bed base straddles the last 16 cm of each wheel tub.
    g.box("oak",(0,.987,3.187),(2.246,.169,1.354))
    g.box("oak",(0,.811,3.187),(1.58,.182,1.354))
    for sign in (-1,1):
        g.box(TOBACCO,(sign*.471,.905,2.5),(.882,.261,.041))
        g.box("oak",(sign*.471,.905,2.478),(.849,.23,.017))
        g.box(FRAME,(sign*.471,.955,2.452),(.132,.027,.049))
    _cushion(g,"linen",(0,1.165,3.178),(2.214,.196,1.301))
    for i,z in enumerate((2.898,3.488)):
        _cushion(g,"linen",(-.797+.046*i,1.339,z),(.439,.164,.559))
        for x in (-.643,-.621):
            g.box(BIRCH,(x+.046*i,1.423,z),(.009,.005,.453))
    # The blanket turns down over the aisle edge and folds back on itself.
    folds = [(-.549,1.302),(-.473,1.342),(-.401,1.323),(-.354,1.336),(-.286,1.299),
             (-.164,1.29),(.017,1.30),(.16,1.292),(.282,1.311),(.44,1.289),
             (.623,1.302),(.764,1.293),(.938,1.318),(1.078,1.303),(1.12,1.228)]
    last = None
    for j,(x,y) in enumerate(folds):
        row = []
        for i,(z,dy) in enumerate(((2.49,-.231),(2.475,-.155),(2.477,-.135),(2.473,-.112),
                                    (2.49,-.056),(2.533,-.014),(2.621,0),(2.808,.012),
                                    (3.044,0),(3.295,.017),(3.536,0),(3.722,.007),(3.811,.003))):
            row.append((x+.017*sin(1.2*i+.63*j), y+dy+.012*sin(i-j*.73), z+.009*cos(j)))
        if last:
            for i in range(len(row)-1):
                mat = HONEY if j==3 or i==1 else ("#668f84" if j<=4 else TEAL)
                g.quad(mat,last[i],row[i],row[i+1],last[i+1],(0,1,-1))
        last = row
    _cushion(g,"plaid",(.778,1.393,3.074),(.422,.151,.981))
    # Reading lamp on the headboard, reachable from either pillow.
    g.box("oak",(-1.095,1.387,3.175),(.067,.555,1.267),.021)
    for z in (2.886,3.492):
        g.box(TOBACCO,(-1.061,1.551,z),(.059,.129,.144),.022)
        g.beam("metal",(-1.045,1.571,z),(-.94,1.584,z),.013)
        g.cylinder("#cb8a4c",(-.935,1.54,z),(-.935,1.648,z),.061,12)
        g.cylinder("bulb",(-.935,1.528,z),(-.935,1.541,z),.049,12)


def interior(g):
    # Porch diffuser shares the warm glass finish of the ceiling lights.
    g.box("bulb",(1.266,2.435,-.434),(.062,.105,.224),.017)
    _floor(g)
    _seats(g)
    _dashboard(g)
    _dinette(g)
    _records(g)
    _galley(g)
    _fridge(g)
    _berth(g)
    _cupboard(g,-.803,-1.957,1.582,2.363,2.724,6)
    _cupboard(g,.823,-.557,1.419,2.363,2.724,3)
    _drape(g,-1,DINING,.398)
    _drape(g,1,GALLEY,.254)
    for sign in (-1,1):
        _cupboard(g,.833*sign,2.51,3.838,2.415,2.723,2)
        _drape(g,sign,BUNK,.287)
    _drape(g,1,REAR_GLASS,.378)


PARTS = [
    ("Interior", (0.,0.,0.), interior),
    ("EntryDoor", HINGE, _door_panel),
    ("CashBoxLid", LID, _cash_lid),
]


def _entry_motion():
    """Close from the parked pose. The glTF writer reverses this for OpenDoor."""
    parts = [("StepCarrier", (1.139,.630,ENTRY), _carriage)]
    slide = [dict(shift=(-.146,0,0), start=.68, end=1.)]
    motion = [
        dict(parts=["EntryDoor"], steps=[dict(axis=(0,1,0), pivot=HINGE,
                                              angle=-DOOR_OPEN_DEG, start=0., end=.84)]),
        dict(parts=["StepCarrier"], steps=slide),
    ]
    # Each parallel-link stage carries the ones below it. A quarter turn
    # swaps the 88 mm pin offset and 180 mm rise, stacking the treads with
    # 88 mm pitch. Counter-rotation at the driven pin keeps the tread level.
    parent = slide
    stages = (("StepUpper",.47,.85),("StepMiddle",.28,.70),("StepLower",.14,.54))
    for i,(name,start,end) in enumerate(stages):
        center = TREADS[i]
        lower = add(center,(-.09,-.026,0))
        upper = add(TREADS[i-1],(.09,-.026,0)) if i else add(lower,(-.042,.116,0))
        turn = dict(axis=(0,0,1), start=start, end=end)
        for suffix,dx in (("InnerLinks",-.036),("OuterLinks",.036)):
            a,b = add(upper,(dx,0,0)), add(lower,(dx,0,0))
            parts.append((name+suffix,a,partial(_links,upper=a,lower=b)))
            motion.append(dict(parts=[name+suffix], steps=[dict(turn,pivot=a,angle=-90), *parent]))
        travel = [dict(turn,pivot=lower,angle=90),dict(turn,pivot=upper,angle=-90),*parent]
        parts.append((name,center,partial(_tread,center=center)))
        motion.append(dict(parts=[name], steps=travel))
        parent = travel
    # Fold the rubber rollers flat before the lowest tread passes under the skirt.
    parts.append(("StepFeet",FOOT_PIVOT,_feet))
    foot = dict(axis=(0,0,1), pivot=FOOT_PIVOT, angle=degrees(atan2(-FOOT_ARM[1],FOOT_ARM[0])),
                start=0., end=.21)
    motion.append(dict(parts=["StepFeet"], steps=[foot,*parent]))
    return parts,motion


STEP_PARTS, DOOR_MOTION = _entry_motion()
PARTS.extend(STEP_PARTS)
MOTION = {"door": DOOR_MOTION}
MOTION_SECONDS = {"door": 1.2}
