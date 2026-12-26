"""Lirio, a ceramicist's studio with a glazed stair and a roof garden."""

from math import cos, hypot, pi, radians, sin, tau

from architecture.geometry import normalized


TITLE = "Галерея керамики Lirio"
CATEGORY = "Магазин"

FLOOR = .09
DECK = 4.62
SOFFIT = 4.28
WEST, EAST = -4.86, 4.86
FRONT, REAR = -6.50, 7.38
STAIR_X, START, END = -3.67, -3.95, 4.11


class Face:
    """Horizontal elevation coordinates with positive depth toward the street."""

    def __init__(self, m, x, z, yaw):
        self.m, self.x, self.z, self.yaw = m, x, z, yaw
        self.c, self.s = cos(radians(yaw)), sin(radians(yaw))

    def p(self, u, y, d=0):
        return self.x + u * self.c - d * self.s, y, self.z - u * self.s - d * self.c

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def bar(self, mat, a, b, w, depth=None):
        self.m.beam(mat, self.p(*a), self.p(*b), w, depth)

    def panel(self, mat, u, y, d, w, h):
        self.m.quad(mat, *(self.p(u + i*w/2, y + j*h/2, d)
                           for i, j in ((-1,-1), (-1,1), (1,1), (1,-1))))

    def moulding(self, mat, low, high, face, back):
        """Close the volume on two curved edges and both ends."""
        for i in range(len(low) - 1):
            section = (low[i], high[i], high[i+1], low[i+1])
            a, b, c, e = (self.p(u, y, face) for u, y in section)
            aa, bb, cc, ee = (self.p(u, y, back) for u, y in section)
            self.m.quad(mat, a, b, c, e)
            self.m.quad(mat, ee, cc, bb, aa)
            self.m.quad(mat, b, bb, cc, c)
            self.m.quad(mat, e, ee, aa, a)
            if i == 0:
                self.m.quad(mat, a, aa, bb, b)
            if i == len(low) - 2:
                self.m.quad(mat, c, cc, ee, e)


def build(m):
    sand = m.mat("Lirio sand limewash", "#edcea0", .87, finish="plaster")
    adobe = m.mat("Clay red stucco", "#bc6141", .84, finish="plaster")
    chalk = m.mat("Chalk plaster reveals", "#ffe4b9", .74, finish="plaster")
    brick = m.mat("Saltillo patio brick", "#b56143", .78, finish="brick")
    travertine = m.mat("Shell terrazzo", "#e7c6a1", .76, finish="concrete")
    wood = m.mat("Oiled redwood", "#985434", .63, finish="wood")
    maple = m.mat("Waxed maple work surfaces", "#da9b5b", .57, finish="wood")
    iron = m.mat("Blackened bronze", "#403a35", .45, .55)
    brass = m.mat("Spun warm brass", "#d9a660", .31, .57)
    blue = m.mat("Peacock enamel", "#185859", .32, .21)
    copper = m.mat("Verdigris folded seams", "#4e8d85", .49, .33)
    clear = m.mat("Clear display glazing", "#cae8dc", .14, .04, alpha=.10)
    # Keep the evening shop bounce confined to the furnished interior.
    oak = m.mat("Oiled oak shelving", "#da9b5b", .57, finish="wood")
    lining = m.mat("Ivory gallery plaster", "#ffe4b9", .74, finish="plaster")
    floor = m.mat("Cream chip terrazzo", "#e7c6a1", .76, finish="concrete")
    lantern = m.mat("Turquoise lantern glazing", "#82c3bf", .16, .08, alpha=.44)
    honey = m.mat("Honey art glass", "#edb365", .18, .07, alpha=.63)
    opal = m.mat("Milk glass pendant", "#ffe3ac", .35, emission=.96)
    cream = m.mat("White slip porcelain", "#f7e2bb", .27, emission=.084)
    teal = m.mat("Lagoon glaze", "#24918b", .20, emission=.084)
    cobalt = m.mat("Cobalt glaze", "#24456a", .24, emission=.062)
    vermilion = m.mat("Fire red glaze", "#d85134", .23, emission=.074)
    saffron = m.mat("Saffron glaze", "#f1ab42", .28, emission=.092)
    clay = m.mat("Unglazed clay", "#cc744e", .77)
    earth = m.mat("Garden soil", "#554637", .94)
    jade = m.mat("Jade agave blades", "#629c81", .68, double_sided=True)
    leaf = m.mat("Sea sage rosette", "#95ad57", .72, double_sided=True)
    pine = m.mat("Aloe shade", "#2d6451", .73, double_sided=True)

    front = Face(m, 0, FRONT, 0)
    east = Face(m, EAST, .44, -90)
    rear = Face(m, 0, REAR, 180)
    west = Face(m, WEST, .44, 90)

    m.box(floor, (0, FLOOR/2, .44), (9.83, FLOOR, 13.99))
    m.prism(travertine, [(-4.91,-6.55), (-4.91,-7.42), (-4.54,-7.83),
                         (4.54,-7.83), (4.91,-7.42), (4.91,-6.55)], 0, .068)
    for x in (-1.32, 1.32):
        m.box(teal, (x, .069, -7.18), (.086, .008, 1.245))
        for z in (-7.66, -7.16, -6.69):
            m.box(cream, (x, .075, z), (.097, .011, .097), 45)

    # The roof slab stops at the actual stairwell, including the floor finish.
    def slab(mat, x0, x1, z0, z1, a, b):
        m.box(mat, ((x0+x1)/2, (a+b)/2, (z0+z1)/2), (x1-x0, b-a, z1-z0))

    for x0, x1, z0, z1 in ((-4.91, 4.91, -6.55, -.61), (-4.91, 4.91, END, 7.43),
                            (-4.91, -4.56, -.61, END), (-2.78, 4.91, -.61, END)):
        slab(chalk, x0, x1, z0, z1, SOFFIT, 4.54)
        slab(brick, x0, x1, z0, z1, 4.54, DECK)


    def arcade(w, u, width, door=False, apron=.51):
        radius, spring = width/2 - .34, 2.72
        rise = min(1.11, radius * .82)

        steps = 16 if w is front else 12

        def arc(extra):
            return [(u - (radius+extra)*cos(pi*i/steps), spring + (rise+extra)*sin(pi*i/steps))
                    for i in range(steps+1)]

        inner, reveal, ring = arc(0), arc(.087), arc(.229)
        w.moulding(chalk, inner, reveal, .083, -.265)
        w.moulding(adobe, reveal, ring, .125, -.261)
        w.moulding(sand, ring, [(x, SOFFIT) for x, _ in ring], 0, -.26)
        for t in (0, 1, 2, 3, 4):
            mid = pi*t/4
            w.bar(clay, (u-(radius+.084)*cos(mid), spring+(rise+.084)*sin(mid), .137),
                  (u-(radius+.23)*cos(mid), spring+(rise+.23)*sin(mid), .137), .039)
        for side in (-1, 1):
            jamb = u + side * (radius+.17)
            w.box(adobe, jamb, .682, -.065, .34, 1.184, .347)
            w.box(sand, jamb, 1.997, -.13, .34, 1.446, .26)
            w.box(sand, u+side*(radius+.2845), 3.50, -.13, .111, 1.56, .26)
            w.box(chalk, jamb, 1.30, -.057, .336, .072, .359)
            w.box(chalk, jamb, 2.698, -.056, .346, .122, .395)
            w.box(chalk, u+side*(radius+.043), 1.962, .035, .086, 1.302, .097)
            w.box(blue, u+side*(radius-.031), 1.406, -.138, .093, 2.64, .135)
        w.box(blue, u, spring, -.143, 2*radius, .123, .15)
        w.box(brass, u, spring-.057, -.058, 2*radius, .028, .059)
        hub = w.p(u, spring, -.16)
        for j in range(steps):
            w.m.tri(honey if j in (2, steps//2-2, steps//2+1, steps-3) else lantern, hub,
                    w.p(*inner[j], -.16), w.p(*inner[j+1], -.16))
        for j in range(2, steps, 2):
            w.bar(blue, (u, spring, -.128), (*inner[j], -.128), .038)
        if door:
            return
        w.box(adobe, u, (apron+FLOOR)/2, -.076, 2*radius, apron-FLOOR, .307)
        w.box(chalk, u, apron, -.055, 2*radius+.062, .103, .412)
        w.box(blue, u, apron+.081, -.13, 2*radius, .093, .136)
        w.panel(clear, u, (spring+apron)/2, -.155, 2*radius-.06, spring-apron)
        for side in (-1, 1):
            w.box(blue, u+side*radius*.72, (spring+apron)/2, -.122,
                  .047, spring-apron, .095)
        w.box(blue, u, 2.31, -.126, 2*radius, .044, .093)

    for w in (front, rear):
        for i in (-1, 0, 1):
            arcade(w, 3.24*i, 3.24, w is front and i == 0, .51 if w is front else .86)
    for i in range(4):
        arcade(east, (i-1.5)*3.47, 3.47, apron=.68)
    west.box(sand, 0, 2.185, -.13, 13.40, 4.19, .26)
    west.box(adobe, 0, .671, .037, 13.53, 1.162, .101)
    west.box(chalk, 0, 1.28, .064, 13.58, .094, .164)
    for u in (-6.10, -3.09, -.08, 2.93, 5.94):
        west.box(chalk, u, 2.784, .046, .309, 2.998, .141)
        west.box(adobe, u, .71, .105, .314, 1.237, .113)
        west.box(blue, u, 2.88, .124, .205, .284, .056)

    for w, length in ((front, 9.72), (rear, 9.72), (west, 13.88), (east, 13.88)):
        for mat, y, h, out in ((travertine, .171, .18, .147), (chalk, 4.197, .111, .078),
                               (adobe, 4.291, .105, .137), (chalk, 4.398, .128, .226),
                               (blue, 4.489, .062, .246), (clay, 4.558, .101, .197)):
            # Plinth stops for the front opening.
            if mat == travertine and w is front:
                for s in (-1, 1):
                    w.box(mat, 3.125*s, y, .008, 3.752, h, 2*out)
            else:
                w.box(mat, 0, y, .008, length+2*out, h, 2*out)

    # Both glazed leaves stand back in the recess. The clear aisle also
    # reaches the stair foot behind the left-hand display island.
    for side in (-1, 1):
        x = side * 1.17
        for z in (-6.32, -5.21):
            m.box(blue, (x, 1.347, z), (.108, 2.513, .102))
            m.box(brass, (x, .36, z), (.123, .066, .116))
        m.box(wood, (x, .328, -5.766), (.083, .476, 1.118))
        m.box(blue, (x, 2.57, -5.766), (.105, .137, 1.118))
        m.box(blue, (x, .602, -5.766), (.104, .095, 1.118))
        m.quad(clear, (x,.62,-6.32), (x,2.52,-6.32), (x,2.52,-5.21), (x,.62,-5.21))
        m.box(brass, (x-side*.125, 1.175, -5.355), (.037, .417, .047))
        for h in (.99, 1.36):
            m.box(brass, (x-side*.072, h, -5.355), (.121, .042, .045))
    m.box(brass, (0,.097,-6.366), (2.31,.014,.135))

    # A brass-edged plaque surmounts the door. A second sign faces the garden.
    def nameplate(w, u, y, d, width):
        w.box(blue, u, y, d, width, .755, .17)
        for s in (-1, 1):
            w.box(brass, u, y+s*.369, d+.028, width+.082, .041, .174)
            w.box(brass, u+s*(width/2-.05), y, d+.09, .033, .728, .032)
            w.box(iron, u+s*(width/2-.18), y, d/2-.08, .069, .239, d+.15)
        m.sign("L I R I O", w.p(u, y+.086, d+.092), width*.77, .39, w.yaw, "#fff0cb")
        m.sign("CERAMICS   /   ATELIER", w.p(u, y-.21, d+.093), width*.81, .137, w.yaw, "#efbf76")

    nameplate(front, 0, 3.14, .31, 2.77)
    nameplate(rear, 0, 3.18, .272, 2.68)

    # Independent treads exceed the importer's structural area threshold.
    # Their tops and the last landing use exactly the same deck datum.
    rise, going = (DECK-FLOOR)/26, (END-START)/26
    for i in range(26):
        z = START + going*(i+.5)
        h = FLOOR + rise*(i+1)
        slab(adobe, STAIR_X-.807, STAIR_X+.807, z-going/2, z+going/2, FLOOR, h-.046)
        slab(travertine, STAIR_X-.835, STAIR_X+.835, z-going/2-.012, z+going/2, h-.046, h)
        m.box(blue, (STAIR_X, h-.083, z-going/2-.005), (1.496,.041,.016))
    for side in (-1, 1):
        x = STAIR_X + .767*side
        m.beam(iron, (x, FLOOR+.979, START), (x, DECK+.979, END), .072)
        m.beam(maple, (x, FLOOR+1.031, START), (x, DECK+1.031, END), .084)
        for i in range(27):
            z, h = START + going*i, FLOOR + rise*i
            m.box(iron, (x, h+.492, z), (.043, .99, .053))
        for z, h in ((START, FLOOR), (END, DECK)):
            m.box(blue, (x, h+.524, z), (.115, 1.048, .106))
            m.box(brass, (x, h+1.064, z), (.133, .092, .133))

    # Bronze-framed barrel lantern. Its south end opens onto the terrace.
    crown_y, rx, ry = 6.78, 1.034, 1.02
    z0, z1 = -.84, 5.19
    stations = [z0 + i*(z1-z0)/6 for i in range(7)]
    def vault(j, z):
        angle = pi*j/10
        return STAIR_X-rx*cos(angle), crown_y+ry*sin(angle), z

    for side in (-1, 1):
        x = STAIR_X + rx*side
        m.box(adobe, (x, 4.93, (z0+z1)/2), (.15,.62,z1-z0))
        m.box(chalk, (x, 5.27, (z0+z1)/2), (.209,.088,z1-z0+.04))
        for h in (5.36, 6.37, crown_y):
            m.box(blue, (x,h,(z0+z1)/2), (.105,.094,z1-z0+.13))
        for z in stations:
            m.box(blue, (x,6.037,z), (.10,1.52,.092))
        m.quad(lantern, (x,5.30,z0), (x,crown_y,z0), (x,crown_y,z1), (x,5.30,z1))
    for j in range(11):
        m.beam(copper, vault(j,z0-.054), vault(j,z1+.054), .069 if j != 5 else .136)
        if j == 10:
            continue
        for z in stations:
            m.beam(blue, vault(j,z), vault(j+1,z), .078)
        for k, (a, b) in enumerate(zip(stations, stations[1:])):
            glass = honey if j in (1,8) and k in (0,5) else lantern
            m.quad(glass, vault(j,a), vault(j,b), vault(j+1,b), vault(j+1,a))
        for z in (z0, z1):
            m.tri(honey if j in (2,7) else lantern,
                  (STAIR_X,crown_y,z), vault(j,z), vault(j+1,z))
    for z in (z0, z1):
        m.box(blue, (STAIR_X,crown_y,z), (2*rx+.139,.142,.135))
        for j in (2,4,6,8):
            m.beam(brass, (STAIR_X,crown_y,z), vault(j,z), .054)
        m.cyl(brass, (STAIR_X,7.925,z), .085, .261, 10, top_radius=.035)
    m.box(adobe, (STAIR_X,5.035,z0), (2*rx,.83,.143))
    m.box(chalk, (STAIR_X,5.49,z0), (2*rx+.03,.115,.194))
    m.quad(lantern, (STAIR_X-rx,5.48,z0), (STAIR_X-rx,crown_y,z0),
           (STAIR_X+rx,crown_y,z0), (STAIR_X+rx,5.48,z0))
    for x in (STAIR_X-rx, STAIR_X, STAIR_X+rx):
        m.box(blue, (x,6.12,z0), (.077,1.31,.10))
    for x in (STAIR_X-rx, STAIR_X+rx):
        m.box(blue, (x,6.00,z1), (.157,1.48,.168))
        m.box(brass, (x,6.64,z1), (.209,.102,.218))

    # Profiles continue over each lip and down into the vessel, so that
    # looking into the bowls from the street reveals the glazed inside.
    def vessel(x, y, z, r, h, pigment, band, form="jar", n=12):
        if form == "amphora":
            outline = [(.43,0),(.62,.10),(.98,.44),(1,.60),(.86,.72),(.43,.84),
                       (.43,.94),(.53,.96),(.52,1),(.34,1),(.34,.81),(.77,.64)]
        elif form == "bottle":
            outline = [(.64,0),(.94,.10),(1,.43),(.92,.56),(.34,.78),(.34,.96),
                       (.42,1),(.23,1),(.23,.76)]
        elif form == "dish":
            outline = [(.40,0),(.43,.12),(.85,.55),(1,.94),(.96,1),(.87,.86),
                       (.66,.54),(.36,.34)]
        else:
            outline = [(.62,0),(.88,.16),(1,.49),(.95,.74),(.69,.91),(.74,1),(.55,1),(.61,.79)]
        rings = [[(x+r*a*cos(tau*j/n), y+h*b, z+r*a*sin(tau*j/n))
                  for j in range(n)] for a,b in outline]
        slopes = []
        for i, (a,b) in enumerate(outline):
            aa, bb = outline[max(i-1,0)]
            cc, dd = outline[min(i+1, len(outline)-1)]
            slopes.append([normalized((h*(dd-bb)*cos(tau*j/n), r*(aa-cc), h*(dd-bb)*sin(tau*j/n)))
                           for j in range(n)])
        for k, (low, high) in enumerate(zip(rings,rings[1:])):
            material = band if k == 3 or outline[k][1] == 1 else pigment
            bottom, top = slopes[k], slopes[k+1]
            for j in range(n):
                m._face(material, (low[j-1], high[j-1], high[j], low[j]),
                        normals=(bottom[j-1],top[j-1],top[j],bottom[j]))
        for j in range(n):
            m.tri(pigment, (x,y,z), rings[0][j-1], rings[0][j])
            m.tri(pigment if form == "dish" else earth, (x,y+h*outline[-1][1],z),
                  rings[-1][j],rings[-1][j-1])
        if form == "amphora":
            for side in (-1,1):
                handle = [(x+side*r*a, y+h*b, z) for a,b in ((.41,.907),(.97,.93),
                          (1.21,.83),(1.18,.71),(.94,.57))]
                for a, b in zip(handle,handle[1:]):
                    m.beam(band,a,b,r*.157,r*.154)

    def aloe(x, y, z, r, seed, flowering=False):
        for i in range(12):
            turn = i*2.39996 + seed
            c, s = cos(turn), sin(turn)
            u = i/11
            reach = r*(1-.82*u)
            height = r*(.19+u*1.08+.18*sin(2*i+seed))
            half = r*(.20-.06*u)
            a = (x,y,z)
            b = (x+reach*.57*c-s*half, y+height*.56+.12*r, z+reach*.57*s+c*half)
            d = (x+reach*.57*c+s*half, y+height*.56+.12*r, z+reach*.57*s-c*half)
            tip = (x+reach*c,y+height,z+reach*s)
            ridge = (x+reach*.50*c, y+height*.51+.22*r, z+reach*.50*s)
            mat = jade if (seed+i)%3 else leaf
            m.tri(mat, a, b, ridge)
            m.tri(mat, ridge, b, tip)
            m.tri(pine, a, ridge, d)
            m.tri(pine, ridge, tip, d)
        if flowering:
            m.beam(pine, (x,y,z), (x,y+r*2.09,z), .027)
            for i in range(5):
                t = i*2.4 + seed
                a = (x,y+r*(1.15+.18*i),z)
                b = (x+.26*r*cos(t),a[1]+r*.25,z+.26*r*sin(t))
                m.beam(vermilion if i<3 else saffron, a,b,r*.15)

    def planter(x, y, z, w, depth, count, seed):
        m.box(adobe, (x,y+.20,z), (w,.40,depth))
        m.box(clay, (x,y+.41,z), (w+.06,.106,depth+.06))
        m.box(earth, (x,y+.464,z), (w-.10,.021,depth-.10))
        for i in range(count):
            u = (i+.5)/count - .5
            px, pz = (x+u*w,z) if w>=depth else (x,z+u*depth)
            aloe(px, y+.47, pz, min(w,depth)*(.55+.16*sin(seed+i*2.40)),
                 seed+i, i == 0 and seed%2)

    for side in (-1,1):
        planter(side*4.05, .068, -7.098, 1.29, .72, 2, side+4)
    for x in (-3.18, 3.18):
        planter(x, 0, 7.939, 2.878, .67, 4, round(x)+4)
    for z in (-4.74, 2.18):
        planter(5.122, 0, z, .405, 2.71, 5, 6)


    # At eye level each painted view is inlaid in a maple frame. Layers
    # of slip form sun, hills and surf over the cobalt tidal basin.
    def picture(face, u, y, d, w, h, sunset=False):
        face.box(wood, u, y, d, w+.12, h+.12, .076)
        face.box(cream, u, y, d+.042, w+.035, h+.035, .043)
        face.panel(saffron if sunset else teal, u, y, d+.067, w*.91, h*.88)

        def at(a, b, layer):
            return face.p(u+w*a, y+h*b, d+.071+.004*layer)

        center = .21 if sunset else -.18
        for i in range(18):
            def arc(j):
                return at(center+.132*cos(tau*j/18), .202+.132*w/h*sin(tau*j/18), 0)
            m.tri(cream if sunset else saffron, at(center,.202,0), arc(i+1), arc(i))
        for layer, (mat, peak) in enumerate((
                (vermilion if sunset else cream, [.027,.17,.015,.11,.015,.167,.04]),
                (blue, [-.08,-.021,-.085,.02,.065,-.12,-.073]),
                (cobalt, [-.23,-.27,-.23,-.15,-.21,-.19,-.12])), 1):
            for i, (a,b) in enumerate(zip(peak,peak[1:])):
                left, right = -.455+.91*i/6, -.455+.91*(i+1)/6
                m.quad(mat, at(left,-.44,layer), at(left,a,layer),
                       at(right,b,layer), at(right,-.44,layer))
        for i in range(4):
            face.box(cream, u+w*(center+.043*sin(i*3.1)), y-h*(.26+.041*i), d+.092,
                     w*(.135-.017*i), .014, .009)
        for side in (-1,1):
            face.box(maple, u+side*(w+.07)/2, y, d+.055, .061,h+.119,.081)
            face.box(maple, u, y+side*(h+.07)/2, d+.055, w+.025,.062,.081)

    def plinth(x,z,w,d,height):
        m.box(iron,(x,FLOOR+.052,z),(w-.091,.104,d-.091))
        m.box(lining,(x,(FLOOR+height)/2+.019,z),(w,height-FLOOR-.105,d))
        m.box(oak,(x,height-.041,z),(w+.052,.082,d+.052))

    for side in (-1,1):
        cx = side*3.16
        plinth(cx,-5.735,2.38,.618,.816)
        m.box(blue,(cx,.483,-6.055),(2.14,.381,.042))
        m.box(brass,(cx,.649,-6.085),(2.037,.023,.023))
        for i in range(3):
            m.box(cream,(cx+.76*(i-1),.814,-5.987),(.15,.089,.059))
            m.box(iron,(cx+.76*(i-1),.83,-6.019),(.092,.014,.009))
    vessel(-3.16,.816,-5.65,.315,1.08,teal,cream,"amphora",16)
    vessel(-3.93,.816,-5.71,.265,.421,cream,cobalt)
    vessel(-2.39,.816,-5.69,.195,.716,vermilion,saffron,"bottle")
    vessel(3.21,.816,-5.67,.342,.807,cream,teal,"jar",16)
    vessel(2.40,.816,-5.71,.232,1.01,cobalt,saffron,"bottle")
    vessel(3.95,.816,-5.73,.286,.305,saffron,vermilion,"dish")

    # Free-standing exhibition panel, central showpiece and glazing bench.
    m.box(lining,(2.726,1.685,-2.131),(2.56,3.19,.176))
    m.box(wood,(2.726,.183,-2.131),(2.69,.186,.265))
    picture(front,2.726,1.904,-4.274,2.03,1.76,True)
    picture(rear,-2.726,1.864,-9.419,1.73,1.85)
    plinth(.49,.29,1.19,1.19,.715)
    vessel(.49,.715,.29,.492,1.534,vermilion,cream,"amphora",18)

    shelf_z = 1.917
    for z in (.092, 1.917, 3.742):
        m.box(wood,(-2.546,1.404,z),(.405,2.628,.076))
    m.box(blue,(-2.738,1.398,shelf_z),(.087,2.609,3.699))
    for j in range(4):
        h = .327+.784*j
        m.box(oak,(-2.486,h,shelf_z),(.586,.075,3.768))
        m.box(brass,(-2.18,h,shelf_z),(.033,.035,3.747))
        if j == 3:
            continue
        for k, pigment in enumerate((cream, saffron, teal, vermilion)):
            z = .501 + k*.938
            form = ("dish","jar","bottle")[(j+k)%3]
            vessel(-2.436,h+.0375,z,.228 if form=="dish" else .171,
                   {"dish":.182, "jar":.378, "bottle":.571}[form], pigment, cobalt,form,8)

    # A kick wheel with its flywheel below the worktop and a wet pot
    # alongside pigment pans. The easel looks through the east windows.
    wheel_x, wheel_z = 2.71, 2.08
    m.cyl(iron,(wheel_x,.314,wheel_z),.136,.448,12)
    m.cyl(wood,(wheel_x,.251,wheel_z),.448,.095,16)
    m.cyl(blue,(wheel_x,.532,wheel_z),.272,.321,12,top_radius=.364)
    m.cyl(brass,(wheel_x,.709,wheel_z),.389,.068,16)
    vessel(wheel_x,.743,wheel_z,.186,.373,clay,clay,"jar",10)
    m.cyl(wood,(1.89,.338,2.41),.104,.496,10)
    m.cyl(maple,(1.89,.604,2.41),.308,.094,12)
    easel = Face(m,2.82,4.863,-72)
    for side in (-1,1):
        easel.bar(wood,(side*.543,FLOOR,.0),(side*.106,2.60,.0),.069)
        easel.bar(wood,(side*.35,FLOOR,-.73),(side*.092,2.15,0),.078)
    easel.box(maple,0,.933,.066,1.54,.085,.202)
    picture(easel,0,1.71,.083,1.18,1.36,True)
    easel.box(wood,0,2.465,.074,.302,.113,.132)
    for x in (-1.651, .892):
        for z in (5.616,6.32):
            m.box(wood,(x,.499,z),(.11,.818,.11))
    m.box(oak,(-.38,.975,5.977),(2.983,.146,1.073))
    m.box(wood,(-.38,.45,6.313),(2.632,.091,.087))
    for i, mat in enumerate((saffron, cobalt, teal, vermilion, cream)):
        m.cyl(mat,(-1.428+i*.294,1.148,6.191),.107,.20,9)
        m.cyl(iron,(-1.428+i*.294,1.255,6.191),.104,.026,9)
    vessel(.494,1.048,5.984,.352,.238,cream,cobalt,"dish")
    vessel(-.602,1.048,5.726,.158,.318,clay,clay,"jar",9)
    for i in range(5):
        m.beam(wood,(-.608,1.334,5.706),(-.815+i*.103,1.83-.064*(i%3),5.71+.055*sin(i)),.024)

    # A banded electric kiln occupies the back of the stair wall.
    m.cyl(iron,(-3.47,.254,5.881),.58,.328,14)
    m.cyl(adobe,(-3.47,.946,5.881),.684,1.105,16)
    for h in (.442,.814,1.228,1.528):
        m.cyl(iron,(-3.47,h,5.881),.718,.069,16)
    m.cyl(chalk,(-3.47,1.626,5.881),.676,.144,16)
    m.box(blue,(-2.73,1.082,5.881),(.218,.492,.39))
    m.box(saffron,(-2.614,1.153,5.881),(.028,.073,.231))


    # Parapet, recessed bronze rail and alternating glazed blocks at the
    # corners. The stair exit opens to an uninterrupted lane behind the iris.
    for face, length, bays in ((front,9.72,6),(east,13.88,8),(rear,9.72,6),(west,13.88,8)):
        face.box(sand,0,4.927,-.127,length,.614,.254)
        face.box(adobe,0,5.234,-.107,length+.051,.124,.324)
        face.box(blue,0,5.565,-.129,length-.165,.088,.093)
        for i in range(bays):
            u = length*((i+.5)/bays-.5)
            if i:
                face.box(blue,u-length/(2*bays),5.424,-.131,.058,.318,.068)
            face.box(teal,u,4.919,.039,.249,.249,.086)
            face.box(cream,u,4.919,.088,.148,.148,.026)
        for side in (-1, 1):
            face.box(adobe,side*(length/2-.157),5.135,-.153,.304,1.03,.319)

    for x in (-4.70,4.70):
        for z in (-6.344,7.224):
            m.box(chalk,(x,5.685,z),(.409,.091,.409))
            m.box(iron,(x,5.765,z),(.329,.079,.329))
            m.box(opal,(x,5.964,z),(.197,.339,.197))
            m.box(brass,(x,6.165,z),(.302,.082,.302))

    # Mosaic made of radial tiles. Each piece ends on the same circle as
    # the next, without a stack of painted decals or extra steps.
    ox, oz = .36, 2.20
    def tile(r,t):
        return ox+r*cos(t), DECK+.008, oz+r*sin(t)

    for i in range(24):
        a,b = tau*i/24,tau*(i+1)/24
        for inside,outside,mat in ((.284,.418,cream),(.418,.674,cobalt),
                                   (1.916,2.035,cream),(2.035,2.256,teal if i%2 else blue),
                                   (2.256,2.319,cream)):
            m.quad(mat,tile(inside,a),tile(inside,b),tile(outside,b),tile(outside,a))
        m.tri(saffron,tile(0,0),tile(.284,b),tile(.284,a))
        point = tile(1.916,b if i%2 == 0 else a)
        m.tri(cream if i%2 else saffron,tile(.674,a),tile(.674,b),point)
        m.tri(teal if (i+1)//2%2 else cobalt,tile(.674,a if i%2==0 else b),
              tile(1.916,b),tile(1.916,a))

    # Planted edges and two low, angled seats frame the open-air workshop.
    def seat(x,z,w,yaw):
        wall = Face(m,x,z,yaw)
        for side in (-1,1):
            wall.box(adobe,w*.369*side,DECK+.192,0,.261,.384,.509)
        for j in range(3):
            wall.box(maple,0,DECK+.41,(j-1)*.178,w,.078,.152)
        wall.box(blue,0,DECK+.344,0,w-.017,.088,.374)

    seat(-.93,-1.62,2.134,164)
    seat(3.47,2.20,2.512,-90)
    seat(.59,5.376,2.89,0)
    for x,z,w,d,n,seed in ((-2.37,-5.838,3.825,.762,6,9),(-4.136,-3.176,.73,3.57,5,12),
                           (-1.895,1.414,.817,2.47,3,13),(4.105,.18,.724,2.373,3,3),
                           (4.11,4.89,.688,2.932,3,11),(.10,6.742,4.94,.701,7,5)):
        planter(x,DECK,z,w,d,n,seed)

    # The slats project over the joints of the pergola, with two striped
    # linen drops woven through the beams. Most of the roof stays open.
    for x in (1.04,4.071):
        for z in (-5.53,-1.883):
            m.box(adobe,(x,DECK+.227,z),(.337,.454,.337))
            m.box(wood,(x,6.020,z),(.163,2.313,.163))
            m.box(brass,(x,5.101,z),(.221,.137,.221))
            m.beam(wood,(x,6.49,z),(x+(.585 if x<2 else -.585),7.061,z),.11,.139)
            m.beam(wood,(x,6.47,z),(x,7.023,z+(.571 if z<-4 else -.571)),.11,.139)
        m.box(wood,(x,7.05,-3.706),(.182,.207,4.106))
    for z in (-5.53,-1.883):
        m.box(wood,(2.555,7.05,z),(3.511,.198,.157))
        m.box(brass,(2.555,7.083,z+.082),(3.510,.035,.038))
    for i in range(12):
        m.box(maple,(2.554,7.203,-5.677+i*.359),(3.81,.116,.143))
    linen = m.mat("Striped suncloth", "#f7deaa", .89, double_sided=True)
    for x in (1.55,3.57):
        for j in range(11):
            a, b = -5.677+j*.359, -5.677+(j+1)*.359
            ya, yb = (7.284,7.118) if j%2==0 else (7.118,7.284)
            for u,v,mat in ((-.413,-.328,clay),(-.328,.328,linen),(.328,.413,clay)):
                for za,zb,ha,hb in ((a-.089,a+.089,ya,ya),(a+.089,b-.089,ya,yb)):
                    m.quad(mat,(x+u,ha,za),(x+u,hb,zb),(x+v,hb,zb),(x+v,ha,za))
                if j == 10:
                    m.quad(mat,(x+u,yb,b-.089),(x+u,yb,b+.089),(x+v,yb,b+.089),(x+v,yb,b-.089))
    seat(1.455,-3.713,2.354,90)
    seat(3.676,-3.713,2.354,-90)
    for z in (-4.394,-3.069):
        m.cyl(blue,(2.565,DECK+.334,z),.143,.668,9,top_radius=.081)
        m.cyl(chalk,(2.565,DECK+.761,z),.539,.186,14,top_radius=.557)
        vessel(2.565,DECK+.854,z,.197,.193,teal,cream,"dish",9)


    # Two pendant lenses share their local coordinates with the district's
    # warm window lighting. The workshop uses a higher row over the wheel.
    for x,z,h in ((-3.16,-5.23,3.20),(3.16,-5.23,3.20),
                  (2.71,2.08,3.44),(-.47,5.73,3.30),(.49,.29,3.52)):
        m.beam(iron,(x,h+.29,z),(x,SOFFIT,z),.032)
        m.cyl(brass,(x,h+.31,z),.089,.108,10)
        m.cyl(blue,(x,h+.182,z),.323,.201,14,top_radius=.117)
        m.cyl(opal,(x,h+.045,z),.236,.09,14,top_radius=.289)
    for face, offsets in ((front,(-1.62,1.62)),(rear,(-1.62,1.62)),(east,(-3.47,3.47))):
        for u in offsets:
            face.box(iron,u,2.164,.111,.169,.346,.205)
            face.box(brass,u,2.403,.205,.211,.085,.376)
            face.box(opal,u,2.139,.291,.164,.449,.162)
            face.box(blue,u,1.897,.289,.225,.075,.209)
            for s in (-1,1):
                face.box(iron,u+s*.084,2.137,.367,.022,.458,.026)

    # A narrow copper hood projects over the doors but leaves the fanlight
    # visible. Brass ties run back to the pilasters beside the lettering.
    m.profile(copper,[(-1.536,2.662),(1.536,2.662),(1.536,2.735),(-1.536,2.735)],-7.636,-6.531)
    m.box(blue,(0,2.626,-7.62),(3.178,.122,.098))
    m.box(brass,(0,2.592,-7.676),(3.046,.029,.026))
    for sign in (-1,1):
        m.beam(brass,(sign*1.536,3.62,-6.492),(sign*1.437,2.711,-7.565),.045)
        m.box(iron,(sign*1.536,3.62,-6.503),(.118,.192,.086))
    for u in (-4.603,-1.584,1.426,4.434):
        picture(west,u,2.716,.032,1.772,1.812,u>0)
    for z in (-5.672,6.524):
        m.beam(copper,(-5.017,.294,z),(-5.017,4.375,z),.114)
        m.beam(copper,(-5.017,.339,z),(-5.132,.188,z),.098)
        for h in (.611,2.074,3.803):
            m.box(iron,(-4.962,h,z),(.259,.077,.156))
