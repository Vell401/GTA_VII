"""Three angled Valencia stands with replaceable frame pads and two locking heights."""

from math import cos, hypot, pi, radians, sin, tan, tau


TITLE = "Велопарковка Valencia"
CATEGORY = "Дорога и парковка"

ANGLE = 44.0
COS, SIN = cos(radians(ANGLE)), sin(radians(ANGLE))
STANDS = (-1.28, 0.0, 1.28)
LEG = .390
CROWN = .842
BENDS = (.168, .133)
TUBE = .026
PLATE_TOP = .014

# The diagonal locking stay rises gently from step-through to diamond frame height.
LOW_Y = .372
LOW_BEND = -.160
HIGH_BEND = .116
STAY_ANGLE = radians(29)
STAY_BEND = .085
SLOPE_START = LOW_BEND + STAY_BEND * sin(STAY_ANGLE)
SLOPE_Y = LOW_Y + STAY_BEND * (1 - cos(STAY_ANGLE))
HIGH_Y = SLOPE_Y + (HIGH_BEND - SLOPE_START) * tan(STAY_ANGLE)


def _point(stand, across, y, along):
    return (stand + across * COS + along * SIN, y, -across * SIN + along * COS)


def _shoulder(front, angle):
    """Local position and unit tangent, travelling up the street-facing leg."""
    if front:
        r = BENDS[0]
        return -LEG + r * (1 - cos(angle)), CROWN - r + r * sin(angle), sin(angle), cos(angle)
    r = BENDS[1]
    return LEG - r + r * sin(angle), CROWN - r * (1 - cos(angle)), cos(angle), -sin(angle)


def _stay_bend(lower, angle):
    if lower:
        s = LOW_BEND + STAY_BEND * sin(angle)
        y = LOW_Y + STAY_BEND * (1 - cos(angle))
    else:
        s = HIGH_BEND + STAY_BEND * (sin(STAY_ANGLE) - sin(angle))
        y = HIGH_Y + STAY_BEND * (cos(angle) - cos(STAY_ANGLE))
    return s, y, cos(angle), sin(angle)


def _stay_slope(s):
    return s, SLOPE_Y + (s - SLOPE_START) * tan(STAY_ANGLE), cos(STAY_ANGLE), sin(STAY_ANGLE)


def _colliders():
    boxes = []
    for stand in STANDS:
        def segment(a, b, radius):
            s1, y1, ds1, dy1 = a
            s2, y2, ds2, dy2 = b
            left = min(s1 - radius * abs(dy1), s2 - radius * abs(dy2))
            right = max(s1 + radius * abs(dy1), s2 + radius * abs(dy2))
            low = min(y1 - radius * abs(ds1), y2 - radius * abs(ds2))
            high = max(y1 + radius * abs(ds1), y2 + radius * abs(ds2))
            center = _point(stand, 0, (low + high) / 2, (left + right) / 2)
            boxes.append((center, (2 * radius, high - low, right - left), ANGLE))

        for front, s in ((True, -LEG), (False, LEG)):
            boxes.append((_point(stand, 0, PLATE_TOP / 2, s), (.166, PLATE_TOP, .090), ANGLE))
            arc = [_shoulder(front, t) for t in (0, pi / 4, pi / 2)]
            segment((s, PLATE_TOP, 0, 1), arc[0] if front else arc[-1], TUBE)
            segment(arc[0], arc[1], TUBE)
            segment(arc[1], arc[2], TUBE)
        segment(_shoulder(True, pi / 2), _shoulder(False, 0), .033)

        route = [(-LEG + .010, LOW_Y, 1, 0), _stay_bend(True, STAY_ANGLE),
                 _stay_slope(0), _stay_bend(False, STAY_ANGLE),
                 _stay_bend(False, 0), (LEG - .010, _stay_bend(False, 0)[1], 1, 0)]
        for a, b in zip(route, route[1:]):
            segment(a, b, .0215)
    return boxes


COLLIDERS = _colliders()


def _tube(m, stand, path, sides):
    """Sweep a circular section, retaining tangent-continuous normals at both shoulders."""
    circle = [(cos(tau * i / sides), sin(tau * i / sides)) for i in range(sides)]
    rings = []
    for s, y, ds, dy, radius, _ in path:
        rings.append([_point(stand, radius * c, y + radius * ds * v, s - radius * dy * v)
                      for c, v in circle])
    for k, (a, b) in enumerate(zip(path, path[1:])):
        slope = (b[4] - a[4]) / hypot(b[0] - a[0], b[1] - a[1])
        length = hypot(1, slope)
        normals = []
        for _, _, ds, dy, _, _ in (a, b):
            normals.append([_point(0, c / length, (ds * v - slope * dy) / length,
                                   (-dy * v - slope * ds) / length) for c, v in circle])
        low, high = rings[k:k + 2]
        for i in range(sides):
            j = (i + 1) % sides
            m._face(a[5], (low[i], low[j], high[j], high[i]),
                    normals=(normals[0][i], normals[0][j], normals[1][j], normals[1][i]))
    # Both ends terminate inside a mounting plate or a closed upright.


def _hoop(m, stand, enamel, rubber, stripe, weld):
    # A short weld toe flares over each mounting plate. Tape lies flush with the enamel.
    path = [(-LEG, y, 0, 1, r, mat) for y, r, mat in (
        (PLATE_TOP, .034, weld), (.019, .029, weld), (.026, TUBE, enamel),
        (.558, TUBE, stripe), (.565, TUBE, enamel), (.578, TUBE, stripe),
        (.608, TUBE, enamel))]
    path.extend((*_shoulder(True, pi * i / 10), TUBE, enamel) for i in range(6))

    # Moulded lips keep the edge of a frame away from the cushion ends.
    path.extend((s, CROWN, 1, 0, r, mat) for s, r, mat in (
        (-.175, TUBE, rubber), (-.169, .033, rubber), (-.158, .033, rubber),
        (-.154, .031, rubber), (.184, .031, rubber), (.188, .033, rubber),
        (.199, .033, rubber), (.205, TUBE, enamel)))
    path.extend((*_shoulder(False, pi * i / 8), TUBE, enamel) for i in range(5))
    path.extend((LEG, y, 0, -1, r, mat) for y, r, mat in (
        (.026, TUBE, weld), (.019, .029, weld), (PLATE_TOP, .034, weld)))
    _tube(m, stand, path, 12)


def _locking_stay(m, stand, steel, rubber):
    radius = .0165
    path = [(-LEG + .010, LOW_Y, 1, 0, radius, steel)]
    path.extend((*_stay_bend(True, STAY_ANGLE * i / 2), radius, steel) for i in range(3))
    path.extend((*_stay_slope(s), r, mat) for s, r, mat in (
        (-.086, radius, rubber), (-.081, .0215, rubber),
        (.079, .0215, rubber), (.084, radius, steel)))
    path.extend((*_stay_bend(False, STAY_ANGLE * i / 2), radius, steel) for i in (2, 1, 0))
    path.append((LEG - .010, _stay_bend(False, 0)[1], 1, 0, radius, steel))
    _tube(m, stand, path, 10)


def _mount(m, stand, s, plate, washer, screw):
    # A laser-cut obround has flat sides and rounded ends around the two fasteners.
    outline = []
    for shift, start in ((.038, -pi / 2), (-.038, pi / 2)):
        for i in range(5):
            angle = start + pi * i / 4
            outline.append((shift + .045 * cos(angle), .045 * sin(angle)))
    rings = [[_point(stand, n * scale, y, s + d * scale) for n, d in outline]
             for y, scale in ((0, 1), (.0115, 1), (PLATE_TOP, .960))]
    for low, high in zip(rings, rings[1:]):
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            m.quad(plate, low[i], high[i], high[j], low[j])
    for i in range(1, len(outline) - 1):
        m.tri(plate, rings[0][0], rings[0][i], rings[0][i + 1])
        m.tri(plate, rings[-1][0], rings[-1][i + 1], rings[-1][i])

    for n in (-.059, .059):
        x, _, z = _point(stand, n, 0, s)
        # The washer and the hex head seat directly against the surfaces below.
        for mat, radius, sides, y0, y1 in (
                (washer, .012, 8, PLATE_TOP, PLATE_TOP + .0026),
                (screw, .0096, 6, PLATE_TOP + .0026, PLATE_TOP + .010)):
            ring = [(x + radius * cos(tau * i / sides), z + radius * sin(tau * i / sides))
                    for i in range(sides)]
            low = [(u, y0, v) for u, v in ring]
            high = [(u, y1, v) for u, v in ring]
            for i in range(sides):
                j = (i + 1) % sides
                m.quad(mat, low[i], high[i], high[j], low[j])
            m._face(mat, list(reversed(high)))


def build(m):
    enamel = m.mat("Valencia burnt orange powder coat", "#BA694E", .42, .28)
    rubber = m.mat("Valencia graphite frame cushions", "#354342", .81)
    stripe = m.mat("Valencia warm ivory reflector", "#F2CAA0", .39, .16, .025)
    stay = m.mat("Valencia satin stainless stay", "#A9B6B4", .36, .72)
    plate = m.mat("Valencia passivated shoes", "#6F7F7D", .52, .60)
    screw = m.mat("Valencia zinc nickel fasteners", "#C0C9C2", .41, .67)
    for stand in STANDS:
        for foot in (-LEG, LEG):
            _mount(m, stand, foot, plate, stay, screw)
        _hoop(m, stand, enamel, rubber, stripe, plate)
        _locking_stay(m, stand, stay, rubber)
