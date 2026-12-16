"""Cinder Point, a brick turbine hall with two tapered boiler chimneys."""

from itertools import pairwise
from math import cos, pi, sin, sqrt, tau
from types import SimpleNamespace
from typing import NamedTuple

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "ТЭЦ Cinder Point"
CATEGORY = "Промзона"

WEST, EAST, SOUTH, NORTH = -13.58, 13.58, -7.54, 7.54
EAVE = 12.28
GRADE = .15
FRONT = (0, SOUTH, 1, 0)
BACK = (0, NORTH, -1, 0)
GABLE = (EAST, 0, 0, 1)
WEST_END = (WEST, 0, 0, -1)
ANNEX_FRONT = (0, -11.02, 1, 0)
ANNEX_EAST = (-8.38, 0, 0, 1)
ANNEX_WEST = (-17.73, 0, 0, -1)

PENDANTS = ((9.18, 8.13, -4.67), (3.45, 8.13, -4.62), (-3.81, 8.13, -4.44),
            (-9.34, 8.13, -3.35), (8.47, 8.18, 4.12), (-3.46, 8.18, 4.32),
            (-9.36, 8.22, 3.40))
ENTRY_LAMP = (-14.99, 2.98, -11.44)
_DOWN = sqrt(.5)
LIGHTS = [
    ({"name": f"Cinder Point pendant {number}", "translation": (x, y-.16, z),
      "rotation": (-_DOWN, 0, 0, _DOWN)},
     {"type": "spot", "color": (1.0, .77, .49), "intensity": 3.3, "range": 12.0,
      "spot": {"innerConeAngle": .43, "outerConeAngle": 1.03}})
    for number, (x, y, z) in enumerate(PENDANTS, 1)
]
LIGHTS.append(
    ({"name": "Cinder Point staff entrance", "translation": ENTRY_LAMP,
      "rotation": (-_DOWN, 0, 0, _DOWN)},
     {"type": "spot", "color": (1.0, .82, .58), "intensity": 1.8, "range": 7.0,
      "spot": {"innerConeAngle": .40, "outerConeAngle": 1.02}}))


class Arch(NamedTuple):
    center: float
    radius: float
    sill: float
    spring: float
    rise: float


class Door(NamedTuple):
    center: float
    width: float
    head: float
    rolling: bool = False


def _materials(m):
    return SimpleNamespace(
        brick=m.mat("Cinder Point pressed red brick", "#a9654e", .87, finish="brick"),
        annex=m.mat("Cinder Point russet service brick", "#9d5e46", .88, finish="brick"),
        relief=m.mat("Cinder Point deep fired brick", "#8e503d", .87, finish="brick"),
        rust_brick=m.mat("Cinder Point iron-rich brick", "#a65b43", .86, finish="brick"),
        brick_high=m.mat("Cinder Point kiln orange arch brick", "#be7a58", .83, finish="brick"),
        brick_mid=m.mat("Cinder Point orange arch brick", "#ae6a4e", .85, finish="brick"),
        mortar=m.mat("Cinder Point mortar in arch joints", "#6f5848", .92),
        coping=m.mat("Cinder Point vitrified coping", "#736159", .72, .12, finish="brick"),
        stack=m.mat("Cinder Point chimney brick", "#a1604c", .90, finish="brick"),
        stack_dark=m.mat("Cinder Point sooted crown brick", "#674c43", .94, finish="brick"),
        stack_lime=m.mat("Cinder Point whitewashed chimney", "#e0d7c3", .89, finish="brick"),
        concrete=m.mat("Cinder Point aggregate plinth", "#aba18e", .89, finish="concrete"),
        floor=m.mat("Cinder Point paved yard", "#aaa395", .91, finish="concrete"),
        concrete_dark=m.mat("Cinder Point damp concrete", "#817e71", .94, finish="concrete"),
        groove=m.mat("Cinder Point dark pavement joint", "#766e5f", .94),
        iron=m.mat("Cinder Point black riveted steel", "#394347", .63, .28),
        sash=m.mat("Cinder Point blue-grey steel sashes", "#4b5c60", .49, .31),
        steel=m.mat("Cinder Point lead-grey structural steel", "#626b6a", .57, .43),
        zinc=m.mat("Cinder Point galvanized pipe lagging", "#a5a9a0", .48, .55),
        zinc_dark=m.mat("Cinder Point weathered pipe saddles", "#757c78", .59, .42),
        trim=m.mat("Cinder Point zinc roof flashing", "#798989", .54, .33),
        roof=tuple(m.mat(f"Cinder Point standing seam zinc {index}", color, .64, .29)
                   for index, color in enumerate(("#546971", "#667a7f", "#697a7a", "#5b6d74"), 1)),
        glass=(
            m.mat("Cinder Point clear grey wired glass", "#7d9ca0", .21, .08, alpha=.34),
            m.mat("Cinder Point smoke grey wired glass", "#536e75", .24, .12, alpha=.43),
            m.mat("Cinder Point pale replacement panes", "#a5b9b5", .29, .10, alpha=.46),
        ),
        entry=m.mat("Cinder Point green-gray service doors", "#627471", .58, .26),
        panel=m.mat("Cinder Point olive generator enamel", "#767f63", .54, .24),
        turbine=m.mat("Cinder Point blue turbine enamel", "#537177", .53, .33),
        bronze=m.mat("Cinder Point copper and heat tint", "#91674c", .59, .44),
        rubber=m.mat("Cinder Point graphite seals", "#2f3431", .79, .04),
        yellow=m.mat("Cinder Point safety ochre", "#d9a538", .58, .21),
        paint=m.mat("Cinder Point lane marking ochre", "#bd984f", .90),
        cream=m.mat("Cinder Point ivory dial enamel", "#ded5b4", .59, .11),
        lamp=m.mat("Cinder Point warm opal glass", "#ffedc5", .25, emission=1.0),
    )


def _block(m, mat, x0, x1, y0, y1, z0, z1):
    m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))


def _point(face, u, y, d=0):
    x, z, tx, tz = face
    return x+tx*u+tz*d, y, z+tz*u-tx*d


def _panel(m, mat, face, a, b, low, high, inner, outer):
    m.box(mat, _point(face, (a+b)/2, (low+high)/2, (inner+outer)/2),
          (b-a, high-low, outer-inner), 90 if face[3] else 0)


def _skin(m, mat, face, a, b, low, high, d):
    m.quad(mat, _point(face, a, low, d), _point(face, a, high, d),
           _point(face, b, high, d), _point(face, b, low, d))


def _section(m, mat, face, outline, inner, outer):
    ring, cap = polygon(outline)
    front, back = ([_point(face, u, y, d) for u, y in ring] for d in (outer, inner))
    for a, b, c in cap:
        m.tri(mat, front[c], front[b], front[a])
        m.tri(mat, back[a], back[b], back[c])
    for i in range(len(ring)):
        m.quad(mat, front[i-1], front[i], back[i], back[i-1])


def _arch_points(arch, step, count, trim=0):
    angle = pi*step/count
    return (arch.center-(arch.radius+trim)*cos(angle), arch.spring+(arch.rise+trim)*sin(angle))


def _arch_band(m, mat, face, arch, inner, outer, d0, d1, count=18, joint=0.0):
    if not joint:
        inside = [_arch_points(arch, step, count, inner) for step in range(count+1)]
        outside = [_arch_points(arch, step, count, outer) for step in range(count, -1, -1)]
        _section(m, mat, face, inside+outside, d0, d1)
        return
    for i in range(count):
        a, b = i+joint, i+1-joint
        outline = [_arch_points(arch, step, count, trim)
                   for step, trim in ((a, inner), (b, inner), (b, outer), (a, outer))]
        material = mat[i % len(mat)] if isinstance(mat, tuple) else mat
        _section(m, material, face, outline, d0, d1)


def _arch_window(m, c, face, arch, columns, index):
    center, radius, sill, spring, rise = arch
    left, right = center-radius, center+radius
    _arch_band(m, c.mortar, face, arch, -.015, .30, -.15, .076, count=15)
    _arch_band(m, (c.brick_mid, c.brick_high, c.brick_mid, c.rust_brick), face,
               arch, -.012, .302, .067, .163, count=15, joint=.052)
    key = [_arch_points(arch, step, 15, trim)
           for step, trim in ((7.12, -.014), (7.88, -.014), (7.97, .35), (7.03, .35))]
    _section(m, c.brick_high, face, key, .143, .196)
    for a, b in ((left-.205, left+.012), (right-.012, right+.205)):
        _panel(m, c.rust_brick, face, a, b, sill+.04, spring, -.18, .092)
    _panel(m, c.concrete, face, left-.22, right+.22, sill-.14, sill+.014, -.36, .212)
    _panel(m, c.coping, face, left-.17, right+.17, sill-.19, sill-.128, -.25, .143)

    def crown(u):
        distance = abs(u-center)
        if distance >= radius-1e-9:
            return spring
        return spring+rise*sqrt(1-(distance/radius)**2)

    rows = round((spring-sill)/1.07)
    y_steps = [sill+(spring-sill)*i/rows for i in range(rows+1)]
    x_steps = [left+2*radius*i/columns for i in range(columns+1)]
    for i, (a, b) in enumerate(pairwise(x_steps)):
        for j, (low, high) in enumerate(pairwise(y_steps)):
            tint = (i*13+j*23+index*17) % 31
            glass = c.glass[1 if tint in (4, 8, 21, 28) else 2 if tint in (2, 15, 25) else 0]
            _skin(m, glass, face, a, b, low, high, -.355)
        xs = [a, *(a+(b-a)*step/5 for step in range(1, 5)), b]
        ring, cap = polygon([(a, spring), (b, spring), *((u, crown(u)) for u in reversed(xs))])
        points = [_point(face, u, y, -.355) for u, y in ring]
        for p, q, r in cap:
            m.tri(c.glass[(i+index) % 3 if i == 1 else 0], points[r], points[q], points[p])

    for i, u in enumerate(x_steps):
        width = .108 if i in (0, columns) else .070
        _panel(m, c.sash, face, u-width/2, u+width/2, sill+.012, crown(u)+.015, -.403, -.225)
    for j, y in enumerate(y_steps):
        rail = .108 if j in (0, rows) else .065
        _panel(m, c.sash, face, left, right, y-rail/2, y+rail/2, -.41, -.244)
    upper = spring+.47*rise
    span = radius*sqrt(1-.47**2)
    _panel(m, c.sash, face, center-span, center+span, upper-.032, upper+.032, -.409, -.245)
    _arch_band(m, c.sash, face, arch, -.087, .016, -.419, -.212)


def _door(m, c, face, door):
    u, width, head, rolling = door
    a, b = u-width/2, u+width/2
    _panel(m, c.iron, face, a, b, GRADE, head, -.45, -.29)
    _panel(m, c.entry, face, a+.071, b-.071, GRADE+.05, head-.089, -.288, -.213)
    for x in (a, b):
        _panel(m, c.steel, face, x-.051, x+.051, GRADE, head+.038, -.302, -.102)
    _panel(m, c.rust_brick, face, a-.15, b+.15, head, head+.17, -.10, .088)
    _panel(m, c.concrete, face, a-.112, b+.112, GRADE, GRADE+.058, -.43, .408)
    if rolling:
        for y in range(1, 13):
            top = GRADE+(head-GRADE)*y/13
            _panel(m, c.steel, face, a+.086, b-.086, top-.023, top+.032, -.218, -.172)
    else:
        _panel(m, c.zinc_dark, face, b-.168, b-.092, .99, 1.08, -.216, -.143)
        _panel(m, c.iron, face, b-.217, b-.108, 1.018, 1.042, -.147, -.083)
        _panel(m, c.sash, face, a+.162, b-.162, 1.69, head-.23, -.213, -.17)
        _skin(m, c.glass[1], face, a+.202, b-.202, 1.73, head-.27, -.167)


def _elevation(m, c, face, start, end, windows, columns, doors):
    depth = -.56
    cursor = start
    plinth_runs = []
    for bay, arch in enumerate(windows):
        left, right = arch.center-arch.radius, arch.center+arch.radius
        _panel(m, c.brick, face, cursor, left, GRADE, EAVE, depth, 0)
        plinth_runs.append((cursor, left))
        door = doors.get(bay)
        if door:
            a, b = door.center-door.width/2, door.center+door.width/2
            for u, v in ((left, a), (b, right)):
                _panel(m, c.brick, face, u, v, GRADE, arch.sill, depth, 0)
                plinth_runs.append((u, v))
            _panel(m, c.brick, face, a, b, door.head, arch.sill, depth, 0)
            _door(m, c, face, door)
        else:
            _panel(m, c.brick, face, left, right, GRADE, arch.sill, depth, 0)
            plinth_runs.append((left, right))
        outline = [_arch_points(arch, i, 30) for i in range(31)]+[(right, EAVE), (left, EAVE)]
        _section(m, c.brick, face, outline, depth, 0)
        _arch_window(m, c, face, arch, columns[bay], bay+len(windows))
        cursor = right
    _panel(m, c.brick, face, cursor, end, GRADE, EAVE, depth, 0)
    plinth_runs.append((cursor, end))
    for a, b in plinth_runs:
        _panel(m, c.concrete, face, a, b, GRADE, .59, -.035, .109)
        _panel(m, c.concrete_dark, face, a, b, GRADE, .246, .104, .12)

    piers = [start+.36]+[(a.center+b.center)/2 for a, b in pairwise(windows)]+[end-.36]
    for p in piers:
        _panel(m, c.annex, face, p-.265, p+.265, .55, 11.75, -.02, .285)
        _panel(m, c.brick_mid, face, p-.170, p+.170, 1.04, 11.54, .266, .326)
        _panel(m, c.concrete, face, p-.333, p+.333, GRADE, .62, -.025, .372)
        for y, width, projection in ((.63, .61, .328), (10.91, .55, .348), (11.54, .61, .369)):
            _panel(m, c.relief, face, p-width/2, p+width/2, y, y+.10, .092, projection)
    for bottom, top, projection, material in (
            (11.76, 11.85, .222, c.relief), (11.96, 12.055, .309, c.brick_mid),
            (12.07, 12.182, .387, c.coping), (12.184, 12.25, .413, c.coping)):
        _panel(m, material, face, start-.16, end+.16, bottom, top, -.03, projection)
    span = end-start-.67
    for i in range(round(span/.555)+1):
        u = start+.33+i*span/round(span/.555)
        _panel(m, c.relief, face, u-.089, u+.089, 11.853, 11.96, .098, .20)


def _vent(m, c, face, center, width, sill, head, d=.015):
    a, b = center-width/2, center+width/2
    _panel(m, c.iron, face, a-.066, b+.066, sill-.065, head+.065, d-.074, d+.046)
    count = round((head-sill)/.115)
    for i in range(count):
        y = sill+(i+.5)*(head-sill)/count
        _panel(m, c.zinc_dark, face, a, b, y-.025, y+.024, d+.039, d+.084)
    for u in (a-.033, b+.033):
        _panel(m, c.sash, face, u-.038, u+.038, sill, head, d-.017, d+.091)


def _gable(m, c, face, stepped):
    ridge = [(-7.76, 12.63), (-6.89, 12.63), (-6.89, 13.26), (-5.25, 13.82),
             (-5.25, 14.047), (-3.47, 14.65), (-3.47, 14.86), (0, 15.96)]
    ridge += [(-u, y) for u, y in reversed(ridge[:-1])]
    if not stepped:
        ridge = [(-7.76, 12.31), (0, 15.15), (7.76, 12.31)]
    outline = [(-7.76, EAVE-.018), (7.76, EAVE-.018), *reversed(ridge)]
    _section(m, c.brick, face, outline, -.32, .133)
    for (a, y), (b, h) in pairwise(ridge):
        m.beam(c.coping, _point(face, a, y+.015, .034), _point(face, b, h+.015, .034), .431, .115)
        m.beam(c.brick_mid, _point(face, a, y-.141, .132), _point(face, b, h-.141, .132), .119, .06)
    _vent(m, c, face, 0, .48, 13.42, 14.35, .168)
    _panel(m, c.rust_brick, face, -.385, .385, 14.38, 14.545, .064, .218)
    _panel(m, c.concrete, face, -.371, .371, 13.25, 13.37, .074, .251)


def _roof_panels(m, c, start, end, z0, z1, y0, y1, layout, ridge=True):
    span = end-start
    count = round(span/.86)
    for i in range(count):
        x = start+span*(i+.5)/count
        color = layout[(i*5+i//7) % len(layout)]
        m.beam(c.roof[color], (x, y0, z0), (x, y1, z1), span/count, .158)
    for i in range(count+1):
        x = start+span*i/count
        m.beam(c.trim, (x, y0+.099, z0), (x, y1+.099, z1), .039, .048)
    m.beam(c.trim, (start-.033, y0+.025, z0), (end+.033, y0+.025, z0), .089, .151)
    if ridge:
        m.beam(c.trim, (start-.033, y1+.025, z1), (end+.033, y1+.025, z1), .089, .151)


def _monitor(m, c, start, end, half_span, sill, eave):
    width = end-start
    for side in (-1, 1):
        face = (0, side*half_span, -side, 0)
        a, b = sorted((-side*start, -side*end))
        _panel(m, c.trim, face, a, b, sill-.49, sill+.008, -.048, .052)
        columns = round(width/.70)
        for i in range(columns):
            u, v = a+width*i/columns, a+width*(i+1)/columns
            _skin(m, c.glass[1 if i % 5 == 0 else 0], face, u, v, sill, eave, .002)
            _panel(m, c.sash, face, u-.043, u+.043, sill-.012, eave+.045, -.049, .061)
        _panel(m, c.sash, face, b-.048, b+.032, sill-.012, eave+.045, -.049, .061)
        for y in (sill, (sill+eave)/2, eave):
            _panel(m, c.sash, face, a, b, y-.046, y+.046, -.051, .059)
        _roof_panels(m, c, start-.19, end+.19, side*(half_span+.17), 0,
                     eave+.094, eave+.68, (1, 3, 0, 3, 1, 3, 2), ridge=side > 0)
    for x, orientation in ((start, -1), (end, 1)):
        face = (x, 0, 0, orientation)
        _section(m, c.roof[1], face, [(-half_span, sill-.38), (half_span, sill-.38),
                                      (half_span, eave+.07), (0, eave+.62),
                                      (-half_span, eave+.07)], -.072, .039)
        _vent(m, c, face, 0, .78, sill+.10, eave-.065, .054)


def _roof(m, c):
    for side in (-1, 1):
        _roof_panels(m, c, WEST-.25, EAST+.019, side*7.92, 0, 12.365, 15.045,
                     (0, 3, 1, 0, 2, 3, 0, 1, 3), ridge=side > 0)
        z = side*7.98
        m.beam(c.zinc_dark, (WEST-.29, 12.36, z), (EAST+.04, 12.36, z), .145, .143)
    _monitor(m, c, -2.63, 10.77, 1.93, 14.94, 16.07)
    _monitor(m, c, -11.42, -5.02, 1.60, 14.84, 15.68)
    for x, z, y in ((-3.63, 3.04, 14.03), (11.98, 3.34, 13.94), (-12.48, -1.05, 14.69)):
        m.cyl(c.zinc_dark, (x, y+.37, z), .24, .69, 16, .205)
        m.cyl(c.iron, (x, y+.72, z), .333, .099, 16, .242)
        m.cyl(c.trim, (x, y+.032, z), .34, .11, 16, .293)


def _annex(m, c):
    start, end, rear, front = -17.73, -8.38, -7.52, -11.02
    head, rear_head = 3.90, 4.68
    door = Door(-14.99, 1.12, 2.37)
    cursor = start
    windows = (-16.58, -13.49, -11.80, -10.11)
    for u in (windows[0], door.center, *windows[1:]):
        half = door.width/2 if u == door.center else .47
        a, b = u-half, u+half
        _panel(m, c.annex, ANNEX_FRONT, cursor, a, GRADE, head, -.35, 0)
        _panel(m, c.concrete, ANNEX_FRONT, cursor, a, GRADE, .43, -.025, .097)
        if u == door.center:
            _panel(m, c.annex, ANNEX_FRONT, a, b, door.head, head, -.35, 0)
            _door(m, c, ANNEX_FRONT, door)
        else:
            _panel(m, c.annex, ANNEX_FRONT, a, b, GRADE, 1.39, -.36, 0)
            _panel(m, c.annex, ANNEX_FRONT, a, b, 2.48, head, -.36, 0)
            _panel(m, c.concrete, ANNEX_FRONT, a, b, GRADE, .43, -.025, .097)
            _panel(m, c.concrete, ANNEX_FRONT, a-.086, b+.086, 1.278, 1.407, -.23, .102)
            _panel(m, c.rust_brick, ANNEX_FRONT, a-.084, b+.084, 2.48, 2.59, -.012, .094)
            _skin(m, c.glass[0], ANNEX_FRONT, a, b, 1.39, 2.48, -.242)
            for x in (a+.029, u, b-.029):
                _panel(m, c.sash, ANNEX_FRONT, x-.036, x+.036, 1.39, 2.48, -.249, -.123)
            for y in (1.42, 1.905, 2.442):
                _panel(m, c.sash, ANNEX_FRONT, a, b, y-.036, y+.036, -.249, -.113)
        cursor = b
    _panel(m, c.annex, ANNEX_FRONT, cursor, end, GRADE, head, -.35, 0)
    _panel(m, c.concrete, ANNEX_FRONT, cursor, end, GRADE, .43, -.025, .097)
    for face, direction in ((ANNEX_EAST, 1), (ANNEX_WEST, -1)):
        _section(m, c.annex, face, [(direction*front, GRADE), (direction*rear, GRADE),
                                     (direction*rear, rear_head), (direction*front, head)], -.36, 0)
        a, b = sorted((direction*front, direction*rear))
        _panel(m, c.concrete, face, a, b, GRADE, .46, -.029, .104)
    _block(m, c.annex, start, WEST, GRADE, rear_head, rear-.33, rear)
    _roof_panels(m, c, start-.19, end+.21, front-.28, rear+.069, head+.03, rear_head+.09,
                 (3, 0, 3, 2, 0, 2, 3, 1))
    _panel(m, c.relief, ANNEX_FRONT, start-.022, end+.021, 3.67, 3.77, -.046, .145)
    _vent(m, c, ANNEX_WEST, 9.32, 1.25, 1.20, 2.16)
    _vent(m, c, ANNEX_EAST, -10.07, .81, .78, 1.41)
    _panel(m, c.iron, ANNEX_FRONT, -15.777, -14.203, 2.49, 2.79, 0, .081)
    m.sign("CINDER POINT", (-14.99, 2.642, front-.089), 1.45, .186, color="#e3d8b8")
    x, y, z = ENTRY_LAMP
    m.beam(c.iron, (x, y+.191, front+.015), (x, y+.139, z), .061)
    m.cyl(c.iron, (x, y+.064, z), .147, .118, 16, .072)
    m.cyl(c.lamp, (x, y+.009, z), .115, .027, 16)


def _yard(m, c):
    _block(m, c.floor, -18.44, 18.20, 0, GRADE, -12.33, 12.95)
    _block(m, c.concrete_dark, WEST+.36, EAST-.36, GRADE-.01, GRADE+.025, SOUTH+.35, NORTH-.35)
    for x in (-16.8, -12.51, -8.23, -3.98, .87, 5.13, 9.50, 13.71, 17.50):
        for z0, z1 in ((-12.31, -7.62), (7.65, 12.93)):
            _block(m, c.groove, x-.012, x+.012, GRADE+.001, GRADE+.008, z0, z1)
    for z in (-11.55, -8.02, 8.29, 11.62):
        _block(m, c.groove, -18.42, 18.18, GRADE+.001, GRADE+.010, z-.012, z+.012)
    for x, z in ((3.15, -11.56), (13.11, -11.56), (-4.2, 11.67), (9.13, 11.67), (16.71, 6.35)):
        _block(m, c.iron, x-.41, x+.41, GRADE, GRADE+.018, z-.151, z+.151)
        for i in range(9):
            u = x+(i-4)*.084
            _block(m, c.zinc_dark, u-.023, u+.023, GRADE+.018, GRADE+.026, z-.126, z+.126)
    for x, z in ((-15.69, -11.65), (-14.28, -11.65), (-7.92, -10.69),
                 (-1.71, 8.22), (1.65, 8.22), (15.36, -2.10), (17.09, -2.10)):
        m.cyl(c.iron, (x, GRADE+.025, z), .119, .050, 12)
        m.cyl(c.yellow, (x, GRADE+.466, z), .069, .91, 12, .062)
        m.cyl(c.iron, (x, GRADE+.719, z), .071, .10, 12)


def _offset(point, direction, length):
    return tuple(p+d*length for p, d in zip(point, direction))


def _circle(center, axis, reference, radius, count):
    across = normalized(cross(reference, axis))
    up = cross(axis, across)
    normals = [tuple(a*cos(tau*i/count)+b*sin(tau*i/count) for a, b in zip(across, up))
               for i in range(count)]
    return [_offset(center, normal, radius) for normal in normals], normals


def _tube(m, mat, points, radius, reference, segments=16, caps=(True, True)):
    along = [normalized(subtract(b, a)) for a, b in pairwise(points)]
    axes = [along[0], *(normalized(tuple(x+y for x, y in zip(a, b))) for a, b in pairwise(along)), along[-1]]
    rings = [_circle(p, axis, reference, radius, segments) for p, axis in zip(points, axes)]
    for (low, n0), (high, n1) in pairwise(rings):
        for j in range(segments):
            i = j-1
            m._face(mat, (low[i], low[j], high[j], high[i]), normals=(n0[i], n0[j], n1[j], n1[i]))
    if caps[0]:
        for j in range(segments):
            m.tri(mat, points[0], rings[0][0][j], rings[0][0][j-1])
    if caps[1]:
        for j in range(segments):
            m.tri(mat, points[-1], rings[-1][0][j-1], rings[-1][0][j])


def _axial(m, mat, center, axis, radius, length, count=16, caps=(True, True)):
    reference = (0, 0, 1) if abs(axis[2]) < .95 else (0, 1, 0)
    _tube(m, mat, [_offset(center, axis, -length/2), _offset(center, axis, length/2)],
          radius, reference, count, caps)


def _quarter(center, a, b):
    return [tuple(o+x*cos(pi*i/16)+y*sin(pi*i/16) for o, x, y in zip(center, a, b))
            for i in range(9)]


def _flange(m, c, center, axis, radius):
    _axial(m, c.zinc_dark, _offset(center, axis, -.061), axis, radius+.082, .098, caps=(True, False))
    _axial(m, c.rubber, center, axis, radius+.077, .035, caps=(False, False))
    face = _offset(center, axis, .058)
    _axial(m, c.zinc, face, axis, radius+.081, .084, caps=(False, True))
    reference = (0, 0, 1) if abs(axis[2]) < .95 else (0, 1, 0)
    bolts, _ = _circle(face, axis, reference, radius+.044, 8)
    for p in bolts:
        _axial(m, c.iron, _offset(p, axis, .053), axis, .023, .039, 6, caps=(False, True))


def _rail(m, c, a, b, deck, height=1.03, ends=True):
    length = sqrt((b[0]-a[0])**2+(b[1]-a[1])**2)
    post_count = max(1, round(length/1.26))
    posts = range(post_count+1) if ends else range(1, post_count)
    for i in posts:
        x, z = (p+(q-p)*i/post_count for p, q in zip(a, b))
        m.beam(c.yellow, (x, deck, z), (x, deck+height+.03, z), .052)
    for level in (.48, height):
        m.beam(c.yellow, (a[0], deck+level, a[1]), (b[0], deck+level, b[1]), .057, .069)


def _landing(m, c, x0, x1, z0, z1, y):
    _block(m, c.iron, x0, x1, y-.16, y, z0, z1)
    _block(m, c.zinc_dark, x0+.082, x1-.082, y-.017, y+.014, z0+.092, z1-.092)
    for i in range(round((z1-z0)/.19)):
        z = z0+.15+i*.19
        m.beam(c.steel, (x0+.118, y+.019, z), (x1-.118, y+.019, z), .035, .022)
    for x in (x0+.17, x1-.17):
        for z in (z0+.23, z1-.23):
            m.box(c.concrete, (x, GRADE+.095, z), (.385, .19, .39))
            m.beam(c.iron, (x, GRADE+.17, z), (x, y-.06, z), .119)
        m.beam(c.steel, (x, GRADE+.22, z0+.27), (x, y-.15, z1-.28), .079)
    x = (x0+x1)/2
    step_width = 1.06
    _rail(m, c, (x0, z0), (x-step_width/2, z0), y)
    _rail(m, c, (x+step_width/2, z0), (x1, z0), y)
    _rail(m, c, (x0, z1), (x1, z1), y)
    for side in (x0, x1):
        _rail(m, c, (side, z0), (side, z1), y, ends=False)

    count = round((y-GRADE)/.174)
    rise = (y-GRADE)/count
    heel = z0-(count-1)*.278
    for i in range(count-1):
        z = heel+i*.278
        top = GRADE+(i+1)*rise
        _block(m, c.zinc_dark, x-step_width/2, x+step_width/2, top-.068, top, z, z+.285)
        _block(m, c.yellow, x-step_width/2, x+step_width/2, top-.024, top+.006, z-.006, z+.024)
    for side in (x-step_width/2+.033, x+step_width/2-.033):
        m.beam(c.iron, (side, GRADE+.096, heel), (side, y-.081, z0+.133), .078, .198)
        for i in (0, (count-1)//2, count-1):
            local_y, z = GRADE+(i+1)*rise, heel+i*.278
            m.beam(c.yellow, (side, local_y-.059, z), (side, local_y+1.01, z), .052)
        for level in (.465, 1.0):
            m.beam(c.yellow, (side, GRADE+rise+level, heel), (side, y+level, z0), .059)


def _outside_pipes(m, c):
    x, z, y, bend = 12.20, -9.43, 3.49, 1.15
    elbow = _quarter((x-bend, y-bend, z), (bend, 0, 0), (0, bend, 0))
    _tube(m, c.zinc, [(x, .31, z), *elbow, (-8.46, y, z)], .408, (0, 0, 1), 22)
    m.box(c.concrete, (x, GRADE+.15, z), (1.21, .3, 1.24))
    for location in (.61, 1.94):
        _flange(m, c, (x, location, z), (0, 1, 0), .408)
    for location in (-8.19, -6.21, -1.79, 3.03, 7.62, 10.71):
        _flange(m, c, (location, y, z), (1, 0, 0), .408)
    for support in (-6.89, -.98, 6.7):
        m.box(c.concrete, (support, .289, z), (.53, .28, .50))
        m.box(c.iron, (support, 1.728, z), (.141, 2.74, .178))
        m.box(c.zinc_dark, (support, 3.075, z), (.342, .158, .45))
        m.beam(c.steel, (support, 3.12, z+.164), (support, 2.81, SOUTH-.065), .082)

    for x, z, head, r, bend in ((17.10, 6.89, 8.61, .361, 1.16), (14.69, 2.61, 7.08, .286, .82)):
        elbow = _quarter((x-bend, head-bend, z), (bend, 0, 0), (0, bend, 0))
        _tube(m, c.zinc, [(x, .40, z), *elbow, (EAST-.17, head, z)], r, (0, 0, 1), 18)
        m.box(c.concrete, (x, .34, z), (2*r+.326, .382, 2*r+.426))
        for band in (.68, 2.12, 4.61, head-bend-.25):
            _flange(m, c, (x, band, z), (0, 1, 0), r)
        _flange(m, c, (EAST+.248, head, z), (1, 0, 0), r)
        m.beam(c.steel, (EAST+.13, 4.61, z), (x, 4.61, z), .146)
    _landing(m, c, 14.49, 16.91, .39, 6.32, 1.53)

    _landing(m, c, -10.99, -8.65, 10.05, 12.22, 1.12)
    for x, z in ((-10.63, 8.74), (-8.97, 8.74)):
        elbow = _quarter((x, 2.7, z-.72), (0, 0, .72), (0, .72, 0))
        _tube(m, c.zinc_dark, [(x, .44, z), *elbow, (x, 3.42, NORTH-.14)], .178, (1, 0, 0), 16)
        m.box(c.concrete, (x, .298, z), (.54, .295, .54))
        _flange(m, c, (x, 3.42, NORTH+.29), (0, 0, 1), .178)
    for face, drops in ((FRONT, (-7.92, 8.27)), (BACK, (-13.03, -2.63, 7.92, 13.02)), (GABLE, (-7.22,))):
        for p in drops:
            path = [_point(face, p, y, d) for y, d in ((.554, .25), (1.05, .13),
                                                       (10.98, .13), (11.57, .39), (12.36, .44))]
            reference = (1, 0, 0) if face[2] else (0, 0, 1)
            _tube(m, c.bronze, path, .061, reference, 10)
            for y in (1.56, 4.19, 7.7, 10.38):
                _panel(m, c.iron, face, p-.092, p+.092, y-.046, y+.046, -.011, .22)


def _radial(x, y, z, radius, angle):
    return x+radius*cos(angle), y, z+radius*sin(angle)


def _chimney_band(m, mat, x, z, bottom, top, r0, r1, tiles, inward=False):
    sides = 48
    slope = (r0-r1)/(top-bottom)
    for i in range(sides):
        a, b = tau*i/sides, tau*(i+1)/sides
        corners = (_radial(x, bottom, z, r0, a), _radial(x, top, z, r1, a),
                   _radial(x, top, z, r1, b), _radial(x, bottom, z, r0, b))
        u, v = tiles*i/sides, tiles*(i+1)/sides
        uv = ((u, -bottom/2), (u, -top/2), (v, -top/2), (v, -bottom/2))
        sign = -1 if inward else 1
        n0, n1 = (normalized((sign*cos(t), sign*slope, sign*sin(t))) for t in (a, b))
        normals = (n0, n0, n1, n1)
        if inward:
            corners, uv, normals = tuple(reversed(corners)), tuple(reversed(uv)), tuple(reversed(normals))
        m._face(mat, corners, uv, normals)


def _chimney_walk(m, c, x, y, z, radius, ladder):
    start, end = ladder+.205, ladder+tau-.205
    angles = [start+(end-start)*i/16 for i in range(17)]
    inner, outer = radius+.023, radius+.685
    rim = [_radial(x, y, z, outer, a) for a in angles]
    root = [_radial(x, y, z, inner, a) for a in angles]
    for i in range(len(angles)-1):
        m.quad(c.steel, root[i], root[i+1], rim[i+1], rim[i])
        m.beam(c.iron, rim[i], rim[i+1], .089, .081)
    for i, angle in enumerate(angles):
        at = _radial(x, y, z, outer-.048, angle)
        m.beam(c.zinc_dark, _offset(at, (0, 1, 0), -.06), _offset(at, (0, 1, 0), .926), .041)
        if i % 2 == 0:
            m.beam(c.iron, _radial(x, y-.61, z, radius+.014, angle), at, .073)
    for height in (.437, .91):
        for a, b in pairwise(angles):
            m.beam(c.zinc_dark, _radial(x, y+height, z, outer-.047, a),
                   _radial(x, y+height, z, outer-.047, b), .046)
    for angle in (angles[0], angles[-1]):
        m.beam(c.yellow, _radial(x, y+.91, z, inner+.091, angle),
               _radial(x, y+.91, z, outer-.036, angle), .046)


def _chimney_ladder(m, c, x, z, bottom, top, radius, angle):
    normal = (cos(angle), 0, sin(angle))
    across = (-sin(angle), 0, cos(angle))

    def at(y, u, depth):
        return _offset(_radial(x, y, z, radius(y)+depth, angle), across, u)

    for u in (-.232, .232):
        m.beam(c.iron, at(bottom, u, .235), at(top, u, .235), .053, .061)
    count = round((top-bottom)/.324)
    for i in range(count):
        y = bottom+(top-bottom)*(i+.45)/count
        m.beam(c.zinc_dark, at(y, -.233, .237), at(y, .233, .237), .039)
        if i % 7 == 0:
            for u in (-.232, .232):
                m.beam(c.steel, at(y, u, -.035), at(y, u, .252), .076)

    low, high = bottom+2.71, top-.34
    hoop_height = (high-low)/round((high-low)/1.70)
    cage_angles = [-pi/2+pi*i/8 for i in range(9)]

    def cage(y, angle):
        return _offset(at(y, .423*sin(angle), .235), normal, .557*cos(angle))

    for i in range(round((high-low)/hoop_height)+1):
        y = low+hoop_height*i
        for a, b in pairwise(cage_angles):
            m.beam(c.zinc_dark, cage(y, a), cage(y, b), .032)
    for angle in cage_angles[::2]:
        m.beam(c.zinc_dark, cage(low, angle), cage(high, angle), .026)


def _chimney(m, c, x, z, height, bottom, top, ladder, landings):
    foot, crown = .56, height-.49

    def radius(y):
        return bottom+(top-bottom)*(y-foot)/(crown-foot)

    m.cyl(c.concrete, (x, .267, z), bottom+.164, .234, 40, bottom+.108)
    m.cyl(c.relief, (x, .473, z), bottom+.104, .177, 40, bottom+.037)
    m.cyl(c.coping, (x, .581, z), bottom+.119, .052, 40, bottom+.103)
    layers = ((foot, c.stack), (height*.633, c.stack_lime), (height*.700, c.stack),
              (height*.786, c.stack_lime), (height*.851, c.stack), (height-.99, c.stack_dark))
    ends = [e[0] for e in layers[1:]]+[crown]
    tiles = round(tau*(bottom+top)/4)
    for (lo, material), hi in zip(layers, ends):
        _chimney_band(m, material, x, z, lo, hi, radius(lo), radius(hi), tiles)

    profile = ((crown, top), (height-.428, top+.092), (height-.302, top+.097),
               (height-.23, top+.163), (height-.075, top+.174), (height, top+.13))
    for (lo, r0), (hi, r1) in pairwise(profile):
        _chimney_band(m, c.stack_dark, x, z, lo, hi, r0, r1, tiles)
    _chimney_band(m, c.stack_dark, x, z, height-1.42, height, top-.205, top-.133, tiles, inward=True)
    for i in range(48):
        a, b = tau*i/48, tau*(i+1)/48
        m.quad(c.coping, _radial(x, height, z, top-.133, a), _radial(x, height, z, top-.133, b),
               _radial(x, height, z, top+.13, b), _radial(x, height, z, top+.13, a))
    m.cyl(c.rubber, (x, height-1.372, z), top-.188, .073, 48)
    for y in landings:
        _chimney_walk(m, c, x, y, z, radius(y), ladder)
    _chimney_ladder(m, c, x, z, .84, height-1.18, radius, ladder)


def _turbine(m, c, x, z, body):
    y = 2.61
    axis = (1, 0, 0)
    _block(m, c.concrete, x-2.57, x+2.41, GRADE+.025, .81, z-1.29, z+1.29)
    _block(m, c.iron, x-2.38, x+2.24, .81, .942, z-1.126, z+1.126)
    for position in (x-1.53, x+1.31):
        _block(m, body, position-.35, position+.35, .939, 1.79, z-.91, z+.91)
        for side in (-1, 1):
            m.cyl(c.zinc, (position, .988, z+.98*side), .071, .09, 8)
    _axial(m, body, (x+.27, y, z), axis, 1.075, 2.62, 24)
    _axial(m, c.iron, (x-1.582, y, z), axis, .873, 1.24, 24)
    _axial(m, c.zinc_dark, (x+1.73, y, z), axis, .816, .428, 24)
    for i in range(6):
        _axial(m, body, (x-2.08+i*.201, y, z), axis, .922, .058, 20)
    for location, r in ((-.967, 1.125), (.454, 1.138), (1.522, 1.133)):
        _axial(m, c.steel, (x+location, y, z), axis, r, .106, 24)
    _axial(m, c.bronze, (x+2.13, y, z), axis, .564, .405, 20)
    _axial(m, c.zinc_dark, (x+2.348, y, z), axis, .323, .116, 20)
    m.box(c.iron, (x+.23, y+.065, z-.993), (2.77, .131, .15))
    for i in range(9):
        m.beam(c.zinc, (x-1.02+i*.298, y+.075, z-1.07),
               (x-1.02+i*.298, y-.026, z-1.07), .056)

    pipe_x = x+.71
    elbow = _quarter((pipe_x, 4.10, z+.63), (0, 0, -.63), (0, .63, 0))
    return_elbow = _quarter((pipe_x, 4.10, z+1.61), (0, .63, 0), (0, 0, .63))
    _tube(m, c.bronze, [(pipe_x, 3.46, z), *elbow, *return_elbow, (pipe_x, 1.0, z+2.24)],
          .213, (1, 0, 0))
    _flange(m, c, (pipe_x, 3.73, z), (0, 1, 0), .213)
    _flange(m, c, (pipe_x, 4.73, z+1.01), (0, 0, 1), .213)


def _boiler(m, c, x, z):
    _block(m, c.concrete, x-1.47, x+1.47, GRADE+.024, .67, z-1.44, z+1.44)
    m.cyl(c.iron, (x, .86, z), 1.084, .39, 24, .962)
    m.cyl(c.panel, (x, 2.85, z), .978, 3.681, 32)
    m.cyl(c.zinc_dark, (x, 4.80, z), .979, .301, 28, .65)
    m.cyl(c.steel, (x, 5.29, z), .258, .86, 20)
    for y in (1.12, 2.84, 4.28):
        m.cyl(c.zinc_dark, (x, y, z), 1.022, .104, 24)
    _axial(m, c.iron, (x, 2.21, z-1.015), (0, 0, 1), .391, .13)
    _axial(m, c.bronze, (x, 2.21, z-1.082), (0, 0, 1), .314, .077)
    _axial(m, c.cream, (x+.45, 3.77, z-.899), (0, 0, 1), .145, .09)
    m.beam(c.iron, (x+.437, 3.69, z-.953), (x+.492, 3.822, z-.953), .019)
    for z_side in (-1, 1):
        z_pipe = z+z_side*1.22
        _tube(m, c.bronze, [(x-.62, .68, z_pipe), (x-.62, 4.40, z_pipe), (x-.37, 4.70, z_pipe)],
              .093, (0, 0, 1), 12)
        _flange(m, c, (x-.62, 2.19, z_pipe), (0, 1, 0), .093)


def _switchboard(m, c, x, z, direction):
    _block(m, c.concrete, x-.89, x+.89, GRADE+.021, .329, z-.30, z+.30)
    m.box(c.panel, (x, 1.315, z), (1.64, 1.985, .493))
    m.box(c.iron, (x, 1.931, z+.247*direction), (1.45, .406, .079))
    for i in range(5):
        u = x+(i-2)*.262
        _axial(m, c.cream, (u, 1.938, z+.296*direction), (0, 0, 1), .079, .032, 12)
        m.beam(c.iron, (u-.012, 1.903, z+.317*direction),
               (u+.032, 1.966, z+.317*direction), .012)
    for j in (-1, 1):
        m.box(c.steel, (x+j*.49, 1.107, z+.26*direction), (.31, .035, .052))


def _interior(m, c):
    for x in (-12.91, -7.89, -2.63, 2.63, 7.89, 12.91):
        for sign in (-1, 1):
            z = 6.93*sign
            m.box(c.concrete, (x, .483, z), (.503, .629, .51))
            m.beam(c.iron, (x, .55, z), (x, 11.83, z), .184, .284)
            m.beam(c.iron, (x, 11.64, z), (x, 14.833, 0), .174, .254)
            m.beam(c.steel, (x, 10.69, z), (x, 13.218, 3.45*sign), .101)
            m.beam(c.steel, (x, 13.218, 3.45*sign), (x, 10.69, 0), .087)
        m.beam(c.steel, (x, 10.69, 0), (x, 14.833, 0), .086)
        m.beam(c.iron, (x, 10.69, -7.04), (x, 10.69, 7.04), .142, .216)
    for z in (-4.25, 4.25):
        m.beam(c.steel, (-12.91, 10.69, z), (12.91, 10.69, z), .121, .139)
    for z in (-6.34, 6.34):
        m.beam(c.iron, (-12.93, 8.53, z), (12.93, 8.53, z), .238, .291)
        m.beam(c.steel, (-12.93, 8.69, z), (12.93, 8.69, z), .102, .077)
    for y, h, width in ((8.822, .085, .68), (8.572, .365, .315), (8.338, .085, .58)):
        m.beam(c.yellow, (4.39, y, -6.34), (4.39, y, 6.34), width, h)
    m.box(c.iron, (4.39, 8.971, -2.81), (.852, .28, .75))
    m.beam(c.iron, (4.39, 8.87, -2.81), (4.39, 6.34, -2.81), .053)
    m.beam(c.bronze, (4.39, 6.34, -2.81), (4.58, 6.21, -2.81), .059)

    for x, y, z in PENDANTS:
        m.beam(c.iron, (x, y, z), (x, 10.69, -4.25 if z < 0 else 4.25), .038)
        m.cyl(c.iron, (x, y, z), .303, .224, 18, .119)
        m.cyl(c.lamp, (x, y-.114, z), .265, .047, 18)
    for x, z, material in ((8.18, -4.03, c.turbine), (1.44, -3.48, c.panel), (7.00, 3.41, c.turbine)):
        _turbine(m, c, x, z, material)
    for x, z in ((-6.52, -3.60), (-9.38, 3.12), (-3.81, 3.12)):
        _boiler(m, c, x, z)
    for x, z, direction in ((4.44, -5.91, -1), (-5.11, -5.98, -1), (10.02, 5.92, 1), (-4.2, 5.51, 1)):
        _switchboard(m, c, x, z, direction)
    for a, b in (((-9.14, -5.67), (-6.03, -5.67)), ((.23, -5.73), (3.14, -5.73)),
                 ((5.52, 5.52), (8.61, 5.52))):
        _rail(m, c, a, b, GRADE+.026)
    for z in (-1.11, 1.115):
        for i in range(9):
            x = -6.52+1.91*i
            _block(m, c.paint, x-.57, x+.57, GRADE+.025, GRADE+.031, z-.032, z+.032)


def build(m):
    c = _materials(m)
    _yard(m, c)
    bays = (-10.52, -5.26, 0, 5.26, 10.52)
    front = [Arch(u, 1.64, sill, 9.48, 1.53) for u, sill in zip(bays, (2.36, 2.83, 2.72, 2.37, 2.38))]
    rear = [Arch(u, 1.66, sill, 9.46, 1.53) for u, sill in zip(bays, (1.88, 2.72, 3.48, 2.32, 2.15))]
    gable = [Arch(-4.81, 1.43, 1.27, 9.35, 1.41), Arch(0, 1.98, 1.03, 9.83, 1.57),
             Arch(4.81, 1.43, 1.27, 9.35, 1.41)]
    west = [Arch(-3.78, 1.40, 2.77, 9.34, 1.37), Arch(3.78, 1.37, 1.74, 9.30, 1.35)]
    _elevation(m, c, FRONT, WEST, EAST, front, (5, 5, 5, 5, 5),
               {1: Door(-5.41, 1.28, 2.31), 2: Door(.45, 1.11, 2.28)})
    _elevation(m, c, BACK, WEST, EAST, rear, (5, 5, 5, 5, 5),
               {1: Door(-5.13, 1.30, 2.38), 2: Door(0, 2.80, 3.09, True)})
    _elevation(m, c, GABLE, SOUTH, NORTH, gable, (4, 6, 4), {})
    _elevation(m, c, WEST_END, SOUTH, NORTH, west, (4, 4), {0: Door(-3.78, 1.25, 2.38)})
    _gable(m, c, GABLE, stepped=True)
    _gable(m, c, WEST_END, stepped=False)
    _vent(m, c, WEST_END, .42, 1.22, 3.28, 4.82)
    _vent(m, c, BACK, -8.13, .80, 1.11, 1.87)
    _roof(m, c)
    _annex(m, c)
    _interior(m, c)
    _outside_pipes(m, c)
    _chimney(m, c, -16.74, -3.70, 25.82, 1.46, .842, -1.42, (7.78, 12.18))
    _chimney(m, c, -15.53, 4.75, 23.88, 1.35, .794, -1.03, (9.79,))
