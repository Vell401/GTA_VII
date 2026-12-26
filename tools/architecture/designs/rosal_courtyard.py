"""Rosal, Suncrest's panadería. The gated shop and the open patio share a roof garden."""
from math import atan2, cos, degrees, hypot, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

TITLE = "Пекарня и кофейня Rosal"
CATEGORY = "Магазин"

WEST, EAST, FRONT, BACK = -8.08, 8.08, -6.23, 6.21
LEFT, RIGHT, COURT = -2.35, 3.39, 1.04
FLOOR, CEILING, DECK = .09, 3.65, 3.96
ENTRY = .52
PLAN = [(WEST, FRONT), (LEFT, FRONT), (LEFT, COURT), (RIGHT, COURT),
        (RIGHT, FRONT), (EAST, FRONT), (EAST, BACK), (WEST, BACK)]
# The city lighting pass anchors spot cones directly below the opal lenses.
PENDANTS = (
    (-6.04, 2.71, -4.02), (5.76, 2.66, -3.72),
    (ENTRY, 3.03, -.35), (ENTRY, 3.22, -6.11),
    (-.91, 6.26, 3.59),
)


class Wall:
    """The stationing grows along the facade and d points out of the building."""
    def __init__(self, m, start, end):
        self.m = m
        x, z = start
        dx, dz = end[0] - x, end[1] - z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.x, self.z, self.yaw = x, z, -degrees(atan2(dz, dx))

    def p(self, u, y, d):
        return self.x + self.tx*u + self.tz*d, y, self.z + self.tz*u - self.tx*d

    def panel(self, mat, a, b, low, high, inner, outer):
        self.m.box(mat, self.p((a+b)/2, (low+high)/2, (inner+outer)/2),
                   (b-a, high-low, outer-inner), self.yaw)

    def pane(self, mat, a, b, low, high, d):
        self.m.quad(mat, self.p(a, low, d), self.p(a, high, d),
                    self.p(b, high, d), self.p(b, low, d))

    def beam(self, mat, a, b, width, depth=None):
        self.m.beam(mat, self.p(*a), self.p(*b), width, depth)

    def ribbon(self, mat, bottom, top, inner, outer, *, wall=False, relief=False):
        for i in range(len(bottom)-1):
            ring = (bottom[i], top[i], top[i+1], bottom[i+1])
            face = [self.p(u, y, outer) for u, y in ring]
            back = [self.p(u, y, inner) for u, y in ring]
            self.m.quad(mat, *face)
            if not relief:
                self.m.quad(mat, *reversed(back))
            # The lintel top meets the soffit, and an applied moulding has
            # no exposed back. Keep the two cuts at either end of the run.
            sides = [3] if wall else [1, 3]
            if not i:
                sides.append(0)
            if i == len(bottom)-2:
                sides.append(2)
            for j in sides:
                k = (j+1) % 4
                self.m.quad(mat, face[j], back[j], back[k], face[k])

    def sign(self, text, u, y, d, width, height, ink="#ffe9ba"):
        self.m.sign(text, self.p(u, y, d), width, height, self.yaw, ink)


def build(m):
    rng = Random(621903)
    plaster = m.mat("Rosal vanilla lime plaster", "#f2dbb6", .85, finish="plaster")
    adobe = m.mat("Burnished apricot plaster", "#cf8060", .82, finish="plaster")
    stone = m.mat("Honey limestone", "#ddbf93", .73, finish="concrete")
    paving = m.mat("Courtyard light terrazzo", "#ead8bc", .72, finish="concrete")
    lining = m.mat("Limewashed bake room", "#f0d7b2", .84, finish="plaster")
    floor = m.mat("Rose quarry tile", "#ce9271", .84, finish="concrete")
    earth = m.mat("Terracotta coping", "#be593e", .76)
    clay = m.mat("Fired terra cotta ridge", "#df7952", .74)
    wood = m.mat("Rosal Spanish cedar", "#9d5638", .66, finish="wood")
    maple = m.mat("Maple kneading boards", "#d19b61", .65, finish="wood")
    iron = m.mat("Espresso ironwork", "#473837", .49, .35)
    blue = m.mat("Deep kingfisher glaze", "#165a5c", .31, .12)
    mint = m.mat("Aqua tile", "#55b4a1", .29, .10)
    navy = m.mat("Cobalt ceramic", "#2c5069", .30, .11)
    gold = m.mat("Brushed brass", "#e7ae54", .39, .53)
    linen = m.mat("Canvas and linen", "#fff1cc", .78)
    citron = m.mat("Marigold canvas", "#f1ad49", .79)
    amber = m.mat("Opal pendant glass", "#ffe4aa", .32, emission=.91)
    glow = m.mat("Copper oven glow", "#ff9148", .71, emission=.47)
    glass = m.mat("Clear display glazing", "#add7d9", .13, .045, alpha=.095)
    case_glass = m.mat("Rosal counter glass", "#cae8dc", .19, .035, alpha=.066)
    transom = m.mat("Rippled green fanlight glass", "#8dbcb6", .19, .06, alpha=.33)
    brick = m.mat("Rosal bread oven", "#b56142", .84, finish="brick")
    crumb = m.mat("Open floury scoring", "#ffe0a6", .87, emission=.13)
    crust = m.mat("Golden pastry", "#d58a45", .83, emission=.09)
    brown = m.mat("Dark hearth crust", "#a7592e", .82, emission=.08)
    pink = m.mat("Hibiscus icing", "#ef9390", .71, emission=.085)
    soil = m.mat("Coffee compost", "#58352a", .91)
    foliage = [m.mat("Rosal " + name, col, .84, double_sided=True)
               for name, col in (("dark leaves", "#376032"), ("leaves", "#628743"),
                                 ("leaf tips", "#8ca443"), ("bougainvillea", "#c72e73"),
                                 ("bracts", "#f35491"), ("calendula", "#ffba32"))]
    frond = m.cutout("Rosal courtyard date palms", Path("assets/landscape/date_frond.png"))
    walls = [Wall(m, a, b) for a, b in zip(PLAN, PLAN[1:]+PLAN[:1])]
    bakery, oven_side, patio, bar_side, cafe, east, rear, west = walls
    portal = Wall(m, (LEFT, FRONT), (RIGHT, FRONT))

    def outline(d):
        return [(x + d*(walls[i-1].tz + walls[i].tz), z - d*(walls[i-1].tx + walls[i].tx))
                for i, (x, z) in enumerate(PLAN)]

    # The low floor of the courtyard is a real walk surface. The piers and
    # closed glazing use structural faces for the architecture importer.
    m.prism(stone, outline(.045), 0., FLOOR-.022)
    m.prism(floor, outline(-.01), FLOOR-.022, FLOOR)
    m.prism(lining, outline(.012), CEILING, 3.76)
    m.prism(stone, outline(.174), 3.76, 3.87)
    m.prism(earth, outline(.101), 3.87, 3.94)
    m.prism(floor, outline(.012), 3.94, DECK)
    for i, w in enumerate(walls):
        l = -.07 if i not in (2, 3) else .07
        r = w.length + (-.07 if i in (1, 2) else .07)
        w.panel(plaster, l, r, DECK, 4.32, -.18, .07)
        w.panel(earth, l-.03, r+.03, 4.32, 4.416, -.216, .108)
        w.panel(clay, l-.04, r+.04, 4.416, 4.445, -.233, .121)
        # A slender dark guard keeps views into the garden from high angles.
        n = round(w.length/1.53)
        for k in range(n+1):
            u = .09 + (w.length-.18)*k/n
            w.panel(iron, u-.022, u+.022, 4.44, 5.016, -.131, -.079)
        for y in (4.72, 5.005):
            w.panel(iron, .034, w.length-.034, y, y+.034, -.13, -.081)

    def dado(w, a, b, top=.66):
        w.panel(blue, a, b, FLOOR, top, -.291, .012)
        w.panel(stone, a-.008, b+.008, FLOOR, .211, -.056, .086)
        w.panel(mint, a, b, top-.114, top-.034, .012, .041)
        w.panel(stone, a-.017, b+.017, top-.034, top+.041, -.292, .088)
        count = max(1, round((b-a)/.33))
        for j in range(count):
            u = a + (j+.5)*(b-a)/count
            k = min(.121, (b-a)*.409/count)
            y = (.211+top-.114)*.5
            for scale, d, hue in ((1., .017, linen), (.62, .022, clay if j%2 else mint)):
                m.quad(hue, *(w.p(u+du*scale*k, y+dy*scale*.113, d)
                             for du, dy in ((-1, 0), (0, 1), (1, 0), (0, -1))))

    def jamb(w, a, b):
        w.panel(plaster, a, b, .70, CEILING, -.29, .0)
        dado(w, a, b)
        w.panel(stone, a-.04, b+.04, 2.48, 2.595, -.056, .09)
        w.panel(earth, a-.015, b+.015, 2.454, 2.481, -.012, .064)

    def arch(w, a, b, spring, rise, opening=False):
        radius, u = (b-a)*.5, (a+b)*.5
        n = 16 if opening else 12
        def arc(extra):
            return [(u-(radius+extra)*cos(pi*i/n), spring+(rise+extra)*sin(pi*i/n))
                    for i in range(n+1)]
        curve = arc(0)
        # A full-depth reveal with opposing soffit, street face and room face.
        w.ribbon(plaster, curve, [(x, CEILING) for x, _ in curve], -.29, 0., wall=True)
        w.ribbon(stone, curve, arc(.137), -.013, .081, relief=True)
        w.ribbon(earth, arc(.137), arc(.186), -.012, .104, relief=True)
        for k in range(1, n):
            theta = k*pi/n
            stroke = [(theta-.006,.015), (theta-.006,.129),
                      (theta+.006,.129), (theta+.006,.015)]
            m.quad(adobe, *(w.p(u-(radius+r)*cos(q), spring+(rise+r)*sin(q), .084)
                            for q,r in stroke))
        w.panel(earth, u-.091, u+.091, spring+rise-.043, spring+rise+.196, .023, .129)
        if opening:
            return
        w.panel(blue, a, b, spring-.067, spring+.016, -.241, -.041)
        hub = w.p(u, spring-.003, -.156)
        for i in range(n):
            m.tri(transom, hub, w.p(*curve[i], -.156), w.p(*curve[i+1], -.156))
        for i in range(2, n, 2):
            w.beam(wood, (u, spring, -.106), (*curve[i], -.106), .039, .048)
        w.ribbon(gold, [(u+.31*(x-u), spring+.31*(y-spring)) for x,y in curve],
                 [(u+.36*(x-u), spring+.36*(y-spring)) for x,y in curve], -.107, -.071)

    def window(w, a, b, panes=2, base=.66, high=2.55, rise=.71):
        if base>.7:
            w.panel(adobe, a, b, FLOOR, base, -.29, -.001)
        else:
            dado(w, a, b)
        arch(w, a, b, high, rise)
        w.panel(wood, a, b, base+.042, base+.109, -.236, -.046)
        w.panel(stone, a-.034, b+.034, base, base+.065, -.242, .132)
        for i in range(panes):
            p, q = a+(b-a)*i/panes, a+(b-a)*(i+1)/panes
            w.pane(glass, p, q, base+.092, high-.055, -.137)
            w.panel(blue, p, q, high-.227, high-.187, -.205, -.066)
        for i in range(panes+1):
            u = a+(b-a)*i/panes
            w.panel(wood, u-.039, u+.039, base+.05, high-.047, -.235, -.048)
            w.panel(gold, u-.014, u+.014, base+.10, high-.059, -.051, -.035)


    def door(w, a, b, label):
        mid = (a+b)/2
        arch(w, a, b, 2.55, .66)
        w.panel(stone, a-.061, b+.061, .016, FLOOR+.035, -.341, .173)
        for u, s in ((a, 1), (b, -1)):
            w.panel(wood, u-.053, u+.053, FLOOR, 2.56, -.37, .007)
            w.panel(blue, u-.086, u+.086, .11, 2.523, -.034, .043)
            # Both leaves end just short of the stay.
            lo, hi = (a+.051, mid-.008) if s == 1 else (mid+.008, b-.051)
            for x in (lo+.041, hi-.041):
                w.panel(wood, x-.041, x+.041, FLOOR+.028, 2.33, -.308, -.196)
            for y, h in ((.124, .334), (.959, .067), (2.189, .136)):
                w.panel(wood, lo+.074, hi-.074, y, y+h, -.308, -.197)
            w.panel(gold, lo+.116, hi-.116, .163, .399, -.209, -.181)
            w.pane(glass, lo+.08, hi-.08, .446, 2.193, -.263)
            h = mid-s*.134
            w.panel(gold, h-.021, h+.021, .938, 1.34, -.159, -.113)
            for y in (.995, 1.291):
                w.panel(gold, h-.024, h+.024, y-.021, y+.021, -.269, -.141)
        w.panel(blue, a, b, 2.325, 2.503, -.317, -.084)
        w.sign(label, mid, 2.417, -.079, b-a-.18, .139)

    def elevation(w, openings):
        last = 0.
        for a, b, item in openings:
            jamb(w, last, a)
            if isinstance(item, str):
                door(w, a, b, item)
            else:
                window(w, a, b, *item)
            last = b
        jamb(w, last, w.length)

    elevation(bakery, [(.37, 3.17, (2,)), (3.54, 5.34, "PANADERIA")])
    elevation(oven_side, [(.67, 3.16, (2,)), (3.68, 6.62, (2,))])
    elevation(patio, [(.35, 1.55, (1,)), (1.895, 3.845, "BIENVENIDOS"), (4.19, 5.39, (1,))])
    elevation(bar_side, [(.6, 3.18, (2,)), (3.63, 6.77, (2,))])
    elevation(cafe, [(.454, 4.236, (3,))])
    elevation(east, [(.56, 3.9, (3,)), (4.41, 7.83, (2,)), (8.36, 11.83, (2, 1.18))])
    elevation(west, [(1.04, 3.79, (2, 1.35)), (4.42, 7.71, (2, 1.35)), (8.46, 11.48, (2, 1.49))])
    elevation(rear, [(.59, 3.93, (2,)), (4.45, 7.91, (2,)), (8.48, 11.99, (3, 1.36)),
                     (13.19, 15.18, "ENTREGAS")])

    # The covered arch frames the patio, but the centre remains open to the sky.
    for l, r in ((0, .66), (portal.length-.66, portal.length)):
        jamb(portal, l, r)
        for mat, w, low, high, reach in (
                (stone, .58, .01, .28, .185), (adobe, .48, .28, 2.35, .145),
                (stone, .579, 2.35, 2.455, .189), (earth, .645, 2.455, 2.55, .226)):
            u = (l+r)*.5
            portal.panel(mat, u-w/2, u+w/2, low, high, -.2, reach)
    arch(portal, .66, portal.length-.66, 2.55, .879, True)
    portal.panel(plaster, -.06, 5.8, 3.65, 4.318, -.54, .02)
    portal.panel(earth, -.083, 5.823, 4.318, 4.429, -.56, .104)
    portal.panel(blue, .35, 5.39, 3.655, 4.361, .025, .156)
    for y in (3.694, 4.312):
        portal.panel(gold, .39, 5.35, y, y+.019, .155, .177)
    portal.sign("R O S A L", portal.length/2, 4.012, .17, 3.04, .559)
    for w, text in ((bakery, "PAN DULCE"), (cafe, "CAFE"), (rear, "ROSAL   /   LUMA BAY")):
        size = min(w.length-.74, 6.0)
        centre = w.length*.5
        w.panel(blue, centre-size/2, centre+size/2, 3.987, 4.646, .074, .161)
        for y in (4.018, 4.584):
            w.panel(gold, centre-size/2+.033, centre+size/2-.033, y, y+.025, .165, .183)
        w.sign(text, centre, 4.311, .177, size-.389, .414)

    def rose(w, u, y, d, radius):
        # Five folded petals and a brass heart. Repeated on the patio mosaic.
        for j in range(5):
            q = j*tau/5
            def at(r, a, t):
                return w.p(u+radius*r*cos(q+a), y+radius*r*sin(q+a), d+t)
            rim = [at(r, a, t) for r, a, t in
                   ((.11, 0, .016), (.73, .49, .027), (1., .17, .013),
                    (1., -.17, .013), (.73, -.49, .027))]
            for i in range(len(rim)):
                m.tri(linen if i == 2 else clay, at(.58, 0, .052), rim[i-1], rim[i])
        w.panel(gold, u-.045, u+.045, y-.045, y+.045, d, d+.049)

    for x in (.807, 4.933):
        rose(portal, x, 4.006, .162, .232)
    # A two-sided porcelain blade on bronze outriggers identifies the shop along the walk.
    for y in (2.53, 3.28):
        m.box(gold, (-7.68, y, -6.822), (.06, .054, 1.23))
    m.box(iron, (-7.68, 2.895, -6.987), (.141, .804, .906))
    for sign in (-1, 1):
        m.box(blue, (-7.68+sign*.076, 2.895, -6.987), (.03, .756, .861))
        face = Wall(m, (-7.68+sign*.09, -6.987-.42*sign),
                    (-7.68+sign*.09, -6.987+.42*sign))
        rose(face, .42, 3.014, .01, .203)
        face.sign("LUMA BAY", .42, 2.674, .012, .778, .161)

    # Pitch the tiled canopies from individual wall plates to their outer ledger.
    def awning(w, left, right, span, top, drop, tone):
        n = max(3, round((right-left)/.29))
        for k in range(n):
            a, b = [left+(right-left)*i/n for i in (k, k+1)]
            def at(t, h):
                return w.p(t, top-drop*h, .052+span*h)
            m.quad(tone, at(a, 1), at(a, 0), at(b, 0), at(b, 1))
            w.beam(clay, (a, top+.024, .053), (a, top-drop+.024, span+.052), .072, .057)
            if k%2 == 0:
                w.panel(earth, a, b, top-drop-.101, top-drop-.035, span+.034, span+.063)
        w.panel(wood, left-.04, right+.04, top-drop-.148, top-drop+.003, span-.032, span+.037)
        for u in (left+.20, right-.20):
            w.beam(iron, (u, top-.899, .012), (u, top-drop-.068, span), .063)
            w.beam(wood, (u, top-.059, .01), (u, top-drop-.05, span+.039), .107)
    awning(bakery, .72, 5.48, 1.101, 3.66, .382, earth)
    awning(cafe, .19, 4.51, 1.104, 3.66, .381, earth)
    awning(rear, 12.64, 15.54, .366, 3.55, .146, earth)

    # The flush street apron rises only 35 mm. A stone edge and a double border
    # carry the eye to the café door on the far side of the patio.
    m.box(paving, (ENTRY, .0175, -3.221), (5.714, .035, 8.438))
    for s in (-1, 1):
        for off, w, mat in ((.89, .146, earth), (1.028, .068, blue), (2.452, .122, floor)):
            m.box(mat, (ENTRY+s*off, .0375, -3.28), (w, .005, 8.306))
    for i in range(10):
        z = -7.023+i*.793
        for sign in (-1, 1):
            x = ENTRY+sign*.89
            m.quad(linen, (x-.054, .041, z), (x, .041, z+.092),
                   (x+.054, .041, z), (x, .041, z-.092))
    for x in (-7.69, 7.71):
        m.cyl(iron, (x, 1.96, BACK+.182), .060, 3.85, 10)
        m.box(blue, (x, 3.868, BACK+.15), (.294, .343, .24))
        for y in (.32, 2.22, 3.53):
            m.box(gold, (x, y, BACK+.122), (.158, .058, .26))


    # Inside, keep a person-width aisle ahead of the bread case. The flour room
    # and the espresso bar have different depths, silhouettes and cutlery.
    def roll(x, y, z, rx, rz, h, tone, icing=None):
        def at(a, b, t):
            return x+rx*a, y+h*t, z+rz*b
        rings = [[at(r*cos(j*pi/4), r*sin(j*pi/4), t) for j in range(8)]
                 for t, r in ((.0, .85), (.51, 1.), (.92, .57))]
        for i in range(8):
            for j in range(2):
                a, b = rings[j], rings[j+1]
                m.quad(tone if j == 0 else icing or tone, a[i-1], b[i-1], b[i], a[i])
            m.tri(icing or tone, rings[-1][i], rings[-1][i-1], (x, y+h, z))
        if icing:
            # Three scored channels cross each sugary shell.
            for u in (-.39, .0, .39):
                c = tone if icing == crumb else crumb
                a = at(u-.15, -.64, .85)
                b = at(u, .0, 1.03)
                e = at(u+.15, .64, .85)
                for first, last in ((a, b), (b, e)):
                    m.quad(c, first, last, (last[0]+.012, *last[1:]), (first[0]+.012, *first[1:]))

    def case(x, z, size, base, pastries):
        m.box(blue, (x, (base+FLOOR)/2, z), (size, base-FLOOR, .74))
        span = size / 4
        for j in range(4):
            q = x+(j-1.5)*span
            m.box(wood, (q, base/2+.065, z-.385), (span-.019, base-.202, .04))
            m.box(maple, (q, base/2+.064, z-.412), (span-.117, base-.309, .037))
        m.box(stone, (x, base+.042, z), (size+.081, .084, .868))
        m.box(gold, (x, base+.061, z-.438), (size-.02, .012, .023))
        # One glazing pass at the front and an independent brass rear rail.
        a, b, u, v = x-size*.49, x+size*.49, z-.40, z+.36
        y = base+.084
        for k in (a, x, b):
            for t, h in ((u, .459), (v, .613)):
                m.box(gold, (k, y+h/2, t), (.023, h, .027))
            m.beam(gold, (k, y+.459, u), (k, y+.613, v), .019)
        for t, h in ((u, .459), (v, .613)):
            m.box(gold, (x, y+h, t), (b-a, .021, .034))
        m.quad(case_glass, (a,y,u), (a,y+.459,u), (b,y+.459,u), (b,y,u))
        m.quad(case_glass, (a,y+.459,u), (a,y+.613,v), (b,y+.613,v), (b,y+.459,u))
        for level in range(2):
            h = y+level*.178
            row = z-.182+level*.345
            for j in (-1, 1):
                k = x+j*size*.243
                width = size*.461
                m.box(wood, (k, (y+h)/2+.023, row), (width, h-y+.046, .331))
                m.box(linen, (k, h+.048, row), (width-.062, .009, .299))
                m.box(blue, (k-.18, h+.058, row-.171), (.214, .097, .023))
                m.box(crumb, (k-.18, h+.059, row-.185), (.135, .016, .004))
                n = 4 if pastries else 3
                for l in range(n):
                    q = k+width*.91*((l+.5)/n-.5)
                    r = width*.39/n
                    if pastries:
                        icing = (pink if j == 1 else crumb) if not level else None
                        roll(q, h+.054, row, r*.82, .122, .138, crust if j<0 else brown, icing)
                    else:
                        roll(q, h+.054, row, r, .108, .134, brown if level else crust, crumb if j<0 else None)

    case(-6.19, -4.85, 2.71, .887, True)
    case(5.83, -4.38, 2.92, .907, False)
    m.box(lining, (-5.27, 1.878, .24), (5.16, 3.58, .205))
    # A refractory arch and two iron doors around the glowing hearth.
    m.box(brick, (-4.03, 1.73, -.406), (2.47, 3.28, 1.04))
    for j in range(12):
        def stone_end(angle, radius):
            return -4.03+radius*cos(angle), 1.29+.795*radius*sin(angle)
        a, b = pi*j/12+.006, pi*(j+1)/12-.006
        m.profile(clay if j%3 else stone, [stone_end(a, .77), stone_end(b, .77),
                                          stone_end(b, .99), stone_end(a, .99)], -1.02, -.909)
    m.profile(iron, [(-4.81, .97), (-3.25, .97)] +
              [stone_end(i*pi/12, .78) for i in range(13)], -.953, -.919)
    m.box(glow, (-4.03, 1.212, -.962), (1.25, .168, .023))
    m.box(iron, (-4.03, 1.52, -.977), (1.03, .065, .069))
    m.box(stone, (-4.03, .997, -1.122), (2.13, .157, .755))
    m.box(iron, (-4.03, .566, -.951), (1.46, .451, .094))
    for x in (-4.55, -3.51):
        m.box(gold, (x, .628, -1.017), (.261, .053, .049))
    m.sign("HORNO", (-4.03, 2.61, -.932), 1.49, .274)

    def bread_rack(x, z, width):
        m.box(wood, (x, 1.68, z), (width, 2.98, .091))
        for s in (-1, 1):
            m.box(maple, (x+s*(width*.5-.056), 1.68, z-.22), (.112, 2.99, .56))
        for j in range(5):
            y = .573+j*.548
            m.box(maple, (x, y, z-.237), (width-.21, .074, .546))
            m.box(gold, (x, y+.146, z-.491), (width-.223, .027, .027))
            for i in range(4):
                u = x+(i-1.5)*(width-.258)/4
                if j == 3:
                    m.box(linen if i%2 else blue, (u, y+.197, z-.235), (.278, .319, .243))
                    m.box(clay, (u, y+.204, z-.362), (.171, .136, .015))
                else:
                    roll(u, y+.037, z-.241, (width-.258)*.111, .191, .21,
                         crust if (i+j)%3 else brown)
    bread_rack(-6.546, -.007, 2.215)
    bread_rack(-1.145, 5.57, 2.91)
    m.box(wood, (-5.244, .514, -2.202), (3.844, .848, .745))
    m.box(maple, (-5.244, .989, -2.202), (4.014, .104, .881))
    for j in range(5):
        roll(-6.54+j*.378, 1.042, -2.201, .16, .251, .148, crust, crumb if j%2 else None)
    # A separate service room encloses the stair up to the tiled rooftop head.
    m.box(lining, (-3.17, 1.879, 3.151), (.213, 3.573, 5.681))
    m.box(adobe, (-5.191, 1.879, 2.63), (3.87, 3.573, .196))
    m.box(blue, (-5.15, 1.276, 2.746), (1.614, 2.375, .094))
    for j in range(7):
        m.box(maple, (-5.15+.196*(j-3), 1.348, 2.813), (.173, 2.04, .063))
    for y in (.481, 1.972):
        m.box(iron, (-5.15, y, 2.88), (1.53, .075, .082))

    # Espresso group, grinders and a tiled back bar with a chalkboard.
    m.box(lining, (5.74, 1.87, .388), (4.16, 3.56, .215))
    m.box(blue, (5.74, 1.468, .245), (3.932, 2.661, .082))
    m.box(wood, (5.69, .576, -1.31), (3.67, .966, .804))
    m.box(stone, (5.69, 1.102, -1.31), (3.813, .095, .939))
    for k in range(14):
        m.box(clay if k%4 else gold, (4.075+.25*k, .58, -1.719), (.081, .864, .033))
    m.box(iron, (5.37, 1.203, -1.331), (1.542, .104, .677))
    m.box(mint, (5.37, 1.506, -1.176), (1.52, .553, .39))
    m.box(blue, (5.37, 1.793, -1.327), (1.587, .205, .64))
    m.box(gold, (5.37, 1.914, -1.327), (1.609, .034, .65))
    for x in (4.88, 5.36, 5.84):
        m.cyl(iron, (x, 1.631, -1.522), .089, .117, 9)
        m.box(wood, (x+.098, 1.584, -1.639), (.257, .038, .064), -18)
    for x in (6.59, 7.01):
        m.cyl(iron, (x, 1.417, -1.27), .139, .53, 10)
        m.cyl(gold, (x, 1.781, -1.27), .094, .219, 10, .171)
        m.cyl(brown, (x, 1.969, -1.27), .172, .173, 10)
        m.cyl(iron, (x, 2.066, -1.27), .183, .041, 10)
    m.box(gold, (5.74, 2.373, .156), (2.415, 1.003, .127))
    m.box(iron, (5.74, 2.373, .077), (2.305, .915, .052))
    for y,text in ((2.547, "CAFE DE OLLA"), (2.218, "CHOCOLATE")):
        m.sign(text, (5.74, y, .044), 2.076, .207)
    for x in (4.156, 7.33):
        for j in range(4):
            m.box(maple, (x, 1.27+.411*j, .027), (.556, .046, .41))
            for s in (-1, 1):
                m.cyl(earth if j%2 else linen, (x+.116*s,1.416+.411*j,.021), .087, .246, 8)
    m.box(stone, (2.58, .595, 4.318), (2.94, 1.011, .873))
    m.box(maple, (2.58, 1.134, 4.318), (3.013, .075, .93))
    for j in range(6):
        roll(1.48+.44*j, 1.172, 4.345, .193, .167, .183, crust)


    # Rounded bentwood seats, cafe crockery and stitched eight-panel shades.
    def cup(x, y, z, mat):
        # The saucer is flush with the tabletop and coffee closes the tapered
        # cup. Do not retain bottom caps inside the plate, cup or tabletop.
        def rim(r, h):
            return [(x+r*cos(a*pi/4), y+h, z+r*sin(a*pi/4)) for a in range(8)]
        saucer, low, high = rim(.11, .011), rim(.044, .011), rim(.062, .115)
        m._face(linen, saucer[::-1])
        for k in range(8):
            m.quad(mat, low[k-1], high[k-1], high[k], low[k])
        m._face(iron, high[::-1])
        m.box(gold, (x+.066, y+.077, z), (.045, .046, .019))

    def chair(x, y, z, yaw, tone):
        c, s = cos(yaw), sin(yaw)
        def p(u, h, v):
            return x+c*u+s*v, y+h, z-s*u+c*v
        m.box(tone, p(0,.462,0), (.44,.065,.434), degrees(yaw))
        for u in (-.175, .175):
            m.beam(iron, p(1.13*u,.01,-.202), p(u,.459,-.161), .036)
            m.beam(iron, p(1.13*u,.01,.208), p(u,.477,.161), .036)
            m.beam(iron, p(u,.477,.161), p(u,.869,.25), .036)
            m.beam(wood, p(u,.196,-.177), p(u,.196,.181), .031)
        for h, off in ((.727,.211), (.831,.245)):
            m.box(wood, p(0,h,off), (.462,.087,.043), degrees(yaw))

    def table(x, y, z, angle, shade=None, radius=1.53, third=False):
        m.cyl(iron, (x,y+.035,z), .229, .066, 12, .195)
        m.cyl(iron, (x,y+.372,z), .055, .662, 9)
        m.cyl(wood, (x,y+.728,z), .482, .075, 14)
        m.cyl(linen, (x,y+.772,z), .454, .016, 14)
        for j, a in enumerate((angle, angle+pi)):
            dx, dz = sin(a), cos(a)
            chair(x+dx*.799, y, z+dz*.799, a, blue if j else clay)
            cup(x+dx*.239+dz*.1, y+.78, z+dz*.239-dx*.1, blue if j else earth)
        if third:
            a = angle+pi*.502
            chair(x+sin(a)*.806, y, z+cos(a)*.806, a, navy)
        m.cyl(mint, (x-.241,y+.791,z+.031), .116, .021, 11)
        roll(x-.241, y+.802, z+.031, .089, .063, .045, crust)
        if shade is None:
            m.cyl(mint, (x,y+.899,z), .053, .237, 9, .038)
            for i in range(3):
                pt = (x+.06*cos(i*2.1),y+1.123+.031*(i%2),z+.06*sin(i*2.1))
                m.beam(foliage[0], (x,y+.963,z), pt, .009)
                m.cyl(citron, pt, .048, .058, 6, .039)
            return
        y0 = y+(2.31 if y>3 else 2.19)
        m.cyl(wood, (x, (y0+y+1.254)/2, z), .029, y0-y-.246, 9)
        def tip(a, r, h):
            return x+radius*r*cos(a+.22), y0+h, z+radius*r*sin(a+.22)
        hub = (x,y0+.488,z)
        for j in range(8):
            a, b = j*pi/4, (j+1)*pi/4
            c = (a+b)/2
            m.beam(wood, (x,y0+.06,z), tip(a,.978,-.028), .027)
            for start, end in ((a,c),(c,b)):
                fabric = shade if j%2 else linen
                edge = [tip(start, .924 if start == c else 1., 0),
                        tip(end, .924 if end == c else 1., 0)]
                centre = [tip(start, .52, .311), tip(end, .52, .311)]
                m.tri(fabric, hub, centre[1], centre[0])
                m.quad(fabric, centre[0], centre[1], edge[1], edge[0])
                m.tri(wood, (x,y0+.437,z), tip(start,.095,.414), tip(end,.095,.414))
                a0, b0 = edge
                m.quad(shade, a0, b0, (b0[0],y0-.11,b0[2]), (a0[0],y0-.11,a0[2]))
        m.cyl(gold, (x,y0+.516,z), .063, .105, 10, .034)

    m.two_sided.update((linen, citron, earth))
    table(-1.006, .035, -3.985, .067, citron, 1.058)
    table(2.139, .035, -2.265, -.106)
    table(5.788, FLOOR, 2.65, .041)
    table(5.695, FLOOR, 5.041, pi*.478)
    table(1.149, FLOOR, 2.716, pi*.46)
    table(-5.327, DECK, -3.717, .032, earth, 1.594, True)
    table(-2.268, DECK, 3.653, .049)
    table(.366, DECK, 3.573, -.052)
    table(5.473, DECK, -3.593, -.091, citron, 1.509, True)
    table(5.283, DECK, 3.349, .106, linen, 1.596, True)

    # The stair enclosure sits over the receiving room. Ridges and rounded
    # eaves follow the two pitches, with a genuine air gap under the ends.
    x0, x1, za, zb = -7.58, -4.707, .721, 5.34
    m.box(plaster, ((x0+x1)/2, 5.105, (za+zb)/2), (x1-x0,2.29,zb-za))
    m.box(adobe, ((x0+x1)/2, 4.141, (za+zb)/2), (x1-x0+.04,.334,zb-za+.041))
    ridge = (x0+x1)/2
    m.profile(stone, [(x0,6.248),(x1,6.248),(ridge,7.004)], za, zb)
    m.box(blue, (ridge,5.057,za-.052), (1.383,2.18,.19))
    for j in range(7):
        m.box(wood, (ridge+(j-3)*.153,5.029,za-.174), (.149,2.069,.07))
    for y in (4.38, 5.698):
        m.box(gold, (ridge, y, za-.219), (1.12,.071,.032))
    m.box(gold, (ridge+.342,5.03,za-.23), (.047,.296,.077))
    for y in (4.984, 5.28, 5.576):
        m.box(blue, (ridge, y, zb+.013), (1.353,.292,.04))
        for x in (-.30,.30):
            m.box(mint, (ridge+x,y,zb+.057), (.547,.213,.053))
    for side in (-1,1):
        a,b = (ridge,7.031), (ridge+side*1.713,6.144)
        m.profile(wood, [a,b,(b[0],b[1]-.098),(a[0],a[1]-.098)], za-.291, zb+.287)
        m.box(earth, (b[0],6.147,(za+zb)/2), (.122,.216,zb-za+.667))
        for i in range(21):
            z = za-.289+i*(zb-za+.58)/20
            # Half-round mission pans with open mouths at the eaves.
            def barrel(u, step):
                t = step*pi/5
                return a[0]+u*(b[0]-a[0]), a[1]+u*(b[1]-a[1])+.018+.107*sin(t), z+.1295*cos(t)
            for step in range(5):
                mat = clay if (i%4 == 2 or step == 1) else earth
                pts = [barrel(0,step),barrel(1,step),barrel(1,step+1),barrel(0,step+1)]
                m.quad(mat, *(pts if side>0 else reversed(pts)))
    m.box(earth, (ridge,7.127,(za+zb)/2), (.276,.163,zb-za+.924))
    for i in range(13):
        m.box(clay, (ridge,7.132,za-.322+i*.431), (.303,.178,.043))

    # A low slatted pergola, open to afternoon light on three sides.
    for x in (-3.61, -.914, 1.797):
        for z in (1.816, 5.359):
            m.box(stone, (x,4.147,z), (.337,.374,.337))
            m.box(wood, (x,5.533,z), (.194,2.518,.194))
            for y in (4.349,6.478):
                m.box(gold, (x,y,z), (.225,.064,.225))
            m.box(earth, (x,6.673,z), (.262,.149,.272))
            m.beam(wood, (x,6.072,z), (x,6.73,z+(.56 if z<3 else -.56)), .109, .133)
        m.box(wood, (x,6.792,3.588), (.22,.206,4.358))
    for z in (1.816, 5.359):
        m.box(earth, (-.91,6.773,z), (6.194,.229,.189))
        for x,s in [(-3.61,1),(1.797,-1)]:
            m.beam(wood, (x,6.097,z), (x+s*.611,6.729,z), .111, .133)
    for k in range(11):
        z = 1.539+.411*k
        m.box(clay if k%4 else earth, (-.902,6.973,z), (6.311,.16,.171))
        for x in (-4.084, 2.277):
            m.box(wood, (x,6.972,z), (.084,.166,.175))
    for x in (-3.65, 1.84):
        m.box(wood, (x,7.088,3.592), (.085,.075,4.394))
    # A seating bar and a cowl on the bakery's flue balance the front terrace.
    m.box(blue, (5.837,4.485,-.171), (2.246,1.05,.675))
    m.box(maple, (5.837,5.042,-.171), (2.412,.097,.768))
    for x in (4.938,5.341,6.41):
        cup(x,5.091,-.137,earth)
    m.box(adobe, (-3.158,4.661,-.827), (.823,1.404,.891))
    m.box(stone, (-3.158,5.412,-.827), (.994,.147,1.057))
    m.cyl(iron, (-3.158,5.858,-.827), .217,.776,12)
    m.cyl(gold, (-3.158,6.051,-.827), .238,.069,12)
    m.cyl(blue, (-3.158,6.302,-.827), .369,.164,14,.111)


    # Geometry for the lenses is independent of the street-light budget.
    for i, (x, y, z) in enumerate(PENDANTS):
        mount = CEILING if i < 4 else 6.893
        if i == 2:
            m.beam(iron, (x, 3.562, COURT), (x, 3.562, z-.085), .062)
            m.beam(iron, (x, 3.117, COURT), (x, 3.562, .249), .035)
            mount = 3.562
        elif i == 4:
            m.box(wood, (x, mount, z), (.101, .116, 1.122))
        m.cyl(iron, (x, (mount+y+.166)/2, z), .018, mount-y-.166, 7)
        m.cyl(gold, (x, y+.197, z), .088, .126, 10)
        m.cyl(blue, (x,y+.106,z), .274, .148, 14, .094)
        m.cyl(gold, (x,y+.042,z), .285, .036, 14)
        m.cyl(amber, (x,y,z), .185, .091, 14, .229)
    for x,z in [(-4.75,-1.689),(-3.71,-4.43),(2.259,3.98),(6.02,2.142)]:
        m.cyl(iron, (x,3.242,z), .019, .84, 6)
        m.cyl(blue, (x,2.765,z), .197, .143, 10, .061)
        m.cyl(amber, (x,2.673,z), .151, .076, 10, .169)

    def garland(start, end, sag, count):
        last = start
        for j in range(1, count+1):
            t = j/count
            x, y, z = (a+(b-a)*t for a,b in zip(start,end))
            y -= sag*4*t*(1-t)
            m.beam(iron, last, (x,y,z), .013)
            last = (x,y,z)
            if j < count:
                m.box(iron, (x,y-.054,z), (.048,.111,.048))
                m.cyl(amber, (x,y-.148,z), .062, .105, 6, .047)
    garland((LEFT,3.312,-3.02), (RIGHT,3.295,-4.18), .338, 10)
    garland((-3.601,6.657,5.361), (1.808,6.662,5.366), .322, 10)
    garland((-3.601,6.661,1.816), (1.808,6.681,1.812), .256, 8)

    # Sun-facing boxes carry overlapping leaf rosettes with paper-thin,
    # deliberately irregular bracts. Small clusters hang below the coping.
    def crown(x, y, z, radius, colour):
        phase = rng.random()*tau
        center = (x,y,z)
        for i in range(9):
            a = phase+i*2.399
            r = radius*rng.uniform(.63,1.02)
            dx, dz = cos(a)*r, sin(a)*r
            h = r*(.92-.155*i)
            left = (x+.39*dx+.39*dz, y+h*.48, z+.39*dz-.39*dx)
            right = (x+.47*dx-.39*dz, y+h*.50, z+.47*dz+.39*dx)
            high = (x+dx,y+h,z+dz)
            leaf = foliage[rng.choice((0,0,1,1,1,2))]
            m.tri(leaf, center, high, left)
            m.tri(leaf, high, center, right)
        if colour:
            for j in range(5):
                a = phase+2.399*j
                r = radius*rng.uniform(.44,.82)
                bx = x+cos(a)*r
                bz = z+sin(a)*r
                by = y+(1.09-j*.138)*radius
                m.tri(foliage[0], center, (bx,by,bz), (bx+.027,by+.006,bz))
                for i in range(3):
                    t = a+i*tau/3
                    r = radius*rng.uniform(.243,.387)
                    u, v = cos(t)*r, sin(t)*r
                    m.quad(foliage[5 if colour == 5 else 3+(i+j)%2],
                           (bx,by,bz), (bx+.59*u-.57*v,by+.27*r,bz+.59*v+.57*u),
                           (bx+u,by+.78*r,bz+v), (bx+.6*u+.51*v,by+.29*r,bz+.6*v-.51*u))

    def flower_box(x, y, z, length, wide, count, colour, along_z=False):
        span, depth = (wide,length) if along_z else (length,wide)
        m.box(adobe, (x,y+.243,z), (span,.486,depth))
        m.box(earth, (x,y+.452,z), (span+.052,.09,depth+.052))
        m.box(soil, (x,y+.497,z), (span-.077,.024,depth-.077))
        for i in range(count):
            u = length*((i+.5)/count-.5)
            v = .091*(-1)**i
            dx, dz = (v,u) if along_z else (u,v)
            crown(x+dx, y+.51, z+dz, rng.uniform(.357,.455), colour if i%4 != 2 else 0)

    flower_box(-5.238, DECK, -5.614, 4.411, .615, 10, 5)
    flower_box(-7.467, DECK, -2.539, 4.117, .603, 9, 3, True)
    flower_box(5.645, DECK, -5.625, 3.578, .618, 8, 3)
    flower_box(7.494, DECK, -2.895, 4.229, .561, 9, 5, True)
    flower_box(7.441, DECK, 2.388, 3.807, .609, 8, 3, True)
    flower_box(4.451, DECK, 5.648, 3.696, .618, 8, 3)
    flower_box(-.561, DECK, 5.685, 3.175, .501, 7, 5)
    flower_box(-2.798, DECK, -3.847, 3.286, .416, 7, 3, True)
    flower_box(3.83, DECK, -3.33, 3.117, .407, 7, 5, True)
    flower_box(-.969, .035, -1.164, 1.21, .53, 3, 5)
    flower_box(2.694, .035, -.655, .811, .471, 2, 3)

    # Draped vines on the side most visible from the southeast.
    for x in (3.77,4.24,4.84,5.39,5.91):
        z = 6.337
        m.beam(wood, (x,4.635,5.725), (x,4.673,z), .026)
        m.beam(wood, (x,4.673,z), (x,3.885,z+.014), .025)
        for i in range(3):
            crown(x+rng.uniform(-.05,.05),4.617-i*.306,z,.244,3 if i!=1 else 0)
    for x in (-3.453,-2.812,-2.271,1.28,1.863):
        for z in (4.72,5.201,5.59):
            crown(x,7.026,z,.342,3 if z>5 else 0)
    for z in (2.095,2.698,3.32,3.98):
        crown(-3.581,7.027,z,.336,5)
    for i in range(7):
        crown(1.803+.221*sin(i*1.25),4.975+i*.31,5.35+.187*cos(i*1.25),.279,3)
    m.box(adobe, (1.81,4.31,5.34), (.59,.707,.617))
    m.box(earth, (1.81,4.654,5.34), (.65,.097,.664))

    def palm(x, base, z, top, radius):
        m.cyl(earth, (x,base+.251,z), .309, .502, 12, .418)
        m.cyl(clay, (x,base+.487,z), .436, .093, 12)
        m.cyl(soil, (x,base+.53,z), .375, .034, 12)
        low = base+.545
        m.cyl(wood, (x,(low+top)/2,z), .129, top-low, 10, .072)
        for j in range(5):
            m.cyl(soil, (x,top-.084*j,z), .107, .071, 8, .126)
        for j in range(14):
            a = j*2.399
            r = radius*(1-j*.018)
            def point(t, u):
                v = t*r
                side = u*r*.277
                h = r*(.904*t-(1.413-.082*j)*t*t-.066*abs(u))
                return x+v*cos(a)-side*sin(a), top+h, z+v*sin(a)+side*cos(a)
            for k in range(8):
                a0, a1 = k/8, (k+1)/8
                for u,v in ((-1,0),(0,1)):
                    m._face(frond,(point(a0,u),point(a1,u),point(a1,v),point(a0,v)),
                            [((t+1)/2,1-s) for s,t in ((a0,u),(a1,u),(a1,v),(a0,v))])
    palm(6.946, DECK, 5.158, 6.539, 1.468)
    palm(-6.716, DECK, -.524, 6.437, 1.361)
    palm(2.223, .035, -5.082, 2.472, .892)


    # Dado panels meet edge to edge. Remove paired internal end caps so the
    # imported concave collision surface sees only the exterior of each seam.
    for material in (plaster, blue, mint):
        surface = m.surfaces[material]
        caps = {}
        removed = set()
        for i in range(0, len(surface.indices), 3):
            vertices = [surface.vertices[k] for k in surface.indices[i:i+3]]
            key = tuple(sorted(tuple(round(v, 6) for v in p) for p, _, _ in vertices))
            n = vertices[0][1]
            if key in caps:
                j, other = caps[key]
                if sum(a*b for a, b in zip(n, other)) < -.99999:
                    removed.update((i, j))
            else:
                caps[key] = i, n
        indices = [k for i in range(0, len(surface.indices), 3) if i not in removed
                   for k in surface.indices[i:i+3]]
        used = sorted(set(indices))
        remap = {k:i for i,k in enumerate(used)}
        surface.indices = [remap[k] for k in indices]
        surface.vertices = [surface.vertices[k] for k in used]
        surface.lookup = {v:i for i,v in enumerate(surface.vertices)}
