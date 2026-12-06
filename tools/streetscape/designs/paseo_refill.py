"""Coastal park drinking fountain with a spun side basin and an open bottle bay."""

from math import cos, hypot, pi, sin, sqrt, tau


TITLE = "Питьевой фонтанчик Paseo"
CATEGORY = "Чистота и сервис"

POST = .220
BOWL_X, BOWL_Z = -.198, -.015
WASTE_X, WASTE_Z = -.209, .012

COLLIDERS = [
    ((POST, .034, .016), (.459, .068, .360), 0),
    ((POST, .510, .017), (.343, .900, .272), 0),
    ((POST, .967, .016), (.365, .044, .300), 0),
    ((POST - .147, 1.197, .002), (.054, .422, .224), 0),
    ((POST + .147, 1.197, .002), (.054, .422, .224), 0),
    ((POST, 1.461, .002), (.332, .082, .224), 0),
    ((.023, .677, -.009), (.078, .184, .190), 0),
    ((-.105, .716, -.009), (.185, .060, .190), 0),
    ((BOWL_X, .755, BOWL_Z), (.275, .046, .211), 0),
    ((BOWL_X - .181, .795, BOWL_Z), (.109, .058, .215), 0),
    ((BOWL_X + .181, .795, BOWL_Z), (.109, .058, .215), 0),
]
for side in (-1, 1):
    COLLIDERS.extend([
        ((BOWL_X, .798, BOWL_Z + side * .135), (.359, .055, .081), 0),
        ((BOWL_X, .819, BOWL_Z + side * .184), (.217, .027, .034), 0),
    ])


def _unit(vector):
    length = hypot(*vector)
    return tuple(value / length for value in vector)


def _cross(a, b):
    return (a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0])


def _delta(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _rounded(x, y, width, height, radius, steps=3):
    result = []
    for corner, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        cx = x + sx * (width / 2 - radius)
        cy = y + sy * (height / 2 - radius)
        for i in range(steps + 1):
            theta = (corner + i / steps) * pi / 2
            result.append((cx + radius * cos(theta), cy + radius * sin(theta)))
    return result


def _join(m, material, a, b):
    for i in range(len(a)):
        m.quad(material, a[i - 1], b[i - 1], b[i], a[i])


def _turned(m, origin, axis, levels, sides=12):
    """Turn an axial section, including the machined seat and bore when present."""
    axis = _unit(axis)
    reference = (0, 0, 1) if abs(axis[2]) < .8 else (0, 1, 0)
    u = _unit(_cross(axis, reference))
    v = _cross(u, axis)
    radial = [tuple(u[k] * cos(i*tau/sides) + v[k] * sin(i*tau/sides) for k in range(3))
              for i in range(sides)]
    rings = [[tuple(origin[k] + s*axis[k] + r*n[k] for k in range(3)) for n in radial]
             for s, r, _ in levels]
    for j, ((s0, r0, material), (s1, r1, _)) in enumerate(zip(levels, levels[1:])):
        a, b = rings[j:j+2]
        normals = [_unit(tuple((s1-s0)*n[k] - (r1-r0)*axis[k] for k in range(3))) for n in radial]
        for i in range(sides):
            if not r0:
                m.tri(material, a[i], b[i-1], b[i])
            elif not r1:
                m.tri(material, a[i-1], b[i], a[i])
            elif sides < 9:
                m.quad(material, a[i-1], b[i-1], b[i], a[i])
            else:
                m._face(material, (a[i-1], b[i-1], b[i], a[i]),
                        normals=(normals[i-1], normals[i-1], normals[i], normals[i]))


def _pipe(m, material, path, u, radius, sides=8, bore=False):
    """Sweep tubing in its bending plane. Both ends enter fittings."""
    segments = [_unit(_delta(b, a)) for a, b in zip(path, path[1:])]
    rings, normals = [], []
    for i, center in enumerate(path):
        before, after = segments[max(0, i-1)], segments[min(i, len(segments)-1)]
        tangent = _unit(tuple(x + y for x, y in zip(before, after)))
        v = _cross(u, tangent)
        ns = [tuple(u[k] * cos(j*tau/sides) + v[k] * sin(j*tau/sides) for k in range(3))
              for j in range(sides)]
        normals.append(ns)
        rings.append([tuple(center[k] + radius*n[k] for k in range(3)) for n in ns])
    for a, b, na, nb in zip(rings, rings[1:], normals, normals[1:]):
        for i in range(sides):
            face = (a[i-1], b[i-1], b[i], a[i])
            shading = (na[i-1], nb[i-1], nb[i], na[i])
            if bore:
                face = face[::-1]
                shading = [tuple(-v for v in normal) for normal in shading[::-1]]
            m._face(material, face, normals=shading)


def _mount_and_case(m, enamel, deep, steel, bright, rubber, ivory):
    outline = _rounded(POST, .016, .470, .367, .045)
    m.prism(deep, outline, 0, .020)
    foot = [(x, .020, z) for x, z in outline]
    bevel = [(x, .029, z) for x, z in _rounded(POST, .016, .457, .354, .039)]
    _join(m, steel, foot, bevel)
    for i in range(len(bevel)):
        m.tri(steel, (POST, .029, .016), bevel[i], bevel[i-1])
    m.prism(enamel, _rounded(POST, .018, .365, .298, .036), .029, .075)
    for x in (POST - .195, POST + .195):
        for z in (-.125, .157):
            _turned(m, (x, .029, z), (0, 1, 0), [
                (0, .0165, steel), (.004, .0165, steel), (.004, .011, steel)], 8)
            _turned(m, (x, .033, z), (0, 1, 0), [
                (0, .012, bright), (.012, .012, bright), (.012, 0, bright)], 6)

    # The return folds leave a service chase open along the back of the casting.
    section = [(-.146, -.120), (.146, -.120), (.173, -.093), (.173, .135),
               (.152, .156), (.111, .156), (.097, .142), (.097, .098),
               (-.097, .098), (-.097, .142), (-.111, .156), (-.152, .156),
               (-.173, .135), (-.173, -.093)]
    _join(m, enamel, [(POST + x, .067, z) for x, z in section],
          [(POST + x, .957, z) for x, z in section])
    seal = _rounded(POST, .476, .274, .592, .025, 2)
    frame = [(x, y, -.124) for x, y in seal]
    cover = [(x, y, -.128) for x, y in _rounded(POST, .476, .266, .584, .021, 2)]
    _join(m, rubber, [(x, y, -.119) for x, y in seal], frame)
    _join(m, enamel, frame, cover)
    m._face(enamel, cover[::-1])
    for x in (POST - .110, POST + .110):
        for y in (.212, .740):
            _turned(m, (x, y, -.128), (0, 0, -1),
                    [(0, .006, steel), (.002, .0052, steel), (.002, 0, steel)], 6)

    # A porcelain drop identifies the fixture on the replaceable valve cover.
    droplet = [(0, .061), (-.013, .037), (-.031, .013), (-.039, -.005),
               (-.037, -.023), (-.026, -.036), (-.013, -.043), (0, -.046),
               (.016, -.042), (.031, -.032), (.039, -.016), (.038, .001), (.030, .018)]
    m.profile(ivory, [(POST + x, .570 + y) for x, y in droplet], -.131, -.127)


def _basin(m, enamel, steel, bright, rubber):
    # The spun section goes from the underside, over the rolled hem, and back
    # down the wet face to a real drain throat. The pressing draws off-centre.
    section = [
        (.023, .023, .733, 0, enamel),
        (.137, .102, .748, .45, enamel), (.204, .156, .773, .74, enamel),
        (.241, .191, .798, 1, enamel), (.248, .197, .811, 1, steel),
        (.253, .203, .819, 1, bright), (.252, .202, .828, 1, bright),
        (.246, .196, .834, 1, steel), (.224, .174, .831, 1, steel),
        (.212, .164, .819, .97, steel), (.176, .132, .789, .74, steel),
        (.118, .089, .766, .45, steel), (.062, .049, .753, .13, steel),
        (.034, .034, .750, 0, bright), (.023, .023, .750, 0, rubber),
        (.023, .023, .733, 0, rubber),
    ]
    circle = [(cos(i*tau/26), sin(i*tau/26)) for i in range(26)]
    rings = []
    for rx, rz, y, drift, _ in section:
        cx = WASTE_X + drift * (BOWL_X - WASTE_X)
        cz = WASTE_Z + drift * (BOWL_Z - WASTE_Z)
        rings.append([(cx + rx*c, y, cz + rz*s) for c, s in circle])

    for j, (a, b) in enumerate(zip(rings, rings[1:])):
        material = section[j][-1]
        ns = []
        for k in (j, j+1):
            previous = k-1 if k and section[k-1][-1] == material else j
            following = k+1 if k+1 < len(section) and section[k][-1] == material else j+1
            rx, rz = section[k][:2]
            ns.append([_unit(_cross(_delta(rings[following][i], rings[previous][i]),
                                    (-rx*s, 0, rz*c))) for i, (c, s) in enumerate(circle)])
        for i in range(len(circle)):
            m._face(material, (a[i-1], b[i-1], b[i], a[i]),
                    normals=(ns[0][i-1], ns[1][i-1], ns[1][i], ns[0][i]))
    for z in (-.018, -.009, 0, .009, .018):
        width = 2 * sqrt(.0245**2 - z*z)
        m.box(bright, (WASTE_X, .748, WASTE_Z + z), (width, .004, .0038))


def _button(m, x, y, z, size, steel, bright, rubber):
    _turned(m, (x, y, z), (0, 0, -1), [
        (0, size, steel), (.006, .95*size, bright), (.009, .77*size, rubber),
        (.008, .70*size, steel), (.013, .65*size, steel), (.014, 0, steel),
    ], 12)


def _bubbler_and_arm(m, enamel, deep, steel, bright, rubber):
    cheek = [(-.276, .755), (-.219, .750), (-.158, .752), (-.096, .761),
             (-.043, .778), (.009, .806), (.059, .811), (.059, .572),
             (.033, .578), (.001, .626), (-.062, .666), (-.158, .694),
             (-.240, .711), (-.276, .730)]
    for z in (-.108, .077):
        m.profile(enamel, cheek, z, z + .016)
    m.profile(deep, [(.003, .616), (.057, .579), (.057, .800), (.003, .790)], -.093, .079)
    _button(m, -.116, .727, -.108, .024, steel, bright, rubber)

    # The trap arm returns into the pedestal between the two load-bearing cheeks.
    path = [(WASTE_X, .738, WASTE_Z)]
    for i in range(5):
        theta = i*pi/8
        path.append((WASTE_X + .045*(1-cos(theta)), .711 - .045*sin(theta), WASTE_Z))
    path.append((.054, .666, WASTE_Z))
    _pipe(m, steel, path, (0, 0, 1), .019)
    _pipe(m, deep, path[1:], (0, 0, 1), .015, sides=6, bore=True)
    _turned(m, (WASTE_X, .710, WASTE_Z), (0, 1, 0), [
        (0, .025, bright), (.023, .025, bright), (.023, .021, deep), (0, .015, deep)], 8)

    # A rubber safety lip and an independent stainless guard shield the outlet.
    x = -.251
    _turned(m, (x, .788, -.156), (0, .854, .520), [
        (0, .022, steel), (.014, .030, bright), (.020, .029, steel), (.029, .016, steel),
        (.051, .017, bright), (.061, .025, rubber), (.073, .027, rubber),
        (.085, .024, bright), (.086, .011, steel), (.080, .007, rubber), (.076, 0, rubber),
    ], 14)
    guard = [(x - .034, .807, -.156)]
    for i in range(7):
        theta = i*pi/6
        guard.append((x - .034*cos(theta), .851+.034*sin(theta), -.156))
    guard.append((x + .034, .805, -.156))
    _pipe(m, bright, guard, (0, 0, 1), .0055, sides=6)


def _drip_deck(m, steel, bright, deep):
    def ring(width, depth, radius, y, z):
        return [(x, y, z0) for x, z0 in _rounded(POST, z, width, depth, radius, 2)]

    underside = ring(.360, .294, .029, .945, .016)
    skirt = ring(.369, .303, .034, .952, .016)
    rim = ring(.369, .303, .034, .982, .016)
    surface = ring(.361, .295, .030, .988, .016)
    opening = ring(.208, .171, .018, .988, -.024)
    floor = ring(.193, .157, .014, .963, -.024)
    _join(m, steel, underside, skirt)
    _join(m, steel, skirt, rim)
    _join(m, bright, rim, surface)
    _join(m, steel, surface, opening)
    _join(m, steel, opening, floor)
    throat = []
    for x, _, z in floor:
        nx, nz = _unit((x - POST, z + .024))
        throat.append((POST + .014*nx, .961, -.024 + .014*nz))
    _join(m, deep, floor, throat)
    bottom = [(x, .945, z) for x, _, z in throat]
    _join(m, deep, throat, bottom)
    _join(m, steel, bottom, underside)
    for x in (-.084, -.056, -.028, 0, .028, .056, .084):
        m.box(bright, (POST + x, .9875, -.024), (.012, .006, .178))
    for z in (-.101, .053):
        m.box(steel, (POST, .983, z), (.193, .005, .008))


def _bottle_arch(m, enamel, steel, bright, rubber):
    def path(z, bevel, inner):
        if inner:
            half, top, radius = .119+bevel, 1.419+bevel, .038+bevel
        else:
            half, top, radius = .175-bevel, 1.505-bevel, .065-bevel
        left, right = POST-half, POST+half
        points = [(left, .984, z)]
        for i in range(6):
            a = i*pi/10
            points.append((left + radius - radius*cos(a), top-radius+radius*sin(a), z))
        for i in range(6):
            a = i*pi/10
            points.append((right - radius + radius*sin(a), top-radius+radius*cos(a), z))
        points.append((right, .984, z))
        return points

    sections = [(-.112, .007), (-.105, 0), (.109, 0), (.116, .007)]
    outside = [path(z, bevel, False) for z, bevel in sections]
    inside = [path(z, bevel, True) for z, bevel in sections]
    for i in range(len(outside[0])-1):
        j = i + 1
        m.quad(enamel, outside[0][i], outside[0][j], inside[0][j], inside[0][i])
        m.quad(enamel, outside[-1][j], outside[-1][i], inside[-1][i], inside[-1][j])
        for a, b, c, d in zip(outside, outside[1:], inside, inside[1:]):
            m.quad(enamel, a[i], b[i], b[j], a[j])
            m.quad(enamel, c[j], d[j], d[i], c[i])
    for a, b, c, d in zip(outside, outside[1:], inside, inside[1:]):
        m.quad(enamel, a[0], c[0], d[0], b[0])
        m.quad(enamel, a[-1], b[-1], d[-1], c[-1])

    _turned(m, (POST, 1.420, -.024), (0, -1, 0), [
        (0, .029, bright), (.006, .029, steel), (.011, .022, steel),
        (.032, .022, bright), (.038, .018, bright), (.038, .012, rubber),
        (.031, .010, rubber), (.029, 0, rubber),
    ], 12)
    m.sign("PASEO", (POST, 1.463, -.113), .139, .029, color="#eae8d1")


def _service_lines(m, deep, steel, bright, brass, enamel):
    m.profile(deep, _rounded(POST, .454, .176, .720, .016, 2), .095, .102)
    for x, pipe_r, bend, level, material in (
        (POST - .044, .0175, .033, .842, steel),
        (POST + .046, .0090, .025, .747, brass),
    ):
        path = [(x, .052, .148)]
        for i in range(4):
            theta = i*pi/6
            path.append((x, level + bend*sin(theta), .148 - bend*(1-cos(theta))))
        path.append((x, level + bend, .096))
        _pipe(m, material, path, (1, 0, 0), pipe_r)
        for y in (.133, level-.086):
            m.cyl(bright, (x, y, .148), pipe_r+.006, .017, 6)
        m.box(steel, (x, .532, .124), (.019, .015, .048))
        m.cyl(steel, (x, .532, .148), pipe_r+.0024, .014, 8)

    x, y = POST+.046, .426
    m.cyl(brass, (x, y, .148), .017, .051, 8)
    _turned(m, (x, y, .152), (0, 0, 1),
            [(0, .012, brass), (.021, .012, brass), (.024, .009, brass)], 8)
    # Stop-cock handle locks parallel to the narrow recessed service channel.
    wing = [(-.033, .006), (-.031, -.011), (-.010, -.005), (.007, -.006),
            (.030, -.013), (.033, .005), (.011, .009), (-.011, .008)]
    m.profile(enamel, [(x+dx, y+dy) for dx, dy in wing], .175, .183)
    _turned(m, (x, y, .182), (0, 0, 1),
            [(0, .006, bright), (.005, .006, bright), (.005, 0, bright)], 6)


def build(m):
    enamel = m.mat("Paseo deep blue-green enamel", "#306f78", .37, .31)
    deep = m.mat("Paseo recessed cast alloy", "#3d5656", .58, .50)
    steel = m.mat("Paseo brushed stainless", "#a4b5b4", .36, .74)
    bright = m.mat("Paseo polished steel edges", "#c5d0ca", .25, .79)
    rubber = m.mat("Paseo rubber seals", "#243331", .78)
    brass = m.mat("Paseo aged water service brass", "#a38658", .48, .63)
    ivory = m.mat("Paseo porcelain water mark", "#dddec4", .45, .16)

    _mount_and_case(m, enamel, deep, steel, bright, rubber, ivory)
    _basin(m, enamel, steel, bright, rubber)
    _bubbler_and_arm(m, enamel, deep, steel, bright, rubber)
    _drip_deck(m, steel, bright, deep)
    _bottle_arch(m, enamel, steel, bright, rubber)
    _button(m, POST, .872, -.120, .035, steel, bright, rubber)
    _service_lines(m, deep, steel, bright, brass, enamel)
