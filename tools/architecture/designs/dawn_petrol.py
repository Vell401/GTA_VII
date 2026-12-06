"""Dawn Service, a folded-wing filling station with a glass cashier and a tyre shop."""

from math import ceil, cos, hypot, pi, radians, sin, tau


TITLE = "АЗС Dawn Service"
CATEGORY = "Магазин"


def rounded(x0, x1, z0, z1, radius, steps=5):
    outline = []
    for x, z, start in ((x1-radius, z0+radius, -90), (x1-radius, z1-radius, 0),
                        (x0+radius, z1-radius, 90), (x0+radius, z0+radius, 180)):
        for i in range(steps+1):
            angle = radians(start + 90*i/steps)
            outline.append((x + radius*cos(angle), z + radius*sin(angle)))
    return outline


class Frame:
    def __init__(self, m, x, z, yaw=0):
        self.m, self.x, self.z, self.yaw = m, x, z, yaw
        self.c, self.s = cos(radians(yaw)), sin(radians(yaw))

    def p(self, u, y, v):
        return self.x + self.c*u + self.s*v, y, self.z - self.s*u + self.c*v

    def box(self, mat, u, y, v, w, h, d):
        self.m.box(mat, self.p(u, y, v), (w, h, d), self.yaw)

    def beam(self, mat, a, b, w, d=None):
        self.m.beam(mat, self.p(*a), self.p(*b), w, d)

    def slab(self, mat, outline, y0, y1):
        points = [self.p(u, 0, v) for u, v in outline]
        self.m.prism(mat, [(x, z) for x, _, z in points], y0, y1)

    def face(self, mat, outline, v0, v1):
        """A convex XY silhouette in the local facade plane."""
        area = sum(a[0]*b[1] - a[1]*b[0] for a, b in zip(outline, outline[1:] + outline[:1]))
        ring = outline if area > 0 else list(reversed(outline))
        a = [self.p(u, y, v0) for u, y in ring]
        b = [self.p(u, y, v1) for u, y in ring]
        for i in range(1, len(ring)-1):
            self.m.tri(mat, a[0], a[i+1], a[i])
            self.m.tri(mat, b[0], b[i], b[i+1])
        for j in range(len(ring)):
            self.m.quad(mat, a[j-1], a[j], b[j], b[j-1])

    def sign(self, text, u, y, v, w, h, color="#fff4d9"):
        self.m.sign(text, self.p(u, y, v), w, h, self.yaw, color)


def sweep(m, mat, line, radius, sides=8, plane_normal=None):
    """Transport a circular section down one unbroken hose or bent sign tube."""
    def unit(v):
        length = hypot(*v)
        return tuple(n/length for n in v)

    def cross(a, b):
        return a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]

    rings = []
    for i, p in enumerate(line):
        before, after = line[max(i-1, 0)], line[min(i+1, len(line)-1)]
        if i == 0 or i == len(line)-1:
            tangent = unit(tuple(b-a for a, b in zip(before, after)))
        else:
            inc = unit(tuple(q-a for a,q in zip(before,p)))
            out = unit(tuple(b-q for q,b in zip(p,after)))
            tangent = unit(tuple(a+b for a,b in zip(inc,out)))
        if plane_normal is not None:
            axis = plane_normal
        elif i == 0:
            axis = (0, 1, 0) if abs(tangent[1]) < .85 else (0, 0, 1)
        binormal = unit(cross(tangent, axis))
        axis = cross(binormal, tangent)
        rings.append([tuple(p[k] + radius*(cos(tau*j/sides)*axis[k] + sin(tau*j/sides)*binormal[k])
                            for k in range(3)) for j in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for j in range(sides):
            m.quad(mat, a[j-1], a[j], b[j], b[j-1])
    for j in range(sides):
        m.tri(mat, line[0], rings[0][j], rings[0][j-1])
        m.tri(mat, line[-1], rings[-1][j-1], rings[-1][j])


def fair_curve(knots):
    points = []
    for i, (b, c) in enumerate(zip(knots, knots[1:])):
        a, d = knots[max(i-1, 0)], knots[min(i+2, len(knots)-1)]
        for t in (0, .5):
            points.append(tuple(.5*((2*q) + (-p+r)*t + (2*p-5*q+4*r-s)*t*t +
                                   (-p+3*q-3*r+s)*t*t*t) for p, q, r, s in zip(a, b, c, d)))
    return points + [knots[-1]]


def build(m):
    paving = m.mat("Broomed shell aggregate", "#bcb5a4", .88, finish="concrete")
    curb = m.mat("Warm cast curb", "#a9a495", .82, finish="concrete")
    ivory = m.mat("Dawn cream porcelain", "#f0e2c4", .36, .12)
    blue = m.mat("Dawn marine blue enamel", "#24617a", .35, .29)
    navy = m.mat("Midnight blue chassis", "#263f4c", .45, .29)
    orange = m.mat("Vermilion baked enamel", "#df6546", .39, .16)
    gold = m.mat("Saffron baked enamel", "#e7ae4b", .36, .19)
    nickel = m.mat("Brushed aluminium", "#b3bfc0", .31, .62)
    seam = m.mat("Oxidised joint metal", "#697572", .56, .36)
    brick = m.mat("Pale sand workshop brick", "#c5ad8f", .84, finish="brick")
    tile = m.mat("Limewashed service block", "#d9cdb2", .79, finish="plaster")
    timber = m.mat("Oiled maple worktop", "#b88657", .64, finish="wood")
    glass = m.mat("Bowed plate glass", "#95bfcc", .16, .035, alpha=.19)
    wired = m.mat("Wired blue shop glass", "#8eafb4", .28, .08, alpha=.47)
    hose = m.mat("Woven fuel hose rubber", "#282f31", .75)
    tyre = m.mat("Graphite tyre rubber", "#384042", .81)
    tread = m.mat("Scuffed tread shoulders", "#44494a", .83)
    dial = m.mat("Dark instrument glass", "#23312f", .26, .12)
    opal = m.mat("Warm opal lens", "#ffe4a8", .28, emission=.53)
    apron = Frame(m, 0, 0)
    apron.slab(paving, rounded(-15.35, 15.10, -9.60, 6.05, .64), 0, .055)
    for x in (-11.6, -4.1, 4.1, 11.6):
        apron.box(curb, x, .056, -1.78, .023, .004, 15.40)
    for z in (-6.7, -.1, 4.1):
        apron.box(curb, -.12, .057, z, 29.90, .004, .022)

    # Wings change chord, sweep and dihedral along their span. The open forecourt
    # passes beneath one continuous airfoil with a deep central rib and fine tips.
    stations = [(-15.70, -7.29, -4.28, 5.85), (-13.18, -7.33, -.03, 5.20),
                (-7.36, -6.94, 1.24, 4.78), (.25, -6.82, 1.60, 4.66),
                (7.12, -7.33, 1.48, 4.93), (12.50, -8.13, .33, 5.50),
                (15.82, -8.78, -3.76, 6.48)]
    chord = [(0, .27, .39), (.055, .15, .55), (.27, .035, .63),
             (.66, 0, .53), (.92, .075, .32), (1, .14, .19)]

    def sample(rows, key):
        for a, b in zip(rows, rows[1:]):
            if key <= b[0] + 1e-8:
                ratio = (key-a[0])/(b[0]-a[0])
                return [p + (q-p)*ratio for p, q in zip(a[1:], b[1:])]
        raise ValueError(f"Wing station outside section: {key}")

    def wing(x, along, surface=0):
        fore, aft, level = sample(stations, x)
        underside, depth = sample(chord, along)
        return x, level + underside + depth*surface, fore + (aft-fore)*along

    span = [stations[0][0]]
    for a, b in zip(stations, stations[1:]):
        count = ceil((b[0]-a[0])/2.3)
        span.extend(a[0]+(b[0]-a[0])*j/count for j in range(1, count+1))
    for x0, x1 in zip(span, span[1:]):
        for (s0, *_), (s1, *_) in zip(chord, chord[1:]):
            for level, mat in ((0, ivory), (1, gold if s0 == 0 else ivory)):
                a, b, c, d = (wing(x, s, level) for x, s in ((x0,s0),(x1,s0),(x1,s1),(x0,s1)))
                m.tri(mat, a, c if level else b, b if level else c)
                m.tri(mat, a, d if level else c, c if level else d)
            if x0 != span[0]:
                a, b = wing(x0, s0, 1), wing(x0, s1, 1)
                m.beam(nickel, (a[0], a[1]+.010, a[2]), (b[0], b[1]+.010, b[2]), .031, .028)
    perimeter = ([(x, 0) for x in span] + [(span[-1], c[0]) for c in chord[1:]] +
                 [(x, 1) for x in reversed(span[:-1])] + [(span[0], c[0]) for c in reversed(chord[1:-1])])
    for a, b in zip(perimeter, perimeter[1:]+perimeter[:1]):
        for mat, lo, hi in ((nickel, 0, .13), (blue, .13, .67), (orange, .67, .86), (ivory, .86, 1)):
            m.quad(mat, wing(*a, lo), wing(*a, hi), wing(*b, hi), wing(*b, lo))

    def roof_at(x, z):
        front, back, _ = sample(stations, x)
        return wing(x, (z-front)/(back-front))[1]

    def sunrise(frame, u, y, v, r, sun, stripe):
        arc = [(u + r*cos(pi*i/18), y + r*sin(pi*i/18)) for i in range(19)]
        frame.face(sun, arc, v-.028, v)
        for dy, width in ((-.17, 2.64), (-.42, 2.06)):
            frame.box(stripe, u, y+r*dy, v-.011, width*r, .105*r, .032)

    def dispenser(island, grade, enamel):
        center = island.p(0, 0, -.62)
        cabinet = Frame(m, center[0], center[2], island.yaw-90)
        cabinet.box(navy, 0, .296, 0, 1.02, .17, .66)
        cabinet.face(blue, [(-.48,.37),(.48,.37),(.54,1.08),(.44,1.21),
                            (-.44,1.21),(-.54,1.08)], -.288, .288)
        cabinet.box(nickel, 0, 1.145, 0, 1.035, .052, .62)
        cabinet.face(ivory, [(-.47,1.15),(.47,1.15),(.574,1.35),(.574,2.01),
                             (.48,2.12),(-.48,2.12),(-.574,2.01),(-.574,1.35)], -.323, .323)
        cabinet.face(enamel, [(-.604,2.02),(.604,2.02),(.66,2.16),(.60,2.22),
                              (-.60,2.22),(-.66,2.16)], -.382, .382)
        for side in (0, 180):
            f = Frame(m, center[0], center[2], cabinet.yaw+side)
            f.box(nickel, -.096, 1.57, -.333, .777, .59, .043)
            f.box(dial, -.096, 1.61, -.362, .701, .39, .035)
            f.sign("0.00", -.10, 1.681, -.384, .45, .116, "#d4ecc5")
            f.sign("0.000", -.10, 1.515, -.384, .45, .103, "#c8dbc0")
            f.box(navy, -.128, 1.330, -.364, .373, .057, .045)
            f.box(navy, -.128, 1.929, -.333, .455, .164, .034)
            f.sign(grade, -.128, 1.929, -.357, .338, .137)
            sunrise(f, -.05, .838, -.286, .147, gold, ivory)
            f.sign("DAWN", -.05, .608, -.295, .488, .117)
            f.box(navy, .435, 1.352, -.339, .196, .417, .074)
            f.box(seam, .446, 1.488, -.401, .124, .103, .091)
            # The high swivel feeds a side loop. Both ends are mechanically joined:
            # a swaged ferrule at the swivel and a metal tail on the holstered nozzle.
            f.box(nickel, .578, 1.866, -.128, .093, .114, .144)
            knots = [(.617,1.865,-.128),(.735,1.834,-.132),(.820,1.538,-.143),
                     (.865,.906,-.180),(.833,.524,-.259),(.703,.425,-.408),
                     (.548,.522,-.536),(.466,.747,-.560),(.456,1.066,-.527)]
            sweep(m, hose, [f.p(*p) for p in fair_curve(knots)], .026, 8)
            f.beam(nickel, (.456,1.047,-.527),(.454,1.118,-.522), .066)
            f.beam(enamel, (.454,1.106,-.521),(.389,1.341,-.532), .084, .092)
            f.beam(nickel, (.389,1.329,-.530),(.444,1.471,-.414), .041)
            for a, b in (((.444,1.136,-.518),(.526,1.178,-.524)),
                          ((.526,1.178,-.524),(.482,1.314,-.528)),
                          ((.482,1.314,-.528),(.398,1.329,-.530))):
                f.beam(navy, a, b, .026)

    for x, grade, enamel in ((-8.1,"87",blue), (0,"89",gold), (8.1,"91",orange)):
        island = Frame(m, x, -3.10, 18)
        island.slab(curb, rounded(-.88,.88,-2.62,2.50,.73), .055, .185)
        island.slab(ivory, rounded(-.852,.852,-2.594,2.474,.705), .185, .211)
        for v in (-2.12, 2.03):
            guard = [(-.43,.211,v),(-.43,.598,v),(-.33,.717,v),(.33,.717,v),(.43,.598,v),(.43,.211,v)]
            sweep(m, gold, [island.p(*p) for p in fair_curve(guard)], .046)
            for u in (-.43,.43):
                m.cyl(nickel, island.p(u,.234,v), .095,.046,14)
        dispenser(island, grade, enamel)
        island.box(nickel, 0, .265, 1.18, .67, .108, .73)
        foot, fork = island.p(0,.307,1.18), island.p(.37,2.35,.90)
        m.beam(blue, foot, fork, .32, .39)
        for lateral, depth in ((-1.09,-1.47), (1.01,2.64)):
            px, _, pz = island.p(lateral,0,depth)
            crown = (px, roof_at(px,pz)+.016, pz)
            m.beam(blue, fork, crown, .212, .275)
            m.box(nickel, (px,crown[1]-.041,pz), (.52,.11,.52), island.yaw)
        for u in (-.245,.245):
            for v in (.907,1.45):
                m.cyl(seam, island.p(u,.331,v), .037,.026,8)
    for x in (-11.65,-4.05,4.05,11.65):
        for z in (-4.65,-1.40):
            h = roof_at(x,z)
            m.box(navy,(x,h-.043,z),(1.05,.10,.46))
            m.box(opal,(x,h-.100,z),(.88,.028,.335))

    # The cashier sits on its own plinth. The front door pushes back from the
    # tangent of the bowed glazing, with a continuous counter visible around the nose.
    booth = Frame(m, -6.35, 7.10, -7)
    front, back, half, radius = -1.94, 1.94, 3.65, 1.36
    left_door, right_door = -1.64, -.33
    def kiosk(offset):
        return rounded(-half-offset,half+offset,front-offset,back+offset,radius+offset,6)

    booth.slab(curb, kiosk(.35), 0,.108)
    booth.slab(ivory, kiosk(.055), .108,.161)
    # Front/back tangencies stay fixed when the rounded rectangle is inset.
    def open_ring(offset):
        data = kiosk(offset)
        return ([(right_door,front-offset),(.96,front-offset)] + data[:14] +
                [(0,back+offset)] + data[14:] + [(left_door,front-offset)])

    outer, inner = open_ring(0), open_ring(-.121)
    for i, (a, b) in enumerate(zip(outer, outer[1:])):
        ai, bi = inner[i], inner[i+1]
        opaque = a[1] > back-.001 and b[1] > back-.001
        courses = [(blue,.161,.56),(ivory,.56,.63),(nickel,.63,.695)]
        if opaque:
            courses += [(tile,.695,3.012)]
        for mat, low, high in courses:
            booth.slab(mat,[a,b,bi,ai],low,high)
        if opaque:
            continue
        for mat, low, high in ((glass,.695,2.48),(nickel,2.48,2.537),(wired,2.537,3.012)):
            if mat == nickel:
                booth.slab(mat,[a,b,bi,ai],low,high)
            else:
                m.quad(mat, booth.p(ai[0],low,ai[1]), booth.p(ai[0],high,ai[1]),
                       booth.p(bi[0],high,bi[1]), booth.p(bi[0],low,bi[1]))
        if i in (0,1,2,5,8,9,12,15,18,21,24,27,30):
            m.cyl(nickel,booth.p(ai[0],1.853,ai[1]),.043,2.32,12)
    door_v = front+.46
    for u in (left_door,right_door):
        booth.box(blue,u,1.585,door_v,.092,2.85,.13)
        booth.box(ivory,u,1.580,front+.23,.088,2.84,.46)
    middle = (left_door+right_door)/2
    width = right_door-left_door-.09
    booth.box(glass,middle,1.409,door_v,width,2.12,.032)
    for y,h,mat in ((.251,.179,nickel),(2.522,.126,blue),(2.799,.424,wired)):
        booth.box(mat,middle,y,door_v,width,h,.085)
    booth.box(nickel,right_door-.15,1.24,door_v-.115,.047,.355,.072)
    for y in (1.094,1.385):
        booth.box(nickel,right_door-.15,y,door_v-.064,.048,.045,.112)
    threshold = [booth.p(u,y,v) for u,y,v in ((left_door-.075,.056,front-1.48),
                 (left_door-.075,.162,front), (right_door+.075,.162,front),
                 (right_door+.075,.056,front-1.48))]
    m.quad(paving,*threshold)
    for mat, over, low, high in ((navy,.19,3.008,3.118),(ivory,.42,3.118,3.232),
                                  (blue,.435,3.232,3.524),(orange,.443,3.524,3.575),
                                  (ivory,.395,3.575,3.65)):
        booth.slab(mat,kiosk(over),low,high)
    booth.sign("CASH & MAPS",.35,3.374,front-.448,2.36,.222)
    booth.slab(blue,rounded(-.23,2.77,-1.06,-.25,.25),.161,1.058)
    booth.slab(nickel,rounded(-.293,2.833,-1.12,-.19,.28),1.058,1.114)
    booth.slab(ivory,rounded(-.31,2.85,-1.14,-.17,.30),1.114,1.146)
    booth.box(navy,1.42,1.235,-.60,.55,.178,.40)
    booth.face(blue,[(1.20,1.31),(1.65,1.31),(1.62,1.57),(1.25,1.62)],-.57,-.42)
    booth.box(dial,1.426,1.475,-.586,.285,.141,.029)
    booth.box(timber,.1,1.18,1.49,3.90,.12,.43)
    booth.box(blue,.1,.646,1.52,3.64,.95,.34)
    for i, mat in enumerate((orange,gold,blue,orange,ivory)):
        u = -.69+i*.31
        booth.box(mat,u,1.455,1.49,.18,.43,.15)
        booth.box(ivory,u,1.49,1.406,.12,.12,.020)
    for u in (-.20,1.86):
        m.cyl(seam,booth.p(u,2.815,.16),.020,.42,10)
        m.cyl(blue,booth.p(u,2.55,.16),.236,.14,18,top_radius=.11)
        m.cyl(opal,booth.p(u,2.458,.16),.211,.056,18,top_radius=.23)

    # A raised northlight gives the independent tyre bay a second silhouette.
    # The overhead guides and horizontal door sections leave a real vehicle opening.
    shop = Frame(m,7.13,5.55)
    shop.box(paving,0,.071,3.30,8.5,.142,6.65)
    shop.box(brick,-4.10,2.025,3.30,.30,4.01,6.60)
    shop.box(brick,4.10,.868,3.30,.30,1.61,6.60)
    shop.box(tile,4.10,3.512,3.30,.30,1.03,6.60)
    for v in (0.13,2.22,4.42,6.47):
        shop.box(brick,4.10,2.33,v,.30,1.36,.25)
    for a, b in ((.255,2.095),(2.345,4.295),(4.545,6.345)):
        shop.box(wired,4.035,2.335,(a+b)/2,.055,1.32,b-a)
        for y in (1.68,2.35,2.977):
            shop.box(nickel,4.075,y,(a+b)/2,.11,.051,b-a)
    door_min, door_max = -2.72, 2.52
    for a,b in ((-3.95,door_min),(door_max,3.95)):
        shop.box(brick,(a+b)/2,2.04,.146,b-a,3.96,.29)
        shop.box(blue,(a+b)/2,.405,-.025,b-a,.556,.071)
    shop.box(navy,(door_min+door_max)/2,3.827,.149,door_max-door_min,.384,.31)
    for u in (door_min+.035,door_max-.035):
        shop.box(nickel,u,1.895,.12,.115,3.65,.21)
        shop.box(seam,u,3.706,1.63,.085,.089,3.06)
    for i in range(7):
        shop.box(ivory,-.1,3.758,.393+i*.425,4.94,.085,.416)
    shop.box(blue,0,3.883,-.075,7.36,.368,.14)
    shop.sign("D A W N   /   T I R E   B A Y",0,3.891,-.154,5.42,.253)
    shop.box(nickel,-.11,.146,.11,5.27,.018,.23)
    for x0,x1 in ((-4.25,-3.39),(-2.31,4.25)):
        shop.box(brick,(x0+x1)/2,2.02,6.48,x1-x0,4.01,.26)
    shop.box(tile,-2.85,3.257,6.48,1.08,1.53,.26)
    shop.box(blue,-2.85,1.31,6.385,1.07,2.34,.075)
    shop.box(nickel,-3.22,1.16,6.439,.15,.058,.052)
    shop.box(paving,-2.85,.066,6.79,1.34,.132,.52)
    shop.box(ivory,0,4.062,1.00,9.12,.177,2.65)
    shop.box(orange,0,4.055,-.344,9.14,.096,.071)
    z1, z2, high, low = 2.27, 6.94, 5.26, 4.19
    roof = [(-4.56,high,z1),(-4.56,low,z2),(4.56,low,z2),(4.56,high,z1)]
    upper = [shop.p(*p) for p in roof]
    lower = [shop.p(x,h-.16,z) for x,h,z in roof]
    m.quad(ivory,*upper)
    m.quad(tile,*reversed(lower))
    for j in range(4):
        m.quad(nickel,lower[j],upper[j],upper[j-1],lower[j-1])
    for u in (-3.76,-2.51,-1.26,0,1.26,2.51,3.76):
        shop.beam(nickel,(u,high+.022,z1),(u,low+.022,z2),.050,.042)
    for side in (-1,1):
        origin = shop.p(side*4.105,0,0)
        cheek = Frame(m,origin[0],origin[2],-90)
        cheek.face(tile,[(z1,4.005),(6.60,4.005),(6.60,4.112),(z1,high-.155)],-.145,.145)
    shop.box(wired,0,4.623,z1+.066,8.29,.94,.06)
    for u in (-4.13,-2.75,-1.37,0,1.37,2.75,4.13):
        shop.box(blue,u,4.616,z1+.022,.082,1.02,.094)
    shop.box(blue,0,4.157,z1+.022,8.39,.10,.11)

    def tyre_ring(cx,cy,cz,flat=False,r=.413):
        # The shoulder grooves, bore and wheel-seat lip are one closed radial section.
        section = [(.56,-.207),(.76,-.266),(.95,-.199),(1,-.114),(.977,-.071),
                   (1,.008),(1,.114),(.95,.199),(.76,.266),(.56,.207)]
        rings = []
        for radius,axial in section:
            ring = []
            for j in range(20):
                a = tau*j/20
                u, v, d = r*radius*cos(a), r*radius*sin(a), r*axial
                ring.append(shop.p(cx+u,cy+d if flat else cy+v,cz-v if flat else cz+d))
            rings.append(ring)
        for i, a in enumerate(rings):
            b = rings[(i+1)%len(rings)]
            for j in range(20):
                m.quad(tread if i in (3,7) else tyre,a[j-1],a[j],b[j],b[j-1])

    shop.box(blue,.90,.624,5.90,3.56,.96,.80)
    shop.box(timber,.90,1.156,5.88,3.72,.121,.90)
    shop.box(navy,.90,2.032,6.294,3.52,1.37,.095)
    for u in (-.42,.09,.60,1.11,1.62,2.13):
        shop.beam(nickel,(u-.046,1.86,6.226),(u+.06,2.20,6.226),.045)
        shop.box(gold,u+.06,2.198,6.218,.108,.085,.051)
    shop.box(orange,3.17,.722,4.55,.94,1.09,.67)
    for i in range(4):
        shop.box(nickel,3.17,.472+i*.19,4.202,.68,.038,.033)
    for y in (.502,1.322):
        shop.box(navy,-3.279,y,4.72,1.15,.090,2.70)
        for v in (3.45,5.99):
            shop.box(navy,-3.81,y-.165,v,.088,.36,.088)
    for i in range(4):
        tyre_ring(-3.28,.948,3.94+i*.43,r=.397)
    for i in range(3):
        tyre_ring(3.21,.249+.217*i,2.18,True)
    for v in (1.72,4.89):
        ceiling = 3.975 if v < z1 else high-.16+(low-high)*(v-z1)/(z2-z1)
        for u in (1.08,1.96):
            shop.beam(seam,(u,3.913,v),(u,ceiling+.017,v),.033)
        shop.box(seam,1.52,3.87,v,1.23,.12,.46)
        shop.box(opal,1.52,3.797,v,1.07,.043,.31)

    # A twin-blade mast carries a porcelain sunrise and a custom bent-tube wordmark.
    pylon = Frame(m,-13.68,-8.32,-12)
    pylon.slab(curb,rounded(-.99,.99,-.48,.48,.21),.055,.213)
    pylon.face(blue,[(-.74,.21),(-.31,.21),(.28,6.96),(.02,7.38)],-.14,.14)
    pylon.face(orange,[(.49,.21),(.77,.21),(-.49,7.57),(-.76,7.63)],-.04,.177)
    panel = [(-2.45,6.81),(1.93,6.68),(2.43,6.92),(2.71,7.93),(2.36,8.18),
             (-1.75,8.32),(-2.71,8.02),(-2.78,7.65)]
    pylon.face(ivory,panel,-.185,.185)
    center_y = 7.52
    pylon.face(blue,[(x*.963,center_y+(y-center_y)*.845) for x,y in panel],-.225,.226)
    sunrise(pylon,.58,8.196,.13,1.28,gold,orange)
    for offset in (-.68,0,.68):
        ax,ay = .58+1.23*sin(offset),8.196+1.23*cos(offset)
        bx,by = .58+1.62*sin(offset),8.196+1.62*cos(offset)
        pylon.beam(orange,(ax,ay,.10),(bx,by,.10),.095,.088)
    for front_side in (True,False):
        f = pylon if front_side else Frame(m,pylon.x,pylon.z,pylon.yaw+180)
        letters = (
            [[(0,0),(0,1),(.41,1),(.65,.94),(.81,.75),(.84,.51),(.77,.25),(.58,.066),(.36,0),(0,0)]],
            [[(0,0),(.34,1),(.46,1),(.81,0)],[(.16,.41),(.66,.41)]],
            [[(0,1),(.13,0),(.26,0),(.50,.70),(.67,0),(.79,0),(.99,1)]],
            [[(0,0),(0,1),(.13,1),(.73,0),(.80,0),(.80,1)]],
        )
        for j,strokes in enumerate(letters):
            for stroke in strokes:
                line = [f.p(2.06-1.07*j-.91*x-.112*y,7.119+.802*y,-.282) for x,y in stroke]
                sweep(m,opal,line,.052,plane_normal=(-f.s,0,-f.c))
    small = [(-1.54,5.72),(1.42,5.72),(1.67,6.45),(-1.37,6.45)]
    pylon.face(orange,small,-.10,.157)
    pylon.sign("S E R V I C E",0,6.095,-.117,2.54,.369)
    back_sign = Frame(m,pylon.x,pylon.z,pylon.yaw+180)
    back_sign.sign("S E R V I C E",0,6.095,-.174,2.54,.369)
