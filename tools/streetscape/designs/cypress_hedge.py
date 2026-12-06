"""Clipped coastal cypress with exposed root collars and overlapping forked sprays."""
from bisect import bisect_right
from math import cos, dist, sin, sqrt, tau
from random import Random


TITLE = "Живая изгородь Cypress"
CATEGORY = "Ограждения и озеленение"
SNAP_X = 2.4
COLLIDERS = [((0, .578, 0), (SNAP_X, 1.156, .766), 0)]

# From the hollow beneath the front skirt, over the shoulders, to the back.
# Each pair is height and depth. The broad foot lets light reach the lower growth.
PROFILE = (
    (.303, .002), (.250, -.191), (.211, -.314), (.283, -.397),
    (.465, -.423), (.690, -.412), (.924, -.392), (1.069, -.360),
    (1.137, -.293), (1.163, -.155), (1.176, .004), (1.165, .153),
    (1.128, .289), (1.063, .360), (.921, .397), (.687, .414),
    (.463, .425), (.286, .398), (.214, .308), (.252, .157),
)
SECTION = []
for _j, _point in enumerate(PROFILE):
    _following = PROFILE[(_j + 1) % len(PROFILE)]
    SECTION.append(_point)
    if dist(_point, _following) > .165:
        SECTION.append(tuple((a + b) * .5 for a, b in zip(_point, _following)))
STATIONS = 20


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _cross(a, b):
    x, y, z = a
    i, j, k = b
    return y * k - z * j, z * i - x * k, x * j - y * i


def _unit(a):
    length = sqrt(sum(x * x for x in a))
    return tuple(x / length for x in a)


def _mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def _section(station):
    phase_index = station % STATIONS
    x = SNAP_X * (station / STATIONS - .5)
    phase = tau * phase_index / STATIONS
    rng = Random(63307 + phase_index * 863)
    points = []
    for j, (y, z) in enumerate(SECTION):
        a = tau * j / len(SECTION)
        stagger = .028 * sin(2 * a + .63 * sin(3 * phase + a)) + .012 * sin(5 * a + 2 * phase)
        stagger += (.5 - j % 2) * .027 + rng.uniform(-.016, .016)
        stagger *= .61 if y < .58 else .85
        skirt = max(0, (.53 - y) / .32)
        rise = (.012 + .075 * skirt) * cos(3 * phase + .99 * sin(2 * a))
        rise += .036 * skirt * sin(2 * phase - 2 * a)
        rise += .010 * sin(5 * phase + a) + .008 * sin(2 * phase - 3 * a)
        spread = .017 * sin(5 * phase + 2 * a) + .012 * sin(2 * phase - a)
        ty, tz = _unit(_sub(SECTION[(j + 1) % len(SECTION)], SECTION[j - 1]))
        cushion = rng.uniform(-.022, .022) + .024 * cos(6 * phase + sin(3 * a)) * sin(5 * a + cos(2 * phase))
        shift = rng.uniform(-.017, .017)
        points.append((x + stagger, y + rise + cushion * tz + shift * ty,
                       z + .012 * sin(3 * phase + .5) + spread * z / .42 - cushion * ty + shift * tz))
    return points


def _patch(a, b, c, d, along, around):
    # Locate the root on the same diagonal used to triangulate the canopy.
    if along < around:
        weights = (1 - around, around - along, along, 0)
    else:
        weights = (1 - along, 0, around, along - around)
    point = tuple(sum(w * v for w, v in zip(weights, axis)) for axis in zip(a, b, c, d))
    perimeter = _mix(_sub(b, a), _sub(c, d), along)
    length = _mix(_sub(d, a), _sub(c, b), around)
    return point, _unit(_cross(perimeter, length))


def _spray(m, foliage, rng, root, normal):
    x, y, z = root
    if normal[1] > .73:
        angle = 2.3 * sin(6.8 * x + 7.3 * z) + 2.6 * sin(11 * z - 2 * x) + rng.uniform(-.95, .95)
        forward = (cos(angle), 0, sin(angle))
        along = sum(a * b for a, b in zip(forward, normal))
        forward = _unit(tuple(v - along * n for v, n in zip(forward, normal)))
    else:
        horizontal = _unit(_cross((0, 1, 0), normal))
        up = _cross(normal, horizontal)
        lean = .94 * sin(8.7 * x + 3.6 * y + 6.1 * z) + rng.uniform(-.90, .90)
        rise = rng.uniform(.47, 1.05)
        if y < .39 and rng.random() < .73:
            rise = -rise
        forward = _unit(tuple(h * lean + u * rise for h, u in zip(horizontal, up)))
    across = _cross(forward, normal)
    split = rng.random() < .20
    length = rng.uniform(.106, .168) if split else rng.uniform(.071, .130)
    if forward[1] < -.25:
        length = min(length, (y - .055) / -forward[1])
    width = length * rng.uniform(.54, .80)
    lift = rng.uniform(.021, .041)

    def point(u, v, relief):
        return tuple(p + a * u * width + f * v * length + n * relief * lift
                     for p, a, f, n in zip(root, across, forward, normal))

    base = point(0, 0, -.19)
    ridge = point(rng.uniform(-.055, .055), .40, .79)
    tip = point(rng.uniform(-.093, .093), 1.0, rng.uniform(.57, 1.09))
    tone = round(1.90 + .6 * (y - .60) + .58 * sin(7 * x + 3 * y - 5 * z) + rng.uniform(-1.45, 1.45))
    tone = min(len(foliage) - 1, max(0, tone))
    mat = foliage[tone]
    for side in (-1, 1):
        fresh = foliage[min(tone + 1, len(foliage) - 1)] if rng.random() < .17 else mat
        lobe = point(side * rng.uniform(.41, .59), rng.uniform(.51, .68), rng.uniform(.20, .79))
        notch = point(side * rng.uniform(.18, .24), rng.uniform(.40, .49), rng.uniform(.10, .35))
        faces = [(mat, base, lobe, notch)]
        if split:
            faces.append((mat, base, notch, ridge))
            lobe = point(side * rng.uniform(.33, .45), rng.uniform(.75, .91), rng.uniform(.48, .98))
            inner = point(side * rng.uniform(.090, .145), rng.uniform(.62, .70), rng.uniform(.23, .49))
            faces.extend(((mat, ridge, notch, lobe), (fresh, ridge, lobe, inner), (fresh, ridge, inner, tip)))
        else:
            faces.append((fresh, base, notch, tip))
        for color, a, b, c in faces:
            if side < 0:
                b, c = c, b
            m.tri(color, a, b, c)


def _end(m, leaves, core, rng, side, rim):
    # A shallow convex cut on each plant closes its end as a standalone asset.
    # Neighbours share the rim while the domed caps sit inside each other's crowns.
    center = (side * (SNAP_X / 2 + .090), .680, .006)
    inner = [(side * (SNAP_X / 2 + .063 + .007 * sin(j * 2.1)),
              .680 + .53 * (y - .680), .006 + .53 * (z - .006)) for j, (_, y, z) in enumerate(rim)]
    areas, faces = [0.0], []
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        for a, b, c in ((rim[i], rim[j], inner[j]), (rim[i], inner[j], inner[i]), (inner[i], inner[j], center)):
            if side < 0:
                b, c = c, b
            vector = _cross(_sub(b, a), _sub(c, a))
            m._face(core[1], (a, b, c), [(p[2] / .60, -p[1] / .60) for p in (a, b, c)])
            areas.append(areas[-1] + sqrt(sum(v * v for v in vector)) / 2)
            faces.append((a, b, c, _unit(vector)))
    for index in range(26):
        pick = (index + rng.random()) / 26 * areas[-1]
        a, b, c, normal = faces[bisect_right(areas, pick) - 1]
        u = sqrt(rng.random())
        root = _mix(a, _mix(b, c, rng.random()), u)
        _spray(m, leaves, rng, root, normal)


def _stem(m, bark, nodes, radii, sides, rng, rooted=False):
    rings = []
    phase = rng.uniform(0, tau)
    furrows = [rng.uniform(.83, 1.17) for _ in range(sides)]
    for i, (p, radius) in enumerate(zip(nodes, radii)):
        axis = _unit(_sub(nodes[min(i + 1, len(nodes) - 1)], nodes[max(0, i - 1)]))
        if i == 0 and rooted:
            axis = (0, 1, 0)
        across = _unit(_cross((0, 0, 1), axis))
        other = _cross(axis, across)
        ring = []
        for k, groove in enumerate(furrows):
            angle = phase + tau * k / sides + i * .071
            flare = 1.28 if rooted and i == 0 and k % 2 == 0 else 1.0
            ring.append(tuple(pos + radius * groove * flare * (a * cos(angle) + b * sin(angle))
                              for pos, a, b in zip(p, across, other)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            m.quad(bark[1 if i % 3 == 1 else 0], a[i], a[j], b[j], b[i])
    for ring in (list(reversed(rings[0])), rings[-1]):
        for i in range(1, sides - 1):
            m.tri(bark[0], ring[0], ring[i], ring[i + 1])


def _branchlet(m, leaves, root, normal, lean, rise, rng):
    lateral = _unit(_cross((0, 1, 0), normal))
    upright = _cross(normal, lateral)
    aim = _unit(tuple(h * lean + u * rise for h, u in zip(lateral, upright)))
    width = _cross(aim, normal)
    length = rng.uniform(.194, .248)
    if aim[1] < -.25:
        length = min(length, (root[1] - .039) / -aim[1])

    def point(v, u=0, lift=0):
        arch = -.004 + .040 * sin(v * 2.2) + lift
        return tuple(p + a * v * length + w * u + n * arch for p, a, w, n in zip(root, aim, width, normal))

    def blade(start, tip, breadth, color):
        direction = _unit(_sub(tip, start))
        edge = _unit(_cross(direction, normal))
        mid = _mix(start, tip, .53)
        sides = [tuple(p + sign * breadth * w - .0035 * n for p, w, n in zip(mid, edge, normal))
                 for sign in (-1, 1)]
        m.tri(color, start, sides[1], tip)
        m.tri(color, start, tip, sides[0])

    blade(point(0), point(1), .0055, leaves[1])
    for level, spread in ((.09, .052), (.35, .045), (.59, .031)):
        for side in (-1, 1):
            tip = point(level + rng.uniform(.22, .39), side * spread * rng.uniform(.79, 1.28), rng.uniform(0, .011))
            blade(point(level), tip, .009, leaves[rng.choice((1, 2, 2, 3))])
            fork = _mix(point(level), tip, .46)
            blade(fork, point(level + .17, side * (spread + .010), .006), .005, leaves[2])


def _cone(m, bark, point, size, phase):
    x, y, z = point
    rings = []
    for dy, radius, twist in ((-.25, .48, 0), (.19, .49, .21)):
        rings.append([(x + size * radius * cos(phase + tau * i / 6 + twist), y + dy * size,
                       z + size * radius * sin(phase + tau * i / 6 + twist)) for i in range(6)])
    for i in range(6):
        j = (i + 1) % 6
        m.tri(bark[1], (x, y - size * .57, z), rings[0][i], rings[0][j])
        m.quad(bark[i % 2], rings[0][i], rings[1][i], rings[1][j], rings[0][j])
        m.tri(bark[0], (x, y + size * .53, z), rings[1][j], rings[1][i])


def build(m):
    rng = Random(247193)
    bark = [m.mat("Cypress grey cinnamon bark", "#665b4b", .96),
            m.mat("Cypress bark fissures", "#50483d", .97)]
    # At a 60 cm repeat the textured sprigs match the lengths of the outer shoots.
    core = [m.mat(name, shade, .97, finish="cypress") for name, shade in (
        ("Cypress inner twigs", "#688e64"), ("Cypress dense foliage", "#6d9368"),
        ("Cypress sheared growth", "#70996c"),
    )]
    leaves = [m.mat(name, shade, .85) for name, shade in (
        ("Cypress sheltered scales", "#3e5842"), ("Cypress old fans", "#49654a"),
        ("Cypress middle growth", "#53714e"), ("Cypress olive fans", "#5c7951"),
        ("Cypress fresh scale tips", "#67835a"),
    )]
    for i, (x, z) in enumerate(((-.837, -.033), (-.047, .050), (.792, -.015))):
        sway = (.025, -.036, .047)[i]
        _stem(m, bark, ((x, 0, z), (x + .004, .064, z + .009), (x + sway, .238, z),
                        (x + .55 * sway, .487, z - .022)), (.070, .052, .037, .017), 7, rng, True)
        for j, (dx, dz) in enumerate(((-.224, -.317), (.242, -.214), (.149, .322))):
            hand = 1 if i != 1 else -1
            dx *= hand
            h = .081 + j * .034 + rng.uniform(-.016, .016)
            elbow = (x + dx * .52, h + .067, z + dz * .59)
            _stem(m, bark, ((x + sway * .5, h, z), elbow, (x + dx, h + .250, z + dz)),
                  (.026, .019, .008), 5, rng)
            if j == i:
                _stem(m, bark, (elbow, (x + dx * 1.39, h + .150, z + dz * 1.13)),
                      (.012, .003), 4, rng)

    rings = [_section(i) for i in range(STATIONS + 1)]
    previous, following = _section(-1), _section(STATIONS + 1)
    normals = []
    for i, ring in enumerate(rings):
        left = previous if i == 0 else rings[i - 1]
        right = following if i == STATIONS else rings[i + 1]
        normals.append([_unit(_cross(_sub(ring[(j + 1) % len(ring)], ring[j - 1]), _sub(right[j], left[j])))
                        for j in range(len(ring))])
    distances = [0.0]
    for j in range(len(SECTION)):
        distances.append(distances[-1] + dist(SECTION[j], SECTION[(j + 1) % len(SECTION)]))
    for i in range(STATIONS):
        for j in range(len(SECTION)):
            k = (j + 1) % len(SECTION)
            a, b, c, d = (i, j), (i, k), (i + 1, k), (i + 1, j)
            for triangle in ((a, b, c), (a, c, d)):
                points = [rings[t][q] for t, q in triangle]
                face = _unit(_cross(_sub(points[1], points[0]), _sub(points[2], points[0])))
                lighting = [_unit(_mix(normals[t][q], face, .18)) for t, q in triangle]
                x, y, z = (sum(axis) / 3 for axis in zip(*points))
                growth = .40 * sin(8 * x + 1.8 * cos(7.7 * y + 4.6 * z)) + .44 * (y - .64) + rng.uniform(-.59, .59)
                tone = min(2, max(0, round(1 + growth)))
                uv = [(p[0] / .60, -distances[j if q == j else j + 1] / .60) for p, (_, q) in zip(points, triangle)]
                m._face(core[tone], points, uv, lighting)

    start = distances[SECTION.index(PROFILE[2])]
    stop = distances[SECTION.index(PROFILE[18])]
    for column in range(17):
        for row in range(14):
            station = (column + rng.uniform(.045, .955)) * STATIONS / 17
            i = int(station)
            s = start + (row + rng.uniform(.035, .965)) * (stop - start) / 14
            j = bisect_right(distances, s) - 1
            root, normal = _patch(rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j],
                                  station - i, (s - distances[j]) / (distances[j + 1] - distances[j]))
            _spray(m, leaves, rng, root, normal)
    _end(m, leaves, core, rng, -1, rings[0])
    _end(m, leaves, core, rng, 1, rings[-1])

    # Older, splayed branchlets reach below the sheared skirt. Others show the
    # scale foliage branching from a common stem at the shoulder and mid-height.
    for i, profile_index, lean, rise in ((2, 3, 1.1, -.58), (5, 5, -.8, .65), (8, 3, -1, -.72),
                                        (13, 6, 1, .53), (16, 3, .81, -.68), (1, 17, -.84, -.58),
                                        (7, 15, .95, .60), (12, 17, .98, -.75), (17, 14, -.86, .56)):
        j = SECTION.index(PROFILE[profile_index])
        p, n = _patch(rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j], .39, .24)
        _branchlet(m, leaves, p, n, lean, rise, rng)

    # A few persistent, roughly spherical cones amongst the older scale foliage.
    for i, profile_index, t in ((4, 5, .37), (4, 5, .61), (18, 15, .55)):
        j = SECTION.index(PROFILE[profile_index])
        p, n = _patch(rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j], t, .39)
        _cone(m, bark, tuple(a + .020 * b for a, b in zip(p, n)), rng.uniform(.026, .035), rng.random())
