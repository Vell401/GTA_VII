"""Montara. Brush-painted pickets and a split newel for a coastal bungalow."""
from math import cos, sin, tau


TITLE = "Деревянная ограда Montara"
CATEGORY = "Ограждения и озеленение"
SNAP_X = 2.40

END = SNAP_X / 2
JOINT = .0008
POST = .062
PITCH = .1485
BOTTOM = .054
FRONT = -.052
BACK = -.027
RAILS = (.242, .682)


def _height(x):
    return .918 + .134 * (x / (7 * PITCH)) ** 2


# A walking capsule sees five shallow steps along the scalloped outline.
# Both stretchers and the two independently grounded half-newels have depth.
COLLIDERS = []
for _group in range(-2, 3):
    _x = _group * 3 * PITCH
    _top = _height(_x) - .021
    COLLIDERS.append(((_x, (_top + BOTTOM) / 2, (FRONT + BACK) / 2),
                      (3 * PITCH, _top - BOTTOM, BACK - FRONT), 0))
for _side in (-1, 1):
    COLLIDERS.append(((_side * (END - (POST + JOINT) / 2), .566, 0),
                      (POST - JOINT, 1.132, .120), 0))
for _y in RAILS:
    COLLIDERS.append(((0, _y, -.005), (2 * (END - POST), .077, .045), 0))


def _octagon(a0, a1, b0, b1, bevel):
    return ((a0 + bevel, b0), (a1 - bevel, b0), (a1, b0 + bevel),
            (a1, b1 - bevel), (a1 - bevel, b1), (a0 + bevel, b1),
            (a0, b1 - bevel), (a0, b0 + bevel))


def _grain(m, mat, points, along, across, phase):
    # The V direction of the shared wood finish follows the length of the timber.
    uv = [(p[across] / .93 + phase, -p[along] / 1.12 + .37 * phase)
          for p in points]
    m._face(mat, points, uv)


def _picket(m, paint, worn, x, index):
    crest = _height(x)
    pierced = index in (2, 7, 12)
    width = .053 if pierced else .0475
    # Each horizontal station gives the outer half-width and the central opening.
    stations = [(BOTTOM, width - .002, 0), (BOTTOM + .003, width, 0)]
    if pierced:
        stations.extend(((crest - .193, width, 0), (crest - .168, width, .012),
                         (crest - .162, width, .012), (crest - .136, width, 0)))
    stations.extend(((crest - .096, width, 0), (crest - .081, width - .011, 0),
                     (crest - .072, width - .011, 0),
                     (crest - .052, width - .004, 0), (crest - .032, width * .63, 0),
                     (crest - .007, .012, 0), (crest, .0045, 0)))
    rings = []
    for row, (y, w, hole) in enumerate(stations):
        trim = .002 if row == 0 else 0
        outline = _octagon(x - w, x + w, FRONT + trim, BACK - trim, min(.0022, w / 3))
        rings.append([(u, y, z) for u, z in outline])
    phase = (index * .38197) % 1
    for row, (a, b) in enumerate(zip(rings, rings[1:])):
        y0, _, slot0 = stations[row]
        y1, _, slot1 = stations[row + 1]
        for i in range(8):
            j = (i + 1) % 8
            if (slot0 or slot1) and i in (0, 4):
                sign = 1 if i == 0 else -1
                za, zb = a[i][2], b[i][2]
                _grain(m, paint, (a[i], b[i], (x - sign * slot1, y1, zb),
                                   (x - sign * slot0, y0, za)), 1, 0, phase)
                _grain(m, paint, ((x + sign * slot0, y0, za), (x + sign * slot1, y1, zb),
                                   b[j], a[j]), 1, 0, phase)
            else:
                exposed = index in (1, 9, 12) and i == 7 and crest - .064 < y0 < crest - .008
                _grain(m, worn if exposed else paint, (a[i], b[i], b[j], a[j]),
                       1, 2 if i in (2, 6) else 0, phase)
        if slot0 or slot1:
            for side in (-1, 1):
                x0, x1 = x + side * slot0, x + side * slot1
                wall = [(x0, y0, FRONT), (x1, y1, FRONT),
                        (x1, y1, BACK), (x0, y0, BACK)]
                _grain(m, paint, wall if side < 0 else wall[::-1], 1, 2, phase)
    m._face(paint, rings[0])
    m._face(paint, rings[-1][::-1])


def _newel(m, side, paint, moulding, copper):
    # Each module ends on one dressed half of a built-up post. The copper roof
    # rises toward the joint so the next half completes a single hipped cap.
    stations = ((0, POST, .060, paint), (1.042, POST, .060, paint),
                (1.045, .066, .064, moulding), (1.057, .066, .064, moulding),
                (1.062, .061, .059, paint), (1.075, .061, .059, paint),
                (1.080, .077, .076, moulding), (1.092, .077, .076, copper),
                (1.096, .079, .078, copper), (1.105, .079, .078, copper),
                (1.150, .007, .009, copper))
    rings = []
    for y, extent, depth, _ in stations:
        x0, x1 = sorted((side * (END - extent), side * (END - JOINT)))
        shape = _octagon(x0, x1, -depth, depth, min(.0022, (x1 - x0) / 4))
        rings.append([(x, y, z) for x, z in shape])
    for (a, b), (_, _, _, mat) in zip(zip(rings, rings[1:]), stations):
        for i in range(8):
            j = (i + 1) % 8
            _grain(m, mat, (a[i], b[i], b[j], a[j]), 1, 2 if i in (2, 6) else 0, .61)
    m._face(paint, rings[0])
    m._face(copper, rings[-1][::-1])


def _rail(m, paint, y):
    section = _octagon(y - .0385, y + .0385, BACK - .0005, .0175, .003)
    rings = [[(x, h, z) for h, z in section] for x in (-END + POST - .001, END - POST + .001)]
    a, b = rings
    for i in range(8):
        j = (i + 1) % 8
        _grain(m, paint, (a[i], a[j], b[j], b[i]), 0, 2 if i in (2, 6) else 1, y)
    m._face(paint, a[::-1])
    m._face(paint, b)


def _stud(m, mat, x, y, z, side, radius):
    cap = (x, y, z + side * .0016)
    ring = [(x + radius * cos(tau * i / 7), y + radius * sin(tau * i / 7), z)
            for i in range(7)]
    for i, point in enumerate(ring):
        other = ring[(i + 1) % len(ring)]
        m.tri(mat, cap, point if side > 0 else other, other if side > 0 else point)


def _runoff(m, mat, x, y, length, phase):
    # Short tannin trails start directly under individual nail heads.
    z = FRONT - .00055
    left, right = (x - .0021, y, z), (x + .0021, y, z)
    mid_l, mid_r = (x - .0008, y - length * .53, z), (x + .0016, y - length * .53, z)
    _grain(m, mat, (left, right, mid_r, mid_l), 1, 0, phase)
    _grain(m, mat, (mid_l, mid_r, (x + .0014, y - length, z)), 1, 0, phase)


def build(m):
    paint = [m.mat(name, shade, .76, finish="wood") for name, shade in (
        ("Montara warm oyster paint", "#e7dfc9"), ("Montara sun-faded oyster", "#eee6ce"),
        ("Montara shaded oyster", "#ded8c4"))]
    sage = m.mat("Montara sea sage posts", "#98aea0", .70, finish="wood")
    rail = m.mat("Montara eucalyptus rails", "#809789", .73, finish="wood")
    copper = m.mat("Montara weathered copper caps", "#5b8276", .58, .48)
    zinc = m.mat("Montara galvanized fixings", "#91988f", .56, .53)
    runoff = m.mat("Montara light tannin wash", "#c5b99c", .84, finish="wood")
    worn = m.mat("Montara exposed cedar edges", "#c7a982", .83, finish="wood")

    for side in (-1, 1):
        _newel(m, side, sage, paint[0], copper)
    for y in RAILS:
        _rail(m, rail, y)
        for side in (-1, 1):
            face = side * (END - POST)
            x = face - side * .026
            # Galvanized rail seat with a turned-up lip on the yard side.
            m.box(zinc, (x, y - .040, -.004), (.052, .003, .053))
            m.box(zinc, (x, y - .0215, .019), (.052, .035, .003))
            m.box(zinc, (face - side * .0015, y - .003, .025), (.003, .076, .015))
            _stud(m, zinc, x - side * .010, y - .019, .0206, 1, .004)
            _stud(m, zinc, side * (END - .032), y + .002, .0602, 1, .0065)

    tones = (0, 1, 0, 2, 0, 0, 1, 0, 2, 0, 1, 0, 0, 2, 0)
    for i, tone in enumerate(tones):
        x = (i - 7) * PITCH
        _picket(m, paint[tone], worn, x, i)
        for row, y in enumerate(RAILS):
            for side in (-1, 1):
                px = x + side * .025 + .001 * ((i + row) % 3 - 1)
                py = y + side * .0035 + .001 * ((2 * i + row) % 3 - 1)
                _stud(m, zinc, px, py, FRONT - .0002, -1, .0036)
                if side == 1 and (i + 4 * row) % 6 == 2:
                    _runoff(m, runoff, px, py - .0027, .042 + .004 * (i % 5), (i * .38197) % 1)
