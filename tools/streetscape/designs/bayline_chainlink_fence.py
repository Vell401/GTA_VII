"""Bayline. Vinyl-coated court mesh on marine-green terminal posts."""

from math import cos, dist, hypot, pi, sin, tau


TITLE = "Сетчатая ограда Bayline"
CATEGORY = "Ограждения и озеленение"
SNAP_X = 2.88
END = SNAP_X / 2
JOINT = .0003
FABRIC_X = 1.376
FABRIC_Z = -.036
LOW, HIGH = .086, 1.892
RAIL_Y = 1.925
POST_TOP = 2.004
COLUMNS, ROWS = 32, 20
WIRE = .00235
WEAVE = .0025

COLLIDERS = [
    ((0, (LOW + HIGH) / 2, FABRIC_Z), (2 * FABRIC_X + .018, HIGH - LOW, .015), 0),
    ((0, RAIL_Y, 0), (SNAP_X - .060, .043, .043), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend([
        ((_side * (END - .040), .022, 0), (.080, .044, .155), 0),
        ((_side * (END - .021), POST_TOP / 2, 0), (.042, POST_TOP, .082), 0),
    ])


def _tube(m, mat, a, b, radius, sides=8, caps=True):
    length = dist(a, b)
    dx, dy, dz = ((q - p) / length for p, q in zip(a, b))
    span = hypot(dx, dy)
    ux, uy = (-dy / span, dx / span) if span else (1, 0)
    v = (-dz * uy, dz * ux, dx * uy - dy * ux)
    normals = []
    for i in range(sides):
        c, s = cos(tau * i / sides), sin(tau * i / sides)
        normals.append((ux * c + v[0] * s, uy * c + v[1] * s, v[2] * s))
    lo, hi = [[tuple(x + radius * n for x, n in zip(point, normal))
               for normal in normals] for point in (a, b)]
    for i in range(sides):
        j = (i + 1) % sides
        m._face(mat, (lo[i], lo[j], hi[j], hi[i]),
                normals=(normals[i], normals[j], normals[j], normals[i]))
    if caps:
        m._face(mat, lo[::-1])
        m._face(mat, hi)


def _half_post(m, side, stations):
    # The two cut faces enclose the ends of a standalone asset. At a running
    # joint, opposing semicircles make one pipe and one flared concrete footing.
    rings = []
    for y, radius, _ in stations:
        rings.append([(side * (END - JOINT - radius * cos(a)), y, -side * radius * sin(a))
                      for a in (pi * (i / 8 - .5) for i in range(9))])
    for low, high, (_, _, mat) in zip(rings, rings[1:], stations):
        for i in range(len(low)):
            j = (i + 1) % len(low)
            m.quad(mat, low[i], high[i], high[j], low[j])
    m._face(stations[0][2], rings[0])
    m._face(stations[-1][2], rings[-1][::-1])


def _mesh(m, wire):
    pitch_x = 2 * FABRIC_X / COLUMNS
    pitch_y = (HIGH - LOW) / ROWS
    # Each complete diagonal is a single solid. Its mate lies one wire
    # diameter behind, so the two faces catch the light independently.
    for side in (-1, 1):
        z = FABRIC_Z + side * WEAVE
        for column in range(1 - ROWS, COLUMNS):
            low, high = max(0, -column), min(ROWS, COLUMNS - column)
            a, b = [(side * (-FABRIC_X + (column + row) * pitch_x),
                     LOW + row * pitch_y, z) for row in (low, high)]
            _tube(m, wire, a, b, WIRE, 4, caps=False)
    # The roll has a folded selvage at the top and bottom, without barbs.
    for i in range(1, COLUMNS):
        x = -FABRIC_X + pitch_x * i
        for y, rise in ((LOW, -.007), (HIGH, .007)):
            crest = (x + .002, y + rise, FABRIC_Z)
            for side in (-1, 1):
                _tube(m, wire, (x, y, FABRIC_Z + side * WEAVE), crest, WIRE, 4, caps=False)


def build(m):
    enamel = m.mat("Bayline eucalyptus stoving enamel", "#45635b", .55, .28)
    wire = m.mat("Bayline spruce wire jacket", "#536c61", .62, .09)
    zinc = m.mat("Bayline satin galvanizing", "#acb4a9", .55, .60)
    foot = m.mat("Bayline aggregate post socket", "#97978a", .89, finish="concrete")

    _mesh(m, wire)
    _tube(m, enamel, (-END + .035, RAIL_Y, 0), (END - .035, RAIL_Y, 0), .0215, 12)
    for side in (-1, 1):
        _half_post(m, side, ((0, .080, foot), (.016, .080, foot), (.044, .065, foot),
                             (.046, .041, zinc), (.052, .041, enamel), (1.958, .038, zinc),
                             (1.961, .043, zinc), (1.976, .043, zinc), (1.992, .034, zinc),
                             (2.002, .017, zinc), (POST_TOP, .006, zinc)))
        _tube(m, zinc, (side * (END - .099), RAIL_Y, 0),
              (side * (END - .033), RAIL_Y, 0), .026, 10)
        x = side * FABRIC_X
        m.box(zinc, (x, (HIGH + LOW) / 2, FABRIC_Z + .002), (.016, HIGH - LOW + .014, .006))
        for y in (.16, .69, 1.22, 1.80):
            _half_post(m, side, ((y - .009, .041, zinc), (y + .009, .041, zinc)))
            # The lug and the bolt head trap the flat vertical tension bar.
            m.box(zinc, (side * (END - .049), y, FABRIC_Z - .004), (.058, .017, .005))
            _tube(m, zinc, (x, y, FABRIC_Z - .009), (x, y, FABRIC_Z + .010), .0065, 6)

    # A continuous tension wire restrains the foot of the mesh.
    y = LOW + .068
    z = FABRIC_Z + .0047
    _tube(m, zinc, (-FABRIC_X, y, z), (FABRIC_X, y, z), .0030, 6)
    for i in (3, 9, 16, 23, 29):
        x = FABRIC_X * (2 * i / COLUMNS - 1)
        # Hand-twisted ties loop over the rail and return behind the fabric.
        tie = ((x + .004, HIGH - .012, FABRIC_Z - .004), (x + .002, RAIL_Y + .003, -.023),
               (x, RAIL_Y + .022, -.004), (x - .002, RAIL_Y + .012, .019),
               (x - .004, RAIL_Y - .014, .016), (x - .006, HIGH - .013, FABRIC_Z + .004))
        for a, b in zip(tie, tie[1:]):
            _tube(m, zinc, a, b, .0023, 4, caps=False)
