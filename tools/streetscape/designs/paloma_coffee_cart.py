"""Paloma espresso cart. Customers face the -Z side, the barista works at +Z."""

from math import cos, hypot, pi, radians, sin, tau
from types import SimpleNamespace

from architecture.geometry import cross, normalized, polygon, subtract
from PIL import Image, ImageDraw, ImageFont


TITLE = "Кофейная тележка Paloma"
CATEGORY = "Уличная торговля"
COUNTER = 1.050
WHEEL_Z = -.145
FRONT, REAR = -.675, .675
POST_X = .920
POST_Z = (-.365, .356)

COLLIDERS = [
    ((0, .644, 0), (1.824, .724, .762), 0),
    ((0, 1.021, .003), (2.120, .058, .963), 0),
    ((-.508, 1.279, -.018), (.614, .446, .469), 0),
    ((-.906, 1.267, .041), (.170, .434, .177), 0),
    ((.653, 1.235, -.204), (.662, .370, .438), 0),
    ((-1.088, .869, .044), (.120, .034, .390), 0),
    ((0, 2.201, -.651), (2.375, .117, .045), 0),
    ((0, 2.341, .647), (2.375, .087, .040), 0),
    ((0, 2.527, 0), (2.375, .110, 1.028), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend([
        ((_side * 1.016, .270, WHEEL_Z), (.106, .540, .484), 0),
        ((_side * .762, .124, .298), (.132, .248, .214), 0),
    ])
    for _z in POST_Z:
        COLLIDERS.append(((_side * POST_X, 1.741, _z), (.044, 1.382, .044), 0))


def _rounded(x, z, width, depth, radius):
    points = []
    for i, (sx, sz) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        for j in range(4):
            angle = (i - 1 + j / 3) * pi / 2
            points.append((x + sx * (width / 2 - radius) + radius * cos(angle),
                           z + sz * (depth / 2 - radius) + radius * sin(angle)))
    return points


def _slab(m, mat, center, size, corner, bevel):
    x, y, z = center
    w, h, d = size
    rings = []
    for height, inset in ((y-h/2, bevel), (y-h/2+bevel, 0),
                          (y+h/2-bevel, 0), (y+h/2, bevel)):
        rings.append([(u, height, v) for u, v in _rounded(x, z, w-2*inset, d-2*inset, corner-inset)])
    m._face(mat, rings[0])
    for low, high in zip(rings, rings[1:]):
        for i in range(len(low)):
            m.quad(mat, low[i-1], high[i-1], high[i], low[i])
    m._face(mat, rings[-1][::-1])


def _turned(m, center, rows, segments=20, axis=1):
    """Turn a radial profile along a world axis with smooth tangential normals."""
    circle = [(sin(tau*i/segments), cos(tau*i/segments)) for i in range(segments)]
    order = [(i + 1 - axis) % 3 for i in range(3)]

    def rotate(vector):
        return tuple(vector[i] for i in order)

    def ring(radius, height):
        return [tuple(a+b for a, b in zip(center, rotate((radius*u, height, radius*v)))) for u, v in circle]

    _, radius, height = rows[0]
    low = ring(radius, height)
    for mat, next_radius, next_height in rows[1:]:
        high = ring(next_radius, next_height)
        run, rise = next_radius-radius, next_height-height
        length = hypot(run, rise)
        normals = [rotate((u*rise/length, -run/length, v*rise/length)) for u, v in circle]
        for i in range(segments):
            j = (i + 1) % segments
            if not radius:
                m.tri(mat, low[i], high[j], high[i])
            elif not next_radius:
                m.tri(mat, low[i], low[j], high[i])
            else:
                m._face(mat, (low[i], low[j], high[j], high[i]),
                        normals=(normals[i], normals[j], normals[j], normals[i]))
        radius, height, low = next_radius, next_height, high


def _tube(m, mat, path, radius, reference=(1, 0, 0), sides=6):
    rings, normals = [], []
    for i, point in enumerate(path):
        tangent = normalized(subtract(path[min(i+1, len(path)-1)], path[max(i-1, 0)]))
        u = normalized(cross(reference, tangent))
        v = cross(tangent, u)
        ring_normals = [tuple(a*cos(j*tau/sides)+b*sin(j*tau/sides) for a, b in zip(u, v))
                        for j in range(sides)]
        normals.append(ring_normals)
        rings.append([tuple(a+radius*n for a, n in zip(point, direction)) for direction in ring_normals])
    for a, b, na, nb in zip(rings, rings[1:], normals, normals[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            m._face(mat, (a[i], a[j], b[j], b[i]), normals=(na[i], na[j], nb[j], nb[i]))
    m._face(mat, rings[0][::-1])
    m._face(mat, rings[-1])


def _plate(m, mat, x, y, w, h, radius, z0, z1):
    m.profile(mat, _rounded(x, y, w, h, radius), z0, z1)


def _palette(m):
    return SimpleNamespace(
        enamel=m.mat("Paloma spruce enamel", "#265c58", .35, .19),
        coral=m.mat("Paloma ochre enamel", "#c8784c", .45, .16),
        brass=m.mat("Paloma brushed champagne brass", "#cc9e60", .38, .69),
        steel=m.mat("Paloma brushed stainless steel", "#b3c2bc", .31, .76),
        ink=m.mat("Paloma charcoal rubber and seals", "#242b29", .76),
        ivory=m.mat("Paloma warm ivory glaze", "#feeed5", .32),
        wood=m.mat("Paloma oiled walnut", "#ac7750", .54, finish="wood"),
        canvas=m.mat("Paloma cream canvas", "#fff0d3", .89, double_sided=True),
        stripe=m.mat("Paloma clay canvas", "#ce7a4d", .87, double_sided=True),
        glass=m.mat("Paloma pastry and hopper glazing", "#cccfd0", .14, .10, alpha=.19),
        dough=m.mat("Paloma glazed pastry", "#dc9948", .46),
        crust=m.mat("Paloma toasted crust", "#a36131", .56),
        roast=m.mat("Paloma espresso roast", "#59352a", .52),
    )


def _print_atlas(m):
    labels = ("P A L O M A", "ESPRESSO BAR", "COFFEE", "Espresso", "3.00", "Flat white", "4.50",
              "Cold brew", "4.00", "Mocha", "5.00", "TO GO", "CROISSANTS  /  MORNING BUNS", "PALOMA")
    font = ImageFont.load_default(size=38)
    pen = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bbox(label):
        return pen.textbbox((0, 0), label, font=font, stroke_width=1)

    rows = "\n\n".join(labels)
    left, top, right, bottom = bbox(rows)
    stride = bbox("H\n\nH")[3] - bbox("H")[3]
    pad = 7
    width, height = right-left+2*pad, bottom-top+2*pad
    mat = m.mat("Paloma cream lettering", "#fff0d1", .62, emission=.04)
    m.lettering[mat] = (rows, font, (left, top, right, bottom), pad)
    atlas = {}
    for i, label in enumerate(labels):
        x0, y0, x1, y1 = bbox(label)
        x0, x1 = x0-left+pad-3, x1-left+pad+3
        y0, y1 = y0-top+pad+i*stride-3, y1-top+pad+i*stride+3
        atlas[label] = (mat, (x1-x0)/(y1-y0), x0/width, y0/height, x1/width, y1/height)
    return atlas


def _label(m, atlas, text, center, width, height, tilt=0):
    mat, aspect, u0, v0, u1, v1 = atlas[text]
    height = min(height, width/aspect)
    width = height*aspect
    x, y, z = center
    tilt = radians(tilt)
    m._face(mat, [(x-u*width/2, y+v*height/2*cos(tilt), z+v*height/2*sin(tilt))
                  for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
            ((u0, v1), (u1, v1), (u1, v0), (u0, v0)))


def _dove(m, mat, center, scale):
    x, y, z = center
    outline, tris = polygon(((-20, 8), (-9, 5), (-1, 0), (7, 13), (20, 19), (15, 8),
                              (10, 2), (25, 4), (29, 0), (20, -1), (14, -8), (2, -10),
                              (-5, -6), (-16, -8), (-11, 0)))
    for face in tris:
        m.tri(mat, *((x-scale*outline[i][0], y+scale*outline[i][1], z) for i in face))


def _cabinet(m, p, atlas):
    _slab(m, p.enamel, (0, .366, 0), (1.824, .168, .772), .066, .016)
    _slab(m, p.coral, (0, .444, 0), (1.836, .036, .796), .068, .007)
    # The open rear shelf uses the same sidewalls and plinth as the door bay.
    for side in (-1, 1):
        m.box(p.enamel, (side*.866, .706, .005), (.088, .522, .709))
        for z in (-.331, .332):
            m.box(p.enamel, (side*.848, .696, z), (.110, .547, .103))
        m.box(p.wood, (side*.916, .702, .009), (.025, .391, .530))
        for z in (-.202, -.139, -.076, -.013, .050, .113, .176, .239):
            m.box(p.brass, (side*.930, .703, z), (.005, .346, .005))
        m.box(p.steel, (side*.763, .316, .298), (.181, .042, .175))
    m.box(p.ink, (0, .693, -.279), (1.625, .512, .044))
    m.box(p.enamel, (.290, .697, .035), (.055, .506, .680))
    _plate(m, p.enamel, 0, .703, 1.814, .533, .040, -.398, -.315)
    _plate(m, p.wood, 0, .694, 1.683, .445, .065, -.418, -.398)
    for x in (-.782, -.720, -.658, -.596, .596, .658, .720, .782):
        _plate(m, p.coral, x, .694, .040, .360, .012, -.431, -.417)
    _plate(m, p.brass, 0, .699, 1.101, .323, .043, -.440, -.418)
    _plate(m, p.enamel, 0, .699, 1.071, .293, .037, -.448, -.439)
    _dove(m, p.brass, (.344, .699, -.4495), .0040)
    m.box(p.coral, (.204, .699, -.449), (.005, .140, .002))
    _label(m, atlas, "P A L O M A", (-.143, .737, -.4495), .617, .106)
    _label(m, atlas, "ESPRESSO BAR", (-.143, .639, -.4495), .524, .045)

    for x in (-.540, -.017):
        _plate(m, p.ink, x, .697, .511, .453, .032, .345, .384)
        _plate(m, p.enamel, x, .699, .491, .435, .025, .381, .401)
        _plate(m, p.coral, x, .660, .344, .244, .023, .400, .409)
        for y in (.525, .832):
            m.cyl(p.brass, (x-.218, y, .415), .012, .043, 10)
        pull = [(x+dx, .815, z) for dx, z in ((-.086, .400), (-.086, .429),
                                              (-.073, .442), (.073, .442), (.086, .429), (.086, .400))]
        _tube(m, p.brass, pull, .009, (0, 1, 0))

    for y in (.466, .697):
        _slab(m, p.wood, (.573, y, .033), (.522, .029, .675), .019, .005)
        m.box(p.brass, (.573, y, .367), (.517, .028, .009))
    _slab(m, p.ink, (.577, .494, .132), (.419, .038, .362), .027, .007)
    _slab(m, p.coral, (.577, .540, .132), (.389, .069, .331), .024, .012)
    _plate(m, p.ink, .577, .549, .111, .018, .007, .297, .299)
    for x, z, h in ((.444, .239, .099), (.533, .229, .147), (.630, .228, .082)):
        _turned(m, (x, .712, z), ((p.canvas, 0, 0), (p.canvas, .025, 0),
                (p.canvas, .040, h-.007), (p.ivory, .042, h-.005), (p.ivory, .041, h),
                (p.ink, .036, h), (p.ink, .026, h-.022), (p.ink, 0, h-.025)), 12)

    for x in (.732, .813):
        m.box(p.brass, (x, .891, .375), (.018, .021, .060))
    m.beam(p.brass, (.728, .891, .409), (.820, .891, .409), .012)
    # A folded towel hangs off to one side of the open stock shelf.
    for i in range(6):
        def edge(j):
            return (.725+j*.017, .899, .410+.003*sin(j*pi/2)), (.725+j*.017, .780+.006*cos(j), .432)
        a, b = edge(i), edge(i+1)
        m.quad(p.stripe if i in (0, 5) else p.canvas, a[0], b[0], b[1], a[1])

    # Lateral pushing handle keeps the barista's standing area clear.
    _tube(m, p.steel, [(-.914, .869, -.172), (-1.075, .869, -.172), (-1.132, .869, -.139),
                        (-1.132, .869, .222), (-1.075, .869, .258), (-.914, .869, .258)], .015, (0, 1, 0), 8)
    _tube(m, p.wood, [(-1.133, .869, -.096), (-1.133, .869, .179)], .021, (0, 1, 0), 10)
    _slab(m, p.enamel, (0, .984, .003), (2.055, .052, .894), .077, .012)
    _slab(m, p.brass, (0, 1.012, .003), (2.130, .025, .963), .083, .007)
    _slab(m, p.ivory, (0, 1.033, .003), (2.135, .034, .965), .085, .011)


def _running_gear(m, p):
    m.beam(p.steel, (-1.047, .270, WHEEL_Z), (1.047, .270, WHEEL_Z), .046)
    for side in (-1, 1):
        center = side*1.016, .270, WHEEL_Z
        _turned(m, center, ((p.ink, .205, -.043), (p.ink, .233, -.053), (p.ink, .255, -.047),
                (p.ink, .268, -.030), (p.ink, .270, -.016), (p.ink, .270, .016),
                (p.ink, .268, .030), (p.ink, .255, .047), (p.ink, .233, .053),
                (p.ink, .205, .043), (p.ink, .205, -.043)), 32, axis=0)
        _turned(m, center, ((p.enamel, .198, -.041), (p.brass, .214, -.040),
                (p.enamel, .219, -.029), (p.enamel, .219, .029), (p.brass, .214, .040),
                (p.enamel, .198, .041), (p.enamel, .198, -.041)), 32, axis=0)
        for i in range(12):
            angle = i*tau/12
            x, y, z = center
            m.beam(p.steel, (x, y+.038*cos(angle+.19), z+.038*sin(angle+.19)),
                   (x, y+.203*cos(angle), z+.203*sin(angle)), .009)
        _turned(m, center, ((p.steel, 0, -.063), (p.steel, .037, -.063), (p.enamel, .047, -.038),
                (p.enamel, .047, .038), (p.steel, .037, .063), (p.brass, .027, .069),
                (p.brass, 0, .069)), 20, axis=0)

        x = side*.762
        m.cyl(p.steel, (x, .219, .298), .054, .112, 14)
        for offset in (-.050, .050):
            m.beam(p.steel, (x+offset, .084, .304), (x+offset, .200, .277), .021, .040)
        _turned(m, (x, .084, .304), ((p.steel, 0, -.064), (p.steel, .025, -.064),
                (p.ink, .025, -.041), (p.ink, .077, -.037), (p.ink, .084, -.025),
                (p.ink, .084, .025), (p.ink, .077, .037), (p.ink, .025, .041),
                (p.steel, .025, .064), (p.steel, 0, .064)), 20, axis=0)
        m.box(p.coral, (x, .187, .367), (.096, .020, .083))


def _cup(m, p, x, y, z, mat, served=False):
    if served:
        _turned(m, (x, y, z), ((p.ivory, 0, 0), (p.ivory, .040, 0), (p.ivory, .063, .007),
                (p.ivory, .060, .011), (p.ivory, .035, .007), (p.ivory, 0, .007)), 16)
        y += .007
    _turned(m, (x, y, z), ((mat, 0, 0), (mat, .025, 0), (mat, .035, .015), (mat, .043, .054),
            (p.ivory, .043, .061), (p.ivory, .038, .061), (p.ivory, .035, .052),
            (p.roast if served else p.ivory, 0, .051 if served else .017)), 16)
    path = [(x+u, y+v, z) for u, v in ((.034, .048), (.050, .050), (.058, .044),
                                       (.060, .035), (.055, .022), (.032, .017))]
    _tube(m, mat, path, .0045, (0, 0, 1))


def _espresso(m, p, atlas):
    x = -.504
    for dx in (-.245, .245):
        for z in (-.193, .162):
            m.cyl(p.ink, (x+dx, 1.059, z), .023, .018, 10)
    _slab(m, p.enamel, (x, 1.098, -.025), (.623, .067, .473), .042, .010)
    _slab(m, p.steel, (x, 1.135, -.024), (.626, .028, .478), .044, .007)
    _slab(m, p.ink, (x, 1.151, .099), (.539, .010, .200), .024, .003)
    for i in range(9):
        m.box(p.steel, (x, 1.158, .016+i*.021), (.500, .004, .008))

    # The painted curved back faces the customer. The machine is open over
    # the drip deck on the +Z side for cups, portafilters and the steam wand.
    _slab(m, p.enamel, (x, 1.315, -.152), (.590, .350, .204), .041, .022)
    for dx in (-.269, .269):
        _slab(m, p.enamel, (x+dx, 1.270, -.063), (.089, .239, .319), .027, .014)
    _slab(m, p.enamel, (x, 1.431, -.064), (.638, .132, .380), .059, .019)
    _slab(m, p.steel, (x, 1.505, -.062), (.595, .029, .343), .053, .007)
    _plate(m, p.brass, x, 1.352, .287, .081, .016, -.256, -.253)
    _plate(m, p.enamel, x, 1.352, .275, .069, .012, -.259, -.255)
    _dove(m, p.brass, (x+.083, 1.348, -.2605), .00115)
    _label(m, atlas, "PALOMA", (x-.028, 1.352, -.2605), .154, .026)
    _plate(m, p.steel, x, 1.430, .529, .082, .020, .124, .134)
    for dx in (-.169, -.130, -.091, .091, .130, .169):
        _turned(m, (x+dx, 1.429, .134), ((p.ink, .012, 0), (p.ink, .012, .006),
                (p.ivory, .008, .009), (p.ivory, 0, .009)), 10, axis=2)
    _turned(m, (x, 1.429, .133), ((p.brass, .031, 0), (p.brass, .032, .007),
            (p.ivory, .027, .010), (p.ivory, 0, .010)), 16, axis=2)
    m.beam(p.ink, (x-.004, 1.420, .145), (x+.014, 1.439, .145), .0024)

    for dx in (-.124, .127):
        body = x+dx
        m.cyl(p.steel, (body, 1.349, .073), .054, .081, 18)
        m.cyl(p.ink, (body, 1.312, .073), .043, .012, 16)
        m.cyl(p.brass, (body, 1.301, .074), .038, .014, 16)
        m.beam(p.steel, (body, 1.304, .084), (body+.023, 1.300, .158), .016)
        _tube(m, p.wood, [(body+.020, 1.300, .144), (body+.054, 1.291, .244)], .013, sides=8)
        for offset in (-.018, .018):
            _tube(m, p.steel, [(body, 1.294, .064), (body+offset, 1.283, .065),
                               (body+offset*1.2, 1.273, .075)], .005, (0, 0, 1))
    _tube(m, p.steel, [(-.246, 1.397, .121), (-.211, 1.369, .159), (-.199, 1.324, .176),
                        (-.201, 1.233, .196), (-.185, 1.200, .218)], .007, sides=8)
    _turned(m, (-.245, 1.429, .147), ((p.brass, .022, 0), (p.ink, .022, .018),
            (p.ink, .018, .022), (p.ink, 0, .022)), 12, axis=2)

    _cup(m, p, -.626, 1.160, .074, p.ivory)
    _cup(m, p, -.640, 1.520, -.138, p.enamel)
    _cup(m, p, -.505, 1.520, -.139, p.ivory)
    _cup(m, p, -.365, 1.520, -.141, p.enamel)
    _cup(m, p, .147, COUNTER, -.050, p.enamel, served=True)

    # Grinder hopper with a visible load behind the clear tapered sides.
    x, z = -.903, .041
    _slab(m, p.ink, (x, 1.064, z), (.179, .028, .210), .026, .007)
    _turned(m, (x, 1.078, z), ((p.enamel, .074, 0), (p.enamel, .078, .015),
            (p.enamel, .074, .251), (p.steel, .054, .274), (p.steel, .038, .278)), 20)
    _turned(m, (x, 1.351, z), ((p.roast, 0, 0), (p.roast, .037, 0),
            (p.roast, .061, .082), (p.crust, .056, .089), (p.roast, 0, .092)), 19)
    _turned(m, (x, 1.351, z), ((p.glass, .046, 0), (p.glass, .072, .077),
            (p.glass, .080, .145), (p.brass, .081, .153), (p.enamel, .077, .161),
            (p.enamel, 0, .161)), 20)
    m.beam(p.steel, (x, 1.250, z+.058), (x, 1.220, z+.115), .039, .026)
    _turned(m, (x, 1.153, z+.074), ((p.ink, .012, 0), (p.ink, .013, .009),
            (p.brass, .008, .011), (p.brass, 0, .011)), 12, axis=2)


def _croissant(m, p, x, y, z, yaw):
    a = radians(yaw)
    rings = []
    for i in range(11):
        t = -1.50 + .30*i
        u, v = .066*sin(t), .042*cos(t)
        radius = .006 + (.019 + .006*cos(7*t)**2)*cos(t)**.70
        ring = []
        for j in range(10):
            theta = j*tau/10
            dx = u+radius*cos(theta)*sin(t)
            dz = v+radius*cos(theta)*cos(t)
            ring.append((x+dx*cos(a)+dz*sin(a), y+radius*(1-sin(theta)), z+dz*cos(a)-dx*sin(a)))
        rings.append(ring)
    m._face(p.crust, rings[0][::-1])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(len(a)):
            k = (j+1) % len(a)
            m.quad(p.crust if i in (1, 4, 6, 8) and k in (0, 6, 7, 8, 9) else p.dough,
                   a[j], a[k], b[k], b[j])
    m._face(p.crust, rings[-1])


def _pastry_case(m, p, atlas):
    x = .653
    _slab(m, p.enamel, (x, 1.075, -.205), (.688, .050, .448), .031, .008)
    _slab(m, p.steel, (x, 1.101, -.205), (.670, .021, .434), .025, .006)
    _label(m, atlas, "CROISSANTS  /  MORNING BUNS", (x, 1.074, -.430), .497, .032)

    # Glazing stops at the back rails, leaving the full rear edge open for service.
    profile = ((1.110, -.416), (1.285, -.416), (1.431, -.292), (1.431, .003), (1.110, .003))
    left = [(x-.329, y, z) for y, z in profile]
    right = [(x+.329, y, z) for y, z in profile]
    m._face(p.glass, left[::-1])
    m._face(p.glass, right)
    for edge in (left, right):
        for a, b in zip(edge, edge[1:]+edge[:1]):
            m.beam(p.brass, a, b, .009)
    for i in range(4):
        m.beam(p.brass, left[i], right[i], .009)
    for i in range(3):
        m.quad(p.glass, left[i], left[i+1], right[i+1], right[i])
    m.beam(p.enamel, left[-1], right[-1], .016, .013)

    for y, z, depth in ((1.116, -.284, .213), (1.258, -.121, .205)):
        _slab(m, p.wood, (x, y, z), (.595, .015, depth), .025, .004)
        for dz in (-depth/2+.009, depth/2-.009):
            m.box(p.steel, (x, y+.007, z+dz), (.561, .014, .012))
    for dx in (-.295, .295):
        m.beam(p.steel, (x+dx, 1.127, -.215), (x+dx, 1.260, -.215), .012)
        m.beam(p.steel, (x+dx, 1.128, -.025), (x+dx, 1.260, -.025), .012)
    for dx, dz, angle in ((-.187, -.288, -13), (-.001, -.310, 9), (.182, -.281, -19)):
        _croissant(m, p, x+dx, 1.124, dz, angle)
    for dx, dz in ((-.192, -.144), (0, -.116), (.182, -.150)):
        _turned(m, (x+dx, 1.266, dz), ((p.crust, .047, 0), (p.crust, .059, .006),
                (p.dough, .062, .020), (p.dough, .052, .037), (p.crust, .037, .044),
                (p.dough, .033, .047), (p.dough, .022, .048), (p.crust, .017, .052),
                (p.dough, 0, .054)), 16)


def _service_counter(m, p, atlas):
    x, y, z = .138, 1.199, -.339
    lean = 14
    s, c = sin(radians(lean)), cos(radians(lean))
    axes = ((1, 0, 0), (0, c, s), (0, -s, c))
    m._block(p.wood, (x, y, z), (.273, .299, .020), axes)
    m._block(p.enamel, (x, y+.011*s, z-.011*c), (.241, .264, .003), axes)

    def print_line(text, offset_x, offset_y, width, height):
        _label(m, atlas, text, (x+offset_x, y+offset_y*c+.013*s, z+offset_y*s-.013*c),
               width, height, lean)

    print_line("COFFEE", 0, .092, .166, .044)
    m._block(p.brass, (x, y+.061*c+.013*s, z+.061*s-.013*c), (.185, .003, .002), axes)
    for i, (drink, price) in enumerate((("Espresso", "3.00"), ("Flat white", "4.50"),
                                        ("Cold brew", "4.00"), ("Mocha", "5.00"))):
        offset = .034-.035*i
        print_line(drink, .039, offset, .123, .027)
        print_line(price, -.080, offset, .061, .025)
    print_line("TO GO", 0, -.107, .083, .019)
    _slab(m, p.brass, (x, 1.060, -.355), (.280, .020, .129), .018, .005)
    for dx in (-.108, .108):
        m.beam(p.wood, (x+dx, 1.064, -.296), (x+dx, 1.294, -.294), .014)

    # Milk jug and knock box sit near the group heads on the operator's side.
    x, z = -.078, .218
    _turned(m, (x, COUNTER, z), ((p.steel, 0, 0), (p.steel, .038, 0), (p.steel, .044, .013),
            (p.steel, .047, .103), (p.steel, .046, .114), (p.steel, .042, .113),
            (p.steel, .041, .099), (p.steel, .034, .018), (p.steel, 0, .018)), 18)
    _tube(m, p.steel, [(x+.041, 1.149, z), (x+.074, 1.151, z), (x+.081, 1.134, z),
                        (x+.074, 1.106, z), (x+.044, 1.090, z)], .0055, (0, 0, 1))
    x, z = .285, .268
    _slab(m, p.ink, (x, 1.075, z), (.193, .050, .170), .029, .008)
    for dx in (-.083, .083):
        m.box(p.steel, (x+dx, 1.105, z), (.020, .031, .154))
    for dz in (-.071, .071):
        m.box(p.steel, (x, 1.105, z+dz), (.162, .031, .019))
    m.beam(p.ink, (x-.087, 1.113, z), (x+.087, 1.113, z), .016)
    for d in (-.014, .014):
        _tube(m, p.steel, [(.630+d, 1.063, .388), (.682+d*.8, 1.066, .267),
                            (.702+d*.5, 1.068, .215)], .004, (0, 1, 0))


def _roof_height(z):
    return 2.65 - .310*((z-.033)/.708)**2


def _awning(m, p):
    for side in (-1, 1):
        x = side*POST_X
        for z in POST_Z:
            top = _roof_height(z)-.049
            m.box(p.enamel, (x, (top+.979)/2, z), (.044, top-.979, .044))
            m.box(p.brass, (x, 1.074, z), (.067, .044, .067))
            m.box(p.brass, (x, top-.022, z), (.055, .042, .055))
            m.beam(p.enamel, (x, top-.245, z), (side*.665, top-.082, z), .022)
        arcs = (FRONT+.023, -.476, POST_Z[0], -.180, .033, .220, POST_Z[1], .480, REAR-.024)
        _tube(m, p.enamel, [(x, _roof_height(z)-.028, z) for z in arcs], .016, sides=8)
    for z in (FRONT+.017, .033, REAR-.017):
        m.beam(p.enamel, (-1.170, _roof_height(z)-.029, z), (1.170, _roof_height(z)-.029, z), .026)

    # Each striped panel sags between its stitched edges and ends in a shaped valance.
    fractions = (0, .16, .33, .50, .67, .84, 1)
    cuts = (FRONT, -.486, -.293, -.113, .033, .202, .378, .537, REAR)
    count = 9
    for stripe in range(count):
        material = p.canvas if stripe%2 == 0 else p.stripe
        trim = p.stripe if stripe%2 == 0 else p.canvas

        def point(u, z):
            return (-1.2+2.4*(stripe+u)/count,
                    _roof_height(z)-.016*sin(pi*u)*sin(pi*(z-FRONT)/(REAR-FRONT)), z)

        def edge(u, z, is_front):
            x, y, z = point(u, z)
            scallop = sin(pi*u)**2
            fall = (.125+.060*scallop) if is_front else (.074+.040*scallop)
            tuck = .009*scallop * (1 if is_front else -1)
            return ((x, y, z), (x, y-fall+.012, z+tuck), (x, y-fall, z+tuck))

        for u, v in zip(fractions, fractions[1:]):
            for a, b in zip(cuts, cuts[1:]):
                m.quad(material, point(u, a), point(u, b), point(v, b), point(v, a))
            for z, is_front in ((FRONT, True), (REAR, False)):
                a, b = edge(u, z, is_front), edge(v, z, is_front)
                if is_front:
                    a, b = b, a
                m.quad(material, a[0], a[1], b[1], b[0])
                m.quad(trim, a[1], a[2], b[2], b[1])

    for side in (-1, 1):
        x = side*1.20
        for a, b in zip(cuts, cuts[1:]):
            ya, yb = _roof_height(a), _roof_height(b)
            edge = ((x, ya, a), (x, yb, b), (x, yb-.062, b), (x, ya-.062, a))
            m._face(p.canvas, edge if side == 1 else edge[::-1])


def build(m):
    palette = _palette(m)
    atlas = _print_atlas(m)
    _cabinet(m, palette, atlas)
    _running_gear(m, palette)
    _espresso(m, palette, atlas)
    _pastry_case(m, palette, atlas)
    _service_counter(m, palette, atlas)
    _awning(m, palette)
