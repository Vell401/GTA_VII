"""Taller, a two-storey mechanics and boatbuilding school on the working waterfront."""

from math import cos, pi, sin, sqrt, tau
from types import SimpleNamespace


TITLE = "Учебный центр механики и ремёсел Taller"
CATEGORY = "Общественное здание"

X, Z = 9.84, 6.12
FLOOR, CEILING, EAVE = .026, 3.76, 8.32
ENTRY, DOOR_Z = 2.16, -5.02
PORCH = (0, 3.04, -6.31)
PENDANTS = ((-5.77, 3.06, -4.06), (5.77, 3.06, -4.06))


def _spot(name, point, intensity):
    x, y, z = point
    half = sqrt(.5)
    return ({"name": "Taller " + name, "translation": (x, y-.040, z),
             "rotation": (-half, 0, 0, half)},
            {"type": "spot", "color": (1, .80, .59), "intensity": intensity, "range": 7.5,
             "spot": {"innerConeAngle": .54, "outerConeAngle": 1.15}})


LIGHTS = [_spot("porch", PORCH, 1.25), _spot("marine", PENDANTS[0], 1.8),
          _spot("mechanics", PENDANTS[1], 1.8)]


def _palette(m):
    return SimpleNamespace(
        cast=m.mat("Taller aged sand concrete", "#cdbda8", .86, finish="concrete"),
        shell=m.mat("Taller oyster aggregate", "#f0e2c7", .81, finish="concrete"),
        base=m.mat("Taller washed plinth", "#918b7d", .87, finish="concrete"),
        lining=m.mat("Taller limewash", "#eeddbd", .87, finish="plaster"),
        fir=m.mat("Taller varnished fir", "#c68a53", .60, finish="wood"),
        oak=m.mat("Taller dark oak", "#885136", .70, finish="wood"),
        red=m.mat("Taller vermilion steel", "#c95136", .40, .25),
        oxide=m.mat("Taller red oxide on steel", "#873b31", .51, .29),
        roof=m.mat("Taller standing seam zinc", "#7d9395", .47, .44),
        steel=m.mat("Taller brushed aluminium", "#bbc8c4", .36, .55),
        frame=m.mat("Taller petrol powder coat", "#31464a", .46, .33),
        dark=m.mat("Taller machine graphite", "#222f34", .62, .18),
        blue=m.mat("Taller office glass", "#3c5a67", .20, .36),
        sky=m.mat("Taller vision glass", "#608692", .23, .36),
        blind=m.mat("Taller linen behind glass", "#99a8a2", .31, .17),
        clear=m.mat("Taller clear workshop glass", "#8dbecc", .16, .08, alpha=.145),
        frost=m.mat("Taller fluted upper glazing", "#749ca2", .23, .15, alpha=.50),
        pine=m.mat("Taller sea green cabinets", "#3a8479", .48, .13),
        gold=m.mat("Taller yellow ochre enamel", "#eda746", .42, .20),
        cream=m.mat("Taller bone white", "#fff1ce", .52),
        plan=m.mat("Taller Prussian blue print", "#254f67", .77),
        lamp=m.mat("Taller opal diffuser", "#ffdfad", .32, emission=.96),
    )


class _Face:
    """Local U follows the facade, positive depth projects towards the pavement."""

    def __init__(self, m, x, z, tx, tz, yaw):
        self.m, self.x, self.z = m, x, z
        self.tx, self.tz, self.yaw = tx, tz, yaw

    def at(self, u, y, d):
        return self.x + self.tx*u + self.tz*d, y, self.z + self.tz*u - self.tx*d

    def box(self, mat, u, y, d, w, h, depth, angle=0):
        self.m.box(mat, self.at(u, y, d), (w, h, depth), self.yaw+angle)

    def panel(self, mat, a, b, low, high, inner=-.40, outer=0):
        self.box(mat, (a+b)/2, (low+high)/2, (inner+outer)/2,
                 b-a, high-low, outer-inner)

    def skin(self, mat, a, b, low, high, d):
        self.m.quad(mat, self.at(a, low, d), self.at(a, high, d),
                    self.at(b, high, d), self.at(b, low, d))

    def rail(self, mat, a, b, w, h=None):
        self.m.beam(mat, self.at(*a), self.at(*b), w, h)

    def sign(self, text, u, y, d, width, height, ink="#fff0cb"):
        self.m.sign(text, self.at(u, y, d), width, height, self.yaw, ink)


def _window(f, p, a, b, low, high, count, clear=False, variant=0):
    # A true opening with a recessed inner sash and a folded aluminium sill.
    mid = high - (.69 if clear else .55)
    step = (b-a)/count
    f.panel(p.frame, a-.038, b+.038, low-.058, low+.033, -.29, .077)
    f.panel(p.steel, a-.059, b+.059, low-.089, low-.052, -.13, .128)
    f.panel(p.frame, a, b, high-.055, high+.026, -.26, -.05)
    f.panel(p.frame, a, b, mid-.034, mid+.034, -.258, -.066)
    if clear:
        f.skin(p.clear, a, b, low, mid, -.209)
        f.skin(p.frost, a, b, mid, high, -.209)
    else:
        f.panel(p.dark, a, b, low, high, -.385, -.283)
        for i in range(count):
            u, v = a+i*step, a+(i+1)*step
            f.skin(p.blue if (variant+i)%5 else p.sky, u, v, low, mid, -.216)
            f.skin(p.sky if (variant+i)%4 else p.blue, u, v, mid, high, -.216)
            if (variant*2+i)%7 in (0, 3):
                length = .29+.17*((variant+i)%5)
                f.skin(p.blind, u+.018, v-.018, mid-length, mid, -.196)
                f.box(p.steel, (u+v)/2, mid-length, -.182, step-.04, .026, .035)
    for i in range(count+1):
        edge = i in (0, count)
        w = .120 if edge else (.078 if clear else .055)
        f.box(p.frame, a+i*step, (low+high)/2, -.140, w, high-low, .224 if edge else .163)
        if clear:
            f.box(p.steel, a+i*step, (low+high)/2, -.019 if edge else -.052,
                  w*.47, high-low-.12, .023)


def _upper(f, p, span, count, face_id):
    # The long sunshades span pairs of classroom windows. Pivoting fins are
    # concentrated on the more exposed ends rather than masking every pane.
    step = 2*span/count
    f.panel(p.cast, -span, span, 4.27, 4.93)
    f.panel(p.shell, -span, span, 7.59, 8.04)
    for i in range(count):
        a = -span + step*i + .266
        b = a + step - .532
        _window(f, p, a, b, 4.93, 7.59, 3, variant=i+face_id*3)
        f.box(p.shell, (a+b)/2, 4.584, .049, step-.041, .544, .103)
        f.box(p.shell, (a+b)/2, 7.84, .045, step-.040, .344, .094)
        if (face_id, i) in ((0, 0), (0, 5), (1, 0), (1, 1), (2, 2), (3, 3)):
            for j in range(5):
                f.box(p.red, a+.28+j*(b-a-.56)/4, 6.201, .205, .070, 2.643, .44, -23)
            f.box(p.oxide, (a+b)/2, 4.858, .205, b-a+.069, .067, .515)
    for i in range(count+1):
        u = -span + step*i
        a, b = max(-span, u-.266), min(span, u+.266)
        f.panel(p.cast, a, b, 4.93, 7.59, -.40, .061)
        f.panel(p.shell, a+.036, b-.036, 4.30, 8.022, .055, .185 if i%2 else .241)
    for i in range(0, count, 2):
        center = -span + step*(i+1)
        f.box(p.frame, center, 7.563, .226, step*2-.21, .134, .72)
        f.box(p.red, center, 7.580, .594, step*2-.20, .136, .068)
        for side in (-1, 1):
            u = center+side*(step-.19)
            f.rail(p.oxide, (u, 7.588, .505), (u, 7.907, .115), .043)


def _roof(m, p):
    # Three sawteeth. The short face of each tooth is a glazed northlight.
    # Long folded pans and their standing seams run down to the valley gutters.
    m.box(p.frame, (0, 8.075, 0), (X*2+.14, .093, Z*2+.14))
    m.box(p.cast, (0, 8.214, 0), (X*2+.31, .216, Z*2+.31))
    pitch = 2*X/3
    ridge = 10.96
    for i in range(3):
        left, right = -X + pitch*i, -X + pitch*(i+1)
        peak = right-.805
        section = [(left, EAVE), (peak, ridge), (right, EAVE)]
        for side in (-1, 1):
            z = side*(Z-.16)
            m.profile(p.shell, section, z-.168, z+.168)
            # Dark trapezoidal lites follow the rising gable behind the projecting fascia.
            a, b, c = left+1.50, peak-.21, right-.43
            y0, y1, y2 = EAVE+.211, EAVE+.465, ridge-.392
            m.profile(p.frame, [(a, y0), (a, y1), (b, y2), (c, y0)],
                      side*(Z+.045)-.038, side*(Z+.045)+.038)
            for j in range(4):
                u = a+.089 + (b-a-.15)*j/4
                v = a+.045 + (b-a-.15)*(j+1)/4
                def top(x):
                    return y1+(y2-y1)*(x-a)/(b-a)-.065
                m.profile(p.sky if j == 1 else p.blue,
                          [(u, y0+.065), (u, top(u)), (v, top(v)), (v, y0+.065)],
                          side*(Z+.091)-.013, side*(Z+.091)+.013)
            m.box(p.steel, ((a+c)/2, y0-.033, side*(Z+.088)), (c-a+.13, .067, .223))
            for start, end in zip(section, section[1:]):
                m.beam(p.red, (*start, side*(Z+.244)), (*end, side*(Z+.244)), .146, .25)
        m.profile(p.roof, [(left, EAVE), (peak, ridge), (peak, ridge+.164), (left, EAVE+.164)],
                  -Z-.244, Z+.244)
        m.profile(p.blue, [(peak, ridge), (right, EAVE), (right, EAVE+.105), (peak, ridge+.105)],
                  -Z-.23, Z+.23)
        for j in range(15):
            z = -Z + 2*Z*j/14
            m.beam(p.steel, (left, EAVE+.182, z), (peak, ridge+.182, z), .041, .049)
            if not j%2:
                m.beam(p.frame, (peak, ridge+.067, z), (right, EAVE+.067, z), .107, .144)
        m.box(p.oxide, (peak, ridge+.155, 0), (.232, .136, 2*Z+.64))
        m.box(p.frame, (left, EAVE+.083, 0), (.25, .184, 2*Z+.573))
    m.box(p.frame, (X, EAVE+.083, 0), (.25, .184, 2*Z+.573))


def _showcase(f, p, a, b, count, label=None):
    _window(f, p, a, b, .536, 3.465, count, clear=True)
    f.panel(p.base, a, b, 0, .466, -.40, .032)
    f.panel(p.cast, a, b, .466, .536)
    f.panel(p.shell, a, b, 3.465, CEILING)
    f.box(p.frame, (a+b)/2, 3.487, .115, b-a+.098, .110, .516)
    f.box(p.red, (a+b)/2, 3.523, .375, b-a+.15, .110, .053)
    for i in range(count):
        u = a+(i+.5)*(b-a)/count
        f.box(p.cast, u, .266, .058, (b-a)/count-.024, .320, .064)
    if label:
        f.sign(label, (a+b)/2, 3.935, .168, b-a-.34, .293, "#363f42")


def _pier(f, p, a, b):
    f.panel(p.cast, a, b, 0, CEILING)
    f.panel(p.base, a-.025, b+.025, .014, .356, -.065, .196)
    f.panel(p.shell, a+.018, b-.018, .356, 3.727, -.022, .145)
    f.panel(p.red, a+.066, b-.066, 3.005, 3.728, .142, .168)
    for y in (.63, 2.845):
        f.box(p.base, (a+b)/2, y, .151, .048, .048, .014)


def _side(f, p, sign):
    # U runs towards the service yard on the east wall and towards the street on the west.
    def run(a, b):
        return (a, b) if sign > 0 else (-b, -a)

    _showcase(f, p, *run(-5.306, -1.08), 3)
    for a, b in ((-5.720, -5.306), (-1.08, -.334), (2.028, 2.495), (5.248, 5.720)):
        _pier(f, p, *run(a, b))
    for a, b in ((-.334, 2.028), (2.495, 5.248)):
        lo, hi = run(a, b)
        f.panel(p.base, lo, hi, 0, .357, -.4, .078)
        f.panel(p.cast, lo, hi, .357, 1.264)
        f.panel(p.shell, lo, hi, 3.348, CEILING)
        _window(f, p, lo, hi, 1.264, 3.348, 3, variant=sign+3)
        for i in range(3):
            f.box(p.shell, lo+(i+.5)*(hi-lo)/3, .816, .036, (hi-lo)/3-.023, .793, .089)
        f.box(p.oxide, (lo+hi)/2, 3.382, .14, hi-lo+.12, .082, .59)
    # A ladder of steel straps keeps the zinc downpipe off the face of the piers.
    u = sign*5.58
    f.m.cyl(p.roof, f.at(u, 4.26, .339), .072, 7.804, 10)
    for y in (.53, 2.88, 4.63, 6.42, 7.95):
        f.box(p.frame, u, y, .219, .153, .062, .37)
        f.m.cyl(p.steel, f.at(u, y, .339), .082, .075, 10)
    f.rail(p.roof, (u, .37, .339), (u, .191, .52), .123)
    f.rail(p.roof, (u, 8.116, .339), (u, 8.344, .047), .131)
    # Short seating ledge set clear of the glazed corner.
    if sign < 0:
        for u in (-1.70, -.081):
            f.box(p.frame, u, .228, .355, .11, .456, .36)
        for i in range(4):
            f.box(p.fir, -.891, .467, .198+.118*i, 2.24, .061, .104)
    else:
        f.box(p.frame, .864, .931, .181, 1.27, .584, .184)
        for i in range(7):
            f.box(p.roof, .864, .717+.071*i, .287, 1.16, .026, .089)


def _service_yard(f, p):
    # A loading shutter, two tool-room bays, a personnel door and protected vents.
    for a, b in ((-X, -9.186), (-5.346, -4.716), (-1.13, -.48),
                 (2.785, 3.31), (5.035, 5.705), (9.231, X)):
        _pier(f, p, a, b)
    for j, (a, b) in enumerate(((-4.716, -1.13), (-.48, 2.785), (5.705, 9.231))):
        f.panel(p.base, a, b, 0, .371, -.4, .075)
        f.panel(p.cast, a, b, .371, 1.343)
        f.panel(p.shell, a, b, 3.147, CEILING)
        _window(f, p, a, b, 1.343, 3.147, 4, variant=j*3)
        if j != 2:
            f.box(p.frame, (a+b)/2, .853, .048, b-a-.362, .669, .122)
            for i in range(7):
                f.box(p.roof, (a+b)/2, .596+.082*i, .141, b-a-.47, .030, .116)
        else:
            for u in (6.2, 6.42, 7.92):
                f.m.cyl(p.frame, f.at(u, .602, .205), .046, 1.20, 8)
                f.box(p.steel, u, 1.17, .124, .096, .095, .231)
            f.box(p.roof, 8.20, .87, .156, .83, .67, .259)
            f.box(p.steel, 8.20, .87, .298, .736, .573, .055)
            f.box(p.dark, 8.46, .872, .331, .034, .135, .042)
    f.panel(p.shell, -9.186, -5.346, 3.212, CEILING)
    f.panel(p.frame, -9.186, -5.346, 0, 3.212, -.306, -.187)
    for i in range(16):
        y = .123+.196*i
        f.box(p.roof, -7.266, y, -.127, 3.72, .175, .141)
        if i in (9, 10, 11):
            for j in range(4):
                f.box(p.blue, -8.628+.91*j, y, -.047, .815, .152, .031)
    for u in (-9.141, -5.391):
        f.box(p.oxide, u, 1.642, .027, .154, 3.284, .231)
        f.box(p.dark, u, .448, .169, .195, .796, .183)
        for y in (.376, .584):
            f.box(p.gold, u, y, .263, .201, .080, .027)
    f.box(p.red, -7.266, 3.394, .407, 4.324, .175, 1.04)
    for u in (-9, -5.532):
        f.rail(p.frame, (u, 3.44, .821), (u, 3.93, .091), .057)
    f.panel(p.cast, 3.31, 5.035, 2.526, CEILING)
    f.panel(p.frame, 3.31, 5.035, 0, 2.526, -.321, -.123)
    f.box(p.red, 4.17, 1.229, -.096, 1.543, 2.430, .087)
    f.box(p.oxide, 4.174, 1.831, -.038, 1.314, .775, .054)
    f.box(p.blue, 4.174, 1.831, -.015, 1.183, .658, .052)
    f.box(p.steel, 4.191, .994, .048, 1.25, .074, .131)
    f.box(p.frame, 4.174, 2.759, .299, 2.082, .129, .816)
    f.box(p.lamp, 4.174, 2.685, .229, .872, .036, .107)
    f.sign("TALLER   /   SERVICE", 4.174, 3.242, .014, 1.595, .145, "#343d41")


def _envelope(m, p):
    front = _Face(m, 0, -Z, 1, 0, 0)
    east = _Face(m, X, 0, 0, 1, -90)
    rear = _Face(m, 0, Z, -1, 0, 180)
    west = _Face(m, -X, 0, 0, -1, 90)
    m.box(p.base, (0, FLOOR/2, 0), (2*X, FLOOR, 2*Z))
    m.box(p.lining, (0, 2.01, 2.523), (18.886, 3.973, 6.394))
    m.box(p.cast, (0, 4.015, 0), (X*2, .51, Z*2))
    m.box(p.dark, (0, 6.153, 0), (X*2-.8, 3.758, Z*2-.8))
    m.box(p.frame, (0, 4.214, 0), (X*2+.44, .087, Z*2+.44))
    for k, f in enumerate((front, east, rear, west)):
        span = Z-.40 if k%2 else X
        count = 4 if k%2 else 6
        _upper(f, p, span, count, k)
        for j in range(count):
            f.box(p.shell, -span+span*(2*j+1)/count, 3.954, .069,
                  span*2/count-.022, .365, .158)
    for a, b in ((-X, -9.143), (-2.739, -ENTRY), (ENTRY, 2.739), (9.143, X)):
        _pier(front, p, a, b)
    _showcase(front, p, -9.143, -2.739, 4, "MARINE   CRAFT")
    _showcase(front, p, 2.739, 9.143, 4, "MECHANICS")
    _side(east, p, 1)
    _side(west, p, -1)
    _service_yard(rear, p)
    _roof(m, p)


def _disc(m, mat, x, y, z, radius, depth, sides=12):
    outline = [(x+radius*cos(i*tau/sides), y+radius*sin(i*tau/sides)) for i in range(sides)]
    m.profile(mat, outline, z-depth/2, z+depth/2)


def _gear(m, p, mat, x, y, z, radius, depth, teeth, phase=0):
    # Open web, stepped hub and a real toothed rim. The entry emblem echoes the reduction rig.
    inner, outer = [], []
    for i in range(teeth):
        for offset, r in ((-.37, .821), (-.19, 1), (.19, 1), (.37, .821)):
            t = (i+offset)*tau/teeth+phase
            c, s = radius*cos(t), radius*sin(t)
            inner.append((x+.598*c, y+.598*s))
            outer.append((x+r*c, y+r*s))
    for i in range(len(outer)):
        a, b = outer[i-1], outer[i]
        u, v = inner[i-1], inner[i]
        front, back = z-depth/2, z+depth/2
        m.quad(mat, (*a, front), (*u, front), (*v, front), (*b, front))
        m.quad(mat, (*a, back), (*b, back), (*v, back), (*u, back))
        m.quad(mat, (*a, front), (*b, front), (*b, back), (*a, back))
        m.quad(mat, (*u, front), (*u, back), (*v, back), (*v, front))
    for i in range(5):
        t = i*tau/5 + phase
        m.beam(mat, (x, y, z), (x+.646*radius*cos(t), y+.646*radius*sin(t), z),
               depth*.72, radius*.143)
    _disc(m, mat, x, y, z, radius*.265, depth*1.14)
    _disc(m, p.steel, x, y, z-depth*.61, radius*.130, depth*.33, 8)


def _marquee(m, p):
    # Mount at the leading edge so that the canopy cannot hide the name from pedestrians.
    # Viewed from -Z, reading proceeds towards -X.
    m.box(p.oxide, (0, 3.856, -6.837), (4.997, .956, .268))
    m.box(p.red, (0, 3.875, -6.989), (4.901, .854, .057))
    for x in (-2.170, 0, 2.170):
        m.beam(p.frame, (x, 4.141, -6.751), (x, 3.430, -6.214), .075)
    _gear(m, p, p.gold, 1.914, 3.872, -7.046, .357, .075, 10)
    outlines = {
        "T": [(0, 1), (.82, 1), (.82, .81), (.521, .81), (.521, 0), (.30, 0), (.30, .81), (0, .81)],
        "A": [(0, 0), (.32, 1), (.58, 1), (.91, 0), (.676, 0), (.45, .761), (.226, 0)],
        "L": [(0, 1), (.222, 1), (.222, .19), (.70, .19), (.70, 0), (0, 0)],
        "E": [(0, 1), (.73, 1), (.73, .81), (.221, .81), (.221, .615), (.652, .615),
              (.652, .426), (.221, .426), (.221, .19), (.741, .19), (.741, 0), (0, 0)],
        "R": [(0, 1), (.608, 1), (.82, .816), (.82, .541), (.63, .368), (.88, 0), (.613, 0),
              (.383, .352), (.222, .352), (.222, 0), (0, 0), (0, .544), (.538, .544),
              (.599, .605), (.599, .749), (.537, .812), (0, .812)],
    }
    x, y, h = 1.324, 3.554, .636
    for letter in "TALLER":
        outline = outlines[letter]
        m.profile(p.cream, [(x-u*h, y+v*h) for u, v in outline], -7.105, -7.004)
        if letter == "A":
            m.box(p.cream, (x-.453*h, y+.262*h, -7.053), (.509*h, .166*h, .100))
        if letter == "R":
            m.box(p.cream, (x-.111*h, y+.678*h, -7.053), (.222*h, .269*h, .100))
        x -= (max(u for u, v in outline)+.150)*h


def _porch(m, p):
    # A shallow continuous concrete approach rises 24 mm over the last metre.
    left, right = -2.119, 2.119
    for j in range(2):
        x = (left, right)[j]
        points = [(x, 0, -7.122), (x, .002, -7.122), (x, FLOOR, -Z), (x, 0, -Z)]
        if j:
            m.quad(p.base, *points)
            for k in range(4):
                m.quad(p.cast, previous[k-1], previous[k], points[k], points[k-1])
        else:
            m.quad(p.base, *reversed(points))
        previous = points
    m.box(p.frame, (0, .029, -5.510), (2.474, .008, .799))
    m.box(p.steel, (0, .042, DOOR_Z), (2.252, .033, .202))
    for side in (-1, 1):
        x = side*2.303
        m.box(p.lining, (x, 1.88, -3.246), (.286, CEILING, 5.483))
        m.box(p.oxide, (side*2.137, 1.54, -5.566), (.052, 3.079, 1.073))
        for k in range(5):
            m.box(p.red, (side*2.100, 1.543, -5.145-.214*k), (.047, 2.99, .195))
        m.box(p.frame, (side*2.096, .128, -5.532), (.113, .206, 1.134))
    # Closed leaves, side lights and a separate clerestory. All glazing sits behind the jambs.
    door = _Face(m, 0, DOOR_Z, 1, 0, 0)
    door.skin(p.clear, -2.122, 2.122, .089, 2.393, 0)
    door.skin(p.frost, -2.122, 2.122, 2.393, 3.073, 0)
    for x in (-2.079, -1.087, 0, 1.087, 2.079):
        door.box(p.frame, x, 1.566, 0, .109, 3.038, .132)
    for y in (.097, 2.396, 3.024):
        door.box(p.frame, 0, y, .004, 4.25, .115, .151)
    for side in (-1, 1):
        door.box(p.red, side*.548, .214, .021, 1.007, .235, .076)
        door.box(p.frame, side*1.583, .544, .004, .923, .812, .082)
        for y in (.901, 1.390):
            door.box(p.steel, side*.153, y, .086, .039, .035, .128)
        m.cyl(p.steel, (side*.153, 1.147, DOOR_Z-.149), .022, .716, 10)
        for k in range(7):
            door.box(p.cream, side*(.284+.108*k), 1.310, .007, .056, .055, .004)
    door.box(p.frame, 1.585, 1.620, .023, .769, .833, .077)
    door.box(p.cream, 1.585, 1.620, .071, .683, .720, .023)
    door.sign("TALLER", 1.585, 1.863, .087, .483, .105, "#243f43")
    for i, width in enumerate((.480, .392, .448, .322, .384)):
        door.box(p.red if i == 0 else p.frame, 1.585, 1.740-.071*i, .086, width, .018, .008)
    # Deep canopy, inclined tension rods and a timber-lined soffit.
    m.box(p.oxide, (0, 3.528, -5.579), (4.341, .468, 1.095))
    m.box(p.frame, (0, 3.238, -6.033), (5.412, .289, 2.148))
    m.box(p.red, (0, 3.390, -6.067), (5.465, .099, 2.145))
    for j in range(11):
        m.box(p.fir, (0, 3.074, -5.148-.182*j), (5.199, .043, .168))
    m.box(p.lamp, PORCH, (2.697, .032, .139))
    for side in (-1, 1):
        m.beam(p.steel, (side*2.568, 3.370, -6.955), (side*2.568, 4.064, -6.189), .052)
        m.box(p.oxide, (side*2.568, 4.026, -6.276), (.145, .183, .091))
    m.sign("SCHOOL   OF   APPLIED   TRADES", (0, 3.221, -7.116), 4.464, .158)
    _marquee(m, p)

    # Reception and stair directory visible through the glazed entrance.
    m.box(p.oak, (0, .537, -2.375), (2.765, 1.025, .710))
    m.box(p.fir, (0, 1.055, -2.375), (2.862, .077, .802))
    for i in range(16):
        m.box(p.fir, (-1.295+.173*i, .542, -2.746), (.082, .893, .042))
    m.box(p.frame, (.653, 1.292, -2.302), (.096, .410, .146))
    m.box(p.dark, (.653, 1.476, -2.330), (.646, .378, .081))
    m.box(p.pine, (0, 2.134, -.734), (3.913, 2.841, .128))
    m.sign("TALLER", (0, 2.589, -.812), 2.482, .438)
    m.box(p.gold, (0, 2.187, -.823), (2.135, .051, .067))


def _drawing(m, p, x, mechanical):
    """Dimensioned chalk elevations of the two exhibits on the back wall."""
    m.box(p.fir, (x, 2.169, -.747), (3.844, 1.991, .155))
    m.box(p.plan, (x, 2.169, -.836), (3.732, 1.866, .036))
    m.box(p.steel, (x, 1.193, -.882), (3.866, .044, .244))

    def line(a, b, ink=p.cream, w=.017):
        ax, ay = a
        bx, by = b
        scale = .5*w / sqrt((ax-bx)**2+(ay-by)**2)
        dx, dy = (ay-by)*scale, (bx-ax)*scale
        z = -.862 if ink == p.cream else -.865
        m.quad(ink, (x+ax-dx, ay-dy, z), (x+ax+dx, ay+dy, z),
               (x+bx+dx, by+dy, z), (x+bx-dx, by-dy, z))

    def path(points, ink=p.cream, w=.017):
        for a, b in zip(points, points[1:]):
            line(a, b, ink, w)

    def ring(u, y, r, ink=p.cream):
        path([(u+r*cos(i*tau/24), y+r*sin(i*tau/24)) for i in range(25)], ink)

    line((-1.70, 2.797), (1.70, 2.797), p.gold)
    line((-1.49, 1.450), (1.49, 1.450))
    for u in (-1.432, 1.432):
        line((u, 1.365), (u, 1.937), p.gold)
        line((u-.078, 1.387), (u+.078, 1.513))
    if mechanical:
        m.sign("01    GEAR   TRAIN", (x+.94, 2.938, -.869), 1.588, .153)
        for u, y, r in ((.681, 2.12, .524), (-.168, 2.215, .334), (-.839, 2.088, .347)):
            ring(u, y, r)
            ring(u, y, r*.69, p.gold)
            ring(u, y, r*.219)
            line((u, y-r-.04), (u, y+r+.04))
            line((u-r-.04, y), (u+r+.04, y))
        path([(-1.424, 2.21), (-1.343, 2.085), (-1.255, 2.21)], p.gold)
    else:
        m.sign("02    HULL   LINES", (x+.94, 2.938, -.869), 1.588, .153)
        # Sheer, keel, stations and a set of nested half sections.
        path([(-1.446, 2.601), (-.75, 2.438), (0, 2.406), (.916, 2.452),
              (1.451, 2.549), (1.36, 2.240), (1.061, 2.088), (.54, 2.019),
              (-.608, 2.019), (-1.055, 2.127), (-1.335, 2.327), (-1.446, 2.601)])
        line((-1.553, 2.173), (1.536, 2.173), p.gold)
        for i in range(-4, 5):
            u = i*.275
            line((u, 1.963+.082*abs(u)), (u, 2.511+.060*abs(u)))
        for i in range(3):
            path([(u*1.35, 1.635+(.504-.135*i)*v) for u, v in (
                (-1, .146), (-.76, .35), (-.30, .507), (.35, .507), (.81, .356), (1, .189))],
                 p.gold if i == 1 else p.cream)
        line((-1.412, 1.641), (1.412, 1.641))
    for j in range(3):
        line((-1.710, 2.891+.056*j), (-1.253+.087*j, 2.891+.056*j))


def _bench(m, p, x, z, width, finish):
    m.box(p.fir, (x, .951, z), (width, .108, 1.054))
    m.box(p.oak, (x, .903, z-.512), (width+.025, .049, .053))
    m.box(finish, (x, .342, z), (width-.247, .063, .828))
    for side in (-1, 1):
        for end in (-1, 1):
            u, v = x+side*(width/2-.164), z+end*.406
            m.box(finish, (u, .472, v), (.098, .873, .102))
            m.box(p.frame, (u, .065, v), (.132, .078, .14))
    # Shallow drawers and open stock shelf.
    for i in (-1, 0, 1):
        u = x+i*(width-.562)/3
        m.box(finish, (u, .778, z-.110), ((width-.618)/3, .219, .704))
        m.box(p.steel, (u, .779, z-.477), (.286, .035, .051))
    for j in range(3):
        m.box(p.fir if j != 1 else p.oak, (x+.372, .399+.049*j, z-.081),
              (width*.474-j*.123, .048, .459))
    m.box(p.oxide, (x-width*.269, .483, z), (.574, .224, .572))
    m.box(p.red, (x-width*.269, .584, z), (.608, .069, .618))


def _workroom(m, p, sign):
    x = sign*5.94
    _drawing(m, p, x, sign > 0)
    m.box(p.pine, (x, .493, -.712), (6.985, .935, .104))
    m.box(p.fir, (x, .934, -.769), (7.00, .063, .093))
    _bench(m, p, x, -4.327, 3.562, p.pine if sign > 0 else p.oak)
    # Lockers, open parts bins and bar stock behind the front bench.
    u = sign*8.59
    m.box(p.frame, (u, 1.273, -.886), (1.167, 2.49, .393))
    for side in (-1, 1):
        xx = u+side*.280
        m.box(p.pine, (xx, 1.297, -1.102), (.539, 2.332, .103))
        m.box(p.steel, (xx-.115, 1.329, -1.177), (.045, .231, .066))
        for i in range(4):
            m.box(p.frame, (xx, 2.118+.060*i, -1.158), (.353, .022, .027))
    for i in range(2):
        m.box(p.gold if i else p.red, (u+.05, 2.611+i*.175, -.930), (.878-i*.164, .164, .47))
    u = sign*3.285
    for side in (-1, 1):
        m.box(p.oak, (u+.565*side, 1.387, -1.039), (.082, 2.722, .548))
    for j in range(5):
        y = .323+.545*j
        m.box(p.fir, (u, y, -1.039), (1.144, .067, .535))
        for k in range(3):
            ink = (p.red, p.cream, p.pine, p.gold, p.roof)[(j*2+k+sign)%5]
            m.box(ink, (u+.333*(k-1), y+.159, -1.084), (.291, .251, .419))
            m.box(p.cream if ink != p.cream else p.frame,
                  (u+.333*(k-1), y+.173, -1.301), (.148, .060, .025))
    # Pendant over the work, another pool of light along the teaching board.
    x, y, z = PENDANTS[int(sign > 0)]
    for u in (x-1.071, x+1.071):
        m.cyl(p.frame, (u, 3.423, z), .017, .697, 6)
    m.box(p.oxide, (x, y+.077, z), (2.891, .152, .308))
    m.box(p.lamp, (x, y, z), (2.790, .055, .271))
    m.box(p.frame, (x, 3.57, -1.267), (3.613, .413, .185))
    m.box(p.lamp, (x, 3.343, -1.267), (3.507, .057, .142))
    for u in (x-2.742, x+2.742):
        m.box(p.red, (u, 3.582, -3.221), (.105, .365, 5.024))
    m.box(p.roof, (x, 3.571, -2.482), (6.895, .211, .288))
    _tool_wall(m, p, sign)


def _tool_wall(m, p, sign):
    wall = _Face(m, sign*2.446, -3.382, 0, sign, -90*sign)
    wall.box(p.pine, 0, .508, .033, 4.586, .963, .072)
    wall.box(p.fir, 0, .977, .059, 4.633, .061, .128)
    wall.box(p.oak, 0, 1.905, .056, 2.854, 1.529, .122)
    wall.box(p.fir, 0, 1.897, .118, 2.722, 1.397, .041)
    wall.box(p.frame, 0, 2.328, .159, 2.702, .068, .072)
    wall.box(p.red, 0, 1.192, .214, 2.961, .082, .388)
    if sign > 0:
        # A graduated row of box wrenches and three rubber mallets.
        for i in range(6):
            u, end = -1.14+i*.253, 1.431+i*.089
            wall.box(p.frame, u, 2.334, .234, .041, .082, .121)
            wall.box(p.steel, u, (2.332+end)/2, .232, .066, 2.332-end, .042)
            for h in (end, 2.332):
                wall.box(p.steel, u, h, .228, .128, .125, .059, 13)
                wall.box(p.dark, u, h, .262, .064, .060, .028)
        for i in range(3):
            u = .47+.326*i
            wall.box(p.oak, u, 1.981, .232, .065, .741, .066)
            wall.box(p.frame, u, 2.371, .221, .258, .144, .121)
            wall.box(p.red, u, 1.675, .232, .082, .254, .092)
    else:
        # Fairing battens with painted ends and the moulds for four different stations.
        for i in range(4):
            u = -.979+i*.657
            for hand in (-1, 1):
                wall.rail(p.oak, (u, 1.379, .207), (u+.218*hand, 1.620+i*.068, .207), .055)
                wall.rail(p.oak, (u+.218*hand, 1.620+i*.068, .207),
                          (u+.286*hand, 2.364, .207), .055)
            wall.box(p.gold, u, 2.284, .213, .590, .074, .063)
        for j in range(3):
            wall.box(p.oak, 0, 1.262+j*.055, .301, 2.71, .044, .103)
            wall.box(p.red, .978, 1.262+j*.055, .301, .167, .045, .110)

    # A low workshop stool leaves a clear sightline to the exhibit behind it.
    x, z = sign*3.479, -4.463
    m.cyl(p.oak, (x, .674, z), .272, .065, 18)
    m.cyl(p.fir, (x, .710, z), .265, .025, 18, .252)
    for i in range(4):
        a = i*pi/2 + pi*.25
        b = a + pi/2
        m.beam(p.red, (x+.260*cos(a), FLOOR+.002, z+.260*sin(a)),
               (x+.190*cos(a), .657, z+.190*sin(a)), .051)
        m.beam(p.frame, (x+.239*cos(a), .225, z+.239*sin(a)),
               (x+.239*cos(b), .225, z+.239*sin(b)), .029)


def _mechanics(m, p):
    # Freestanding reduction demonstrator. Offset the axes so the pitch circles mesh.
    z = -4.537
    m.box(p.frame, (5.145, 1.041, z+.081), (1.285, .072, .539))
    for x, y, r, count, phase, mat in (
            (4.890, 1.502, .354, 12, .190, p.gold),
            (5.436, 1.607, .236, 8, .190+pi/8, p.red)):
        m.box(p.frame, (x, (1.064+y)/2, z+.170), (.094, y-1.064, .127))
        _disc(m, p.steel, x, y, z+.117, .067, .222)
        _gear(m, p, mat, x, y, z, r, .108, count, phase)
    # Bench drill with a quill, column, table and feed handles.
    x, z = 6.847, -4.343
    m.box(p.frame, (x, 1.053, z), (.613, .096, .797))
    m.cyl(p.steel, (x, 1.497, z+.189), .067, .897, 12)
    m.box(p.pine, (x, 1.398, z-.020), (.531, .082, .576))
    m.box(p.pine, (x, 1.948, z-.045), (.408, .354, .735))
    m.box(p.frame, (x, 2.142, z-.031), (.438, .097, .837))
    m.box(p.gold, (x, 1.970, z-.428), (.293, .122, .041))
    m.cyl(p.steel, (x, 1.710, z-.302), .072, .134, 10)
    m.cyl(p.dark, (x, 1.609, z-.302), .043, .096, 10, .061)
    m.cyl(p.steel, (x, 1.515, z-.302), .011, .110, 6)
    for i in range(3):
        t = i*tau/3 + .169
        end = (x-.346, 1.918+.193*sin(t), z-.181+.193*cos(t))
        m.beam(p.steel, (x-.175, 1.918, z-.181), end, .022)
        m.box(p.red, end, (.062, .069, .064))
    # Roll cabinet, vise jaws, slide and screw at the return window.
    x, z = 8.458, -3.307
    for i in (-1, 1):
        for j in (-1, 1):
            _disc(m, p.dark, x+.428*i, .134, z+.291*j, .110, .084, 10)
    m.box(p.oxide, (x, .626, z), (1.203, .863, .793))
    m.box(p.oak, (x, 1.072, z), (1.265, .092, .850))
    for i in range(5):
        m.box(p.red, (x, .322+i*.154, z-.403), (1.098, .142, .056))
        m.box(p.steel, (x, .371+i*.154, z-.447), (.893, .030, .047))
    m.box(p.frame, (x, 1.246, z), (.236, .256, .355))
    for u in (x-.148, x+.148):
        m.box(p.pine, (u, 1.358, z), (.133, .258, .311))
        m.box(p.steel, (u, 1.468, z), (.147, .084, .356))
    m.beam(p.steel, (x+.156, 1.310, z), (x+.375, 1.310, z), .051)
    m.beam(p.steel, (x+.353, 1.201, z-.113), (x+.353, 1.424, z+.118), .024)


def _marine(m, p):
    # A clinker-built skiff on two cradles. Stations define half-beam, keel and sheer.
    x, z = -5.94, -4.327
    stations = [(-1.55, .024, 1.589, 1.824), (-1.36, .212, 1.335, 1.737),
                (-1.06, .350, 1.205, 1.612), (-.68, .449, 1.148, 1.563),
                (-.28, .488, 1.128, 1.541), (.12, .494, 1.124, 1.536),
                (.52, .467, 1.139, 1.543), (.94, .391, 1.173, 1.579),
                (1.24, .312, 1.239, 1.622), (1.45, .248, 1.322, 1.663)]
    for offset in (-.723, .823):
        u = x+offset
        m.box(p.frame, (u, 1.047, z), (.132, .084, .903))
        for side in (-1, 1):
            m.beam(p.oak, (u, 1.075, z+side*.073), (u, 1.336, z+side*.413), .088, .073)
    for side in (-1, 1):
        for k, (offset, half, keel, rail) in enumerate(stations):
            points = [(x+offset, keel+(rail-keel)*h, z+side*half*w)
                      for w, h in ((0, 0), (.54, .125), (.82, .397), (.945, .725), (1, 1))]
            for j in range(4):
                m.beam(p.oak, points[j], points[j+1], .026, .049)
            if k:
                # Only one side is fully planked, leaving frames and stringers on display.
                for j, mat in enumerate((p.fir, p.fir, p.red, p.cream)):
                    if side < 0 and 2 <= k < 7 and j in (1, 2):
                        continue
                    quad = [prior[j], points[j], points[j+1], prior[j+1]]
                    if side < 0:
                        quad.reverse()
                    m.quad(mat, *quad)
                    m.quad(mat, quad[0], quad[3], quad[2], quad[1])
                for j in (1, 2, 4):
                    m.beam(p.oak if j != 2 else p.fir, prior[j], points[j],
                           .033 if j == 4 else .019, .040 if j == 4 else .017)
                if side == 1:
                    m.beam(p.oak, prior[0], points[0], .052, .053)
            prior = points
    for offset, half, keel, rail in (stations[0], stations[-1]):
        m.box(p.oak, (x+offset, (keel+rail)/2, z), (.037, rail-keel, half*1.73))
    for offset, half, keel, rail in (stations[2], stations[7]):
        m.box(p.fir, (x+offset, rail-.097, z), (.143, .038, half*1.86))

    # A separate glue-up held by two bar clamps. The open lower rack stores the next ribs.
    x, z = -8.548, -3.070
    for side in (-1, 1):
        for end in (-1, 1):
            m.box(p.oak, (x+side*.468, .479, z+end*.603), (.095, .906, .095))
    m.box(p.fir, (x, .919, z), (1.198, .099, 1.467))
    m.box(p.oak, (x, .330, z), (1.033, .074, 1.294))
    for j in range(4):
        m.box(p.fir, (x-.148, .393+j*.050, z), (.471, .047, 1.012-j*.087))
        m.box(p.fir if j%2 else p.oak, (x, 1.013+j*.089, z), (.698, .089, .908))
    for u in (x-.236, x+.236):
        m.box(p.steel, (u, 1.398, z-.497), (.039, .856, .034))
        m.box(p.red, (u, 1.511, z-.362), (.055, .061, .317))
        m.cyl(p.frame, (u, 1.455, z-.245), .022, .264, 8)
        m.cyl(p.red, (u, 1.633, z-.245), .038, .151, 8)
        m.cyl(p.frame, (u, 1.342, z-.245), .070, .035, 8)


def build(m):
    p = _palette(m)
    _envelope(m, p)
    _porch(m, p)
    for sign in (-1, 1):
        _workroom(m, p, sign)
    _mechanics(m, p)
    _marine(m, p)
