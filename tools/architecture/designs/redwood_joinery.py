"""Redwood Joinery. A timber millwork shop with a through loading aisle."""

from math import cos, sin, sqrt, tau
from random import Random

from architecture.geometry import cross, normalized, subtract


TITLE = "Столярный цех Redwood"
CATEGORY = "Промзона"

FLOOR = .032
WALL_X = 9.60
WALL_Z = 12.50
EAVE = 5.45
FRONT = (0, -WALL_Z, 1, 0)
REAR = (0, WALL_Z, -1, 0)
EAST = (WALL_X, 0, 0, 1)
WEST = (-WALL_X, 0, 0, -1)
FRONT_GATE = (-5.35, 2.65, FLOOR, 4.65)
SIDE_GATE = (-2.60, 3.85, FLOOR, 4.69)
TRUSSES = (-12.15, -6.21, -.18, 5.95, 12.15)
PENDANTS = (
    ("Planer", -4.15, 3.94, -4.85, 1.65),
    ("Bench", 3.30, 4.18, -6.00, 1.40),
    ("Assembly", 2.35, 4.18, 5.76, 1.45),
)
PORCH_LAMP = (-1.35, 5.60, -13.13)


def _spot(name, x, y, z, energy, radius):
    half = sqrt(.5)
    return ({"name": f"Redwood {name} downlight", "translation": (x, y-.047, z),
             "rotation": (-half, 0, 0, half)},
            {"type": "spot", "color": (1, .77, .53), "intensity": energy, "range": radius,
             "spot": {"innerConeAngle": .47, "outerConeAngle": 1.08}})


LIGHTS = [_spot(name, x, y, z, energy, 8.0) for name, x, y, z, energy in PENDANTS]
LIGHTS.append(_spot("entry", *PORCH_LAMP, 1.30, 9.0))


def _point(face, u, y, d=0):
    x, z, tx, tz = face
    return x + tx*u + tz*d, y, z + tz*u - tx*d


def _panel(m, mat, face, a, b, low, high, inner, outer):
    m.box(mat, _point(face, (a+b)/2, (low+high)/2, (inner+outer)/2),
          (b-a, high-low, outer-inner), 90 if face[3] else 0)


def _skin(m, mat, face, a, b, low, high, d):
    m.quad(mat, _point(face, a, low, d), _point(face, a, high, d),
           _point(face, b, high, d), _point(face, b, low, d))


def _pitched_panel(m, mat, face, a, b, low, high_a, high_b, inner, outer):
    section = ((a, low), (a, high_a), (b, high_b), (b, low))
    front, back = ([_point(face, u, y, d) for u, y in section] for d in (outer, inner))
    m.quad(mat, *front)
    m.quad(mat, *reversed(back))
    for i in range(4):
        m.quad(mat, back[i-1], back[i], front[i], front[i-1])


def _floor_quad(m, mat, x0, x1, z0, z1, y=FLOOR+.003):
    m.quad(mat, (x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0))


def _tube(m, mat, path, radius, sides=14, reference=(0, 0, 1)):
    """Sweep pipe and collar rings along the centreline of the dust duct."""
    closed = sum((x-y)**2 for x, y in zip(path[0], path[-1])) < 1e-10
    rings = []
    normals = []
    for j, p in enumerate(path):
        before = path[-2 if closed and j == 0 else max(j-1, 0)]
        after = path[1 if closed and j == len(path)-1 else min(j+1, len(path)-1)]
        along = normalized(subtract(after, before))
        right = normalized(cross(reference, along))
        top = cross(along, right)
        ring_normals = []
        for i in range(sides):
            angle = tau*i/sides
            ring_normals.append(tuple(a*cos(angle)+b*sin(angle) for a, b in zip(right, top)))
        normals.append(ring_normals)
        rings.append([tuple(x+radius*n for x, n in zip(p, v)) for v in ring_normals])
    for j in range(len(rings)-1):
        for i in range(sides):
            k = (i+1) % sides
            m._face(mat, (rings[j][i], rings[j][k], rings[j+1][k], rings[j+1][i]),
                    normals=(normals[j][i], normals[j][k], normals[j+1][k], normals[j+1][i]))
    if not closed:
        for i in range(sides):
            k = (i+1) % sides
            m.tri(mat, path[0], rings[0][k], rings[0][i])
            m.tri(mat, path[-1], rings[-1][i], rings[-1][k])


def _roof_height(x):
    return 8.51 - .359*(abs(x)-1.29)


def _shell(m, rng):
    siding = [m.mat(f"Redwood weathered siding {i+1}", color, .86, finish="wood")
              for i, color in enumerate(("#a36b46", "#b67d50", "#bd8959", "#a97950", "#c39767"))]
    backing = m.mat("Redwood board joints and lining", "#79563b", .92, finish="wood")
    fir = m.mat("Redwood exposed old-growth framing", "#9b6b44", .80, finish="wood")
    trim = m.mat("Redwood oiled jambs", "#735038", .74, finish="wood")
    fresh_fir = m.mat("Redwood unfaded sash and bracing", "#c59a63", .76, finish="wood")
    foot = m.mat("Redwood aggregate stem wall", "#a69b86", .90, finish="concrete")
    iron = m.mat("Redwood blackened rail steel", "#454845", .62, .48)
    zinc = m.mat("Redwood eaves and fasteners zinc", "#7d8b86", .54, .52)
    green = m.mat("Redwood dark green flashing", "#425a4a", .52, .33)
    roof_colors = [m.mat(f"Redwood green seamed roofing {i+1}", color, .57, .32)
                   for i, color in enumerate(("#607759", "#5c7256", "#6b805f", "#62765b"))]
    glazing = [m.mat(f"Redwood dusty wired glass {i+1}", color, .34, .12, emission=.035, alpha=alpha)
               for i, (color, alpha) in enumerate((("#adcbca", .43), ("#c8d6ca", .59), ("#91b3b0", .37)))]

    def boards(face, a, b, low, top):
        count = max(1, round((b-a)/.33))
        step = (b-a)/count
        for i in range(count):
            left = a+i*step+.006
            right = a+(i+1)*step-.006
            if right <= left:
                continue
            plank = rng.choices(siding, weights=(2, 4, 4, 4, 1))[0]
            _pitched_panel(m, plank, face, left, right, low, top(left), top(right),
                           -.018, rng.uniform(.026, .044))

    def wall(face, extent, openings):
        start, end = -extent, extent
        # Every jamb is a cut in both the stem wall and the boarded wall.
        for level, top, mat in ((FLOOR, .48, foot), (.48, EAVE, backing)):
            split = [x for a, b, _, _ in openings for x in (a, b)]
            stations = sorted((start, end, *split))
            for a, b in zip(stations, stations[1:]):
                opening = next(((s, h) for u, v, s, h in openings if u <= (a+b)/2 <= v), None)
                spans = ((level, top),) if opening is None else (
                    (level, min(top, opening[0])), (max(level, opening[1]), top))
                for low, high in spans:
                    if high <= low:
                        continue
                    _panel(m, mat, face, a, b, low, high, -.28, .012 if mat == foot else 0)
                    if mat == backing:
                        boards(face, a, b, low, lambda _u: high)

    def sash(face, opening, columns, rows=2):
        a, b, low, high = opening
        _panel(m, trim, face, a-.11, b+.11, low-.12, low+.08, -.32, .13)
        _panel(m, fresh_fir, face, a-.14, b+.14, low-.035, low+.012, -.20, .158)
        _panel(m, trim, face, a-.10, b+.10, high-.055, high+.10, -.32, .10)
        for u in (a, b):
            _panel(m, trim, face, u-.085, u+.085, low+.07, high-.04, -.32, .092)
        for i in range(columns + 1):
            u = a + (b-a)*i/columns
            _panel(m, fresh_fir, face, u-.023, u+.023, low+.04, high-.027, -.16, -.082)
        for i in range(1, rows):
            y = low + (high-low)*i/rows
            _panel(m, fresh_fir, face, a+.051, b-.051, y-.023, y+.023, -.16, -.082)
        for i in range(columns):
            for j in range(rows):
                u, v = a+(b-a)*i/columns, a+(b-a)*(i+1)/columns
                lo, hi = low+(high-low)*j/rows, low+(high-low)*(j+1)/rows
                _skin(m, glazing[(2*i+j) % len(glazing)], face, u+.008, v-.008, lo+.014, hi-.009, -.118)

    def anchors(face, positions, d):
        for u, y in positions:
            _panel(m, iron, face, u-.05, u+.05, y-.057, y+.057, d-.015, d+.007)
            _panel(m, zinc, face, u-.020, u+.020, y-.020, y+.020, d+.006, d+.026)

    def portal(face, opening, leaves):
        a, b, low, high = opening
        for u in (a, b):
            _panel(m, trim, face, u-.125, u+.125, low, high+.23, -.65, .135)
            _panel(m, iron, face, u-.14, u+.14, low, low+.20, -.66, .146)
            anchors(face, ((u, .33), (u, high-.18)), .137)
        _panel(m, fir, face, a-.25, b+.25, high-.045, high+.278, -.68, .148)
        rail0, rail1 = leaves[0][0]-.10, leaves[-1][1]+.10
        _panel(m, trim, face, rail0, rail1, high+.078, high+.285, -.08, .163)
        _panel(m, iron, face, rail0, rail1, high+.150, high+.242, .153, .38)
        _panel(m, zinc, face, rail0, rail1, high+.220, high+.269, .218, .392)
        for u in (rail0+.33, a+.35, (a+b)/2, b-.31, rail1-.34):
            anchors(face, ((u, high+.18),), .373)

        for i, (left, right) in enumerate(leaves):
            bottom, top = .105, high+.046
            _panel(m, backing, face, left, right, bottom, top, .190, .306)
            count = round((right-left)/.29)
            for j in range(count):
                u = left+(right-left)*j/count+.005
                v = left+(right-left)*(j+1)/count-.005
                _panel(m, siding[(j+2*i+1) % len(siding)], face, u, v, bottom, top, .302, .347)
            for u in (left+.11, right-.11):
                _panel(m, fir, face, u-.085, u+.085, bottom, top, .333, .425)
            for y in (bottom+.11, bottom+1.53, top-.11):
                _panel(m, fir, face, left+.10, right-.10, y-.073, y+.073, .340, .427)
            corners = (left+.15, right-.15) if i == 0 else (right-.15, left+.15)
            for y0, y1 in ((bottom+.17, bottom+1.48), (bottom+1.66, top-.16)):
                m.beam(fresh_fir, _point(face, corners[0], y0, .391),
                       _point(face, corners[1], y1, .391), .094, .145)
            for u in (left+.32, right-.32):
                _panel(m, iron, face, u-.055, u+.055, top-.22, high+.217, .350, .494)
                anchors(face, ((u, top-.13),), .494)
            pull = right-.43 if i == 0 else left+.43
            for y in (1.11, 1.43):
                _panel(m, iron, face, pull-.055, pull+.055, y-.038, y+.038, .341, .495)
            _panel(m, iron, face, pull-.027, pull+.027, 1.11, 1.44, .474, .518)

    front_window = (7.12, 8.83, 1.63, 3.65)
    east_windows = ((-10.95, -8.13, 1.60, 3.67), (7.78, 11.30, 1.77, 3.84))
    west_windows = [(u-1.10, u+1.10, 2.22, 4.10) for u in (-9.48, -3.32, 3.00, 9.32)]
    rear_windows = [(-8.14, -4.62, 2.19, 3.94), (4.39, 8.16, 2.19, 3.94)]
    staff = (-.64, .62, FLOOR, 2.31)
    wall(FRONT, WALL_X, (FRONT_GATE, front_window))
    wall(REAR, WALL_X, (staff, *rear_windows))
    wall(EAST, WALL_Z-.281, (SIDE_GATE, *east_windows))
    wall(WEST, WALL_Z-.281, west_windows)
    for face, windows in ((FRONT, (front_window,)), (REAR, rear_windows),
                          (EAST, east_windows), (WEST, west_windows)):
        for opening in windows:
            sash(face, opening, 3 if opening[1]-opening[0] < 2.6 else 4)

    for face in (FRONT, REAR):
        for a, b in ((-WALL_X, -1.29), (-1.29, 1.29), (1.29, WALL_X)):
            height = lambda x: _roof_height(x)+.024
            _pitched_panel(m, backing, face, a, b, EAVE, height(a), height(b), -.28, 0)
            boards(face, a, b, EAVE, height)
        for u in (-WALL_X+.07, WALL_X-.07):
            _panel(m, trim, face, u-.073, u+.073, FLOOR, EAVE+.04, -.043, .088)
    portal(FRONT, FRONT_GATE, ((-9.49, -5.52), (2.82, 6.79)))
    portal(EAST, SIDE_GATE, ((-5.99, -2.76), (4.01, 7.24)))

    a, b, low, high = staff
    _panel(m, green, REAR, a, b, low, high, -.21, -.06)
    for u in (a, b):
        _panel(m, trim, REAR, u-.06, u+.06, low, high+.047, -.33, .075)
    _panel(m, trim, REAR, a-.065, b+.065, high-.04, high+.061, -.33, .084)
    _panel(m, iron, REAR, a+.13, a+.31, .99, 1.074, -.07, .045)
    _panel(m, iron, REAR, a+.13, a+.31, .99, 1.074, -.31, -.205)

    _panel(m, trim, FRONT, -4.65, 1.95, 6.03, 7.36, -.01, .122)
    _panel(m, green, FRONT, -4.55, 1.85, 6.12, 7.27, .112, .155)
    for y in (6.20, 7.19):
        _panel(m, fresh_fir, FRONT, -4.47, 1.77, y-.012, y+.012, .151, .176)
    m.sign("REDWOOD", _point(FRONT, -1.35, 6.87, .168), 5.48, .55, color="#f3e1b5")
    m.sign("MILLWORK AND JOINERY", _point(FRONT, -1.35, 6.40, .171), 4.96, .25, color="#e7cc9d")
    _panel(m, green, EAST, -1.10, 2.26, 5.08, 5.36, .033, .126)
    m.sign("LUMBER INTAKE", _point(EAST, .58, 5.22, .134), 3.13, .22, -90)

    def roof_slope(a, b, height, z0, z1, mat, thick):
        ya, yb = height(a), height(b)
        m.profile(mat, [(a, ya), (b, yb), (b, yb+thick), (a, ya+thick)], z0, z1)

    def cap_height(x):
        return 9.84+.333*(1.55-abs(x))

    for a, b in ((-10.11, -1.29), (1.29, 10.11)):
        stations = (-13.02, -7.46, -1.60, 4.39, 9.52, 13.02)
        for i, (z0, z1) in enumerate(zip(stations, stations[1:])):
            roof_slope(a, b, _roof_height, z0, z1, roof_colors[i % len(roof_colors)], .155)
        for i in range(37):
            z = -12.86 + .713*i
            m.beam(roof_colors[1+i % 3], (a, _roof_height(a)+.171, z),
                   (b, _roof_height(b)+.171, z), .062, .046)
        for z in (-13.03, 13.03):
            m.beam(green, (a, _roof_height(a)+.054, z), (b, _roof_height(b)+.054, z), .113, .228)
        # Roof boarding remains visible between the purlins inside the workshop.
        roof_slope(a+.055, b-.055, lambda x: _roof_height(x)-.083, -12.88, 12.88, fir, .082)

    for z0, z1 in ((-13.02, -11.94), (11.94, 13.02)):
        m.box(green, (0, 8.582, (z0+z1)/2), (2.606, .145, z1-z0))

    for face in ((-1.29, 0, 0, -1), (1.29, 0, 0, 1)):
        sash(face, (-11.96, 11.96, 8.80, 9.73), 16, 1)
        _panel(m, green, face, -12.02, 12.02, 8.505, 8.792, -.075, .121)
        _panel(m, fir, face, -12.01, 12.01, 9.75, 9.91, -.11, .13)
        for i in range(17):
            u = -11.96+23.92*i/16
            _panel(m, trim, face, u-.043, u+.043, 8.81, 9.72, -.078, .041)
    monitor_extent = 1.58
    for a, b in ((-monitor_extent, 0), (0, monitor_extent)):
        roof_slope(a, b, cap_height, -12.20, 12.20, roof_colors[2], .119)
        for i in range(33):
            z = -12.06+.747*i
            m.beam(roof_colors[0], (a, cap_height(a)+.126, z), (b, cap_height(b)+.126, z), .053, .038)
    m.box(green, (0, cap_height(0)+.122, 0), (.22, .099, 24.44))
    for face in ((0, -11.96, 1, 0), (0, 11.96, -1, 0)):
        for a, b in ((-1.29, 0), (0, 1.29)):
            _pitched_panel(m, fir, face, a, b, 8.55, cap_height(a), cap_height(b), -.095, .052)

    for side in (-1, 1):
        x = side*10.10
        m.box(trim, (x, 5.375, 0), (.159, .285, 26.09))
        m.box(green, (x+side*.108, 5.393, 0), (.20, .076, 26.10))
        m.box(green, (x+side*.198, 5.443, 0), (.056, .166, 26.13))
        for z in (-11.86, 11.80):
            _tube(m, zinc, ((x+side*.10, 5.45, z), (side*9.98, 5.10, z),
                            (side*9.76, 4.90, z), (side*9.76, .58, z),
                            (side*9.84, .35, z), (side*10.02, .24, z)), .068, 10)
            for y in (1.21, 3.34):
                m.box(iron, (side*9.75, y, z), (.205, .085, .184))

    for z in TRUSSES:
        m.beam(fir, (-9.40, 5.17, z), (9.40, 5.17, z), .263, .316)
        m.beam(trim, (-1.42, 8.42, z), (1.42, 8.42, z), .219, .271)
        m.beam(fir, (0, 5.14, z), (0, 8.45, z), .242, .267)
        for side in (-1, 1):
            x = side*9.35
            if side < 0 or not SIDE_GATE[0] < z < SIDE_GATE[1]:
                m.box(fir, (x, (5.41+FLOOR)/2, z), (.27, 5.41-FLOOR, .266))
                m.box(iron, (x, FLOOR+.13, z), (.302, .26, .298))
                m.beam(fir, (x, 4.05, z), (side*8.15, 5.18, z), .172, .212)
            m.beam(fir, (side*9.64, _roof_height(9.64)-.12, z), (side*1.29, 8.38, z), .245, .289)
            m.beam(fir, (side*.20, 5.17, z), (side*4.64, _roof_height(4.64)-.17, z), .166, .212)
            m.beam(fir, (side*4.64, 5.17, z), (side*4.64, _roof_height(4.64)-.17, z), .164, .186)
            m.beam(fir, (side*4.64, 5.17, z), (side*6.92, _roof_height(6.92)-.17, z), .152, .173)
        for x in (-4.65, 0, 4.65):
            for d in (-1, 1):
                m.box(iron, (x, 5.25, z+d*.154), (.245, .286, .043))
                for y in (5.165, 5.331):
                    m.box(zinc, (x, y, z+d*.178), (.064, .061, .031))

    for side in (-1, 1):
        m.box(fir, (side*9.35, 5.29, 0), (.254, .284, 24.51))
        for x in (1.32, 3.51, 5.70, 7.83, 9.53):
            m.beam(fir, (side*x, _roof_height(x)-.167, -12.86),
                   (side*x, _roof_height(x)-.167, 12.86), .135, .166)
        for i in range(16):
            z = -12.68+i*1.688
            m.beam(fir, (side*10.02, _roof_height(10.02)-.058, z), (side*1.30, 8.447, z), .089, .106)
    for x in (-1.30, 1.30):
        for z in (-11.80, -6.21, -.18, 5.95, 11.80):
            m.box(fir, (x, 9.15, z), (.133, 1.42, .142))

    # A worker can see the machined stock and the way out under the same lamps.
    shade = m.mat("Redwood pendant enamel", "#545c47", .45, .35)
    liner = m.mat("Redwood ivory spun lamp rim", "#d2c8a9", .37, .25)
    diffuser = m.mat("Redwood warm pendant diffusers", "#ffe2ac", .29, emission=.95)

    def pendant(x, y, z, radius):
        m.cyl(shade, (x, y+.149, z), radius, .197, 20, radius*.34)
        m.cyl(iron, (x, y+.256, z), radius*.30, .133, 14)
        m.cyl(liner, (x, y+.047, z), radius*1.016, .037, 20)
        m.cyl(diffuser, (x, y+.019, z), radius*.89, .027, 20)

    for _, x, y, z, _ in PENDANTS:
        pendant(x, y, z, .395)
        y_top = _roof_height(x)-.16
        m.cyl(iron, (x, (y+.32+y_top)/2, z), .020, y_top-y-.32, 10)
        m.beam(iron, (x-.52, y_top-.02, z), (x+.52, y_top-.02, z), .060, .075)
    x, y, z = PORCH_LAMP
    pendant(x, y, z, .365)
    _tube(m, iron, ((x, 5.94, -12.55), (x, 6.045, -12.73),
                    (x, 6.079, -12.93), (x, 6.042, z-.012), (x, y+.309, z)),
          .041, 10, reference=(1, 0, 0))
    _panel(m, iron, FRONT, x-.114, x+.114, 5.83, 6.05, -.042, .093)


def _slab(m, rng):
    concrete = m.mat("Redwood smooth aggregate shop slab", "#aca18e", .89, finish="concrete")
    repair = m.mat("Sign Redwood cured concrete repairs", "#9b8e79", .92, finish="concrete")
    notch = m.mat("Sign Redwood sawcut joints", "#7f7567", .95)
    ochre = m.mat("Sign Redwood worn floor paint", "#c7a355", .82)
    dust = [m.mat(f"Sign Redwood fine sawdust {i+1}", color, .95)
            for i, color in enumerate(("#b0a18a", "#bea98a", "#c5ad84"))]

    # One slab carries the shop and both approaches. Expansion joints and paint
    # are upward-facing quads, above the finish and outside the collision mesh.
    m.prism(concrete, [(-10.31, -14.37), (-10.02, -14.67), (10.02, -14.67), (10.30, -14.39),
                       (10.30, -10.77), (12.52, -10.77), (12.76, -10.53), (12.76, 5.78),
                       (12.46, 6.10), (10.30, 6.10), (10.30, 12.60), (9.98, 12.91),
                       (-10.04, 12.91), (-10.31, 12.65)], 0, FLOOR)
    for z in (-12.34, -6.17, .05, 6.05, 11.99):
        _floor_quad(m, notch, -10.00, 12.57 if -10.5 < z < 5.8 else 10.02, z-.009, z+.009)
    for x in (-7.15, -.57, 6.10):
        for z0, z1 in ((-14.36, -12.36), (-12.32, -6.19), (-6.15, .03),
                       (.07, 6.03), (6.07, 11.97), (12.01, 12.69)):
            _floor_quad(m, notch, x-.009, x+.009, z0, z1)
    for x0, x1, z0, z1 in ((-5.06, 2.34, -14.47, -12.39), (10.43, 12.62, -2.28, 3.50),
                           (1.39, 3.49, 5.29, 5.56), (-4.74, -3.60, -6.93, -6.31)):
        _floor_quad(m, repair, x0, x1, z0, z1, FLOOR+.002)
    for i in range(10):
        z = -13.91+i*1.14
        for x in (-2.43, .52):
            _floor_quad(m, ochre, x-.039, x+.039, z, z+.63)
    for i in range(9):
        x = 2.33+i*1.09
        for z in (-.96, 2.04):
            _floor_quad(m, ochre, x, x+.54, z-.038, z+.038)
    for x in (-6.02, -2.81):
        _floor_quad(m, ochre, x-.035, x+.035, -7.03, -6.42)
        _floor_quad(m, ochre, x-.035, x+.035, -2.40, -1.79)
    for z in (-7.00, -1.82):
        for x in (-6.02, -2.81):
            _floor_quad(m, ochre, x-.035 if x < -5 else x-.56,
                        x+.56 if x < -5 else x+.035, z-.033, z+.033, FLOOR+.0034)
    for x, z, width, length in ((-4.81, -6.04, 2.20, 1.65), (-7.56, 8.44, 1.73, 1.52),
                                (3.77, -4.31, 2.59, 1.20), (1.33, 4.12, 3.26, 1.53)):
        for _ in range(34):
            px, pz = x+rng.uniform(-width/2, width/2), z+rng.uniform(-length/2, length/2)
            w, l = rng.uniform(.020, .099), rng.uniform(.018, .127)
            _floor_quad(m, rng.choice(dust), px, px+w, pz, pz+l, FLOOR+.004)


def _shop(m, rng):
    iron = m.mat("Redwood shop blackened iron", "#434741", .65, .49)
    steel = m.mat("Redwood oiled work surfaces", "#a4a6a0", .43, .75)
    zinc = m.mat("Redwood galvanised dust duct", "#a6b0a7", .56, .57)
    duct_hardware = m.mat("Redwood duct bands and couplers", "#7f8c82", .46, .71)
    dark_green = m.mat("Redwood dark enamel machine casting", "#385845", .51, .38)
    green = m.mat("Redwood worn moss green machine enamel", "#5c8056", .49, .31)
    enamel = m.mat("Redwood faded ivory equipment plates", "#d2c28f", .52, .26)
    stop = m.mat("Redwood vermilion controls and clamps", "#9e4b36", .59, .25)
    rubber = m.mat("Redwood drive belt and dust hose rubber", "#343931", .89)
    support = m.mat("Redwood stained bench and pallet fir", "#976c44", .86, finish="wood")
    endgrain = m.mat("Redwood freshly sawn end grain", "#d4ad7e", .87, finish="wood")
    lumber = [m.mat(f"Redwood milled stock {i+1}", color, .82, finish="wood")
              for i, color in enumerate(("#cca16e", "#ddbb87", "#c89a64", "#b88657", "#e2c496"))]
    strap = m.mat("Redwood green lumber banding", "#46725d", .56, .42)

    def board(mat, x, y, z, length, width, height, along_z=False):
        # The grain follows the long axis. The square ends use a warmer cut.
        def place(a, b, c):
            if along_z:
                return (x+c, y+b, z-a)
            return (x+a, y+b, z+c)

        a, b, c = length/2, height/2, width/2
        outline = ((-b, -c), (-b, c), (b, c), (b, -c))
        for i in range(4):
            u, v = outline[i-1], outline[i]
            face = [place(-a, *u), place(a, *u), place(a, *v), place(-a, *v)]
            span = (width if u[0] == v[0] else height)/1.8
            grain = 1.4*x + .37*z + .62*y
            m._face(mat, face, ((0, grain-a/1.8), (0, grain+a/1.8),
                                (span, grain+a/1.8), (span, grain-a/1.8)))
        m.quad(endgrain, *(place(-a, *v) for v in outline))
        m.quad(endgrain, *(place(a, *v) for v in reversed(outline)))

    def bunk(x, z, base, length, depth, layers, along_z=False, bound=False):
        def point(u, y, v):
            return (x+v, y, z-u) if along_z else (x+u, y, z+v)

        def plank(mat, u, y, v, run, breadth, height):
            xx, yy, zz = point(u, y, v)
            board(mat, xx, yy, zz, run, breadth, height, along_z)

        def batten(mat, u, y, v, run, breadth, height):
            m.box(mat, point(u, y, v), (run, height, breadth), 90 if along_z else 0)

        y = base
        if bound:
            for u in (-length*.36, 0, length*.36):
                batten(support, u, y+.056, 0, .142, depth+.048, .112)
            y += .113
        count = round(depth/.21)
        breadth = depth/count
        for row in range(layers):
            height = .064 + .012*(row % 3)
            if bound and row in (3, 6):
                for u in (-length*.34, length*.34):
                    batten(support, u, y+.023, 0, .104, depth+.061, .046)
                y += .046
            for i in range(count):
                plank(rng.choice(lumber), rng.uniform(-.041, .041), y+height/2, (i+.5)*breadth-depth/2,
                      length-rng.uniform(0, .12), breadth-.010, height)
            y += height + .003
        if bound:
            for u in (-length*.31, length*.31):
                for v in (-depth/2-.014, depth/2+.014):
                    batten(strap, u, (base+y+.092)/2, v, .051, .012, y-base-.086)
                batten(strap, u, y+.002, 0, .051, depth+.039, .015)
        return y

    def rack(x, z, length, along_z):
        def point(u, y, v):
            return (x+v, y, z-u) if along_z else (x+u, y, z+v)

        for u in (-length/2, 0, length/2):
            for v in (-.51, .51):
                m.box(iron, point(u, 1.74, v), (.092, 3.40, .092))
                m.box(iron, point(u, .078, v), (.19, .092, .19))
            for level in (.28, 1.19, 2.10, 2.99):
                m.beam(iron, point(u, level, -.58), point(u, level, .58), .086, .11)
        for u, v in ((-length/2, 0), (0, length/2)):
            m.beam(iron, point(u, .27, -.52), point(v, 3.34, -.52), .050, .065)
        for level in (.28, 1.19, 2.10, 2.99):
            for v in (-.52, .52):
                m.beam(iron, point(-length/2, level, v), point(length/2, level, v), .088, .102)
            xx, _, zz = point(0, 0, 0)
            bunk(xx, zz, level+.055, length-(.46 if level != 2.99 else 1.16),
                 .93 if level < 2 else .65, 4 if level < 2 else 3, along_z)

    rack(-8.57, -5.69, 5.92, True)
    rack(-8.57, 3.91, 4.81, True)
    rack(-4.99, 10.46, 5.09, False)
    rack(5.31, 10.52, 4.83, False)
    lower_bunk = bunk(6.78, -13.65, FLOOR, 3.86, 1.04, 9, bound=True)
    bunk(6.69, -13.64, lower_bunk+.008, 3.32, .94, 4, bound=True)
    bunk(11.13, -7.86, FLOOR, 3.52, 1.17, 7, along_z=True, bound=True)

    def bench(x, z, width, depth, tool_side=True):
        for dx in (-width*.41, width*.41):
            for dz in (-depth*.36, depth*.36):
                m.box(support, (x+dx, (FLOOR+.89)/2, z+dz), (.125, .89-FLOOR, .123))
            m.box(support, (x+dx, .40, z), (.108, .123, depth*.85))
        m.box(support, (x, .36, z+.22), (width*.89, .111, .123))
        m.box(support, (x, .46, z), (width*.88, .082, depth*.67))
        for dz in (-depth*.36, depth*.36):
            m.box(support, (x, .804, z+dz), (width*.97, .119, .108))
        for i in range(4):
            board(lumber[i], x, .903, z+depth*(i-1.5)/4, width, depth/4-.006, .111)
        for i in range(5):
            m.box(iron, (x+width*(i-2)/6, .959, z-depth*.38), (.055, .004, .076))

        if tool_side:
            xx, zz = x-width*.31, z-depth/2
            m.box(iron, (xx, .815, zz-.114), (.288, .207, .244))
            m.box(stop, (xx, .908, zz-.189), (.364, .148, .091))
            m.box(steel, (xx, .981, zz-.19), (.357, .041, .073))
            _tube(m, steel, ((xx-.219, .774, zz-.26), (xx+.209, .833, zz-.26)), .022, 10)
        for i in range(3):
            board(lumber[(i+2) % 5], x+width*.21, .980+i*.043, z+.05, width*.42-.08*i, .236, .039)
        m.box(steel, (x-.163, .969, z+.248), (.332, .017, .045))
        m.box(steel, (x-.320, .970, z+.144), (.052, .021, .257))
        m.box(stop, (x-.198, .991, z-.149), (.248, .069, .084), 16)
        m.box(steel, (x-.024, .979, z-.196), (.185, .035, .043), 16)

    bench(4.06, -4.89, 2.91, 1.02)
    bench(1.50, 4.34, 3.08, 1.06, False)
    bench(6.66, 7.72, 2.66, .90)

    for x in (1.73, 3.71):
        z = -8.67
        m.box(support, (x, .799, z), (.132, .134, .414))
        for dx in (-1, 1):
            for dz in (-1, 1):
                m.beam(support, (x+dx*.33, FLOOR+.027, z+dz*.37),
                       (x+dx*.050, .81, z+dz*.166), .102, .096)
            m.beam(support, (x+dx*.210, .36, z-.285), (x+dx*.210, .36, z+.285), .07, .092)
    for i in range(3):
        board(lumber[i], 2.69, .900, -8.98+.30*i, 3.27-.13*i, .262, .067)
    for x in (1.48, 3.84):
        m.box(stop, (x, .955, -8.65), (.084, .072, .995))
        m.box(iron, (x, .87, -9.18), (.103, .202, .091))

    # The planer is assembled around the open infeed and outfeed throat.
    cx, cz = -4.15, -4.52
    m.box(iron, (cx, FLOOR+.119, cz), (2.12, .238, 1.465))
    for x in (cx-.7, cx+.70):
        m.box(dark_green, (x, .65, cz), (.27, .99, 1.223))
        m.box(green, (x, .71, cz-.16), (.195, .93, 1.18))
        for z in (cz-.51, cz+.51):
            m.cyl(steel, (x, .264, z), .062, .046, 10)
    m.box(dark_green, (cx, .411, cz), (1.62, .349, .993))
    housing = [(-.98, 1.36), (-.98, 1.61), (-.80, 1.78), (-.53, 1.92),
               (.50, 1.92), (.78, 1.79), (.97, 1.61), (.97, 1.36)]
    m.profile(green, [(cx+x, y) for x, y in housing], cz-.50, cz+.50)
    m.box(dark_green, (cx, 1.348, cz), (1.93, .123, .939))
    m.box(enamel, (cx, 1.628, cz-.514), (.643, .161, .044))
    m.sign("BAY 36", (cx, 1.628, cz-.542), .55, .136, color="#344734")
    for x in (cx-.82, cx+.82):
        for y in (1.47, 1.62):
            m.box(steel, (x, y, cz-.511), (.054, .051, .04))

    m.box(dark_green, (cx, .929, cz), (1.756, .102, 3.429))
    m.box(steel, (cx, .998, cz), (1.541, .056, 3.49))
    for z in (cz-1.58, cz-1.28, cz-.94, cz+.92, cz+1.24, cz+1.57):
        _tube(m, steel, ((cx-.701, 1.043, z), (cx+.701, 1.043, z)), .052, 12)
    for x in (cx-.765, cx+.765):
        m.box(green, (x, 1.082, cz), (.085, .141, 3.428))
        for z in (cz-1.50, cz+1.50):
            m.beam(green, (x*.92+cx*.08, .364, cz+(z-cz)*.35), (x, .91, z), .092, .114)
    board(lumber[1], cx+.073, 1.138, cz-.88, 2.57, .354, .080, True)

    # Side-mounted belt cover, adjustment wheel and a rigid operator control pod.
    m.box(green, (cx-.99, .83, cz+.22), (.351, 1.09, .70))
    _tube(m, dark_green, ((cx-1.06, .829, cz+.33), (cx-1.24, .829, cz+.33)), .345, 20)
    m.box(green, (cx+.920, .665, cz+.26), (.398, .725, .655))
    for j in range(5):
        m.box(iron, (cx+1.124, .55+.063*j, cz+.24), (.023, .025, .385))
    xx, yy, zz = cx+1.085, 1.61, cz+.05
    _tube(m, steel, ((cx+.89, yy, zz), (xx+.164, yy, zz)), .047, 12)
    wheel = [(xx+.134, yy+.225*cos(tau*i/20), zz+.225*sin(tau*i/20)) for i in range(21)]
    _tube(m, iron, wheel, .032, 10, reference=(1, 0, 0))
    for i in range(3):
        angle = tau*i/3
        m.beam(steel, (xx+.134, yy, zz), (xx+.134, yy+.202*cos(angle), zz+.202*sin(angle)), .047)
    _tube(m, iron, ((xx+.105, yy+.225, zz), (xx+.314, yy+.225, zz)), .039, 10)
    m.box(iron, (cx+1.08, 1.17, cz-.57), (.213, .33, .239))
    m.box(enamel, (cx+1.196, 1.18, cz-.57), (.026, .254, .205))
    _tube(m, stop, ((cx+1.201, 1.23, cz-.58), (cx+1.265, 1.23, cz-.58)), .046, 12)
    _tube(m, green, ((cx+1.201, 1.13, cz-.57), (cx+1.244, 1.13, cz-.57)), .033, 12)

    # The drop crosses to the overhead header and terminates at the cyclone.
    duct_x, pipe_y, cyclone_z = -7.63, 3.90, 8.54
    m.cyl(dark_green, (cx, 1.954, cz+.10), .253, .159, 16, .172)
    _tube(m, zinc, ((cx, 2.00, cz+.10), (cx, 3.37, cz+.10), (cx-.052, 3.59, cz+.10),
                    (cx-.21, 3.79, cz+.10), (cx-.49, pipe_y, cz+.10), (duct_x, pipe_y, cz+.10)), .134)
    for j in range(7):
        m.cyl(rubber, (cx, 2.10+j*.049, cz+.10), .162, .027, 16)
    m.cyl(duct_hardware, (cx, 2.44, cz+.10), .153, .069, 16)
    m.cyl(duct_hardware, (cx, 3.26, cz+.10), .150, .075, 16)
    _tube(m, zinc, ((duct_x, pipe_y, -8.82), (duct_x, pipe_y, 7.83),
                    (duct_x, 3.79, 8.21), (duct_x, 3.56, cyclone_z), (duct_x, 3.20, cyclone_z)),
          .198, reference=(1, 0, 0))
    for z in (-8.74, -6.21, cz+.10, -.18, 3.60, 5.95, 7.82):
        _tube(m, duct_hardware, ((duct_x, pipe_y, z-.034), (duct_x, pipe_y, z+.034)),
              .221, reference=(1, 0, 0))
    for z in (-6.21, -.18, 5.95):
        for dx in (-.184, .184):
            m.box(iron, (duct_x+dx, 4.59, z), (.035, 1.03, .04))
        m.box(iron, (duct_x, 4.093, z), (.461, .055, .072))

    m.cyl(zinc, (duct_x, 2.819, cyclone_z), .591, 1.03, 24)
    m.cyl(zinc, (duct_x, 1.960, cyclone_z), .204, .673, 24, .591)
    for y in (2.32, 3.29):
        m.cyl(duct_hardware, (duct_x, y, cyclone_z), .615, .080, 24)
    for dx in (-.51, .51):
        for dz in (-.50, .50):
            m.beam(iron, (duct_x+dx*1.32, FLOOR, cyclone_z+dz*1.31),
                   (duct_x+dx, 2.37, cyclone_z+dz), .076, .089)
    m.cyl(green, (duct_x, .752, cyclone_z), .446, 1.43, 24)
    for y in (.16, .31, 1.19, 1.415):
        m.cyl(duct_hardware, (duct_x, y, cyclone_z), .467, .065, 24)
    _tube(m, iron, ((duct_x, 1.433, cyclone_z), (duct_x, 1.659, cyclone_z)), .224, 18)

    # Offcuts and tools hang near the finishing bench clear of the doorway.
    x, z = 7.88, 7.81
    m.box(support, (x, .36, z), (.81, .656, .73))
    for j in range(7):
        length = rng.uniform(.54, 1.31)
        xx, zz = x+rng.uniform(-.31, .31), z+rng.uniform(-.28, .27)
        m.beam(rng.choice(lumber), (xx, .67, zz), (xx+.09, .67+length, zz-.06), .075, .136)
    for xx in (5.63, 7.68):
        m.box(support, (xx, 1.71, 8.112), (.097, 1.60, .106))
    m.box(support, (6.66, 1.95, 8.064), (2.24, 1.11, .118))
    for j in range(5):
        xx = 5.86+.386*j
        m.box(steel, (xx, 2.067, 7.984), (.055, .354, .042), 9*(j-2))
        m.box(stop if j % 2 else iron, (xx, 1.842, 7.979), (.103, .182, .073))
    m.sign("HAND TOOLS", (6.66, 2.38, 7.991), 1.55, .116, color="#f0d7a8")


def build(m):
    rng = Random(317)
    _slab(m, rng)
    _shell(m, rng)
    _shop(m, rng)
