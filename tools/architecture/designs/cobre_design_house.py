"""Cobre, a small bridge and airfield design practice with a street exhibition room."""
from math import atan2, cos, degrees, hypot, pi, sin, sqrt


TITLE = "Проектное бюро Cobre"
CATEGORY = "Общественное здание"

FLOOR, DOOR, SHOP = .056, -4.22, -4.96
LEFT, RIGHT, BACK = -7.27, 7.49, 5.68
RADIUS, SEGMENTS = 2.34, 6
DECKS = (4.23, 7.63, 11.03, 14.43)
STUDIOS = ((-5.15, RIGHT), (-4.47, 7.12), (-2.62, 5.90))
DISPLAYS = (-3.46, 3.46)
LIGHTS = [
    ({"name": name, "translation": (x, 2.93, -3.49),
      "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": (1, .87, .71), "intensity": 2.15, "range": 5.0,
      "spot": {"innerConeAngle": .40, "outerConeAngle": .99}})
    for x, name in zip(DISPLAYS, ("Cobre drawing board", "Cobre span model"))
]


class Face:
    """Horizontal runs follow the footprint, with positive offsets outside."""
    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.u, self.v = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, x, y, d=0):
        return (self.x + x*self.u + d*self.v, y, self.z + x*self.v - d*self.u)

    def box(self, mat, x, y, d, w, h, depth):
        self.m.box(mat, self.p(x, y, d), (w, h, depth), self.yaw)

    def pane(self, mat, a, b, low, high, d=0):
        self.m.quad(mat, self.p(a, low, d), self.p(a, high, d),
                    self.p(b, high, d), self.p(b, low, d))

    def fin(self, c, u, low, high, depth, angle):
        # A tapered copper box section folds over a polished nose.
        a = angle*pi/180
        profile = ((-.048, .268), (.048, .268), (.033, -.249), (-.033, -.249))
        def ring(y):
            return [self.p(u + dx*cos(a)-dz*sin(a), y, depth + dx*sin(a)+dz*cos(a))
                    for dx, dz in profile]
        bottom, top = ring(low), ring(high)
        self.m.quad(c["copper"], *bottom)
        self.m.quad(c["copper"], *reversed(top))
        for i in range(4):
            self.m.quad(c["gold" if i == 1 else "copper"],
                        bottom[i-1], top[i-1], top[i], bottom[i])


def _plan(front, right, out=0):
    cx, cz, r = right-RADIUS, front+RADIUS, RADIUS+out
    corner = [(cx + r*sin(i*pi/(2*SEGMENTS)), cz - r*cos(i*pi/(2*SEGMENTS)))
              for i in range(SEGMENTS+1)]
    return [(LEFT-out, front-out), *corner, (right+out, BACK+out), (LEFT-out, BACK+out)]


def _band(m, plan, profile):
    """Sweep a folded edge and close just the two exposed horizontal faces."""
    previous = None
    for y, out, mat in profile:
        ring = [(x, y, z) for x, z in _plan(*plan, out)]
        if previous:
            for i in range(len(ring)):
                m.quad(mat, previous[i-1], ring[i-1], ring[i], previous[i])
        else:
            for i in range(len(ring)):
                m.tri(mat, (0, y, 0), ring[i-1], ring[i])
        previous = ring
    for i in range(len(ring)):
        m.tri(mat, (0, y, 0), ring[i], ring[i-1])


def _deck(m, c, plan, top):
    _band(m, plan, (
        (top-.43, .52, c["cream"]), (top-.37, .64, c["sand"]),
        (top-.16, .64, c["sand"]), (top-.16, .69, c["copper"]),
        (top-.07, .69, c["copper"]), (top-.04, .64, c["gold"]),
        (top-.04, .58, c["ink"]), (top, .58, c["zinc"]),
    ))


def _studio(m, c, level):
    base = DECKS[level]
    plan = STUDIOS[level]
    low, high = base+.55, base+2.91
    _band(m, plan, (
        (base, .06, c["ink"]), (base+.12, .06, c["ink"]), (base+.16, .19, c["sand"]),
        (low-.09, .19, c["sand"]), (low-.09, .24, c["gold"]), (low, .24, c["copper"]),
    ))
    _band(m, plan, ((high, .24, c["ink"]), (base+2.97, .24, c["ink"])))
    corners = _plan(*plan)
    corners[0] = (-5.35, plan[0])
    corners.append((LEFT, -1.60))
    for side, (a, b) in enumerate(zip(corners, corners[1:])):
        f = Face(m, a, b)
        front = side == 0
        curved = 0 < side <= SEGMENTS
        east = side == SEGMENTS+1
        count = 1 if curved else round(f.length / (1.55 if front or east else 1.94))
        pitch = f.length/count
        for i in range(count):
            u, end = i*pitch, (i+1)*pitch
            glass = c["sky"] if (i+level+side) % 4 == 2 else c["glass"]
            f.pane(glass, u, end, low, high-.47)
            f.pane(c["sky"], u, end, high-.47, high)
            pier = not (front or curved) and i % 3 == 1
            f.box(c["sand"] if pier else c["ink"], u, (low+high)/2,
                  .07, .32 if pier else .075, high-low, .215)
            # The deeper fins turn out from the narrow glazing bars. Their
            # polished leading edges carry round the corner on the lower floors.
            if front or east or (curved and level < 2):
                turn = 22 if front else (-16 if east else 0)
                f.fin(c, u, low, high, .29 if curved else .36, turn)
        f.box(c["ink"], f.length/2, high-.47, .034, f.length+.01, .063, .132)
        if front or east:
            f.box(c["ink"], f.length/2, high-.47, .225, f.length, .065, .32)
    # End the two returns against the stair core.
    for x, z in (corners[0], corners[-1]):
        m.box(c["ink"], (x, (low+high)/2, z), (.13, high-low, .13))


def _terrace(m, c, level):
    base = DECKS[level+1]
    points = _plan(*STUDIOS[level], .39)
    points[0] = (-5.27, points[0][1])
    points.append((LEFT-.39, -1.56))
    for a, b in zip(points, points[1:]):
        run = Face(m, a, b)
        count = max(1, round(run.length / 1.55))
        for j in range(count):
            run.box(c["ink"], run.length*j/count, base+.535, 0, .058, 1.07, .074)
        for height, mat, width in ((.16, c["ink"], .068), (1.085, c["copper"], .095)):
            run.box(mat, run.length/2, base+height, 0, run.length+.045, width, width)
        run.pane(c["screen"], 0, run.length, base+.16, base+1.07)

    # Built-in low seats are sheltered by the curved windscreen upstairs.
    if level == 1:
        m.box(c["ink"], (-5.172, base+1.23, -3.72), (.116, 2.46, 1.302))
        m.box(c["glass"], (-5.10, base+1.265, -3.72), (.036, 2.147, 1.086))
        m.box(c["gold"], (-5.05, base+1.155, -3.307), (.089, .519, .053))
        for x in (-3.1, 1.0):
            for dx in (-1.10, 1.10):
                m.box(c["sand"], (x+dx, base+.18, -4.28), (.29, .36, .44))
            for i in (-1, 0, 1):
                m.box(c["oak"], (x, base+.405, -4.28+i*.16), (2.92, .09, .146))


def _mark(m, c, x, y, z, size):
    # A two-legged drafting compass with a short, offset crossbar.
    for sign in (-1, 1):
        m.beam(c["gold"], (x, y+.31*size, z), (x+sign*.40*size, y-.37*size, z),
               .098*size, .098*size)
    m.box(c["gold"], (x-.054*size, y-.107*size, z-.024), (.71*size, .082*size, .095*size))
    pivot = [(x+size*.111*cos(i*pi/6), y+size*(.32+.111*sin(i*pi/6))) for i in range(12)]
    m.profile(c["light"], pivot, z-.074, z+.042)


def _stair(m, c):
    # A tall solid stair tower interrupts the curving office ribbons.
    x = -6.63
    m.box(c["sand"], (x, 7.83, -3.74), (2.82, 15.66, 4.52))
    m.box(c["stone"], (x, .21, -3.74), (2.94, .42, 4.64))
    for y in (4.05, 7.45, 10.85, 14.25):
        m.box(c["stone"], (x, y, -6.007), (2.82, .047, .026))
        m.box(c["stone"], (-8.046, y, -3.74), (.026, .047, 4.52))
    m.box(c["ink"], (x, 7.35, -6.025), (1.63, 12.86, .07))
    for side in (-1, 1):
        m.box(c["copper"], (x+side*.83, 7.35, -6.135), (.089, 13.02, .285))
    # A ventilated copper screen and repeated landing lights on the flank.
    for i in range(7):
        m.box(c["copper"], (x+(i-3)*.210, 7.35, -6.148), (.079, 12.86, .23), -18)
    for y in (2.32, 5.86, 9.26, 12.66):
        m.box(c["ink"], (-8.061, y, -3.82), (.06, 1.29, 2.95))
        m.box(c["glass"], (-8.109, y, -3.82), (.044, 1.15, 2.81))
        for sign in (-1, 1):
            m.box(c["copper"], (-8.155, y+sign*.632, -3.82), (.245, .096, 3.10))
            m.box(c["ink"], (-8.14, y, -3.82+sign*.48), (.097, 1.19, .069))
    m.box(c["ink"], (x, 14.75, -6.04), (1.63, 1.55, .108))
    _mark(m, c, x, 14.75, -6.145, 1.35)
    m.box(c["ink"], (x, 15.74, -3.74), (2.85, .16, 4.58))
    m.box(c["copper"], (x, 15.88, -3.74), (3.06, .12, 4.74))


def _roof(m, c):
    base = DECKS[-1]
    points = _plan(*STUDIOS[-1], .30)
    points[0] = (-5.30, points[0][1])
    points.append((LEFT-.30, -1.57))
    for a, b in zip(points, points[1:]):
        for y, mat, w, h in ((.155, c["ink"], .16, .31), (.345, c["copper"], .24, .075)):
            m.beam(mat, (a[0], base+y, a[1]), (b[0], base+y, b[1]), w, h)

    # Northlights with a steep glazed face and a long, seamed copper pitch.
    for x in (-2.63, .26):
        start, end = -1.58, 4.36
        left, right, peak = x-1.11, x+1.11, x+.43
        sill, top = base+.22, base+1.21
        m.profile(c["ink"], [(left, base), (right, base), (right, sill), (peak, top),
                             (left, sill)], start, end)
        for eave, mat in ((left, c["copper"]), (right, c["sky"])):
            face = [(eave, sill+.024, start), (peak, top+.024, start),
                    (peak, top+.024, end), (eave, sill+.024, end)]
            m.quad(mat, *(face if eave == right else reversed(face)))
            for j in range(7):
                z = start+(end-start)*j/6
                m.beam(c["zinc"], (eave, sill+.024, z), (peak, top+.024, z), .062)
        m.box(c["gold"], (peak, top+.045, (start+end)/2), (.14, .086, end-start+.12))
    for z in (1.66, 3.66):
        m.box(c["ink"], (3.59, base+.13, z), (2.10, .26, 1.64))
        m.box(c["zinc"], (3.59, base+.56, z), (2.02, .70, 1.54))
        for dx in (-.46, .46):
            m.cyl(c["ink"], (3.59+dx, base+.93, z), .405, .06, 12)
            for j in (-1, 0, 1):
                m.box(c["zinc"], (3.59+dx, base+.971, z+.14*j), (.69, .03, .04))


def _landing(m, c):
    p = _plan(SHOP, RIGHT, .16)
    m.prism(c["floor"], [p[0], (-2.26, -5.12), (-2.08, -5.85), (2.08, -5.85),
                         (2.26, -5.12), *p[1:]], 0, FLOOR)
    ramp = [(-2.08, .008, -6.48), (2.08, .008, -6.48),
            (2.08, FLOOR, -5.85), (-2.08, FLOOR, -5.85)]
    m.quad(c["stone"], *reversed(ramp))
    for i in (0, 1, 3):
        a, b = ramp[i], ramp[(i+1) % 4]
        m.quad(c["stone"], (a[0], 0, a[2]), a, b, (b[0], 0, b[2]))
    for side in (-1, 1):
        x = side*1.34
        m.box(c["copper"], (x, FLOOR+.002, -5.045), (.054, .004, 1.61))
        m.beam(c["copper"], (x, .010, -6.48), (x, FLOOR+.002, -5.85), .054, .004)
    # A shallow threshold and the gaskets sit behind the visitor's landing.
    m.box(c["zinc"], (0, FLOOR+.006, DOOR-.026), (2.70, .012, .216))


def _entrance(m, c):
    door = Face(m, (0, DOOR), (1, DOOR))
    for side in (-1, 1):
        m.box(c["sand"], (side*1.48, 1.938, -4.59), (.264, 3.764, .98))
        m.box(c["ink"], (side*1.48, .212, -4.59), (.285, .312, 1.01))
        m.box(c["copper"], (side*1.48, 1.87, -5.094), (.184, 2.98, .047))
        m.box(c["ink"], (side*1.041, 1.40, DOOR), (.086, 2.67, .145))
        m.box(c["ink"], (side*1.335, 1.40, DOOR), (.085, 2.67, .145))
        u = side*1.185
        door.pane(c["clear"], u-.136, u+.136, .068, 2.70)
        leaf = side*.499
        for dx in (-.457, .457):
            m.box(c["ink"], (leaf+dx, 1.38, DOOR), (.076, 2.62, .096))
        for y, h in ((.177, .218), (2.629, .133)):
            m.box(c["ink"], (leaf, y, DOOR), (.90, h, .088))
        m.box(c["copper"], (leaf, .166, DOOR-.05), (.789, .132, .02))
        door.pane(c["clear"], leaf-.43, leaf+.43, .28, 2.59)
        for y in (.882, 1.532):
            m.box(c["gold"], (side*.132, y, DOOR-.094), (.043, .048, .174))
        m.cyl(c["gold"], (side*.132, 1.207, DOOR-.172), .024, .758, 10)
        m.box(c["ink"], (side*.132, 1.21, DOOR+.084), (.04, .66, .113))
        # Two short safety decals on the clear leaves leave the model in view.
        for dx in (-.19, .19):
            door.pane(c["paper"], leaf+dx-.078, leaf+dx+.078, 1.211, 1.240, .006)
    m.box(c["ink"], (0, 2.788, DOOR), (2.724, .19, .161))
    door.pane(c["clear"], -1.37, 1.37, 2.88, 3.80)
    m.box(c["ink"], (1.477, 1.202, -5.144), (.168, .328, .078))
    m.box(c["light"], (1.477, 1.264, -5.187), (.11, .049, .013))
    for y in (1.142, 1.186):
        m.box(c["zinc"], (1.477, y, -5.188), (.089, .018, .013))

    # Twin tension rods brace a timber-lined, copper-edged entrance hood.
    m.box(c["oak"], (0, 3.146, -5.245), (4.72, .138, 2.14))
    for x in (-1.995, 1.995):
        m.beam(c["ink"], (x, 3.79, -4.98), (x, 3.215, -6.19), .071)
        m.box(c["copper"], (x, 3.78, -4.98), (.147, .15, .175))
    for x in (-.69, .69):
        m.box(c["light"], (x, 3.065, -5.315), (.082, .029, 1.38))
    m.box(c["ink"], (0, 3.32, -6.31), (4.78, .62, .204))
    m.box(c["copper"], (0, 3.65, -6.314), (4.84, .086, .265))
    m.box(c["gold"], (0, 3.026, -6.418), (4.78, .039, .048))
    _mark(m, c, 1.255, 3.333, -6.435, .527)
    m.sign("COBRE", (-.282, 3.329, -6.427), 2.32, .394, color="#fff4d8")


def _showroom(m, c):
    cap = DECKS[0]-.43
    front = _plan(SHOP, RIGHT)
    west = [(-5.235, SHOP), (-4.835, SHOP), (-2.07, SHOP), (-1.49, SHOP)]
    east = [(1.49, SHOP), (2.07, SHOP), (4.835, SHOP), *front[1:-2],
            (RIGHT, -.86), (RIGHT, 1.04)]
    for points in (west, east):
        for a, b in zip(points, points[1:]):
            f = Face(m, a, b)
            mid = f.length/2
            f.box(c["stone"], mid, .19, -.012, f.length+.035, .268, .29)
            f.box(c["copper"], mid, .342, -.015, f.length+.045, .052, .33)
            f.pane(c["clear"], 0, f.length, .355, 3.04)
            f.pane(c["screen"], 0, f.length, 3.04, cap)
            f.box(c["ink"], mid, 3.041, -.002, f.length+.036, .107, .16)
            f.box(c["ink"], mid, 3.729, -.022, f.length+.036, .157, .25)
            f.box(c["ink"], 0, 2.062, -.004, .076, 3.46, .14)
            f.box(c["gold"], 0, 1.70, .084, .049, 2.65, .041)
    m.box(c["cream"], (-5.285, 1.925, -.242), (.168, 3.75, 2.64))
    m.box(c["cream"], (1.135, 1.925, .97), (12.74, 3.75, .152))
    for x in (-4.99, -1.699, 1.699, 5.025):
        m.box(c["sand"], (x, 1.928, -4.594), (.258, 3.744, .336))
        m.box(c["stone"], (x, .252, -4.594), (.305, .392, .39))
    for x in DISPLAYS:
        for dx in (-.852, .852):
            m.box(c["ink"], (x+dx, 3.43, -3.49), (.026, .74, .026))
        m.box(c["copper"], (x, 3.061, -3.49), (2.13, .124, .182))
        m.box(c["light"], (x, 2.986, -3.49), (2.04, .03, .155))
    for z in (-2.21, -.13):
        m.box(c["oak"], (1.07, 3.685, z), (12.60, .23, .216))
        m.box(c["light"], (1.10, 3.556, z), (11.98, .031, .102))


def _service(m, c):
    # The rear workroom and plant access share a high, recessed window datum.
    m.box(c["sand"], (.11, 1.928, 3.36), (14.76, 3.744, 4.64))
    m.box(c["sand"], (-6.33, 1.928, -.22), (1.88, 3.744, 2.52))
    m.box(c["stone"], (.11, .242, 3.36), (14.90, .372, 4.78))
    runs = (((RIGHT, 1.04), (RIGHT, BACK)), ((RIGHT, BACK), (1.73, BACK)),
            ((-1.73, BACK), (LEFT, BACK)), ((LEFT, BACK), (LEFT, -1.48)))
    for a, b in runs:
        f = Face(m, a, b)
        mid, w = f.length/2, f.length-1.17
        f.box(c["ink"], mid, 2.193, .036, w, 1.72, .096)
        count = round(w / 1.23)
        for i in range(count):
            x = mid - w*.5 + (i+.5)*w/count
            f.pane(c["glass"], x-w/count*.5+.042, x+w/count*.5-.042, 1.42, 2.964, .093)
        for y in (1.362, 3.034):
            f.box(c["copper"], mid, y, .122, w+.206, .084, .355)
        for side in (-1, 1):
            f.box(c["stone"], mid+side*(w+.086)/2, 2.196, .072, .12, 1.744, .256)
        for i in range(3):
            f.box(c["zinc"], mid, .74+i*.134, .043, w-.32, .066, .098)
    rear = Face(m, (0, BACK), (-1, BACK))
    rear.box(c["ink"], 0, 1.47, .112, 3.28, 2.83, .129)
    for s in (-1, 1):
        rear.box(c["blue"], s*.74, 1.42, .19, 1.43, 2.71, .10)
        rear.box(c["glass"], s*.74, 2.02, .25, 1.16, .79, .039)
        rear.box(c["gold"], s*.123, 1.22, .296, .041, .46, .14)
        rear.box(c["copper"], s*1.56, 1.45, .186, .134, 2.83, .254)
    rear.box(c["ink"], 0, 2.96, .314, 3.59, .156, .652)
    rear.box(c["light"], 0, 2.87, .48, 1.22, .03, .095)
    for x in (-6.39, 3.81):
        m.cyl(c["zinc"], (x, 7.28, 6.113), .069, 14.15, 10)
        for y in (1.16, 4.36, 7.76, 11.16, 13.95):
            m.box(c["ink"], (x, y, 5.948), (.162, .086, .502))
        m.box(c["zinc"], (x, 14.41, 6.088), (.283, .281, .283))


def _span(m, c):
    """A two-pylon crossing over a blue inlet on the oak exhibition plinth."""
    x, z = DISPLAYS[1], -3.49
    m.box(c["ink"], (x, .143, z), (2.12, .174, .859))
    m.box(c["oak"], (x, .522, z), (2.24, .616, .957))
    m.box(c["blue"], (x, .561, z-.489), (2.014, .332, .029))
    m.box(c["gold"], (x, .527, z-.512), (.597, .138, .024))
    m.sign("ESTERO  1:200", (x, .527, z-.527), .512, .065, color="#193147")
    m.box(c["copper"], (x, .862, z), (2.46, .064, 1.144))
    m.box(c["paper"], (x, .925, z), (2.43, .062, 1.106))
    m.box(c["blue"], (x, .965, z), (1.311, .018, 1.08), 5)
    m.box(c["paper"], (x, 1.182, z), (2.245, .058, .226))
    m.box(c["zinc"], (x, 1.218, z), (2.23, .017, .178))
    for i in range(-6, 7):
        m.box(c["paper"], (x+i*.161, 1.23, z), (.093, .008, .016))
    for side in (-1, 1):
        m.box(c["paper"], (x, 1.237, z+side*.111), (2.246, .068, .013))
        # Contoured foam abutments and the workshop roofs of each bank.
        for i in range(3):
            m.box(c["stone"], (x+side*(.895+.044*i), .984+i*.054, z),
                  (.538-.09*i, .056, .952-.135*i))
        for i in (-1, 1):
            m.box(c["paper"], (x+side*.956, 1.197, z+i*.264), (.219, .163, .134))
            m.box(c["copper"], (x+side*.956, 1.292, z+i*.264), (.236, .036, .153))
        pylon = x+side*.494
        m.box(c["paper"], (pylon, 1.006, z), (.169, .067, .383))
        for hand in (-1, 1):
            m.beam(c["paper"], (pylon, 1.034, z+hand*.162),
                   (pylon, 1.901, z+hand*.033), .061, .048)
            for run in (-1, 1):
                for j in range(4):
                    m.beam(c["gold"], (pylon, 1.612+j*.085, z+hand*(.078-j*.012)),
                           (pylon+run*(.159+j*.104), 1.267, z+hand*.11), .012)
        m.box(c["copper"], (pylon, 1.911, z), (.087, .054, .129))


def _drawing_board(m, c):
    x, z = DISPLAYS[0], -3.49
    # The paper, clips, parallel rule and drawing share the board's slope.
    def p(u, v, lift=0):
        return (x+u, 1.133+.49*v+lift, z+v)

    def sheet(mat, lo, hi, a, b, lift):
        m.quad(mat, p(lo, a, lift), p(lo, b, lift), p(hi, b, lift), p(hi, a, lift))

    for dx in (-.714, .714):
        for side in (-1, 1):
            m.beam(c["oak"], (x+dx, FLOOR, z+side*.398), (x+dx, 1.068, z), .109, .093)
        m.beam(c["oak"], p(dx, -.432, -.083), p(dx, .432, -.083), .108, .104)
        m.box(c["ink"], (x+dx, .308, z), (.082, .071, .623))
    m.box(c["ink"], (x, .537, z+.19), (1.614, .083, .08))
    m.beam(c["oak"], p(0, -.536), p(0, .536), 2.135, .068)
    sheet(c["paper"], -.924, .924, -.431, .435, .041)
    sheet(c["blue"], -.831, .523, -.361, .371, .045)
    for v in (-.26, -.085, -.05, .254):
        sheet(c["paper"], -.75, .416, v, v+.013, .048)
    for u in (-.72, -.383, .053, .374):
        sheet(c["paper"], u, u+.011, -.295, .314, .049)
    for u in (-.38, .06):
        for side in (-1, 1):
            for j in range(3):
                m.beam(c["paper"], p(u, .113+j*.05, .052),
                       p(u+side*(.067+j*.063), -.05, .052), .009)
    for v in (.18, .24, .30):
        sheet(c["blue"], .66, .838, v, v+.022, .047)
    m.box(c["gold"], p(0, -.463, .064), (2.114, .035, .064))
    m.beam(c["gold"], p(.617, -.397, .068), p(.617, .454, .068), .036, .026)
    for dx in (-.673, .673):
        m.box(c["ink"], p(dx, .443, .061), (.141, .042, .08))

    # Articulated task lamp clamped to the high corner of the table.
    joint = (x+.87, 2.023, z+.17)
    shade = (x+.386, 1.87, z-.037)
    m.beam(c["ink"], p(.943, .464), joint, .034)
    m.beam(c["ink"], joint, shade, .034)
    m.cyl(c["copper"], shade, .158, .165, 12, top_radius=.055)
    m.cyl(c["light"], (shade[0], shade[1]-.089, shade[2]), .144, .026, 12)
    m.cyl(c["blue"], (x-1.129, .343, z-.228), .148, .574, 12)
    for dx, dz, h in ((-.055, .029, .58), (.052, .043, .71), (.023, -.056, .473)):
        m.cyl(c["paper"], (x-1.129+dx, .626+h/2, z-.228+dz), .046, h, 8)
    seat = (x+.194, .716, z+1.164)
    m.cyl(c["blue"], seat, .27, .096, 12)
    for j in range(3):
        a = j*2*pi/3
        m.beam(c["oak"], (seat[0]+.264*cos(a), FLOOR, seat[2]+.264*sin(a)),
               (seat[0]+.164*cos(a), .674, seat[2]+.164*sin(a)), .057)


def _waiting_area(m, c):
    # A quiet bench and a potted aloe sit inside the curved glass return.
    for z in (-1.71, -.387):
        m.box(c["ink"], (6.70, .245, z), (.58, .378, .094))
    m.box(c["oak"], (6.70, .457, -1.05), (.677, .075, 1.88))
    for z in (-1.511, -.589):
        m.box(c["blue"], (6.64, .552, z), (.566, .117, .891))
        m.box(c["blue"], (6.967, .779, z), (.121, .548, .891))
    x, z = 6.215, -2.843
    m.cyl(c["copper"], (x, .351, z), .253, .590, 12, top_radius=.373)
    m.cyl(c["ink"], (x, .653, z), .341, .028, 12)
    for j in range(18):
        a = j*2.40
        r, h = .50-.017*j, .83+.045*j
        u, v = cos(a), sin(a)
        stem = (x, .646, z)
        mid = (x+.43*r*u, h+.048, z+.43*r*v)
        tip = (x+r*u, h+.016*j, z+r*v)
        for side in (-1, 1):
            edge = (mid[0]+side*.087*v, mid[1]-.046, mid[2]-side*.087*u)
            m.tri(c["aloe"], stem, edge, mid)
            m.tri(c["aloe"], mid, edge, tip)


def _lobby(m, c):
    _drawing_board(m, c)
    _span(m, c)
    _waiting_area(m, c)
    # Rear sample wall. The swatches sit proud of the shadow back, with a
    # continuous light slot and a shallow bank of flat files below the shelves.
    x = DISPLAYS[0]
    m.box(c["ink"], (x, 1.54, .77), (3.17, 2.92, .172))
    for dx in (-1.542, 1.542):
        m.box(c["oak"], (x+dx, 1.55, .55), (.087, 2.97, .538))
    for i in range(4):
        y = .816+i*.692
        m.box(c["oak"], (x, y, .513), (3.11, .063, .484))
        if i < 3:
            for j in range(6):
                mat = ("sand", "oak", "blue", "copper", "paper", "stone")[(i*2+j) % 6]
                u = x+(j-2.5)*.49
                m.box(c[mat], (u, y+.302, .57), (.405, .531, .086))
                m.box(c["paper"], (u, y+.118, .516), (.192, .043, .026))
        for dx in (-.751, .751):
            m.box(c["oak"], (x+dx, .169+i*.16, .51), (1.478, .142, .459))
            m.box(c["gold"], (x+dx, .169+i*.16, .267), (.368, .025, .046))
    m.box(c["light"], (x, 2.840, .368), (2.869, .044, .044))

    # A bridge elevation on the pin board relates the display model to the plans.
    x = DISPLAYS[1]
    m.box(c["oak"], (x, 1.883, .79), (3.358, 1.956, .126))
    m.box(c["blue"], (x, 1.883, .709), (3.242, 1.836, .045))
    for y in (1.395, 1.727, 1.779):
        m.box(c["paper"], (x, y, .679), (2.99, .015, .026))
    for side in (-1, 1):
        u = x+side*.634
        m.box(c["paper"], (u, 1.987, .676), (.046, 1.181, .023))
        for direction in (-1, 1):
            for j in range(4):
                m.beam(c["paper"], (u, 2.122+.130*j, .68),
                       (u+direction*(.23+.126*j), 1.774, .68), .015)
    m.box(c["blue"], (6.161, 1.357, .797), (1.488, 2.603, .22))
    m.box(c["glass"], (6.161, 1.811, .672), (1.129, 1.248, .04))
    m.box(c["gold"], (5.62, 1.144, .637), (.055, .427, .124))
    m.box(c["ink"], (0, .497, -.667), (2.767, .882, .745))
    m.box(c["oak"], (0, .98, -.667), (2.882, .114, .858))
    for j in range(14):
        m.box(c["copper"], ((j-6.5)*.184, .547, -1.045), (.064, .763, .062))
    m.box(c["ink"], (0, 2.084, .810), (3.300, 1.824, .121))
    _mark(m, c, 0, 2.267, .695, 1.02)
    m.sign("DESIGN   •   ENGINEERING", (0, 1.649, .731), 2.847, .155, color="#ffe4ba")


def build(m):
    c = {
        "sand": m.mat("Cobre buff sandstone", "#e7c499", .83, finish="concrete"),
        "stone": m.mat("Cobre honed aggregate", "#ac9985", .74, finish="concrete"),
        "cream": m.mat("Warm lobby plaster", "#f7e1be", .84, finish="plaster"),
        "floor": m.mat("Cream chip terrazzo", "#e8d2b4", .68, finish="concrete"),
        "oak": m.mat("Oiled oak shelving", "#c68a54", .62, finish="wood"),
        "ink": m.mat("Cobre midnight blue enamel", "#193147", .42, .29),
        "blue": m.mat("Cobre blueprint indigo", "#205172", .54, .07),
        "zinc": m.mat("Cobre roof zinc", "#697779", .58, .34),
        "copper": m.mat("Cobre rolled copper", "#c66939", .42, .55),
        "gold": m.mat("Cobre bright hammered copper", "#ec9a52", .31, .54),
        "glass": m.mat("Cobre deep office glass", "#38647b", .18, .34),
        "sky": m.mat("Cobre sky office glass", "#7198a4", .21, .35),
        "screen": m.mat("Cobre blue windbreak", "#6ea2af", .17, .11, alpha=.34),
        "clear": m.mat("Low iron foyer glass", "#cbe3df", .135, .042, alpha=.106),
        "light": m.mat("Foyer light slots", "#ffe4b2", .33, emission=.74),
        "paper": m.mat("Cobre ivory drawing stock", "#fff1d2", .76, emission=.085),
        "aloe": m.mat("Cobre sea sage aloe", "#52795a", .71, double_sided=True),
    }
    _landing(m, c)
    _entrance(m, c)
    _showroom(m, c)
    _service(m, c)
    _lobby(m, c)
    _stair(m, c)
    _deck(m, c, STUDIOS[0], DECKS[0])
    for level, plan in enumerate(STUDIOS):
        _studio(m, c, level)
        _deck(m, c, plan, DECKS[level+1])
        if level < 2:
            _terrace(m, c, level)
    _roof(m, c)
