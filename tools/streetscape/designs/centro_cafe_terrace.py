"""Centro bistro setting. The fourth place on the street side (-Z) stays open."""
from math import cos, hypot, pi, radians, sin, tau


TITLE = "Столик кафе Centro с зонтом"
CATEGORY = "Скамьи и отдых"

CHAIRS = ((-.734, .018, -78), (.718, -.037, 96), (.024, .758, -8))
TOP = .765
REACH = 1.65
RIBS = 8


def _point(x, z, yaw, u, y, v):
    a = radians(yaw)
    return x + u*cos(a) + v*sin(a), y, z + v*cos(a) - u*sin(a)


COLLIDERS = [
    ((0, .029, 0), (.49, .058, .49), 0),
    ((0, .380, 0), (.13, .66, .13), 0),
    ((0, 1.87, 0), (.068, 2.21, .068), 0),
]
# Overlapping inscribed rectangles follow the round edge at knee height.
for _angle in (0, 60, 120):
    COLLIDERS.append(((0, TOP-.03, 0), (.875, .06, .505), _angle))
for _chair in CHAIRS:
    for _side in (-1, 1):
        COLLIDERS.append((_point(*_chair, _side*.155, .195, 0), (.084, .39, .361), _chair[2]))
    COLLIDERS.append((_point(*_chair, 0, .419, 0), (.434, .092, .433), _chair[2]))
    COLLIDERS.append((_point(*_chair, 0, .660, .19), (.438, .402, .119), _chair[2]))
# Keep the walkable perimeter under the valance free. Only the rim hangs low.
for _i in range(RIBS):
    _angle = (_i+.5) * 360/RIBS
    COLLIDERS.append((_point(0, 0, _angle, 0, 2.243, REACH*cos(pi/RIBS)),
                      (2*REACH*sin(pi/RIBS), .222, .032), _angle))
for _angle in (0, 45):
    COLLIDERS.append(((0, 2.48, 0), (2.31, .264, 2.31), _angle))
    COLLIDERS.append(((0, 2.754, 0), (1.45, .285, 1.45), _angle))
COLLIDERS.append(((0, 2.94, 0), (.495, .095, .495), 0))


def _turn(m, x, z, n, start, bands):
    """Turn a radial section, preserving small bevels and smooth tangential normals."""
    circle = [(sin(tau*i/n), cos(tau*i/n)) for i in range(n)]
    r, y = start
    low = [(x+r*u, y, z+r*v) for u, v in circle]
    for mat, radius, height in bands:
        high = [(x+radius*u, height, z+radius*v) for u, v in circle]
        length = hypot(height-y, radius-r)
        side, up = (height-y)/length, (r-radius)/length
        normals = [(u*side, up, v*side) for u, v in circle]
        for i in range(n):
            j = (i+1) % n
            if not r:
                m.tri(mat, low[i], high[j], high[i])
            elif not radius:
                m.tri(mat, low[i], low[j], high[i])
            else:
                m._face(mat, (low[i], low[j], high[j], high[i]),
                        normals=(normals[i], normals[j], normals[j], normals[i]))
        low, r, y = high, radius, height


def _chair(m, chair, teak, enamel, brass, cushion, piping):
    def place(x, y, z):
        return _point(*chair, x, y, z)

    def curve(deg, radius, y):
        a = radians(deg)
        return place(radius*sin(a), y, radius*cos(a))

    # Splayed legs with capped feet and a low stretcher on either side.
    for side in (-1, 1):
        for end in (-1, 1):
            foot = place(.178*side, .017, .161*end)
            m.cyl(brass, (foot[0], .013, foot[2]), .021, .026, 8)
            m.beam(teak, foot, place(.132*side, .39, .124*end), .031)
        m.beam(teak, place(.156*side, .187, -.145), place(.156*side, .187, .145), .022)
    m.beam(enamel, place(-.156, .187, 0), place(.156, .187, 0), .018)
    _turn(m, *chair[:2], 24, (0, .373), (
        (teak, .220, .373), (teak, .232, .382), (teak, .232, .408),
        (teak, .227, .414), (teak, 0, .414)))
    _turn(m, *chair[:2], 24, (0, .414), (
        (cushion, .199, .414), (cushion, .218, .422), (cushion, .220, .436),
        (piping, .220, .441), (cushion, .216, .454), (cushion, .201, .465),
        (cushion, 0, .465)))

    # Fan the spindles into a curved, backward-raked bentwood top rail.
    for k in range(-4, 5):
        outside = abs(k) == 4
        m.beam(teak, curve(k*16, .218, .393), curve(k*15, .252, .802),
               .032 if outside else .019, .026 if outside else .015)
    rings = []
    for k in range(-6, 7):
        crown = .807 + .024*(1-(k/6)**2)
        rings.append([curve(k*10.6, radius, crown+dy) for radius, dy in (
            (.269, -.031), (.269, .024), (.261, .032), (.244, .032),
            (.237, .025), (.237, -.031))])
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            m.quad(teak, a[i-1], b[i-1], b[i], a[i])
    m._face(teak, rings[0])
    m._face(teak, rings[-1][::-1])


def _drinks(m, china, enamel, brass, coffee, citrus):
    # Demitasse, saucer and an open loop handle turned toward the left seat.
    x, z = -.314, -.114
    _turn(m, x, z, 20, (0, TOP), (
        (china, .051, TOP), (china, .086, .777), (china, .086, .782),
        (enamel, .079, .782), (china, .049, .774), (china, 0, .774)))
    _turn(m, x, z, 20, (0, .774), (
        (enamel, .029, .774), (enamel, .043, .792), (enamel, .048, .843),
        (china, .048, .849), (china, .043, .849), (china, .042, .840),
        (coffee, 0, .840)))
    handle = [(x-r, h, z) for r, h in (
        (.042, .833), (.067, .835), (.076, .826), (.073, .808), (.04, .797))]
    for a, b in zip(handle, handle[1:]):
        m.beam(enamel, a, b, .009)

    # A tall glazed tumbler, orange slice and straw opposite the coffee.
    x, z = .297, -.168
    _turn(m, x, z, 18, (0, TOP), (
        (brass, .062, TOP), (brass, .062, .771), (brass, 0, .771)))
    _turn(m, x, z, 18, (0, .771), (
        (china, .034, .771), (china, .042, .841), (enamel, .045, .876),
        (china, .050, .938), (china, .045, .938), (china, .045, .930),
        (citrus, 0, .930)))
    m.beam(enamel, (x-.004, .928, z), (x+.034, 1.032, z+.015), .007)
    m.profile(citrus, [(x-.046+.031*cos(i*tau/16), .943+.031*sin(i*tau/16))
                       for i in range(16)], z-.005, z+.005)


def _parasol(m, teak, brass, enamel, linen, stripe):
    # The tips and the sliding runner meet the same curved ribs as the canvas.
    def rib(t, i, offset=0):
        a = tau*i/RIBS
        y = 2.925 - .30*t - .27*t*t
        return REACH*t*sin(a), y+offset, REACH*t*cos(a)

    def panel(i, t, u, vent):
        a, b = rib(t, i), rib(t, i+1)
        x, y, z = (p+(q-p)*u for p, q in zip(a, b))
        sag = sin(pi*u)*t
        arc = 1 + .014*sin(pi*u)
        if vent:
            y = 3.018 - .665*t
        return x*arc, y-.034*sag, z*arc

    # The stripes are cut into each cloth panel to avoid coincident overlays.
    fractions = (0, .045, .151, .182, .204, .25, .375, .5,
                 .625, .75, .796, .818, .849, .955, 1)
    knots = (.023, .2, .5, .76, 1)
    for i in range(RIBS):
        for a, b in zip(knots, knots[1:]):
            m.beam(teak, rib(a, i, -.023), rib(b, i, -.023), .024, .029)
        m.beam(enamel, rib(.028, i, -.704), rib(.50, i, -.033), .020)
        m.cyl(brass, rib(.50, i, -.035), .023, .042, 8)
        for j, (u, v) in enumerate(zip(fractions, fractions[1:])):
            mat = stripe if j in (1, 3, 10, 12) else linen
            for vent, path in ((False, knots), (True, (.022, .253, .273))):
                for a, b in zip(path, path[1:]):
                    fabric = stripe if vent and a == .253 else mat
                    m.quad(fabric, panel(i, a, u, vent), panel(i, b, u, vent),
                           panel(i, b, v, vent), panel(i, a, v, vent))
            edges = []
            for f in (u, v):
                x, y, z = panel(i, 1, f, False)
                bottom = y - .110 - .081*sin(tau*f)**2
                edges.append(((x, y, z), (x*1.004, bottom+.023, z*1.004),
                              (x*1.005, bottom, z*1.005)))
            a, b = edges
            m.quad(mat, a[0], a[1], b[1], b[0])
            m.quad(stripe, a[1], a[2], b[2], b[1])

    m.cyl(teak, (0, 1.86, 0), .032, 2.21, 20)
    _turn(m, 0, 0, 20, (.032, 2.117), (
        (brass, .050, 2.117), (brass, .052, 2.142), (enamel, .052, 2.185),
        (enamel, .074, 2.202), (brass, .074, 2.231), (brass, .032, 2.231)))
    m.cyl(enamel, (0, 2.901, 0), .079, .065, 16)
    _turn(m, 0, 0, 16, (0, 2.934), (
        (brass, .048, 2.934), (brass, .048, 2.993), (brass, .071, 3.003),
        (brass, .071, 3.019), (enamel, .035, 3.041), (brass, .027, 3.073),
        (brass, 0, 3.080)))


def build(m):
    enamel = m.mat("Centro deep teal enamel", "#225452", .36, .24)
    brass = m.mat("Centro satin brass", "#c89c58", .34, .68)
    teak = m.mat("Centro oiled teak", "#c58d55", .48, finish="wood")
    cushion = m.mat("Centro jade cushion", "#488781", .82)
    linen = m.mat("Centro cream canvas", "#fff1d2", .87, double_sided=True)
    stripe = m.mat("Centro clay stripe", "#d57849", .84, double_sided=True)
    china = m.mat("Centro ivory porcelain", "#f7e7cf", .27)
    coffee = m.mat("Centro espresso", "#623623", .24)
    citrus = m.mat("Centro orange", "#ffa632", .42)

    # Flared cast base, turned column, brass-bound bistro top and parasol socket.
    _turn(m, 0, 0, 28, (0, 0), (
        (enamel, .280, 0), (enamel, .280, .027), (brass, .274, .036),
        (enamel, .102, .066), (enamel, .077, .103), (brass, .077, .126),
        (enamel, .055, .144), (enamel, .053, .620), (brass, .068, .631),
        (brass, .068, .644), (enamel, .216, .698), (enamel, .216, .710)))
    _turn(m, 0, 0, 48, (0, .707), (
        (teak, .484, .707), (teak, .502, .716), (brass, .505, .722),
        (teak, .505, .750), (brass, .502, .759), (brass, .491, TOP),
        (china, .47, TOP), (enamel, .463, TOP), (china, 0, TOP)))
    _turn(m, 0, 0, 20, (.066, TOP), (
        (brass, .066, .773), (brass, .046, .779), (enamel, .042, .814),
        (brass, .032, .814)))
    for chair in CHAIRS:
        _chair(m, chair, teak, enamel, brass, cushion, linen)
    _drinks(m, china, enamel, brass, coffee, citrus)
    _parasol(m, teak, brass, enamel, linen, stripe)
