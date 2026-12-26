"""Mercado Alameda. Twin orange-cut gables, a covered paseo and a garden on the eaves."""

from math import atan2, cos, degrees, pi, sin, tau
from random import Random


TITLE = "Крытый рынок Mercado Alameda"
CATEGORY = "Магазин"

FLOOR = .054
DECK = 5.244
X, Z = 9.20, 7.32
# Centreline fittings below the truss, flanked by the two display lamps.
LENSES = ((0, 3.46, -5.40), (-3.68, 2.64, -6.32), (3.68, 2.64, -6.32))


class Front:
    """Local wall frame. d grows towards the customer."""

    def __init__(self, m, x, z, tx, tz):
        self.m = m
        self.x, self.z, self.tx, self.tz = x, z, tx, tz
        self.yaw = -degrees(atan2(tz, tx))

    def p(self, u, h, d=0):
        return self.x + u*self.tx + d*self.tz, h, self.z + u*self.tz - d*self.tx

    def box(self, mat, u, y, d, w, h, t):
        self.m.box(mat, self.p(u, y, d), (w, h, t), self.yaw)

    def bar(self, mat, a, b, w, h=None):
        self.m.beam(mat, self.p(*a), self.p(*b), w, h)

    def pane(self, mat, a, b, y0, y1, d):
        self.m.quad(mat, self.p(a, y0, d), self.p(a, y1, d),
                    self.p(b, y1, d), self.p(b, y0, d))

    def band(self, mat, bottom, top, front, back, soffit=True):
        """Continuous moulding with side returns and a finished reveal."""
        for i in range(len(bottom)-1):
            quad = bottom[i], top[i], top[i+1], bottom[i+1]
            a, b, c, e = (self.p(x, h, front) for x, h in quad)
            f, g, j, k = (self.p(x, h, back) for x, h in quad)
            self.m.quad(mat, a, b, c, e)
            self.m.quad(mat, k, j, g, f)
            self.m.quad(mat, b, g, j, c)
            if soffit:
                self.m.quad(mat, a, e, k, f)
            if i == 0:
                self.m.quad(mat, a, f, g, b)
            if i == len(bottom)-2:
                self.m.quad(mat, e, c, j, k)

    def words(self, text, u, h, d, width, height, ink="#fff0ca"):
        self.m.sign(text, self.p(u, h, d), width, height, self.yaw, ink)


def build(m):
    rng = Random(5413)
    plaster = m.mat("Alameda apricot plaster", "#ec9a71", .86, finish="plaster")
    stone = m.mat("Sunlit sandstone", "#ffdfad", .78, finish="concrete")
    paving = m.mat("Shell terrazzo", "#e0c3a0", .77, finish="concrete")
    lining = m.mat("Limewashed market walls", "#ffe4b6", .80, finish="plaster")
    tile = m.mat("Puebla glazed tile", "#17847c", .25)
    clay = m.mat("Red terracotta pots and skirting", "#b25a3e", .72)
    iron = m.mat("Bottle green cast iron", "#174c46", .44, .29)
    jade = m.mat("Veranda enamel", "#23786d", .41, .18)
    roof = m.mat("Pacific standing seam", "#438881", .45, .34)
    ridge = m.mat("Raised copper seams", "#83b4a1", .38, .36)
    gold = m.mat("Burnished brass", "#e0aa51", .32, .48)
    beam = m.mat("Oiled redwood", "#995334", .70, finish="wood")
    wood = m.mat("Golden ash", "#d19557", .66, finish="wood")
    cedar = m.mat("Produce box cedar", "#d19557", .66, finish="wood")
    oak = m.mat("Oiled oak shelving", "#d19557", .66, finish="wood")
    espresso = m.mat("Roast and joinery shadow", "#402f29", .78)
    cloth = m.mat("Emerald duck canvas", "#00816a", .80, double_sided=True)
    milk = m.mat("Buttermilk paint", "#fff0ce", .62, double_sided=True)
    citrus = m.mat("Valencia rind", "#fe9930", .55, emission=.12, double_sided=True)
    orange = m.mat("Valencia orange", "#fe9930", .55, emission=.12)
    red = m.mat("Market tomato", "#e34a32", .46, emission=.08)
    pear = m.mat("Bright lime", "#a9bf45", .50, emission=.08)
    bread = m.mat("Honey wheat crust", "#d98036", .74, emission=.12)
    leaf = m.mat("Bougainvillea", "#478536", .81, double_sided=True)
    pine = m.mat("Vine shadows", "#205831", .82, double_sided=True)
    rose = m.mat("Paper bracts", "#d92063", .80, double_sided=True)
    pink = m.mat("Blush petals", "#ff7394", .74, double_sided=True)
    clear = m.mat("Clear plate glass", "#afdcda", .13, .07, alpha=.105)
    honey = m.mat("Amber fanlight glass", "#ffbf62", .18, .10, emission=.18, alpha=.53)
    sky = m.mat("Clerestory glass", "#8dbfc0", .16, .21, alpha=.42)
    opal = m.mat("Lit opal pendant lens", "#ffe096", .26, emission=.89)

    north = Front(m, 0, -Z, 1, 0)
    south = Front(m, 0, Z, -1, 0)
    east = Front(m, X, 0, 0, 1)
    west = Front(m, -X, 0, 0, -1)
    sides = ((north, X, 5), (east, Z, 4), (south, X, 5), (west, Z, 4))

    def slab(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def lamp(x, y, z, top, scale=1):
        # y denotes the underside of the glowing lens.
        m.beam(iron, (x, y+.216*scale, z), (x, top, z), .026)
        m.cyl(jade, (x, y+.158*scale, z), .225*scale, .204*scale, 10, .072*scale)
        m.cyl(gold, (x, y+.064*scale, z), .235*scale, .038*scale, 10)
        m.cyl(opal, (x, y+.032*scale, z), .145*scale, .064*scale, 10, .211*scale)

    # Continuous low sill with a single plane under the pedestrian aisle.
    slab(paving, -9.53, 9.53, 0, FLOOR, -7.65, 7.65)
    for s in (-1, 1):
        m.box(tile, (1.42*s, .055, 0), (.092, .006, 15.18))
        m.box(clay, (1.54*s, .055, 0), (.035, .006, 15.18))
    for z in (-5.40, 0, 5.40):
        points = [(1.02*cos(i*pi/4), z+1.02*sin(i*pi/4)) for i in range(8)]
        m.prism(clay, points, .053, .057)
        for i in range(8):
            a = i*pi/4
            petal = [(.16*cos(a), z+.16*sin(a)), (.52*cos(a-.30), z+.52*sin(a-.30)),
                     (.91*cos(a), z+.91*sin(a)), (.52*cos(a+.30), z+.52*sin(a+.30))]
            m.prism(milk if i%2 else tile, petal, .056, .060)

    # Narrow double doors folded back along the reveals. No vehicle-size opening.
    def entrance(w):
        for s in (-1, 1):
            w.box(iron, s*.936, 1.503, -.23, .102, 2.90, .28)
            w.box(jade, s*1.25, .284, -.23, .53, .46, .22)
            w.pane(clear, s*1.25-.26, s*1.25+.26, .511, 2.54, -.275)
            w.box(wood, s*.874, 1.297, -.71, .10, 2.43, .082)
            w.box(wood, s*.874, 1.297, -.295, .10, 2.43, .078)
            w.box(wood, s*.874, 1.297, -1.125, .10, 2.43, .078)
            w.box(wood, s*.874, .323, -.71, .115, .49, .85)
            w.box(wood, s*.874, 2.454, -.71, .115, .123, .85)
            m.quad(clear, w.p(s*.874, .55, -.31), w.p(s*.874, .55, -1.10),
                   w.p(s*.874, 2.40, -1.10), w.p(s*.874, 2.40, -.31))
            w.box(gold, s*.948, 1.16, -1.075, .068, .405, .057)
            w.box(gold, s*.874, .270, -.71, .125, .25, .74)
        w.box(iron, 0, 2.743, -.194, 3.06, .425, .284)
        w.words("PASEO ALAMEDA", 0, 2.736, -.045, 2.495, .231)
        w.pane(wood, -1.38, 1.38, 2.56, 2.90, -.341)

    def arch(w, u, pitch, door):
        r, spring, rise = 1.51, 3.0, 1.31

        def curve(extra):
            return [(u-(r+extra)*cos(i*pi/12), spring+(rise+extra)*sin(i*pi/12))
                    for i in range(13)]

        inner, edge, outer = curve(0), curve(.132), curve(.20)
        w.band(stone, inner, edge, .308, -.257)
        # Nested mouldings share the intrados of the stone barrel.
        w.band(clay, edge, outer, .257, -.24, False)
        w.band(plaster, outer, [(x, 4.68) for x, _ in outer], .171, -.24, False)
        gap = pitch/2 - r - .20
        for s in (-1, 1):
            w.box(plaster, u+s*(pitch-gap)/2, 3.84, -.035, gap, 1.68, .408)
            w.box(iron, u+s*1.486, 1.505, -.219, .071, 2.90, .141)
        w.box(stone, u, 4.427, .276, .238, .356, .162)
        w.box(gold, u, 4.426, .363, .134, .208, .031)
        w.box(iron, u, 2.995, -.133, 3.04, .114, .31)
        w.box(gold, u, 3.011, .044, 3.03, .048, .068)
        for i, (a, b) in enumerate(zip(inner, inner[1:])):
            m.tri(honey if i in (0, 1, 4, 5, 6, 7, 10, 11) else sky,
                  w.p(u, spring, -.22), w.p(*a, -.22), w.p(*b, -.22))
            if i and i%2 == 0:
                w.bar(iron, (u, spring, -.131), (*a, -.131), .055, .074)
        if door:
            entrance(w)
            return
        w.box(clay, u, .239, -.021, 3.02, .370, .436)
        w.box(tile, u, .387, .186, 3.02, .10, .047)
        w.box(stone, u, .490, -.018, 3.083, .134, .581)
        w.pane(clear, u-r, u+r, .552, 2.942, -.211)
        for s in (-1, 1):
            w.box(jade, u+s*.946, 1.739, -.145, .062, 2.39, .142)
        w.box(iron, u, 2.343, -.138, 3.024, .053, .139)

    def awning(w, u, width, depth, door=False):
        y = 2.69 if door else 2.63
        body = iron if door else cloth
        tip = depth
        a, b = u-width/2, u+width/2
        w.bar(body, (u, 3.06, .186), (u, y, tip), width, .074)
        w.box(body, u, y-.087, tip, width, .20, .068)
        w.box(gold if door else milk, u, y-.166, tip+.035, width+.026, .035, .043)
        for s in (-1, 1):
            x = u+s*(width/2-.117)
            w.bar(milk, (x, 3.103, .188), (x, y+.04, tip), .051, .012)
            w.bar(iron, (x, 3.528, .343), (x, y+.065, tip-.074), .034)
            w.box(gold, x, 3.534, .304, .103, .116, .190)
        if door:
            w.words("ENTRADA", u, y-.066, tip+.041, 1.39, .129)
        else:
            for i in range(7):
                x = a+(b-a)*(i+.5)/7
                half = (b-a)/14
                edge = [(x-half*cos(k*pi/4), y-.183-.092*sin(k*pi/4)) for k in range(5)]
                for p, q in zip(edge, edge[1:]):
                    m.quad(body, w.p(*p, tip+.014), w.p(p[0], y-.154, tip+.014),
                           w.p(q[0], y-.154, tip+.014), w.p(*q, tip+.014))

    for w, extent, count in sides:
        pitch = 2*extent/count
        for j in range(count):
            u = -extent + (j+.5)*pitch
            door = count == 5 and j == 2
            arch(w, u, pitch, door)
            if door:
                awning(w, u, 3.42, 1.68 if w == north else 1.41, True)
            elif w in (north, south) or (w == east and j in (0, 2, 3)) or (w == west and j in (0, 3)):
                awning(w, u, 3.04, 1.46 if w == north else 1.31)
        for j in range(count):
            u = -extent+j*pitch
            width = pitch-3.02
            for mat, y, h, size in ((clay, .192, .276, .731), (stone, .375, .096, .739),
                                    (plaster, 1.580, 2.315, width), (stone, 2.788, .101, .711),
                                    (tile, 2.887, .099, .675), (stone, 2.973, .074, .788)):
                w.box(mat, u, y, 0, size, h, size)
            if j == 0:
                w.box(plaster, u, 3.838, 0, .477, 1.696, .474)
            else:
                w.box(stone, u, 1.601, .323, .201, 2.178, .052)
                w.box(tile, u, 2.435, .356, .153, .152, .036)
        for mat, y, h, proj in ((stone, 4.724, .088, .304), (plaster, 4.889, .242, .235),
                                (tile, 5.045, .070, .311), (stone, 5.140, .120, .419)):
            span = extent+proj if w in (north, south) else extent-.19
            w.box(mat, 0, y, (proj-.19)/2, span*2, h, proj+.19)

    # A gallery looks into the double-height aisle. Leave space for both stair
    # flights east of it, plus a clear landing in front of the upper garden doors.
    for x0, x1, z0, z1 in ((-9.42, 9.42, -7.54, -5.53), (-9.42, 9.42, 2.25, 7.54),
                           (-9.42, -1.92, -5.53, 2.25), (1.92, 9.42, -5.53, -3.89),
                           (1.92, 2.35, -3.89, 2.25), (5.24, 9.42, -3.89, 2.25),
                           (2.35, 5.24, 2.10, 2.25)):
        slab(lining, x0, x1, 4.813, 5.116, z0, z1)
        slab(paving, x0, x1, 5.116, DECK, z0, z1)

    rail_posts = set()

    def railing(a, b, y=DECK, height=1.02, spacing=.47):
        x, z = a
        dx, dz = b[0]-x, b[1]-z
        count = max(1, round((dx*dx+dz*dz)**.5/spacing))
        for i in range(count+1):
            t = i/count
            pos = (x+t*dx, y+height/2, z+t*dz)
            if pos not in rail_posts:
                rail_posts.add(pos)
                m.box(iron, pos, (.049, height, .049))
        for h, thick, mat in ((.126, .052, jade), (.84, .041, iron), (1, .085, wood)):
            m.beam(mat, (x, y+h*height, z), (b[0], y+h*height, b[1]), thick)

    for x in (-1.995, 1.995):
        railing((x, -5.51), (x, 2.20))
        for z in (-5.40, -1.71, 2.11):
            m.box(iron, (x, 2.445, z), (.194, 4.79, .194))
            m.box(jade, (x, .42, z), (.311, .734, .311))
            m.box(gold, (x, .808, z), (.32, .065, .32))
            m.box(wood, (x, 4.693, z), (.38, .249, .383))
            m.box(beam, (x, 4.68, z), (.197, .15, .601))
        m.box(beam, (x, 4.734, -1.63), (.241, .264, 7.91))
    for z in (-5.59, 2.31):
        railing((-1.92, z), (1.92, z))
    for z in (-5.40, -1.71, 2.11):
        m.box(beam, (0, 4.799, z), (4.38, .203, .187))
        for s in (-1, 1):
            m.beam(wood, (s*1.98, 3.981, z), (s*1.21, 4.716, z), .13)
        lamp(*(LENSES[0] if z == -5.40 else (0, 3.73, z)), 4.780, 1.44)

    # Fifteen 173 mm risers per flight and a level, full-width turn.
    mid = (FLOOR+DECK)/2
    slab(beam, 2.34, 5.25, mid-.215, mid, -3.897, -2.40)
    for x in (2.47, 5.107):
        m.box(beam, (x, mid/2, -3.713), (.136, mid, .144))
    for x, z0, z1, y0, y1 in ((4.523, 2.10, -2.40, FLOOR, mid),
                               (3.071, -2.40, 2.10, mid, DECK)):
        for i in range(15):
            t = (i+.5)/15
            z = z0+(z1-z0)*t
            top = y0+(y1-y0)*(i+1)/15
            m.box(wood, (x, top-.094, z), (1.441, .188, .30))
            for s in (-1, 1):
                if i%2 == 0:
                    m.box(iron, (x+s*.658, top+.411, z), (.049, .854, .049))
        for s in (-1, 1):
            at = x+s*.658
            m.beam(beam, (at, y0+.045, z0), (at, y1-.12, z1), .107, .200)
            m.beam(gold, (at, y0+.921, z0), (at, y1+.921, z1), .065)
    railing((2.413, -3.76), (5.181, -3.76), mid, .921)
    for x in (2.413, 5.181):
        railing((x, -3.76), (x, -2.40), mid, .921)
        for z in (-3.72, -2.53):
            m.box(beam, (x, (DECK+mid)/2-.087, z), (.09, DECK-mid-.16, .089))
    railing((2.30, -3.93), (5.30, -3.93))
    railing((5.294, -3.91), (5.294, 2.17))
    railing((3.826, 2.18), (5.306, 2.18))

    # Paired orange-cut transoms and a verdigris roof. The crown admits light
    # over the paseo while the lower solid wings shade the side galleries.
    half, front, rear = 5.66, -7.205, 4.16
    high_south = Front(m, 0, rear, -1, 0)
    high_north = Front(m, 0, front, 1, 0)
    for side in (-1, 1):
        x = half*side
        for mat, y, h, width in ((jade, 5.32, .174, .20), (wood, 7.92, .174, .168)):
            m.box(mat, (x, y, (front+rear)/2), (width, h, rear-front))
        for j in range(7):
            a = front + (rear-front)*j/6
            m.box(iron, (x, 6.627, a), (.176, 2.778, .144))
            if j == 6:
                continue
            b = front + (rear-front)*(j+1)/6
            z = (a+b)/2
            m.box(jade, (x, 7.298, z), (.123, .081, b-a))
            for y0, y1 in ((5.386, 7.294), (7.319, 7.895)):
                m.quad(sky, (x, y0, a), (x, y1, a), (x, y1, b), (x, y0, b))
            m.box(ridge, (x+side*.044, 7.79, z), (.173, .095, b-a))
        # Folded metal over timber rafters. The ridge of the clear strip is capped.
        def slope(xx):
            return 10.858-.465*abs(xx)

        for inner, outer in ((1.85, 6.19), (0, 1.85)):
            lo, hi = sorted((side*inner, side*outer))
            outline = [(lo, slope(lo)), (hi, slope(hi)),
                       (hi, slope(hi)+.166), (lo, slope(lo)+.166)]
            if inner:
                m.profile(roof, outline, front-.56, rear+.56)
            else:
                x = side*outer
                m.quad(sky, (0, slope(0)+.088, front-.51), (x, slope(x)+.088, front-.51),
                       (x, slope(x)+.088, rear+.51), (0, slope(0)+.088, rear+.51))
                m.box(gold, (x, slope(x)+.149, (front+rear)/2), (.15, .154, rear-front+1.16))
        eave = side*6.19
        m.box(iron, (eave, slope(eave)+.038, (front+rear)/2), (.184, .264, rear-front+1.24))
        m.box(ridge, (eave, slope(eave)+.161, (front+rear)/2), (.223, .077, rear-front+1.28))
        for j in range(14):
            z = front-.52+j*(rear-front+1.04)/13
            m.beam(ridge, (0, slope(0)+.177, z), (eave, slope(eave)+.177, z), .062, .068)
        for j in range(7):
            z = front+j*(rear-front)/6
            m.beam(beam, (0, slope(0)-.071, z), (eave, slope(eave)-.071, z), .126, .201)
    m.box(iron, (0, 10.971, (front+rear)/2), (.316, .241, rear-front+1.22))
    m.box(gold, (0, 11.094, (front+rear)/2), (.199, .077, rear-front+1.27))
    for j in (0, 2, 4, 6):
        z = front+j*(rear-front)/6
        m.box(beam, (0, 8.002, z), (11.52, .194, .18))
        m.box(wood, (0, 9.368, z), (.157, 2.738, .166))
        for s in (-1, 1):
            m.beam(wood, (0, 8.064, z), (s*3.47, 9.093, z), .109, .133)
            m.beam(wood, (s*5.61, 7.082, z), (s*4.68, 8.011, z), .105, .13)

    for w in (high_north, high_south):
        face = w == high_north
        # The south wall opens onto the wraparound terrace at the stair landing.
        for i in range(7):
            u = -half+2*half*i/6
            w.box(iron, u, 6.61, 0, .189, 2.775, .178)
            if i == 6 or (not face and i == 1):
                continue
            end = u+2*half/6
            w.pane(sky, u+.07, end-.07, 5.37, 7.868, -.074)
            w.box(jade, (u+end)/2, 5.457, 0, end-u, .427, .142)
            w.box(iron, (u+end)/2, 7.274, .003, end-u, .073, .186)
            w.box(gold, (u+end)/2, 5.691, .063, end-u, .068, .132)
        # A fan of amber and aquamarine glass below the roof truss.
        for i in range(12):
            u0 = -half+2*half*i/12
            u1 = -half+2*half*(i+1)/12
            a, b = slope(u0)-.07, slope(u1)-.07
            m.quad(honey if i%4 in (1, 2) else sky, w.p(u0, 8.0), w.p(u0, a),
                   w.p(u1, b), w.p(u1, 8.0))
            w.bar(iron, (u0, 8.0, .051), (u0, a, .051), .072)
        for s in (-1, 1):
            w.bar(iron, (0, 10.81, .11), (s*5.76, 8.126, .11), .159)
            w.bar(stone, (0, 10.75, .21), (s*5.73, 8.085, .21), .087)
        w.box(iron, 0, 7.939, .17, 11.56, .223, .30)
        w.box(iron, 0, 7.790, .346, 8.62, .807, .201)
        w.box(gold, 0, 7.409, .433, 8.65, .063, .082)
        w.words("MERCADO ALAMEDA", 0, 7.796, .461, 8.08, .594)

        # A cut orange with seven wedges in low relief. Two green leaves turn
        # this into a recognisable silhouette over both ends of the market.
        h = 9.105
        for r, d, mat in ((.947, .285, iron), (.881, .356, gold), (.805, .413, milk)):
            for k in range(24):
                a, b = k*tau/24, (k+1)*tau/24
                v = (r*cos(a), h+r*sin(a))
                e = (r*cos(b), h+r*sin(b))
                m.tri(mat, w.p(0, h, d), w.p(*e, d), w.p(*v, d))
                m.quad(mat, w.p(*v, d-.157), w.p(*v, d), w.p(*e, d), w.p(*e, d-.157))
        for k in range(7):
            a, b = k*tau/7+.043, (k+1)*tau/7-.043
            center = w.p(.119*cos((a+b)/2), h+.119*sin((a+b)/2), .424)
            pts = [w.p(.714*cos(a+(b-a)*t/4), h+.714*sin(a+(b-a)*t/4), .424) for t in range(5)]
            for p, q in zip(pts, pts[1:]):
                m.tri(citrus if k%3 else bread, center, q, p)
        for s in (-1, 1):
            a = w.p(0, 9.947, .433)
            b = w.p(s*1.132, 10.197 if s > 0 else 10.09, .424)
            m.tri(leaf, a, w.p(s*.42, 10.353, .526), b)
            m.tri(pine, a, b, w.p(s*.62, 9.817, .488))
            m.beam(gold, a, b, .053)

    # A curve of produce rests in each cedar tray. Only the exposed parts of
    # the fruit are modelled. The lower halves sink into a matching bed.
    def fruit(w, x, y, d, mat, r, length=1.0):
        a = rng.uniform(-.26, .26)
        ring = [w.p(x+r*length*cos(a+j*tau/6), y+.012, d+r*sin(a+j*tau/6)) for j in range(6)]
        top = [w.p(x+.71*r*length*cos(a+j*tau/6), y+.68*r, d+.71*r*sin(a+j*tau/6))
               for j in range(6)]
        crown = w.p(x, y+r*(.92 if length == 1 else .73), d)
        for i in range(6):
            m.quad(mat, ring[i-1], ring[i], top[i], top[i-1])
            m.tri(mat, top[i-1], top[i], crown)

    def tray(w, u, base, d, mat):
        w.box(cedar, u, base+.073, d, .705, .146, .525)
        w.box(mat, u, base+.151, d, .654, .025, .49)
        w.box(milk, u, base+.071, d+.264, .235, .076, .012)
        for j in (-1, 1):
            for i in (-1, 0, 1):
                fruit(w, u+i*.211+rng.uniform(-.012, .012), base+.144, d+j*.105,
                      mat, rng.uniform(.097, .112))
        for i in (-1, 1):
            fruit(w, u+i*.107, base+.242, d, mat, .104)

    def bouquet(w, u, y, d, colour):
        x, _, z = w.p(u, y, d)
        m.cyl(jade, (x, y+.172, z), .132, .344, 8, .186)
        m.cyl(gold, (x, y+.330, z), .194, .039, 8)
        for i in range(5):
            a = i*2.40+u
            r = .056+i*.044
            start = (x, y+.34, z)
            h = y+.88-.035*i
            tip = (x+r*cos(a), h, z+r*sin(a))
            m.beam(pine, start, tip, .016)
            mid = (x+r*.5*cos(a), y+.55, z+r*.5*sin(a))
            m.tri(leaf, mid, (mid[0]+.121*cos(a-.48), y+.619, mid[2]+.121*sin(a-.48)),
                  (mid[0]+.22*cos(a), y+.663, mid[2]+.22*sin(a)))
            for j in range(5):
                t = a+j*tau/5
                m.tri(colour, tip, (tip[0]+.145*cos(t-.40), h+.044, tip[2]+.145*sin(t-.40)),
                      (tip[0]+.145*cos(t+.40), h+.044, tip[2]+.145*sin(t+.40)))
            m.cyl(citrus, (tip[0], h+.021, tip[2]), .037, .042, 5)

    def counter(w, u, d, width, height):
        w.box(espresso, u, .14, d, width-.15, .172, .589)
        w.box(jade, u, (height+.195)/2, d, width-.072, height-.195, .647)
        w.box(oak, u, height-.046, d, width, .092, .752)
        w.box(gold, u, height-.124, d+.331, width-.033, .035, .035)
        for i in range(3):
            c = u+(i-1)*width/3.14
            w.pane(iron, c-width*.146, c+width*.146, .254, height-.193, d+.332)
            w.pane(tile, c-width*.137, c+width*.137, .286, height-.228, d+.339)

    def stock(w, u, d, y, kind):
        if kind == "fruit":
            for i, mat in enumerate((red, orange, pear)):
                tray(w, u+(i-1)*.753, y, d, mat)
        elif kind == "florist":
            for i, mat in enumerate((rose, pink, rose)):
                bouquet(w, u+(i-1)*.741, y, d, mat)
        elif kind == "bread":
            for i in (-1, 0, 1):
                xx = u+i*.778
                w.box(wood, xx, y+.046, d, .74, .092, .54)
                for j in (-1, 1):
                    fruit(w, xx, y+.081, d+.123*j, bread, .128, 2.63)
                    for t in (-1, 0, 1):
                        w.bar(milk, (xx+.132*t-.031, y+.178, d+.123*j-.036),
                              (xx+.132*t+.031, y+.178, d+.123*j+.036), .018)
        else:
            # Espresso machine, raised group head and a pair of takeaway cups.
            w.box(iron, u-.48, y+.062, d, 1.058, .123, .545)
            w.box(red, u-.48, y+.383, d-.173, .827, .53, .138)
            w.box(red, u-.48, y+.544, d, 1.019, .222, .503)
            for i in (-1, 1):
                x = u-.48+i*.216
                w.box(gold, x, y+.409, d+.126, .153, .076, .154)
                w.bar(espresso, (x, y+.396, d+.124), (x+.142, y+.401, d+.307), .034)
                m.cyl(milk, w.p(x, y+.184, d+.126), .059, .122, 8, .081)
            for i in range(3):
                x = u+.31+i*.267
                m.cyl(milk, w.p(x, y+.137, d+.043), .078, .274, 8, .104)
                m.cyl(espresso, w.p(x, y+.275, d+.043), .108, .023, 8)

    # A row of preserves, cartons, tins and illustrated labels on the walls
    # behind each counter. The gaps between runs expose the individual shelves.
    def shelf(w, u, d, width, phase):
        w.box(lining, u, 1.625, d-.064, width+.144, 3.14, .128)
        for s in (-1, 1):
            w.box(beam, u+s*(width/2+.033), 1.571, d+.12, .063, 2.986, .302)
        for j in range(3):
            y = 1.22+j*.494
            w.box(oak, u, y-.041, d+.158, width, .082, .324)
            for i in range(6):
                pitch = width/6
                x = u+(i-2.5)*pitch
                tint = (tile, pear, red, citrus, iron, clay)[(phase+j+i//2)%6]
                halfsize = pitch*.398
                h = .267 if i%3 else .346
                front = d+.242
                w.pane(tint, x-halfsize, x+halfsize, y, y+h, front)
                w.pane(milk, x-halfsize*.82, x+halfsize*.82, y+.089, y+.163, front+.005)
                for s in (-1, 1):
                    p = x+s*halfsize
                    a, b = (front, d+.04) if s > 0 else (d+.04, front)
                    m.quad(tint, w.p(p, y, a), w.p(p, y+h, a), w.p(p, y+h, b), w.p(p, y, b))
                m.quad(tint, w.p(x-halfsize, y+h, front), w.p(x-halfsize, y+h, d+.04),
                       w.p(x+halfsize, y+h, d+.04), w.p(x+halfsize, y+h, front))

    # Walk the display runs from the station to the little coffee window on
    # the garden side. The end cases are open to side views around each pier.
    for w, kinds in ((north, ("bread", "fruit", "florist", "coffee")),
                     (south, ("florist", "bread", "fruit", "coffee"))):
        for i, kind in enumerate(kinds):
            u = (-7.36, -3.68, 3.68, 7.36)[i]
            counter(w, u, -.941, 2.824, .816)
            stock(w, u, -.941, .816, kind)
            shelf(w, u, -2.098, 2.731, i+(2 if w == north else 1))
            lens = LENSES[i] if w == north and i in (1, 2) else w.p(u, 2.64, -1.0)
            lamp(*lens, 4.828, .86)
            w.box(iron, u, 2.79, -2.063, 2.72, .403, .161)
            title = {"fruit": "FRUTAS", "bread": "PAN DULCE", "coffee": "CAFÉ", "florist": "FLORES"}
            w.words(title[kind], u, 2.789, -1.972, 2.03, .239)
            # Finish the back of the low case, seen from inside the paseo.
            w.box(plaster, u, 1.658, -2.255, 3.66, 3.208, .076)
            w.box(wood, u, 3.222, -2.164, 3.637, .149, .426)
        for s in (-1, 1):
            u = s*1.873
            w.box(lining, u, 1.643, -1.347, .131, 3.175, 1.94)
            w.box(tile, u, .463, -1.287, .156, .818, 2.00)
            w.box(iron, u, 3.247, -1.250, .157, .121, 2.161)

    # Central stalls have working room towards the rear, with sight lines
    # through to the west windows. A juice counter fills the void below the stairs.
    inner = Front(m, -2.57, 0, 0, 1)
    for i, z in enumerate((-2.54, 1.48)):
        counter(inner, z, .028, 3.243, .951)
        stock(inner, z, .028, .951, "fruit" if i == 0 else "bread")
        shelf(inner, z, -2.213, 3.226, i)
        inner.box(iron, z, 2.972, -1.895, 3.23, .435, .105)
        inner.words(("LA HUERTA", "HORNO")[i], z, 2.973, -1.834, 2.427, .235)
        lamp(*inner.p(z, 2.884, -.284), 4.842)
        for s in (-1, 1):
            inner.box(beam, z+s*1.59, 2.394, -.241, .103, 4.68, .156)
    juice = Front(m, 2.362, 0, 0, -1)
    juice.box(plaster, .932, 1.341, -.095, 5.47, 2.574, .159)
    juice.box(tile, .932, 2.634, -.049, 5.51, .133, .256)
    juice.box(jade, .011, 2.061, .016, 3.04, .561, .109)
    juice.words("JUGOS ALAMEDA", .011, 2.064, .083, 2.77, .292)
    counter(juice, -.086, .404, 2.774, .959)
    for i, mat in enumerate((citrus, red, pear)):
        u = -.022+i*.414
        m.cyl(mat, juice.p(u, 1.228, .397), .145, .530, 10)
        m.cyl(milk, juice.p(u, 1.505, .397), .162, .045, 10)
        juice.box(gold, u, 1.119, .568, .066, .112, .132)
    tray(juice, -.774, .959, .425, orange)
    for w in (east, west):
        # The east wall backs onto the stair stringer. The western bar has a
        # low tiled backsplash with a line of smaller, raised pastry trays.
        w.box(lining, 0, 1.758, -3.162, 7.984, 3.407, .148)
        w.box(beam, 0, 3.39, -3.085, 8.113, .192, .173)
        for i, u in enumerate((-1.83, 1.83)):
            counter(w, u, -1.038, 2.897, .873)
            kind = ("bread", "fruit")[i] if w == east else ("coffee", "florist")[i]
            stock(w, u, -1.039, .873, kind)
            shelf(w, u, -2.954, 3.146, i+3)
            lamp(*w.p(u, 2.527, -1.342), 4.829, .885)
        for s in (-1, 1):
            w.box(wood, s*4.28, 1.537, -1.121, .098, 2.969, .087)
            w.box(wood, s*4.28, 1.537, -2.95, .098, 2.969, .087)
            w.box(iron, s*4.28, 2.978, -2.026, .141, .156, 2.147)
            w.bar(gold, (s*4.28, 2.30, -1.12), (s*4.28, 2.914, -1.76), .075)

    # Terrace furniture is set beside the rail, preserving both the stair
    # landing and a continuous path from the opening in the south gable.
    def table(x, z, y, angle):
        m.cyl(iron, (x, y+.038, z), .304, .076, 10)
        m.cyl(iron, (x, y+.398, z), .058, .711, 7)
        m.cyl(wood, (x, y+.746, z), .459, .076, 12)
        m.cyl(milk, (x+.073, y+.864, z-.041), .076, .16, 7, .049)
        for i in range(2):
            a = angle+i*pi
            cx, cz = x+.821*cos(a), z+.821*sin(a)
            f = Front(m, cx, cz, -sin(a), cos(a))
            f.box(jade, 0, y+.442, 0, .455, .064, .48)
            f.box(wood, 0, y+.754, .226, .447, .174, .058)
            for s in (-1, 1):
                f.box(iron, s*.181, y+.213, -.187, .041, .426, .041)
                f.box(iron, s*.181, y+.378, .207, .042, .756, .042)

    for x, z, a in ((-7.448, -3.231, 1.44), (-7.38, 1.25, 1.53),
                    (7.455, 2.71, 1.32), (7.414, -.94, 1.72), (-3.698, 5.832, -.14),
                    (-.228, 5.992, .27), (-3.32, -1.305, 1.58)):
        table(x, z, DECK, a)

    def parasol(x, z, radius):
        y = DECK+2.72
        m.cyl(wood, (x, DECK+1.376, z), .041, 2.752, 8)
        m.cyl(gold, (x, y+.041, z), .083, .189, 8, .045)
        def point(a, r, h):
            return x+radius*r*cos(a), y+h, z+radius*r*sin(a)
        for i in range(10):
            a, b = tau*i/10, tau*(i+1)/10
            mat = milk if i%2 else citrus
            mid = (a+b)/2
            o = (x, y, z)
            p, q = point(a, 1, -.453), point(b, 1, -.453)
            c = point(mid, 1.04, -.421)
            m.tri(mat, o, c, p)
            m.tri(mat, o, q, c)
            for u, v in ((p, c), (c, q)):
                def drop(t):
                    return t[0], t[1]-.155, t[2]
                m.quad(mat, u, v, drop(v), drop(u))
            m.beam(wood, (x, y-.052, z), p, .031)

    parasol(-3.698, 5.832, 1.42)
    parasol(-.228, 5.992, 1.30)
    parasol(-7.448, -3.231, 1.34)

    # A slatted loggia shades two tables under the far side of the roof.
    for x in (6.134, 8.974):
        for z in (-2.681, 1.087, 4.287):
            m.box(wood, (x, DECK+1.342, z), (.156, 2.69, .156))
            m.box(iron, (x, DECK+.244, z), (.204, .489, .204))
        m.box(beam, (x, 7.93, .814), (.164, .217, 7.464))
    for j in range(16):
        z = -2.777+j*.485
        m.box(wood, (7.619, 8.087, z), (3.424, .147, .169))
    for z in (-2.638, 1.08, 4.254):
        m.box(wood, (7.598, 7.741, z), (2.96, .163, .16))
        lamp(7.598, 7.391, z, 7.745, .716)

    # A low peach balustrade ties all the garden beds together. On the east,
    # passengers approaching from the station see the sign above the canopies.
    for w, extent, count in sides:
        width = 2*extent + (.28 if count == 5 else -.28)
        w.box(plaster, 0, 5.518, 0, width, .548, .28)
        w.box(stone, 0, 5.841, 0, width+.051, .098, .346)
        w.box(iron, 0, 6.287, -.010, width, .083, .098)
        for i in range(2*count+1):
            u = (i-count)*(extent-.053)/count
            w.box(iron, u, 6.052, -.010, .066, .429, .070)
        for s in (-1, 1):
            if w in (east, west):
                x = s*(extent-.174)
                m.cyl(iron, w.p(x, 2.571, .393), .067, 4.896, 10)
                w.box(jade, x, 4.716, .369, .248, .258, .253)
                for h in (.727, 2.275, 3.778):
                    w.box(gold, x, h, .383, .174, .058, .168)
    east.box(iron, 0, 5.673, .269, 7.087, .931, .249)
    for h in (5.259, 6.089):
        east.box(gold, 0, h, .394, 7.117, .062, .069)
    east.words("MERCADO ALAMEDA", 0, 5.67, .414, 6.731, .494)

    def spray(pos, r, angle, flowering):
        x, y, z = pos
        for i in range(5):
            a = angle+i*2.400
            h = (.75 if i < 2 else -.56)*r
            side = (x+r*.94*cos(a), y+h, z+r*.94*sin(a))
            edge = (x+r*.62*cos(a-.77), y+h*.41+.064, z+r*.62*sin(a-.77))
            m.tri(pine if i%2 else leaf, pos, edge, side)
            m.tri(leaf, pos, side,
                  (x+r*.73*cos(a+.68), y+h*.61-.023, z+r*.73*sin(a+.68)))
        if flowering:
            p = (x+r*.18*cos(angle), y+.066, z+r*.18*sin(angle))
            for i in range(6):
                a = angle+tau*i/6
                h = r*(.19+.57*sin(angle+i*1.72))
                u = (p[0]+r*.72*cos(a-.45), p[1]+h, p[2]+r*.72*sin(a-.45))
                v = (p[0]+r*.82*cos(a+.48), p[1]+h+.057, p[2]+r*.82*sin(a+.48))
                m.tri(rose if i%3 else pink, p, u, v)

    def stem(w, a, b, width):
        # Two crossing leaf-coloured ribbons are enough for the fine stems.
        side = (width*w.tx, 0, width*w.tz)
        dx, dy, dz = (b[i]-a[i] for i in range(3))
        along = dx*w.tz-dz*w.tx
        scale = width/(dy*dy+along*along)**.5
        normal = (-w.tz*dy*scale, along*scale, w.tx*dy*scale)
        for axis in (side, normal):
            def at(p, t):
                return tuple(p[i]+axis[i]*t for i in range(3))
            m.quad(pine, at(a, -.6), at(b, -.4), at(b, .4), at(a, .6))

    def planter(w, u, width, course):
        w.box(clay, u, 5.53, -.543, width, .572, .635)
        w.box(gold, u, 5.782, -.543, width+.054, .081, .680)
        w.box(espresso, u, 5.827, -.543, width-.092, .029, .536)
        count = round(width/.32)
        for i in range(count):
            x = u+width*((i+.5)/count-.5)
            y = 6.138+.222*sin(x*2.73+course)
            p, q = w.p(x, 5.828, -.491), w.p(x+.089, y, -.337)
            stem(w, p, q, .038)
            spray(q, rng.uniform(.337, .468), x, i%4 != 0)
            if i%2:
                continue
            b = w.p(x+.144, 6.082, .280)
            stem(w, q, b, .036)
            spray(b, .372, i, True)
            # Vary lengths so only a few flowering streamers reach the arch.
            steps = 2+(i*3+course)%5
            for k in range(steps):
                c = w.p(x+.168+.121*cos(k*1.636+x), 5.897-k*.228, .465+.033*sin(k+x))
                stem(w, b, c, .029)
                spray(c, .313-.023*k, x+k, k != steps-2)
                b = c

    for w, u, length, phase in ((north, -7.08, 3.18, 3), (north, 6.82, 3.72, 0),
                                (west, 3.48, 3.08, 2), (south, -6.31, 4.89, 1),
                                (south, 6.697, 3.93, 2), (east, 5.391, 1.74, 3),
                                (east, -5.389, 2.846, 4)):
        planter(w, u, length, phase)
