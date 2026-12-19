"""Side B concert prints packed for the evening screening. Front faces -Z."""

from math import cos, pi, sin, sqrt, tau
from types import SimpleNamespace

from architecture.geometry import cross, normalized


TITLE = "Коробка с афишами Side B · Solstice"
CATEGORY = "Реквизит"

X, Z, HEIGHT = .254, .180, .354
FLOOR = .012

# From the box office queue, u increases to the right. The shorter front bundles
# sit between the four taller prints, with the loose edges facing different ways.
# u, z, radius, length, lean right, lean back, seam (20ths of a turn), jacket
ROLLS = (
    (-.174, .058, .049, .782, -.052, .119, -5, 0),
    (-.059, .060, .055, .932, -.038, .103,  6, 1),
    ( .057, .059, .052, .812,  .031, .124, -7, 2),
    ( .171, .060, .054, .862,  .045, .096,  5, 3),
    (-.139, -.055, .064, .658, -.113, -.123,  6, 2),
    ( .001, -.059, .067, .578,  .025, -.090, -5, 3),
    ( .141, -.055, .063, .697,  .111, -.125, -6, 0),
)

COLLIDERS = [((0, HEIGHT/2, 0), (2*X, HEIGHT, 2*Z), 0)]
for u, z, radius, length, du, dz, *_ in ROLLS:
    top = FLOOR + length
    y = (HEIGHT + top)/2
    COLLIDERS.append(((-u-du*y, y, z+dz*y), (2*radius, top-HEIGHT, 2*radius), 0))


def _rounded(w, h, radius, steps):
    outline = []
    for i, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        for j in range(steps+1):
            angle = (i-1 + j/steps)*pi/2
            outline.append((sx*(w/2-radius) + radius*cos(angle),
                            sy*(h/2-radius) + radius*sin(angle)))
    return outline


def _handle(m, p, side, bottom, top):
    # Punch a full slot through both liners. The rolled trim projects a little
    # on the outside, then turns back through the cardboard around the fingers.
    def loop(x, width, height, radius, center=.258):
        return [(side*x, center+y, -side*u) for u, y in _rounded(width, height, radius, 5)]

    def wall(x, depth):
        return loop(x, 2*depth, top-bottom, 0, (bottom+top)/2)

    previous = wall(X, Z-.011)
    for mat, ring in (
        (p.gold, loop(X, .181, .082, .039)),
        (p.teal, loop(X+.003, .173, .074, .035)),
        (p.petrol, loop(X+.003, .149, .048, .023)),
        (p.ink, loop(X, .141, .041, .020)),
        (p.petrol, loop(X-.009, .141, .041, .020)),
        (p.kraft, wall(X-.009, Z-.016)),
    ):
        for i in range(len(ring)):
            # At square corners several arc segments meet the same point.
            m.tri(mat, previous[i-1], previous[i], ring[i])
            m.tri(mat, previous[i-1], ring[i], ring[i-1])
        previous = ring


def _carton(m, p):
    # Continue the wrap over the folded rim and down the unprinted inside.
    def row(y, inset, cut):
        a, b = X-inset, Z-inset
        return [(x, y, z) for x, z in ((-a+cut, -b), (a-cut, -b), (a, -b+cut), (a, b-cut),
                                       (a-cut, b), (-a+cut, b), (-a, b-cut), (-a, -b+cut))]

    low, high = .029, .318
    last = row(0, .005, .010)
    m._face(p.kraft, last)
    for mat, y, inset, cut in (
        (p.petrol, .005, 0, .011), (p.petrol, .023, 0, .011),
        (p.teal, low, 0, .011), (p.gold, high, 0, .011),
        (p.petrol, .321, -.002, .012), (p.teal, .346, -.002, .012),
        (p.petrol, .351, 0, .011), (p.kraft, HEIGHT, .003, .009),
        (p.paper, HEIGHT, .009, .008), (p.kraft, .350, .012, .007),
        (p.kraft, high, .009, .007), (p.kraft, low, .009, .007),
        (p.kraft, FLOOR, .009, .007),
    ):
        current = row(y, inset, cut)
        for i in range(8):
            if i in (3, 7) and {y, last[0][1]} == {low, high}:
                continue  # Both faces of these walls are cut out below.
            m.quad(mat, last[i-1], current[i-1], current[i], last[i])
        last = current
    m._face(p.kraft, last[::-1])
    for side in (-1, 1):
        _handle(m, p, side, low, high)


def _disc(m, mat, place, u, y, r, depth, sides=32):
    m._face(mat, [place(u+r*cos(tau*i/sides), y+r*sin(tau*i/sides), depth)
                  for i in range(sides)])


def _label(m, p, side):
    # The same sleeve as the job book: a record behind a tilted strip of film.
    def panel(u, y, depth):
        return side*u, y, side*(Z+depth)

    for mat, center, width, height, depth in ((p.paper, 0, .459, .209, .0007),
                                              (p.petrol, .112, .224, .198, .0013)):
        m._face(mat, [panel(center+u, .172+y, depth) for u, y in _rounded(width, height, .014, 4)])

    cx, cy = -.082, .172
    _disc(m, p.ink, panel, cx, cy, .076, .002)
    for radius in (.045, .055, .066):
        for i in range(-5, 6):
            m.quad(p.teal, *(panel(cx+r*cos(j*.20), cy+r*sin(j*.20), .0026)
                             for r, j in ((radius, i), (radius+.002, i),
                                          (radius+.002, i+1), (radius, i+1))))
    _disc(m, p.gold, panel, cx, cy, .030, .0026, 20)
    _disc(m, p.ink, panel, cx, cy, .006, .0032, 10)

    def sleeve(u, v, depth):
        return panel(-.146+u*.995-v*.099, .173+u*.099+v*.995, depth)

    m.quad(p.teal, *(sleeve(u, v, .004) for u, v in
                     ((-.066, -.066), (.066, -.066), (.066, .066), (-.066, .066))))
    _disc(m, p.paper, sleeve, .005, .011, .038, .0046, 24)
    for i in range(3):
        ridge = [(-.066, -.003), (-.04, -.003), (-.007, -.019), (.039, .001), (.066, .001)]
        for (u, a), (v, b) in zip(ridge, ridge[1:]):
            m.quad(p.ink, *(sleeve(x, y-i*.010+h, .0052) for x, y, h in
                           ((u, a, 0), (v, b, 0), (v, b, .005), (u, a, .005))))
    for v in (-.056, .056):
        for i in range(-5, 6):
            m.quad(p.paper, *(sleeve(i*.0115+u, v+y, .0046) for u, y in
                              ((-.003, -.003), (.003, -.003), (.003, .003), (-.003, .003))))

    yaw = 0 if side < 0 else 180
    m.sign("SIDE B", panel(.107, .202, .0025), .197, .071, yaw, "#fff2ce")
    m.sign("R E C O R D S", panel(.107, .143, .0025), .192, .029, yaw, "#ffbd43")
    m.quad(p.coral, *(panel(u, y, .002) for u, y in
                      ((.013, .108), (.202, .108), (.202, .115), (.013, .115))))


def _ticket(m, p, side):
    # A scalloped admission sticker below each hand slot.
    def sticker(u, v, depth):
        return side*(X+depth), .121+v, -side*u

    m._face(p.coral, [sticker(u, v, .0007) for u, v in _rounded(.234, .111, .012, 3)])
    for u in (-.117, .117):
        _disc(m, p.gold, sticker, u, 0, .014, .0013, 12)
    yaw = -90*side
    m.sign("ENCORE", sticker(.024, 0, .0018), .134, .042, yaw, "#fff2ce")
    # Two quavers joined by a sloping beam.
    for u, y in ((-.082, -.020), (-.056, -.013)):
        _disc(m, p.ink, sticker, u, y, .011, .0014, 12)
        m.quad(p.ink, *(sticker(u+du, y+v, .0019) for du, v in
                       ((.005, 0), (.011, 0), (.011, .041), (.005, .041))))
    m.quad(p.ink, *(sticker(u, v, .0019) for u, v in
                    ((-.077, .021), (-.045, .028), (-.045, .040), (-.077, .033))))


def _roll(m, p, u, z, radius, length, du, dz, seam, design):
    # Orient the entire sheet, including the end grain. Lower the tilted bundle
    # until its bottom edge rests on the carton floor.
    up = normalized((-du, 1, dz))
    right = normalized(cross(up, (0, 0, -1)))
    front = cross(right, up)
    sky, sun, stripe = ((p.teal, p.gold, p.coral), (p.gold, p.coral, p.teal),
                        (p.coral, p.paper, p.gold), (p.petrol, p.gold, p.teal))[design]

    # Two turns of stacked paper. A fine gap between successive turns leaves a
    # readable spiral and the free edge has an unprinted trim margin.
    stations = []
    for i in range(41):
        angle = tau*(i+seam)/20
        n = tuple(cos(angle)*a + sin(angle)*b for a, b in zip(front, right))
        stations.append((radius - .0035*(40-i)/20, n))
    origin = (-u, FLOOR-min(r*n[1] for r, n in stations), z)

    def station(i):
        r, n = stations[i]

        def at(y, offset=0):
            return tuple(origin[k] + y*up[k] + (r+offset)*n[k] for k in range(3))

        return at, n

    def horizon(i):
        step = (i+seam+10) % 20 - 10
        return .057*sqrt(max(0, 1-(step/4)**2))

    thickness = .0022
    band = .400 + .58*(length-.578)
    rim = length-.012
    sea = length-.092
    a, na = station(0)
    m.quad(p.paper, a(0, -thickness), a(0), a(length), a(length, -thickness))
    for i in range(40):
        b, nb = station(i+1)

        def outside(mat, low, high, lift=0, end_lift=0):
            m._face(mat, (a(low, lift), b(low, lift), b(high, end_lift), a(high, end_lift)),
                    normals=(na, nb, nb, na))

        inside_a, inside_b = tuple(-x for x in na), tuple(-x for x in nb)
        for mat, low, high in ((p.kraft, 0, length-.047), (p.paper, length-.047, length)):
            m._face(mat, (a(low, -thickness), a(high, -thickness),
                          b(high, -thickness), b(low, -thickness)),
                    normals=(inside_a, inside_a, inside_b, inside_b))
        m.quad(p.paper, a(length), b(length), b(length, -thickness), a(length, -thickness))
        m.quad(p.kraft, a(0), a(0, -thickness), b(0, -thickness), b(0))
        if i < 20:
            outside(p.paper, 0, length)
        else:
            outside(sky, 0, band)
            outside(p.kraft, band, band+.003, 0, .0015)
            outside(p.paper if (i+seam) % 20 != 0 else p.coral,
                    band+.003, band+.039, .0015, .0015)
            outside(p.kraft, band+.039, band+.042, .0015, 0)
            if i == 39:
                outside(p.paper, band+.042, length)
            else:
                outside(sky, band+.042, sea-.038)
                outside(stripe, sea-.038, sea-.010)
                outside(p.ink, sea-.010, sea)
                left, right_edge = sea+horizon(i), sea+horizon(i+1)
                if left > sea:
                    m._face(sun, (a(sea), b(right_edge), a(left)), normals=(na, nb, na))
                if right_edge > sea:
                    m._face(sun, (a(sea), b(sea), b(right_edge)), normals=(na, nb, nb))
                m._face(sky, (a(left), b(right_edge), b(rim), a(rim)), normals=(na, nb, nb, na))
                outside(p.paper, rim, length)
        a, na = b, nb
    m.quad(p.paper, a(0), a(0, -thickness), a(length, -thickness), a(length))
    m.quad(p.paper, a(band), a(band+.042), a(band+.039, .0015), a(band+.003, .0015))


def build(m):
    p = SimpleNamespace(
        gold=m.mat("Solstice goldenrod ink", "#ffba36", .60),
        teal=m.mat("Solstice lagoon ink", "#1ab8ad", .59),
        coral=m.mat("Solstice persimmon ink", "#f45942", .56),
        ink=m.mat("Side B carbon black", "#202336", .46),
        petrol=m.mat("Side B petrol blue", "#184253", .57),
        paper=m.mat("Side B warm cover stock", "#fff1cd", .89),
        kraft=m.mat("Solstice uncoated board", "#b48759", .93),
    )
    _carton(m, p)
    for side in (-1, 1):
        _label(m, p, side)
        _ticket(m, p, side)
    for roll in ROLLS:
        _roll(m, p, *roll)
