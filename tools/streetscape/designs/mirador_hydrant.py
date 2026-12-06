"""Mirador three-way hydrant with a fluted bonnet and captive nozzle caps."""

from bisect import bisect_left
from math import cos, dist, radians, sin, tau


TITLE = "Пожарный гидрант Mirador"
CATEGORY = "Дорога и парковка"

UP = (0, 1, 0)
VERTICAL = (UP, (1, 0, 0), (0, 0, 1))
AXIS_Z = .064
FOOT = (0, 0, AXIS_Z)

COLLIDERS = [
    ((0, .036, AXIS_Z), (.346, .072, .346), 0),
    ((0, .380, AXIS_Z), (.248, .644, .248), 0),
    ((0, .721, AXIS_Z), (.302, .059, .302), 0),
    ((0, .795, AXIS_Z), (.223, .113, .223), 0),
    ((0, .868, AXIS_Z), (.124, .060, .124), 0),
    ((0, .910, AXIS_Z), (.063, .040, .063), 0),
    ((0, .521, AXIS_Z - .211), (.181, .176, .217), 0),
    ((0, .608, AXIS_Z), (.583, .124, .128), 0),
]


def _shift(point, direction, length):
    return tuple(p + v * length for p, v in zip(point, direction))


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _cross(a, b):
    x, y, z = a
    u, v, w = b
    return y*w - z*v, z*u - x*w, x*v - y*u


def _unit(v):
    length = dist(v, (0, 0, 0))
    return tuple(x / length for x in v)


def _blend(a, b, t):
    return tuple((1 - t)*x + t*y for x, y in zip(a, b))


def _point(origin, frame, reach, u, v):
    axis, right, across = frame
    return tuple(p + reach*d + u*r + v*s for p, d, r, s in zip(origin, axis, right, across))


def _turned(m, origin, frame, rows, sides, flutes=0, bottom=False, top=False):
    """Turn a cast section. Optional relief is part of the silhouette of each ring."""
    angles = [tau*i / sides for i in range(sides)]
    rings = []
    for level, radius, _, *relief in rows:
        ring = []
        for angle in angles:
            r = radius + (relief[0] * max(0, cos(flutes*angle))**2 if relief else 0)
            ring.append(_point(origin, frame, level, r*cos(angle), r*sin(angle)))
        rings.append(ring)

    band_normals = []
    for a, b in zip(rings, rings[1:]):
        normals = []
        for i in range(sides):
            j = (i + 1) % sides
            around = _blend(_sub(a[j], a[i-1]), _sub(b[j], b[i-1]), .5)
            normals.append(_unit(_cross(_sub(b[i], a[i]), around)))
        band_normals.append(normals)

    def edge_normals(band, neighbor):
        norms = band_normals[band]
        if not 0 <= neighbor < len(band_normals) or rows[band][2] != rows[neighbor][2]:
            return norms
        # Sand-cast curves are continuous, but the mating lips retain their sharp edges.
        return [_unit(_blend(a, b, .5)) if sum(x*y for x, y in zip(a, b)) > .90 else a
                for a, b in zip(norms, band_normals[neighbor])]

    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        low, high = edge_normals(k, k - 1), edge_normals(k, k + 1)
        for i in range(sides):
            j = (i + 1) % sides
            m._face(rows[k][2], (a[i], b[i], b[j], a[j]),
                    normals=(low[i], high[i], high[j], low[j]))
    if bottom:
        center = _shift(origin, frame[0], rows[0][0])
        for i in range(sides):
            m.tri(rows[0][2], center, rings[0][i-1], rings[0][i])
    if top:
        center = _shift(origin, frame[0], rows[-1][0])
        for i in range(sides):
            m.tri(rows[-1][2], center, rings[-1][i], rings[-1][i-1])


def _nut(m, origin, frame, length, radius, faces, phase, coat, exposed):
    """The wrench has rubbed through the coating on two of the upper corners."""
    rings = []
    for level, r in ((0, radius), (length*.78, radius*.97), (length, radius*.79)):
        rings.append([_point(origin, frame, level, r*cos(phase + tau*i/faces),
                             r*sin(phase + tau*i/faces)) for i in range(faces)])
    base, shoulder, crown = rings
    for i in range(faces):
        j = (i + 1) % faces
        if i in (0, faces-2):
            # Split the paint surface at the chip edge so there is no coplanar decal.
            chip_low = _blend(shoulder[i], base[i], .26 if i == 0 else .44)
            chip_end = _blend(shoulder[i], shoulder[j], .42)
            m._face(coat, (base[i], chip_low, chip_end, shoulder[j], base[j]))
            m.tri(exposed, chip_low, shoulder[i], chip_end)
            m.tri(exposed, shoulder[i], crown[i], crown[j])
            m.tri(coat, shoulder[i], crown[j], shoulder[j])
        else:
            m.quad(coat, base[i], shoulder[i], shoulder[j], base[j])
            m.quad(coat, shoulder[i], crown[i], crown[j], shoulder[j])
    m._face(coat, list(reversed(crown)))


def _eye(m, material, center, along, wide, length, width, wire, sides=8):
    """An open-centred oval of round wire, also used for the cast attachment eyes."""
    normal = _cross(along, wide)
    rings, normals = [], []
    for i in range(sides):
        c, s = cos(tau*i/sides), sin(tau*i/sides)
        middle = _shift(_shift(center, along, length*c), wide, width*s)
        outward = _unit(tuple(x*width*c + y*length*s for x, y in zip(along, wide)))
        ring_normals = [tuple(x*cos(tau*j/3) + y*sin(tau*j/3) for x, y in zip(outward, normal))
                        for j in range(3)]
        rings.append([_shift(middle, direction, wire) for direction in ring_normals])
        normals.append(ring_normals)
    for i in range(sides):
        j = (i + 1) % sides
        for k in range(3):
            h = (k + 1) % 3
            m._face(material, (rings[i][k], rings[j][k], rings[j][h], rings[i][h]),
                    normals=(normals[i][k], normals[j][k], normals[j][h], normals[i][h]))


def _chain(m, steel, a, b, sag):
    def curve(t):
        return _shift(_blend(a, b, t), UP, -4*sag*t*(1-t))

    # Space the links by distance along the hanging curve, including its steep ends.
    points = [curve(i/24) for i in range(25)]
    lengths = [0.0]
    for first, last in zip(points, points[1:]):
        lengths.append(lengths[-1] + dist(first, last))
    count = max(2, round(lengths[-1] / .035))
    pitch = lengths[-1] / count
    sideways = _unit(_cross(_sub(b, a), UP))
    for i in range(count):
        d = (i + .5)*pitch
        j = bisect_left(lengths, d)
        t = (j-1 + (d-lengths[j-1]) / (lengths[j]-lengths[j-1])) / 24
        along = _unit(_sub(curve(t + .001), curve(t - .001)))
        in_plane = _cross(sideways, along)
        twist = radians(16 if i % 2 else 103)
        wide = tuple(s*cos(twist) + v*sin(twist) for s, v in zip(sideways, in_plane))
        _eye(m, steel, curve(t), along, wide, pitch*.5 + .004, .0084, .0028, 6)


def _outlet(m, yaw, large, paint, cap, gasket, bronze, rub, steel):
    angle = radians(yaw)
    axis, right = (sin(angle), 0, -cos(angle)), (cos(angle), 0, sin(angle))
    frame = (axis, right, UP)
    origin = (0, .521 if large else .608, AXIS_Z)
    # The pumper has its own wider throat and a deeper cap forging.
    if large:
        throat, cap_radius, rim, nose, nut_radius = .105, .106, .242, .285, .035
    else:
        throat, cap_radius, rim, nose, nut_radius = .079, .077, .229, .261, .029
    _turned(m, origin, frame, [
        (.081, throat*1.04, paint), (.134, throat, paint), (rim-.050, throat*.78, paint),
        (rim-.039, throat*.85, bronze), (rim-.033, throat*.78, gasket),
        (rim-.026, throat*.78, cap), (rim-.017, cap_radius, cap, .001),
        (rim, cap_radius, cap, .005), (rim+.009, cap_radius*.93, cap, .004),
        (nose-.010, cap_radius*.69, cap, .004), (nose, nut_radius*1.17, cap),
    ], 16 if large else 12, 4, top=True)
    _nut(m, _shift(origin, axis, nose), frame, .036 if large else .032, nut_radius,
         5, radians(19 if large else yaw + 9), bronze, rub)

    # One ear is part of the cap and its mate is welded to the barrel.
    diagonal = _unit(tuple(r*.66 - y*.75 for r, y in zip(right, UP)))
    cap_eye = _shift(_shift(origin, axis, rim-.006), diagonal, cap_radius+.006)
    _eye(m, cap, cap_eye, diagonal, axis, .017, .011, .0045)
    radial = _unit(tuple(.66*d + .75*r for d, r in zip(axis, right)))
    body_eye = _shift(_shift(origin, UP, -.034 if large else -.016), radial, .146)
    _eye(m, bronze, body_eye, radial, UP, .019, .011, .0046)
    start = _shift(cap_eye, diagonal, .014)
    end = _shift(_shift(body_eye, radial, .014), UP, -.006)
    _chain(m, steel, start, end, .101 if large else .078)


def _foundry_mark(m, bronze, rub):
    # A shield with two raised mountain peaks and a tide line on a cast name boss.
    face = AXIS_Z - .132
    rim = [(-.048, .338), (-.046, .354), (.046, .354), (.048, .338),
           (.041, .300), (0, .278), (-.041, .300)]
    m.profile(rub, rim, face, AXIS_Z - .109)
    inset = [(x*.90, .321 + (y-.321)*.87) for x, y in rim]
    m.profile(bronze, inset, face-.0018, face+.0005)
    peaks = [(-.028, .321), (-.013, .340), (.001, .326), (.013, .336),
             (.029, .318), (.023, .318), (.012, .328), (.002, .318),
             (-.002, .318), (-.013, .331), (-.022, .321)]
    m.profile(rub, peaks, face-.0042, face-.0015)
    tide = [(-.024, .309), (-.010, .311), (.007, .305), (.022, .308),
            (.020, .304), (.006, .300), (-.010, .306), (-.023, .304)]
    m.profile(rub, tide, face-.0042, face-.0015)


def build(m):
    paint = m.mat("Mirador traffic yellow enamel", "#e7ae3e", .46, .22)
    cap = m.mat("Mirador oxide red enamel", "#ae4336", .43, .23)
    gasket = m.mat("Mirador dark iron seams", "#48443f", .79, .29)
    bronze = m.mat("Mirador oxidised bronze", "#776446", .52, .66)
    rub = m.mat("Mirador exposed brass", "#c5a574", .37, .73)
    steel = m.mat("Mirador galvanised chain", "#92988d", .47, .72)

    _turned(m, FOOT, VERTICAL, [
        (0, .180, gasket), (.008, .193, gasket), (.030, .193, paint),
        (.038, .197, paint), (.059, .197, paint),
        (.065, .188, paint), (.065, .143, paint), (.082, .131, paint),
        (.132, .120, paint), (.305, .123, paint), (.438, .141, paint), (.675, .142, paint),
        (.703, .170, paint), (.717, .170, gasket), (.722, .167, gasket),
    ], 20, bottom=True)
    _turned(m, FOOT, VERTICAL, [
        (.722, .167, cap), (.727, .176, cap), (.746, .176, cap),
        (.754, .170, cap), (.754, .137, cap), (.782, .130, cap, .005),
        (.817, .119, cap, .010), (.847, .098, cap, .009), (.872, .065, cap, .004),
        (.877, .048, cap), (.885, .048, bronze), (.890, .055, bronze), (.897, .050, bronze),
    ], 20, 5, top=True)
    _nut(m, (0, .897, AXIS_Z), VERTICAL, .034, .0365, 5, radians(13), bronze, rub)

    for level, orbit, radius, coat, count, phase in (
            (.065, .163, .0145, bronze, 4, .61), (.754, .152, .0125, cap, 6, .38)):
        for i in range(count):
            angle = tau*i/count + phase
            origin = (orbit*cos(angle), level, AXIS_Z + orbit*sin(angle))
            _nut(m, origin, VERTICAL, .015, radius, 6, angle+.2, coat, rub)
    _outlet(m, 0, True, paint, cap, gasket, bronze, rub, steel)
    for yaw in (-90, 90):
        _outlet(m, yaw, False, paint, paint, gasket, bronze, rub, steel)
    _foundry_mark(m, bronze, rub)
